<!-- Blank module readme template: Do a search and replace with your text editor for the following: `module_name`, `module_description` -->
<!-- Improved compatibility of back to top link: See: https://github.com/othneildrew/Best-README-Template/pull/73 -->
<a name="readme-top"></a>

<!-- PROJECT SHIELDS -->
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
    <img src="/images/terraform_modules_logo.webp" alt="Logo" width="300" height="300">
  </a>

<h3 align="center">AWS Direct Connect Connection Module</h3>
  <p align="center">
    A Terraform module for creating and managing AWS Direct Connect connections with optional MACsec encryption.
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

## Usage

This module manages one dedicated `aws_dx_connection.this`. Private connectivity is not itself encryption. MACsec uses symmetric AES-256 link protection, **not ML-KEM negotiation or end-to-end encryption**. See the [post-quantum readiness inventory and operator canary procedure](../../../../docs/post-quantum-readiness.md).

## Prerequisites

- AWS provider `>= 6.0.0`; Terraform language `>= 1.2.0` for resource preconditions (OpenTofu supported). Tests use a separate mock-capable OpenTofu runner.
- An approved dedicated connection/carrier order, correct location code (not AWS Region), supported point of presence, cross-connect and MACsec-capable customer router. Verify actual regional/partition and location hardware availability; the module cannot discover it.
- MACsec supports **10/100/400 Gbps** dedicated ports at selected locations. Enable SCI; 100/400 Gbps require XPN (`GCM-AES-XPN-256`); 10 Gbps also supports `GCM-AES-256`. Hosted connections do not support MACsec: arrange a capable dedicated circuit with the network owner, or separately review an encrypted overlay instead. No connection-type override exists here.
- A separately approved key-generation/distribution/rotation process, peer configuration, redundant path, maintenance/cutover owner, cost approval and teardown owner. No key bytes or key-association resources are accepted by this module.

### Before: preserve the existing provisioning defaults

```hcl
module "dx_connection" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/direct_connect/connection"

  connection_name = "approved-dedicated-circuit"
  location        = "EqDC2"
  bandwidth       = "10Gbps"
  request_macsec  = false
  encryption_mode = null

  tags = {
    Team        = "network"
    Environment = "production"
  }
}
```

Existing callers retain these defaults; this release does not silently upgrade a circuit. Pinning these explicit values defers the migration. For an already managed circuit, preserve its actual request-time flag: changing `request_macsec` is **ForceNew**, not an in-place capability upgrade. Bandwidth, location, name and provider changes can also require replacement; review the plan.

### Stage 1: separately approved parallel capable circuit

```hcl
module "dx_connection" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/direct_connect/connection"

  connection_name = "approved-dedicated-circuit"
  location        = "EqDC2"
  bandwidth       = "10Gbps"
  request_macsec  = true
  encryption_mode = null

  tags = {
    Team        = "network"
    Environment = "production"
  }
}
```

Use Stage 1 under a **new module address** for a parallel circuit if the existing circuit is not capable; do not overwrite the old module block or request automatic replacement. The provider can submit a connection order, but AWS/carrier physical provisioning and activation are separate steps. Wait for **Available** and verify `macsec_capable` before progressing.

The provider's initial create sends the capability request but **does not apply `encryption_mode`**. Even setting `must_encrypt` in the first apply does not prove enforcement. Automatic one-apply fail-closed provisioning remains blocked under [follow-up #573](https://github.com/zachreborn/terraform-modules/issues/573). These examples intentionally separate provisioning from a later update.

1. Through a **separately verified TLS 1.3 hybrid-protected management session**, generate/provision/associate the CKN/CAK using the approved secret-handling process. Confirm actual client/provider binary and management-session KEX rather than assuming installed Go/library versions prove it; the [provider transport limitation is tracked in #572](https://github.com/zachreborn/terraform-modules/issues/572). Never put key material into HCL, state fixtures, logs or screenshots.
2. Configure the matching key and MACsec settings on the peer; confirm SCI and required XPN. Verify available/capable hardware, routing, redundancy and ownership before scheduling the update.
3. Apply the following to the **same already provisioned capable circuit**, preserving its request-time flag. For a capable imported circuit whose request flag is false, keep `request_macsec = false`; encryption mode does not require this flag to become true.

### After: update the provisioned, keyed and peer-ready circuit

```hcl
module "dx_connection" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/direct_connect/connection"

  connection_name = "approved-dedicated-circuit"
  location        = "EqDC2"
  bandwidth       = "10Gbps"
  request_macsec  = true
  encryption_mode = "must_encrypt"

  tags = {
    Team        = "network"
    Environment = "production"
  }
}
```

This is an update, not an initial-create enforcement promise. `must_encrypt` fails closed: MACsec failure stops traffic. `should_encrypt` is only an explicit temporary compromise that permits **cleartext fallback**; `no_encrypt` disables protection.

### Approval-gated verification and rollback

No live resources, credentials or negotiation are used in offline tests. An operator must approve the region/location, circuit and peer versions, recurring port/carrier/cross-connect costs (MACsec itself has no extra AWS fee), maintenance window and cleanup owner. On a disposable or explicitly approved circuit, record redacted evidence of Available/capable hardware, the later mode update, **Encryption Up**, encrypted traffic/counters and a controlled peer failure proving fail-closed behavior. Verify routing and redundant-path behavior. Mode/capability/status outputs describe AWS-reported configuration/status only; none proves end-to-end confidentiality or ML-KEM.

Rollback/cutover requires network-owner approval and may interrupt traffic. Prefer moving traffic to the separately approved redundant path before changing protection. Preserve circuit address and request flag; never automatically remove a lifecycle guard. If the owner explicitly approves cleartext fallback as a temporary availability exception, update the same block as follows:

### Explicit temporary rollback: cleartext fallback permitted

```hcl
module "dx_connection" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/direct_connect/connection"

  connection_name = "approved-dedicated-circuit"
  location        = "EqDC2"
  bandwidth       = "10Gbps"
  request_macsec  = true
  encryption_mode = "should_encrypt"

  tags = {
    Team        = "network"
    Environment = "production"
  }
}
```

To return an existing legacy caller to its original configuration, use the complete Before block, but retain that circuit's actual request-time flag; do not flip it to roll back encryption. Null in the older module leaves the service's Optional+Computed mode unmanaged and is **not** a command to restore a particular mode. Newer-module null is rejected. Confirm the actual mode and traffic after every rollback; do not promise outage-free rollback. Monitor drift: removing the last CKN can change `must_encrypt` to `should_encrypt`. Reconcile keys and restore fail-closed mode only after peer readiness is verified. Keep key material out of all evidence.

## Notes / Design Decisions

- `skip_destroy = true` skips AWS deletion while removing the resource from management; it does **not** block replacement plans like `prevent_destroy`.
- Defaults remain `request_macsec = false`, `encryption_mode = null` as an explicit **provisioning exception**, not a secure steady-state recommendation. Imported capable circuits can set `must_encrypt` without changing request-time intent.
- `aws_dx_connection.this` and all existing metadata output shapes remain unchanged. The service-reported mode is not necessarily the nullable configured input; `should_encrypt` is not proof of encrypted packets.
- [AWS MACsec requirements](https://docs.aws.amazon.com/directconnect/latest/UserGuide/MACsec.html) are authoritative for 10/100/400 Gbps support. The [staged setup guide](https://docs.aws.amazon.com/directconnect/latest/UserGuide/direct-connect-mac-sec-getting-started.html) explains keys, peers and last-key drift (its introductory speed summary is narrower).
- Provider source at [minimum AWS 6.0.0](https://github.com/hashicorp/terraform-provider-aws/blob/v6.0.0/internal/service/directconnect/connection.go) and [current AWS 6.75.0](https://github.com/hashicorp/terraform-provider-aws/blob/v6.75.0/internal/service/directconnect/connection.go), reviewed 2026-12-19, confirms ForceNew request semantics, Optional+Computed mode, create/update separation and skip-destroy behavior. [MACsec attributes shipped in 4.48.0](https://github.com/hashicorp/terraform-provider-aws/pull/26274), before the unchanged AWS 6.0.0 floor; no invented creation feature or key resource is added.

<!-- terraform-docs output will be input automatically below-->
<!-- terraform-docs markdown table --output-file README.md --output-mode inject .-->
<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.2.0 |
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
| [aws_dx_connection.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/dx_connection) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_bandwidth"></a> [bandwidth](#input\_bandwidth) | (Required) Dedicated connection bandwidth: 1Gbps, 10Gbps, 100Gbps, or 400Gbps. Requesting MACsec requires 10Gbps, 100Gbps, or 400Gbps and capable hardware/location. This resource does not manage hosted connections. | `string` | n/a | yes |
| <a name="input_connection_name"></a> [connection\_name](#input\_connection\_name) | (Required) The name of the connection. | `string` | n/a | yes |
| <a name="input_encryption_mode"></a> [encryption\_mode](#input\_encryption\_mode) | (Optional) MACsec mode: must\_encrypt fails closed, should\_encrypt permits cleartext fallback, no\_encrypt disables encryption. Null leaves the service-reported mode unmanaged. The provider applies mode on update, not initial create; stage keys and peer readiness first. Imported capable circuits need not set request\_macsec. | `string` | `null` | no |
| <a name="input_location"></a> [location](#input\_location) | (Required) The AWS Direct Connect location where the connection is located. See DescribeLocations for the list of AWS Direct Connect locations. Use locationCode. | `string` | n/a | yes |
| <a name="input_provider_name"></a> [provider\_name](#input\_provider\_name) | (Optional) The name of the service provider associated with the connection. | `string` | `null` | no |
| <a name="input_request_macsec"></a> [request\_macsec](#input\_request\_macsec) | (Optional) Request MACsec-capable dedicated hardware at creation. Changing this ForceNew flag can replace the circuit; it does not enforce encryption. Defaults to false for provisioning compatibility. | `bool` | `false` | no |
| <a name="input_skip_destroy"></a> [skip\_destroy](#input\_skip\_destroy) | (Optional) Skip AWS deletion when removing the connection from management. Defaults to true. This is not a prevent\_destroy replacement guard. | `bool` | `true` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A map of tags to assign to the connection. | `map(any)` | <pre>{<br/>  "created_by": "terraform",<br/>  "terraform": "true"<br/>}</pre> | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | The ARN of the Direct Connect connection. |
| <a name="output_aws_device"></a> [aws\_device](#output\_aws\_device) | The Direct Connect endpoint on which the physical connection terminates. |
| <a name="output_bandwidth"></a> [bandwidth](#output\_bandwidth) | The bandwidth of the Direct Connect connection. |
| <a name="output_encryption_mode"></a> [encryption\_mode](#output\_encryption\_mode) | The service-reported MACsec encryption mode; not proof of encrypted traffic, end-to-end confidentiality, or ML-KEM negotiation. |
| <a name="output_has_logical_redundancy"></a> [has\_logical\_redundancy](#output\_has\_logical\_redundancy) | Indicates whether the connection has logical redundancy. |
| <a name="output_id"></a> [id](#output\_id) | The ID of the Direct Connect connection. |
| <a name="output_jumbo_frame_capable"></a> [jumbo\_frame\_capable](#output\_jumbo\_frame\_capable) | Boolean value indicating whether jumbo frames (9000 MTU) are supported. |
| <a name="output_location"></a> [location](#output\_location) | The location of the Direct Connect connection. |
| <a name="output_macsec_capable"></a> [macsec\_capable](#output\_macsec\_capable) | Boolean value indicating whether the connection supports MACsec. |
| <a name="output_name"></a> [name](#output\_name) | The name of the Direct Connect connection. |
| <a name="output_owner_account_id"></a> [owner\_account\_id](#output\_owner\_account\_id) | The ID of the AWS account that owns the connection. |
| <a name="output_partner_name"></a> [partner\_name](#output\_partner\_name) | The name of the AWS Direct Connect service provider associated with the connection. |
| <a name="output_port_encryption_status"></a> [port\_encryption\_status](#output\_port\_encryption\_status) | The MACsec port link status of the connection. |
| <a name="output_provider_name"></a> [provider\_name](#output\_provider\_name) | The name of the service provider associated with the connection. |
| <a name="output_tags_all"></a> [tags\_all](#output\_tags\_all) | A map of tags assigned to the resource, including those inherited from the provider default\_tags configuration block. |
| <a name="output_vlan_id"></a> [vlan\_id](#output\_vlan\_id) | The VLAN ID of the connection. |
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
[product-screenshot]: /images/screenshot.webp
[Terraform.io]: https://img.shields.io/badge/Terraform-7B42BC?style=for-the-badge&logo=terraform
[Terraform-url]: https://terraform.io
