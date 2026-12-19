# Offline configuration evidence only; no AWS calls or negotiated-KEX proof.
mock_provider "aws" {}

variables {
  name       = "pq-api"
  stage_name = "prod"
}

run "domain_endpoint_access_mode_invalid" {
  command = plan
  variables {
    domain_endpoint_access_mode = "PERMISSIVE"
  }
  expect_failures = [var.domain_endpoint_access_mode]
}

run "domain_endpoint_access_mode_empty" {
  command = plan
  variables {
    domain_endpoint_access_mode = ""
  }
  expect_failures = [var.domain_endpoint_access_mode]
}

run "domain_endpoint_access_mode_null" {
  command = plan
  variables {
    domain_endpoint_access_mode = null
  }
  expect_failures = [var.domain_endpoint_access_mode]
}

run "domain_endpoint_access_mode_whitespace" {
  command = plan
  variables {
    domain_endpoint_access_mode = " BASIC "
  }
  expect_failures = [var.domain_endpoint_access_mode]
}
