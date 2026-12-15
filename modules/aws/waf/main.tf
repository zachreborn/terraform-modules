############################
# Provider Configuration
############################
terraform {
  # optional() attributes in the rule input require Terraform/OpenTofu 1.3+.
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source = "hashicorp/aws"
      # ASN rate aggregation was added in AWS provider 6.5.0 (#43506).
      version = ">= 6.5.0"
    }
  }
}

############################
# Locals
############################
locals {
  visibility_metric_name = coalesce(var.visibility_config.metric_name, var.name)
}

############################
# IP Sets
############################

resource "aws_wafv2_ip_set" "this" {
  for_each = var.ip_sets

  name               = each.value.name
  description        = each.value.description
  scope              = var.scope
  ip_address_version = each.value.ip_address_version
  addresses          = each.value.addresses

  tags = merge(tomap({ Name = each.value.name }), var.tags)
}

############################
# WAF ACL
############################

resource "aws_wafv2_web_acl" "this" {
  name          = var.name
  scope         = var.scope # REGIONAL or CLOUDFRONT
  description   = var.description
  token_domains = var.token_domains

  dynamic "default_action" {
    for_each = [var.default_action]
    content {
      dynamic "allow" {
        for_each = default_action.value == "allow" ? [1] : []
        content {}
      }
      dynamic "block" {
        for_each = default_action.value == "block" ? [1] : []
        content {}
      }
    }
  }

  dynamic "custom_response_body" {
    for_each = var.custom_response_body
    content {
      key          = custom_response_body.key
      content      = custom_response_body.value.content
      content_type = custom_response_body.value.content_type
    }
  }

  dynamic "association_config" {
    for_each = var.association_config != null ? [var.association_config] : []
    content {
      dynamic "request_body" {
        for_each = association_config.value.request_body != null ? [association_config.value.request_body] : []
        content {
          dynamic "api_gateway" {
            for_each = request_body.value.api_gateway != null ? [request_body.value.api_gateway] : []
            content {
              default_size_inspection_limit = api_gateway.value.default_size_inspection_limit
            }
          }
          dynamic "app_runner_service" {
            for_each = request_body.value.app_runner_service != null ? [request_body.value.app_runner_service] : []
            content {
              default_size_inspection_limit = app_runner_service.value.default_size_inspection_limit
            }
          }
          dynamic "cognito_user_pool" {
            for_each = request_body.value.cognito_user_pool != null ? [request_body.value.cognito_user_pool] : []
            content {
              default_size_inspection_limit = cognito_user_pool.value.default_size_inspection_limit
            }
          }
          dynamic "verified_access_instance" {
            for_each = request_body.value.verified_access_instance != null ? [request_body.value.verified_access_instance] : []
            content {
              default_size_inspection_limit = verified_access_instance.value.default_size_inspection_limit
            }
          }
        }
      }
    }
  }

  dynamic "captcha_config" {
    for_each = var.captcha_config != null ? [var.captcha_config] : []
    content {
      immunity_time_property {
        immunity_time = captcha_config.value.immunity_time_property.immunity_time
      }
    }
  }

  dynamic "challenge_config" {
    for_each = var.challenge_config != null ? [var.challenge_config] : []
    content {
      immunity_time_property {
        immunity_time = challenge_config.value.immunity_time_property.immunity_time
      }
    }
  }

  dynamic "rule" {
    for_each = { for k, v in var.rule : v.name => v }
    content {
      name     = rule.value.name
      priority = rule.value.priority

      dynamic "action" {
        for_each = rule.value.action != null ? [rule.value.action] : []
        content {
          dynamic "allow" {
            for_each = action.value == "allow" ? [1] : []
            content {
              dynamic "custom_request_handling" {
                for_each = rule.value.custom_request_handling != null ? [rule.value.custom_request_handling] : []
                content {
                  dynamic "insert_header" {
                    for_each = custom_request_handling.value.insert_header
                    content {
                      name  = insert_header.value.name
                      value = insert_header.value.value
                    }
                  }
                }
              }
            }
          }
          dynamic "block" {
            for_each = action.value == "block" ? [1] : []
            content {}
          }
          dynamic "count" {
            for_each = action.value == "count" ? [1] : []
            content {
              dynamic "custom_request_handling" {
                for_each = rule.value.custom_request_handling != null ? [rule.value.custom_request_handling] : []
                content {
                  dynamic "insert_header" {
                    for_each = custom_request_handling.value.insert_header
                    content {
                      name  = insert_header.value.name
                      value = insert_header.value.value
                    }
                  }
                }
              }
            }
          }
          dynamic "captcha" {
            for_each = action.value == "captcha" ? [1] : []
            content {
              dynamic "custom_request_handling" {
                for_each = rule.value.custom_request_handling != null ? [rule.value.custom_request_handling] : []
                content {
                  dynamic "insert_header" {
                    for_each = custom_request_handling.value.insert_header
                    content {
                      name  = insert_header.value.name
                      value = insert_header.value.value
                    }
                  }
                }
              }
            }
          }
          dynamic "challenge" {
            for_each = action.value == "challenge" ? [1] : []
            content {
              dynamic "custom_request_handling" {
                for_each = rule.value.custom_request_handling != null ? [rule.value.custom_request_handling] : []
                content {
                  dynamic "insert_header" {
                    for_each = custom_request_handling.value.insert_header
                    content {
                      name  = insert_header.value.name
                      value = insert_header.value.value
                    }
                  }
                }
              }
            }
          }
        }
      }

      dynamic "override_action" {
        for_each = rule.value.override_action != null ? [rule.value.override_action] : []
        content {
          dynamic "none" {
            for_each = override_action.value == "none" ? [1] : []
            content {}
          }
          dynamic "count" {
            for_each = override_action.value == "count" ? [1] : []
            content {}
          }
        }
      }

      statement {
        dynamic "rate_based_statement" {
          for_each = rule.value.statement.rate_based_statement != null ? [rule.value.statement.rate_based_statement] : []
          content {
            aggregate_key_type    = rate_based_statement.value.aggregate_key_type
            evaluation_window_sec = rate_based_statement.value.evaluation_window_sec
            limit                 = rate_based_statement.value.limit
            dynamic "forwarded_ip_config" {
              for_each = rate_based_statement.value.forwarded_ip_config != null ? [rate_based_statement.value.forwarded_ip_config] : []
              content {
                header_name       = forwarded_ip_config.value.header_name
                fallback_behavior = forwarded_ip_config.value.fallback_behavior
              }
            }
            dynamic "custom_key" {
              for_each = rate_based_statement.value.custom_key
              content {
                dynamic "asn" {
                  for_each = custom_key.value.asn ? [1] : []
                  content {}
                }
                dynamic "forwarded_ip" {
                  for_each = custom_key.value.forwarded_ip ? [1] : []
                  content {}
                }
                dynamic "http_method" {
                  for_each = custom_key.value.http_method ? [1] : []
                  content {}
                }
                dynamic "ip" {
                  for_each = custom_key.value.ip ? [1] : []
                  content {}
                }
                dynamic "cookie" {
                  for_each = custom_key.value.cookie != null ? [custom_key.value.cookie] : []
                  content {
                    name = cookie.value.name
                    dynamic "text_transformation" {
                      for_each = cookie.value.text_transformation
                      content {
                        priority = text_transformation.value.priority
                        type     = text_transformation.value.type
                      }
                    }
                  }
                }
                dynamic "header" {
                  for_each = custom_key.value.header != null ? [custom_key.value.header] : []
                  content {
                    name = header.value.name
                    dynamic "text_transformation" {
                      for_each = header.value.text_transformation
                      content {
                        priority = text_transformation.value.priority
                        type     = text_transformation.value.type
                      }
                    }
                  }
                }
                dynamic "ja3_fingerprint" {
                  for_each = custom_key.value.ja3_fingerprint != null ? [custom_key.value.ja3_fingerprint] : []
                  content {
                    fallback_behavior = ja3_fingerprint.value.fallback_behavior
                  }
                }
                dynamic "ja4_fingerprint" {
                  for_each = custom_key.value.ja4_fingerprint != null ? [custom_key.value.ja4_fingerprint] : []
                  content {
                    fallback_behavior = ja4_fingerprint.value.fallback_behavior
                  }
                }
                dynamic "label_namespace" {
                  for_each = custom_key.value.label_namespace != null ? [custom_key.value.label_namespace] : []
                  content {
                    namespace = label_namespace.value.namespace
                  }
                }
                dynamic "query_argument" {
                  for_each = custom_key.value.query_argument != null ? [custom_key.value.query_argument] : []
                  content {
                    name = query_argument.value.name
                    dynamic "text_transformation" {
                      for_each = query_argument.value.text_transformation
                      content {
                        priority = text_transformation.value.priority
                        type     = text_transformation.value.type
                      }
                    }
                  }
                }
                dynamic "query_string" {
                  for_each = custom_key.value.query_string != null ? [custom_key.value.query_string] : []
                  content {
                    dynamic "text_transformation" {
                      for_each = query_string.value.text_transformation
                      content {
                        priority = text_transformation.value.priority
                        type     = text_transformation.value.type
                      }
                    }
                  }
                }
                dynamic "uri_path" {
                  for_each = custom_key.value.uri_path != null ? [custom_key.value.uri_path] : []
                  content {
                    dynamic "text_transformation" {
                      for_each = uri_path.value.text_transformation
                      content {
                        priority = text_transformation.value.priority
                        type     = text_transformation.value.type
                      }
                    }
                  }
                }
              }
            }
            dynamic "scope_down_statement" {
              for_each = rate_based_statement.value.scope_down_statement != null ? [rate_based_statement.value.scope_down_statement] : []
              content {
                dynamic "ip_set_reference_statement" {
                  for_each = try(scope_down_statement.value.ip_set_reference_statement, null) != null ? [scope_down_statement.value.ip_set_reference_statement] : []
                  content {
                    arn = ip_set_reference_statement.value.arn
                  }
                }
                dynamic "label_match_statement" {
                  for_each = try(scope_down_statement.value.label_match_statement, null) != null ? [scope_down_statement.value.label_match_statement] : []
                  content {
                    key   = label_match_statement.value.key
                    scope = label_match_statement.value.scope
                  }
                }
                dynamic "geo_match_statement" {
                  for_each = try(scope_down_statement.value.geo_match_statement, null) != null ? [scope_down_statement.value.geo_match_statement] : []
                  content {
                    country_codes = geo_match_statement.value.country_codes
                    dynamic "forwarded_ip_config" {
                      for_each = try(geo_match_statement.value.forwarded_ip_config, null) != null ? [geo_match_statement.value.forwarded_ip_config] : []
                      content {
                        header_name       = forwarded_ip_config.value.header_name
                        fallback_behavior = forwarded_ip_config.value.fallback_behavior
                      }
                    }
                  }
                }
                dynamic "not_statement" {
                  for_each = try(scope_down_statement.value.not_statement, null) != null ? [scope_down_statement.value.not_statement] : []
                  content {
                    statement {
                      ip_set_reference_statement {
                        arn = not_statement.value.ip_set_reference_statement.arn
                      }
                    }
                  }
                }
              }
            }
          }
        }

        dynamic "managed_rule_group_statement" {
          for_each = rule.value.statement.managed_rule_group_statement != null ? [rule.value.statement.managed_rule_group_statement] : []
          content {
            name        = managed_rule_group_statement.value.name
            vendor_name = managed_rule_group_statement.value.vendor_name

            dynamic "rule_action_override" {
              for_each = coalesce(managed_rule_group_statement.value.rule_action_overrides, [])
              content {
                name = rule_action_override.value
                action_to_use {
                  count {}
                }
              }
            }
          }
        }

        dynamic "not_statement" {
          for_each = rule.value.statement.not_statement != null ? [rule.value.statement.not_statement] : []
          content {
            statement {
              ip_set_reference_statement {
                arn = not_statement.value.ip_set_reference_statement.arn
              }
            }
          }
        }

        dynamic "ip_set_reference_statement" {
          for_each = rule.value.statement.ip_set_reference_statement != null ? [rule.value.statement.ip_set_reference_statement] : []
          content {
            arn = ip_set_reference_statement.value.arn
          }
        }
      }

      dynamic "captcha_config" {
        for_each = try(rule.value.captcha_config, null) != null ? [rule.value.captcha_config] : []
        content {
          immunity_time_property {
            immunity_time = captcha_config.value.immunity_time_property.immunity_time
          }
        }
      }

      dynamic "challenge_config" {
        for_each = try(rule.value.challenge_config, null) != null ? [rule.value.challenge_config] : []
        content {
          immunity_time_property {
            immunity_time = challenge_config.value.immunity_time_property.immunity_time
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = rule.value.visibility_config.cloudwatch_metrics_enabled
        metric_name                = rule.value.visibility_config.metric_name
        sampled_requests_enabled   = rule.value.visibility_config.sampled_requests_enabled
      }
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = var.visibility_config.cloudwatch_metrics_enabled
    metric_name                = local.visibility_metric_name
    sampled_requests_enabled   = var.visibility_config.sampled_requests_enabled
  }

  tags = merge(tomap({ Name = var.name }), var.tags)

}

############################
# WAF Association
############################

resource "aws_wafv2_web_acl_association" "this" {
  count = var.associate_with_resource != null ? 1 : 0

  resource_arn = var.associate_with_resource
  web_acl_arn  = aws_wafv2_web_acl.this.arn
}

############################
# WAF Logging
############################

resource "aws_wafv2_web_acl_logging_configuration" "this" {
  count = var.logging_configuration != null ? 1 : 0

  log_destination_configs = var.logging_configuration.log_destination_configs
  resource_arn            = aws_wafv2_web_acl.this.arn

  dynamic "redacted_fields" {
    for_each = var.logging_configuration.redacted_fields
    content {
      dynamic "single_header" {
        for_each = redacted_fields.value.single_header != null ? [redacted_fields.value.single_header] : []
        content {
          name = single_header.value.name
        }
      }
      dynamic "uri_path" {
        for_each = redacted_fields.value.uri_path != null ? [1] : []
        content {}
      }
      dynamic "query_string" {
        for_each = redacted_fields.value.query_string != null ? [1] : []
        content {}
      }
      dynamic "method" {
        for_each = redacted_fields.value.method != null ? [1] : []
        content {}
      }
    }
  }

  dynamic "logging_filter" {
    for_each = var.logging_configuration.logging_filter != null ? [var.logging_configuration.logging_filter] : []
    content {
      default_behavior = logging_filter.value.default_behavior
      dynamic "filter" {
        for_each = logging_filter.value.filter
        content {
          behavior    = filter.value.behavior
          requirement = filter.value.requirement
          dynamic "condition" {
            for_each = filter.value.condition
            content {
              dynamic "action_condition" {
                for_each = condition.value.action_condition != null ? [condition.value.action_condition] : []
                content {
                  action = action_condition.value.action
                }
              }
              dynamic "label_name_condition" {
                for_each = condition.value.label_name_condition != null ? [condition.value.label_name_condition] : []
                content {
                  label_name = label_name_condition.value.label_name
                }
              }
            }
          }
        }
      }
    }
  }
}
