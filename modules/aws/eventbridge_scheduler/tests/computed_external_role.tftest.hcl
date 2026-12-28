# Only AWS is mocked. The computed identity and composed Scheduler module are real.
mock_provider "aws" {}

run "computed_external_initial_plan" {
  command = plan
  module {
    source = "./tests/fixtures/computed_external_role"
  }
  assert {
    condition = (
      output.schedule.target_role_created == false &&
      output.schedule.target_role_name == null &&
      output.schedule.target_invoke_policy_arn == null &&
      output.schedule.target_assume_role_policy_json == null &&
      output.schedule.target_invoke_policy_json == null
    )
    error_message = "External ownership and created-only outputs must be known before the role resolves."
  }
}

# Keep these together: the independent first plan must pass before apply.
run "computed_external_wiring" {
  command = apply
  module {
    source = "./tests/fixtures/computed_external_role"
  }
  assert {
    condition     = output.external_role_arn == "arn:aws:iam::123456789012:role/computed-external-role" && output.schedule.target_role_arn == output.external_role_arn
    error_message = "The real built-in identity must resolve and reach the schedule role output unchanged."
  }
  assert {
    condition = (
      output.schedule.target_role_created == false &&
      output.schedule.target_role_name == null &&
      output.schedule.target_invoke_policy_arn == null &&
      output.schedule.target_assume_role_policy_json == null &&
      output.schedule.target_invoke_policy_json == null
    )
    error_message = "Resolving the external identity must not change ownership or create internal outputs."
  }
}
