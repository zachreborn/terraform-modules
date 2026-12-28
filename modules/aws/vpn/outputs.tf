output "vpn_gateway_id" {
  value = aws_vpn_gateway.vpn_gateway[*].id
}

output "customer_gateway_id" {
  value = aws_customer_gateway.customer_gateway[*].id
}

output "customer_gateway_type" {
  value = aws_customer_gateway.customer_gateway[*].type
}

output "tunnel_options" {
  description = "Effective shared classical tunnel options per connection in ip_address order. Sorted string lists normalize provider sets, not negotiated proposal order; excludes PSKs and customer gateway configuration."
  value = tolist([
    for connection in concat(
      aws_vpn_connection.vpn_connection_transit_gateway_attachment,
      aws_vpn_connection.vpn_connection_vpn_gateway_attachment
      ) : {
      ike_versions                 = sort(tolist(connection.tunnel1_ike_versions))
      phase1_dh_group_numbers      = sort([for group in connection.tunnel1_phase1_dh_group_numbers : tostring(group)])
      phase2_dh_group_numbers      = sort([for group in connection.tunnel1_phase2_dh_group_numbers : tostring(group)])
      phase1_encryption_algorithms = sort(tolist(connection.tunnel1_phase1_encryption_algorithms))
      phase2_encryption_algorithms = sort(tolist(connection.tunnel1_phase2_encryption_algorithms))
      phase1_integrity_algorithms  = sort(tolist(connection.tunnel1_phase1_integrity_algorithms))
      phase2_integrity_algorithms  = sort(tolist(connection.tunnel1_phase2_integrity_algorithms))
      startup_action               = connection.tunnel1_startup_action
    }
  ])
}
