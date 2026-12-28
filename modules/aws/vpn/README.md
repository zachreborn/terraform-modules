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

<h3 align="center">VPN Module</h3>
  <p align="center">
    This module creates a VPN tunnel to another endpoint utilizing best practices for security and encryption.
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

### Transit Gateway Attachment

```
module "hq_meraki_comcast" {
    source                            = "github.com/zachreborn/terraform-modules//modules/aws/vpn"

    enable_transit_gateway_attachment = true
    transit_gateway_id                = module.transit_gateway.id
    customer_gw_name                  = ["hq_meraki_comcast"]
    ip_address                        = ["8.8.8.8"]
    name                              = "hq_meraki_comcast"
    vpc_id                            = module.sdwan_vpc.vpc_id
}
```

### VPN Gateway Attachment

```
module "hq_meraki_comcast" {
    source                            = "github.com/zachreborn/terraform-modules//modules/aws/vpn"

    enable_transit_gateway_attachment = false
    customer_gw_name                  = ["hq_meraki_comcast"]
    ip_address                        = ["8.8.8.8"]
    name                              = "hq_meraki_comcast"
    vpc_id                            = module.sdwan_vpc.vpc_id
}
```

_For more examples, please refer to the [Documentation](https://github.com/zachreborn/terraform-modules)_

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- terraform-docs output will be input automatically below-->
<!-- terraform-docs markdown table --output-file README.md --output-mode inject .-->
## Classical cryptography and migration (major release)

This module manages AWS Site-to-Site VPN customer gateways and connections and an optional Virtual Private Gateway. See the [repository readiness inventory and operator verification procedure](../../../docs/post-quantum-readiness.md). Evidence checked 2026-12-19.

### Prerequisites and protection boundary

- Provision the VPC/TGW (legacy module) or Cloud WAN core network (attachment module), routes, customer gateway device and its matching crypto proposals first. Example IDs and TEST-NET addresses below are placeholders to replace with approved existing resources.
- Defaults remain classical: IKEv2, AES256/AES256-GCM-16, SHA2-256/384/512, classical DH groups 14–24, and startup action `add` on **both tunnels and both phases**. AES-256 does not make classical key establishment post-quantum. PSKs/certificate authentication and management API TLS are separate boundaries.
- [AWS supports RFC 9370 additional key-exchange rounds](https://docs.aws.amazon.com/vpn/latest/s2svpn/tunnel-configure.html), but the [released AWS 6.75.0 provider schema](https://github.com/hashicorp/terraform-provider-aws/blob/v6.75.0/internal/service/ec2/vpnsite_connection.go) cannot configure them; [upstream #51497](https://github.com/hashicorp/terraform-provider-aws/issues/51497) remains the blocker. There is no provider floor that enables this missing interface. No additional-round input or CLI workaround is provided.
- ML-KEM method IDs 35/36/37 belong to additional rounds, **not** ordinary DH lists. All seven list inputs now reject empty/null lists and unsupported/null members. Supported classical legacy overrides remain legal, including phase 2 DH group 5; phase 1 group 5 is invalid.
- The future separately reviewed target is IKEv2 plus optional ML-KEM-768 method 36 in an additional round for each phase of each tunnel. Required rounds need a distinct device migration. Service launch coverage is commercial and US GovCloud; China coverage is unverified. Confirm actual partition, region, peer RFC 9370 support and service availability before future deployment.
- Offline tests and configuration outputs are **not negotiation evidence**. PQ negotiation remains blocked. For an approved ordinary-IKE canary, the network owner must preapprove costs, region/device versions, maintenance and teardown/rollback ownership; check tunnel health, routes, traffic and peer proposals on both tunnels/phases, capture redacted evidence, and retain a working redundant path. Do not supply live credentials or PSKs to tests.

### Disruptive VGW passthrough correction

Previously the VGW branch silently ignored all shared crypto inputs, leaving AWS service defaults in effect. This release now applies those inputs to both VGW tunnels/phases, just as the TGW branch already did. An unchanged caller may therefore remove IKEv1/AES128/SHA1 proposals and reject older devices. Tunnel-option updates can rekey/disrupt **each tunnel for minutes**; resource addresses/count identities are preserved, but outage-free migration is not promised. Review the existing service/peer settings and saved plan first, configure the peer compatibly, coordinate redundant tunnels and schedule maintenance. Changes to gateway IDs/routing flags have their own replacement implications; do not combine them with this rollout.

### Before / explicit classical compatibility profile

This full caller illustrates the old broad service-compatible profile; the old VGW implementation ignored even these explicit proposal values. Record the **actual** current AWS/peer values before upgrade.

```hcl
module "branch_vpn" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/vpn"

  name             = "branch"
  vpc_id           = "vpc-0123456789abcdef0"
  customer_gw_name = ["office"]
  ip_address       = ["192.0.2.10"]
  enable_transit_gateway_attachment = false
  tunnel_ike_versions = ["ikev1", "ikev2"]
  tunnel_phase1_dh_group_numbers = ["2", "14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"]
  tunnel_phase2_dh_group_numbers = ["2", "5", "14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"]
  tunnel_phase1_encryption_algorithms = ["AES128", "AES256", "AES128-GCM-16", "AES256-GCM-16"]
  tunnel_phase2_encryption_algorithms = ["AES128", "AES256", "AES128-GCM-16", "AES256-GCM-16"]
  tunnel_phase1_integrity_algorithms = ["SHA1", "SHA2-256", "SHA2-384", "SHA2-512"]
  tunnel_phase2_integrity_algorithms = ["SHA1", "SHA2-256", "SHA2-384", "SHA2-512"]
  tunnel_startup_action = "add"
}
```

### After / retained module classical defaults

```hcl
module "branch_vpn" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/vpn"

  name             = "branch"
  vpc_id           = "vpc-0123456789abcdef0"
  customer_gw_name = ["office"]
  ip_address       = ["192.0.2.10"]
  enable_transit_gateway_attachment = false
}
```

### Rollback or defer / explicitly preserve peer-compatible proposals

Keep the upgraded module and explicitly pin **all seven** proposal lists to the recorded peer-compatible values (the broad example below is not a security recommendation). Coordinate the peer rollback and monitor both tunnel negotiations/routes; reverting proposals can cause another minutes-long rekey/disruption. `add` keeps initiation at the customer gateway. Do not put PSKs in source or logs.

```hcl
module "branch_vpn" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/vpn"

  name             = "branch"
  vpc_id           = "vpc-0123456789abcdef0"
  customer_gw_name = ["office"]
  ip_address       = ["192.0.2.10"]
  enable_transit_gateway_attachment = false
  tunnel_ike_versions = ["ikev1", "ikev2"]
  tunnel_phase1_dh_group_numbers = ["2", "14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"]
  tunnel_phase2_dh_group_numbers = ["2", "5", "14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24"]
  tunnel_phase1_encryption_algorithms = ["AES128", "AES256", "AES128-GCM-16", "AES256-GCM-16"]
  tunnel_phase2_encryption_algorithms = ["AES128", "AES256", "AES128-GCM-16", "AES256-GCM-16"]
  tunnel_phase1_integrity_algorithms = ["SHA1", "SHA2-256", "SHA2-384", "SHA2-512"]
  tunnel_phase2_integrity_algorithms = ["SHA1", "SHA2-256", "SHA2-384", "SHA2-512"]
  tunnel_startup_action = "add"
}
```

### Outputs and floor compatibility

`tunnel_options` is a list in `ip_address` order with exactly the effective shared IKE, phase 1/2 DH/encryption/integrity and startup values. Every proposal field is a deterministically sorted **string list**, including numeric provider DH sets converted to strings. Sorting is not a service negotiation-order guarantee; the output excludes PSKs and customer-gateway configuration. Existing gateway ID/type outputs remain lists. AWS provider >=6.0.0 and tool >=1.0.0 are retained.

Authoritative references: [AWS tunnel options](https://docs.aws.amazon.com/vpn/latest/s2svpn/tunnel-configure.html), [AWS data protection](https://docs.aws.amazon.com/vpn/latest/s2svpn/data-protection.html), [provider resource documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpn_connection). Management TLS readiness is separate: see [provider runtime follow-up #572](https://github.com/zachreborn/terraform-modules/issues/572).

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

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_customer_gateway.customer_gateway](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/customer_gateway) | resource |
| [aws_vpn_connection.vpn_connection_transit_gateway_attachment](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpn_connection) | resource |
| [aws_vpn_connection.vpn_connection_vpn_gateway_attachment](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpn_connection) | resource |
| [aws_vpn_gateway.vpn_gateway](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpn_gateway) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_amazon_side_asn"></a> [amazon\_side\_asn](#input\_amazon\_side\_asn) | (Optional) The Autonomous System Number (ASN) for the Amazon side of the gateway. If you don't specify an ASN, the virtual private gateway is created with the default ASN. | `number` | `null` | no |
| <a name="input_availability_zone"></a> [availability\_zone](#input\_availability\_zone) | (Optional) The Availability Zone for the virtual private gateway. | `string` | `null` | no |
| <a name="input_bgp_asn"></a> [bgp\_asn](#input\_bgp\_asn) | (Required) The gateway's Border Gateway Protocol (BGP) Autonomous System Number (ASN). | `number` | `65000` | no |
| <a name="input_certificate_arn"></a> [certificate\_arn](#input\_certificate\_arn) | (Optional) The Amazon Resource Name (ARN) for the customer gateway certificate. | `string` | `null` | no |
| <a name="input_customer_gw_name"></a> [customer\_gw\_name](#input\_customer\_gw\_name) | (Required) List of names to use for the customer gateways | `list(any)` | n/a | yes |
| <a name="input_enable_transit_gateway_attachment"></a> [enable\_transit\_gateway\_attachment](#input\_enable\_transit\_gateway\_attachment) | (Required) A boolean flag to enable/disable the use of a transit gateway attachment rather than VPN gateway attachment. Defaults false. | `bool` | `false` | no |
| <a name="input_ip_address"></a> [ip\_address](#input\_ip\_address) | (Required) The IPv4 address for the customer gateway device's outside interface. | `list(string)` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | (Required) Name to be used on all the resources as identifier | `string` | n/a | yes |
| <a name="input_static_routes_only"></a> [static\_routes\_only](#input\_static\_routes\_only) | (Optional, Default true) Whether the VPN connection uses static routes exclusively. Static routes must be used for devices that don't support BGP. | `bool` | `true` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A map of tags to assign to the resource. If configured with a provider default\_tags configuration block present, tags with matching keys will overwrite those defined at the provider-level. | `map(any)` | <pre>{<br/>  "terraform": "true"<br/>}</pre> | no |
| <a name="input_transit_gateway_id"></a> [transit\_gateway\_id](#input\_transit\_gateway\_id) | (Optional) The ID of the EC2 Transit Gateway. | `string` | `null` | no |
| <a name="input_tunnel_ike_versions"></a> [tunnel\_ike\_versions](#input\_tunnel\_ike\_versions) | (Optional) The IKE versions that are permitted for both VPN tunnels. Valid values are ikev1 \| ikev2. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds. | `list(string)` | <pre>[<br/>  "ikev2"<br/>]</pre> | no |
| <a name="input_tunnel_phase1_dh_group_numbers"></a> [tunnel\_phase1\_dh\_group\_numbers](#input\_tunnel\_phase1\_dh\_group\_numbers) | (Optional) List of one or more Diffie-Hellman group numbers that are permitted for both VPN tunnels for phase 1 IKE negotiations. Valid values are 2 \| 14 \| 15 \| 16 \| 17 \| 18 \| 19 \| 20 \| 21 \| 22 \| 23 \| 24. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds. | `list(string)` | <pre>[<br/>  "14",<br/>  "15",<br/>  "16",<br/>  "17",<br/>  "18",<br/>  "19",<br/>  "20",<br/>  "21",<br/>  "22",<br/>  "23",<br/>  "24"<br/>]</pre> | no |
| <a name="input_tunnel_phase1_encryption_algorithms"></a> [tunnel\_phase1\_encryption\_algorithms](#input\_tunnel\_phase1\_encryption\_algorithms) | (Optional) List of one or more encryption algorithms that are permitted for both VPN tunnels for phase 1 IKE negotiations. Valid values are AES128 \| AES256 \| AES128-GCM-16 \| AES256-GCM-16. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds. | `list(string)` | <pre>[<br/>  "AES256",<br/>  "AES256-GCM-16"<br/>]</pre> | no |
| <a name="input_tunnel_phase1_integrity_algorithms"></a> [tunnel\_phase1\_integrity\_algorithms](#input\_tunnel\_phase1\_integrity\_algorithms) | (Optional) One or more integrity algorithms that are permitted for both VPN tunnels for phase 1 IKE negotiations. Valid values are SHA1 \| SHA2-256 \| SHA2-384 \| SHA2-512. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds. | `list(string)` | <pre>[<br/>  "SHA2-256",<br/>  "SHA2-384",<br/>  "SHA2-512"<br/>]</pre> | no |
| <a name="input_tunnel_phase2_dh_group_numbers"></a> [tunnel\_phase2\_dh\_group\_numbers](#input\_tunnel\_phase2\_dh\_group\_numbers) | (Optional) List of one or more Diffie-Hellman group numbers that are permitted for both VPN tunnels for phase 2 IKE negotiations. Valid values are 2 \| 5 \| 14 \| 15 \| 16 \| 17 \| 18 \| 19 \| 20 \| 21 \| 22 \| 23 \| 24. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds. | `list(string)` | <pre>[<br/>  "14",<br/>  "15",<br/>  "16",<br/>  "17",<br/>  "18",<br/>  "19",<br/>  "20",<br/>  "21",<br/>  "22",<br/>  "23",<br/>  "24"<br/>]</pre> | no |
| <a name="input_tunnel_phase2_encryption_algorithms"></a> [tunnel\_phase2\_encryption\_algorithms](#input\_tunnel\_phase2\_encryption\_algorithms) | (Optional) List of one or more encryption algorithms that are permitted for both VPN tunnels for phase 2 IKE negotiations. Valid values are AES128 \| AES256 \| AES128-GCM-16 \| AES256-GCM-16. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds. | `list(string)` | <pre>[<br/>  "AES256",<br/>  "AES256-GCM-16"<br/>]</pre> | no |
| <a name="input_tunnel_phase2_integrity_algorithms"></a> [tunnel\_phase2\_integrity\_algorithms](#input\_tunnel\_phase2\_integrity\_algorithms) | (Optional) List of one or more integrity algorithms that are permitted for both VPN tunnels for phase 2 IKE negotiations. Valid values are SHA1 \| SHA2-256 \| SHA2-384 \| SHA2-512. Non-empty classical proposals shared by both tunnels; does not configure post-quantum additional rounds. | `list(string)` | <pre>[<br/>  "SHA2-256",<br/>  "SHA2-384",<br/>  "SHA2-512"<br/>]</pre> | no |
| <a name="input_tunnel_startup_action"></a> [tunnel\_startup\_action](#input\_tunnel\_startup\_action) | (Optional, Default add) The action to take when the establishing the tunnel for the first VPN connection. By default, your customer gateway device must initiate the IKE negotiation and bring up the tunnel. Specify start for AWS to initiate the IKE negotiation. Valid values are add \| start. | `string` | `"add"` | no |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | (Required) The VPC ID to create in. | `string` | n/a | yes |
| <a name="input_vpn_type"></a> [vpn\_type](#input\_vpn\_type) | (Required) The type of customer gateway. The only type AWS supports at this time is ipsec.1 | `string` | `"ipsec.1"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_customer_gateway_id"></a> [customer\_gateway\_id](#output\_customer\_gateway\_id) | n/a |
| <a name="output_customer_gateway_type"></a> [customer\_gateway\_type](#output\_customer\_gateway\_type) | n/a |
| <a name="output_tunnel_options"></a> [tunnel\_options](#output\_tunnel\_options) | Effective shared classical tunnel options per connection in ip\_address order. Sorted string lists normalize provider sets, not negotiated proposal order; excludes PSKs and customer gateway configuration. |
| <a name="output_vpn_gateway_id"></a> [vpn\_gateway\_id](#output\_vpn\_gateway\_id) | n/a |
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
