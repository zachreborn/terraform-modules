terraform {
  # Optional object attributes require Terraform 1.3 or later.
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0"
    }
  }
}

###########################
# Locals
###########################
locals {
  default_parameters = var.family == "aurora-postgresql18" ? {
    ssl_groups = {
      value        = "X25519MLKEM768:SecP256r1MLKEM768:X25519:prime256v1:secp384r1"
      apply_method = "immediate"
    }
  } : {}
  effective_parameters = merge(local.default_parameters, var.parameters)
}

###########################
# Module Configuration
###########################
resource "aws_rds_cluster_parameter_group" "group" {
  description = var.description
  family      = var.family
  name        = var.name
  tags        = merge(tomap({ Name = var.name }), var.tags)

  dynamic "parameter" {
    for_each = local.effective_parameters
    content {
      name         = parameter.key
      value        = parameter.value.value
      apply_method = parameter.value.apply_method
    }
  }
}
