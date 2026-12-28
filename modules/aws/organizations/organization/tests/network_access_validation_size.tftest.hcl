mock_provider "aws" {}

variables {
  enable_identity_center_scp    = false
  enable_leave_organization_scp = false
  enable_root_access_key_scp    = false
}

run "null_policy_types_fail_creation_prerequisite" {
  command = plan
  variables {
    enable_network_access_scp           = true
    network_access_scp_allowed_vpce_ids = ["vpce-0123456789abcdef0"]
    enabled_policy_types                = null
  }
  expect_failures = [aws_organizations_organization.org]
}

run "empty_policy_types_fail_creation_prerequisite" {
  command = plan
  variables {
    enable_network_access_scp           = true
    network_access_scp_allowed_vpce_ids = ["vpce-0123456789abcdef0"]
    enabled_policy_types                = []
  }
  expect_failures = [aws_organizations_organization.org]
}

run "oversized_policy_fails_before_attachment" {
  command = plan
  variables {
    enable_network_access_scp               = true
    network_access_scp_allowed_public_cidrs = [for i in range(700) : "203.0.${floor(i / 256)}.${i % 256}/32"]
  }
  expect_failures = [terraform_data.network_access_scp_validation]
}

run "disabled_policy_does_not_require_scp_type_or_networks" {
  command = plan
  variables {
    enabled_policy_types = []
    feature_set          = "CONSOLIDATED_BILLING"
  }

  assert {
    condition     = length(module.network_access_scp) == 0
    error_message = "Disabled network enforcement must not impose organization prerequisites."
  }
}
