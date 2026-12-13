###########################
# Tier Model Variables
###########################

variable "backup_tiers" {
  type = map(object({
    description              = string
    copy_to_dr               = bool
    vault_min_retention_days = optional(number, 30)
    dr_max_retention_days    = optional(number, null)
    rules = list(object({
      name                      = string
      schedule                  = string
      continuous                = optional(bool, false)
      central_copy              = optional(bool, true)
      start_window_minutes      = optional(number, 60)
      completion_window_minutes = optional(number, 1440)
      central_delete_after_days = number
      central_cold_after_days   = optional(number, null)
      local_delete_after_days   = optional(number, null)
      dr_copy                   = optional(bool, true)
      dr_delete_after_days      = optional(number, null)
    }))
  }))
  description = <<-EOT
    (Required) The single source of truth for the tiered backup model. A map keyed by tier
    identifier (the value written to the `backup-tier` tag, e.g. "1".."4" or "xs".."xl"). Each
    tier declares its central copy/DR behavior, the Vault Lock retention floor for its prod_region
    central vaults, the maximum retention of its DR vault (dr_max_retention_days, null =
    dr_retention_days), and an ordered list of backup rules. The module derives the org
    BACKUP_POLICY and the central vault set entirely from this map: add a tier by adding a key, change a dimension by
    editing one place. Tier keys are arbitrary strings and become the `backup-tier` tag value.

    Per-rule fields:
      name                      - rule name (unique within the tier).
      schedule                  - cron() expression. AWS Backup scheduled-snapshot floor is 1 hour.
      continuous                - enable continuous backup / PITR (supported services only). PITR is
                                  local-staging only; copy_actions are not emitted for continuous rules.
      central_copy              - copy the recovery point cross-account into the central vault(s).
      start_window_minutes      - backup start window.
      completion_window_minutes - backup completion window.
      central_delete_after_days - immutable central copy retention.
      central_cold_after_days   - Glacier-class transition for the central copy (null = none). AWS
                                  requires central_delete_after_days >= central_cold_after_days + 90.
      local_delete_after_days   - local staging retention for this rule (null = staging_retention_days).
                                  When rules' start windows overlap, AWS Backup runs only the rule with
                                  the longest local retention, so this also sets rule priority.
                                  Continuous rules cannot retain more than 35 days.
      dr_copy                   - copy into the DR vault when the tier has copy_to_dr.
      dr_delete_after_days      - DR copy retention (null = dr_retention_days). Must be between
                                  dr_retention_days and the tier's DR vault maximum.
  EOT

  validation {
    condition = alltrue(flatten([
      for tkey, tier in var.backup_tiers : [
        for rule in tier.rules :
        rule.central_cold_after_days == null ? true : rule.central_delete_after_days >= rule.central_cold_after_days + 90
      ]
    ]))
    error_message = "For every rule with a cold-storage transition, central_delete_after_days must be at least central_cold_after_days + 90 (AWS Backup cold-storage minimum)."
  }

  validation {
    condition = alltrue(flatten([
      for tkey, tier in var.backup_tiers : [
        for rule in tier.rules : tier.vault_min_retention_days <= rule.central_delete_after_days
      ]
    ]))
    error_message = "vault_min_retention_days for each tier must be <= the shortest central_delete_after_days of its rules, so locked vaults never block scheduled expiry."
  }

  validation {
    condition = alltrue(flatten([
      for tkey, tier in var.backup_tiers : [
        for rule in tier.rules :
        rule.local_delete_after_days == null ? true : rule.local_delete_after_days >= 1
      ]
    ]))
    error_message = "local_delete_after_days must be at least 1."
  }

  validation {
    condition = alltrue(flatten([
      for tkey, tier in var.backup_tiers : [
        for rule in tier.rules :
        rule.continuous && rule.local_delete_after_days != null ? rule.local_delete_after_days <= 35 : true
      ]
    ]))
    error_message = "For continuous rules, local_delete_after_days must not exceed 35 days (the continuous backup maximum)."
  }
}

variable "staging_retention_days" {
  type        = number
  description = "(Optional) Days a recovery point is kept in the member account's local staging vault, for every rule that doesn't set local_delete_after_days. It is also the floor for local_delete_after_days. Must equal the staging vault's Vault Lock minimum retention set in the aws_backup_member module, or backup jobs fail the lock check."
  default     = 10
  validation {
    condition     = var.staging_retention_days >= 1 && var.staging_retention_days <= 35
    error_message = "staging_retention_days must be between 1 and 35 (the continuous backup maximum)."
  }
}

###########################
# Placement & Naming Variables
###########################

variable "central_account_id" {
  type        = string
  description = "(Required) The AWS account ID of the central backup (delegated administrator) account that holds the compliance-locked central vaults. Used as the literal account in copy-destination ARNs and as the KMS key administrator principal."
  validation {
    condition     = can(regex("^[0-9]{12}$", var.central_account_id))
    error_message = "central_account_id must be a 12-digit AWS account ID."
  }
}

variable "prod_region" {
  type        = string
  description = "(Optional) The primary region in which the BACKUP_POLICY plans run in member accounts and in which the always-on central vaults are created."
  default     = "us-west-2"
  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]$", var.prod_region))
    error_message = "prod_region must be a valid AWS region (e.g. us-west-2)."
  }
}

variable "dr_region" {
  type        = string
  description = "(Optional) The disaster-recovery region. Central vaults are created here for tiers with copy_to_dr = true, and rules in those tiers gain a second cross-region copy_action targeting this region."
  default     = "us-east-2"
  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]$", var.dr_region))
    error_message = "dr_region must be a valid AWS region (e.g. us-east-2)."
  }
}

variable "policy_regions" {
  type        = list(string)
  description = "(Optional) The regions the BACKUP_POLICY plans deploy to within each member account. Defaults to the prod_region only; cross-region protection is delivered by the central us-east-2 copy_action, not by running the plan in the DR region."
  default     = null
}

variable "tag_key" {
  type        = string
  description = "(Optional) The resource tag key that steers a resource into a tier. Its value must equal one of the backup_tiers keys."
  default     = "backup-tier"
}

variable "policy_name" {
  type        = string
  description = "(Optional) Name of the AWS Organizations BACKUP_POLICY. Also used as the per-tier plan-name prefix."
  default     = "tiered-backup"
}

variable "windows_vss" {
  type        = string
  description = "(Optional) Windows VSS setting for EC2 backups in every tier plan. \"enabled\" requests application-consistent snapshots of Windows instances, which requires the AwsVssComponents package and the AWSEC2VssSnapshotPolicy managed policy on each instance's role. Non-Windows instances are backed up normally. \"disabled\" takes crash-consistent snapshots."
  default     = "enabled"
  validation {
    condition     = contains(["enabled", "disabled"], var.windows_vss)
    error_message = "windows_vss must be enabled or disabled."
  }
}

variable "not_resource_types" {
  type        = list(string)
  description = "(Optional) Resource type ARN patterns excluded from every tier selection. Defaults to EBS volumes: EC2 instance backups already include every attached volume, and root volumes inherit the instance's tags, so selecting volumes separately would back them up twice. Set to [] to back up tagged volumes on their own."
  default     = ["arn:aws:ec2:*:*:volume/*"]
}

variable "staging_vault_name" {
  type        = string
  description = "(Optional) Name of the tier-agnostic local staging vault that must pre-exist in every member account (created by the aws_backup_member module). Recovery points land here first, then copy_actions ship them to the central vault(s)."
  default     = "backup-staging"
}

variable "backup_role_name" {
  type        = string
  description = "(Optional) Name of the IAM role AWS Backup assumes in each member account. Must match the role created by the aws_backup_member module. Referenced in selections via the $account policy token."
  default     = "AWSBackupServiceRole"
}

variable "central_backup_role_name" {
  type        = string
  description = "(Optional) Name of the IAM role AWS Backup assumes in the central account for copy jobs from the central vaults back to member accounts and for restores run in the central account."
  default     = "AWSBackupCentralRole"
}

variable "central_backup_role_path" {
  type        = string
  description = "(Optional) IAM path for the central backup role."
  default     = "/"
}

variable "central_backup_role_permissions_boundary" {
  type        = string
  description = "(Optional) ARN of a permissions boundary to attach to the central backup role."
  default     = null
}

variable "central_backup_role_policy_arns" {
  type        = list(string)
  description = "(Optional) AWS managed policy ARNs attached to the central backup role. Defaults to the AWS Backup service-role policies for backup (includes backup:CopyFromBackupVault and backup:CopyIntoBackupVault), restore, and S3 backup/restore."
  default = [
    "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup",
    "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores",
    "arn:aws:iam::aws:policy/AWSBackupServiceRolePolicyForS3Backup",
    "arn:aws:iam::aws:policy/AWSBackupServiceRolePolicyForS3Restore",
  ]
}

variable "central_vault_prefix" {
  type        = string
  description = "(Optional) Name prefix for the central vaults. The tier key is appended (e.g. central-vault-1). The same vault name is used in both prod_region and dr_region; the region is carried in the ARN."
  default     = "central-vault-"
}

variable "target_ou_ids" {
  type        = list(string)
  description = "(Required) Organizational Unit IDs to attach the BACKUP_POLICY to. Attach to workload OUs, never the org root, so the management account is excluded. New accounts placed in these OUs inherit the policy automatically."
}

###########################
# Vault Lock Variables
###########################

variable "vault_lock_mode" {
  type        = string
  description = "(Optional) AWS Backup Vault Lock mode for the central vaults in prod_region. The DR-region vaults are logically air-gapped and always locked in compliance mode. \"none\" applies no lock. \"governance\" enforces retention, but principals with backup:DeleteBackupVaultLockConfiguration or retention-change permissions can remove or alter it. \"compliance\" enforces retention and becomes IRREVERSIBLE (even for root) once the changeable_for_days grace window expires. Governance can be promoted to compliance in place."
  default     = "none"
  validation {
    condition     = contains(["none", "governance", "compliance"], var.vault_lock_mode)
    error_message = "vault_lock_mode must be one of: none, governance, compliance."
  }
}

variable "changeable_for_days" {
  type        = number
  description = "(Optional) Grace window, in days, during which a COMPLIANCE-mode Vault Lock can still be deleted. After this window the lock is permanent. AWS minimum is 3. Only applies when vault_lock_mode = \"compliance\"."
  default     = 3
  validation {
    condition     = var.changeable_for_days >= 3
    error_message = "changeable_for_days must be at least 3 (AWS Backup Vault Lock minimum)."
  }
}

###########################
# DR Vault Variables
###########################

variable "dr_retention_days" {
  type        = number
  description = "(Optional) Retention, in days, for DR-region copies from rules that don't set dr_delete_after_days. Also sets each DR vault's min retention, and its max retention unless the tier sets dr_max_retention_days. DR copies stay in warm storage."
  default     = 30
  validation {
    condition     = var.dr_retention_days >= 7
    error_message = "dr_retention_days must be at least 7 (logically air-gapped vault minimum)."
  }
}

variable "share_dr_vaults_with_target_ous" {
  type        = bool
  description = "(Optional) Share the DR-region logically air-gapped vaults with target_ou_ids through AWS RAM, so member accounts can restore from them directly. Requires RAM sharing with AWS Organizations to be enabled in the management account."
  default     = true
}

###########################
# KMS Variables
###########################

variable "kms_deletion_window_in_days" {
  type        = number
  description = "(Optional) Duration in days before a destroyed central KMS key is deleted. Must be between 7 and 30."
  default     = 30
  validation {
    condition     = var.kms_deletion_window_in_days >= 7 && var.kms_deletion_window_in_days <= 30
    error_message = "kms_deletion_window_in_days must be between 7 and 30."
  }
}

variable "kms_enable_key_rotation" {
  type        = bool
  description = "(Optional) Enable automatic annual rotation of the central KMS keys."
  default     = true
}

###########################
# Audit Manager Variables
###########################

variable "enable_audit_manager" {
  type        = bool
  description = "(Optional) Create an AWS Backup Audit Manager framework and report plan in the central account to codify the tier rules and produce org-wide compliance reporting."
  default     = false
}

variable "audit_report_s3_bucket_name" {
  type        = string
  description = "(Optional) Name of an existing S3 bucket to deliver Audit Manager report plan output to. Required when enable_audit_manager = true."
  default     = null
}

###########################
# General Variables
###########################

variable "tags" {
  type        = map(string)
  description = "(Optional) A map of tags to assign to all resources created by this module."
  default     = {}
}
