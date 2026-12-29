###########################
# Resource Outputs
###########################
output "staging_vault_arn" {
  description = "ARN of the local staging backup vault."
  value       = aws_backup_vault.staging.arn
}

output "staging_vault_name" {
  description = "Name of the local staging backup vault."
  value       = aws_backup_vault.staging.name
}

output "staging_vault_policy" {
  description = "Resource-based access policy on the staging vault."
  value       = aws_backup_vault_policy.staging.policy
}

output "restore_vault_arn" {
  description = "ARN of the restore vault, the destination for copy-back from the central account, or null when create_restore_vault is false."
  value       = var.create_restore_vault ? aws_backup_vault.restore[0].arn : null
}

output "restore_vault_name" {
  description = "Name of the restore vault, or null when create_restore_vault is false."
  value       = var.create_restore_vault ? aws_backup_vault.restore[0].name : null
}

output "restore_vault_policy" {
  description = "Resource-based access policy on the restore vault, or null when create_restore_vault is false."
  value       = var.create_restore_vault ? aws_backup_vault_policy.restore[0].policy : null
}

output "restore_kms_key_arn" {
  description = "ARN of the restore vault's KMS key, or null when create_restore_vault is false."
  value       = var.create_restore_vault ? module.restore_kms[0].arn : null
}

output "vault_lock_mode" {
  description = "The AWS Backup Vault Lock mode applied to the staging vault (none, governance, or compliance)."
  value       = var.vault_lock_mode
}

output "backup_role_arn" {
  description = "ARN of the IAM role AWS Backup assumes in this account."
  value       = module.backup_role.arn
}

output "backup_role_name" {
  description = "Name of the IAM role AWS Backup assumes in this account."
  value       = module.backup_role.name
}

output "ebs_kms_key_arn" {
  description = "ARN of the default EBS encryption key, or null when manage_ebs_default_encryption is false."
  value       = var.manage_ebs_default_encryption ? module.ebs_kms[0].arn : null
}
