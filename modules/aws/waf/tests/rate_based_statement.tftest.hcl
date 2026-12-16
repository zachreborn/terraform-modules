mock_provider "aws" {}

variables {
  name = "rate-limit-test"
  rule = {
    input_key = {
      name     = "api-rate-limit"
      priority = 1
      action   = "block"
      statement = {
        rate_based_statement = {
          limit = 100
        }
      }
      visibility_config = {
        cloudwatch_metrics_enabled = true
        metric_name                = "api-rate-limit"
        sampled_requests_enabled   = true
      }
    }
  }
}

run "source_ip_defaults_preserve_standalone_rule_address" {
  command = plan

  assert {
    condition = (
      length(aws_wafv2_web_acl_rule.this) == 1 &&
      aws_wafv2_web_acl_rule.this["api-rate-limit"].name == "api-rate-limit" &&
      one(one(aws_wafv2_web_acl_rule.this["api-rate-limit"].statement).rate_based_statement).limit == 100 &&
      one(one(aws_wafv2_web_acl_rule.this["api-rate-limit"].statement).rate_based_statement).aggregate_key_type == "IP" &&
      one(one(aws_wafv2_web_acl_rule.this["api-rate-limit"].statement).rate_based_statement).evaluation_window_sec == 300
    )
    error_message = "The rate rule must stay keyed by its name and use source-IP aggregation over 300 seconds."
  }

  assert {
    condition     = length(one(aws_wafv2_web_acl.this.default_action).block) == 1
    error_message = "Adding a rate rule must not change the default block action."
  }

  assert {
    condition = (
      length(aws_wafv2_web_acl_rule.this["api-rate-limit"].captcha_config) == 0 &&
      length(aws_wafv2_web_acl_rule.this["api-rate-limit"].challenge_config) == 0
    )
    error_message = "A rate rule must not introduce implicit CAPTCHA or challenge configuration."
  }
}

run "all_supported_windows_and_limit_boundaries" {
  command = plan

  variables {
    default_action = "allow"
    rule = {
      for index, window in [60, 120, 300, 600] : "window-${window}" => {
        name     = "window-${window}"
        priority = index
        action   = index == 0 ? "count" : "block"
        statement = {
          rate_based_statement = {
            limit                 = index == 0 ? 10 : 2000000000
            aggregate_key_type    = "IP"
            evaluation_window_sec = window
          }
        }
        visibility_config = {
          cloudwatch_metrics_enabled = true
          metric_name                = "window-${window}"
          sampled_requests_enabled   = true
        }
      }
    }
  }

  assert {
    condition = alltrue([
      for index, window in [60, 120, 300, 600] :
      one(one(aws_wafv2_web_acl_rule.this["window-${window}"].statement).rate_based_statement).evaluation_window_sec == window &&
      one(one(aws_wafv2_web_acl_rule.this["window-${window}"].statement).rate_based_statement).limit == (index == 0 ? 10 : 2000000000)
    ])
    error_message = "All supported windows and both limit boundaries must round-trip."
  }

  assert {
    condition = (
      length(one(aws_wafv2_web_acl.this.default_action).allow) == 1 &&
      length(one(aws_wafv2_web_acl_rule.this["window-60"].action).count) == 1 &&
      length(one(aws_wafv2_web_acl_rule.this["window-300"].action).block) == 1
    )
    error_message = "Explicit default allow and rate-rule count/block actions must be preserved."
  }
}

run "legacy_rule_omits_rate_statement" {
  command = plan

  variables {
    rule = {
      legacy_key = {
        name     = "legacy-ip-rule"
        priority = 1
        action   = "allow"
        statement = {
          ip_set_reference_statement = {
            arn = "arn:aws:wafv2:us-east-1:123456789012:regional/ipset/allowlist/0123456789abcdef"
          }
        }
        visibility_config = {
          cloudwatch_metrics_enabled = true
          metric_name                = "legacy-ip-rule"
          sampled_requests_enabled   = true
        }
      }
    }
  }

  assert {
    condition = (
      length(aws_wafv2_web_acl_rule.this) == 1 &&
      length(one(aws_wafv2_web_acl_rule.this["legacy-ip-rule"].statement).rate_based_statement) == 0 &&
      one(one(aws_wafv2_web_acl_rule.this["legacy-ip-rule"].statement).ip_set_reference_statement).arn == var.rule["legacy_key"].statement.ip_set_reference_statement.arn
    )
    error_message = "Legacy rules must keep their name-based addresses and original statement without a rate statement."
  }
}

run "empty_rules_remain_empty" {
  command = plan

  variables {
    rule = {}
  }

  assert {
    condition     = length(aws_wafv2_web_acl_rule.this) == 0
    error_message = "No standalone rule may be added when the caller supplies no rules."
  }
}

run "reject_limit_below_minimum" {
  command = plan

  variables {
    rule = {
      invalid = merge(jsondecode(file("tests/fixtures/rate_rule.json")), {
        statement = { rate_based_statement = { limit = 9 } }
      })
    }
  }

  expect_failures = [var.rule]
}

run "reject_null_limit" {
  command = plan

  variables {
    rule = {
      invalid = merge(jsondecode(file("tests/fixtures/rate_rule.json")), {
        statement = { rate_based_statement = { limit = null } }
      })
    }
  }

  expect_failures = [var.rule]
}

run "reject_limit_above_maximum" {
  command = plan

  variables {
    rule = {
      invalid = merge(jsondecode(file("tests/fixtures/rate_rule.json")), {
        statement = { rate_based_statement = { limit = 2000000001 } }
      })
    }
  }

  expect_failures = [var.rule]
}

run "reject_fractional_limit" {
  command = plan

  variables {
    rule = {
      invalid = merge(jsondecode(file("tests/fixtures/rate_rule.json")), {
        statement = { rate_based_statement = { limit = 10.5 } }
      })
    }
  }

  expect_failures = [var.rule]
}

run "reject_unsupported_aggregation" {
  command = plan

  variables {
    rule = {
      invalid = merge(jsondecode(file("tests/fixtures/rate_rule.json")), {
        statement = { rate_based_statement = { limit = 100, aggregate_key_type = "FORWARDED_IP" } }
      })
    }
  }

  expect_failures = [var.rule]
}

run "reject_unsupported_window" {
  command = plan

  variables {
    rule = {
      invalid = merge(jsondecode(file("tests/fixtures/rate_rule.json")), {
        statement = { rate_based_statement = { limit = 100, evaluation_window_sec = 30 } }
      })
    }
  }

  expect_failures = [var.rule]
}

run "reject_second_statement" {
  command = plan

  variables {
    rule = {
      invalid = merge(jsondecode(file("tests/fixtures/rate_rule.json")), {
        statement = {
          rate_based_statement = { limit = 100 }
          ip_set_reference_statement = {
            arn = "arn:aws:wafv2:us-east-1:123456789012:regional/ipset/allowlist/0123456789abcdef"
          }
        }
      })
    }
  }

  expect_failures = [var.rule]
}

run "reject_override_action" {
  command = plan

  variables {
    rule = {
      invalid = merge(jsondecode(file("tests/fixtures/rate_rule.json")), { override_action = "none" })
    }
  }

  expect_failures = [var.rule]
}

run "reject_missing_action" {
  command = plan

  variables {
    rule = {
      invalid = merge(jsondecode(file("tests/fixtures/rate_rule.json")), { action = null })
    }
  }

  expect_failures = [var.rule]
}
