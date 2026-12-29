<!-- Improved compatibility of back to top link: See: https://github.com/othneildrew/Best-README-Template/pull/73 -->

<a name="readme-top"></a>

[![Contributors][contributors-shield]][contributors-url]
[![Forks][forks-shield]][forks-url]
[![Stargazers][stars-shield]][stars-url]
[![Issues][issues-shield]][issues-url]
[![MIT License][license-shield]][license-url]
[![LinkedIn][linkedin-shield]][linkedin-url]

<!-- PROJECT LOGO -->
<br />
<div align="center">
  <a href="https://github.com/zachreborn/terraform-modules">
    <img src="/images/terraform_modules_logo.webp" alt="Logo" width="500" height="500">
  </a>

<h3 align="center">aws_backup_member</h3>
  <p align="center">
    The static per-account footprint for org-wide tag-based tiered backup: a local staging vault and the IAM role AWS Backup assumes, with cross-account copy + KMS rights into the central backup account.
    <br />
    <a href="https://github.com/zachreborn/terraform-modules"><strong>Explore the docs »</strong></a>
    <br />
    <br />
    <a href="https://zacharyhill.co">Zachary Hill</a>
    ·
    <a href="https://github.com/zachreborn/terraform-modules/issues">Report Bug</a>
    ·
    <a href="https://github.com/zachreborn/terraform-modules/issues">Request Feature</a>
  </p>
</div>

<!-- TABLE OF CONTENTS -->
<details>
  <summary>Table of Contents</summary>
  <ol>
    <li><a href="#about">About</a></li>
    <li><a href="#prerequisites">Prerequisites</a></li>
    <li><a href="#usage">Usage</a></li>
    <li><a href="#notes--design-decisions">Notes & Design Decisions</a></li>
    <li><a href="#requirements">Requirements</a></li>
    <li><a href="#providers">Providers</a></li>
    <li><a href="#modules">Modules</a></li>
    <li><a href="#resources">Resources</a></li>
    <li><a href="#inputs">Inputs</a></li>
    <li><a href="#outputs">Outputs</a></li>
    <li><a href="#license">License</a></li>
    <li><a href="#contact">Contact</a></li>
  </ol>
</details>

## About

This module deploys the **member-account** half of a tag-based, tiered backup system. It is the
small, static footprint that must pre-exist in **every** account whose resources are protected by
the org `BACKUP_POLICY` (see the companion
[`aws_backup_organization_tiered`](../aws_backup_organization_tiered) module).

Its main parts are:

1. **A local staging vault** (`backup-staging`). AWS Backup always writes recovery points locally
   first; the org policy's `copy_actions` then ship them cross-account into the compliance-locked
   central vaults. Every tier keeps its local points for the same `staging_retention_days` (10 by
   default), and Vault Lock, when enabled, holds them for at least that long, so the most recent
   backups can't be deleted from inside the account.
2. **A restore vault** (`backup-restore`), encrypted with its own customer-managed key. It stays
   empty until the central account copies a recovery point back for a restore.
3. **The backup IAM role** (`AWSBackupServiceRole` by default) that AWS Backup assumes. It carries
   the AWS managed Backup/Restore + S3 backup/restore policies plus an inline policy granting
   `backup:CopyIntoBackupVault` and KMS encrypt rights **scoped to the central account's** vault and
   key ARNs — the identity half of cross-account copy.

Because the central account grants the whole organization and this module grants the central
account's ARNs, the module is **identical in every account** — only `central_account_id` varies, and
it is constant org-wide. Adding or changing backup tiers never touches this module.

> **Why this matters:** AWS Backup does **not** create or validate the staging vault or the role. If
> they are missing, the org policy still attaches and simply produces **no backup jobs** — a silent
> failure with no `BackupJobFailed` event. Deploy this module to every in-scope account (and wire it
> into the account baseline so new accounts inherit it).

## Prerequisites

- The org-wide **cross-account backup** global setting is enabled (management account).
- The central account's vaults and CMKs exist and grant the organization
  (`aws_backup_organization_tiered`). The cross-account grant is two-sided: central vaults grant the
  org, and this module grants the central account's ARNs.

## Usage

```hcl
module "backup_member" {
  source = "github.com/zachreborn/terraform-modules//modules/services/aws_backup_member?ref=vX.Y.Z"

  central_account_id = "992382491121"

  tags = {
    terraform = "true"
    service   = "backups"
  }
}
```

_For more examples, please refer to the [Documentation](https://github.com/zachreborn/terraform-modules)_

## Notes & Design Decisions

- **Staging uses the AWS-managed key by default.** `staging_kms_key_arn` defaults to null
  (`aws/backup`). AWS Backup can't copy EBS, EC2 or RDS recovery points into a vault on that key, so
  copy-backs go to the restore vault.
- **Separate restore vault.** Copied-back recovery points stay apart from fresh backups, and the
  vault's key is independent of the central account's keys. An empty vault has no charge; its KMS key
  does. Set `create_restore_vault = false` to leave it out.
- **Copy-back retention.** AWS Backup counts a copied recovery point's retention from the original
  backup time, not the copy time. Set the copy job's retention to the backup's age plus the time
  needed for the restore.
- **Restore paths.** Recent points restore here from `backup-staging`. Older points in the
  `prod_region` central vaults are copied back into `backup-restore` by the central account, then
  restored here. Points in the `dr_region` air-gapped vaults restore directly from this account
  through the RAM share.
- **Staging lock.** `vault_lock_mode` follows the same none → governance → compliance rollout as
  the central vaults. `staging_retention_days` must match the value in
  `aws_backup_organization_tiered`. Under compliance mode the floor is permanent and the vault can't
  be deleted while it holds recovery points.
- **Inline policy scope.** The cross-account copy policy targets `:<central_account_id>:` vault and
  key ARNs with wildcards rather than enumerating per-tier ARNs, so the module never needs the tier
  list and stays identical across accounts.
- **`force_destroy` defaults to false** to avoid destroying in-flight recovery points.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- terraform-docs output will be input automatically below-->
<!-- terraform-docs markdown table --output-file README.md --output-mode inject .-->
<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.0.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.0.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_backup_role"></a> [backup\_role](#module\_backup\_role) | ../../aws/iam/role | n/a |
| <a name="module_ebs_kms"></a> [ebs\_kms](#module\_ebs\_kms) | ../../aws/kms | n/a |
| <a name="module_restore_kms"></a> [restore\_kms](#module\_restore\_kms) | ../../aws/kms | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_backup_vault.restore](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/backup_vault) | resource |
| [aws_backup_vault.staging](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/backup_vault) | resource |
| [aws_backup_vault_lock_configuration.staging](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/backup_vault_lock_configuration) | resource |
| [aws_backup_vault_policy.restore](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/backup_vault_policy) | resource |
| [aws_backup_vault_policy.staging](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/backup_vault_policy) | resource |
| [aws_ebs_default_kms_key.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ebs_default_kms_key) | resource |
| [aws_ebs_encryption_by_default.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ebs_encryption_by_default) | resource |
| [aws_iam_role_policy.cross_account_copy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_kms_key_policy.restore](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key_policy) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_backup_role_name"></a> [backup\_role\_name](#input\_backup\_role\_name) | (Optional) Name of the IAM role AWS Backup assumes in this account. Must match the backup\_role\_name referenced by the org BACKUP\_POLICY selections ($account token). | `string` | `"AWSBackupServiceRole"` | no |
| <a name="input_backup_role_path"></a> [backup\_role\_path](#input\_backup\_role\_path) | (Optional) Path for the backup IAM role. | `string` | `"/"` | no |
| <a name="input_backup_role_permissions_boundary"></a> [backup\_role\_permissions\_boundary](#input\_backup\_role\_permissions\_boundary) | (Optional) ARN of a permissions boundary policy to attach to the backup role. | `string` | `null` | no |
| <a name="input_central_account_id"></a> [central\_account\_id](#input\_central\_account\_id) | (Required) The AWS account ID of the central backup (delegated administrator) account that holds the compliance-locked central vaults and their CMKs. The backup role's inline policy is scoped to this account's vault and key ARNs so recovery points can be copied cross-account. This is the only value that varies between member accounts (and it is constant org-wide). | `string` | n/a | yes |
| <a name="input_central_backup_role_name"></a> [central\_backup\_role\_name](#input\_central\_backup\_role\_name) | (Optional) Name of the IAM role that runs copy-back jobs in the central account. Must match central\_backup\_role\_name in the aws\_backup\_organization\_tiered module. The restore vault's KMS key policy grants this role. | `string` | `"AWSBackupCentralRole"` | no |
| <a name="input_central_backup_role_path"></a> [central\_backup\_role\_path](#input\_central\_backup\_role\_path) | (Optional) Path of the central account's copy-back role. Must match central\_backup\_role\_path in the aws\_backup\_organization\_tiered module. | `string` | `"/"` | no |
| <a name="input_changeable_for_days"></a> [changeable\_for\_days](#input\_changeable\_for\_days) | (Optional) Grace window in days during which a compliance-mode lock can still be removed. AWS minimum is 3. Only applies when vault\_lock\_mode = "compliance". | `number` | `3` | no |
| <a name="input_create_restore_vault"></a> [create\_restore\_vault](#input\_create\_restore\_vault) | (Optional) Create a vault, encrypted with its own customer-managed KMS key, that receives recovery points copied back from the central account for a restore. The key and vault policies let the central backup account copy in. | `bool` | `true` | no |
| <a name="input_ebs_kms_alias_prefix"></a> [ebs\_kms\_alias\_prefix](#input\_ebs\_kms\_alias\_prefix) | (Optional) Alias name prefix for the default EBS encryption key. | `string` | `"ebs-default"` | no |
| <a name="input_ebs_kms_deletion_window_in_days"></a> [ebs\_kms\_deletion\_window\_in\_days](#input\_ebs\_kms\_deletion\_window\_in\_days) | (Optional) Waiting period, in days, before the default EBS encryption key is deleted after it is scheduled for deletion. Must be between 7 and 30. | `number` | `30` | no |
| <a name="input_manage_ebs_default_encryption"></a> [manage\_ebs\_default\_encryption](#input\_manage\_ebs\_default\_encryption) | (Optional) Create a customer-managed KMS key, make it this account's default EBS encryption key, and turn on EBS encryption by default in the current region. The key policy lets the central backup account use the key, which AWS Backup requires to copy EBS and EC2 backups cross-account. Volumes encrypted with the AWS-managed aws/ebs key cannot be copied cross-account. Existing volumes keep their current key. | `bool` | `true` | no |
| <a name="input_managed_policy_arns"></a> [managed\_policy\_arns](#input\_managed\_policy\_arns) | (Optional) AWS managed policy ARNs attached to the backup role. Defaults to the AWS Backup service-role policies for backup, restore, and S3 backup/restore, which together cover all AWS Backup-supported resource types. | `list(string)` | <pre>[<br/>  "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup",<br/>  "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores",<br/>  "arn:aws:iam::aws:policy/AWSBackupServiceRolePolicyForS3Backup",<br/>  "arn:aws:iam::aws:policy/AWSBackupServiceRolePolicyForS3Restore"<br/>]</pre> | no |
| <a name="input_restore_kms_alias_prefix"></a> [restore\_kms\_alias\_prefix](#input\_restore\_kms\_alias\_prefix) | (Optional) Alias name prefix for the restore vault's KMS key. | `string` | `"backup-restore"` | no |
| <a name="input_restore_kms_deletion_window_in_days"></a> [restore\_kms\_deletion\_window\_in\_days](#input\_restore\_kms\_deletion\_window\_in\_days) | (Optional) Waiting period, in days, before the restore vault's KMS key is deleted after it is scheduled for deletion. Must be between 7 and 30. | `number` | `30` | no |
| <a name="input_restore_vault_force_destroy"></a> [restore\_vault\_force\_destroy](#input\_restore\_vault\_force\_destroy) | (Optional) Allow Terraform to delete the restore vault even if it contains recovery points. | `bool` | `false` | no |
| <a name="input_restore_vault_name"></a> [restore\_vault\_name](#input\_restore\_vault\_name) | (Optional) Name of the restore vault. Must differ from staging\_vault\_name. | `string` | `"backup-restore"` | no |
| <a name="input_staging_kms_key_arn"></a> [staging\_kms\_key\_arn](#input\_staging\_kms\_key\_arn) | (Optional) ARN of a customer-managed KMS key to encrypt the staging vault. Defaults to null, which uses the AWS-managed AWS Backup key (aws/backup). Cross-account copies of resource types not fully managed by AWS Backup (such as EBS, EC2, and RDS) require customer-managed keys, so with the default key those resources are copied back into the restore vault instead. | `string` | `null` | no |
| <a name="input_staging_max_retention_days"></a> [staging\_max\_retention\_days](#input\_staging\_max\_retention\_days) | (Optional) Vault Lock maximum retention for the staging vault, in days. Null sets no maximum. | `number` | `null` | no |
| <a name="input_staging_retention_days"></a> [staging\_retention\_days](#input\_staging\_retention\_days) | (Optional) Vault Lock minimum retention for the staging vault, in days. Must equal staging\_retention\_days in the aws\_backup\_organization\_tiered module, which sets how long every rule keeps its local recovery points; a shorter rule lifecycle fails the lock check. Copy-backs into this vault must also be kept at least this long. | `number` | `10` | no |
| <a name="input_staging_vault_force_destroy"></a> [staging\_vault\_force\_destroy](#input\_staging\_vault\_force\_destroy) | (Optional) Allow Terraform to delete the staging vault even if it contains recovery points. Defaults to false to avoid accidental destruction of in-flight recovery points. Has no effect on a compliance-locked vault, which cannot be deleted while it holds recovery points. | `bool` | `false` | no |
| <a name="input_staging_vault_name"></a> [staging\_vault\_name](#input\_staging\_vault\_name) | (Optional) Name of the local, tier-agnostic staging vault. AWS Backup always writes recovery points locally first; this vault must match the staging\_vault\_name configured in the org BACKUP\_POLICY. Retention and locking are set by staging\_retention\_days and vault\_lock\_mode. | `string` | `"backup-staging"` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A map of tags to assign to all resources created by this module. | `map(string)` | `{}` | no |
| <a name="input_vault_lock_mode"></a> [vault\_lock\_mode](#input\_vault\_lock\_mode) | (Optional) AWS Backup Vault Lock mode for the staging vault. "none" applies no lock. "governance" enforces retention, but principals with the required IAM permissions can remove or alter it. "compliance" becomes IRREVERSIBLE (even for root) once the changeable\_for\_days grace window expires; after that the staging vault can't be deleted while it holds recovery points and its retention floor can't change. | `string` | `"none"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_backup_role_arn"></a> [backup\_role\_arn](#output\_backup\_role\_arn) | ARN of the IAM role AWS Backup assumes in this account. |
| <a name="output_backup_role_name"></a> [backup\_role\_name](#output\_backup\_role\_name) | Name of the IAM role AWS Backup assumes in this account. |
| <a name="output_ebs_kms_key_arn"></a> [ebs\_kms\_key\_arn](#output\_ebs\_kms\_key\_arn) | ARN of the default EBS encryption key, or null when manage\_ebs\_default\_encryption is false. |
| <a name="output_restore_kms_key_arn"></a> [restore\_kms\_key\_arn](#output\_restore\_kms\_key\_arn) | ARN of the restore vault's KMS key, or null when create\_restore\_vault is false. |
| <a name="output_restore_vault_arn"></a> [restore\_vault\_arn](#output\_restore\_vault\_arn) | ARN of the restore vault, the destination for copy-back from the central account, or null when create\_restore\_vault is false. |
| <a name="output_restore_vault_name"></a> [restore\_vault\_name](#output\_restore\_vault\_name) | Name of the restore vault, or null when create\_restore\_vault is false. |
| <a name="output_restore_vault_policy"></a> [restore\_vault\_policy](#output\_restore\_vault\_policy) | Resource-based access policy on the restore vault, or null when create\_restore\_vault is false. |
| <a name="output_staging_vault_arn"></a> [staging\_vault\_arn](#output\_staging\_vault\_arn) | ARN of the local staging backup vault. |
| <a name="output_staging_vault_name"></a> [staging\_vault\_name](#output\_staging\_vault\_name) | Name of the local staging backup vault. |
| <a name="output_staging_vault_policy"></a> [staging\_vault\_policy](#output\_staging\_vault\_policy) | Resource-based access policy on the staging vault. |
| <a name="output_vault_lock_mode"></a> [vault\_lock\_mode](#output\_vault\_lock\_mode) | The AWS Backup Vault Lock mode applied to the staging vault (none, governance, or compliance). |
<!-- END_TF_DOCS -->

<!-- LICENSE -->

## License

Distributed under the MIT License. See `LICENSE.txt` for more information.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- CONTACT -->

## Contact

Zachary Hill - [![LinkedIn][linkedin-shield]][linkedin-url] - zhill@zacharyhill.co

Project Link: [https://github.com/zachreborn/terraform-modules](https://github.com/zachreborn/terraform-modules)

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- ACKNOWLEDGMENTS -->

## Acknowledgments

- [Zachary Hill](https://zacharyhill.co)
- [Jake Jones](https://github.com/jakeasarus)

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- MARKDOWN LINKS & IMAGES -->

[contributors-shield]: https://img.shields.io/github/contributors/zachreborn/terraform-modules.svg?style=for-the-badge
[contributors-url]: https://github.com/zachreborn/terraform-modules/graphs/contributors
[forks-shield]: https://img.shields.io/github/forks/zachreborn/terraform-modules.svg?style=for-the-badge
[forks-url]: https://github.com/zachreborn/terraform-modules/network/members
[stars-shield]: https://img.shields.io/github/stars/zachreborn/terraform-modules.svg?style=for-the-badge
[stars-url]: https://github.com/zachreborn/terraform-modules/stargazers
[issues-shield]: https://img.shields.io/github/issues/zachreborn/terraform-modules.svg?style=for-the-badge
[issues-url]: https://github.com/zachreborn/terraform-modules/issues
[license-shield]: https://img.shields.io/github/license/zachreborn/terraform-modules.svg?style=for-the-badge
[license-url]: https://github.com/zachreborn/terraform-modules/blob/master/LICENSE.txt
[linkedin-shield]: https://img.shields.io/badge/-LinkedIn-black.svg?style=for-the-badge&logo=linkedin&colorB=555
[linkedin-url]: https://www.linkedin.com/in/zachary-hill-5524257a/
