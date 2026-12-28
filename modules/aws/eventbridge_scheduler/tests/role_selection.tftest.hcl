mock_provider "aws" {
  mock_resource "aws_scheduler_schedule" {
    defaults = {
      arn        = "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
      id         = "default/example-schedule"
      group_name = "default"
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

run "legacy_internal_baseline" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 1 && length(data.aws_partition.current) == 1 && length(data.aws_region.current) == 1 && length(module.target_role) == 1 && length(module.target_invoke_policy) == 1
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == true
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == "mock-scheduler-role" && output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "Internal role and policy outputs must equal the child results."
  }
  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.ArnEquals["aws:SourceArn"] == "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
    error_message = "Internal mode must retain the named schedule trust restriction."
  }
  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["lambda:InvokeFunction"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == [var.target_arn]
    error_message = "Internal mode must retain exact least-privilege invoke actions and scope."
  }
}

run "explicit_null_internal" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    create_target_role  = null
    target_role_arn     = null
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 1 && length(data.aws_partition.current) == 1 && length(data.aws_region.current) == 1 && length(module.target_role) == 1 && length(module.target_invoke_policy) == 1
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == true
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == "mock-scheduler-role" && output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "Internal role and policy outputs must equal the child results."
  }
  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.ArnEquals["aws:SourceArn"] == "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
    error_message = "Internal mode must retain the named schedule trust restriction."
  }
  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["lambda:InvokeFunction"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == [var.target_arn]
    error_message = "Internal mode must retain exact least-privilege invoke actions and scope."
  }
}

run "legacy_external_literal" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_role_arn     = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0 && length(module.target_role) == 0 && length(module.target_invoke_policy) == 0
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == false
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == null && output.target_invoke_policy_arn == null && output.target_assume_role_policy_json == null && output.target_invoke_policy_json == null
    error_message = "External mode must expose known null created-only outputs."
  }
}

run "explicit_null_external" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    create_target_role  = null
    target_role_arn     = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0 && length(module.target_role) == 0 && length(module.target_invoke_policy) == 0
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == false
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == null && output.target_invoke_policy_arn == null && output.target_assume_role_policy_json == null && output.target_invoke_policy_json == null
    error_message = "External mode must expose known null created-only outputs."
  }
}

run "explicit_internal" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    create_target_role  = true
    target_role_arn     = null
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 1 && length(data.aws_partition.current) == 1 && length(data.aws_region.current) == 1 && length(module.target_role) == 1 && length(module.target_invoke_policy) == 1
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == true
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == "mock-scheduler-role" && output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "Internal role and policy outputs must equal the child results."
  }
  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.ArnEquals["aws:SourceArn"] == "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
    error_message = "Internal mode must retain the named schedule trust restriction."
  }
  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["lambda:InvokeFunction"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == [var.target_arn]
    error_message = "Internal mode must retain exact least-privilege invoke actions and scope."
  }
}

run "explicit_external_literal" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    create_target_role  = false
    target_role_arn     = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0 && length(module.target_role) == 0 && length(module.target_invoke_policy) == 0
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == false
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == null && output.target_invoke_policy_arn == null && output.target_assume_role_policy_json == null && output.target_invoke_policy_json == null
    error_message = "External mode must expose known null created-only outputs."
  }
}

run "explicit_external_ecs" {
  command = plan

  variables {
    name                  = "example-schedule"
    schedule_expression   = "rate(1 day)"
    target_arn            = "arn:aws:ecs:us-east-1:123456789012:cluster/example-cluster"
    target_ecs_parameters = { task_definition_arn = "arn:aws:ecs:us-east-1:123456789012:task-definition/example:1" }
    create_target_role    = false
    target_role_arn       = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0 && length(module.target_role) == 0 && length(module.target_invoke_policy) == 0
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == false
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == null && output.target_invoke_policy_arn == null && output.target_assume_role_policy_json == null && output.target_invoke_policy_json == null
    error_message = "External mode must expose known null created-only outputs."
  }
}

run "explicit_external_universal" {
  command = plan

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:scheduler:::aws-sdk:sqs:sendMessage"
    create_target_role  = false
    target_role_arn     = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0 && length(module.target_role) == 0 && length(module.target_invoke_policy) == 0
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == false
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == null && output.target_invoke_policy_arn == null && output.target_assume_role_policy_json == null && output.target_invoke_policy_json == null
    error_message = "External mode must expose known null created-only outputs."
  }
}


run "legacy_internal_baseline_state" {
  command = apply

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 1 && length(data.aws_partition.current) == 1 && length(data.aws_region.current) == 1 && length(module.target_role) == 1 && length(module.target_invoke_policy) == 1
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == true
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == "mock-scheduler-role" && output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "Internal role and policy outputs must equal the child results."
  }
  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.ArnEquals["aws:SourceArn"] == "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
    error_message = "Internal mode must retain the named schedule trust restriction."
  }
  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["lambda:InvokeFunction"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == [var.target_arn]
    error_message = "Internal mode must retain exact least-privilege invoke actions and scope."
  }
}


run "explicit_null_internal_state" {
  command = apply

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    create_target_role  = null
    target_role_arn     = null
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 1 && length(data.aws_partition.current) == 1 && length(data.aws_region.current) == 1 && length(module.target_role) == 1 && length(module.target_invoke_policy) == 1
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == true
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == "mock-scheduler-role" && output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "Internal role and policy outputs must equal the child results."
  }
  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.ArnEquals["aws:SourceArn"] == "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
    error_message = "Internal mode must retain the named schedule trust restriction."
  }
  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["lambda:InvokeFunction"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == [var.target_arn]
    error_message = "Internal mode must retain exact least-privilege invoke actions and scope."
  }
}


run "legacy_external_literal_state" {
  command = apply

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    target_role_arn     = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0 && length(module.target_role) == 0 && length(module.target_invoke_policy) == 0
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == false
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == null && output.target_invoke_policy_arn == null && output.target_assume_role_policy_json == null && output.target_invoke_policy_json == null
    error_message = "External mode must expose known null created-only outputs."
  }
}


run "explicit_null_external_state" {
  command = apply

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    create_target_role  = null
    target_role_arn     = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0 && length(module.target_role) == 0 && length(module.target_invoke_policy) == 0
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == false
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == null && output.target_invoke_policy_arn == null && output.target_assume_role_policy_json == null && output.target_invoke_policy_json == null
    error_message = "External mode must expose known null created-only outputs."
  }
}


run "explicit_internal_state" {
  command = apply

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    create_target_role  = true
    target_role_arn     = null
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 1 && length(data.aws_partition.current) == 1 && length(data.aws_region.current) == 1 && length(module.target_role) == 1 && length(module.target_invoke_policy) == 1
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == true
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/mock-scheduler-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == "mock-scheduler-role" && output.target_invoke_policy_arn == "arn:aws:iam::123456789012:policy/mock-invoke-policy"
    error_message = "Internal role and policy outputs must equal the child results."
  }
  assert {
    condition     = jsondecode(output.target_assume_role_policy_json).Statement[0].Condition.ArnEquals["aws:SourceArn"] == "arn:aws:scheduler:us-east-1:123456789012:schedule/default/example-schedule"
    error_message = "Internal mode must retain the named schedule trust restriction."
  }
  assert {
    condition     = jsondecode(output.target_invoke_policy_json).Statement[0].Action == ["lambda:InvokeFunction"] && jsondecode(output.target_invoke_policy_json).Statement[0].Resource == [var.target_arn]
    error_message = "Internal mode must retain exact least-privilege invoke actions and scope."
  }
}


run "explicit_external_literal_state" {
  command = apply

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
    create_target_role  = false
    target_role_arn     = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0 && length(module.target_role) == 0 && length(module.target_invoke_policy) == 0
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == false
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == null && output.target_invoke_policy_arn == null && output.target_assume_role_policy_json == null && output.target_invoke_policy_json == null
    error_message = "External mode must expose known null created-only outputs."
  }
}


run "explicit_external_ecs_state" {
  command = apply

  variables {
    name                  = "example-schedule"
    schedule_expression   = "rate(1 day)"
    target_arn            = "arn:aws:ecs:us-east-1:123456789012:cluster/example-cluster"
    target_ecs_parameters = { task_definition_arn = "arn:aws:ecs:us-east-1:123456789012:task-definition/example:1" }
    create_target_role    = false
    target_role_arn       = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0 && length(module.target_role) == 0 && length(module.target_invoke_policy) == 0
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == false
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == null && output.target_invoke_policy_arn == null && output.target_assume_role_policy_json == null && output.target_invoke_policy_json == null
    error_message = "External mode must expose known null created-only outputs."
  }
}


run "explicit_external_universal_state" {
  command = apply

  variables {
    name                = "example-schedule"
    schedule_expression = "rate(1 day)"
    target_arn          = "arn:aws:scheduler:::aws-sdk:sqs:sendMessage"
    create_target_role  = false
    target_role_arn     = "arn:aws:iam::123456789012:role/external-role"
  }

  assert {
    condition     = output.group_name == "default"
    error_message = "Omitted group must expose the exact provider-resolved default group."
  }
  assert {
    condition     = length(data.aws_caller_identity.current) == 0 && length(data.aws_partition.current) == 0 && length(data.aws_region.current) == 0 && length(module.target_role) == 0 && length(module.target_invoke_policy) == 0
    error_message = "All five IAM/context collections must match the selected mode."
  }
  assert {
    condition     = output.target_role_created == false
    error_message = "Creation flag must expose the effective mode."
  }
  assert {
    condition     = aws_scheduler_schedule.this.target[0].role_arn == "arn:aws:iam::123456789012:role/external-role" && output.target_role_arn == "arn:aws:iam::123456789012:role/external-role"
    error_message = "Schedule and public output must preserve the selected role ARN exactly."
  }
  assert {
    condition     = output.target_role_name == null && output.target_invoke_policy_arn == null && output.target_assume_role_policy_json == null && output.target_invoke_policy_json == null
    error_message = "External mode must expose known null created-only outputs."
  }
}
