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

<h3 align="center">Transfer Family Module</h3>
  <p align="center">
    This module creates a new AWS Transfer Family server and associated resources.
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

## Production hybrid SFTP migration (major release)

### Prerequisites and boundaries

Supply a stable server `name`, caller-approved SSH public keys (never private keys), and suitable IAM permissions for the module's existing KMS, IAM, CloudWatch and S3 children. The examples require `partner.pub` in the caller directory and retain the same user key and module/resource addresses through migration. Pin the source to your reviewed release. Terraform language compatibility >= 1.3.0 is required by existing optional user attributes; AWS >= 6.0.0 remains the approved policy floor. Production 2025-03 policies were added in [provider 5.95.0](https://github.com/hashicorp/terraform-provider-aws/blob/v5.95.0/internal/service/transfer/server.go), before that floor. **Known pre-existing minimum-provider blocker:** the unchanged S3 child currently uses `blocked_encryption_types`, absent from AWS 6.0.0; exact-minimum validation fails until [#581](https://github.com/zachreborn/terraform-modules/issues/581) is resolved. Current AWS 6.75.0 validates; this does not justify silently inflating the approved floor.

`TransferSecurityPolicy-2025-03` now prefers production hybrid ML-KEM SSH key exchange for SFTP, with classical fallback. `TransferSecurityPolicy-FIPS-2025-03` is an explicit supported alternative. Existing supported legacy policies remain available for rollback. Experimental 2023-04 policies are deprecated, not defaults. Null/empty/unknown names are rejected; `AS2Restricted-2025-07` is not added. See the [production PQ guide](https://docs.aws.amazon.com/transfer/latest/userguide/post-quantum-security-policies.html) and [policy sections](https://docs.aws.amazon.com/transfer/latest/userguide/security-policies.html).

Only the SFTP SSH key exchange is affected. FTPS, FTP, AS2 and classical SSH host/user authentication are not made PQ by selecting this policy. FTPS needs an ACM certificate and a supported external identity provider; FTP requires VPC deployment without public address allocations. Mixed SFTP/FTPS likewise needs external authentication. AS2 requires VPC/S3 and `as2_transports = ["HTTP"]`; null transports remain allowed generally, but a supplied list must contain exactly one HTTP entry. Confirm the [CreateServer prerequisites](https://docs.aws.amazon.com/transfer/latest/APIReference/API_CreateServer.html) for the actual protocol combination. No guessed protocol/region allowlist is enforced by the module.

The SFTP ML-KEM launch covers all Transfer Regions, including the separate China launch, while the guide still says “most”; establish actual policy availability with DescribeSecurityPolicy in the target region. A FIPS policy selection is distinct from a FIPS data endpoint, whose regional availability is narrower. `security_policy_name` and unordered `protocols` outputs describe configuration, not handshake negotiation/compliance. KMS symmetric encryption, key rotation, storage and host/user authentication defaults are unchanged.

### Before / explicit deferral

```hcl
module "partner_sftp" {
  source        = "github.com/zachreborn/terraform-modules//modules/aws/transfer_family"
  name          = "partner-sftp"
  protocols     = ["SFTP"]
  endpoint_type = "PUBLIC"
  security_policy_name = "TransferSecurityPolicy-2024-01"
  users = {
    partner = {
      username   = "partner"
      public_key = file("${path.module}/partner.pub")
    }
  }
  tags = { Team = "platform" }
}
```

### After / contextual production policy

```hcl
module "partner_sftp" {
  source        = "github.com/zachreborn/terraform-modules//modules/aws/transfer_family"
  name          = "partner-sftp"
  protocols     = ["SFTP"]
  endpoint_type = "PUBLIC"
  users = {
    partner = {
      username   = "partner"
      public_key = file("${path.module}/partner.pub")
    }
  }
  tags = { Team = "platform" }
}
```

### Rollback

UpdateServer changes policy in place; test new handshakes and client performance before broad adoption. Do not promise active-session continuity. Restore the previous policy using the same module/user identities and public key, without rotating SSH host/user keys or recreating storage:

```hcl
module "partner_sftp" {
  source        = "github.com/zachreborn/terraform-modules//modules/aws/transfer_family"
  name          = "partner-sftp"
  protocols     = ["SFTP"]
  endpoint_type = "PUBLIC"
  security_policy_name = "TransferSecurityPolicy-2024-01"
  users = {
    partner = {
      username   = "partner"
      public_key = file("${path.module}/partner.pub")
    }
  }
  tags = { Team = "platform" }
}
```

### Verification and design notes

Native tests exercise real child modules with deterministic provider-computed attributes, including distinct logging/user role and policy ARNs. To verify private child encryption/storage configuration that native HCL assertions cannot traverse, run this additional standard-library-only check from this module directory after initialization:

```sh
tofu test -filter=tests/wiring.tftest.hcl -json -verbose > /tmp/transfer-family-wiring.jsonl
python3 tests/verify_child_plan.py /tmp/transfer-family-wiring.jsonl
```

The check preserves `SYMMETRIC_DEFAULT`/`ENCRYPT_DECRYPT`, logging-key rotation, existing bucket SSE-KMS/bucket-key choices and real IAM attachment/policy relationships. It does not add test-only public outputs or replace child modules.

Use the approval-gated [central canary and rollback procedure](../../../docs/post-quantum-readiness.md). OpenSSH 9.9 is an AWS-documented example, not a universal binary guarantee: inspect `ssh -Q kex` and actual client offers. Confirm selected `mlkem768x25519-sha256`, `mlkem768nistp256-sha256` or `mlkem1024nistp384-sha384` in verbose SFTP output, then separately test classical fallback and unchanged host/user authentication. Record policy availability, region/client versions, redacted evidence, costs and teardown/rollback owner. Offline tests do not establish live negotiation. Provider/API management TLS is separate; see [the provider transport follow-up](https://github.com/zachreborn/terraform-modules/issues/572).


### Simple Example

The following example creates a new SFTP server using the default settings. Settings include: S3 backend storage, public access, built in users, and SFTP transfer protocol.

```
module "vendor_sftp" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/transfer_family"
  name   = "vendor-sftp"

  users = {
    "user1" = {
      username   = "user1"
      public_key = file("${path.module}/user1.pub")
    },
    "user2" = {
      username   = "user2"
      public_key = file("${path.module}/user2.pub")
    }
  }

  tags = {
    created_by = "<YOUR NAME>"
    role       = "vendor sftp"
  }
}
```

_For more examples, please refer to the [Documentation](https://github.com/zachreborn/terraform-modules)_

<p align="right">(<a href="#readme-top">back to top</a>)</p>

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

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_bucket"></a> [bucket](#module\_bucket) | ../s3/bucket | n/a |
| <a name="module_cloudwatch_log_group"></a> [cloudwatch\_log\_group](#module\_cloudwatch\_log\_group) | ../cloudwatch/log_group | n/a |
| <a name="module_kms_key"></a> [kms\_key](#module\_kms\_key) | ../kms | n/a |
| <a name="module_transfer_family_iam_role"></a> [transfer\_family\_iam\_role](#module\_transfer\_family\_iam\_role) | ../iam/role | n/a |
| <a name="module_transfer_family_iam_role_policy"></a> [transfer\_family\_iam\_role\_policy](#module\_transfer\_family\_iam\_role\_policy) | ../iam/policy | n/a |
| <a name="module_transfer_family_logging_iam_role"></a> [transfer\_family\_logging\_iam\_role](#module\_transfer\_family\_logging\_iam\_role) | ../iam/role | n/a |
| <a name="module_transfer_family_logging_iam_role_policy"></a> [transfer\_family\_logging\_iam\_role\_policy](#module\_transfer\_family\_logging\_iam\_role\_policy) | ../iam/policy | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_transfer_server.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/transfer_server) | resource |
| [aws_transfer_ssh_key.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/transfer_ssh_key) | resource |
| [aws_transfer_user.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/transfer_user) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_address_allocation_ids"></a> [address\_allocation\_ids](#input\_address\_allocation\_ids) | (Optional) A list of address allocation IDs that are required to attach an Elastic IP address to your server's endpoint. This can only be set when 'var.endpoint\_type' is set to 'VPC' | `list(string)` | `[]` | no |
| <a name="input_as2_transports"></a> [as2\_transports](#input\_as2\_transports) | (Optional) AS2 transport: null or exactly one HTTP entry. | `list(string)` | `null` | no |
| <a name="input_certificate"></a> [certificate](#input\_certificate) | (Optional) The ARN of the AWS Certificate Manager certificate to use with the server | `string` | `null` | no |
| <a name="input_directory_id"></a> [directory\_id](#input\_directory\_id) | (Optional) The ID of the AWS Directory Service directory that you want to associate with the server | `string` | `null` | no |
| <a name="input_endpoint_type"></a> [endpoint\_type](#input\_endpoint\_type) | (Optional) The type of endpoint that you want your server to use. Valid values are PUBLIC, VPC, and VPC\_ENDPOINT. Default value is PUBLIC. | `string` | `"PUBLIC"` | no |
| <a name="input_function"></a> [function](#input\_function) | (Optional) The ARN of the AWS Lambda function that is invoked for user authentication | `string` | `null` | no |
| <a name="input_host_key"></a> [host\_key](#input\_host\_key) | (Optional) The RSA, ECDSA, or ED25519 private key. This must be created ahead of time. | `string` | `null` | no |
| <a name="input_identity_provider_type"></a> [identity\_provider\_type](#input\_identity\_provider\_type) | (Optional) The mode of authentication enabled for this service. Valid values are SERVICE\_MANAGED or API\_GATEWAY | `string` | `"SERVICE_MANAGED"` | no |
| <a name="input_invocation_role"></a> [invocation\_role](#input\_invocation\_role) | (Optional) The ARN of the IAM role that controls your authentication with an identity provider\_type through API\_GATEWAY. | `string` | `null` | no |
| <a name="input_key_description"></a> [key\_description](#input\_key\_description) | (Optional) The description of the key as viewed in AWS console. | `string` | `"CloudWatch kms key used to encrypt transfer family logs"` | no |
| <a name="input_key_name_prefix"></a> [key\_name\_prefix](#input\_key\_name\_prefix) | (Optional) Creates a unique alias beginning with the specified prefix. The name must start with the word alias followed by a forward slash (alias/). | `string` | `"alias/transfer_family_logs_key_"` | no |
| <a name="input_lifecycle_rules"></a> [lifecycle\_rules](#input\_lifecycle\_rules) | (Optional) Configuration of object lifecycle management (LCM). Can have several rules as a list of maps where each map is the lifecycle rule configuration. | `any` | `null` | no |
| <a name="input_log_group_class"></a> [log\_group\_class](#input\_log\_group\_class) | (Optional) The class of the log group. Valid values are 'STANDARD' and 'INFREQUENT\_ACCESS'. Defaults to 'STANDARD'. | `string` | `"STANDARD"` | no |
| <a name="input_log_group_retention_in_days"></a> [log\_group\_retention\_in\_days](#input\_log\_group\_retention\_in\_days) | (Optional) Specifies the number of days you want to retain log events in the specified log group. Valid values are: 0, 1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 2192, 2557, 2922, 3288, and 3653. Defaults to 90. | `number` | `90` | no |
| <a name="input_name"></a> [name](#input\_name) | (Required) The name of the AWS Transfer Family server used to name the resources created. | `string` | n/a | yes |
| <a name="input_passive_ip"></a> [passive\_ip](#input\_passive\_ip) | (Optional) Sets passive mode for FTP and FTPS protocols and the associated IPv4 address to associate. | `string` | `null` | no |
| <a name="input_post_authentication_login_banner"></a> [post\_authentication\_login\_banner](#input\_post\_authentication\_login\_banner) | (Optional) The banner message which is displayed to users after they authenticate to the server. | `string` | `null` | no |
| <a name="input_pre_authentication_login_banner"></a> [pre\_authentication\_login\_banner](#input\_pre\_authentication\_login\_banner) | (Optional) The banner message which is displayed to users before they authenticate to the server. | `string` | `null` | no |
| <a name="input_protocols"></a> [protocols](#input\_protocols) | (Optional) The list of protocol settings that are configured for your server. Valid values are AS2, SFTP, FTP, and FTPS. | `list(string)` | <pre>[<br/>  "SFTP"<br/>]</pre> | no |
| <a name="input_security_group_ids"></a> [security\_group\_ids](#input\_security\_group\_ids) | (Optional) A list of security group IDs that are attached to the server's endpoint. (Optional) A list of security groups IDs that are available to attach to your server's endpoint. If no security groups are specified, the VPC's default security groups are automatically assigned to your endpoint. This property can only be used when endpoint\_type is set to VPC. | `list(string)` | `[]` | no |
| <a name="input_security_policy_name"></a> [security\_policy\_name](#input\_security\_policy\_name) | (Optional) Server security policy. TransferSecurityPolicy-2025-03 prefers production hybrid ML-KEM key exchange for SFTP only, with classical fallback; FTPS/FTP/AS2 and SSH authentication are not made post-quantum. Existing supported policies remain explicit rollback choices; experimental 2023-04 policies are deprecated. | `string` | `"TransferSecurityPolicy-2025-03"` | no |
| <a name="input_set_stat_option"></a> [set\_stat\_option](#input\_set\_stat\_option) | (Optional) Specifies the behavior of your server endpoint when you use the STAT command. Valid values are: DEFAULT and ENABLE\_NO\_OP. | `string` | `null` | no |
| <a name="input_storage_location"></a> [storage\_location](#input\_storage\_location) | (Optional) The domain of the storage system that is used for file transfers. Valid values are: S3 and EFS. The default is S3. | `string` | `"S3"` | no |
| <a name="input_subnet_ids"></a> [subnet\_ids](#input\_subnet\_ids) | (Optional) A list of subnet IDs that are required to host your server endpoint in your VPC. This property can only be used when endpoint\_type is set to VPC. | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) Key-value mapping of resource tags | `map(string)` | <pre>{<br/>  "terraform": "true"<br/>}</pre> | no |
| <a name="input_tls_session_resumption_mode"></a> [tls\_session\_resumption\_mode](#input\_tls\_session\_resumption\_mode) | (Optional) Specifies the mode of the TLS session resumption. Valid values are: DISABLED, ENABLED, and ENFORCED. | `string` | `null` | no |
| <a name="input_url"></a> [url](#input\_url) | (Optional) The URL of the file transfer protocol endpoint that is used to authentication users through an API\_GATEWAY. | `string` | `null` | no |
| <a name="input_users"></a> [users](#input\_users) | (Optional) A map of user names and their configuration | <pre>map(object({<br/>    home_directory      = optional(string)            # The landing directory for a user. Cannot be set if home_directory_type is set to "LOGICAL".<br/>    home_directory_type = optional(string, "LOGICAL") # The type of landing directory. Valid values are `PATH` and `LOGICAL`. Defaults to `LOGICAL`.<br/>    policy              = optional(string)            # Set for a custom session policy see https://docs.aws.amazon.com/transfer/latest/userguide/requirements-roles.html#session-policy for more information<br/>    public_key          = optional(string)            # The public key portion of an SSH key pair. See https://docs.aws.amazon.com/transfer/latest/userguide/key-management.html for supported key algorithms.<br/>    tags                = optional(map(string), {})   # Additional tags to apply to this user, merged with module-level tags.<br/>    username            = string                      # The username of the user.<br/>  }))</pre> | `{}` | no |
| <a name="input_vpc_endpoint_id"></a> [vpc\_endpoint\_id](#input\_vpc\_endpoint\_id) | (Optional) The ID of the VPC endpoint. This property can only be used when endpoint\_type is set to VPC. | `string` | `null` | no |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | (Optional) The ID of the VPC that is used for the transfer server. This property can only be used when endpoint\_type is set to VPC. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_cloudwatch_log_group_arn"></a> [cloudwatch\_log\_group\_arn](#output\_cloudwatch\_log\_group\_arn) | The ARN of the CloudWatch log group for Transfer Family server logs |
| <a name="output_cloudwatch_log_group_name"></a> [cloudwatch\_log\_group\_name](#output\_cloudwatch\_log\_group\_name) | The name of the CloudWatch log group for Transfer Family server logs |
| <a name="output_logging_role_arn"></a> [logging\_role\_arn](#output\_logging\_role\_arn) | The ARN of the IAM role used by Transfer Family to write CloudWatch logs |
| <a name="output_protocols"></a> [protocols](#output\_protocols) | Effective server protocol set; ordering is not a contract and only SFTP supports the selected hybrid SSH key exchange. |
| <a name="output_s3_bucket_arn"></a> [s3\_bucket\_arn](#output\_s3\_bucket\_arn) | The ARN of the S3 bucket |
| <a name="output_security_policy_name"></a> [security\_policy\_name](#output\_security\_policy\_name) | Effective server security policy configuration, not negotiated key-exchange evidence. |
| <a name="output_server_arn"></a> [server\_arn](#output\_server\_arn) | The ARN of the transfer family server |
| <a name="output_server_endpoint"></a> [server\_endpoint](#output\_server\_endpoint) | The endpoint of the transfer family server |
| <a name="output_server_host_key_fingerprint"></a> [server\_host\_key\_fingerprint](#output\_server\_host\_key\_fingerprint) | The RSA private key fingerprint of the transfer family server |
| <a name="output_server_id"></a> [server\_id](#output\_server\_id) | The ID of the transfer family server |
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
