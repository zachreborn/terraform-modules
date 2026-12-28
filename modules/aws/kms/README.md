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

<h3 align="center">KMS Key Module</h3>
  <p align="center">
    This module configures a AWS KMS Key.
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

### Storage, signing and management TLS (2026-12-19)

Retain `SYMMETRIC_DEFAULT`, `ENCRYPT_DECRYPT` and existing rotation defaults
for storage; an ARN or encryption flag does not configure management TLS.
[KMS hybrid endpoint TLS](https://docs.aws.amazon.com/kms/latest/developerguide/pqtls.html)
requires compatible client/runtime and verified endpoint/partition coverage.
Released AWS provider builds through 6.75.0 disable ML-KEM by default
([#572](https://github.com/zachreborn/terraform-modules/issues/572)); installed
Go alone is not proof and this change sets no global runtime override.
KMS supports distinct ML-DSA signing and ML-KEM establishment uses, but the
module allowlist/consumer migration needs a separately reviewed opt-in interface
([#570](https://github.com/zachreborn/terraform-modules/issues/570)).
Route53 DNSSEC still requires ECC_NIST_P256/SIGN_VERIFY in us-east-1.
Prerequisites and caller policy/consumer compatibility remain unchanged;
these documentation-only notes replace no keys and require no key rollback.
See [key types](https://docs.aws.amazon.com/kms/latest/developerguide/symmetric-asymmetric.html)
and [inventory/integration guide](../../../docs/post-quantum-readiness.md).

### Migration from v7.1 to > v8.0

```
moved {
    from = module.s3_bucket_kms.aws_kms_key.key
    to = module.s3_bucket_kms.aws_kms_key.this
}

moved {
    from = module.s3_bucket_kms.aws_kms_alias.alias
    to = module.s3_bucket_kms.aws_kms_alias.this
}
```

### Simple S3 Example

```
module "s3_bucket_kms" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/kms"

  description = "Key used with the S3 bucket for storage"
  name_prefix = "s3-bucket"
}
```

### Module Chain Example

```
module "s3_bucket_kms" {
  source = "../kms"

  description = "Key used with the S3 bucket for storage"
  name_prefix = "s3-bucket"
}
```

### Multi-Region Primary Key Example

`multi_region = true` creates only the multi-Region **primary** key. No key exists in any other Region until you create a replica with `aws_kms_replica_key`, using a provider configured for the replica Region. `multi_region` cannot be changed after creation; changing it replaces the key.

The principal that applies this needs `iam:CreateServiceLinkedRole` in addition to the usual KMS permissions. AWS KMS creates the `AWSServiceRoleForKeyManagementServiceMultiRegionKeys` service-linked role the first time a multi-Region key is created in the account, and the apply fails without that permission. Creating a replica also needs `kms:ReplicateKey` in the primary Region and `kms:CreateKey` in the replica Region.

```
provider "aws" {
  alias  = "dr_region"
  region = "us-east-2"
}

module "backups_kms" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/kms"

  description  = "Multi-Region key for backups"
  name_prefix  = "backups"
  multi_region = true
}

resource "aws_kms_replica_key" "backups_dr" {
  provider        = aws.dr_region
  primary_key_arn = module.backups_kms.arn
  description     = "us-east-2 replica of the backups key"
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
| [aws_kms_alias.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_customer_master_key_spec"></a> [customer\_master\_key\_spec](#input\_customer\_master\_key\_spec) | (Optional) Specifies whether the key contains a symmetric key or an asymmetric key pair and the encryption algorithms or signing algorithms that the key supports. Valid values: SYMMETRIC\_DEFAULT, RSA\_2048, RSA\_3072, RSA\_4096, ECC\_NIST\_P256, ECC\_NIST\_P384, ECC\_NIST\_P521, or ECC\_SECG\_P256K1. For help with choosing a key spec, see the AWS KMS Developer Guide. | `string` | `"SYMMETRIC_DEFAULT"` | no |
| <a name="input_deletion_window_in_days"></a> [deletion\_window\_in\_days](#input\_deletion\_window\_in\_days) | (Optional) Duration in days after which the key is deleted after destruction of the resource, must be between 7 and 30 days. | `number` | `30` | no |
| <a name="input_description"></a> [description](#input\_description) | (Optional) The description of the key as viewed in AWS console. | `string` | `null` | no |
| <a name="input_enable_key_rotation"></a> [enable\_key\_rotation](#input\_enable\_key\_rotation) | (Optional) Specifies whether key rotation is enabled. | `bool` | `true` | no |
| <a name="input_is_enabled"></a> [is\_enabled](#input\_is\_enabled) | (Optional) Specifies whether the key is enabled. | `bool` | `true` | no |
| <a name="input_key_usage"></a> [key\_usage](#input\_key\_usage) | (Optional) Specifies the intended use of the key. Defaults to ENCRYPT\_DECRYPT, and only symmetric encryption and decryption are supported. | `string` | `"ENCRYPT_DECRYPT"` | no |
| <a name="input_multi_region"></a> [multi\_region](#input\_multi\_region) | (Optional) Indicates whether the KMS key is a multi-Region (true) or regional (false) key. This creates only the primary key; create replicas in other Regions with aws\_kms\_replica\_key. The caller needs iam:CreateServiceLinkedRole the first time a multi-Region key is created in the account. This cannot be changed after the key is created; changing it forces a new key. | `bool` | `false` | no |
| <a name="input_name_prefix"></a> [name\_prefix](#input\_name\_prefix) | (Required) Creates an unique alias beginning with the specified prefix. The name will automatically include the word alias followed by a forward slash (alias/your\_name\_prefix). | `string` | n/a | yes |
| <a name="input_policy"></a> [policy](#input\_policy) | (Optional) A valid policy JSON document. | `string` | `null` | no |
| <a name="input_region"></a> [region](#input\_region) | (Optional) Region where this KMS key and its alias are managed. Defaults to the Region set in the provider configuration. | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A mapping of tags to assign to the object. | `map(string)` | <pre>{<br/>  "environment": "prod",<br/>  "terraform": "true"<br/>}</pre> | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_alias_name_prefix"></a> [alias\_name\_prefix](#output\_alias\_name\_prefix) | n/a |
| <a name="output_arn"></a> [arn](#output\_arn) | Outputs |
| <a name="output_deletion_window_in_days"></a> [deletion\_window\_in\_days](#output\_deletion\_window\_in\_days) | n/a |
| <a name="output_description"></a> [description](#output\_description) | n/a |
| <a name="output_enable_key_rotation"></a> [enable\_key\_rotation](#output\_enable\_key\_rotation) | n/a |
| <a name="output_key_id"></a> [key\_id](#output\_key\_id) | n/a |
| <a name="output_multi_region"></a> [multi\_region](#output\_multi\_region) | n/a |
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
