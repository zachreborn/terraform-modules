terraform {
  required_version = ">= 1.4.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.14.0"
    }
  }
}

variable "create_target_role" {
  type = bool
}

variable "resolved_role_arn" {
  type    = string
  default = null
}

# The non-null object has a possibly null ARN. Its unmocked computed output
# ensures the ARN's nullness is unknown until apply, including the null case.
resource "terraform_data" "role_identity" {
  input = { arn = var.resolved_role_arn }
}

module "schedule" {
  source = "../../.."

  name                = "deferred-role"
  schedule_expression = "rate(1 day)"
  target_arn          = "arn:aws:lambda:us-east-1:123456789012:function:example"
  create_target_role  = var.create_target_role
  target_role_arn     = terraform_data.role_identity.output.arn
}

output "external_role_arn" {
  value = terraform_data.role_identity.output.arn
}

output "target_role_created" {
  value = module.schedule.target_role_created
}
