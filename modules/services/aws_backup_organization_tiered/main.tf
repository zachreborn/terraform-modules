###########################
# Provider Configuration
###########################
terraform {
  # Optional object attribute defaults in backup_tiers require Terraform 1.3.0.
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source = "hashicorp/aws"
      # encryption_key_arn on aws_backup_logically_air_gapped_vault was introduced in AWS provider 6.22.0.
      version               = ">= 6.22.0"
      configuration_aliases = [aws.prod_region, aws.dr_region]
    }
  }
}

###########################
# Data Sources
###########################
data "aws_organizations_organization" "this" {
  provider = aws.prod_region
}

###########################
# Locals
###########################
locals {
  org_id = data.aws_organizations_organization.this.id

  central_vault_names = {
    for tkey, _ in var.backup_tiers : tkey => "${var.central_vault_prefix}${tkey}"
  }

  dr_tiers = {
    for tkey, tier in var.backup_tiers : tkey => tier if tier.copy_to_dr
  }

  policy_regions = coalesce(var.policy_regions, [var.prod_region])

  central_backup_assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowAWSBackupAssumeRole"
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "backup.amazonaws.com" }
    }]
  })

  vault_access_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowOrgCopyIntoBackupVault"
      Effect    = "Allow"
      Principal = "*"
      Action    = "backup:CopyIntoBackupVault"
      Resource  = "*"
      Condition = {
        StringEquals = {
          "aws:PrincipalOrgID" = local.org_id
        }
      }
    }]
  })

  kms_backup_role_arns = [
    "arn:aws:iam::*:role/${var.backup_role_name}",
    "arn:aws:iam::${var.central_account_id}:role${var.central_backup_role_path}${var.central_backup_role_name}",
    "arn:aws:iam::*:role/aws-service-role/backup.amazonaws.com/AWSServiceRoleForBackup",
  ]

  kms_key_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnableCentralAccountKeyAdministration"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${var.central_account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "AllowOrgBackupCopyEncryption"
        Effect    = "Allow"
        Principal = "*"
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:PrincipalOrgID" = local.org_id
          }
          ArnLike = {
            "aws:PrincipalArn" = local.kms_backup_role_arns
          }
        }
      },
      {
        Sid       = "AllowOrgBackupServiceGrants"
        Effect    = "Allow"
        Principal = "*"
        Action    = "kms:CreateGrant"
        Resource  = "*"
        Condition = {
          StringEquals = {
            "aws:PrincipalOrgID" = local.org_id
          }
          ArnLike = {
            "aws:PrincipalArn" = local.kms_backup_role_arns
          }
          Bool = {
            "kms:GrantIsForAWSResource" = true
          }
        }
      }
    ]
  })

  backup_policy = {
    plans = {
      for tkey, tier in var.backup_tiers : "${var.policy_name}-tier-${tkey}" => {
        regions = { "@@assign" = local.policy_regions }
        advanced_backup_settings = {
          ec2 = {
            windows_vss = { "@@assign" = var.windows_vss }
          }
        }
        rules = {
          for rule in tier.rules : rule.name => merge(
            {
              schedule_expression            = { "@@assign" = rule.schedule }
              start_backup_window_minutes    = { "@@assign" = tostring(rule.start_window_minutes) }
              complete_backup_window_minutes = { "@@assign" = tostring(rule.completion_window_minutes) }
              target_backup_vault_name       = { "@@assign" = var.staging_vault_name }
              lifecycle = {
                delete_after_days = { "@@assign" = tostring(coalesce(rule.local_delete_after_days, var.staging_retention_days)) }
              }
            },
            rule.continuous ? {
              enable_continuous_backup = { "@@assign" = true }
            } : {},
            (rule.central_copy && !rule.continuous) ? {
              copy_actions = merge(
                {
                  "arn:aws:backup:${var.prod_region}:${var.central_account_id}:backup-vault:${local.central_vault_names[tkey]}" = {
                    target_backup_vault_arn = { "@@assign" = "arn:aws:backup:${var.prod_region}:${var.central_account_id}:backup-vault:${local.central_vault_names[tkey]}" }
                    lifecycle = merge(
                      { delete_after_days = { "@@assign" = tostring(rule.central_delete_after_days) } },
                      rule.central_cold_after_days != null ? {
                        move_to_cold_storage_after_days = { "@@assign" = tostring(rule.central_cold_after_days) }
                      } : {}
                    )
                  }
                },
                (tier.copy_to_dr && rule.dr_copy) ? {
                  "arn:aws:backup:${var.dr_region}:${var.central_account_id}:backup-vault:${local.central_vault_names[tkey]}" = {
                    target_backup_vault_arn = { "@@assign" = "arn:aws:backup:${var.dr_region}:${var.central_account_id}:backup-vault:${local.central_vault_names[tkey]}" }
                    lifecycle = {
                      delete_after_days = { "@@assign" = tostring(coalesce(rule.dr_delete_after_days, var.dr_retention_days)) }
                    }
                  }
                } : {}
              )
            } : {}
          )
        }
        selections = {
          resources = {
            "by-${var.tag_key}" = merge(
              {
                iam_role_arn   = { "@@assign" = "arn:aws:iam::$account:role/${var.backup_role_name}" }
                resource_types = { "@@assign" = ["*"] }
                conditions = {
                  string_equals = {
                    "${var.tag_key}-${tkey}" = {
                      condition_key   = { "@@assign" = "aws:ResourceTag/${var.tag_key}" }
                      condition_value = { "@@assign" = tkey }
                    }
                  }
                }
              },
              length(var.not_resource_types) > 0 ? {
                not_resource_types = { "@@assign" = var.not_resource_types }
              } : {}
            )
          }
        }
      }
    }
  }
}

###########################
# Central Backup IAM Role
###########################
module "central_backup_role" {
  source = "../../aws/iam/role"
  providers = {
    aws = aws.prod_region
  }

  name                 = var.central_backup_role_name
  path                 = var.central_backup_role_path
  permissions_boundary = var.central_backup_role_permissions_boundary
  assume_role_policy   = local.central_backup_assume_role_policy
  policy_arns          = var.central_backup_role_policy_arns
  tags                 = var.tags
}

###########################
# Central KMS Keys (prod_region)
###########################
module "central_kms_prod" {
  source   = "../../aws/kms"
  for_each = var.backup_tiers
  providers = {
    aws = aws.prod_region
  }

  name_prefix             = "${var.central_vault_prefix}${each.key}-${var.prod_region}"
  description             = "CMK for central backup vault ${each.key} (${var.prod_region})"
  deletion_window_in_days = var.kms_deletion_window_in_days
  enable_key_rotation     = var.kms_enable_key_rotation
  policy                  = local.kms_key_policy
  tags                    = var.tags
}

###########################
# Central Vaults (prod_region)
###########################
resource "aws_backup_vault" "central_prod" {
  for_each = var.backup_tiers
  provider = aws.prod_region

  kms_key_arn = module.central_kms_prod[each.key].arn
  name        = local.central_vault_names[each.key]
  tags        = merge(tomap({ Name = local.central_vault_names[each.key] }), var.tags)
}

resource "aws_backup_vault_policy" "central_prod" {
  for_each = var.backup_tiers
  provider = aws.prod_region

  backup_vault_name = aws_backup_vault.central_prod[each.key].name
  policy            = local.vault_access_policy
}

resource "aws_backup_vault_lock_configuration" "central_prod" {
  for_each = var.vault_lock_mode != "none" ? var.backup_tiers : {}
  provider = aws.prod_region

  backup_vault_name   = aws_backup_vault.central_prod[each.key].name
  changeable_for_days = var.vault_lock_mode == "compliance" ? var.changeable_for_days : null
  min_retention_days  = each.value.vault_min_retention_days
}

###########################
# Central KMS Keys (dr_region)
###########################
module "central_kms_dr" {
  source   = "../../aws/kms"
  for_each = local.dr_tiers
  providers = {
    aws = aws.dr_region
  }

  name_prefix             = "${var.central_vault_prefix}${each.key}-${var.dr_region}"
  description             = "CMK for central backup vault ${each.key} (${var.dr_region})"
  deletion_window_in_days = var.kms_deletion_window_in_days
  enable_key_rotation     = var.kms_enable_key_rotation
  policy                  = local.kms_key_policy
  tags                    = var.tags
}

###########################
# Central Vaults (dr_region)
###########################
resource "aws_backup_logically_air_gapped_vault" "central_dr" {
  for_each = local.dr_tiers
  provider = aws.dr_region

  name               = local.central_vault_names[each.key]
  encryption_key_arn = module.central_kms_dr[each.key].arn
  min_retention_days = var.dr_retention_days
  max_retention_days = coalesce(each.value.dr_max_retention_days, var.dr_retention_days)
  tags               = merge(tomap({ Name = local.central_vault_names[each.key] }), var.tags)
}

resource "aws_backup_vault_policy" "central_dr" {
  for_each = local.dr_tiers
  provider = aws.dr_region

  backup_vault_name = aws_backup_logically_air_gapped_vault.central_dr[each.key].name
  policy            = local.vault_access_policy

  lifecycle {
    replace_triggered_by = [aws_backup_logically_air_gapped_vault.central_dr[each.key]]
  }
}

###########################
# DR Vault Sharing (AWS RAM)
###########################
resource "aws_ram_resource_share" "central_dr" {
  count    = var.share_dr_vaults_with_target_ous && length(local.dr_tiers) > 0 ? 1 : 0
  provider = aws.dr_region

  name                      = "${var.central_vault_prefix}dr"
  allow_external_principals = false
  tags                      = var.tags
}

resource "aws_ram_resource_association" "central_dr" {
  for_each = var.share_dr_vaults_with_target_ous ? local.dr_tiers : {}
  provider = aws.dr_region

  resource_arn       = aws_backup_logically_air_gapped_vault.central_dr[each.key].arn
  resource_share_arn = aws_ram_resource_share.central_dr[0].arn

  lifecycle {
    replace_triggered_by = [aws_backup_logically_air_gapped_vault.central_dr[each.key]]
  }
}

resource "aws_ram_principal_association" "central_dr" {
  for_each = var.share_dr_vaults_with_target_ous && length(local.dr_tiers) > 0 ? toset(var.target_ou_ids) : toset([])
  provider = aws.dr_region

  principal          = "arn:aws:organizations::${data.aws_organizations_organization.this.master_account_id}:ou/${local.org_id}/${each.value}"
  resource_share_arn = aws_ram_resource_share.central_dr[0].arn
}

###########################
# Organization BACKUP_POLICY
###########################
resource "aws_organizations_policy" "tiered_backup" {
  provider = aws.prod_region

  content     = jsonencode(local.backup_policy)
  description = "Tag-based tiered backup policy. Tier dimensions derived from the backup_tiers map."
  name        = var.policy_name
  type        = "BACKUP_POLICY"
  tags        = var.tags

  lifecycle {
    precondition {
      condition = alltrue(flatten([
        for tkey, tier in var.backup_tiers : [
          for rule in tier.rules :
          rule.dr_delete_after_days == null ? true : (
            rule.dr_delete_after_days >= var.dr_retention_days &&
            rule.dr_delete_after_days <= coalesce(tier.dr_max_retention_days, var.dr_retention_days)
          )
        ]
      ]))
      error_message = "Each dr_delete_after_days must be between dr_retention_days (the DR vault minimum) and the tier's dr_max_retention_days (the DR vault maximum)."
    }
    precondition {
      condition = alltrue([
        for tkey, tier in var.backup_tiers :
        tier.dr_max_retention_days == null ? true : tier.dr_max_retention_days >= var.dr_retention_days
      ])
      error_message = "Each tier's dr_max_retention_days must be >= dr_retention_days."
    }
    precondition {
      condition = alltrue(flatten([
        for tkey, tier in var.backup_tiers : [
          for rule in tier.rules :
          rule.local_delete_after_days == null ? true : rule.local_delete_after_days >= var.staging_retention_days
        ]
      ]))
      error_message = "Each local_delete_after_days must be >= staging_retention_days (the staging vault lock floor)."
    }
  }
}

resource "aws_organizations_policy_attachment" "tiered_backup" {
  for_each = toset(var.target_ou_ids)
  provider = aws.prod_region

  policy_id = aws_organizations_policy.tiered_backup.id
  target_id = each.value
}

###########################
# Audit Manager (optional)
###########################
resource "aws_backup_framework" "this" {
  count    = var.enable_audit_manager ? 1 : 0
  provider = aws.prod_region

  name        = replace("${var.policy_name}_framework", "-", "_")
  description = "Codifies the tiered backup rules for org-wide AWS Backup compliance reporting."

  control {
    name = "BACKUP_RESOURCES_PROTECTED_BY_BACKUP_PLAN"
  }

  control {
    name = "BACKUP_RECOVERY_POINT_MINIMUM_RETENTION_CHECK"
    input_parameter {
      name  = "requiredRetentionDays"
      value = tostring(min([for _, tier in var.backup_tiers : tier.vault_min_retention_days]...))
    }
  }

  control {
    name = "BACKUP_RECOVERY_POINT_ENCRYPTED"
  }

  tags = var.tags
}

resource "aws_backup_report_plan" "this" {
  count    = var.enable_audit_manager ? 1 : 0
  provider = aws.prod_region

  name        = replace("${var.policy_name}_report", "-", "_")
  description = "Daily org-wide AWS Backup compliance report for the tiered backup framework."

  report_delivery_channel {
    s3_bucket_name = var.audit_report_s3_bucket_name
    formats        = ["CSV"]
  }

  report_setting {
    report_template = "BACKUP_JOB_REPORT"
    accounts        = ["ROOT"]
    regions         = distinct(concat([var.prod_region, var.dr_region]))
  }

  tags = var.tags

  lifecycle {
    precondition {
      condition     = !var.enable_audit_manager || var.audit_report_s3_bucket_name != null
      error_message = "audit_report_s3_bucket_name must be set when enable_audit_manager = true."
    }
  }
}
