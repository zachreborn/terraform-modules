terraform {
  # Resource preconditions require Terraform/OpenTofu language version 1.2 or later.
  required_version = ">= 1.2.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0"
    }
  }
}

###########################
# Direct Connect Connection
###########################

resource "aws_dx_connection" "this" {
  location        = var.location
  bandwidth       = var.bandwidth
  name            = var.connection_name
  provider_name   = var.provider_name
  request_macsec  = var.request_macsec
  encryption_mode = var.encryption_mode
  skip_destroy    = var.skip_destroy
  tags            = merge(tomap({ Name = var.connection_name }), var.tags)

  lifecycle {
    precondition {
      condition     = var.request_macsec == true ? contains(["10Gbps", "100Gbps", "400Gbps"], var.bandwidth) : true
      error_message = "Requesting MACsec requires a dedicated 10Gbps, 100Gbps, or 400Gbps connection at a MACsec-capable location."
    }
  }
}
