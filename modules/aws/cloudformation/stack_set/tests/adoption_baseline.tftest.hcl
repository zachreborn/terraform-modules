# Characterize existing wiring before the adoption flag is implemented.
# These plan-only mocks do not test import, provider reads/deletes, or lifecycle guards.
mock_provider "aws" {}

provider "aws" {
  region = "us-east-1"
}

variables {
  name             = "adoption-baseline"
  template_body    = "{\"Resources\":{}}"
  capabilities     = ["CAPABILITY_NAMED_IAM"]
  permission_model = "SERVICE_MANAGED"
}

run "organization_root_target_is_preserved" {
  command = plan

  variables {
    organizational_unit_ids = ["r-abcd"]
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.deployment_targets[0].organizational_unit_ids == toset(["r-abcd"])
    error_message = "Organization-root targeting must not be rewritten or dropped."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.call_as == "SELF"
    error_message = "The default instance must retain SELF administration."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.stack_set_name == aws_cloudformation_stack_set.this.name
    error_message = "The instance must remain linked to the managed StackSet."
  }

  assert {
    condition     = aws_cloudformation_stack_set.this.permission_model == "SERVICE_MANAGED"
    error_message = "Root targeting must preserve the service-managed permission model."
  }
}

run "delegated_admin_multiple_units_and_account_exclusions_are_preserved" {
  command = plan

  variables {
    call_as                   = "DELEGATED_ADMIN"
    stack_set_instance_region = "us-west-2"
    organizational_unit_ids   = ["ou-abcd-22222222", "ou-abcd-11111111"]
    accounts                  = ["222222222222", "111111111111"]
    account_filter_type       = "DIFFERENCE"
  }

  assert {
    condition     = aws_cloudformation_stack_set.this.call_as == "DELEGATED_ADMIN" && aws_cloudformation_stack_set_instance.this.call_as == "DELEGATED_ADMIN"
    error_message = "Delegated administration must reach both the StackSet and its instance."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.stack_set_instance_region == "us-west-2"
    error_message = "The instance deployment region must remain independent of the us-east-1 provider region."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.deployment_targets[0].organizational_unit_ids == toset(["ou-abcd-11111111", "ou-abcd-22222222"])
    error_message = "Multiple organizational units must pass through as a set without losing targets."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.deployment_targets[0].accounts == toset(["111111111111", "222222222222"])
    error_message = "Excluded accounts must pass through without losing entries."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.deployment_targets[0].account_filter_type == "DIFFERENCE"
    error_message = "The exclusion filter must not become an inclusion filter."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.stack_set_name == aws_cloudformation_stack_set.this.name
    error_message = "Delegated instances must remain linked to the managed StackSet."
  }
}

run "accounts_url_and_intersection_filter_are_preserved" {
  command = plan

  variables {
    organizational_unit_ids = ["ou-abcd-11111111"]
    accounts_url            = "s3://example-stackset-targets/accounts.csv"
    account_filter_type     = "INTERSECTION"
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.deployment_targets[0].accounts_url == "s3://example-stackset-targets/accounts.csv"
    error_message = "The account-list URL must reach the instance unchanged."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.deployment_targets[0].account_filter_type == "INTERSECTION"
    error_message = "The URL-backed account list must preserve its intersection filter."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.deployment_targets[0].accounts == null
    error_message = "URL-backed targeting must preserve the omitted inline account list as null."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this.deployment_targets[0].organizational_unit_ids == toset(["ou-abcd-11111111"])
    error_message = "URL-backed filtering must retain its organizational-unit scope."
  }
}
