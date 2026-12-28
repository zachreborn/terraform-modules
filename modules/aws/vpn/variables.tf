##############################
# VPN Gateway
##############################

variable "vpc_id" {
  type        = string
  description = "(Required) The VPC ID to create in."
}

variable "availability_zone" {
  type        = string
  description = "(Optional) The Availability Zone for the virtual private gateway."
  default     = null
}

variable "amazon_side_asn" {
  type        = number
  description = "(Optional) The Autonomous System Number (ASN) for the Amazon side of the gateway. If you don't specify an ASN, the virtual private gateway is created with the default ASN."
  default     = null
}

##############################
# Customer Gateway
##############################

variable "customer_gw_name" {
  type        = list(any)
  description = "(Required) List of names to use for the customer gateways"
}

variable "tags" {
  type        = map(any)
  description = "(Optional) A map of tags to assign to the resource. If configured with a provider default_tags configuration block present, tags with matching keys will overwrite those defined at the provider-level."
  default = {
    "terraform" = "true"
  }
}

variable "name" {
  type        = string
  description = "(Required) Name to be used on all the resources as identifier"
}

variable "bgp_asn" {
  type        = number
  description = "(Required) The gateway's Border Gateway Protocol (BGP) Autonomous System Number (ASN)."
  default     = 65000
}

variable "certificate_arn" {
  type        = string
  description = "(Optional) The Amazon Resource Name (ARN) for the customer gateway certificate."
  default     = null
}

variable "ip_address" {
  type        = list(string)
  description = "(Required) The IPv4 address for the customer gateway device's outside interface."
}

##############################
# VPN Connection
##############################

variable "vpn_type" {
  type        = string
  description = "(Required) The type of customer gateway. The only type AWS supports at this time is ipsec.1"
  default     = "ipsec.1"
}

variable "static_routes_only" {
  type        = bool
  description = "(Optional, Default true) Whether the VPN connection uses static routes exclusively. Static routes must be used for devices that don't support BGP."
  default     = true
}

variable "transit_gateway_id" {
  type        = string
  description = "(Optional) The ID of the EC2 Transit Gateway."
  default     = null
}

variable "tunnel_ike_versions" {
  type        = list(string)
  description = "(Optional) The IKE versions that are permitted for both VPN tunnels. Valid values are ikev1 | ikev2. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds."
  default     = ["ikev2"]
  validation {
    condition     = try(length(var.tunnel_ike_versions) > 0 && alltrue([for value in var.tunnel_ike_versions : contains(["ikev1", "ikev2"], value)]), false)
    error_message = "Tunnel_ike_versions must be non-empty and contain only ikev1 or ikev2."
  }
}

variable "tunnel_phase1_dh_group_numbers" {
  type        = list(string)
  description = "(Optional) List of one or more Diffie-Hellman group numbers that are permitted for both VPN tunnels for phase 1 IKE negotiations. Valid values are 2 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | 23 | 24. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds."
  default     = ["14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"]
  validation {
    condition     = try(length(var.tunnel_phase1_dh_group_numbers) > 0 && alltrue([for value in var.tunnel_phase1_dh_group_numbers : contains(["2", "14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"], value)]), false)
    error_message = "Tunnel_phase1_dh_group_numbers must be non-empty and contain only classical DH groups 2 or 14-24; ML-KEM methods are not classical DH groups."
  }
}

variable "tunnel_phase1_encryption_algorithms" {
  type        = list(string)
  description = "(Optional) List of one or more encryption algorithms that are permitted for both VPN tunnels for phase 1 IKE negotiations. Valid values are AES128 | AES256 | AES128-GCM-16 | AES256-GCM-16. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds."
  default     = ["AES256", "AES256-GCM-16"]
  validation {
    condition     = try(length(var.tunnel_phase1_encryption_algorithms) > 0 && alltrue([for value in var.tunnel_phase1_encryption_algorithms : contains(["AES128", "AES256", "AES128-GCM-16", "AES256-GCM-16"], value)]), false)
    error_message = "Tunnel_phase1_encryption_algorithms must be non-empty and contain only AES128, AES256, AES128-GCM-16 or AES256-GCM-16."
  }
}

variable "tunnel_phase1_integrity_algorithms" {
  type        = list(string)
  description = "(Optional) One or more integrity algorithms that are permitted for both VPN tunnels for phase 1 IKE negotiations. Valid values are SHA1 | SHA2-256 | SHA2-384 | SHA2-512. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds."
  default     = ["SHA2-256", "SHA2-384", "SHA2-512"]
  validation {
    condition     = try(length(var.tunnel_phase1_integrity_algorithms) > 0 && alltrue([for value in var.tunnel_phase1_integrity_algorithms : contains(["SHA1", "SHA2-256", "SHA2-384", "SHA2-512"], value)]), false)
    error_message = "Tunnel_phase1_integrity_algorithms must be non-empty and contain only SHA1, SHA2-256, SHA2-384 or SHA2-512."
  }
}

variable "tunnel_phase2_dh_group_numbers" {
  type        = list(string)
  description = "(Optional) List of one or more Diffie-Hellman group numbers that are permitted for both VPN tunnels for phase 2 IKE negotiations. Valid values are 2 | 5 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | 23 | 24. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds."
  default     = ["14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"]
  validation {
    condition     = try(length(var.tunnel_phase2_dh_group_numbers) > 0 && alltrue([for value in var.tunnel_phase2_dh_group_numbers : contains(["2", "5", "14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"], value)]), false)
    error_message = "Tunnel_phase2_dh_group_numbers must be non-empty and contain only classical DH groups 2, 5 or 14-24; ML-KEM methods are not classical DH groups."
  }
}

variable "tunnel_phase2_encryption_algorithms" {
  type        = list(string)
  description = "(Optional) List of one or more encryption algorithms that are permitted for both VPN tunnels for phase 2 IKE negotiations. Valid values are AES128 | AES256 | AES128-GCM-16 | AES256-GCM-16. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds."
  default     = ["AES256", "AES256-GCM-16"]
  validation {
    condition     = try(length(var.tunnel_phase2_encryption_algorithms) > 0 && alltrue([for value in var.tunnel_phase2_encryption_algorithms : contains(["AES128", "AES256", "AES128-GCM-16", "AES256-GCM-16"], value)]), false)
    error_message = "Tunnel_phase2_encryption_algorithms must be non-empty and contain only AES128, AES256, AES128-GCM-16 or AES256-GCM-16."
  }
}

variable "tunnel_phase2_integrity_algorithms" {
  type        = list(string)
  description = "(Optional) List of one or more integrity algorithms that are permitted for both VPN tunnels for phase 2 IKE negotiations. Valid values are SHA1 | SHA2-256 | SHA2-384 | SHA2-512. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds."
  default     = ["SHA2-256", "SHA2-384", "SHA2-512"]
  validation {
    condition     = try(length(var.tunnel_phase2_integrity_algorithms) > 0 && alltrue([for value in var.tunnel_phase2_integrity_algorithms : contains(["SHA1", "SHA2-256", "SHA2-384", "SHA2-512"], value)]), false)
    error_message = "Tunnel_phase2_integrity_algorithms must be non-empty and contain only SHA1, SHA2-256, SHA2-384 or SHA2-512."
  }
}

variable "tunnel_startup_action" {
  type        = string
  description = "(Optional, Default add) The action to take when the establishing the tunnel for the first VPN connection. By default, your customer gateway device must initiate the IKE negotiation and bring up the tunnel. Specify start for AWS to initiate the IKE negotiation. Valid values are add | start."
  default     = "add"
}

###################################
# General Usage Variables
###################################

variable "enable_transit_gateway_attachment" {
  type        = bool
  description = "(Required) A boolean flag to enable/disable the use of a transit gateway attachment rather than VPN gateway attachment. Defaults false."
  default     = false
}
