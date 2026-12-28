###########################
# Connection Configuration
###########################

variable "connection_name" {
  type        = string
  description = "(Required) The name of the connection."
}

variable "location" {
  type        = string
  description = "(Required) The AWS Direct Connect location where the connection is located. See DescribeLocations for the list of AWS Direct Connect locations. Use locationCode."
}

variable "bandwidth" {
  type        = string
  description = "(Required) Dedicated connection bandwidth: 1Gbps, 10Gbps, 100Gbps, or 400Gbps. Requesting MACsec requires 10Gbps, 100Gbps, or 400Gbps and capable hardware/location. This resource does not manage hosted connections."
}

variable "request_macsec" {
  type        = bool
  description = "(Optional) Request MACsec-capable dedicated hardware at creation. Changing this ForceNew flag can replace the circuit; it does not enforce encryption. Defaults to false for provisioning compatibility."
  default     = false
}

variable "skip_destroy" {
  type        = bool
  description = "(Optional) Skip AWS deletion when removing the connection from management. Defaults to true. This is not a prevent_destroy replacement guard."
  default     = true
}

variable "provider_name" {
  type        = string
  description = "(Optional) The name of the service provider associated with the connection."
  default     = null
}

variable "encryption_mode" {
  type        = string
  description = "(Optional) MACsec mode: must_encrypt fails closed, should_encrypt permits cleartext fallback, no_encrypt disables encryption. Null leaves the service-reported mode unmanaged. The provider applies mode on update, not initial create; stage keys and peer readiness first. Imported capable circuits need not set request_macsec."
  default     = null
  validation {
    condition     = var.encryption_mode == null || can(index(["must_encrypt", "should_encrypt", "no_encrypt"], var.encryption_mode))
    error_message = "encryption_mode must be must_encrypt, should_encrypt, or no_encrypt."
  }
}

variable "tags" {
  type        = map(any)
  description = "(Optional) A map of tags to assign to the connection."
  default = {
    created_by = "terraform"
    terraform  = "true"
  }
}
