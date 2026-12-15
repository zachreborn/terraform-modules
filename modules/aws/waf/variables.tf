############################################
# General Configuration
############################################

variable "description" {
  description = "A friendly description of the WebACL."
  type        = string
  default     = "WAF WebACL managed by Terraform"
}

variable "token_domains" {
  description = "Specifies the domains to use for CAPTCHA and Challenge token sharing. Required when using CAPTCHA or Challenge across multiple domains."
  type        = list(string)
  default     = null
}

variable "name" {
  description = "A friendly name of the WebACL. Must be unique within the AWS region."
  type        = string
}

variable "scope" {
  description = "Specifies whether this is for an AWS CloudFront distribution or a regional application. Valid values are CLOUDFRONT or REGIONAL."
  type        = string
  default     = "REGIONAL"
  validation {
    condition     = contains(["REGIONAL", "CLOUDFRONT"], var.scope)
    error_message = "The scope must be either 'REGIONAL' or 'CLOUDFRONT'."
  }
}

variable "tags" {
  description = "A map of tags to assign to all resources."
  type        = map(string)
  default     = {}
}

############################################
# Rule Configuration
############################################

variable "custom_response_body" {
  description = "Map of custom response bodies that can be referenced by custom_response block actions. Key is the unique response body key used in rule actions."
  type = map(object({
    content      = string
    content_type = string
  }))
  default = {}
  validation {
    condition     = alltrue([for v in values(var.custom_response_body) : contains(["TEXT_PLAIN", "TEXT_HTML", "APPLICATION_JSON"], v.content_type)])
    error_message = "content_type must be one of TEXT_PLAIN, TEXT_HTML, or APPLICATION_JSON."
  }
}

variable "default_action" {
  description = "The action to perform if none of the rules contained in the WebACL match. Valid values are 'allow' or 'block'."
  type        = string
  default     = "block"
  validation {
    condition     = contains(["allow", "block"], var.default_action)
    error_message = "The default_action must be either 'allow' or 'block'."
  }
}

variable "rule" {
  description = "Rules managed inline by the ACL. Each rule requires exactly one managed-group, direct/negated IP-set, or rate-based statement. Use action for non-managed statements and override_action for managed groups. Actions support allow, block, count, captcha, or challenge; custom request headers are valid only with allow/count/captcha/challenge."
  type = map(object({
    name            = string
    priority        = number
    action          = optional(string) # "allow", "block", "count", "captcha", or "challenge" — used for non-managed-rule-group statements
    override_action = optional(string) # "none" or "count" — used with managed_rule_group_statement
    custom_request_handling = optional(object({
      insert_header = list(object({
        name  = string
        value = string
      }))
    })) # headers WAF inserts into the request when this rule's action fires; valid only when action is "allow", "count", "captcha", or "challenge" — the provider does not accept it on "block"
    statement = object({
      rate_based_statement = optional(object({
        aggregate_key_type    = optional(string, "IP")
        evaluation_window_sec = optional(number, 300)
        limit                 = number
        forwarded_ip_config = optional(object({
          header_name       = string
          fallback_behavior = string
        }))
        custom_key = optional(list(object({
          asn          = optional(bool, false)
          forwarded_ip = optional(bool, false)
          http_method  = optional(bool, false)
          ip           = optional(bool, false)
          cookie = optional(object({
            name = string
            text_transformation = list(object({
              priority = number
              type     = string
            }))
          }))
          header = optional(object({
            name = string
            text_transformation = list(object({
              priority = number
              type     = string
            }))
          }))
          ja3_fingerprint = optional(object({
            fallback_behavior = string
          }))
          ja4_fingerprint = optional(object({
            fallback_behavior = string
          }))
          label_namespace = optional(object({
            namespace = string
          }))
          query_argument = optional(object({
            name = string
            text_transformation = list(object({
              priority = number
              type     = string
            }))
          }))
          query_string = optional(object({
            text_transformation = list(object({
              priority = number
              type     = string
            }))
          }))
          uri_path = optional(object({
            text_transformation = list(object({
              priority = number
              type     = string
            }))
          }))
        })), [])
        # Supported scope-down statements: IP set, NOT IP set, geo, and label.
        scope_down_statement = optional(any)
      }))
      managed_rule_group_statement = optional(object({
        name                  = string
        vendor_name           = string
        rule_action_overrides = optional(list(string), []) # rule names to override to count mode
      }))
      not_statement = optional(object({
        ip_set_reference_statement = object({
          arn = string
        })
      }))
      ip_set_reference_statement = optional(object({
        arn = string
      }))
    })
    captcha_config = optional(object({
      immunity_time_property = optional(object({
        immunity_time = optional(number, 300)
      }), { immunity_time = 300 })
    }))
    challenge_config = optional(object({
      immunity_time_property = optional(object({
        immunity_time = optional(number, 300)
      }), { immunity_time = 300 })
    }))
    visibility_config = object({
      cloudwatch_metrics_enabled = bool
      metric_name                = string
      sampled_requests_enabled   = bool
    })
  }))
  default = {}

  validation {
    condition     = alltrue([for v in values(var.rule) : v.action == null ? true : contains(["allow", "block", "count", "captcha", "challenge"], v.action)])
    error_message = "rule[*].action must be one of 'allow', 'block', 'count', 'captcha', or 'challenge'."
  }

  validation {
    condition     = alltrue([for v in values(var.rule) : v.custom_request_handling == null ? true : contains(["allow", "count", "captcha", "challenge"], coalesce(v.action, "block"))])
    error_message = "rule[*].custom_request_handling is only valid when action is 'allow', 'count', 'captcha', or 'challenge'."
  }

  validation {
    condition     = alltrue([for v in values(var.rule) : v.custom_request_handling == null ? true : length(v.custom_request_handling.insert_header) > 0])
    error_message = "rule[*].custom_request_handling.insert_header must contain at least one entry when custom_request_handling is set."
  }

  validation {
    condition = alltrue([for r in values(var.rule) : sum([
      r.statement.managed_rule_group_statement != null ? 1 : 0,
      r.statement.ip_set_reference_statement != null ? 1 : 0,
      r.statement.not_statement != null ? 1 : 0,
      r.statement.rate_based_statement != null ? 1 : 0,
    ]) == 1])
    error_message = "Each rule must have exactly one supported top-level statement."
  }

  validation {
    condition = alltrue([for r in values(var.rule) :
      r.statement.managed_rule_group_statement != null ?
      (r.action == null && contains(["none", "count"], coalesce(r.override_action, "invalid"))) :
      (r.action != null && r.override_action == null)
    ])
    error_message = "Managed groups require override_action = none/count and no action; other statements require action and no override_action."
  }

  validation {
    condition = (
      length(distinct([for r in values(var.rule) : r.name])) == length(var.rule) &&
      length(distinct([for r in values(var.rule) : r.priority])) == length(var.rule) &&
      alltrue([for r in values(var.rule) : r.priority >= 0 && floor(r.priority) == r.priority])
    )
    error_message = "Rule names and priorities must be unique; priorities must be nonnegative integers."
  }

  validation {
    condition = alltrue([for rate in [
      for r in values(var.rule) : r.statement.rate_based_statement
      if r.statement.rate_based_statement != null
      ] : contains(["IP", "FORWARDED_IP", "CUSTOM_KEYS", "CONSTANT"], rate.aggregate_key_type) &&
      contains([60, 120, 300, 600], rate.evaluation_window_sec) &&
      rate.limit >= 10 && rate.limit <= 2000000000 && floor(rate.limit) == rate.limit
    ])
    error_message = "Rate rules require a supported aggregation type, a 60/120/300/600-second window, and an integer limit from 10 to 2000000000."
  }

  validation {
    condition = alltrue([for rate in [
      for r in values(var.rule) : r.statement.rate_based_statement
      if r.statement.rate_based_statement != null
      ] : rate.aggregate_key_type == "CUSTOM_KEYS" ?
      (length(rate.custom_key) >= 1 && length(rate.custom_key) <= 5) :
      length(rate.custom_key) == 0
    ])
    error_message = "CUSTOM_KEYS requires one to five custom keys; other aggregation types must not set custom_key."
  }

  validation {
    condition = alltrue(flatten([for rate in [
      for r in values(var.rule) : r.statement.rate_based_statement
      if r.statement.rate_based_statement != null
      ] : [for key in rate.custom_key :
      length([for name, value in key : name if value != null && value != false]) == 1
      ]
    ]))
    error_message = "Each custom_key must select exactly one key type."
  }

  validation {
    condition = alltrue([for rate in [
      for r in values(var.rule) : r.statement.rate_based_statement
      if r.statement.rate_based_statement != null
      ] : (rate.aggregate_key_type == "FORWARDED_IP" || anytrue([for key in rate.custom_key : key.forwarded_ip])) ?
      rate.forwarded_ip_config != null : rate.forwarded_ip_config == null
    ])
    error_message = "forwarded_ip_config must be set exactly when FORWARDED_IP aggregation or a forwarded_ip custom key is used."
  }

  validation {
    condition = alltrue([for rate in [
      for r in values(var.rule) : r.statement.rate_based_statement
      if r.statement.rate_based_statement != null
      ] : rate.forwarded_ip_config == null ? true :
      (length(trimspace(rate.forwarded_ip_config.header_name)) > 0 &&
      contains(["MATCH", "NO_MATCH"], rate.forwarded_ip_config.fallback_behavior))
    ])
    error_message = "Forwarded IP settings require a nonempty header name and MATCH or NO_MATCH fallback."
  }

  validation {
    condition = alltrue([for rate in [
      for r in values(var.rule) : r.statement.rate_based_statement
      if r.statement.rate_based_statement != null
      ] : rate.aggregate_key_type != "CONSTANT" || rate.scope_down_statement != null
    ])
    error_message = "CONSTANT aggregation requires scope_down_statement."
  }

  validation {
    condition = alltrue([for rate in [
      for r in values(var.rule) : r.statement.rate_based_statement
      if r.statement.rate_based_statement != null
      ] : rate.scope_down_statement == null ? true : try(
      length(keys(rate.scope_down_statement)) == 1 &&
      alltrue([for key in keys(rate.scope_down_statement) :
        contains(["ip_set_reference_statement", "not_statement", "geo_match_statement", "label_match_statement"], key)
      ]) &&
      alltrue([for value in values(rate.scope_down_statement) : value != null]),
      false
      )
    ])
    error_message = "Rate scope-down must contain exactly one nonnull supported statement: IP set, NOT IP set, geo, or label; unsupported statements are rejected."
  }
}

############################################
# Visibility Configuration
############################################

variable "visibility_config" {
  description = "Visibility configuration for the WAF ACL. metric_name defaults to the WAF name if not specified."
  type = object({
    cloudwatch_metrics_enabled = optional(bool, true)
    metric_name                = optional(string)
    sampled_requests_enabled   = optional(bool, true)
  })
  default = {
    cloudwatch_metrics_enabled = true
    metric_name                = null
    sampled_requests_enabled   = true
  }
}

############################################
# IP Sets Configuration
############################################

variable "ip_sets" {
  description = "Map of IP sets to create and manage alongside the WAF WebACL."
  type = map(object({
    name               = string
    description        = optional(string, "IP set created by WAF module")
    ip_address_version = optional(string, "IPV4")
    addresses          = list(string)
  }))
  default = {}
}

############################################
# ACL-Level Captcha and Challenge Configuration
############################################

variable "captcha_config" {
  description = "Specifies how AWS WAF should handle CAPTCHA evaluations at the Web ACL level."
  type = object({
    immunity_time_property = optional(object({
      immunity_time = optional(number, 300)
    }), { immunity_time = 300 })
  })
  default = null
}

variable "challenge_config" {
  description = "Specifies how AWS WAF should handle Challenge evaluations at the Web ACL level."
  type = object({
    immunity_time_property = optional(object({
      immunity_time = optional(number, 300)
    }), { immunity_time = 300 })
  })
  default = null
}

############################################
# Logging Configuration
############################################

variable "logging_configuration" {
  description = "WAF logging configuration. Set log_destination_configs to a list of Kinesis Firehose, CloudWatch Logs, or S3 ARNs. redacted_fields and logging_filter are optional."
  type = object({
    log_destination_configs = list(string)
    redacted_fields = optional(list(object({
      single_header = optional(object({ name = string }))
      uri_path      = optional(object({}))
      query_string  = optional(object({}))
      method        = optional(object({}))
    })), [])
    logging_filter = optional(object({
      default_behavior = string
      filter = list(object({
        behavior    = string
        requirement = string
        condition = list(object({
          action_condition     = optional(object({ action = string }))
          label_name_condition = optional(object({ label_name = string }))
        }))
      }))
    }))
  })
  default = null
}

############################################
# Association Configuration
############################################

variable "association_config" {
  description = "Specifies custom configurations for the associations between the web ACL and protected resources. Controls request body inspection size limits per resource type."
  type = object({
    request_body = optional(object({
      api_gateway = optional(object({
        default_size_inspection_limit = optional(string, "KB_16")
      }))
      app_runner_service = optional(object({
        default_size_inspection_limit = optional(string, "KB_16")
      }))
      cognito_user_pool = optional(object({
        default_size_inspection_limit = optional(string, "KB_16")
      }))
      verified_access_instance = optional(object({
        default_size_inspection_limit = optional(string, "KB_16")
      }))
    }))
  })
  default = null
}

variable "associate_with_resource" {
  description = "The ARN of the resource to associate with the web ACL. Supported resources include ALB, API Gateway REST API, AppSync GraphQL API, or Cognito user pool."
  type        = string
  default     = null
}
