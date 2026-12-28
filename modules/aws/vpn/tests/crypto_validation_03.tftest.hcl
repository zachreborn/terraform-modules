mock_provider "aws" {
  mock_resource "aws_vpn_gateway" { defaults = { id = "vgw-0123456789abcdef0" } }
  mock_resource "aws_customer_gateway" { defaults = { id = "cgw-0123456789abcdef0" } }
}

variables {
  name             = "crypto-test"
  vpc_id           = "vpc-0123456789abcdef0"
  customer_gw_name = ["second-site", "first-site"]
  ip_address       = ["192.0.2.20", "192.0.2.10"]
}

run "rejects_phase1_integrity_algorithms_empty" {
  command = plan
  variables {
    tunnel_phase1_integrity_algorithms = []
  }
  expect_failures = [var.tunnel_phase1_integrity_algorithms]
}

run "rejects_phase1_integrity_algorithms_invalid_member" {
  command = plan
  variables {
    tunnel_phase1_integrity_algorithms = ["SHA2-256", "invalid"]
  }
  expect_failures = [var.tunnel_phase1_integrity_algorithms]
}

run "rejects_phase1_integrity_algorithms_null" {
  command = plan
  variables {
    tunnel_phase1_integrity_algorithms = null
  }
  expect_failures = [var.tunnel_phase1_integrity_algorithms]
}

run "rejects_phase1_integrity_algorithms_null_member" {
  command = plan
  variables {
    tunnel_phase1_integrity_algorithms = ["SHA2-256", null]
  }
  expect_failures = [var.tunnel_phase1_integrity_algorithms]
}

run "rejects_phase2_integrity_algorithms_empty" {
  command = plan
  variables {
    tunnel_phase2_integrity_algorithms = []
  }
  expect_failures = [var.tunnel_phase2_integrity_algorithms]
}

run "rejects_phase2_integrity_algorithms_invalid_member" {
  command = plan
  variables {
    tunnel_phase2_integrity_algorithms = ["SHA2-256", "invalid"]
  }
  expect_failures = [var.tunnel_phase2_integrity_algorithms]
}

run "rejects_phase2_integrity_algorithms_null" {
  command = plan
  variables {
    tunnel_phase2_integrity_algorithms = null
  }
  expect_failures = [var.tunnel_phase2_integrity_algorithms]
}

run "rejects_phase2_integrity_algorithms_null_member" {
  command = plan
  variables {
    tunnel_phase2_integrity_algorithms = ["SHA2-256", null]
  }
  expect_failures = [var.tunnel_phase2_integrity_algorithms]
}

run "rejects_phase1_mlkem_35" {
  command = plan
  variables {
    tunnel_phase1_dh_group_numbers = ["35"]
  }
  expect_failures = [var.tunnel_phase1_dh_group_numbers]
}

run "rejects_phase1_mlkem_36" {
  command = plan
  variables {
    tunnel_phase1_dh_group_numbers = ["36"]
  }
  expect_failures = [var.tunnel_phase1_dh_group_numbers]
}
