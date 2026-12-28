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
  create_target_role = true
  resolved_role_arn  = "arn:aws:iam::123456789012:role/external-role"
}

run "internal_nonnull_plan" {
  command = plan
  assert {
    condition     = output.target_role_created == true
    error_message = "The unknown input must not prevent selecting internal ownership."
  }
}

run "internal_nonnull_apply" {
  command = apply
}
