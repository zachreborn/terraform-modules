###########################
# Direct Connect Connection
###########################

variable "name" {
  description = "(Required) The name of the Direct Connect connection."
  type        = string
}

variable "bandwidth" {
  description = "(Required) Dedicated connection bandwidth: 1Gbps, 10Gbps, 100Gbps, or 400Gbps. Requesting MACsec requires 10Gbps, 100Gbps, or 400Gbps and capable hardware/location. This resource does not manage hosted connections."
  type        = string
}

variable "location" {
  description = "(Required) The AWS Direct Connect location where the connection is located. Use the locationCode value from describe-locations."
  type        = string
}

variable "encryption_mode" {
  description = "(Optional) MACsec mode: no_encrypt disables encryption, should_encrypt permits cleartext fallback, must_encrypt fails closed. The provider applies mode on update, not initial create; stage keys and peer readiness first. Imported capable circuits need not set request_macsec. Null is not accepted."
  type        = string
  default     = "no_encrypt"
  validation {
    condition     = var.encryption_mode == null ? false : contains(["no_encrypt", "should_encrypt", "must_encrypt"], var.encryption_mode)
    error_message = "encryption_mode must be one of: no_encrypt, should_encrypt, must_encrypt."
  }
}

variable "provider_name" {
  description = "(Optional) The name of the service provider (carrier) associated with the connection."
  type        = string
  default     = null
}

variable "region" {
  description = "(Optional) Region where this Direct Connect connection is managed. Defaults to the Region set in the provider configuration."
  type        = string
  default     = null
}

variable "request_macsec" {
  description = "(Optional) Request MACsec-capable dedicated hardware at creation. Changing this ForceNew flag can replace the circuit and is guarded by prevent_destroy; it does not enforce encryption. Defaults to false for provisioning compatibility."
  type        = bool
  default     = false
}

###########################
# Tags
###########################

variable "tags" {
  description = "(Optional) Map of tags to assign to the connection. A Name tag is automatically added from var.name."
  type        = map(string)
  default     = {}
}
