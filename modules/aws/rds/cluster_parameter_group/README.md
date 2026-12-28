<!-- Blank module readme template: Do a search and replace with your text editor for the following: `module_name`, `module_description` -->
<!-- Improved compatibility of back to top link: See: https://github.com/othneildrew/Best-README-Template/pull/73 -->

<a name="readme-top"></a>

<!-- PROJECT SHIELDS -->
<!--
*** I'm using markdown "reference style" links for readability.
*** Reference links are enclosed in brackets [ ] instead of parentheses ( ).
*** See the bottom of this document for the declaration of the reference variables
*** for contributors-url, forks-url, etc. This is an optional, concise syntax you may use.
*** https://www.markdownguide.org/basic-syntax/#reference-style-links
-->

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

<h3 align="center">RDS Cluster Parameter Group</h3>
  <p align="center">
    This module configures a RDS cluster parameter group for use in a cluster and with cluster instances.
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
    <li><a href="#usage">Usage</a></li>
    <li><a href="#requirements">Requirements</a></li>
    <li><a href="#providers">Providers</a></li>
    <li><a href="#modules">Modules</a></li>
    <li><a href="#Resources">Resources</a></li>
    <li><a href="#inputs">Inputs</a></li>
    <li><a href="#outputs">Outputs</a></li>
    <li><a href="#license">License</a></li>
    <li><a href="#contact">Contact</a></li>
    <li><a href="#acknowledgments">Acknowledgments</a></li>
  </ol>
</details>

<!-- USAGE EXAMPLES -->

## Usage

Manages one `aws_rds_cluster_parameter_group` at its existing singleton address. Parameter values configure the server; they do not prove a negotiated hybrid connection.

### Prerequisites

- OpenTofu 1.6+ or Terraform 1.3+, and AWS provider 6.0.0+. The optional object attribute requires Terraform 1.3; parameter blocks already exist in AWS 6.0.0.
- An independently provisioned, compatible engine/family and private network, IAM permissions, and an approved parameter-group association/maintenance plan. All four existing inputs (`description`, `family`, `name`, `tags`) remain required, despite legacy input descriptions calling some optional.
- For the hybrid preference, Aurora PostgreSQL 18 with a **cluster** parameter group, TLS 1.3, and a compatible application driver/TLS library offering the hybrid groups (for example, OpenSSL 3.5+). Check actual engine availability in the target Region/partition; generic TLS availability does not establish hybrid engine availability. Do not upgrade engines implicitly.
- Use CA and hostname verification (`sslmode=verify-full`) with the current RDS CA bundle. Inventory direct writer and every reader client; connection-pool/runtime behavior and TLS proxies can change negotiation.

### Before: existing caller, before the major-release default change

This complete caller uses an already-selected PostgreSQL 18 family. The old module did not configure any parameters. Keep the same family/name/description on migration; this example is not an upgrade from PostgreSQL 17.

```hcl
module "parameters" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/rds/cluster_parameter_group"

  description = "Application Aurora cluster parameters"
  family      = "aurora-postgresql18"
  name        = "application-parameters"
  tags        = { Team = "platform" }
}
```

### After: hybrid preference with an additional dynamic parameter

Use the implementation's reviewed major release ref when pinning the module source. The exact family injects `ssl_groups = "X25519MLKEM768:SecP256r1MLKEM768:X25519:prime256v1:secp384r1"` with `apply_method = "immediate"`. Classical fallback remains available; this is not PQ-only enforcement or a certificate/signature change.

```hcl
module "parameters" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/rds/cluster_parameter_group"

  description = "Application Aurora cluster parameters"
  family      = "aurora-postgresql18"
  name        = "application-parameters"
  tags        = { Team = "platform" }
  parameters = {
    log_statement = { value = "ddl", apply_method = "immediate" }
  }
}
```

Associate `module.parameters.name` with `aws_rds_cluster.db_cluster_parameter_group_name`. The [real caller fixture](../cluster_parameter_group/tests/fixtures/associations/main.tf) composes both group modules and native `aws_rds_cluster` / `aws_rds_cluster_instance` resources without changing caller-selected engine/version. Aurora's hybrid setting belongs only to the cluster group: an Aurora instance DB group receives no automatic `ssl_groups`.

### Explicit deferral or rollback

Pin the classical value before adopting the major release to defer the behavior change, or apply this complete caller to roll back. Keep any additional existing parameters unchanged when rolling back; the example preserves `log_statement` from above.

```hcl
module "parameters" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/rds/cluster_parameter_group"

  description = "Application Aurora cluster parameters"
  family      = "aurora-postgresql18"
  name        = "application-parameters"
  tags        = { Team = "platform" }
  parameters = {
    ssl_groups    = { value = "prime256v1:X25519", apply_method = "immediate" }
    log_statement = { value = "ddl", apply_method = "immediate" }
  }
}
```

### Notes and migration behavior

- `ssl_groups` is dynamic for these PostgreSQL 18 families: compatible changes update the parameter group in place and affect **new sessions**. Drain/reconnect canaries and connection pools under application-owner control; do not promise existing-session renegotiation or outage-free changes.
- Changing group family/name/description can replace the group. Attaching a different group and static parameters can require reboot/maintenance. For a static parameter, set `apply_method = "pending-reboot"`; the engine, not this module, determines which parameters are static. For example, `shared_preload_libraries = { value = "pg_stat_statements", apply_method = "pending-reboot" }` must be reviewed for the selected engine and extension prerequisites before use.
- Names must be non-empty and trimmed; entries/values cannot be null. Empty string values are legal where the engine accepts them. Omitted or null `apply_method` becomes `immediate`; the other accepted method is `pending-reboot`. Invalid parameter names/values for an engine are still rejected by AWS, not an invented PQ allowlist.
- `parameters = null` selects the empty-map **input** default, as does omission or `{}`. None disables the family-scoped default. Caller entries merge by parameter name and take precedence, including a classical `ssl_groups` override. Removing a caller entry resets it through the provider unless a module family default remains for that name; removing an `ssl_groups` override on the supported family restores the hybrid preference.
- Only exact DB family `postgres18` and exact cluster family `aurora-postgresql18` are defaulted in their respective modules. PostgreSQL 17, Aurora instance groups, MySQL/MariaDB, and unreviewed future families get no injection. Other arbitrary engine parameters remain expressible. Eligible MySQL/MariaDB support depends on exact engine/client versions, not a generic PQ toggle.
- `family`, `name` and effective `parameters` outputs describe configuration. Existing `id` and `arn` remain singleton lists. Caller tags override the default `Name` tag. No engine, storage-encryption, signing, authentication, or unrelated lifecycle default is changed.
- RDS Proxy does not support hybrid groups ([tracked limitation #569](https://github.com/zachreborn/terraform-modules/issues/569)); direct SQL and AWS API management transport are separate boundaries. The legacy cluster module's pre-existing validation defects are [tracked separately #571](https://github.com/zachreborn/terraform-modules/issues/571), not repaired here.

### Evidence and verification

Consult the official [RDS PostgreSQL TLS guide](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/PostgreSQL.Concepts.General.SSL.html), [Aurora PostgreSQL security guide](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/AuroraPostgreSQL.Security.html), and released AWS provider [cluster parameter schema](https://github.com/hashicorp/terraform-provider-aws/blob/v6.0.0/internal/service/rds/cluster_parameter_group.go) / [DB parameter schema](https://github.com/hashicorp/terraform-provider-aws/blob/v6.0.0/internal/service/rds/parameter_group.go). Provider update implementations reset removed parameters; no new provider feature is assumed.

The [central readiness inventory and approval-gated canary procedure](../../../../docs/post-quantum-readiness.md) covers regional/engine/driver preflight, disposable-resource cost/teardown ownership, and rollback. On direct writer and every reader, verify selected groups using actual client handshake traces, classical fallback separately, and CA/hostname failure behavior. `pg_stat_ssl`, TLS-version and cipher logs alone do **not** prove ML-KEM. Native mocked tests verify configuration and association only; no live AWS resources or cloud negotiation were used.

<!-- terraform-docs output will be input automatically below-->
<!-- terraform-docs markdown table --output-file README.md --output-mode inject .-->
<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_rds_cluster_parameter_group.group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/rds_cluster_parameter_group) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_description"></a> [description](#input\_description) | (Optional) The description of the DB parameter group. Defaults to 'Managed by Terraform'. | `string` | n/a | yes |
| <a name="input_family"></a> [family](#input\_family) | (Required) The family of the DB parameter group. | `string` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | (Optional, Forces new resource) The name of the DB parameter group. If omitted, Terraform will assign a random, unique name. | `string` | n/a | yes |
| <a name="input_parameters"></a> [parameters](#input\_parameters) | Parameter name to configured value/apply method. Arbitrary valid engine parameters remain expressible; caller entries override family-scoped defaults. Null selects the empty-map default. | <pre>map(object({<br/>    value        = string<br/>    apply_method = optional(string, "immediate")<br/>  }))</pre> | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A mapping of tags to assign to the resource. | `map(any)` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | The ARN of the db parameter group. |
| <a name="output_family"></a> [family](#output\_family) | The configured parameter group family. |
| <a name="output_id"></a> [id](#output\_id) | The db parameter group name. |
| <a name="output_name"></a> [name](#output\_name) | The parameter group name for caller association. |
| <a name="output_parameters"></a> [parameters](#output\_parameters) | Effective configured parameters by name, not evidence of negotiated key exchange. |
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

- [Zachary Hill](https://github.com/zachreborn)
- [Jake Jones](https://github.com/jakeasaurus)
- [Brad Engberg](https://github.com/bradms98)

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- MARKDOWN LINKS & IMAGES -->
<!-- https://www.markdownguide.org/basic-syntax/#reference-style-links -->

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
[product-screenshot]: /images/screenshot.webp
[Terraform.io]: https://img.shields.io/badge/Terraform-7B42BC?style=for-the-badge&logo=terraform
[Terraform-url]: https://terraform.io
