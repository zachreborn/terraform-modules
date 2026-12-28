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

run "vgw_defaults" {
  command = apply
  variables {
    enable_transit_gateway_attachment = false
    transit_gateway_id                = "tgw-0123456789abcdef0"
  }
  override_resource {
    target = aws_customer_gateway.customer_gateway[0]
    values = { id = "cgw-00000000000000000" }
  }
  override_resource {
    target = aws_customer_gateway.customer_gateway[1]
    values = { id = "cgw-00000000000000001" }
  }
  assert {
    condition     = length(aws_vpn_connection.vpn_connection_vpn_gateway_attachment) == 2 && length(aws_vpn_connection.vpn_connection_transit_gateway_attachment) == 0 && length(aws_vpn_gateway.vpn_gateway) == 1
    error_message = "Preserve counted branch identities."
  }
  assert {
    condition     = output.customer_gateway_id == ["cgw-00000000000000000", "cgw-00000000000000001"] && output.customer_gateway_type == ["ipsec.1", "ipsec.1"]
    error_message = "Keep existing customer list outputs."
  }
  assert {
    condition     = output.vpn_gateway_id == ["vgw-0123456789abcdef0"]
    error_message = "Keep gateway output shape."
  }
  assert {
    condition     = alltrue([for i, c in aws_vpn_connection.vpn_connection_vpn_gateway_attachment : c.customer_gateway_id == aws_customer_gateway.customer_gateway[i].id && aws_customer_gateway.customer_gateway[i].ip_address == var.ip_address[i] && aws_customer_gateway.customer_gateway[i].tags.Name == "${var.customer_gw_name[i]}_customer_gw"])
    error_message = "Customer order and connection wiring must match input order."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_vpn_gateway_attachment : c.vpn_gateway_id == aws_vpn_gateway.vpn_gateway[0].id])
    error_message = "Preserve gateway reference."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_vpn_gateway_attachment : c.tunnel1_ike_versions == toset(["ikev2"]) && c.tunnel1_phase1_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel1_phase2_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel1_phase1_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel1_phase2_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel1_phase1_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel1_phase2_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel1_startup_action == "add"])
    error_message = "Tunnel 1 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_vpn_gateway_attachment : c.tunnel2_ike_versions == toset(["ikev2"]) && c.tunnel2_phase1_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel2_phase2_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel2_phase1_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel2_phase2_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel2_phase1_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel2_phase2_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel2_startup_action == "add"])
    error_message = "Tunnel 2 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = jsonencode(output.tunnel_options) == jsonencode([{ ike_versions = ["ikev2"], phase1_dh_group_numbers = ["14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"], phase2_dh_group_numbers = ["14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"], phase1_encryption_algorithms = ["AES256", "AES256-GCM-16"], phase2_encryption_algorithms = ["AES256", "AES256-GCM-16"], phase1_integrity_algorithms = ["SHA2-256", "SHA2-384", "SHA2-512"], phase2_integrity_algorithms = ["SHA2-256", "SHA2-384", "SHA2-512"], startup_action = "add" }, { ike_versions = ["ikev2"], phase1_dh_group_numbers = ["14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"], phase2_dh_group_numbers = ["14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"], phase1_encryption_algorithms = ["AES256", "AES256-GCM-16"], phase2_encryption_algorithms = ["AES256", "AES256-GCM-16"], phase1_integrity_algorithms = ["SHA2-256", "SHA2-384", "SHA2-512"], phase2_integrity_algorithms = ["SHA2-256", "SHA2-384", "SHA2-512"], startup_action = "add" }])
    error_message = "Output must be exact sorted string proposals per connection, with no secrets."
  }
}

run "vgw_overrides" {
  command = apply
  variables {
    enable_transit_gateway_attachment   = false
    transit_gateway_id                  = "tgw-0123456789abcdef0"
    tunnel_ike_versions                 = ["ikev2", "ikev1"]
    tunnel_phase1_dh_group_numbers      = ["24", "2", "14"]
    tunnel_phase2_dh_group_numbers      = ["5", "24", "2"]
    tunnel_phase1_encryption_algorithms = ["AES128-GCM-16", "AES128"]
    tunnel_phase2_encryption_algorithms = ["AES128", "AES128-GCM-16"]
    tunnel_phase1_integrity_algorithms  = ["SHA2-256", "SHA1"]
    tunnel_phase2_integrity_algorithms  = ["SHA1", "SHA2-384"]
    tunnel_startup_action               = "start"
  }
  override_resource {
    target = aws_customer_gateway.customer_gateway[0]
    values = { id = "cgw-00000000000000000" }
  }
  override_resource {
    target = aws_customer_gateway.customer_gateway[1]
    values = { id = "cgw-00000000000000001" }
  }
  assert {
    condition     = length(aws_vpn_connection.vpn_connection_vpn_gateway_attachment) == 2 && length(aws_vpn_connection.vpn_connection_transit_gateway_attachment) == 0 && length(aws_vpn_gateway.vpn_gateway) == 1
    error_message = "Preserve counted branch identities."
  }
  assert {
    condition     = output.customer_gateway_id == ["cgw-00000000000000000", "cgw-00000000000000001"] && output.customer_gateway_type == ["ipsec.1", "ipsec.1"]
    error_message = "Keep existing customer list outputs."
  }
  assert {
    condition     = output.vpn_gateway_id == ["vgw-0123456789abcdef0"]
    error_message = "Keep gateway output shape."
  }
  assert {
    condition     = alltrue([for i, c in aws_vpn_connection.vpn_connection_vpn_gateway_attachment : c.customer_gateway_id == aws_customer_gateway.customer_gateway[i].id && aws_customer_gateway.customer_gateway[i].ip_address == var.ip_address[i] && aws_customer_gateway.customer_gateway[i].tags.Name == "${var.customer_gw_name[i]}_customer_gw"])
    error_message = "Customer order and connection wiring must match input order."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_vpn_gateway_attachment : c.vpn_gateway_id == aws_vpn_gateway.vpn_gateway[0].id])
    error_message = "Preserve gateway reference."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_vpn_gateway_attachment : c.tunnel1_ike_versions == toset(["ikev2", "ikev1"]) && c.tunnel1_phase1_dh_group_numbers == toset([24, 2, 14]) && c.tunnel1_phase2_dh_group_numbers == toset([5, 24, 2]) && c.tunnel1_phase1_encryption_algorithms == toset(["AES128-GCM-16", "AES128"]) && c.tunnel1_phase2_encryption_algorithms == toset(["AES128", "AES128-GCM-16"]) && c.tunnel1_phase1_integrity_algorithms == toset(["SHA2-256", "SHA1"]) && c.tunnel1_phase2_integrity_algorithms == toset(["SHA1", "SHA2-384"]) && c.tunnel1_startup_action == "start"])
    error_message = "Tunnel 1 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_vpn_gateway_attachment : c.tunnel2_ike_versions == toset(["ikev2", "ikev1"]) && c.tunnel2_phase1_dh_group_numbers == toset([24, 2, 14]) && c.tunnel2_phase2_dh_group_numbers == toset([5, 24, 2]) && c.tunnel2_phase1_encryption_algorithms == toset(["AES128-GCM-16", "AES128"]) && c.tunnel2_phase2_encryption_algorithms == toset(["AES128", "AES128-GCM-16"]) && c.tunnel2_phase1_integrity_algorithms == toset(["SHA2-256", "SHA1"]) && c.tunnel2_phase2_integrity_algorithms == toset(["SHA1", "SHA2-384"]) && c.tunnel2_startup_action == "start"])
    error_message = "Tunnel 2 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = jsonencode(output.tunnel_options) == jsonencode([{ ike_versions = ["ikev1", "ikev2"], phase1_dh_group_numbers = ["14", "2", "24"], phase2_dh_group_numbers = ["2", "24", "5"], phase1_encryption_algorithms = ["AES128", "AES128-GCM-16"], phase2_encryption_algorithms = ["AES128", "AES128-GCM-16"], phase1_integrity_algorithms = ["SHA1", "SHA2-256"], phase2_integrity_algorithms = ["SHA1", "SHA2-384"], startup_action = "start" }, { ike_versions = ["ikev1", "ikev2"], phase1_dh_group_numbers = ["14", "2", "24"], phase2_dh_group_numbers = ["2", "24", "5"], phase1_encryption_algorithms = ["AES128", "AES128-GCM-16"], phase2_encryption_algorithms = ["AES128", "AES128-GCM-16"], phase1_integrity_algorithms = ["SHA1", "SHA2-256"], phase2_integrity_algorithms = ["SHA1", "SHA2-384"], startup_action = "start" }])
    error_message = "Output must be exact sorted string proposals per connection, with no secrets."
  }
}

run "tgw_defaults" {
  command = apply
  variables {
    enable_transit_gateway_attachment = true
    transit_gateway_id                = "tgw-0123456789abcdef0"
  }
  override_resource {
    target = aws_customer_gateway.customer_gateway[0]
    values = { id = "cgw-00000000000000000" }
  }
  override_resource {
    target = aws_customer_gateway.customer_gateway[1]
    values = { id = "cgw-00000000000000001" }
  }
  assert {
    condition     = length(aws_vpn_connection.vpn_connection_transit_gateway_attachment) == 2 && length(aws_vpn_connection.vpn_connection_vpn_gateway_attachment) == 0 && length(aws_vpn_gateway.vpn_gateway) == 0
    error_message = "Preserve counted branch identities."
  }
  assert {
    condition     = output.customer_gateway_id == ["cgw-00000000000000000", "cgw-00000000000000001"] && output.customer_gateway_type == ["ipsec.1", "ipsec.1"]
    error_message = "Keep existing customer list outputs."
  }
  assert {
    condition     = output.vpn_gateway_id == []
    error_message = "Keep gateway output shape."
  }
  assert {
    condition     = alltrue([for i, c in aws_vpn_connection.vpn_connection_transit_gateway_attachment : c.customer_gateway_id == aws_customer_gateway.customer_gateway[i].id && aws_customer_gateway.customer_gateway[i].ip_address == var.ip_address[i] && aws_customer_gateway.customer_gateway[i].tags.Name == "${var.customer_gw_name[i]}_customer_gw"])
    error_message = "Customer order and connection wiring must match input order."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_transit_gateway_attachment : c.transit_gateway_id == var.transit_gateway_id])
    error_message = "Preserve gateway reference."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_transit_gateway_attachment : c.tunnel1_ike_versions == toset(["ikev2"]) && c.tunnel1_phase1_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel1_phase2_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel1_phase1_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel1_phase2_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel1_phase1_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel1_phase2_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel1_startup_action == "add"])
    error_message = "Tunnel 1 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_transit_gateway_attachment : c.tunnel2_ike_versions == toset(["ikev2"]) && c.tunnel2_phase1_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel2_phase2_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel2_phase1_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel2_phase2_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel2_phase1_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel2_phase2_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel2_startup_action == "add"])
    error_message = "Tunnel 2 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = jsonencode(output.tunnel_options) == jsonencode([{ ike_versions = ["ikev2"], phase1_dh_group_numbers = ["14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"], phase2_dh_group_numbers = ["14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"], phase1_encryption_algorithms = ["AES256", "AES256-GCM-16"], phase2_encryption_algorithms = ["AES256", "AES256-GCM-16"], phase1_integrity_algorithms = ["SHA2-256", "SHA2-384", "SHA2-512"], phase2_integrity_algorithms = ["SHA2-256", "SHA2-384", "SHA2-512"], startup_action = "add" }, { ike_versions = ["ikev2"], phase1_dh_group_numbers = ["14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"], phase2_dh_group_numbers = ["14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"], phase1_encryption_algorithms = ["AES256", "AES256-GCM-16"], phase2_encryption_algorithms = ["AES256", "AES256-GCM-16"], phase1_integrity_algorithms = ["SHA2-256", "SHA2-384", "SHA2-512"], phase2_integrity_algorithms = ["SHA2-256", "SHA2-384", "SHA2-512"], startup_action = "add" }])
    error_message = "Output must be exact sorted string proposals per connection, with no secrets."
  }
}

run "tgw_overrides" {
  command = apply
  variables {
    enable_transit_gateway_attachment   = true
    transit_gateway_id                  = "tgw-0123456789abcdef0"
    tunnel_ike_versions                 = ["ikev2", "ikev1"]
    tunnel_phase1_dh_group_numbers      = ["24", "2", "14"]
    tunnel_phase2_dh_group_numbers      = ["5", "24", "2"]
    tunnel_phase1_encryption_algorithms = ["AES128-GCM-16", "AES128"]
    tunnel_phase2_encryption_algorithms = ["AES128", "AES128-GCM-16"]
    tunnel_phase1_integrity_algorithms  = ["SHA2-256", "SHA1"]
    tunnel_phase2_integrity_algorithms  = ["SHA1", "SHA2-384"]
    tunnel_startup_action               = "start"
  }
  override_resource {
    target = aws_customer_gateway.customer_gateway[0]
    values = { id = "cgw-00000000000000000" }
  }
  override_resource {
    target = aws_customer_gateway.customer_gateway[1]
    values = { id = "cgw-00000000000000001" }
  }
  assert {
    condition     = length(aws_vpn_connection.vpn_connection_transit_gateway_attachment) == 2 && length(aws_vpn_connection.vpn_connection_vpn_gateway_attachment) == 0 && length(aws_vpn_gateway.vpn_gateway) == 0
    error_message = "Preserve counted branch identities."
  }
  assert {
    condition     = output.customer_gateway_id == ["cgw-00000000000000000", "cgw-00000000000000001"] && output.customer_gateway_type == ["ipsec.1", "ipsec.1"]
    error_message = "Keep existing customer list outputs."
  }
  assert {
    condition     = output.vpn_gateway_id == []
    error_message = "Keep gateway output shape."
  }
  assert {
    condition     = alltrue([for i, c in aws_vpn_connection.vpn_connection_transit_gateway_attachment : c.customer_gateway_id == aws_customer_gateway.customer_gateway[i].id && aws_customer_gateway.customer_gateway[i].ip_address == var.ip_address[i] && aws_customer_gateway.customer_gateway[i].tags.Name == "${var.customer_gw_name[i]}_customer_gw"])
    error_message = "Customer order and connection wiring must match input order."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_transit_gateway_attachment : c.transit_gateway_id == var.transit_gateway_id])
    error_message = "Preserve gateway reference."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_transit_gateway_attachment : c.tunnel1_ike_versions == toset(["ikev2", "ikev1"]) && c.tunnel1_phase1_dh_group_numbers == toset([24, 2, 14]) && c.tunnel1_phase2_dh_group_numbers == toset([5, 24, 2]) && c.tunnel1_phase1_encryption_algorithms == toset(["AES128-GCM-16", "AES128"]) && c.tunnel1_phase2_encryption_algorithms == toset(["AES128", "AES128-GCM-16"]) && c.tunnel1_phase1_integrity_algorithms == toset(["SHA2-256", "SHA1"]) && c.tunnel1_phase2_integrity_algorithms == toset(["SHA1", "SHA2-384"]) && c.tunnel1_startup_action == "start"])
    error_message = "Tunnel 1 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.vpn_connection_transit_gateway_attachment : c.tunnel2_ike_versions == toset(["ikev2", "ikev1"]) && c.tunnel2_phase1_dh_group_numbers == toset([24, 2, 14]) && c.tunnel2_phase2_dh_group_numbers == toset([5, 24, 2]) && c.tunnel2_phase1_encryption_algorithms == toset(["AES128-GCM-16", "AES128"]) && c.tunnel2_phase2_encryption_algorithms == toset(["AES128", "AES128-GCM-16"]) && c.tunnel2_phase1_integrity_algorithms == toset(["SHA2-256", "SHA1"]) && c.tunnel2_phase2_integrity_algorithms == toset(["SHA1", "SHA2-384"]) && c.tunnel2_startup_action == "start"])
    error_message = "Tunnel 2 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = jsonencode(output.tunnel_options) == jsonencode([{ ike_versions = ["ikev1", "ikev2"], phase1_dh_group_numbers = ["14", "2", "24"], phase2_dh_group_numbers = ["2", "24", "5"], phase1_encryption_algorithms = ["AES128", "AES128-GCM-16"], phase2_encryption_algorithms = ["AES128", "AES128-GCM-16"], phase1_integrity_algorithms = ["SHA1", "SHA2-256"], phase2_integrity_algorithms = ["SHA1", "SHA2-384"], startup_action = "start" }, { ike_versions = ["ikev1", "ikev2"], phase1_dh_group_numbers = ["14", "2", "24"], phase2_dh_group_numbers = ["2", "24", "5"], phase1_encryption_algorithms = ["AES128", "AES128-GCM-16"], phase2_encryption_algorithms = ["AES128", "AES128-GCM-16"], phase1_integrity_algorithms = ["SHA1", "SHA2-256"], phase2_integrity_algorithms = ["SHA1", "SHA2-384"], startup_action = "start" }])
    error_message = "Output must be exact sorted string proposals per connection, with no secrets."
  }
}
