# Offline configuration evidence only; no AWS calls or negotiated-KEX proof.
mock_provider "aws" {}

variables {
  name       = "pq-api"
  stage_name = "prod"
}

run "endpoint_configuration_empty" {
  command = plan
  variables {
    endpoint_configuration = { types = [] }
  }
  expect_failures = [var.endpoint_configuration]
}

run "endpoint_configuration_multiple" {
  command = plan
  variables {
    endpoint_configuration = { types = ["EDGE", "REGIONAL"] }
  }
  expect_failures = [var.endpoint_configuration]
}

run "endpoint_configuration_unknown" {
  command = plan
  variables {
    endpoint_configuration = { types = ["UNKNOWN"] }
  }
  expect_failures = [var.endpoint_configuration]
}

run "endpoint_configuration_null_list" {
  command = plan
  variables {
    endpoint_configuration = { types = null }
  }
  expect_failures = [var.endpoint_configuration]
}

run "endpoint_configuration_null_member" {
  command = plan
  variables {
    endpoint_configuration = { types = [null] }
  }
  expect_failures = [var.endpoint_configuration]
}

run "endpoint_configuration_types_empty" {
  command = plan
  variables {
    endpoint_configuration_types = []
  }
  expect_failures = [var.endpoint_configuration_types]
}

run "endpoint_configuration_types_multiple" {
  command = plan
  variables {
    endpoint_configuration_types = ["EDGE", "REGIONAL"]
  }
  expect_failures = [var.endpoint_configuration_types]
}

run "endpoint_configuration_types_unknown" {
  command = plan
  variables {
    endpoint_configuration_types = ["UNKNOWN"]
  }
  expect_failures = [var.endpoint_configuration_types]
}

run "endpoint_configuration_types_null_list" {
  command = plan
  variables {
    endpoint_configuration_types = null
  }
  expect_failures = [var.endpoint_configuration_types]
}

run "endpoint_configuration_types_null_member" {
  command = plan
  variables {
    endpoint_configuration_types = [null]
  }
  expect_failures = [var.endpoint_configuration_types]
}
