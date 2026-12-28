mock_provider "aws" {}

variables {
  enable_identity_center_scp    = false
  enable_leave_organization_scp = false
  enable_root_access_key_scp    = false
}

run "rejects_private_ipv4_network" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = [format("%d.%d.%d.%d/%d", 10, 0, 0, 0, 8)]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_private_172_network" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = [format("%d.%d.%d.%d/%d", 172, 16, 0, 0, 12)]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_private_192_network" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = [format("%d.%d.%d.%d/%d", 192, 168, 0, 0, 16)]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_private_subnet_with_host_bits" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = [format("%d.%d.%d.%d/%d", 172, 31, 255, 7, 24)]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_unique_local_subnet" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = ["fd12:3456::/48"]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_mapped_single_address" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = [format("::ffff:%d.%d.%d.%d/%d", 203, 0, 113, 7, 128)]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_hexadecimal_mapped_network" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = ["::ffff:cb00:7100/120"]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "broader_prefixes_are_not_wholly_private" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = [
      format("%d.%d.%d.%d/%d", 10, 0, 0, 0, 7),
      format("%d.%d.%d.%d/%d", 172, 16, 0, 0, 11),
      format("%d.%d.%d.%d/%d", 192, 168, 0, 0, 15),
      "fc00::/6",
    ]
  }
  assert {
    condition     = output.network_access_scp_id == null
    error_message = "Broader networks must not be misclassified as entirely private; enabling remains a separate opt-in."
  }
}

run "rejects_unique_local_ipv6_network" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = ["fc00::/7"]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}

run "rejects_invalid_ipv4_mapped_canonical_network" {
  command = plan
  variables {
    network_access_scp_allowed_public_cidrs = [format("::ffff:%d.%d.%d.%d/%d", 203, 0, 113, 0, 120)]
  }
  expect_failures = [var.network_access_scp_allowed_public_cidrs]
}
