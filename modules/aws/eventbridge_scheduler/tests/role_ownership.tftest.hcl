mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = {
      arn  = "arn:aws:iam::123456789012:role/mock-scheduler-role"
      name = "mock-scheduler-role"
    }
  }
  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::123456789012:policy/mock-invoke-policy"
      id  = "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
}

variables {
  name                = "example-schedule"
  schedule_expression = "rate(1 day)"
  target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
}

run "explicit_internal_ownership" {
  command = plan
  variables {
    create_target_role = true
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 1 && length(data.aws_partition.current) == 1 && length(data.aws_region.current) == 1 && length(module.target_role) == 1 && length(module.target_invoke_policy) == 1
    error_message = "Explicit internal ownership must retain all five counted instances."
  }
}

# Terraform resolves these mock-derived identities at apply time by default.
# Keep the independent plan/count proof above and preserve every value assertion.
run "explicit_internal_ownership_values" {
  command = apply
  variables {
    create_target_role = true
  }
  assert {
    condition = (
      output.target_role_created &&
      output.target_role_name == "mock-scheduler-role" &&
      output.target_role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role" &&
      aws_scheduler_schedule.this.target[0].role_arn == output.target_role_arn &&
      output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy" &&
      output.target_assume_role_policy_json != null &&
      output.target_invoke_policy_json != null
    )
    error_message = "Internal outputs and the schedule target must expose the real composed-role results."
  }
}

run "null_flag_uses_true_default" {
  command = plan
  variables {
    create_target_role = null
  }
  assert {
    condition     = output.target_role_created && length(module.target_role) == 1 && length(module.target_invoke_policy) == 1 && length(data.aws_caller_identity.current) == 1 && length(data.aws_partition.current) == 1 && length(data.aws_region.current) == 1
    error_message = "Null must use the non-nullable true default, never an automatic mode."
  }
}

run "external_ecs_needs_no_internal_actions" {
  command = plan
  variables {
    create_target_role    = false
    target_role_arn       = "arn:aws:iam::123456789012:role/external-role"
    target_arn            = "arn:aws:ecs:us-east-1:123456789012:cluster/example"
    target_ecs_parameters = { task_definition_arn = "arn:aws:ecs:us-east-1:123456789012:task-definition/example:1" }
  }
  assert {
    condition     = output.target_role_created == false && output.target_role_arn == var.target_role_arn && aws_scheduler_schedule.this.target[0].role_arn == var.target_role_arn
    error_message = "External ECS permissions belong to the caller-managed role."
  }
  assert {
    condition     = length(module.target_role) == 0 && length(module.target_invoke_policy) == 0 && length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0
    error_message = "External ECS targets must not provision internal IAM or context lookups."
  }
}

run "external_universal_needs_no_internal_actions" {
  command = plan
  variables {
    create_target_role = false
    target_role_arn    = "arn:aws:iam::123456789012:role/external-role"
    target_arn         = "arn:aws:scheduler:::aws-sdk:sqs:sendMessage"
  }
  assert {
    condition     = output.target_role_created == false && aws_scheduler_schedule.this.target[0].role_arn == var.target_role_arn && output.target_role_arn == var.target_role_arn
    error_message = "Universal targets must accept external roles without internal action inference."
  }
}

run "rejects_external_without_role" {
  command = plan
  variables {
    create_target_role = false
  }
  expect_failures = [aws_scheduler_schedule.this]
}

run "rejects_internal_with_external_role" {
  command = plan
  variables {
    create_target_role = true
    target_role_arn    = "arn:aws:iam::123456789012:role/external-role"
  }
  expect_failures = [aws_scheduler_schedule.this]
}

run "supplying_role_does_not_infer_external_ownership" {
  command = plan
  variables {
    target_role_arn = "arn:aws:iam::123456789012:role/external-role"
  }
  expect_failures = [aws_scheduler_schedule.this]
}
