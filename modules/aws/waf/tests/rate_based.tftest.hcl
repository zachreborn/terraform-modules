mock_provider "aws" {
  mock_resource "aws_wafv2_web_acl" {
    defaults = {
      id  = "webacl-mock"
      arn = "arn:aws:wafv2:us-east-1:123456789012:regional/webacl/example-acl/0123456789abcdef"
    }
  }
}

run "ip_defaults" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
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
    condition     = one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).limit == 100
    error_message = "ip_defaults contract failed."
  }
  assert {
    condition     = one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).evaluation_window_sec == 300
    error_message = "ip_defaults contract failed."
  }
  assert {
    condition     = one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).aggregate_key_type == "IP"
    error_message = "ip_defaults contract failed."
  }
  assert {
    condition     = length(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key) == 0
    error_message = "ip_defaults contract failed."
  }
  assert {
    condition     = length(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).forwarded_ip_config) == 0
    error_message = "ip_defaults contract failed."
  }
  assert {
    condition     = length(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).scope_down_statement) == 0
    error_message = "ip_defaults contract failed."
  }
  assert {
    condition     = length(one(one(aws_wafv2_web_acl.this.rule).action).block) == 1
    error_message = "ip_defaults contract failed."
  }
}

run "window_60" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit                 = 100
            evaluation_window_sec = 60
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
    condition     = one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).evaluation_window_sec == 60
    error_message = "window_60 contract failed."
  }
}

run "window_120" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit                 = 100
            evaluation_window_sec = 120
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
    condition     = one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).evaluation_window_sec == 120
    error_message = "window_120 contract failed."
  }
}

run "window_600" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit                 = 100
            evaluation_window_sec = 600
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
    condition     = one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).evaluation_window_sec == 600
    error_message = "window_600 contract failed."
  }
}

run "forwarded_ip" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "FORWARDED_IP"
            forwarded_ip_config = {
              header_name       = "X-Forwarded-For"
              fallback_behavior = "NO_MATCH"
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
    condition     = one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).forwarded_ip_config).header_name == "X-Forwarded-For"
    error_message = "forwarded_ip contract failed."
  }
}

run "custom_asn" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              asn = true
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).asn) == 1
    error_message = "custom_asn contract failed."
  }
}

run "custom_ip" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              ip = true
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).ip) == 1
    error_message = "custom_ip contract failed."
  }
}

run "custom_http_method" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              http_method = true
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).http_method) == 1
    error_message = "custom_http_method contract failed."
  }
}

run "custom_forwarded_ip" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              forwarded_ip = true
            }]
            forwarded_ip_config = {
              header_name       = "X-Forwarded-For"
              fallback_behavior = "NO_MATCH"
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).forwarded_ip) == 1
    error_message = "custom_forwarded_ip contract failed."
  }
}

run "custom_cookie" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              cookie = {
                name = "session"
                text_transformation = [{
                  priority = 0
                  type     = "NONE"
                }]
              }
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).cookie) == 1
    error_message = "custom_cookie contract failed."
  }
  assert {
    condition     = one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).cookie).name == "session"
    error_message = "custom_cookie contract failed."
  }
  assert {
    condition     = one(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).cookie).text_transformation).priority == 0
    error_message = "custom_cookie contract failed."
  }
  assert {
    condition     = one(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).cookie).text_transformation).type == "NONE"
    error_message = "custom_cookie contract failed."
  }
}

run "custom_header" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              header = {
                name = "x-client"
                text_transformation = [{
                  priority = 0
                  type     = "LOWERCASE"
                }]
              }
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).header) == 1
    error_message = "custom_header contract failed."
  }
  assert {
    condition     = one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).header).name == "x-client"
    error_message = "custom_header contract failed."
  }
  assert {
    condition     = one(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).header).text_transformation).priority == 0
    error_message = "custom_header contract failed."
  }
  assert {
    condition     = one(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).header).text_transformation).type == "LOWERCASE"
    error_message = "custom_header contract failed."
  }
}

run "custom_query_argument" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              query_argument = {
                name = "client"
                text_transformation = [{
                  priority = 0
                  type     = "NONE"
                }]
              }
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).query_argument) == 1
    error_message = "custom_query_argument contract failed."
  }
  assert {
    condition     = one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).query_argument).name == "client"
    error_message = "custom_query_argument contract failed."
  }
  assert {
    condition     = one(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).query_argument).text_transformation).priority == 0
    error_message = "custom_query_argument contract failed."
  }
  assert {
    condition     = one(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).query_argument).text_transformation).type == "NONE"
    error_message = "custom_query_argument contract failed."
  }
}

run "custom_query_string" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              query_string = {
                text_transformation = [{
                  priority = 0
                  type     = "NONE"
                }]
              }
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).query_string) == 1
    error_message = "custom_query_string contract failed."
  }
  assert {
    condition     = one(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).query_string).text_transformation).priority == 0
    error_message = "custom_query_string contract failed."
  }
  assert {
    condition     = one(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).query_string).text_transformation).type == "NONE"
    error_message = "custom_query_string contract failed."
  }
}

run "custom_uri_path" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              uri_path = {
                text_transformation = [{
                  priority = 0
                  type     = "LOWERCASE"
                }]
              }
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).uri_path) == 1
    error_message = "custom_uri_path contract failed."
  }
  assert {
    condition     = one(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).uri_path).text_transformation).priority == 0
    error_message = "custom_uri_path contract failed."
  }
  assert {
    condition     = one(one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).uri_path).text_transformation).type == "LOWERCASE"
    error_message = "custom_uri_path contract failed."
  }
}

run "custom_label_namespace" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              label_namespace = {
                namespace = "awswaf:123456789012:webacl:example:"
              }
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).label_namespace) == 1
    error_message = "custom_label_namespace contract failed."
  }
  assert {
    condition     = one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).label_namespace).namespace == "awswaf:123456789012:webacl:example:"
    error_message = "custom_label_namespace contract failed."
  }
}

run "custom_ja3_fingerprint" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              ja3_fingerprint = {
                fallback_behavior = "MATCH"
              }
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).ja3_fingerprint) == 1
    error_message = "custom_ja3_fingerprint contract failed."
  }
  assert {
    condition     = one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).ja3_fingerprint).fallback_behavior == "MATCH"
    error_message = "custom_ja3_fingerprint contract failed."
  }
}

run "custom_ja4_fingerprint" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              ja4_fingerprint = {
                fallback_behavior = "NO_MATCH"
              }
            }]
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).ja4_fingerprint) == 1
    error_message = "custom_ja4_fingerprint contract failed."
  }
  assert {
    condition     = one(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key).ja4_fingerprint).fallback_behavior == "NO_MATCH"
    error_message = "custom_ja4_fingerprint contract failed."
  }
}

run "multiple_custom_keys" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              ip = true
              }, {
              http_method = true
            }]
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
    condition     = length(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).custom_key) == 2
    error_message = "multiple_custom_keys contract failed."
  }
}

run "constant_scoped_ip_set_reference_statement" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CONSTANT"
            scope_down_statement = {
              ip_set_reference_statement = {
                arn = "arn:aws:wafv2:us-east-1:123456789012:regional/ipset/example-ipset/0123456789abcdef"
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).scope_down_statement).ip_set_reference_statement) == 1
    error_message = "constant_scoped_ip_set_reference_statement contract failed."
  }
}

run "constant_scoped_not_statement" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CONSTANT"
            scope_down_statement = {
              not_statement = {
                ip_set_reference_statement = {
                  arn = "arn:aws:wafv2:us-east-1:123456789012:regional/ipset/example-ipset/0123456789abcdef"
                }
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).scope_down_statement).not_statement) == 1
    error_message = "constant_scoped_not_statement contract failed."
  }
}

run "constant_scoped_geo_match_statement" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CONSTANT"
            scope_down_statement = {
              geo_match_statement = {
                country_codes = ["US"]
                forwarded_ip_config = {
                  header_name       = "X-Forwarded-For"
                  fallback_behavior = "NO_MATCH"
                }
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).scope_down_statement).geo_match_statement) == 1
    error_message = "constant_scoped_geo_match_statement contract failed."
  }
}

run "constant_scoped_label_match_statement" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CONSTANT"
            scope_down_statement = {
              label_match_statement = {
                key   = "example:label"
                scope = "LABEL"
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
    condition     = length(one(one(one(one(aws_wafv2_web_acl.this.rule).statement).rate_based_statement).scope_down_statement).label_match_statement) == 1
    error_message = "constant_scoped_label_match_statement contract failed."
  }
}

run "rejects_bad_aggregation" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "INVALID"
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
  expect_failures = [var.rule]
}

run "rejects_bad_window" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit                 = 100
            evaluation_window_sec = 30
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
  expect_failures = [var.rule]
}

run "rejects_small_limit" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 9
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
  expect_failures = [var.rule]
}

run "rejects_large_limit" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 2000000001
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
  expect_failures = [var.rule]
}

run "rejects_fractional_limit" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100.5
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
  expect_failures = [var.rule]
}

run "rejects_custom_without_keys" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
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
  expect_failures = [var.rule]
}

run "rejects_too_many_keys" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              ip = true
              }, {
              ip = true
              }, {
              ip = true
              }, {
              ip = true
              }, {
              ip = true
              }, {
              ip = true
            }]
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
  expect_failures = [var.rule]
}

run "rejects_keys_with_ip_aggregation" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
            custom_key = [{
              ip = true
            }]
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
  expect_failures = [var.rule]
}

run "rejects_empty_custom_key" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
            }]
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
  expect_failures = [var.rule]
}

run "rejects_multiple_key_types" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              ip          = true
              http_method = true
            }]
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
  expect_failures = [var.rule]
}

run "rejects_missing_forwarded_config" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "FORWARDED_IP"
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
  expect_failures = [var.rule]
}

run "rejects_missing_forwarded_custom_config" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CUSTOM_KEYS"
            custom_key = [{
              forwarded_ip = true
            }]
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
  expect_failures = [var.rule]
}

run "rejects_unexpected_forwarded_config" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
            forwarded_ip_config = {
              header_name       = "X-Forwarded-For"
              fallback_behavior = "NO_MATCH"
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
  expect_failures = [var.rule]
}

run "rejects_bad_forwarded_fallback" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "FORWARDED_IP"
            forwarded_ip_config = {
              header_name       = "x-ip"
              fallback_behavior = "INVALID"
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
  expect_failures = [var.rule]
}

run "rejects_empty_forwarded_header" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "FORWARDED_IP"
            forwarded_ip_config = {
              header_name       = " "
              fallback_behavior = "MATCH"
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
  expect_failures = [var.rule]
}

run "rejects_constant_without_scope" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit              = 100
            aggregate_key_type = "CONSTANT"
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
  expect_failures = [var.rule]
}

run "rejects_unsupported_scope" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
            scope_down_statement = {
              regex_match_statement = {
                regex_string = "test"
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
  expect_failures = [var.rule]
}

run "rejects_multiple_scope_types" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
            scope_down_statement = {
              ip_set_reference_statement = {
                arn = "arn:aws:wafv2:us-east-1:123456789012:regional/ipset/example-ipset/0123456789abcdef"
              }
              label_match_statement = {
                key   = "test"
                scope = "LABEL"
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
  expect_failures = [var.rule]
}

run "rejects_null_scope_type" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
            scope_down_statement = {
              ip_set_reference_statement = null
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
  expect_failures = [var.rule]
}

run "rejects_conflicting_actions" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
          }
        }
        visibility_config = {
          cloudwatch_metrics_enabled = true
          metric_name                = "rate"
          sampled_requests_enabled   = true
        }
        override_action = "count"
      }
    }
  }
  expect_failures = [var.rule]
}

run "rejects_missing_action" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        statement = {
          rate_based_statement = {
            limit = 100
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
  expect_failures = [var.rule]
}

run "rejects_missing_statement" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
        }
        visibility_config = {
          cloudwatch_metrics_enabled = true
          metric_name                = "rate"
          sampled_requests_enabled   = true
        }
      }
    }
  }
  expect_failures = [var.rule]
}

run "rejects_multiple_statements" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
          }
          ip_set_reference_statement = {
            arn = "arn:aws:wafv2:us-east-1:123456789012:regional/ipset/example-ipset/0123456789abcdef"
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
  expect_failures = [var.rule]
}

run "rejects_negative_priority" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = -1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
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
  expect_failures = [var.rule]
}

run "rejects_fractional_priority" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 0.5
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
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
  expect_failures = [var.rule]
}

run "rejects_duplicate_names" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
          }
        }
        visibility_config = {
          cloudwatch_metrics_enabled = true
          metric_name                = "rate"
          sampled_requests_enabled   = true
        }
      }
      another = {
        name     = "rate"
        priority = 2
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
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
  expect_failures = [var.rule]
}

run "rejects_duplicate_priorities" {
  command = plan
  variables {
    name           = "rate-acl"
    default_action = "allow"
    rule = {
      rate = {
        name     = "rate"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
          }
        }
        visibility_config = {
          cloudwatch_metrics_enabled = true
          metric_name                = "rate"
          sampled_requests_enabled   = true
        }
      }
      another = {
        name     = "another"
        priority = 1
        action   = "block"
        statement = {
          rate_based_statement = {
            limit = 100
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
  expect_failures = [var.rule]
}
