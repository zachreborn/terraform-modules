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

run "rejects_phase1_mlkem_37" {
  command = plan
  variables {
    tunnel_phase1_dh_group_numbers = ["37"]
  }
  expect_failures = [var.tunnel_phase1_dh_group_numbers]
}

run "rejects_phase2_mlkem_35" {
  command = plan
  variables {
    tunnel_phase2_dh_group_numbers = ["35"]
  }
  expect_failures = [var.tunnel_phase2_dh_group_numbers]
}

run "rejects_phase2_mlkem_36" {
  command = plan
  variables {
    tunnel_phase2_dh_group_numbers = ["36"]
  }
  expect_failures = [var.tunnel_phase2_dh_group_numbers]
}

run "rejects_phase2_mlkem_37" {
  command = plan
  variables {
    tunnel_phase2_dh_group_numbers = ["37"]
  }
  expect_failures = [var.tunnel_phase2_dh_group_numbers]
}
