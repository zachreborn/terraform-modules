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

run "standalone_defaults" {
  command = apply
  variables {
    create_cloud_wan_attachment = false
    core_network_id             = "core-network-0123456789abcdef0"
  }
  override_resource {
    target = aws_customer_gateway.this["site_a"]
    values = { id = "cgw-00000000000000000" }
  }
  override_resource {
    target = aws_customer_gateway.this["site_b"]
    values = { id = "cgw-00000000000000001" }
  }
  assert {
    condition     = output.customer_gateway_ids == { site_a = "cgw-00000000000000000", site_b = "cgw-00000000000000001" } && output.vpn_connection_ids == { site_a = "vpn-00000000000000000", site_b = "vpn-00000000000000001" }
    error_message = "Preserve keyed gateway and VPN identities."
  }
  assert {
    condition     = alltrue([for k, c in aws_vpn_connection.this : c.customer_gateway_id == aws_customer_gateway.this[k].id && aws_customer_gateway.this[k].ip_address == var.customer_gateways[k].ip_address])
    error_message = "Each VPN must use its corresponding CGW."
  }
  assert {
    condition     = length(aws_networkmanager_site_to_site_vpn_attachment.this) == 0
    error_message = "Preserve attachment toggle."
  }
  assert {
    condition     = output.cloud_wan_attachment_ids == {} && output.cloud_wan_attachments == {}
    error_message = "Disabled attachments must yield empty maps."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.this : c.tunnel1_ike_versions == toset(["ikev2"]) && c.tunnel1_phase1_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel1_phase2_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel1_phase1_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel1_phase2_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel1_phase1_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel1_phase2_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel1_startup_action == "add"])
    error_message = "Tunnel 1 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.this : c.tunnel2_ike_versions == toset(["ikev2"]) && c.tunnel2_phase1_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel2_phase2_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel2_phase1_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel2_phase2_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel2_phase1_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel2_phase2_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel2_startup_action == "add"])
    error_message = "Tunnel 2 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for k, c in output.customer_gateways : c.id == aws_customer_gateway.this[k].id && c.arn == aws_customer_gateway.this[k].arn && c.ip_address == var.customer_gateways[k].ip_address && c.bgp_asn == tostring(var.customer_gateways[k].bgp_asn) && c.device_name == var.customer_gateways[k].device_name && c.bgp_asn_extended == aws_customer_gateway.this[k].bgp_asn_extended && c.tags_all == aws_customer_gateway.this[k].tags_all])
    error_message = "Preserve every keyed CGW detail."
  }
  assert {
    condition     = alltrue([for k, c in output.vpn_connections : c.id == aws_vpn_connection.this[k].id && c.arn == aws_vpn_connection.this[k].arn && c.type == aws_vpn_connection.this[k].type && c.tunnel1_address == aws_vpn_connection.this[k].tunnel1_address && c.tunnel2_address == aws_vpn_connection.this[k].tunnel2_address && c.tunnel1_bgp_asn == aws_vpn_connection.this[k].tunnel1_bgp_asn && c.tunnel2_bgp_asn == aws_vpn_connection.this[k].tunnel2_bgp_asn && c.tunnel1_bgp_holdtime == aws_vpn_connection.this[k].tunnel1_bgp_holdtime && c.tunnel2_bgp_holdtime == aws_vpn_connection.this[k].tunnel2_bgp_holdtime && c.tunnel1_cgw_inside_address == aws_vpn_connection.this[k].tunnel1_cgw_inside_address && c.tunnel2_cgw_inside_address == aws_vpn_connection.this[k].tunnel2_cgw_inside_address && c.tunnel1_vgw_inside_address == aws_vpn_connection.this[k].tunnel1_vgw_inside_address && c.tunnel2_vgw_inside_address == aws_vpn_connection.this[k].tunnel2_vgw_inside_address && c.tags_all == aws_vpn_connection.this[k].tags_all])
    error_message = "Preserve all keyed VPN details."
  }
  override_resource {
    target = aws_vpn_connection.this["site_a"]
    values = {
      id  = "vpn-00000000000000000"
      arn = "arn:aws:ec2:us-east-1:123456789012:vpn-connection/vpn-00000000000000000"
    }
  }

  override_resource {
    target = aws_vpn_connection.this["site_b"]
    values = {
      id  = "vpn-00000000000000001"
      arn = "arn:aws:ec2:us-east-1:123456789012:vpn-connection/vpn-00000000000000001"
    }
  }

}

run "standalone_overrides" {
  command = apply
  variables {
    create_cloud_wan_attachment         = false
    core_network_id                     = "core-network-0123456789abcdef0"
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
    target = aws_customer_gateway.this["site_a"]
    values = { id = "cgw-00000000000000000" }
  }
  override_resource {
    target = aws_customer_gateway.this["site_b"]
    values = { id = "cgw-00000000000000001" }
  }
  assert {
    condition     = output.customer_gateway_ids == { site_a = "cgw-00000000000000000", site_b = "cgw-00000000000000001" } && output.vpn_connection_ids == { site_a = "vpn-00000000000000000", site_b = "vpn-00000000000000001" }
    error_message = "Preserve keyed gateway and VPN identities."
  }
  assert {
    condition     = alltrue([for k, c in aws_vpn_connection.this : c.customer_gateway_id == aws_customer_gateway.this[k].id && aws_customer_gateway.this[k].ip_address == var.customer_gateways[k].ip_address])
    error_message = "Each VPN must use its corresponding CGW."
  }
  assert {
    condition     = length(aws_networkmanager_site_to_site_vpn_attachment.this) == 0
    error_message = "Preserve attachment toggle."
  }
  assert {
    condition     = output.cloud_wan_attachment_ids == {} && output.cloud_wan_attachments == {}
    error_message = "Disabled attachments must yield empty maps."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.this : c.tunnel1_ike_versions == toset(["ikev2", "ikev1"]) && c.tunnel1_phase1_dh_group_numbers == toset([24, 2, 14]) && c.tunnel1_phase2_dh_group_numbers == toset([5, 24, 2]) && c.tunnel1_phase1_encryption_algorithms == toset(["AES128-GCM-16", "AES128"]) && c.tunnel1_phase2_encryption_algorithms == toset(["AES128", "AES128-GCM-16"]) && c.tunnel1_phase1_integrity_algorithms == toset(["SHA2-256", "SHA1"]) && c.tunnel1_phase2_integrity_algorithms == toset(["SHA1", "SHA2-384"]) && c.tunnel1_startup_action == "start"])
    error_message = "Tunnel 1 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.this : c.tunnel2_ike_versions == toset(["ikev2", "ikev1"]) && c.tunnel2_phase1_dh_group_numbers == toset([24, 2, 14]) && c.tunnel2_phase2_dh_group_numbers == toset([5, 24, 2]) && c.tunnel2_phase1_encryption_algorithms == toset(["AES128-GCM-16", "AES128"]) && c.tunnel2_phase2_encryption_algorithms == toset(["AES128", "AES128-GCM-16"]) && c.tunnel2_phase1_integrity_algorithms == toset(["SHA2-256", "SHA1"]) && c.tunnel2_phase2_integrity_algorithms == toset(["SHA1", "SHA2-384"]) && c.tunnel2_startup_action == "start"])
    error_message = "Tunnel 2 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for k, c in output.customer_gateways : c.id == aws_customer_gateway.this[k].id && c.arn == aws_customer_gateway.this[k].arn && c.ip_address == var.customer_gateways[k].ip_address && c.bgp_asn == tostring(var.customer_gateways[k].bgp_asn) && c.device_name == var.customer_gateways[k].device_name && c.bgp_asn_extended == aws_customer_gateway.this[k].bgp_asn_extended && c.tags_all == aws_customer_gateway.this[k].tags_all])
    error_message = "Preserve every keyed CGW detail."
  }
  assert {
    condition     = alltrue([for k, c in output.vpn_connections : c.id == aws_vpn_connection.this[k].id && c.arn == aws_vpn_connection.this[k].arn && c.type == aws_vpn_connection.this[k].type && c.tunnel1_address == aws_vpn_connection.this[k].tunnel1_address && c.tunnel2_address == aws_vpn_connection.this[k].tunnel2_address && c.tunnel1_bgp_asn == aws_vpn_connection.this[k].tunnel1_bgp_asn && c.tunnel2_bgp_asn == aws_vpn_connection.this[k].tunnel2_bgp_asn && c.tunnel1_bgp_holdtime == aws_vpn_connection.this[k].tunnel1_bgp_holdtime && c.tunnel2_bgp_holdtime == aws_vpn_connection.this[k].tunnel2_bgp_holdtime && c.tunnel1_cgw_inside_address == aws_vpn_connection.this[k].tunnel1_cgw_inside_address && c.tunnel2_cgw_inside_address == aws_vpn_connection.this[k].tunnel2_cgw_inside_address && c.tunnel1_vgw_inside_address == aws_vpn_connection.this[k].tunnel1_vgw_inside_address && c.tunnel2_vgw_inside_address == aws_vpn_connection.this[k].tunnel2_vgw_inside_address && c.tags_all == aws_vpn_connection.this[k].tags_all])
    error_message = "Preserve all keyed VPN details."
  }
  override_resource {
    target = aws_vpn_connection.this["site_a"]
    values = {
      id  = "vpn-00000000000000000"
      arn = "arn:aws:ec2:us-east-1:123456789012:vpn-connection/vpn-00000000000000000"
    }
  }

  override_resource {
    target = aws_vpn_connection.this["site_b"]
    values = {
      id  = "vpn-00000000000000001"
      arn = "arn:aws:ec2:us-east-1:123456789012:vpn-connection/vpn-00000000000000001"
    }
  }

}

run "attached_defaults" {
  command = apply
  variables {
    create_cloud_wan_attachment = true
    core_network_id             = "core-network-0123456789abcdef0"
  }
  override_resource {
    target = aws_customer_gateway.this["site_a"]
    values = { id = "cgw-00000000000000000" }
  }
  override_resource {
    target = aws_customer_gateway.this["site_b"]
    values = { id = "cgw-00000000000000001" }
  }
  assert {
    condition     = output.customer_gateway_ids == { site_a = "cgw-00000000000000000", site_b = "cgw-00000000000000001" } && output.vpn_connection_ids == { site_a = "vpn-00000000000000000", site_b = "vpn-00000000000000001" }
    error_message = "Preserve keyed gateway and VPN identities."
  }
  assert {
    condition     = alltrue([for k, c in aws_vpn_connection.this : c.customer_gateway_id == aws_customer_gateway.this[k].id && aws_customer_gateway.this[k].ip_address == var.customer_gateways[k].ip_address])
    error_message = "Each VPN must use its corresponding CGW."
  }
  assert {
    condition     = length(aws_networkmanager_site_to_site_vpn_attachment.this) == 2
    error_message = "Preserve attachment toggle."
  }
  assert {
    condition     = alltrue([for k, a in aws_networkmanager_site_to_site_vpn_attachment.this : a.vpn_connection_arn == aws_vpn_connection.this[k].arn && a.core_network_id == var.core_network_id])
    error_message = "Attachment must reference same-key VPN ARN."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.this : c.tunnel1_ike_versions == toset(["ikev2"]) && c.tunnel1_phase1_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel1_phase2_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel1_phase1_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel1_phase2_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel1_phase1_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel1_phase2_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel1_startup_action == "add"])
    error_message = "Tunnel 1 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.this : c.tunnel2_ike_versions == toset(["ikev2"]) && c.tunnel2_phase1_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel2_phase2_dh_group_numbers == toset([14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]) && c.tunnel2_phase1_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel2_phase2_encryption_algorithms == toset(["AES256", "AES256-GCM-16"]) && c.tunnel2_phase1_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel2_phase2_integrity_algorithms == toset(["SHA2-256", "SHA2-384", "SHA2-512"]) && c.tunnel2_startup_action == "add"])
    error_message = "Tunnel 2 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for k, c in output.customer_gateways : c.id == aws_customer_gateway.this[k].id && c.arn == aws_customer_gateway.this[k].arn && c.ip_address == var.customer_gateways[k].ip_address && c.bgp_asn == tostring(var.customer_gateways[k].bgp_asn) && c.device_name == var.customer_gateways[k].device_name && c.bgp_asn_extended == aws_customer_gateway.this[k].bgp_asn_extended && c.tags_all == aws_customer_gateway.this[k].tags_all])
    error_message = "Preserve every keyed CGW detail."
  }
  assert {
    condition     = alltrue([for k, c in output.vpn_connections : c.id == aws_vpn_connection.this[k].id && c.arn == aws_vpn_connection.this[k].arn && c.type == aws_vpn_connection.this[k].type && c.tunnel1_address == aws_vpn_connection.this[k].tunnel1_address && c.tunnel2_address == aws_vpn_connection.this[k].tunnel2_address && c.tunnel1_bgp_asn == aws_vpn_connection.this[k].tunnel1_bgp_asn && c.tunnel2_bgp_asn == aws_vpn_connection.this[k].tunnel2_bgp_asn && c.tunnel1_bgp_holdtime == aws_vpn_connection.this[k].tunnel1_bgp_holdtime && c.tunnel2_bgp_holdtime == aws_vpn_connection.this[k].tunnel2_bgp_holdtime && c.tunnel1_cgw_inside_address == aws_vpn_connection.this[k].tunnel1_cgw_inside_address && c.tunnel2_cgw_inside_address == aws_vpn_connection.this[k].tunnel2_cgw_inside_address && c.tunnel1_vgw_inside_address == aws_vpn_connection.this[k].tunnel1_vgw_inside_address && c.tunnel2_vgw_inside_address == aws_vpn_connection.this[k].tunnel2_vgw_inside_address && c.tags_all == aws_vpn_connection.this[k].tags_all])
    error_message = "Preserve all keyed VPN details."
  }
  assert {
    condition     = output.cloud_wan_attachment_ids == { site_a = "attachment-0123456789abcdef0", site_b = "attachment-0123456789abcdef0" } && alltrue([for k, c in output.cloud_wan_attachments : c.id == aws_networkmanager_site_to_site_vpn_attachment.this[k].id && c.arn == aws_networkmanager_site_to_site_vpn_attachment.this[k].arn && c.attachment_type == aws_networkmanager_site_to_site_vpn_attachment.this[k].attachment_type && c.core_network_arn == aws_networkmanager_site_to_site_vpn_attachment.this[k].core_network_arn && c.edge_location == aws_networkmanager_site_to_site_vpn_attachment.this[k].edge_location && c.segment_name == aws_networkmanager_site_to_site_vpn_attachment.this[k].segment_name && c.state == aws_networkmanager_site_to_site_vpn_attachment.this[k].state && c.tags_all == aws_networkmanager_site_to_site_vpn_attachment.this[k].tags_all])
    error_message = "Preserve all keyed attachment details."
  }
  override_resource {
    target = aws_vpn_connection.this["site_a"]
    values = {
      id  = "vpn-00000000000000000"
      arn = "arn:aws:ec2:us-east-1:123456789012:vpn-connection/vpn-00000000000000000"
    }
  }

  override_resource {
    target = aws_vpn_connection.this["site_b"]
    values = {
      id  = "vpn-00000000000000001"
      arn = "arn:aws:ec2:us-east-1:123456789012:vpn-connection/vpn-00000000000000001"
    }
  }

}

run "attached_overrides" {
  command = apply
  variables {
    create_cloud_wan_attachment         = true
    core_network_id                     = "core-network-0123456789abcdef0"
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
    target = aws_customer_gateway.this["site_a"]
    values = { id = "cgw-00000000000000000" }
  }
  override_resource {
    target = aws_customer_gateway.this["site_b"]
    values = { id = "cgw-00000000000000001" }
  }
  assert {
    condition     = output.customer_gateway_ids == { site_a = "cgw-00000000000000000", site_b = "cgw-00000000000000001" } && output.vpn_connection_ids == { site_a = "vpn-00000000000000000", site_b = "vpn-00000000000000001" }
    error_message = "Preserve keyed gateway and VPN identities."
  }
  assert {
    condition     = alltrue([for k, c in aws_vpn_connection.this : c.customer_gateway_id == aws_customer_gateway.this[k].id && aws_customer_gateway.this[k].ip_address == var.customer_gateways[k].ip_address])
    error_message = "Each VPN must use its corresponding CGW."
  }
  assert {
    condition     = length(aws_networkmanager_site_to_site_vpn_attachment.this) == 2
    error_message = "Preserve attachment toggle."
  }
  assert {
    condition     = alltrue([for k, a in aws_networkmanager_site_to_site_vpn_attachment.this : a.vpn_connection_arn == aws_vpn_connection.this[k].arn && a.core_network_id == var.core_network_id])
    error_message = "Attachment must reference same-key VPN ARN."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.this : c.tunnel1_ike_versions == toset(["ikev2", "ikev1"]) && c.tunnel1_phase1_dh_group_numbers == toset([24, 2, 14]) && c.tunnel1_phase2_dh_group_numbers == toset([5, 24, 2]) && c.tunnel1_phase1_encryption_algorithms == toset(["AES128-GCM-16", "AES128"]) && c.tunnel1_phase2_encryption_algorithms == toset(["AES128", "AES128-GCM-16"]) && c.tunnel1_phase1_integrity_algorithms == toset(["SHA2-256", "SHA1"]) && c.tunnel1_phase2_integrity_algorithms == toset(["SHA1", "SHA2-384"]) && c.tunnel1_startup_action == "start"])
    error_message = "Tunnel 1 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.this : c.tunnel2_ike_versions == toset(["ikev2", "ikev1"]) && c.tunnel2_phase1_dh_group_numbers == toset([24, 2, 14]) && c.tunnel2_phase2_dh_group_numbers == toset([5, 24, 2]) && c.tunnel2_phase1_encryption_algorithms == toset(["AES128-GCM-16", "AES128"]) && c.tunnel2_phase2_encryption_algorithms == toset(["AES128", "AES128-GCM-16"]) && c.tunnel2_phase1_integrity_algorithms == toset(["SHA2-256", "SHA1"]) && c.tunnel2_phase2_integrity_algorithms == toset(["SHA1", "SHA2-384"]) && c.tunnel2_startup_action == "start"])
    error_message = "Tunnel 2 must receive every phase 1/2 proposal and IKE/startup setting."
  }
  assert {
    condition     = alltrue([for k, c in output.customer_gateways : c.id == aws_customer_gateway.this[k].id && c.arn == aws_customer_gateway.this[k].arn && c.ip_address == var.customer_gateways[k].ip_address && c.bgp_asn == tostring(var.customer_gateways[k].bgp_asn) && c.device_name == var.customer_gateways[k].device_name && c.bgp_asn_extended == aws_customer_gateway.this[k].bgp_asn_extended && c.tags_all == aws_customer_gateway.this[k].tags_all])
    error_message = "Preserve every keyed CGW detail."
  }
  assert {
    condition     = alltrue([for k, c in output.vpn_connections : c.id == aws_vpn_connection.this[k].id && c.arn == aws_vpn_connection.this[k].arn && c.type == aws_vpn_connection.this[k].type && c.tunnel1_address == aws_vpn_connection.this[k].tunnel1_address && c.tunnel2_address == aws_vpn_connection.this[k].tunnel2_address && c.tunnel1_bgp_asn == aws_vpn_connection.this[k].tunnel1_bgp_asn && c.tunnel2_bgp_asn == aws_vpn_connection.this[k].tunnel2_bgp_asn && c.tunnel1_bgp_holdtime == aws_vpn_connection.this[k].tunnel1_bgp_holdtime && c.tunnel2_bgp_holdtime == aws_vpn_connection.this[k].tunnel2_bgp_holdtime && c.tunnel1_cgw_inside_address == aws_vpn_connection.this[k].tunnel1_cgw_inside_address && c.tunnel2_cgw_inside_address == aws_vpn_connection.this[k].tunnel2_cgw_inside_address && c.tunnel1_vgw_inside_address == aws_vpn_connection.this[k].tunnel1_vgw_inside_address && c.tunnel2_vgw_inside_address == aws_vpn_connection.this[k].tunnel2_vgw_inside_address && c.tags_all == aws_vpn_connection.this[k].tags_all])
    error_message = "Preserve all keyed VPN details."
  }
  assert {
    condition     = output.cloud_wan_attachment_ids == { site_a = "attachment-0123456789abcdef0", site_b = "attachment-0123456789abcdef0" } && alltrue([for k, c in output.cloud_wan_attachments : c.id == aws_networkmanager_site_to_site_vpn_attachment.this[k].id && c.arn == aws_networkmanager_site_to_site_vpn_attachment.this[k].arn && c.attachment_type == aws_networkmanager_site_to_site_vpn_attachment.this[k].attachment_type && c.core_network_arn == aws_networkmanager_site_to_site_vpn_attachment.this[k].core_network_arn && c.edge_location == aws_networkmanager_site_to_site_vpn_attachment.this[k].edge_location && c.segment_name == aws_networkmanager_site_to_site_vpn_attachment.this[k].segment_name && c.state == aws_networkmanager_site_to_site_vpn_attachment.this[k].state && c.tags_all == aws_networkmanager_site_to_site_vpn_attachment.this[k].tags_all])
    error_message = "Preserve all keyed attachment details."
  }
  override_resource {
    target = aws_vpn_connection.this["site_a"]
    values = {
      id  = "vpn-00000000000000000"
      arn = "arn:aws:ec2:us-east-1:123456789012:vpn-connection/vpn-00000000000000000"
    }
  }

  override_resource {
    target = aws_vpn_connection.this["site_b"]
    values = {
      id  = "vpn-00000000000000001"
      arn = "arn:aws:ec2:us-east-1:123456789012:vpn-connection/vpn-00000000000000001"
    }
  }

}

run "empty_gateway_map" {
  command = plan
  variables { customer_gateways = {} }
  assert {
    condition     = output.customer_gateway_ids == {} && output.customer_gateways == {} && output.vpn_connection_ids == {} && output.vpn_connections == {} && output.cloud_wan_attachment_ids == {} && output.cloud_wan_attachments == {}
    error_message = "Empty map must create nothing and preserve all empty output maps."
  }
}
run "log_outer_blocks_without_cloudwatch" {
  command = apply
  variables {
    tunnel1_log_options = {}
    tunnel2_log_options = {}
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.this : length(c.tunnel1_log_options) == 1 && length(c.tunnel2_log_options) == 1 && length(c.tunnel1_log_options[0].cloudwatch_log_options) == 0 && length(c.tunnel2_log_options[0].cloudwatch_log_options) == 0])
    error_message = "Outer log options must preserve absent inner blocks for both tunnels."
  }
}
run "log_inner_defaults_disabled" {
  command = apply
  variables {
    tunnel1_log_options = { cloudwatch_log_options = {} }
    tunnel2_log_options = { cloudwatch_log_options = {} }
  }
  assert {
    condition     = alltrue([for c in aws_vpn_connection.this : c.tunnel1_log_options[0].cloudwatch_log_options[0].log_enabled == false && c.tunnel2_log_options[0].cloudwatch_log_options[0].log_enabled == false])
    error_message = "Empty CloudWatch options must preserve explicit false logging default."
  }
}
