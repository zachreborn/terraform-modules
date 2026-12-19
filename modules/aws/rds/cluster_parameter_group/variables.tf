variable "description" {
  type        = string
  description = "(Optional) The description of the DB parameter group. Defaults to 'Managed by Terraform'."
}

###########################
# Parameter Configuration
###########################
variable "parameters" {
  description = "Parameter name to configured value/apply method. Arbitrary valid engine parameters remain expressible; caller entries override family-scoped defaults. Null selects the empty-map default."
  type = map(object({
    value        = string
    apply_method = optional(string, "immediate")
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for name in keys(var.parameters) : length(trimspace(name)) > 0 && name == trimspace(name)])
    error_message = "Parameter names must be non-empty and have no leading or trailing whitespace."
  }

  validation {
    condition     = alltrue([for parameter in values(var.parameters) : parameter == null ? false : parameter.value != null])
    error_message = "Parameter entries and their values must not be null; empty string values are allowed."
  }

  validation {
    condition     = alltrue([for parameter in values(var.parameters) : parameter == null ? true : contains(["immediate", "pending-reboot"], parameter.apply_method)])
    error_message = "Parameter apply_method must be immediate or pending-reboot."
  }
}

variable "family" {
  type        = string
  description = "(Required) The family of the DB parameter group."
}

variable "name" {
  type        = string
  description = "(Optional, Forces new resource) The name of the DB parameter group. If omitted, Terraform will assign a random, unique name."
}

variable "tags" {
  type        = map(any)
  description = "(Optional) A mapping of tags to assign to the resource."
}
