mock_provider "aws" {
  mock_resource "aws_rds_cluster" {
    defaults = {
      id = "caller-cluster"
    }
  }
}

run "real_group_outputs_associate_without_engine_upgrade" {
  command = apply

  module {
    source = "./tests/fixtures/associations"
  }

  assert {
    condition = (
      aws_rds_cluster.caller.db_cluster_parameter_group_name == "caller-cluster-parameters" &&
      aws_rds_cluster.caller.db_cluster_parameter_group_name == module.cluster_parameters.name &&
      aws_rds_cluster_instance.caller.db_parameter_group_name == "caller-instance-parameters" &&
      aws_rds_cluster_instance.caller.db_parameter_group_name == module.instance_parameters.name &&
      aws_rds_cluster_instance.caller.cluster_identifier == aws_rds_cluster.caller.id
    )
    error_message = "Real group outputs must reach both caller association arguments and preserve the instance-to-cluster relationship."
  }

  assert {
    condition = (
      aws_rds_cluster.caller.engine == "aurora-postgresql" &&
      aws_rds_cluster.caller.engine_version == "18.1" &&
      aws_rds_cluster_instance.caller.engine == "aurora-postgresql" &&
      aws_rds_cluster_instance.caller.engine_version == "18.1" &&
      module.cluster_parameters.family == "aurora-postgresql18" &&
      module.instance_parameters.family == "aurora-postgresql18" &&
      module.cluster_parameters.parameters == tomap({
        ssl_groups = {
          value        = "X25519MLKEM768:SecP256r1MLKEM768:X25519:prime256v1:secp384r1"
          apply_method = "immediate"
        }
      }) &&
      module.instance_parameters.parameters == tomap({})
    )
    error_message = "Caller engine/version stay unchanged and ssl_groups belongs only to the cluster-level Aurora group."
  }
}

run "caller_selected_minor_version_is_not_rewritten" {
  command = plan

  module {
    source = "./tests/fixtures/associations"
  }

  variables {
    engine         = "aurora-postgresql"
    engine_version = "18.2"
  }

  assert {
    condition = (
      aws_rds_cluster.caller.engine == "aurora-postgresql" &&
      aws_rds_cluster.caller.engine_version == "18.2" &&
      aws_rds_cluster_instance.caller.engine == "aurora-postgresql" &&
      aws_rds_cluster_instance.caller.engine_version == "18.2" &&
      aws_rds_cluster.caller.db_cluster_parameter_group_name == module.cluster_parameters.name &&
      aws_rds_cluster_instance.caller.db_parameter_group_name == module.instance_parameters.name
    )
    error_message = "Parameter-group association must never silently change the caller-selected engine or version."
  }
}
