output "arn" {
  description = "The ARN of the db parameter group."
  value       = aws_rds_cluster_parameter_group.group[*].arn
}

output "family" {
  description = "The configured parameter group family."
  value       = aws_rds_cluster_parameter_group.group.family
}

output "name" {
  description = "The parameter group name for caller association."
  value       = aws_rds_cluster_parameter_group.group.name
}

output "parameters" {
  description = "Effective configured parameters by name, not evidence of negotiated key exchange."
  value = tomap({
    for parameter in aws_rds_cluster_parameter_group.group.parameter : parameter.name => {
      value        = parameter.value
      apply_method = parameter.apply_method
    }
  })
}

output "id" {
  description = "The db parameter group name."
  value       = aws_rds_cluster_parameter_group.group[*].id
}
