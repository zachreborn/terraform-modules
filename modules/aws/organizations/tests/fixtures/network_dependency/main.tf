terraform {
  required_version = ">= 1.9.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0"
    }
  }
}

resource "terraform_data" "endpoint" {
  input = {
    organization_id = module.organizations.organization_id
    endpoint_id     = "vpce-0123456789abcdef0"
  }
}

module "organizations" {
  source = "../../.."

  network_access_scp_allowed_vpce_ids = [terraform_data.endpoint.output.endpoint_id]

  organization = {
    enabled_policy_types          = ["SERVICE_CONTROL_POLICY"]
    enable_identity_center_scp    = false
    enable_leave_organization_scp = false
    enable_root_access_key_scp    = false
    enable_network_access_scp     = true
  }
}

output "organization_id" {
  description = "The organization identifier must be independent of its approved networks."
  value       = module.organizations.organization_id
}
