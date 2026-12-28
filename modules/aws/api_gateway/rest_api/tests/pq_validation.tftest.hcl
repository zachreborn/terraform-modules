# Offline configuration evidence only; no AWS calls or negotiated-KEX proof.
mock_provider "aws" {}

variables {
  name       = "pq-api"
  stage_name = "prod"
}

run "rest_api_security_policy_unknown" {
  command = plan
  variables {
    rest_api_security_policy = "NotAPolicy"
  }
  expect_failures = [var.rest_api_security_policy]
}

run "rest_api_security_policy_empty" {
  command = plan
  variables {
    rest_api_security_policy = ""
  }
  expect_failures = [var.rest_api_security_policy]
}

run "rest_api_security_policy_whitespace" {
  command = plan
  variables {
    rest_api_security_policy = "   "
  }
  expect_failures = [var.rest_api_security_policy]
}

run "security_policy_unknown" {
  command = plan
  variables {
    security_policy = "NotAPolicy"
  }
  expect_failures = [var.security_policy]
}

run "security_policy_empty" {
  command = plan
  variables {
    security_policy = ""
  }
  expect_failures = [var.security_policy]
}

run "security_policy_whitespace" {
  command = plan
  variables {
    security_policy = "   "
  }
  expect_failures = [var.security_policy]
}

run "endpoint_access_mode_invalid" {
  command = plan
  variables {
    endpoint_access_mode = "PERMISSIVE"
  }
  expect_failures = [var.endpoint_access_mode]
}

run "endpoint_access_mode_empty" {
  command = plan
  variables {
    endpoint_access_mode = ""
  }
  expect_failures = [var.endpoint_access_mode]
}

run "endpoint_access_mode_null" {
  command = plan
  variables {
    endpoint_access_mode = null
  }
  expect_failures = [var.endpoint_access_mode]
}

run "endpoint_access_mode_whitespace" {
  command = plan
  variables {
    endpoint_access_mode = " BASIC "
  }
  expect_failures = [var.endpoint_access_mode]
}
