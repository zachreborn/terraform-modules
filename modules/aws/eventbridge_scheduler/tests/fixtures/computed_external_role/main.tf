terraform {
  # Test-only built-in resource; does not change the production module's floor.
  required_version = ">= 1.4.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.14.0"
    }
  }
}

# This engine-evaluated output has unknown nullness on a fresh plan. Do not mock
# it or substitute the known input: that would hide the original count failure.
resource "terraform_data" "external_role_identity" {
  input = "arn:aws:iam::123456789012:role/computed-external-role"
}

module "schedule" {
  source = "../../.."

  name                = "computed-external-schedule"
  schedule_expression = "rate(1 day)"
  target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  create_target_role  = false
  target_role_arn     = terraform_data.external_role_identity.output
}

output "external_role_arn" {
  value = terraform_data.external_role_identity.output
}

output "schedule" {
  value = module.schedule
}
