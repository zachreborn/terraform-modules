mock_provider "aws" {
  mock_resource "aws_rds_cluster_parameter_group" {
    defaults = {
      id  = "test-parameters"
      arn = "arn:aws:rds:us-east-1:123456789012:cluster-pg:test-parameters"
    }
  }
}

variables {
  description = "Offline parameter group"
  family      = "aurora-postgresql17"
  name        = "test-parameters"
  tags        = { Team = "platform" }
}

run "required_input_baseline" {
  command = apply

  assert {
    condition = (
      output.family == "aurora-postgresql17" &&
      output.name == "test-parameters" &&
      output.parameters == tomap({}) &&
      length(aws_rds_cluster_parameter_group.group.parameter) == 0
    )
    error_message = "Required inputs must create an empty, correctly named aurora-postgresql17 group."
  }

  assert {
    condition = (
      output.id == ["test-parameters"] &&
      output.arn == ["arn:aws:rds:us-east-1:123456789012:cluster-pg:test-parameters"] &&
      aws_rds_cluster_parameter_group.group.tags == tomap({ Name = "test-parameters", Team = "platform" }) &&
      aws_rds_cluster_parameter_group.group.description == "Offline parameter group"
    )
    error_message = "Existing singleton-list ID/ARN outputs and caller metadata must remain intact."
  }
}

run "explicit_empty_map" {
  command = plan
  variables {
    parameters = {}
  }
  assert {
    condition     = output.parameters == tomap({}) && length(aws_rds_cluster_parameter_group.group.parameter) == 0
    error_message = "An explicit empty map must not inject parameters for aurora-postgresql17."
  }
}

run "explicit_null_map" {
  command = plan
  variables {
    parameters = null
  }
  assert {
    condition     = output.parameters == tomap({}) && length(aws_rds_cluster_parameter_group.group.parameter) == 0
    error_message = "Top-level null must select the empty-map input default."
  }
}

run "postgres18_exact_hybrid_default" {
  command = plan
  variables {
    family = "aurora-postgresql18"
  }
  assert {
    condition = (
      output.family == "aurora-postgresql18" &&
      output.name == "test-parameters" &&
      output.parameters == tomap({
        ssl_groups = {
          value        = "X25519MLKEM768:SecP256r1MLKEM768:X25519:prime256v1:secp384r1"
          apply_method = "immediate"
        }
      }) &&
      tomap({ for p in aws_rds_cluster_parameter_group.group.parameter : p.name => { value = p.value, apply_method = p.apply_method } }) == output.parameters
    )
    error_message = "Only aurora-postgresql18 receives the exact hybrid-preference parameter, with correct resource/output wiring."
  }
}

run "postgres18_null_map_keeps_default" {
  command = plan
  variables {
    family     = "aurora-postgresql18"
    parameters = null
  }
  assert {
    condition = output.parameters == tomap({
      ssl_groups = {
        value        = "X25519MLKEM768:SecP256r1MLKEM768:X25519:prime256v1:secp384r1"
        apply_method = "immediate"
      }
    })
    error_message = "Null must not suppress the contextual family default."
  }
}

run "classical_override_and_arbitrary_parameters" {
  command = plan
  variables {
    family = "aurora-postgresql18"
    parameters = {
      ssl_groups               = { value = "prime256v1:X25519" }
      log_statement            = { value = "ddl", apply_method = "immediate" }
      shared_preload_libraries = { value = "", apply_method = "pending-reboot" }
      application_name         = { value = "", apply_method = null }
    }
  }
  assert {
    condition = (
      output.parameters == tomap({
        ssl_groups               = { value = "prime256v1:X25519", apply_method = "immediate" }
        log_statement            = { value = "ddl", apply_method = "immediate" }
        shared_preload_libraries = { value = "", apply_method = "pending-reboot" }
        application_name         = { value = "", apply_method = "immediate" }
      }) &&
      tomap({ for p in aws_rds_cluster_parameter_group.group.parameter : p.name => { value = p.value, apply_method = p.apply_method } }) == output.parameters
    )
    error_message = "Caller parameters must override by name, preserve empty values, and normalize omitted/null apply methods."
  }
}

run "additional_parameters_merge_with_default" {
  command = plan
  variables {
    family = "aurora-postgresql18"
    parameters = {
      log_statement = { value = "all" }
    }
  }
  assert {
    condition = output.parameters == tomap({
      ssl_groups    = { value = "X25519MLKEM768:SecP256r1MLKEM768:X25519:prime256v1:secp384r1", apply_method = "immediate" }
      log_statement = { value = "all", apply_method = "immediate" }
    })
    error_message = "Additional parameters must not remove the family default."
  }
}

run "arbitrary_ssl_groups_not_restricted" {
  command = plan
  variables {
    parameters = {
      ssl_groups = { value = "engine-valid-custom-groups", apply_method = "pending-reboot" }
    }
    tags = { Name = "caller-name", Team = "database" }
  }
  assert {
    condition = (
      output.parameters == tomap({ ssl_groups = { value = "engine-valid-custom-groups", apply_method = "pending-reboot" } }) &&
      aws_rds_cluster_parameter_group.group.tags == tomap({ Name = "caller-name", Team = "database" })
    )
    error_message = "Engine parameter values remain caller-controlled and caller Name tags take precedence."
  }
}

run "mysql_has_no_injection" {
  command = plan
  variables {
    family = "aurora-mysql8.4"
  }
  assert {
    condition     = output.parameters == tomap({}) && length(aws_rds_cluster_parameter_group.group.parameter) == 0
    error_message = "MySQL negotiation is not configured by PostgreSQL parameters."
  }
}

run "mariadb_has_no_injection" {
  command = plan
  variables {
    family = "mariadb11.4"
  }
  assert {
    condition     = output.parameters == tomap({}) && length(aws_rds_cluster_parameter_group.group.parameter) == 0
    error_message = "MariaDB must not receive PostgreSQL parameters."
  }
}

run "standalone_db_family_has_no_injection" {
  command = plan
  variables {
    family = "postgres18"
  }
  assert {
    condition     = output.parameters == tomap({}) && length(aws_rds_cluster_parameter_group.group.parameter) == 0
    error_message = "Standalone PostgreSQL family must not inject parameters into a cluster group."
  }
}

run "future_family_has_no_injection" {
  command = plan
  variables {
    family = "aurora-postgresql19"
  }
  assert {
    condition     = output.parameters == tomap({}) && length(aws_rds_cluster_parameter_group.group.parameter) == 0
    error_message = "Do not extrapolate defaults to unreviewed future families."
  }
}
