mock_provider "aws" {}

variables {
  create_target_role = false
  resolved_role_arn  = null
}

run "external_null_plan" {
  command = plan
  assert {
    condition     = output.target_role_created == false
    error_message = "The unknown input must not prevent selecting external ownership."
  }
}

# The command-level checker verifies the exact apply-time diagnostic. Native
# expect_failures cannot target a private resource check in the child module.
run "external_null_apply" {
  command = apply
}
