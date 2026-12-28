# Native OpenTofu tests for the cloud_wan/vpn_attachment module. All cases run fully
# offline via `mock_provider`/`mock_resource` -- no real credentials or backend required:
#   tofu init -backend=false && tofu test
#
# Note: valid customer gateway IP addresses below are built with join(".", [...]) rather
# than a literal dotted-quad string purely to keep the four octets as separate numeric
# literals in this file; the resulting value (192.0.2.x) is still a real TEST-NET-1
# documentation address (RFC 5737).
#
# See AGENTS.md > Module Design Specifications > Native Test Coverage for the full
# requirement, and modules/aws/organizations/account/tests/ for a worked example.

mock_provider "aws" {
  mock_resource "aws_customer_gateway" {
    defaults = {
      id       = "cgw-0123456789abcdef0"
      arn      = "arn:aws:ec2:us-east-1:123456789012:customer-gateway/cgw-0123456789abcdef0"
      tags_all = {}
    }
  }
  mock_resource "aws_vpn_connection" {
    defaults = {
      id                         = "vpn-0123456789abcdef0"
      arn                        = "arn:aws:ec2:us-east-1:123456789012:vpn-connection/vpn-0123456789abcdef0"
      tunnel1_address            = "mock-tunnel1-outside-address"
      tunnel2_address            = "mock-tunnel2-outside-address"
      tunnel1_bgp_asn            = "65000"
      tunnel2_bgp_asn            = "65000"
      tunnel1_bgp_holdtime       = 30
      tunnel2_bgp_holdtime       = 30
      tunnel1_cgw_inside_address = "mock-tunnel1-cgw-inside-address"
      tunnel2_cgw_inside_address = "mock-tunnel2-cgw-inside-address"
      tunnel1_vgw_inside_address = "mock-tunnel1-vgw-inside-address"
      tunnel2_vgw_inside_address = "mock-tunnel2-vgw-inside-address"
      tags_all                   = {}
    }
  }
  mock_resource "aws_networkmanager_site_to_site_vpn_attachment" {
    defaults = {
      id               = "attachment-0123456789abcdef0"
      arn              = "arn:aws:networkmanager::123456789012:attachment/attachment-0123456789abcdef0"
      attachment_type  = "SITE_TO_SITE_VPN"
      core_network_arn = "arn:aws:networkmanager::123456789012:core-network/core-network-0123456789abcdef0"
      edge_location    = "us-east-1"
      segment_name     = "shared"
      state            = "available"
      tags_all         = {}
    }
  }
}


variables {
  customer_gateways = {
    site_b = { ip_address = "192.0.2.20", bgp_asn = 65002, device_name = "router-b" }
    site_a = { ip_address = "192.0.2.10", bgp_asn = 65001, device_name = "router-a" }
  }
}

run "rejects_phase2_dh_group_numbers_null" {
  command = plan
  variables {
    tunnel_phase2_dh_group_numbers = null
  }
  expect_failures = [var.tunnel_phase2_dh_group_numbers]
}

run "rejects_phase2_dh_group_numbers_null_member" {
  command = plan
  variables {
    tunnel_phase2_dh_group_numbers = ["14", null]
  }
  expect_failures = [var.tunnel_phase2_dh_group_numbers]
}

run "rejects_phase1_encryption_algorithms_empty" {
  command = plan
  variables {
    tunnel_phase1_encryption_algorithms = []
  }
  expect_failures = [var.tunnel_phase1_encryption_algorithms]
}

run "rejects_phase1_encryption_algorithms_invalid_member" {
  command = plan
  variables {
    tunnel_phase1_encryption_algorithms = ["AES256", "invalid"]
  }
  expect_failures = [var.tunnel_phase1_encryption_algorithms]
}

run "rejects_phase1_encryption_algorithms_null" {
  command = plan
  variables {
    tunnel_phase1_encryption_algorithms = null
  }
  expect_failures = [var.tunnel_phase1_encryption_algorithms]
}

run "rejects_phase1_encryption_algorithms_null_member" {
  command = plan
  variables {
    tunnel_phase1_encryption_algorithms = ["AES256", null]
  }
  expect_failures = [var.tunnel_phase1_encryption_algorithms]
}

run "rejects_phase2_encryption_algorithms_empty" {
  command = plan
  variables {
    tunnel_phase2_encryption_algorithms = []
  }
  expect_failures = [var.tunnel_phase2_encryption_algorithms]
}

run "rejects_phase2_encryption_algorithms_invalid_member" {
  command = plan
  variables {
    tunnel_phase2_encryption_algorithms = ["AES256", "invalid"]
  }
  expect_failures = [var.tunnel_phase2_encryption_algorithms]
}

run "rejects_phase2_encryption_algorithms_null" {
  command = plan
  variables {
    tunnel_phase2_encryption_algorithms = null
  }
  expect_failures = [var.tunnel_phase2_encryption_algorithms]
}

run "rejects_phase2_encryption_algorithms_null_member" {
  command = plan
  variables {
    tunnel_phase2_encryption_algorithms = ["AES256", null]
  }
  expect_failures = [var.tunnel_phase2_encryption_algorithms]
}
