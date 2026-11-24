mock_provider "aws" {
  mock_resource "aws_wafv2_web_acl" {
    defaults = {
      arn = "arn:aws:wafv2:us-east-1:123456789012:regional/webacl/example/0123456789abcdef"
    }
  }
}

variables {
  name = "preserved-features"
}

run "negated_ip_reference" {
  command = plan
  variables {
    rule = {
      outside = {
        name     = "outside"
        priority = 1
        action   = "block"
        statement = {
          not_statement = {
            ip_set_reference_statement = {
              arn = "arn:aws:wafv2:us-east-1:123456789012:regional/ipset/example/0123456789abcdef"
            }
          }
        }
        visibility_config = {
          cloudwatch_metrics_enabled = true
          metric_name                = "outside"
          sampled_requests_enabled   = true
        }
      }
    }
  }
  assert {
    condition     = one(one(one(one(aws_wafv2_web_acl.this.rule).statement).not_statement).statement).ip_set_reference_statement[0].arn == "arn:aws:wafv2:us-east-1:123456789012:regional/ipset/example/0123456789abcdef"
    error_message = "Negated IP-set references must retain their ARN and NOT wrapper."
  }
}

run "managed_group_count_overrides" {
  command = plan
  variables {
    rule = {
      common = {
        name            = "common"
        priority        = 1
        override_action = "count"
        statement = {
          managed_rule_group_statement = {
            name                  = "AWSManagedRulesCommonRuleSet"
            vendor_name           = "AWS"
            rule_action_overrides = ["SizeRestrictions_BODY", "NoUserAgent_HEADER"]
          }
        }
        visibility_config = {
          cloudwatch_metrics_enabled = true
          metric_name                = "common"
          sampled_requests_enabled   = true
        }
      }
    }
  }
  assert {
    condition     = length(one(one(one(aws_wafv2_web_acl.this.rule).statement).managed_rule_group_statement).rule_action_override) == 2
    error_message = "Both managed-rule count overrides must be preserved."
  }
  assert {
    condition = alltrue([
      for override in one(one(one(aws_wafv2_web_acl.this.rule).statement).managed_rule_group_statement).rule_action_override :
      length(one(override.action_to_use).count) == 1
    ])
    error_message = "Each managed override must still select the count action."
  }
  assert {
    condition     = length(one(one(aws_wafv2_web_acl.this.rule).override_action).count) == 1
    error_message = "The rule-group override action must remain count."
  }
}

run "logging_without_redaction_or_filter" {
  command = plan
  variables {
    logging_configuration = {
      log_destination_configs = ["arn:aws:logs:us-east-1:123456789012:log-group:aws-waf-logs-example"]
    }
  }
  assert {
    condition     = length(aws_wafv2_web_acl_logging_configuration.this[0].redacted_fields) == 0
    error_message = "Omitted redaction fields must remain absent."
  }
  assert {
    condition     = length(aws_wafv2_web_acl_logging_configuration.this[0].logging_filter) == 0
    error_message = "Omitted logging filters must remain absent."
  }
}

run "geo_scope_without_forwarded_header" {
  command = plan
  variables {
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
            scope_down_statement = {
              geo_match_statement = {
                country_codes = ["US"]
              }
            }
          }
        }
        visibility_config = {
          cloudwatch_metrics_enabled = true
          metric_name                = "rate"
          sampled_requests_enabled   = true
        }
      }
    }
  }
  assert {
    condition     = length(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).scope_down_statement).geo_match_statement).forwarded_ip_config) == 0
    error_message = "Geo scope-down must not invent forwarded-IP configuration."
  }
}
