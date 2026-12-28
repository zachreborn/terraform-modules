mock_provider "aws" {
  mock_resource "aws_scheduler_schedule" {
    defaults = {
      arn = "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
      id  = "default/example-schedule"
    }
  }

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
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }
}

mock_provider "aws" {
  alias = "named_role"
  mock_resource "aws_scheduler_schedule" {
    defaults = {
      arn = "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
      id  = "default/example-schedule"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock-scheduler-role"
    }
  }

  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::123456789012:policy/mock-invoke-policy"
      id  = "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    }
  }

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }
}

run "created_role_arn_is_wired_into_the_schedule_target" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "The schedule target's role_arn should be wired from the created invoke role's ARN."
  }

  assert {
    condition     = output.target_role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "target_role_arn output should equal the created role's ARN."
  }

  assert {
    condition     = output.target_role_created == true
    error_message = "target_role_created should be true when the module creates the invoke role."
  }

  assert {
    condition     = output.target_role_name == "mock-scheduler-role"
    error_message = "Generated role name must equal the deterministic child result."
  }

  assert {
    condition     = output.target_role_name != null
    error_message = "target_role_name should be non-null when the module creates the invoke role."
  }

  assert {
    condition     = output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "target_invoke_policy_arn should equal the created invoke policy's ARN."
  }
}

run "supplied_role_arn_skips_role_creation" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_role_arn     = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "The schedule target's role_arn should equal the supplied target_role_arn."
  }

  assert {
    condition     = output.target_role_created == false
    error_message = "target_role_created should be false when the caller supplies target_role_arn."
  }

  assert {
    condition     = output.target_role_name == null
    error_message = "target_role_name should be null when the caller supplies target_role_arn."
  }

  assert {
    condition     = output.target_invoke_policy_arn == null
    error_message = "target_invoke_policy_arn should be null when the caller supplies target_role_arn."
  }

  assert {
    condition     = output.target_assume_role_policy_json == null
    error_message = "target_assume_role_policy_json should be null when the caller supplies target_role_arn."
  }

  assert {
    condition     = output.target_invoke_policy_json == null
    error_message = "target_invoke_policy_json should be null when the caller supplies target_role_arn."
  }
}

run "derived_invoke_policy_scopes_lambda_action_to_target_arn" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["lambda:InvokeFunction"]
    error_message = "The derived invoke policy should scope a Lambda target to lambda:InvokeFunction."
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:lambda:us-east-1:123456789012:function:example"]
    error_message = "The derived invoke policy should be scoped to target_arn, not a wildcard."
  }
}

run "derived_invoke_policy_scopes_sqs_action_to_target_arn" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:sqs:us-east-1:123456789012:example-queue"
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["sqs:SendMessage"]
    error_message = "The derivation map should be keyed on the ARN's service namespace, not hard-coded to Lambda."
  }
  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:sqs:us-east-1:123456789012:example-queue"] && length(jsondecode(output.target_invoke_policy_json).Statement) == 1
    error_message = "SQS invocation must retain only its exact queue resource with no absent DLQ permission."
  }

}

run "explicit_policy_actions_and_resources_override_derivation" {
  command = plan

  variables {
    name                         = "example-schedule"
    schedule_expression          = "rate(1 day)"
    target_arn                   = "arn:aws:ecs:us-east-1:123456789012:cluster/example-cluster"
    target_role_policy_actions   = ["ecs:RunTask", "iam:PassRole"]
    target_role_policy_resources = ["arn:aws:ecs:us-east-1:123456789012:task-definition/example:1"]
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["ecs:RunTask", "iam:PassRole"]
    error_message = "Explicit target_role_policy_actions should override the derived action set verbatim."
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:ecs:us-east-1:123456789012:task-definition/example:1"]
    error_message = "Explicit target_role_policy_resources should override the [target_arn] default verbatim."
  }
}

run "dead_letter_queue_adds_send_message_statement" {
  command = plan

  variables {
    name                   = "example-schedule"
    schedule_expression    = "rate(1 day)"
    target_arn             = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_dead_letter_arn = "arn:aws:sqs:us-east-1:123456789012:example-dlq"
  }

  assert {
    condition     = length(jsondecode(output.target_invoke_policy_json).Statement) == 2
    error_message = "The invoke policy should gain a second statement when target_dead_letter_arn is set."
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[1].Action == "sqs:SendMessage"
    error_message = "The second statement should allow sqs:SendMessage on the dead-letter queue."
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[1].Resource == "arn:aws:sqs:us-east-1:123456789012:example-dlq"
    error_message = "The second statement should be scoped to target_dead_letter_arn."
  }
}

run "additional_policy_arns_are_attached_alongside_generated_policy" {
  command = plan

  variables {
    name                               = "example-schedule"
    schedule_expression                = "rate(1 day)"
    target_arn                         = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_role_additional_policy_arns = ["arn:aws:iam::aws:policy/SecretsManagerReadWrite"]
  }

  assert {
    condition     = output.target_role_created == true
    error_message = "The invoke role should still be created when additional policy ARNs are supplied."
  }

  assert {
    condition     = output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "The generated invoke policy ARN should remain present alongside the additional policy ARNs (concat should not replace it)."
  }
}

run "assume_role_policy_pins_service_and_source_account" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Principal.Service == "scheduler.amazonaws.com"
    error_message = "The trust policy should allow scheduler.amazonaws.com to assume the role."
  }

  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Action == "sts:AssumeRole"
    error_message = "The trust policy's action should be sts:AssumeRole."
  }

  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.StringEquals["aws:SourceAccount"] == "123456789012"
    error_message = "The trust policy should pin aws:SourceAccount to the mocked caller identity account id."
  }
}

run "assume_role_policy_pins_source_arn_when_name_is_set" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.ArnEquals["aws:SourceArn"] == "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
    error_message = "The trust policy should pin aws:SourceArn to the schedule's constructed ARN when name is set."
  }
}

run "assume_role_policy_omits_source_arn_under_name_prefix" {
  command = plan

  variables {
    name_prefix         = "example-"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = !contains(keys(jsondecode(output.target_assume_role_policy_json).Statement[0].Condition), "ArnEquals")
    error_message = "The trust policy should omit the aws:SourceArn condition when the final name is unknown at plan time (name_prefix)."
  }

  assert {
    condition     = contains(keys(jsondecode(output.target_assume_role_policy_json).Statement[0].Condition), "StringEquals")
    error_message = "The trust policy should still pin aws:SourceAccount when name_prefix is used."
  }
  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.StringEquals["aws:SourceAccount"] == "123456789012"
    error_message = "Generated-name trust must retain the exact source account restriction."
  }

}

# Do NOT weaken these assertions (or any you add) to force a pass. If a `run` block fails,
# treat it as a signal that the module code has a bug and fix the root cause in main.tf /
# variables.tf / outputs.tf, then re-run `tofu test` until it passes for the right reason.

run "explicit_internal_created_role_arn_is_wired_into_the_schedule_target" {
  command = plan

  variables {
    create_target_role  = true
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "The schedule target's role_arn should be wired from the created invoke role's ARN."
  }

  assert {
    condition     = output.target_role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "target_role_arn output should equal the created role's ARN."
  }

  assert {
    condition     = output.target_role_created == true
    error_message = "target_role_created should be true when the module creates the invoke role."
  }

  assert {
    condition     = output.target_role_name == "mock-scheduler-role"
    error_message = "Generated role name must equal the deterministic child result."
  }

  assert {
    condition     = output.target_role_name != null
    error_message = "target_role_name should be non-null when the module creates the invoke role."
  }

  assert {
    condition     = output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "target_invoke_policy_arn should equal the created invoke policy's ARN."
  }
}


run "explicit_internal_derived_invoke_policy_scopes_lambda_action_to_target_arn" {
  command = plan

  variables {
    create_target_role  = true
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["lambda:InvokeFunction"]
    error_message = "The derived invoke policy should scope a Lambda target to lambda:InvokeFunction."
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:lambda:us-east-1:123456789012:function:example"]
    error_message = "The derived invoke policy should be scoped to target_arn, not a wildcard."
  }
}


run "explicit_internal_derived_invoke_policy_scopes_sqs_action_to_target_arn" {
  command = plan

  variables {
    create_target_role  = true
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:sqs:us-east-1:123456789012:example-queue"
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["sqs:SendMessage"]
    error_message = "The derivation map should be keyed on the ARN's service namespace, not hard-coded to Lambda."
  }
  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:sqs:us-east-1:123456789012:example-queue"] && length(jsondecode(output.target_invoke_policy_json).Statement) == 1
    error_message = "SQS invocation must retain only its exact queue resource with no absent DLQ permission."
  }

}


run "explicit_internal_explicit_policy_actions_and_resources_override_derivation" {
  command = plan

  variables {
    create_target_role           = true
    name                         = "example-schedule"
    schedule_expression          = "rate(1 day)"
    target_arn                   = "arn:aws:ecs:us-east-1:123456789012:cluster/example-cluster"
    target_role_policy_actions   = ["ecs:RunTask", "iam:PassRole"]
    target_role_policy_resources = ["arn:aws:ecs:us-east-1:123456789012:task-definition/example:1"]
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["ecs:RunTask", "iam:PassRole"]
    error_message = "Explicit target_role_policy_actions should override the derived action set verbatim."
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:ecs:us-east-1:123456789012:task-definition/example:1"]
    error_message = "Explicit target_role_policy_resources should override the [target_arn] default verbatim."
  }
}


run "explicit_internal_dead_letter_queue_adds_send_message_statement" {
  command = plan

  variables {
    create_target_role     = true
    name                   = "example-schedule"
    schedule_expression    = "rate(1 day)"
    target_arn             = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_dead_letter_arn = "arn:aws:sqs:us-east-1:123456789012:example-dlq"
  }

  assert {
    condition     = length(jsondecode(output.target_invoke_policy_json).Statement) == 2
    error_message = "The invoke policy should gain a second statement when target_dead_letter_arn is set."
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[1].Action == "sqs:SendMessage"
    error_message = "The second statement should allow sqs:SendMessage on the dead-letter queue."
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[1].Resource == "arn:aws:sqs:us-east-1:123456789012:example-dlq"
    error_message = "The second statement should be scoped to target_dead_letter_arn."
  }
}


run "explicit_internal_additional_policy_arns_are_attached_alongside_generated_policy" {
  command = plan

  variables {
    create_target_role                 = true
    name                               = "example-schedule"
    schedule_expression                = "rate(1 day)"
    target_arn                         = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_role_additional_policy_arns = ["arn:aws:iam::aws:policy/SecretsManagerReadWrite"]
  }

  assert {
    condition     = output.target_role_created == true
    error_message = "The invoke role should still be created when additional policy ARNs are supplied."
  }

  assert {
    condition     = output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "The generated invoke policy ARN should remain present alongside the additional policy ARNs (concat should not replace it)."
  }
}


run "explicit_internal_assume_role_policy_pins_service_and_source_account" {
  command = plan

  variables {
    create_target_role  = true
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Principal.Service == "scheduler.amazonaws.com"
    error_message = "The trust policy should allow scheduler.amazonaws.com to assume the role."
  }

  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Action == "sts:AssumeRole"
    error_message = "The trust policy's action should be sts:AssumeRole."
  }

  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.StringEquals["aws:SourceAccount"] == "123456789012"
    error_message = "The trust policy should pin aws:SourceAccount to the mocked caller identity account id."
  }
}


run "explicit_internal_assume_role_policy_pins_source_arn_when_name_is_set" {
  command = plan

  variables {
    create_target_role  = true
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.ArnEquals["aws:SourceArn"] == "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
    error_message = "The trust policy should pin aws:SourceArn to the schedule's constructed ARN when name is set."
  }
}


run "explicit_internal_assume_role_policy_omits_source_arn_under_name_prefix" {
  command = plan

  variables {
    create_target_role  = true
    name_prefix         = "example-"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = !contains(keys(jsondecode(output.target_assume_role_policy_json).Statement[0].Condition), "ArnEquals")
    error_message = "The trust policy should omit the aws:SourceArn condition when the final name is unknown at plan time (name_prefix)."
  }

  assert {
    condition     = contains(keys(jsondecode(output.target_assume_role_policy_json).Statement[0].Condition), "StringEquals")
    error_message = "The trust policy should still pin aws:SourceAccount when name_prefix is used."
  }
  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.StringEquals["aws:SourceAccount"] == "123456789012"
    error_message = "Generated-name trust must retain the exact source account restriction."
  }

}


# Private child inputs and attachment resources for these runs are verified in JSON evidence.
run "legacy_internal_wiring" {
  command   = plan
  providers = { aws = aws.named_role }

  variables {
    name                               = "example-schedule"
    schedule_expression                = "rate(1 day)"
    target_arn                         = "arn:aws:lambda:us-east-1:123456789012:function:example"
    group_name                         = "custom-group"
    target_role_name                   = "scheduler-invoke"
    target_role_path                   = "/scheduler/"
    target_role_permissions_boundary   = "arn:aws:iam::123456789012:policy/scheduler-boundary"
    target_role_max_session_duration   = 7200
    tags                               = { Team = "platform", Name = "caller-name" }
    target_role_policy_actions         = ["lambda:InvokeFunction", "lambda:GetFunction"]
    target_role_policy_resources       = ["arn:aws:lambda:us-east-1:123456789012:function:example", "arn:aws:lambda:us-east-1:123456789012:function:secondary"]
    target_role_additional_policy_arns = ["arn:aws:iam::aws:policy/SecretsManagerReadWrite", "arn:aws:iam::123456789012:policy/application-extra"]
  }

  assert {
    condition     = output.target_role_name == "scheduler-invoke" && module.target_role[0].name == "scheduler-invoke"
    error_message = "Explicit role name must reach the child and public output."
  }
  assert {
    condition     = output.target_role_arn == module.target_role[0].arn && aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "Child role ARN must reach the target and role output unchanged."
  }
  assert {
    condition     = output.target_invoke_policy_arn == module.target_invoke_policy[0].arn && output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "Generated invoke policy ARN must be the actual child output."
  }
  assert {
    condition = jsondecode(output.target_assume_role_policy_json) == jsondecode(jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Sid       = "AllowSchedulerAssumeRole"
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { Service = "scheduler.amazonaws.com" }
        Condition = {
          StringEquals = { "aws:SourceAccount" = "123456789012" }
          ArnEquals    = { "aws:SourceArn" = "arn:aws:scheduler:us-east-1:123456789012:schedule/custom-group/example-schedule" }
        }
      }]
    }))
    error_message = "Trust JSON must retain exactly the service, account and custom-group schedule restrictions."
  }
  assert {
    condition = jsondecode(output.target_invoke_policy_json) == jsondecode(jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Sid      = "AllowScheduleTargetInvoke"
        Effect   = "Allow"
        Action   = ["lambda:InvokeFunction", "lambda:GetFunction"]
        Resource = ["arn:aws:lambda:us-east-1:123456789012:function:example", "arn:aws:lambda:us-east-1:123456789012:function:secondary"]
      }]
    }))
    error_message = "Invoke JSON must contain the exact explicit action/resource scope without broadening."
  }
}

run "explicit_internal_wiring" {
  command   = plan
  providers = { aws = aws.named_role }

  variables {
    name                               = "example-schedule"
    schedule_expression                = "rate(1 day)"
    target_arn                         = "arn:aws:lambda:us-east-1:123456789012:function:example"
    group_name                         = "custom-group"
    target_role_name                   = "scheduler-invoke"
    target_role_path                   = "/scheduler/"
    target_role_permissions_boundary   = "arn:aws:iam::123456789012:policy/scheduler-boundary"
    target_role_max_session_duration   = 7200
    tags                               = { Team = "platform", Name = "caller-name" }
    target_role_policy_actions         = ["lambda:InvokeFunction", "lambda:GetFunction"]
    target_role_policy_resources       = ["arn:aws:lambda:us-east-1:123456789012:function:example", "arn:aws:lambda:us-east-1:123456789012:function:secondary"]
    target_role_additional_policy_arns = ["arn:aws:iam::aws:policy/SecretsManagerReadWrite", "arn:aws:iam::123456789012:policy/application-extra"]
    create_target_role                 = true
  }

  assert {
    condition     = output.target_role_name == "scheduler-invoke" && module.target_role[0].name == "scheduler-invoke"
    error_message = "Explicit role name must reach the child and public output."
  }
  assert {
    condition     = output.target_role_arn == module.target_role[0].arn && aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "Child role ARN must reach the target and role output unchanged."
  }
  assert {
    condition     = output.target_invoke_policy_arn == module.target_invoke_policy[0].arn && output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "Generated invoke policy ARN must be the actual child output."
  }
  assert {
    condition = jsondecode(output.target_assume_role_policy_json) == jsondecode(jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Sid       = "AllowSchedulerAssumeRole"
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { Service = "scheduler.amazonaws.com" }
        Condition = {
          StringEquals = { "aws:SourceAccount" = "123456789012" }
          ArnEquals    = { "aws:SourceArn" = "arn:aws:scheduler:us-east-1:123456789012:schedule/custom-group/example-schedule" }
        }
      }]
    }))
    error_message = "Trust JSON must retain exactly the service, account and custom-group schedule restrictions."
  }
  assert {
    condition = jsondecode(output.target_invoke_policy_json) == jsondecode(jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Sid      = "AllowScheduleTargetInvoke"
        Effect   = "Allow"
        Action   = ["lambda:InvokeFunction", "lambda:GetFunction"]
        Resource = ["arn:aws:lambda:us-east-1:123456789012:function:example", "arn:aws:lambda:us-east-1:123456789012:function:secondary"]
      }]
    }))
    error_message = "Invoke JSON must contain the exact explicit action/resource scope without broadening."
  }
}

run "derived_sns_action_and_resource" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:sns:us-east-1:123456789012:example-topic"
    create_target_role  = true
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["sns:Publish"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:sns:us-east-1:123456789012:example-topic"]
    error_message = "Each derivable target must receive only its exact action and target ARN."
  }
  assert {
    condition     = length(jsondecode(output.target_invoke_policy_json).Statement) == 1
    error_message = "Absent DLQ must not introduce any extra policy statement."
  }
}

run "derived_states_action_and_resource" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:states:us-east-1:123456789012:stateMachine:example"
    create_target_role  = true
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["states:StartExecution"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:states:us-east-1:123456789012:stateMachine:example"]
    error_message = "Each derivable target must receive only its exact action and target ARN."
  }
  assert {
    condition     = length(jsondecode(output.target_invoke_policy_json).Statement) == 1
    error_message = "Absent DLQ must not introduce any extra policy statement."
  }
}

run "derived_kinesis_action_and_resource" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:kinesis:us-east-1:123456789012:stream/example-stream"
    create_target_role  = true
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["kinesis:PutRecord"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:kinesis:us-east-1:123456789012:stream/example-stream"]
    error_message = "Each derivable target must receive only its exact action and target ARN."
  }
  assert {
    condition     = length(jsondecode(output.target_invoke_policy_json).Statement) == 1
    error_message = "Absent DLQ must not introduce any extra policy statement."
  }
}

run "derived_firehose_action_and_resource" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:firehose:us-east-1:123456789012:deliverystream/example"
    create_target_role  = true
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["firehose:PutRecord"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:firehose:us-east-1:123456789012:deliverystream/example"]
    error_message = "Each derivable target must receive only its exact action and target ARN."
  }
  assert {
    condition     = length(jsondecode(output.target_invoke_policy_json).Statement) == 1
    error_message = "Absent DLQ must not introduce any extra policy statement."
  }
}

run "derived_events_action_and_resource" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:events:us-east-1:123456789012:event-bus/example-bus"
    create_target_role  = true
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["events:PutEvents"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:events:us-east-1:123456789012:event-bus/example-bus"]
    error_message = "Each derivable target must receive only its exact action and target ARN."
  }
  assert {
    condition     = length(jsondecode(output.target_invoke_policy_json).Statement) == 1
    error_message = "Absent DLQ must not introduce any extra policy statement."
  }
}

run "derived_codebuild_action_and_resource" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:codebuild:us-east-1:123456789012:project/example"
    create_target_role  = true
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["codebuild:StartBuild"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:codebuild:us-east-1:123456789012:project/example"]
    error_message = "Each derivable target must receive only its exact action and target ARN."
  }
  assert {
    condition     = length(jsondecode(output.target_invoke_policy_json).Statement) == 1
    error_message = "Absent DLQ must not introduce any extra policy statement."
  }
}

run "derived_codepipeline_action_and_resource" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:codepipeline:us-east-1:123456789012:example-pipeline"
    create_target_role  = true
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["codepipeline:StartPipelineExecution"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:codepipeline:us-east-1:123456789012:example-pipeline"]
    error_message = "Each derivable target must receive only its exact action and target ARN."
  }
  assert {
    condition     = length(jsondecode(output.target_invoke_policy_json).Statement) == 1
    error_message = "Absent DLQ must not introduce any extra policy statement."
  }
}

run "derived_sagemaker_action_and_resource" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:sagemaker:us-east-1:123456789012:pipeline/example-pipeline"
    create_target_role  = true
  }

  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["sagemaker:StartPipelineExecution"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == ["arn:aws:sagemaker:us-east-1:123456789012:pipeline/example-pipeline"]
    error_message = "Each derivable target must receive only its exact action and target ARN."
  }
  assert {
    condition     = length(jsondecode(output.target_invoke_policy_json).Statement) == 1
    error_message = "Absent DLQ must not introduce any extra policy statement."
  }
}


run "legacy_internal_wiring_state" {
  command   = apply
  providers = { aws = aws.named_role }

  variables {
    name                               = "example-schedule"
    schedule_expression                = "rate(1 day)"
    target_arn                         = "arn:aws:lambda:us-east-1:123456789012:function:example"
    group_name                         = "custom-group"
    target_role_name                   = "scheduler-invoke"
    target_role_path                   = "/scheduler/"
    target_role_permissions_boundary   = "arn:aws:iam::123456789012:policy/scheduler-boundary"
    target_role_max_session_duration   = 7200
    tags                               = { Team = "platform", Name = "caller-name" }
    target_role_policy_actions         = ["lambda:InvokeFunction", "lambda:GetFunction"]
    target_role_policy_resources       = ["arn:aws:lambda:us-east-1:123456789012:function:example", "arn:aws:lambda:us-east-1:123456789012:function:secondary"]
    target_role_additional_policy_arns = ["arn:aws:iam::aws:policy/SecretsManagerReadWrite", "arn:aws:iam::123456789012:policy/application-extra"]
  }

  assert {
    condition     = output.target_role_name == "scheduler-invoke" && module.target_role[0].name == "scheduler-invoke"
    error_message = "Explicit role name must reach the child and public output."
  }
  assert {
    condition     = output.target_role_arn == module.target_role[0].arn && aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "Child role ARN must reach the target and role output unchanged."
  }
  assert {
    condition     = output.target_invoke_policy_arn == module.target_invoke_policy[0].arn && output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "Generated invoke policy ARN must be the actual child output."
  }
  assert {
    condition = jsondecode(output.target_assume_role_policy_json) == jsondecode(jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Sid       = "AllowSchedulerAssumeRole"
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { Service = "scheduler.amazonaws.com" }
        Condition = {
          StringEquals = { "aws:SourceAccount" = "123456789012" }
          ArnEquals    = { "aws:SourceArn" = "arn:aws:scheduler:us-east-1:123456789012:schedule/custom-group/example-schedule" }
        }
      }]
    }))
    error_message = "Trust JSON must retain exactly the service, account and custom-group schedule restrictions."
  }
  assert {
    condition = jsondecode(output.target_invoke_policy_json) == jsondecode(jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Sid      = "AllowScheduleTargetInvoke"
        Effect   = "Allow"
        Action   = ["lambda:InvokeFunction", "lambda:GetFunction"]
        Resource = ["arn:aws:lambda:us-east-1:123456789012:function:example", "arn:aws:lambda:us-east-1:123456789012:function:secondary"]
      }]
    }))
    error_message = "Invoke JSON must contain the exact explicit action/resource scope without broadening."
  }
}


run "explicit_internal_wiring_state" {
  command   = apply
  providers = { aws = aws.named_role }

  variables {
    name                               = "example-schedule"
    schedule_expression                = "rate(1 day)"
    target_arn                         = "arn:aws:lambda:us-east-1:123456789012:function:example"
    group_name                         = "custom-group"
    target_role_name                   = "scheduler-invoke"
    target_role_path                   = "/scheduler/"
    target_role_permissions_boundary   = "arn:aws:iam::123456789012:policy/scheduler-boundary"
    target_role_max_session_duration   = 7200
    tags                               = { Team = "platform", Name = "caller-name" }
    target_role_policy_actions         = ["lambda:InvokeFunction", "lambda:GetFunction"]
    target_role_policy_resources       = ["arn:aws:lambda:us-east-1:123456789012:function:example", "arn:aws:lambda:us-east-1:123456789012:function:secondary"]
    target_role_additional_policy_arns = ["arn:aws:iam::aws:policy/SecretsManagerReadWrite", "arn:aws:iam::123456789012:policy/application-extra"]
    create_target_role                 = true
  }

  assert {
    condition     = output.target_role_name == "scheduler-invoke" && module.target_role[0].name == "scheduler-invoke"
    error_message = "Explicit role name must reach the child and public output."
  }
  assert {
    condition     = output.target_role_arn == module.target_role[0].arn && aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "Child role ARN must reach the target and role output unchanged."
  }
  assert {
    condition     = output.target_invoke_policy_arn == module.target_invoke_policy[0].arn && output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "Generated invoke policy ARN must be the actual child output."
  }
  assert {
    condition = jsondecode(output.target_assume_role_policy_json) == jsondecode(jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Sid       = "AllowSchedulerAssumeRole"
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { Service = "scheduler.amazonaws.com" }
        Condition = {
          StringEquals = { "aws:SourceAccount" = "123456789012" }
          ArnEquals    = { "aws:SourceArn" = "arn:aws:scheduler:us-east-1:123456789012:schedule/custom-group/example-schedule" }
        }
      }]
    }))
    error_message = "Trust JSON must retain exactly the service, account and custom-group schedule restrictions."
  }
  assert {
    condition = jsondecode(output.target_invoke_policy_json) == jsondecode(jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Sid      = "AllowScheduleTargetInvoke"
        Effect   = "Allow"
        Action   = ["lambda:InvokeFunction", "lambda:GetFunction"]
        Resource = ["arn:aws:lambda:us-east-1:123456789012:function:example", "arn:aws:lambda:us-east-1:123456789012:function:secondary"]
      }]
    }))
    error_message = "Invoke JSON must contain the exact explicit action/resource scope without broadening."
  }
}
