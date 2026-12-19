mock_provider "aws" {}

variables {
  description = "Offline validation"
  family      = "aurora-postgresql17"
  name        = "test-validation"
  tags        = {}
}

run "valid_baseline" {
  command = plan
  assert {
    condition     = output.parameters == tomap({}) && output.family == "aurora-postgresql17"
    error_message = "A required-input-only baseline must plan."
  }
}

run "rejects_empty_name" {
  command = plan
  variables {
    parameters = { "" = { value = "1" } }
  }
  expect_failures = [var.parameters]
}

run "rejects_whitespace_only_name" {
  command = plan
  variables {
    parameters = { " \t " = { value = "1" } }
  }
  expect_failures = [var.parameters]
}

run "rejects_leading_whitespace" {
  command = plan
  variables {
    parameters = { " log_statement" = { value = "all" } }
  }
  expect_failures = [var.parameters]
}

run "rejects_trailing_whitespace" {
  command = plan
  variables {
    parameters = { "log_statement " = { value = "all" } }
  }
  expect_failures = [var.parameters]
}

run "rejects_null_entry" {
  command = plan
  variables {
    parameters = { log_statement = null }
  }
  expect_failures = [var.parameters]
}

run "rejects_null_value" {
  command = plan
  variables {
    parameters = { log_statement = { value = null } }
  }
  expect_failures = [var.parameters]
}

run "rejects_invalid_apply_method" {
  command = plan
  variables {
    parameters = { log_statement = { value = "all", apply_method = "later" } }
  }
  expect_failures = [var.parameters]
}

run "rejects_empty_apply_method" {
  command = plan
  variables {
    parameters = { log_statement = { value = "all", apply_method = "" } }
  }
  expect_failures = [var.parameters]
}
