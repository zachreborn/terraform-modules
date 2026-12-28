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

run "rejects_target_role_max_session_duration_above_43200" {
  command = plan

  variables {
    name                             = "example-schedule"
    schedule_expression              = "rate(1 day)"
    target_arn                       = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_role_max_session_duration = 43201
  }

  expect_failures = [var.target_role_max_session_duration]
}

run "rejects_empty_target_role_policy_resources" {
  command = plan

  variables {
    name                         = "example-schedule"
    schedule_expression          = "rate(1 day)"
    target_arn                   = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_role_policy_resources = []
  }

  expect_failures = [var.target_role_policy_resources]
}

run "rejects_equal_start_and_end_dates" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    start_date          = "2030-01-01T00:00:00Z"
    end_date            = "2030-01-01T00:00:00Z"
  }

  expect_failures = [aws_scheduler_schedule.this]
}
