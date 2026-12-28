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

<h3 align="center">S3 Module</h3>
  <p align="center">
    This module creates S3 bucket resources. It can be utilized to build and configure all components of a S3 bucket for simple or complex bucket needs, including static websites, intelligent tiering, lifecycle rules, and more. This module can be used in place of the deprecated `s3_website` module.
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

### Storage versus endpoint TLS (2026-12-19)

SSE-S3/AES256 and symmetric KMS defaults/rotation stay unchanged. HTTPS
enforcement is not proof of hybrid KEX; caller-supplied KMS ARNs do not configure
management transport. Automatic S3 endpoint server support requires compatible
clients and verified endpoint/partition coverage, and provider binary ML-KEM
disablement remains [#572](https://github.com/zachreborn/terraform-modules/issues/572).
Public website HTTP endpoints are not protected merely by bucket encryption.
Prerequisites remain appropriate bucket/IAM/KMS policies and consuming clients.
These notes change no resources, storage defaults or constraints; preserve prior
caller settings for deferral/rollback rather than replacing keys.
See the [AWS inventory](https://aws.amazon.com/security/post-quantum-cryptography/aws-pq-readiness-confidentiality/)
and [full inventory/integration guide](../../../../docs/post-quantum-readiness.md).

### Simple Example

This example creates a bucket with encryption enabled by default, using the 'aws/s3' KMS key managed by AWS. It also has the default of blocking all public access to the bucket and objects. SSL/HTTPS enforcement is enabled by default. There is no bucket policy attached to this bucket.

```
module "bucket" {
  source        = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix = "octo-prod-"
  tags          = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}
```

### SSL/HTTPS Enforcement Example

This example demonstrates the SSL/HTTPS enforcement feature. By default, all buckets enforce SSL/TLS for requests (enforce_ssl = true). This example shows how to explicitly disable SSL enforcement if needed for specific use cases.

```
module "bucket_with_ssl" {
  source        = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix = "octo-prod-secure-"
  enforce_ssl   = true  # Default behavior - explicitly shown for clarity
  tags          = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}

module "bucket_without_ssl" {
  source        = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix = "octo-dev-legacy-"
  enforce_ssl   = false  # Disable SSL enforcement for legacy applications
  tags          = {
    created_by  = "<YOUR_NAME>"
    environment = "dev"
    terraform   = "true"
  }
}
```

### SSL Enforcement with Custom Bucket Policy

This example shows how the enforce_ssl parameter works with custom bucket policies. When both are provided, the SSL enforcement statement is automatically merged with your custom policy.

```
module "bucket_with_custom_policy" {
  source        = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix = "octo-prod-custom-"
  enforce_ssl   = true
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSpecificIAMRole"
        Effect    = "Allow"
        Principal = {
          AWS = "arn:aws:iam::123456789012:role/MyRole"
        }
        Action   = ["s3:GetObject"]
        Resource = "arn:aws:s3:::octo-prod-custom-*/*"
      }
    ]
  })
  tags = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}
```

### Lifecycle Rules Example

This example creates a bucket with multiple lifecycle rules configured to transition objects to Standard-IA after 30 days, Glacier after 60 days, and expire objects after 90 days.

```
module "logging_bucket" {
  source          = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix   = "octo-prod-bucket-"
  lifecycle_rules = [
    {
      id         = "Transition all objects to STANDARD_IA/Glacier after 30/60 days"
      status     = "Enabled"
      transition = [
        {
          days          = 30
          storage_class = "STANDARD_IA"
        },
        {
          days          = 60
          storage_class = "GLACIER"
        },
      ]
    },
    {
      id         = "Delete all objects after 90 days"
      status     = "Enabled"
      expiration = {
        days = 90
      }
    }
  ]
  tags = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}
```

### Alternative Lifecycle Rules Example

This example uses multiple rules, each with a single transition or expire configuration for more granular control.

```
module "logging_bucket" {
  source          = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix   = "octo-prod-bucket-"
  lifecycle_rules = [
    {
      id     = "Transition log prefix objects to Standard-IA after 30 days"
      status = "Enabled"
      filter = {
        prefix = "log/"
      }
      transition = {
        days          = 30
        storage_class = "STANDARD_IA"
      }
    },
    {
      id         = "Transition all objects to ONEZONE_IA after 60 days"
      status     = "Enabled"
      transition = {
        days          = 60
        storage_class = "ONEZONE_IA"
      }
    },
    {
      id         = "Transition all objects to Glacier after 120 days"
      status     = "Enabled"
      transition = {
        days          = 120
        storage_class = "GLACIER"
      }
    },
  ]
  tags = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}
```

### Lifecycle Rules With All Available Options

This example shows all of the available options. All transition configurations are lists and can have multiple transitions configured. Any combination of the options can be used to create the desired lifecycle rule.

```
module "logging_bucket" {
  source          = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix   = "octo-prod-bucket-"
  lifecycle_rules = [
    {
      id     = "Transition all objects to STANDARD_IA then Glacier after 30/60 days"
      status = "Enabled"
      filter = {
        prefix = "log/"
      }

      abort_incomplete_multipart_upload = {
        days_after_initiation = 7
      }
      noncurrent_version_expiration = {
        newer_noncurrent_versions = 1
        noncurrent_days           = 90
      }
      noncurrent_version_transition = [
        {
          newer_noncurrent_versions = 1
          noncurrent_days           = 30
          storage_class             = "STANDARD_IA"
        },
        {
          newer_noncurrent_versions = 1
          noncurrent_days           = 60
          storage_class             = "GLACIER"
        },
      ]
      transition = [
        {
          days          = 30
          storage_class = "STANDARD_IA"
        },
        {
          days          = 60
          storage_class = "GLACIER"
        },
      ]
    },
    {
      id         = "Delete all objects after 90 days"
      status     = "Enabled"
      expiration = {
        days = 90
      }
    }
  ]
  tags = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}
```

### Intelligent Tiering Example

This example makes use of a simple S3 bucket with intelligent tiering enabled. The intelligent tiering configuration will eventually end up with objects in the ARCHIVE_ACCESS glacier tier after 365 days. All objects in the bucket will utilize this intelligent tiering configuration.

```
module "app_bucket" {
  source                          = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix                   = "octo-prod-app-"
  enable_intelligent_tiering      = true
  intelligent_tiering_access_tier = "ARCHIVE_ACCESS"
  intelligent_tiering_days        = 365
  tags = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}
```

### Intelligent Tiering Filter Example

This example makes use of a simple S3 bucket with intelligent tiering enabled. The intelligent tiering configuration will eventually end up with objects in the DEEP_ARCHIVE_ACCESS glacier tier after 120 days. Objects with the prefix 'test/' and tagged with 'project' = 'app' will utilize this intelligent tiering configuration.

```
module "app_bucket" {
  source                          = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix                   = "octo-prod-app-"
  enable_intelligent_tiering      = true
  intelligent_tiering_access_tier = "DEEP_ARCHIVE_ACCESS"
  intelligent_tiering_days        = 180
  intelligent_tiering_filter      = {
    prefix = "test/"
    tags   = {
      "project" = "app"
    }
  }
  tags = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}
```

### Using ACLs

This example makes use of the canned ACLs for the S3 bucket logging service. ACLs should typically not be used, instead bucket policies allow for better control. The S3 log delivery ACL is one such time where you can use ACLs. Another time is when the owner of the bucket and the objects differ.

```
module "logging_bucket" {
  source           = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  acl              = ""log-delivery-write""
  bucket_prefix    = "octo-prod-s3-logging-bucket-"
  object_ownership = "ObjectWriter"
  tags             = {
    created_by     = "<YOUR_NAME>"
    environment    = "prod"
    terraform      = "true"
  }
}
```

### Static Website

This example makes use of the ability to use a S3 bucket as a static website. This is done by creating a bucket with the same name as the domain and then creating a Route53 record to point the domain to the S3 bucket.

```
module "example_org_website_bucket" {
  source                     = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket                     = "example.org"
  enable_website             = true
  tags = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}
```

### Route53 Apex Domain Redirect

This example makes use of the ability to use a S3 bucket as an apex domain redirect. This is done by creating a bucket with the same name as the domain and then creating a Route53 record to redirect the domain to the S3 bucket. This example also shows how to use the 'redirect_all_requests_to' option to redirect all requests to a specific hostname.

```
module "example_org_redirect_bucket" {
  source                     = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket                     = "example.org"
  enable_website             = true
  redirect_all_requests_to = {
    host_name = "example.com"
    protocol  = "https"
  }
  tags = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}
```

### Encryption Defaults

This module enables server-side encryption by default and exposes the full set of S3 encryption controls.

- **`sse_algorithm` defaults to `aws:kms`.** With `enable_kms_key = false` (the default), the bucket is encrypted with the AWS-managed `aws/s3` KMS key. This is intentional: using SSE-KMS (rather than `AES256`/SSE-S3) produces a CloudTrail audit trail of key usage and aligns with CIS AWS Foundations Benchmark recommendations. Valid values are `AES256`, `aws:kms`, and `aws:kms:dsse` (Dual-Layer Server-Side Encryption with KMS keys). Callers who want a customer-managed key can set `enable_kms_key = true` (a new key per bucket) or pass an existing key with `kms_master_key_id`. If both are set, `enable_kms_key` wins: the module creates its own key and ignores `kms_master_key_id`.
- **`bucket_key_enabled` defaults to `true`.** S3 Bucket Keys reduce KMS request costs for SSE-KMS buckets. This setting only applies to SSE-KMS (`aws:kms` / `aws:kms:dsse`); when `sse_algorithm = "AES256"` the module internally resolves the effective value to `false` so plans for `AES256` buckets do not surface a spurious `bucket_key_enabled` change.
- **`blocked_encryption_types` defaults to `["SSE-C"]`.** This blocks object uploads that use server-side encryption with customer-provided keys (SSE-C), aligning with the AWS enforcement that automatically blocks SSE-C for new buckets starting April 2026. Callers who rely on SSE-C uploads can opt out by setting `blocked_encryption_types = []` or `blocked_encryption_types = ["NONE"]`.

```
module "dsse_bucket" {
  source        = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix = "octo-prod-dsse-"
  sse_algorithm = "aws:kms:dsse"
  tags = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
  }
}
```

### Shared Customer-Managed KMS Key Example

Use `kms_master_key_id` to encrypt several buckets with one customer-managed key created by the `kms` module. Unlike the AWS-managed `aws/s3` key, a customer-managed key can be granted to principals in other accounts through its key policy.

For cross-account operations, pass the fully qualified key Amazon Resource Name (ARN), as shown by `module.shared_kms.arn` below. Key IDs and aliases remain supported for same-account use, but aliases resolve in the requester's account and can select a key owned by the requester rather than the bucket owner. See [Amazon S3 encryption-key requirements](https://docs.aws.amazon.com/AmazonS3/latest/API/API_ServerSideEncryptionByDefault.html).

```
module "shared_kms" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/kms"

  description = "Shared key for application buckets"
  name_prefix = "app-buckets"
}

module "app_bucket" {
  source            = "github.com/zachreborn/terraform-modules//modules/aws/s3/bucket"
  bucket_prefix     = "octo-prod-app-"
  kms_master_key_id = module.shared_kms.arn
  tags = {
    created_by  = "<YOUR_NAME>"
    environment = "prod"
    terraform   = "true"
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
| [aws_kms_alias.s3](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.s3](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_s3_bucket.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_acl.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_acl) | resource |
| [aws_s3_bucket_intelligent_tiering_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_intelligent_tiering_configuration) | resource |
| [aws_s3_bucket_lifecycle_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_logging.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_logging) | resource |
| [aws_s3_bucket_ownership_controls.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_public_access_block.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |
| [aws_s3_bucket_website_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_website_configuration) | resource |
| [aws_iam_policy_document.merged](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.ssl_only](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_acl"></a> [acl](#input\_acl) | (Optional) The canned ACL to apply. Defaults to private. Valid values are private, public-read, public-read-write, aws-exec-read, authenticated-read, log-delivery-write, bucket-owner-read, bucket-owner-full-control, and authenticated-read. | `string` | `null` | no |
| <a name="input_block_public_acls"></a> [block\_public\_acls](#input\_block\_public\_acls) | (Optional) Whether Amazon S3 should block public ACLs for this bucket. Defaults to false. Enabling this setting does not affect existing policies or ACLs. | `bool` | `true` | no |
| <a name="input_block_public_policy"></a> [block\_public\_policy](#input\_block\_public\_policy) | (Optional) Whether Amazon S3 should block public bucket policies for this bucket. Defaults to false. Enabling this setting does not affect the existing bucket policy. | `bool` | `true` | no |
| <a name="input_blocked_encryption_types"></a> [blocked\_encryption\_types](#input\_blocked\_encryption\_types) | (Optional) List of encryption types to block on object uploads. Valid values are SSE-C and NONE. Defaults to ["SSE-C"], which blocks customer-provided key (SSE-C) uploads to align with the AWS enforcement that begins April 2026. Set to [] or ["NONE"] to opt out. | `list(string)` | <pre>[<br/>  "SSE-C"<br/>]</pre> | no |
| <a name="input_bucket"></a> [bucket](#input\_bucket) | (Optional, bucket or bucket\_prefix must exist) Name of the bucket. If omitted, Terraform will assign a random, unique name. Must be lowercase and less than or equal to 63 characters in length. Conflicts with bucket\_prefix. | `string` | `null` | no |
| <a name="input_bucket_force_destroy"></a> [bucket\_force\_destroy](#input\_bucket\_force\_destroy) | (Optional, Default:false) Boolean that indicates all objects (including any locked objects) should be deleted from the bucket when the bucket is destroyed so that the bucket can be destroyed without error. These objects are not recoverable. This only deletes objects when the bucket is destroyed, not when setting this parameter to true. Once this parameter is set to true, there must be a successful terraform apply run before a destroy is required to update this value in the resource state. Without a successful terraform apply after this parameter is set, this flag will have no effect. If setting this field in the same operation that would require replacing the bucket or destroying the bucket, this flag will not work. Additionally when importing a bucket, a successful terraform apply is required to set this value in state before it will take effect on a destroy operation. | `bool` | `false` | no |
| <a name="input_bucket_key_enabled"></a> [bucket\_key\_enabled](#input\_bucket\_key\_enabled) | (Optional) Specifies whether Amazon S3 should use an S3 bucket key for object encryption with server-side encryption using AWS KMS (SSE-KMS). Setting this element to true causes the following behavior: When an object is uploaded, the S3 bucket key is used to encrypt the object. When an object is overwritten, the S3 bucket key is reused to encrypt the object. When an object is copied, the S3 bucket key is reused to encrypt the object. When an object is restored from Amazon Glacier, the S3 bucket key is reused to encrypt the object. Defaults to true. This setting only applies to SSE-KMS (aws:kms / aws:kms:dsse); it is ignored when sse\_algorithm = AES256, in which case the module derives an effective value of false internally to avoid spurious plan diffs. | `bool` | `true` | no |
| <a name="input_bucket_object_lock_enabled"></a> [bucket\_object\_lock\_enabled](#input\_bucket\_object\_lock\_enabled) | (Optional, Forces new resource) Indicates whether this bucket has an Object Lock configuration enabled. Valid values are true or false. This argument is not supported in all regions or partitions. | `bool` | `false` | no |
| <a name="input_bucket_policy"></a> [bucket\_policy](#input\_bucket\_policy) | (Optional) Text of the policy. Although this is a bucket policy rather than an IAM policy, the aws\_iam\_policy\_document data source may be used, so long as it specifies a principal. For more information about building AWS IAM policy documents with Terraform, see the AWS IAM Policy Document Guide. Note: Bucket policies are limited to 20 KB in size. | `string` | `null` | no |
| <a name="input_bucket_prefix"></a> [bucket\_prefix](#input\_bucket\_prefix) | (Optional, bucket\_name or bucket\_prefix must exist) Creates a unique bucket name beginning with the specified prefix. Conflicts with bucket. Must be lowercase and less than or equal to 37 characters in length. | `string` | `null` | no |
| <a name="input_enable_intelligent_tiering"></a> [enable\_intelligent\_tiering](#input\_enable\_intelligent\_tiering) | (Optional) Enable intelligent tiering for S3 bucket. If true, this will create an intelligent tiering configuration for the bucket. Defaults to false. | `bool` | `false` | no |
| <a name="input_enable_kms_key"></a> [enable\_kms\_key](#input\_enable\_kms\_key) | (Optional) Enable KMS key for S3 bucket. If true, this will create a kms key and alias for use with the bucket encryption. Defaults to false. | `bool` | `false` | no |
| <a name="input_enable_public_access_block"></a> [enable\_public\_access\_block](#input\_enable\_public\_access\_block) | (Optional) Enable public access block for S3 bucket. If true, this will block all public access to the bucket. Defaults to true. | `bool` | `true` | no |
| <a name="input_enable_s3_bucket_logging"></a> [enable\_s3\_bucket\_logging](#input\_enable\_s3\_bucket\_logging) | (Optional) Enable logging on the cloudtrail S3 bucket. If true, the 'target\_bucket' is required. Defaults to false. | `bool` | `false` | no |
| <a name="input_enable_website"></a> [enable\_website](#input\_enable\_website) | (Optional) Enable static website hosting for S3 bucket. If true, this will create a website configuration for the bucket. Defaults to false. | `bool` | `false` | no |
| <a name="input_enforce_ssl"></a> [enforce\_ssl](#input\_enforce\_ssl) | (Optional) Enforce SSL/TLS for all requests to the bucket. When true, denies any request where aws:SecureTransport is false. If a custom bucket\_policy is provided, the SSL enforcement statement will be merged with it. Defaults to true. | `bool` | `true` | no |
| <a name="input_error_document"></a> [error\_document](#input\_error\_document) | (Optional) An absolute path to the document to return in case of a 4XX error. | `string` | `"error.html"` | no |
| <a name="input_expected_bucket_owner"></a> [expected\_bucket\_owner](#input\_expected\_bucket\_owner) | (Optional) Account ID of the expected bucket owner. If the bucket is owned by a different account, the request will fail with an HTTP 403 (Access Denied) error. | `string` | `null` | no |
| <a name="input_ignore_public_acls"></a> [ignore\_public\_acls](#input\_ignore\_public\_acls) | (Optional) Whether Amazon S3 should ignore public ACLs for this bucket. Defaults to false. Enabling this setting does not affect the persistence of any existing ACLs and doesn't prevent new public ACLs from being set. | `bool` | `true` | no |
| <a name="input_index_document"></a> [index\_document](#input\_index\_document) | (Optional) Amazon S3 returns this index document when requests are made to the root domain or any of the subfolders. | `string` | `"index.html"` | no |
| <a name="input_intelligent_tiering_access_tier"></a> [intelligent\_tiering\_access\_tier](#input\_intelligent\_tiering\_access\_tier) | (Optional) Specifies the access tier to use for objects that meet the filter criteria. Valid values: ARCHIVE\_ACCESS, DEEP\_ARCHIVE\_ACCESS. Default is ARCHIVE\_ACCESS. | `string` | `"ARCHIVE_ACCESS"` | no |
| <a name="input_intelligent_tiering_days"></a> [intelligent\_tiering\_days](#input\_intelligent\_tiering\_days) | (Optional) Number of consecutive days of no access after which an object will be eligible to be transitioned to the corresponding tier. For ARCHIVE\_ACCESS the date range must be between 90 to 730 days. For DEEP\_ARCHIVE\_ACCESS the date range must be between 180 to 730 days. Default is 90 days. | `number` | `90` | no |
| <a name="input_intelligent_tiering_filter"></a> [intelligent\_tiering\_filter](#input\_intelligent\_tiering\_filter) | (Optional) Specifies the S3 Intelligent-Tiering filter that identifies the subset of objects to which the configuration applies. Can have several filters as a list of maps where each map is the filter configuration. Type should be list(map(string)). | `any` | `null` | no |
| <a name="input_intelligent_tiering_name"></a> [intelligent\_tiering\_name](#input\_intelligent\_tiering\_name) | (Optional) Unique name used to identify the S3 Intelligent-Tiering configuration for the bucket. The name can be up to 64 characters and contain only letters, numbers, underscores, periods, or dashes. | `string` | `"bucket_tiering"` | no |
| <a name="input_intelligent_tiering_status"></a> [intelligent\_tiering\_status](#input\_intelligent\_tiering\_status) | (Optional) Specifies the status of the configuration. Valid values: Enabled, Disabled. Defaults to Enabled. | `string` | `"Enabled"` | no |
| <a name="input_key_customer_master_key_spec"></a> [key\_customer\_master\_key\_spec](#input\_key\_customer\_master\_key\_spec) | (Optional) Specifies whether the key contains a symmetric key or an asymmetric key pair and the encryption algorithms or signing algorithms that the key supports. Valid values: SYMMETRIC\_DEFAULT, RSA\_2048, RSA\_3072, RSA\_4096, ECC\_NIST\_P256, ECC\_NIST\_P384, ECC\_NIST\_P521, or ECC\_SECG\_P256K1. Defaults to SYMMETRIC\_DEFAULT. For help with choosing a key spec, see the AWS KMS Developer Guide. | `string` | `"SYMMETRIC_DEFAULT"` | no |
| <a name="input_key_deletion_window_in_days"></a> [key\_deletion\_window\_in\_days](#input\_key\_deletion\_window\_in\_days) | (Optional) Duration in days after which the key is deleted after destruction of the resource, must be between 7 and 30 days. Defaults to 30 days. | `number` | `30` | no |
| <a name="input_key_description"></a> [key\_description](#input\_key\_description) | (Optional) The description of the key as viewed in AWS console. | `string` | `"S3 kms key used to encrypt bucket objects logs"` | no |
| <a name="input_key_enable_key_rotation"></a> [key\_enable\_key\_rotation](#input\_key\_enable\_key\_rotation) | (Optional) Specifies whether key rotation is enabled. Defaults to false. | `bool` | `true` | no |
| <a name="input_key_is_enabled"></a> [key\_is\_enabled](#input\_key\_is\_enabled) | (Optional) Specifies whether the key is enabled. Defaults to true. | `string` | `true` | no |
| <a name="input_key_name_prefix"></a> [key\_name\_prefix](#input\_key\_name\_prefix) | (Optional) Creates an unique alias beginning with the specified prefix. The name must start with the word alias followed by a forward slash (alias/). | `string` | `"alias/s3_key_"` | no |
| <a name="input_key_policy"></a> [key\_policy](#input\_key\_policy) | (Optional) A valid policy JSON document. Although this is a key policy, not an IAM policy, an aws\_iam\_policy\_document, in the form that designates a principal, can be used. For more information about building policy documents with Terraform, see the AWS IAM Policy Document Guide. | `string` | `""` | no |
| <a name="input_key_usage"></a> [key\_usage](#input\_key\_usage) | (Optional) Specifies the intended use of the key. Defaults to ENCRYPT\_DECRYPT, and only symmetric encryption and decryption are supported. | `string` | `"ENCRYPT_DECRYPT"` | no |
| <a name="input_kms_master_key_id"></a> [kms\_master\_key\_id](#input\_kms\_master\_key\_id) | (Optional) ARN, ID, or alias of an existing KMS key to use for SSE-KMS default encryption. Use this to share one customer managed key across buckets or accounts. Cross-account operations require a fully qualified key Amazon Resource Name (ARN); key IDs and aliases are supported for same-account use. Aliases resolve in the requester's account and can select a key owned by the requester rather than the bucket owner. If enable\_kms\_key is also true, enable\_kms\_key wins: the module creates its own key, encrypts the bucket with it, and ignores this value. Requires sse\_algorithm of aws:kms or aws:kms:dsse. When null and sse\_algorithm is aws:kms or aws:kms:dsse, S3 uses the AWS managed aws/s3 key. | `string` | `null` | no |
| <a name="input_lifecycle_rules"></a> [lifecycle\_rules](#input\_lifecycle\_rules) | (Optional) Configuration of object lifecycle management (LCM). Can have several rules as a list of maps where each map is the lifecycle rule configuration. | `any` | `null` | no |
| <a name="input_logging_target_bucket"></a> [logging\_target\_bucket](#input\_logging\_target\_bucket) | (Optional) The name of the bucket that will receive the logs. Required if logging of the S3 bucket is set to true. | `string` | `null` | no |
| <a name="input_logging_target_prefix"></a> [logging\_target\_prefix](#input\_logging\_target\_prefix) | (Optional) The prefix that is prepended to all log object keys. If not set, the logs are stored in the root of the bucket. | `string` | `"log/"` | no |
| <a name="input_mfa_delete"></a> [mfa\_delete](#input\_mfa\_delete) | (Optional) Specifies whether MFA delete is enabled in the bucket versioning configuration. Valid values: Enabled or Disabled. | `string` | `"Disabled"` | no |
| <a name="input_object_ownership"></a> [object\_ownership](#input\_object\_ownership) | (Optional) The Object Ownership setting for the bucket. When set to BucketOwnerEnforced, S3 bucket ACLs are not allowed to be utilized. Valid values: BucketOwnerPreferred, BucketOwnerEnforced, ObjectWriter. Defaults to BucketOwnerEnforced. | `string` | `"BucketOwnerEnforced"` | no |
| <a name="input_redirect_all_requests_to"></a> [redirect\_all\_requests\_to](#input\_redirect\_all\_requests\_to) | (Optional) A map with hostname to redirect all website requests for this bucket to. The default is the protocol that is used in the original request. | `any` | `null` | no |
| <a name="input_restrict_public_buckets"></a> [restrict\_public\_buckets](#input\_restrict\_public\_buckets) | (Optional) Whether Amazon S3 should restrict public bucket policies for this bucket. Defaults to false. Enabling this setting does not affect the previously stored bucket policy, except that public and cross-account access within the public bucket policy, including non-public delegation to specific accounts, is blocked. | `bool` | `true` | no |
| <a name="input_routing_rules"></a> [routing\_rules](#input\_routing\_rules) | (Optional) A list of routing rules that can redirect requests to different directories or buckets. These rules are applied in the order that you specify them. For more information about routing rules, see Configuring advanced conditional redirects in the Amazon Simple Storage Service Developer Guide. | `any` | `null` | no |
| <a name="input_sse_algorithm"></a> [sse\_algorithm](#input\_sse\_algorithm) | (Optional) The server-side encryption algorithm to use. Valid values are AES256, aws:kms, and aws:kms:dsse. | `string` | `"aws:kms"` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A mapping of tags to assign to the bucket. | `map(any)` | <pre>{<br/>  "created_by": "<YOUR NAME>",<br/>  "environment": "prod",<br/>  "terraform": "true"<br/>}</pre> | no |
| <a name="input_versioning_status"></a> [versioning\_status](#input\_versioning\_status) | (Optional) Versioning state of the bucket. Valid values: Enabled, Suspended, or Disabled. Disabled should only be used when creating or importing resources that correspond to unversioned S3 buckets. | `string` | `"Disabled"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_s3_bucket_arn"></a> [s3\_bucket\_arn](#output\_s3\_bucket\_arn) | ARN of the S3 bucket |
| <a name="output_s3_bucket_id"></a> [s3\_bucket\_id](#output\_s3\_bucket\_id) | ID of the S3 bucket |
| <a name="output_s3_bucket_region"></a> [s3\_bucket\_region](#output\_s3\_bucket\_region) | Region of the S3 bucket |
| <a name="output_s3_hosted_zone_id"></a> [s3\_hosted\_zone\_id](#output\_s3\_hosted\_zone\_id) | The Route 53 Hosted Zone ID for this bucket's region |
| <a name="output_s3_website_domain"></a> [s3\_website\_domain](#output\_s3\_website\_domain) | Domain of the website endpoint. Can be utilized to create Route 53 alias records |
| <a name="output_s3_website_endpoint"></a> [s3\_website\_endpoint](#output\_s3\_website\_endpoint) | Endpoint of the website |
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
