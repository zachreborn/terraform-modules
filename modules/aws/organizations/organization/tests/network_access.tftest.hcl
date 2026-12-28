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

run "disabled_by_default" {
  command = plan

  assert {
    condition = (
      length(module.network_access_scp) == 0 &&
      length(terraform_data.network_access_scp_validation) == 0 &&
      length(aws_organizations_policy_attachment.network_access_scp) == 0 &&
      output.network_access_scp_id == null &&
      output.network_access_scp_arn == null &&
      output.network_access_scp_content == null &&
      length(output.network_access_scp_attachment_target_ids) == 0
    )
    error_message = "Default callers must create no network policy or attachments and expose null/empty outputs."
  }
}

run "public_only_policy_is_created_unattached" {
  command = plan

  variables {
    enable_network_access_scp               = true
    network_access_scp_allowed_public_cidrs = ["203.0.113.17/24", "2001:db8:1234::1/48", "203.0.113.0/24"]
  }

  assert {
    condition = jsondecode(output.network_access_scp_content) == {
      Version = "2012-10-17"
      Statement = [{
        Sid      = "DenyAccessOutsideApprovedNetworks"
        Effect   = "Deny"
        Action   = "*"
        Resource = "*"
        Condition = {
          BoolIfExists = {
            "aws:PrincipalIsAWSService" = "false"
            "aws:ViaAWSService"         = "false"
          }
          NotIpAddressIfExists = {
            "aws:SourceIp" = ["2001:db8:1234::/48", "203.0.113.0/24"]
          }
        }
      }]
    }
    error_message = "The exact public-only deny must canonicalize IPv4/IPv6, preserve missing-key denial, and omit all other bypasses."
  }

  assert {
    condition = (
      output.network_access_scp_id == "p-network1234" &&
      output.network_access_scp_arn == "arn:aws:organizations::123456789012:policy/o-abcd1234/service_control_policy/p-network1234" &&
      length(output.network_access_scp_attachment_target_ids) == 0 &&
      length(aws_organizations_policy_attachment.network_access_scp) == 0
    )
    error_message = "Policy outputs must come from the child module and creation must not opt into attachment."
  }
}

run "root_attachment_requires_explicit_opt_in" {
  command = plan

  variables {
    enable_network_access_scp               = true
    attach_network_access_scp               = true
    network_access_scp_allowed_public_cidrs = ["203.0.113.0/24"]
  }

  assert {
    condition = (
      toset(keys(aws_organizations_policy_attachment.network_access_scp)) == toset(["root"]) &&
      aws_organizations_policy_attachment.network_access_scp["root"].target_id == "r-abcd1234" &&
      aws_organizations_policy_attachment.network_access_scp["root"].policy_id == output.network_access_scp_id &&
      !aws_organizations_policy_attachment.network_access_scp["root"].skip_destroy &&
      output.network_access_scp_attachment_target_ids == tolist(["r-abcd1234"])
    )
    error_message = "An explicitly requested root attachment must wire the child policy ID, use a static key, and remain detachable."
  }
}

run "pilot_targets_are_sorted_and_deduplicated" {
  command = plan

  variables {
    enable_network_access_scp               = true
    attach_network_access_scp               = true
    network_access_scp_allowed_public_cidrs = ["203.0.113.0/24"]
    network_access_scp_target_ids           = ["ou-abcd-11111111", "222222222222", "ou-abcd-11111111"]
  }

  assert {
    condition = (
      output.network_access_scp_attachment_target_ids == tolist(["222222222222", "ou-abcd-11111111"]) &&
      alltrue([
        for id, attachment in aws_organizations_policy_attachment.network_access_scp :
        attachment.target_id == id && attachment.policy_id == output.network_access_scp_id
      ])
    )
    error_message = "Pilot attachments must target exactly the selected accounts/OUs, once each, using the child policy ID."
  }
}

run "explicit_empty_targets_attach_nowhere" {
  command = plan

  variables {
    enable_network_access_scp               = true
    attach_network_access_scp               = true
    network_access_scp_allowed_public_cidrs = ["203.0.113.0/24"]
    network_access_scp_target_ids           = []
  }

  assert {
    condition     = length(module.network_access_scp) == 1 && length(output.network_access_scp_attachment_target_ids) == 0
    error_message = "An explicit empty target list must not fall back to the organization root."
  }
}

run "private_only_policy_has_no_public_exception" {
  command = plan

  variables {
    enable_network_access_scp           = true
    network_access_scp_allowed_vpce_ids = ["vpce-0123456789abcdef0", "vpce-0123456789abcdef0"]
  }

  assert {
    condition = jsondecode(output.network_access_scp_content).Statement[0].Condition == {
      BoolIfExists = {
        "aws:PrincipalIsAWSService" = "false"
        "aws:ViaAWSService"         = "false"
      }
      StringNotEqualsIfExists = {
        "aws:SourceVpce" = ["vpce-0123456789abcdef0"]
      }
    }
    error_message = "Private-only mode must deny missing/unapproved endpoints with no empty-IP operator or private-address bypass."
  }
}

run "dual_path_and_exact_role_exceptions_share_one_condition" {
  command = plan

  variables {
    enable_network_access_scp               = true
    network_access_scp_allowed_public_cidrs = ["203.0.113.0/24"]
    network_access_scp_allowed_vpce_ids     = ["vpce-fffffffffffffffff", "vpce-0123456789abcdef0", "vpce-fffffffffffffffff"]
    network_access_scp_exempted_role_arns = [
      "arn:aws:iam::222222222222:role/platform/Automation",
      "arn:aws:iam::111111111111:role/Recovery",
      "arn:aws:iam::222222222222:role/platform/Automation",
    ]
  }

  assert {
    condition = jsondecode(output.network_access_scp_content).Statement[0].Condition == {
      BoolIfExists = {
        "aws:PrincipalIsAWSService" = "false"
        "aws:ViaAWSService"         = "false"
      }
      NotIpAddressIfExists = {
        "aws:SourceIp" = ["203.0.113.0/24"]
      }
      StringNotEqualsIfExists = {
        "aws:SourceVpce" = ["vpce-0123456789abcdef0", "vpce-fffffffffffffffff"]
      }
      ArnNotEqualsIfExists = {
        "aws:PrincipalArn" = [
          "arn:aws:iam::111111111111:role/Recovery",
          "arn:aws:iam::222222222222:role/platform/Automation",
        ]
      }
    }
    error_message = "Alternative networks and exact role exceptions must be sorted/deduplicated AND conditions in the same deny statement."
  }
}

run "ipv6_only_is_supported" {
  command = plan

  variables {
    enable_network_access_scp               = true
    network_access_scp_allowed_public_cidrs = ["2001:db8:1234::/48"]
  }

  assert {
    condition     = jsondecode(output.network_access_scp_content).Statement[0].Condition.NotIpAddressIfExists["aws:SourceIp"] == ["2001:db8:1234::/48"]
    error_message = "IPv6-only allowlists must not introduce an IPv4 exception."
  }
}

run "configured_targets_do_not_override_attachment_toggle" {
  command = plan

  variables {
    enable_network_access_scp               = true
    network_access_scp_allowed_public_cidrs = ["203.0.113.0/24"]
    network_access_scp_target_ids           = ["r-abcd1234"]
  }

  assert {
    condition     = length(output.network_access_scp_attachment_target_ids) == 0
    error_message = "Supplying targets without opting into attachment must not enforce the policy."
  }
}

run "attachment_retention_is_explicit" {
  command = plan

  variables {
    enable_network_access_scp                  = true
    attach_network_access_scp                  = true
    network_access_scp_allowed_vpce_ids        = ["vpce-0123456789abcdef0"]
    network_access_scp_target_ids              = ["222222222222"]
    network_access_scp_attachment_skip_destroy = true
    network_access_scp_skip_destroy            = true
    network_access_scp_name                    = "ReviewedNetworkPerimeter"
    network_access_scp_description             = "Reviewed deployment configuration."
    tags = {
      Team = "Security"
      Name = "ExplicitTagOverride"
    }
  }

  assert {
    condition     = aws_organizations_policy_attachment.network_access_scp["222222222222"].skip_destroy
    error_message = "Attachment retention must be passed through only when explicitly requested."
  }
}

run "explicit_root_uses_id_address" {
  command = plan

  variables {
    enable_network_access_scp           = true
    attach_network_access_scp           = true
    network_access_scp_allowed_vpce_ids = ["vpce-0123456789abcdef0"]
    network_access_scp_target_ids       = ["r-abcd1234"]
  }

  assert {
    condition = (
      toset(keys(aws_organizations_policy_attachment.network_access_scp)) == toset(["r-abcd1234"]) &&
      aws_organizations_policy_attachment.network_access_scp["r-abcd1234"].target_id == "r-abcd1234" &&
      aws_organizations_policy_attachment.network_access_scp["r-abcd1234"].policy_id == output.network_access_scp_id &&
      length(terraform_data.network_access_scp_validation) == 1
    )
    error_message = "Explicit roots retain ID-keyed addresses and a validation guard; switching from null requires the documented state move."
  }
}

run "pilot_and_root_attachments_can_overlap" {
  command = plan
  variables {
    enable_network_access_scp           = true
    attach_network_access_scp           = true
    network_access_scp_allowed_vpce_ids = ["vpce-0123456789abcdef0"]
    network_access_scp_target_ids       = ["ou-abcd-11111111", "r-abcd1234"]
  }
  assert {
    condition = (
      toset(keys(aws_organizations_policy_attachment.network_access_scp)) == toset(["ou-abcd-11111111", "r-abcd1234"]) &&
      alltrue([
        for id, attachment in aws_organizations_policy_attachment.network_access_scp :
        attachment.target_id == id && attachment.policy_id == output.network_access_scp_id
      ])
    )
    error_message = "Additive rollout must retain the pilot attachment while adding coverage at the root."
  }
}
