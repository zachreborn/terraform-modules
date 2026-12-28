mock_provider "aws" {
  # aws_scheduler_schedule.this.target[0].role_arn is fed from the created invoke
  # role's arn (module.target_role[0].arn) whenever target_role_arn is omitted, which
  # is true for nearly every case in this file. Without explicit ARN-shaped defaults
  # here, the auto-generated mock values are opaque strings that fail the provider's
  # own ARN-format validation on role_arn/policy_arn before a run block's intended
  # validation/precondition failure is ever reached.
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
}

run "rejects_empty_name" {
  command = plan

  variables {
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    name                = ""
  }

  expect_failures = [var.name]
}

run "rejects_empty_name_prefix" {
  command = plan

  variables {
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    name_prefix         = ""
  }

  expect_failures = [var.name_prefix]
}

run "rejects_name_prefix_longer_than_64_characters" {
  command = plan

  variables {
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    name_prefix         = join("", [for i in range(65) : "a"])
  }

  expect_failures = [var.name_prefix]
}

run "rejects_empty_group_name" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    group_name          = ""
  }

  expect_failures = [var.group_name]
}

run "rejects_group_name_longer_than_64_characters" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    group_name          = join("", [for i in range(65) : "a"])
  }

  expect_failures = [var.group_name]
}

run "rejects_flexible_window_below_one" {
  command = plan

  variables {
    name                 = "example-schedule"
    schedule_expression  = "rate(1 day)"
    target_arn           = "arn:aws:lambda:us-east-1:123456789012:function:example"
    flexible_time_window = { mode = "FLEXIBLE", maximum_window_in_minutes = 0 }
  }

  expect_failures = [var.flexible_time_window]
}

run "rejects_maximum_event_age_above_86400" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_retry_policy = { maximum_event_age_in_seconds = 86401 }
  }

  expect_failures = [var.target_retry_policy]
}

run "rejects_maximum_retry_attempts_below_zero" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_retry_policy = { maximum_retry_attempts = -1 }
  }

  expect_failures = [var.target_retry_policy]
}

run "rejects_ecs_task_count_below_one" {
  command = plan

  variables {
    name                       = "example-schedule"
    schedule_expression        = "rate(1 day)"
    target_arn                 = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_role_policy_actions = ["ecs:RunTask"]
    target_ecs_parameters      = { task_definition_arn = "arn:aws:ecs:us-east-1:123456789012:task-definition/example:1", task_count = 0 }
  }

  expect_failures = [var.target_ecs_parameters]
}

run "rejects_kinesis_partition_key_above_256" {
  command = plan

  variables {
    name                      = "example-schedule"
    schedule_expression       = "rate(1 day)"
    target_arn                = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_kinesis_parameters = { partition_key = join("", [for i in range(257) : "a"]) }
  }

  expect_failures = [var.target_kinesis_parameters]
}
