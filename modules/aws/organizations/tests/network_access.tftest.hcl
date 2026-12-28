mock_provider "aws" {
  mock_resource "aws_organizations_organization" {
    defaults = {
      roots = [{
        id           = "r-abcd1234"
        arn          = "arn:aws:organizations::123456789012:root/o-abcd1234/r-abcd1234"
        name         = "Root"
        policy_types = []
      }]
    }
  }
  mock_resource "aws_organizations_policy" {
    defaults = {
      id  = "p-network1234"
      arn = "arn:aws:organizations::123456789012:policy/o-abcd1234/service_control_policy/p-network1234"
    }
  }
}

run "wrapper_network_defaults_remain_disabled" {
  command = plan
  variables {
    organization = {
      enabled_policy_types = ["SERVICE_CONTROL_POLICY"]
    }
  }
  assert {
    condition = (
      output.organization.network_access_scp_id == null &&
      output.organization.network_access_scp_content == null &&
      length(output.organization.network_access_scp_attachment_target_ids) == 0
    )
    error_message = "Omitted wrapper fields must preserve child-owned disabled defaults."
  }
}

run "wrapper_network_all_fields_are_forwarded" {
  command = plan
  variables {
    organization = {
      enabled_policy_types                       = ["SERVICE_CONTROL_POLICY"]
      enable_network_access_scp                  = true
      attach_network_access_scp                  = true
      network_access_scp_allowed_public_cidrs    = [format("%d.%d.%d.%d/%d", 203, 0, 113, 0, 24)]
      network_access_scp_allowed_vpce_ids        = ["vpce-0123456789abcdef0"]
      network_access_scp_exempted_role_arns      = ["arn:aws:iam::123456789012:role/team!security/Recovery"]
      network_access_scp_target_ids              = ["222222222222"]
      network_access_scp_name                    = "WrapperNetworkPerimeter"
      network_access_scp_description             = "Wrapper-specific network policy."
      network_access_scp_skip_destroy            = true
      network_access_scp_attachment_skip_destroy = true
      tags                                       = { Team = "Security" }
    }
  }
  assert {
    condition = (
      output.organization.network_access_scp_id == "p-network1234" &&
      output.organization.network_access_scp_arn == "arn:aws:organizations::123456789012:policy/o-abcd1234/service_control_policy/p-network1234" &&
      output.organization.network_access_scp_attachment_target_ids == tolist(["222222222222"])
    )
    error_message = "The wrapper must enable and attach the policy at the selected target and expose child outputs."
  }
  assert {
    condition = jsondecode(output.organization.network_access_scp_content).Statement[0].Condition == {
      BoolIfExists = {
        "aws:PrincipalIsAWSService" = "false"
        "aws:ViaAWSService"         = "false"
      }
      NotIpAddressIfExists = {
        "aws:SourceIp" = [format("%d.%d.%d.%d/%d", 203, 0, 113, 0, 24)]
      }
      StringNotEqualsIfExists = {
        "aws:SourceVpce" = ["vpce-0123456789abcdef0"]
      }
      ArnNotEqualsIfExists = {
        "aws:PrincipalArn" = ["arn:aws:iam::123456789012:role/team!security/Recovery"]
      }
    }
    error_message = "Public networks, private endpoints, and exact-role exceptions must all reach the policy through the wrapper."
  }
}

run "wrapper_network_creation_does_not_imply_attachment" {
  command = plan
  variables {
    organization = {
      enabled_policy_types                = ["SERVICE_CONTROL_POLICY"]
      enable_network_access_scp           = true
      network_access_scp_allowed_vpce_ids = ["vpce-0123456789abcdef0"]
    }
  }
  assert {
    condition = (
      output.organization.network_access_scp_id == "p-network1234" &&
      length(output.organization.network_access_scp_attachment_target_ids) == 0
    )
    error_message = "Opting into wrapper policy creation alone must not silently opt into attachment."
  }
}
