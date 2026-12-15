mock_provider "aws" {
  mock_resource "aws_wafv2_web_acl" {
    defaults = {
      id  = "webacl-mock"
      arn = "arn:aws:wafv2:us-east-1:123456789012:regional/webacl/example-acl/0123456789abcdef"
    }
  }
}

run "empty_acl_outputs" {
  command = apply
  variables {
    name = "empty-acl"
  }
  assert {
    condition     = length(aws_wafv2_web_acl.this.rule) == 0
    error_message = "empty_acl_outputs contract failed."
  }
  assert {
    condition     = output.waf_acl_id == "webacl-mock"
    error_message = "empty_acl_outputs contract failed."
  }
  assert {
    condition     = output.association_id == null
    error_message = "empty_acl_outputs contract failed."
  }
  assert {
    condition     = output.associated_resource_arn == null
    error_message = "empty_acl_outputs contract failed."
  }
  assert {
    condition     = output.logging_configuration_id == null
    error_message = "empty_acl_outputs contract failed."
  }
  assert {
    condition     = length(output.ip_sets) == 0
    error_message = "empty_acl_outputs contract failed."
  }
  assert {
    condition     = one(aws_wafv2_web_acl.this.visibility_config).metric_name == "empty-acl"
    error_message = "empty_acl_outputs contract failed."
  }
}

run "cloudfront_with_full_optional_config" {
  command = apply
  variables {
    name           = "cloudfront-acl"
    scope          = "CLOUDFRONT"
    default_action = "allow"
    tags = {
      Team = "platform"
    }
    token_domains = ["example.com"]
    captcha_config = {
      immunity_time_property = {
        immunity_time = 120
      }
    }
    challenge_config = {
      immunity_time_property = {
        immunity_time = 90
      }
    }
    association_config = {
      request_body = {
        api_gateway = {
          default_size_inspection_limit = "KB_32"
        }
        app_runner_service = {
          default_size_inspection_limit = "KB_32"
        }
        cognito_user_pool = {
          default_size_inspection_limit = "KB_32"
        }
        verified_access_instance = {
          default_size_inspection_limit = "KB_32"
        }
      }
    }
    associate_with_resource = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/example/0123456789abcdef"
    logging_configuration = {
      log_destination_configs = ["arn:aws:logs:us-east-1:123456789012:log-group:aws-waf-logs-example"]
      redacted_fields = [{
        single_header = {
          name = "authorization"
        }
        }, {
        uri_path = {
        }
        }, {
        query_string = {
        }
        }, {
        method = {
        }
      }]
      logging_filter = {
        default_behavior = "DROP"
        filter = [{
          behavior    = "KEEP"
          requirement = "MEETS_ANY"
          condition = [{
            action_condition = {
              action = "BLOCK"
            }
            }, {
            label_name_condition = {
              label_name = "test:label"
            }
          }]
        }]
      }
    }
  }
  assert {
    condition     = aws_wafv2_web_acl.this.scope == "CLOUDFRONT"
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
  assert {
    condition     = aws_wafv2_web_acl.this.tags["Name"] == "cloudfront-acl"
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
  assert {
    condition     = aws_wafv2_web_acl.this.tags["Team"] == "platform"
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
  assert {
    condition     = one(aws_wafv2_web_acl.this.captcha_config).immunity_time_property[0].immunity_time == 120
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
  assert {
    condition     = one(aws_wafv2_web_acl.this.challenge_config).immunity_time_property[0].immunity_time == 90
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
  assert {
    condition     = length(aws_wafv2_web_acl_association.this) == 1
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
  assert {
    condition     = output.associated_resource_arn == aws_wafv2_web_acl_association.this[0].resource_arn
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
  assert {
    condition     = output.association_id == aws_wafv2_web_acl_association.this[0].id
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
  assert {
    condition     = output.logging_configuration_id == aws_wafv2_web_acl_logging_configuration.this[0].id
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
  assert {
    condition     = length(aws_wafv2_web_acl_logging_configuration.this[0].redacted_fields) == 4
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
  assert {
    condition     = length(one(aws_wafv2_web_acl_logging_configuration.this[0].logging_filter).filter) == 1
    error_message = "cloudfront_with_full_optional_config contract failed."
  }
}

run "rejects_invalid_scope" {
  command = plan
  variables {
    name  = "test"
    scope = "INVALID"
  }
  expect_failures = [var.scope]
}

run "rejects_invalid_default_action" {
  command = plan
  variables {
    name           = "test"
    default_action = "count"
  }
  expect_failures = [var.default_action]
}

run "rejects_invalid_response_type" {
  command = plan
  variables {
    name = "test"
    custom_response_body = {
      bad = {
        content      = "test"
        content_type = "INVALID"
      }
    }
  }
  expect_failures = [var.custom_response_body]
}

run "custom_response_body_and_ip_outputs" {
  command = apply
  variables {
    name = "custom-acl"
    custom_response_body = {
      denied = {
        content      = "denied"
        content_type = "TEXT_PLAIN"
      }
    }
    ip_sets = {
      blocked = {
        name      = "blocked"
        addresses = ["192.0.2.0/24"]
      }
    }
  }
  assert {
    condition     = one(aws_wafv2_web_acl.this.custom_response_body).content == "denied"
    error_message = "custom_response_body_and_ip_outputs contract failed."
  }
  assert {
    condition     = length(output.ip_sets) == 1
    error_message = "custom_response_body_and_ip_outputs contract failed."
  }
  assert {
    condition     = output.ip_sets["blocked"].name == "blocked"
    error_message = "custom_response_body_and_ip_outputs contract failed."
  }
  assert {
    condition     = output.ip_sets["blocked"].id == aws_wafv2_ip_set.this["blocked"].id
    error_message = "custom_response_body_and_ip_outputs contract failed."
  }
}
