mock_provider "aws" {
  mock_resource "aws_wafv2_web_acl" {
    defaults = {
      id  = "webacl-mock"
      arn = "arn:aws:wafv2:us-east-1:123456789012:regional/webacl/recovery/0123456789abcdef"
    }
  }
}

variables {
  name           = "recovery"
  default_action = "allow"
}

run "existing_empty_acl" {
  command = apply

  assert {
    condition     = length(aws_wafv2_web_acl.this.rule) == 0
    error_message = "The recovery fixture must start with an empty ACL."
  }
}

run "recover_inline_rate_limit" {
  command = plan

  variables {
    name = run.existing_empty_acl.waf_acl_name
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit                 = 100
            aggregate_key_type    = "IP"
            evaluation_window_sec = 300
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
    condition     = aws_wafv2_web_acl.this.id == "webacl-mock"
    error_message = "Adding the inline rule must retain the existing ACL identity."
  }

  assert {
    condition     = length(aws_wafv2_web_acl.this.rule) == 1
    error_message = "Recovery must install exactly one inline rule."
  }
}
