# Only AWS is mocked: terraform_data and all composed modules remain real.
mock_provider "aws" {
  mock_resource "aws_scheduler_schedule" {
    defaults = {
      arn = "arn:aws:scheduler:us-east-1:123456789012:schedule/default/computed-external-schedule"
      id  = "default/computed-external-schedule"
    }
  }
}

run "computed_external_initial_plan" {
  command = plan

  module {
    source = "./tests/fixtures/computed_external_role"
  }

  assert {
    condition     = output.schedule.target_role_created == false
    error_message = "Explicit external mode must be known false before the identity resolves."
  }

  assert {
    condition = (
      output.schedule.target_role_name == null &&
      output.schedule.target_invoke_policy_arn == null &&
      output.schedule.target_assume_role_policy_json == null &&
      output.schedule.target_invoke_policy_json == null
    )
    error_message = "Created-only outputs must be known null on the fresh plan."
  }
}

# These runs intentionally stay in one file: the first plan must independently
# succeed before this offline apply resolves the built-in resource's output.
run "computed_external_wiring" {
  command = apply

  module {
    source = "./tests/fixtures/computed_external_role"
  }

  assert {
    condition = (
      output.external_role_arn == "arn:aws:iam::123456789012:role/computed-external-role" &&
      output.schedule.target_role_arn == output.external_role_arn
    )
    error_message = "The real built-in computed output must resolve and pass through unchanged."
  }

  assert {
    condition = (
      output.schedule.target_role_created == false &&
      output.schedule.target_role_name == null &&
      output.schedule.target_invoke_policy_arn == null &&
      output.schedule.target_assume_role_policy_json == null &&
      output.schedule.target_invoke_policy_json == null
    )
    error_message = "Resolving an external role must not create internal IAM or created-only outputs."
  }
}
