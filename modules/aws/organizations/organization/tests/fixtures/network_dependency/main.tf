terraform {
  required_version = ">= 1.9.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0"
    }
  }
}

# Model an endpoint whose configuration is derived from the organization,
# without provisioning a network or requiring an additional provider.
resource "terraform_data" "endpoint" {
  input = {
    organization_id = module.organization.id
    endpoint_id     = "vpce-0123456789abcdef0"
  }
}

module "organization" {
  source = "../../.."

  enable_identity_center_scp    = false
  enable_leave_organization_scp = false
  enable_root_access_key_scp    = false

  enable_network_access_scp           = true
  network_access_scp_allowed_vpce_ids = [terraform_data.endpoint.output.endpoint_id]
}

output "organization_id" {
  description = "The organization must be independently plannable before the endpoint."
  value       = module.organization.id
}
