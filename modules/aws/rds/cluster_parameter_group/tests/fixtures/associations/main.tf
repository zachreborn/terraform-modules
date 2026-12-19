terraform {
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0"
    }
  }
}

variable "engine" {
  type    = string
  default = "aurora-postgresql"
}

variable "engine_version" {
  type    = string
  default = "18.1"
}

module "cluster_parameters" {
  source      = "../../.."
  description = "Caller cluster parameters"
  family      = "aurora-postgresql18"
  name        = "caller-cluster-parameters"
  tags        = {}
}

module "instance_parameters" {
  source      = "../../../../db_parameter_group"
  description = "Caller instance parameters"
  family      = "aurora-postgresql18"
  name        = "caller-instance-parameters"
  tags        = {}
}

# These are the caller's native database resources, not replacements for the
# legacy cluster module. Tests mock only provider-computed attributes.
resource "aws_rds_cluster" "caller" {
  cluster_identifier              = "caller-cluster"
  engine                          = var.engine
  engine_version                  = var.engine_version
  master_username                 = "dbadmin"
  manage_master_user_password     = true
  db_cluster_parameter_group_name = module.cluster_parameters.name
}

resource "aws_rds_cluster_instance" "caller" {
  identifier              = "caller-instance"
  cluster_identifier      = aws_rds_cluster.caller.id
  engine                  = var.engine
  engine_version          = var.engine_version
  instance_class          = "db.r7g.large"
  db_parameter_group_name = module.instance_parameters.name
}
