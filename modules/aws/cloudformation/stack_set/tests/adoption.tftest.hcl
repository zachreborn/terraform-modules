# Plan-only mocks cover selection and wiring, not real provider import/deletion.
# The loopback lifecycle runner exercises state migration and destruction guards.
mock_provider "aws" {
  mock_resource "aws_cloudformation_stack_set" {
    defaults = {
      id  = "adoption-test"
      arn = "arn:aws:cloudformation:us-east-1:123456789012:stackset/adoption-test:abcd1234-abcd-1234-abcd-1234567890ab"
    }
  }
}

variables {
  name                      = "adoption-test"
  template_body             = "{\"Resources\":{}}"
  capabilities              = ["CAPABILITY_NAMED_IAM"]
  call_as                   = "DELEGATED_ADMIN"
  stack_set_instance_region = "us-west-2"
  organizational_unit_ids   = ["ou-abcd-11111111", "ou-abcd-22222222"]
  accounts                  = ["111111111111", "222222222222"]
  account_filter_type       = "INTERSECTION"
}

run "omitted_flag_selects_only_default_instance" {
  command = plan

  assert {
    condition     = length(aws_cloudformation_stack_set_instance.this) == 1 && length(aws_cloudformation_stack_set_instance.ignore_deployment_targets) == 0
    error_message = "Omitting the flag must create exactly one default-path instance."
  }

  assert {
    condition     = output.name == "adoption-test" && output.id == "adoption-test" && output.arn == "arn:aws:cloudformation:us-east-1:123456789012:stackset/adoption-test:abcd1234-abcd-1234-abcd-1234567890ab"
    error_message = "All StackSet outputs must preserve their meaning with the flag omitted."
  }
}

run "explicit_false_preserves_all_default_instance_arguments" {
  command = plan

  variables {
    ignore_deployment_targets_changes = false
  }

  assert {
    condition     = length(aws_cloudformation_stack_set_instance.this) == 1 && length(aws_cloudformation_stack_set_instance.ignore_deployment_targets) == 0
    error_message = "Explicit false must create exactly one default-path instance."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this[0].call_as == "DELEGATED_ADMIN" && aws_cloudformation_stack_set_instance.this[0].stack_set_name == "adoption-test" && aws_cloudformation_stack_set_instance.this[0].stack_set_instance_region == "us-west-2"
    error_message = "The default branch must preserve delegated administration, name, and deployment region."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.this[0].deployment_targets[0].organizational_unit_ids == toset(["ou-abcd-11111111", "ou-abcd-22222222"]) && aws_cloudformation_stack_set_instance.this[0].deployment_targets[0].accounts == toset(["111111111111", "222222222222"]) && aws_cloudformation_stack_set_instance.this[0].deployment_targets[0].account_filter_type == "INTERSECTION" && aws_cloudformation_stack_set_instance.this[0].deployment_targets[0].accounts_url == null
    error_message = "All four default deployment-target fields must preserve the configured values."
  }

  assert {
    condition     = output.name == "adoption-test" && output.id == "adoption-test" && output.arn == "arn:aws:cloudformation:us-east-1:123456789012:stackset/adoption-test:abcd1234-abcd-1234-abcd-1234567890ab"
    error_message = "Explicit false must preserve all StackSet outputs."
  }
}

run "true_selects_only_adoption_instance_with_identical_wiring" {
  command = plan

  variables {
    ignore_deployment_targets_changes = true
  }

  assert {
    condition     = length(aws_cloudformation_stack_set_instance.this) == 0 && length(aws_cloudformation_stack_set_instance.ignore_deployment_targets) == 1
    error_message = "Opt-in must create exactly one adoption-path instance."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].call_as == "DELEGATED_ADMIN" && aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].stack_set_name == "adoption-test" && aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].stack_set_instance_region == "us-west-2"
    error_message = "The adoption branch must use the same administration, name, and region wiring."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].deployment_targets[0].organizational_unit_ids == toset(["ou-abcd-11111111", "ou-abcd-22222222"]) && aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].deployment_targets[0].accounts == toset(["111111111111", "222222222222"]) && aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].deployment_targets[0].account_filter_type == "INTERSECTION" && aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].deployment_targets[0].accounts_url == null
    error_message = "All four adoption deployment-target fields must use the same input wiring as the default branch."
  }

  assert {
    condition     = output.name == "adoption-test" && output.id == "adoption-test" && output.arn == "arn:aws:cloudformation:us-east-1:123456789012:stackset/adoption-test:abcd1234-abcd-1234-abcd-1234567890ab"
    error_message = "Opt-in must not change any StackSet output."
  }
}

run "adoption_preserves_url_backed_targets" {
  command = plan

  variables {
    ignore_deployment_targets_changes = true
    accounts                          = null
    accounts_url                      = "s3://example-stackset-targets/accounts.csv"
    account_filter_type               = "DIFFERENCE"
  }

  assert {
    condition     = length(aws_cloudformation_stack_set_instance.this) == 0 && length(aws_cloudformation_stack_set_instance.ignore_deployment_targets) == 1
    error_message = "URL-backed adoption must not create a default-path instance."
  }

  assert {
    condition     = aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].deployment_targets[0].accounts_url == "s3://example-stackset-targets/accounts.csv" && aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].deployment_targets[0].accounts == null && aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].deployment_targets[0].account_filter_type == "DIFFERENCE" && aws_cloudformation_stack_set_instance.ignore_deployment_targets[0].deployment_targets[0].organizational_unit_ids == toset(["ou-abcd-11111111", "ou-abcd-22222222"])
    error_message = "URL-backed adoption must preserve URL, omitted accounts, filter, and unit scope."
  }
}

run "null_flag_uses_non_null_false_default" {
  command = plan

  variables {
    ignore_deployment_targets_changes = null
  }

  # A test's var reference is the supplied null input, not the module's
  # normalized nullable=false value. Assert the module's actual selection.
  assert {
    condition     = length(aws_cloudformation_stack_set_instance.this) == 1 && length(aws_cloudformation_stack_set_instance.ignore_deployment_targets) == 0
    error_message = "nullable=false with a false default must keep null callers on the default path."
  }
}
