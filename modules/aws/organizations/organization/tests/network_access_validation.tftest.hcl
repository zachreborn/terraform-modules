mock_provider "aws" {}

variables {
  enable_identity_center_scp    = false
  enable_leave_organization_scp = false
  enable_root_access_key_scp    = false
}

run "enable_requires_a_network" {
  command = plan
  variables {
    enable_network_access_scp = true
  }
  expect_failures = [terraform_data.network_access_scp_validation]
}

run "attachment_requires_creation_even_with_empty_targets" {
  command = plan
  variables {
    attach_network_access_scp     = true
    network_access_scp_target_ids = []
  }
  expect_failures = [var.attach_network_access_scp]
}

run "rejects_malformed_ipv4" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = ["999.1.1.1/24"]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_malformed_ipv6" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = ["2001:db8::/129"]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_address_without_prefix" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = ["203.0.113.1"]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_null_cidr_element" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = [null]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_ipv4_internet" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = ["0.0.0.0/0"]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_noncanonical_internet_prefix" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = ["203.0.113.1/00"]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_ipv6_internet" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = ["::/0"]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_wildcard_endpoint" {
  command = plan
  variables {
    network_access_scp_allowed_vpce_ids = ["vpce-*"]
  }
  expect_failures = [var.network_access_scp_allowed_vpce_ids]
}
