mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "111111111111"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-west-2"
    }
  }

  mock_resource "aws_kms_key" {
    defaults = {
      arn = "arn:aws:kms:us-west-2:111111111111:key/00000000-0000-0000-0000-000000000000"
    }
  }

  mock_resource "aws_backup_vault" {
    defaults = {
      arn = "arn:aws:backup:us-west-2:111111111111:backup-vault:backup-staging"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::111111111111:role/AWSBackupServiceRole"
    }
  }
}

variables {
  central_account_id = "222222222222"
}

run "baseline_defaults" {
  command = apply

  assert {
    condition     = aws_backup_vault.staging.name == "backup-staging"
    error_message = "Staging vault should default to backup-staging."
  }

  assert {
    condition     = aws_backup_vault.staging.force_destroy == false
    error_message = "Staging vault force_destroy should default to false."
  }

  assert {
    condition     = length(aws_backup_vault_lock_configuration.staging) == 0
    error_message = "No Vault Lock should be created when vault_lock_mode = none."
  }

  assert {
    condition     = module.backup_role.name == "AWSBackupServiceRole"
    error_message = "Backup role should default to AWSBackupServiceRole."
  }

  assert {
    condition     = aws_iam_role_policy.cross_account_copy.role == "AWSBackupServiceRole"
    error_message = "Cross-account copy policy should attach to the backup role."
  }

  assert {
    condition     = output.staging_vault_name == "backup-staging"
    error_message = "staging_vault_name output should match the vault name."
  }

  assert {
    condition     = output.staging_vault_arn == "arn:aws:backup:us-west-2:111111111111:backup-vault:backup-staging"
    error_message = "staging_vault_arn output should be the staging vault ARN."
  }

  assert {
    condition     = output.backup_role_name == "AWSBackupServiceRole"
    error_message = "backup_role_name output should match the role name."
  }

  assert {
    condition     = output.backup_role_arn == "arn:aws:iam::111111111111:role/AWSBackupServiceRole"
    error_message = "backup_role_arn output should be the backup role ARN."
  }

  assert {
    condition     = output.vault_lock_mode == "none"
    error_message = "vault_lock_mode output should default to none."
  }
}

run "central_account_id_scopes_policies" {
  command = plan

  assert {
    condition     = jsondecode(aws_iam_role_policy.cross_account_copy.policy).Statement[0].Resource == "arn:aws:backup:*:222222222222:backup-vault:*"
    error_message = "Copy statement should be scoped to the central account's vaults."
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.cross_account_copy.policy).Statement[1].Resource == "arn:aws:kms:*:222222222222:key/*"
    error_message = "KMS statement should be scoped to the central account's keys."
  }

  assert {
    condition     = jsondecode(output.staging_vault_policy).Statement[0].Principal.AWS == "arn:aws:iam::222222222222:root"
    error_message = "Staging vault policy should allow the central account to copy in."
  }

  assert {
    condition     = jsondecode(output.staging_vault_policy).Statement[0].Action == "backup:CopyIntoBackupVault"
    error_message = "Staging vault policy should grant only backup:CopyIntoBackupVault."
  }
}

run "lock_governance" {
  command = plan

  variables {
    vault_lock_mode            = "governance"
    staging_retention_days     = 14
    staging_max_retention_days = 35
    changeable_for_days        = 7
  }

  assert {
    condition     = length(aws_backup_vault_lock_configuration.staging) == 1
    error_message = "Governance mode should create a Vault Lock."
  }

  assert {
    condition     = aws_backup_vault_lock_configuration.staging[0].changeable_for_days == null
    error_message = "changeable_for_days should be null outside compliance mode."
  }

  assert {
    condition     = aws_backup_vault_lock_configuration.staging[0].min_retention_days == 14
    error_message = "Lock min_retention_days should equal staging_retention_days."
  }

  assert {
    condition     = aws_backup_vault_lock_configuration.staging[0].max_retention_days == 35
    error_message = "Lock max_retention_days should equal staging_max_retention_days."
  }

  assert {
    condition     = output.vault_lock_mode == "governance"
    error_message = "vault_lock_mode output should be governance."
  }
}

run "lock_compliance" {
  command = plan

  variables {
    vault_lock_mode     = "compliance"
    changeable_for_days = 7
  }

  assert {
    condition     = length(aws_backup_vault_lock_configuration.staging) == 1
    error_message = "Compliance mode should create a Vault Lock."
  }

  assert {
    condition     = aws_backup_vault_lock_configuration.staging[0].changeable_for_days == 7
    error_message = "changeable_for_days should pass through in compliance mode."
  }

  assert {
    condition     = aws_backup_vault_lock_configuration.staging[0].min_retention_days == 10
    error_message = "Lock min_retention_days should default to 10."
  }

  assert {
    condition     = aws_backup_vault_lock_configuration.staging[0].max_retention_days == null
    error_message = "Lock max_retention_days should default to null."
  }

  assert {
    condition     = output.vault_lock_mode == "compliance"
    error_message = "vault_lock_mode output should be compliance."
  }
}

# Do NOT weaken these assertions (or any you add) to force a pass. If a `run` block fails,
# treat it as a signal that the module code has a bug and fix the root cause in main.tf /
# variables.tf / outputs.tf, then re-run `tofu test` until it passes for the right reason.

run "ebs_default_encryption" {
  command = apply

  assert {
    condition     = length(module.ebs_kms) == 1 && aws_ebs_encryption_by_default.this[0].enabled
    error_message = "EBS default encryption and its key should be managed by default."
  }

  assert {
    condition     = aws_ebs_default_kms_key.this[0].key_arn == module.ebs_kms[0].arn
    error_message = "The account default EBS key should be the module's key."
  }

  assert {
    condition     = contains([for s in jsondecode(local.ebs_kms_key_policy).Statement : s.Principal.AWS], "arn:aws:iam::222222222222:root")
    error_message = "The EBS key policy should grant the central backup account."
  }
}

run "ebs_default_encryption_disabled" {
  command = apply

  variables {
    manage_ebs_default_encryption = false
  }

  assert {
    condition     = length(module.ebs_kms) == 0 && length(aws_ebs_default_kms_key.this) == 0 && output.ebs_kms_key_arn == null
    error_message = "No EBS key or default setting should be managed when disabled."
  }
}

run "restore_vault" {
  command = apply

  assert {
    condition     = aws_backup_vault.restore[0].name == "backup-restore" && output.restore_vault_name == "backup-restore"
    error_message = "The restore vault should be created by default and named backup-restore."
  }

  assert {
    condition     = aws_backup_vault.restore[0].force_destroy == false
    error_message = "Restore vault force_destroy should default to false."
  }

  assert {
    condition     = aws_backup_vault.restore[0].kms_key_arn == module.restore_kms[0].arn && output.restore_kms_key_arn == module.restore_kms[0].arn
    error_message = "The restore vault should be encrypted with the module's restore key."
  }

  assert {
    condition     = module.restore_kms[0].enable_key_rotation && module.restore_kms[0].deletion_window_in_days == 30
    error_message = "The restore key should rotate and default to a 30-day deletion window."
  }

  assert {
    condition     = aws_kms_key_policy.restore[0].key_id == module.restore_kms[0].key_id
    error_message = "The restore key policy should attach to the restore key."
  }

  assert {
    condition     = output.restore_vault_arn == aws_backup_vault.restore[0].arn
    error_message = "restore_vault_arn output should be the restore vault ARN."
  }

  assert {
    condition     = jsondecode(output.restore_vault_policy).Statement[0].Principal.AWS == "arn:aws:iam::222222222222:root" && jsondecode(output.restore_vault_policy).Statement[0].Action == "backup:CopyIntoBackupVault"
    error_message = "Restore vault policy should grant the central account only backup:CopyIntoBackupVault."
  }

  assert {
    condition     = jsondecode(output.restore_vault_policy).Statement[0].Resource == aws_backup_vault.restore[0].arn
    error_message = "Restore vault policy should be scoped to the restore vault."
  }

  assert {
    condition = alltrue([
      for s in jsondecode(aws_kms_key_policy.restore[0].policy).Statement :
      toset(s.Condition.ArnLike["aws:PrincipalArn"]) == toset([
        "arn:aws:iam::222222222222:role/AWSBackupCentralRole",
        "arn:aws:iam::222222222222:role/aws-service-role/backup.amazonaws.com/AWSServiceRoleForBackup",
      ]) if s.Principal.AWS == "arn:aws:iam::222222222222:root"
    ])
    error_message = "Every central account grant on the restore key should be limited to the central backup roles."
  }

  assert {
    condition     = length([for s in jsondecode(aws_kms_key_policy.restore[0].policy).Statement : s if s.Principal.AWS == "arn:aws:iam::222222222222:root"]) == 2
    error_message = "The restore key policy should grant the central account key use and grant creation."
  }

  assert {
    condition = alltrue([
      for s in jsondecode(aws_kms_key_policy.restore[0].policy).Statement :
      s.Condition.StringEquals["kms:CallerAccount"] == "111111111111" if s.Principal.AWS == "*"
    ])
    error_message = "Wildcard principals on the restore key should be limited to this account."
  }
}

run "restore_vault_overrides" {
  command = apply

  variables {
    restore_vault_name                  = "copy-back"
    restore_vault_force_destroy         = true
    restore_kms_alias_prefix            = "copy-back-key"
    restore_kms_deletion_window_in_days = 7
    central_backup_role_name            = "CustomCentralRole"
    central_backup_role_path            = "/backup/"
  }

  assert {
    condition     = aws_backup_vault.restore[0].name == "copy-back" && aws_backup_vault.restore[0].force_destroy
    error_message = "Restore vault name and force_destroy should pass through."
  }

  assert {
    condition     = module.restore_kms[0].alias_name_prefix == "alias/copy-back-key" && module.restore_kms[0].deletion_window_in_days == 7
    error_message = "Restore key alias prefix and deletion window should pass through."
  }

  assert {
    condition     = strcontains(aws_kms_key_policy.restore[0].policy, "arn:aws:iam::222222222222:role/backup/CustomCentralRole")
    error_message = "The restore key policy should grant the configured central role."
  }
}

run "restore_vault_disabled" {
  command = apply

  variables {
    create_restore_vault = false
  }

  assert {
    condition     = length(module.restore_kms) == 0 && length(aws_kms_key_policy.restore) == 0 && length(aws_backup_vault.restore) == 0 && length(aws_backup_vault_policy.restore) == 0
    error_message = "No restore vault resources should be created when disabled."
  }

  assert {
    condition     = output.restore_vault_arn == null && output.restore_vault_name == null && output.restore_vault_policy == null && output.restore_kms_key_arn == null
    error_message = "Restore vault outputs should be null when disabled."
  }
}
