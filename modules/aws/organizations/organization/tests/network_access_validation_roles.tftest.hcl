mock_provider "aws" {}

variables {
  enable_identity_center_scp    = false
  enable_leave_organization_scp = false
  enable_root_access_key_scp    = false
}

run "rejects_vpc_instead_of_endpoint" {
  command = plan
  variables {
    network_access_scp_allowed_vpce_ids = ["vpc-0123456789abcdef0"]
  }
  expect_failures = [var.network_access_scp_allowed_vpce_ids]
}

run "rejects_wildcard_role_name" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:iam::123456789012:role/Recovery*"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_wildcard_account" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:iam::*:role/Recovery"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_root_exception" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:iam::123456789012:root"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_user_exception" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:iam::123456789012:user/Administrator"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_role_session_exception" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:sts::123456789012:assumed-role/Recovery/session"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_empty_role_path" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:iam::123456789012:role/"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_invalid_attachment_target" {
  command = plan
  variables {
    network_access_scp_target_ids = ["*"]
  }
  expect_failures = [var.network_access_scp_target_ids]
}

run "creation_requires_service_control_policy_type" {
  command = plan
  variables {
    enable_network_access_scp               = true
    network_access_scp_allowed_public_cidrs = ["203.0.113.0/24"]
    enabled_policy_types                    = ["TAG_POLICY"]
  }
  expect_failures = [aws_organizations_organization.org]
}

run "creation_requires_all_features" {
  command = plan
  variables {
    enable_network_access_scp               = true
    network_access_scp_allowed_public_cidrs = ["203.0.113.0/24"]
    feature_set                             = "CONSOLIDATED_BILLING"
  }
  expect_failures = [aws_organizations_organization.org]
}
