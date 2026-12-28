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

<h3 align="center">Cloudformation Stack Set</h3>
  <p align="center">
    This module creates an AWS CloudFormation Stack Set. This is helpful when you have a Cloudformation template which you'd like to be able to manage within Terraform or OpenTofu.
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

### Prerequisites

- OpenTofu 1.9+ or Terraform 1.9+, and AWS provider 6.0.0+.
- CloudFormation StackSet permissions in the provider's control-plane region.
  SERVICE_MANAGED deployments also require the appropriate AWS Organizations
  trusted access or delegated-administrator registration.
- For adoption, an existing StackSet and deployment, an independently verified
  account/region inventory, and the exact existing template, parameters, targets,
  permission model, and administrator context. Import does not authorize
  recreating or modifying an existing integration.

### Simple Example

This example shows how a cloudformation template can be deployed using this module. In this case, a template from Tenable is being used to onboard AWS accounts in an organization to Tenable Cloud Security.

```
module "tenable_cloud_security_organization_admin" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/cloudformation/stack_set"

  capabilities              = ["CAPABILITY_NAMED_IAM"]
  description               = "Tenable Cloud Security Organization Admin Stack Set"
  enable_managed_execution  = true
  max_concurrent_percentage = 100
  name                      = "TenableCloudSecurityStackSet"
  template_url              = "https://tenable-utilities.s3.us-east-2.amazonaws.com/Onboarding/AWS/CloudFormation/Template.json"

  parameters = {
    CloudTrailBucketName                       = "-"
    CloudTrailKeyArn                           = "-"
    RoleContainerImageRepositoryScanningPolicy = true
    RoleDataAnalysisScanningPolicy             = true
    RoleExternalId                             = "12345-238219310-2132131"
    RoleJitPolicy                              = false
    RoleMonitoringPolicy                       = true
    RoleName                                   = "TenableCloudSecurityRole"
    RoleRemediationPolicy                      = false
    RoleTrustedPrincipalId                     = "387291839021"
    RoleVirtualMachineScanningPolicy           = true
  }

  # Deploy to the AWS Infrastructure and Workloads OUs
  organizational_unit_ids = [
    module.organization.roots[0].id
  ]

  tags = {
    created_by = "<YOU>>"
    terraform  = "true"
  }
}
```

_For more examples, please refer to the [Documentation](https://github.com/zachreborn/terraform-modules)_

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Notes / Design Decisions

- **`stack_set_instance_region`**: Use this variable when the StackSet control-plane region differs from the instance deployment region. For example, if you manage the StackSet from `us-east-1` but need instances deployed in `us-west-2`, set `stack_set_instance_region = "us-west-2"`. When left as `null` (the default), instances are created in the provider's configured region — identical to the behaviour before this variable was introduced, so existing deployments see no plan diff.
- **ForceNew behaviour**: Changing `stack_set_instance_region` normally replaces the affected instances. On the guarded adoption path, the destruction guard rejects that replacement instead.
- **Deprecated `region` argument not used**: The module wires the new input into the non-deprecated `stack_set_instance_region` provider argument (introduced in `aws >= 6.0.0`) rather than the deprecated `region` argument. Callers on the module's minimum supported provider version (`aws >= 6.0.0`) will not see any `Deprecated attribute` warnings.
- **Two instance resources**: `lifecycle.ignore_changes` requires a static attribute list. The boolean selects between two resources with identical provider arguments instead of attempting an invalid conditional lifecycle expression.
- **Explicit opt-in**: `ignore_deployment_targets_changes` defaults to false. A null input also uses that non-null false default. The flag does not detect imports, select a permission model, or verify that the deployment already exists.

### Upgrade and compatibility

**Breaking tool-version correction:** upgrade Terraform or OpenTofu to 1.9+
before consuming this module version. The existing validation of `template_body`
references `template_url`, which both tools first supported in version 1.9.
The old declared floor admitted tools that could not validate the module.
Moved blocks alone require only Terraform 1.1, but that is not this module's
actual minimum. No template-validation behavior is changed by this correction.

The default resource address changes from
`aws_cloudformation_stack_set_instance.this` to
`aws_cloudformation_stack_set_instance.this[0]`. A permanent `moved` block records
that migration. With the flag false and unchanged inputs, review a plan that
reports the address move but no remote resource changes. Do not manually reimport
an already-managed default-path instance just because its address gains `[0]`.

### Guarded adoption of an existing SERVICE_MANAGED deployment

This is an adoption workaround, **not a repair of provider state or full target
lifecycle management**. Import leaves `deployment_targets` empty. The provider
does not reconstruct that block when listing existing instances. The normal
resource therefore proposes replacement when it compares the empty imported
state with configured targets.

The opt-in resource ignores that block and sets `prevent_destroy = true`. While
its resource block remains present, destroy plans, ForceNew changes, and switching
the flag off are rejected. Ignoring the block alone would leave a broken delete
path: with empty target state, the provider can pass an organization identifier
through the account-number argument. See the
[provider implementation](https://github.com/hashicorp/terraform-provider-aws/blob/v6.0.0/internal/service/cloudformation/stack_set_instance.go#L422-L451).

For an **unmanaged existing** deployment, configure the module to match it before
importing. This illustrative example assumes the provider is already configured
for the StackSet's control-plane region. Replace the name, template URL, parameters,
and targets with the reviewed existing configuration:

```hcl
module "integration" {
  source = "github.com/zachreborn/terraform-modules//modules/aws/cloudformation/stack_set"

  name                              = "example-integration"
  template_url                      = "https://example.org/existing-template.json"
  capabilities                      = ["CAPABILITY_NAMED_IAM"]
  permission_model                  = "SERVICE_MANAGED"
  call_as                           = "SELF"
  organizational_unit_ids           = ["r-abcd"]
  stack_set_instance_region         = "us-west-2"
  ignore_deployment_targets_changes = true
}
```

Do not apply a creation plan against the existing deployment. If the StackSet
itself is not already managed, import it first. Then import its deployment:

```fish
tofu import 'module.integration.aws_cloudformation_stack_set.this' 'example-integration'
tofu import 'module.integration.aws_cloudformation_stack_set_instance.ignore_deployment_targets[0]' 'example-integration,r-abcd,us-west-2'
tofu plan
```

For multiple organizational units, use `/` inside the identifier:

```fish
tofu import 'module.integration.aws_cloudformation_stack_set_instance.ignore_deployment_targets[0]' 'example-integration,ou-abcd-11111111/ou-abcd-22222222,us-west-2'
```

For delegated administration, set `call_as = "DELEGATED_ADMIN"` on the module
before import. Append that context to **both** import identifiers:

```fish
tofu import 'module.integration.aws_cloudformation_stack_set.this' 'example-integration,DELEGATED_ADMIN'
tofu import 'module.integration.aws_cloudformation_stack_set_instance.ignore_deployment_targets[0]' 'example-integration,ou-abcd-11111111/ou-abcd-22222222,us-west-2,DELEGATED_ADMIN'
```

Terraform supports the same identifiers. There is no import `--call-as` option.
Quoted indexed addresses work in fish without accidental glob expansion.
See the [provider import reference](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudformation_stack_set_instance#import).

Review every planned change, including those on the StackSet itself, before any
apply. Target ignoring does not hide template or parameter differences. Verify
the real account/region inventory separately. Empty summaries for an organization
root, or a clean plan alone, are not evidence that all intended accounts were
adopted.

Separately importing the StackSet can also show an `operation_preferences`
update because the provider does not reconstruct those preferences on read.
The loopback tests persist that independent StackSet setting before importing
instances. Their clean-adoption result does not promise an immediately clean
whole-module plan after a fresh StackSet import. Review such changes separately,
and do not approve an apply merely to silence a diff.

### Mode changes and protection limits

- While opted in, changes to `accounts`, `account_filter_type`, `accounts_url`,
  and `organizational_unit_ids` are ignored. They do not reconcile targets or
  establish target drift detection.
- Keep the flag true for an adopted empty-target deployment. Switching it off is
  not a supported recovery or replacement operation. Moving an address does not
  reconstruct missing target state.
- Enabling the flag on an already-managed default-path instance changes the
  resource address and would otherwise plan deletion and creation. Do not apply
  that plan. If adopting an already-managed instance is necessary, pause applies,
  review its complete state, set the flag true, and explicitly move its existing
  binding to the adoption address under normal state locking. For an indexed
  default-path instance, the address-only step is:
  ```fish
  tofu state mv 'module.integration.aws_cloudformation_stack_set_instance.this[0]' 'module.integration.aws_cloudformation_stack_set_instance.ignore_deployment_targets[0]'
  ```
  For a pre-upgrade singleton, use `.this` as the source instead. Never import a
  second binding for the same deployment. Resume only after a no-replacement
  plan and independent inventory verification.
- `prevent_destroy` is not permanent protection in state. Removing the resource
  configuration or entire module block removes the guard. This guard also does
  not prevent external CloudFormation operations or account-removal automation.
- Do not remove the guard, edit target state by hand, or use a targeted apply to
  bypass it. Use the reviewed handoff procedure below.

### Coordinated retention and removal runbook

**Operational review required before release or use:** the local endpoint
regressions verify provider requests and state handoff only. They do not validate
real account inventory, organization automation, permissions, or integration
impact. A maintainer must review the chosen branch of this runbook for the actual
deployment. No live cloud operation is authorized by the test suite.

1. Pause scheduled plans/applies and other writers for the affected state.
   Record the exact StackSet, instance address, provider control-plane region,
   deployment regions, administrator context, organizational units, and account
   filters. Assess auto-deployment and account-removal behavior separately.
2. Decide whether to retain the deployed stacks or delete them. Obtain explicit
   approval for the integration/monitoring impact and retention choice. Do not
   infer targets from the empty imported `deployment_targets` state.
3. Prepare the desired configuration and handoff **before** forgetting state.
   If retaining the StackSet, transfer its management to a separate configuration
   that does not unconditionally create instances. In the same root state, a
   standalone `aws_cloudformation_stack_set` resource matching the existing
   StackSet is one option. Explicitly move its binding from
   `module.integration.aws_cloudformation_stack_set.this` to that resource
   address, then remove the original module configuration. Review this address
   migration independently and keep automation paused.
4. Forget only the adopted instance binding with normal locking:
   ```fish
   tofu state rm 'module.integration.aws_cloudformation_stack_set_instance.ignore_deployment_targets[0]'
   ```
   This does not delete remote stacks. Do not use `-lock=false`. State, plans,
   and generated state backups may contain secrets. Keep them in protected state
   storage, never print or commit them, and follow the approved backup-retention
   policy.
5. Confirm the original module no longer declares the forgotten instance. Merely
   removing state while leaving the module unchanged would plan recreation.
   Review a fresh plan that neither recreates instances nor changes/deletes the
   retained StackSet. Verify the remote inventory before resuming automation.
6. **Retain branch:** stop here if the intent is to leave both the StackSet
   association and deployed stacks intact outside this instance resource. If
   instead detaching instances while retaining stacks, treat detachment as a
   separate approved CloudFormation deletion operation with retention enabled.
   Do not confuse state removal with CloudFormation detachment.
7. **Delete/detach branch:** with the instance binding forgotten and its original
   configuration removed, use a separately approved CloudFormation
   `DeleteStackInstances` operation with valid `DeploymentTargets`, correct
   account filters, regions, administrator context, and an **explicit**
   `RetainStacks` choice. Review the exact request before sending it. Wait for
   completion and verify the resulting inventory and monitoring impact. Only
   then separately consider removing the StackSet itself.

The loopback test covers state removal, a separate retained-StackSet
configuration, and explicit deletion/retention requests with synthetic values.
Human operational approval remains a release gate, not a property a fake service
can establish.

### Regression verification

Run the full native suite with OpenTofu. It uses mocked providers for branch
selection and input/output wiring, including computed plan-time output values.
Terraform 1.10 defers those mocked values until apply, so its native mock-plan
semantics do not satisfy all of these OpenTofu assertions. Do not relax the
assertions to accommodate that difference.

The additional runner uses the actual provider binary against a loopback-only
CloudFormation service with fictitious values and temporary state:

```fish
python3 .github/scripts/stack_set_lifecycle.py --module modules/aws/cloudformation/stack_set --provider-version 6.0.0
python3 .github/scripts/stack_set_lifecycle.py --module modules/aws/cloudformation/stack_set --provider-version 6.75.0
python3 .github/scripts/stack_set_lifecycle.py --module modules/aws/cloudformation/stack_set --provider-version 6.75.0 --engine terraform
```

Run those commands from the repository root after installing OpenTofu. Provider
initialization may download packages. Runtime cloud requests stay on loopback.
The same cases run in the StackSet job alongside the supervised native tests.
For a version-manager wrapper that requires the real home directory, pass
`--engine-path /absolute/path/to/the/standalone/terraform` with `--engine terraform`.
The helper still uses its isolated home and sanitized subprocess environment.
Do not restore inherited credentials or configuration to make a wrapper work.

Local evidence was verified with OpenTofu 1.13.11 and AWS providers 6.0.0 and
6.75.0, and Terraform 1.10.0 with AWS provider 6.75.0. Each run exercises all nine
lifecycle scenario groups. These results
verify actual provider behavior against controlled service responses, not live
cloud behavior or approval to perform the runbook on an existing deployment.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- terraform-docs output will be input automatically below-->
<!-- terraform-docs markdown table --output-file README.md --output-mode inject .-->
<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0 |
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
| [aws_cloudformation_stack_set.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudformation_stack_set) | resource |
| [aws_cloudformation_stack_set_instance.ignore_deployment_targets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudformation_stack_set_instance) | resource |
| [aws_cloudformation_stack_set_instance.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudformation_stack_set_instance) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_account_filter_type"></a> [account\_filter\_type](#input\_account\_filter\_type) | Limit deployment targets to a specific type of account. Valid values are: DIFFERENCE, INTERSECTION, NONE, UNION. | `string` | `null` | no |
| <a name="input_accounts"></a> [accounts](#input\_accounts) | A list of AWS account IDs to deploy the stack set instances to. | `list(string)` | `null` | no |
| <a name="input_accounts_url"></a> [accounts\_url](#input\_accounts\_url) | S3 URL of a file which contains a list of accounts to deploy the stack set instances to. | `string` | `null` | no |
| <a name="input_administration_role_arn"></a> [administration\_role\_arn](#input\_administration\_role\_arn) | The ARN of the IAM role that CloudFormation assumes to perform stack operations. Must be set when using the SELF\_MANAGED permission model | `string` | `null` | no |
| <a name="input_call_as"></a> [call\_as](#input\_call\_as) | Specifies whether you are acting as an account administrator in the management account or as a delegated administrator in a member account. Valid values are: SELF, DELEGATED\_ADMIN | `string` | `"SELF"` | no |
| <a name="input_capabilities"></a> [capabilities](#input\_capabilities) | A list of capabilities that AWS CloudFormation can use. Valid values are: CAPABILITY\_IAM, CAPABILITY\_NAMED\_IAM, CAPABILITY\_AUTO\_EXPAND. | `list(string)` | `null` | no |
| <a name="input_description"></a> [description](#input\_description) | A description of the stack set. | `string` | `null` | no |
| <a name="input_enable_auto_deployment"></a> [enable\_auto\_deployment](#input\_enable\_auto\_deployment) | Whether to enable automatic deployment of stack set updates to AWS Organizations accounts that are added to the target organization or organizational unit (OU). Only available when using the SERVICE\_MANAGED permission model. | `bool` | `true` | no |
| <a name="input_enable_managed_execution"></a> [enable\_managed\_execution](#input\_enable\_managed\_execution) | Whether to enable managed execution for stack set operations. When true, Stack Sets will perform non-conflicting operations concurrently and queue conflicting operations. | `bool` | `false` | no |
| <a name="input_execution_role_name"></a> [execution\_role\_name](#input\_execution\_role\_name) | The name of the IAM role to use for the CloudFormation stack. When using the SELF\_MANAGED permission mode, this defaults to AWSCloudFormationStackSetExecutionRole. When using the SERVICE\_MANAGED permission model, this should remain null. | `string` | `null` | no |
| <a name="input_failure_tolerance_count"></a> [failure\_tolerance\_count](#input\_failure\_tolerance\_count) | The number of failed accounts per region that CloudFormation tolerates before stopping the stack set operation in that region. | `number` | `0` | no |
| <a name="input_failure_tolerance_percentage"></a> [failure\_tolerance\_percentage](#input\_failure\_tolerance\_percentage) | The percentage of failed accounts per region that CloudFormation tolerates before stopping the stack set operation in that region. | `number` | `null` | no |
| <a name="input_ignore_deployment_targets_changes"></a> [ignore\_deployment\_targets\_changes](#input\_ignore\_deployment\_targets\_changes) | Opt in to guarded adoption of an existing SERVICE\_MANAGED StackSet deployment. Ignores deployment\_targets changes and prevents planned destruction while the resource block remains configured. Target changes and removal require the documented out-of-band procedure. This does not repair missing provider state or make later replacement safe. | `bool` | `false` | no |
| <a name="input_max_concurrent_count"></a> [max\_concurrent\_count](#input\_max\_concurrent\_count) | The maximum number of accounts in which to create or update the stack set instance at the same time. | `number` | `1` | no |
| <a name="input_max_concurrent_percentage"></a> [max\_concurrent\_percentage](#input\_max\_concurrent\_percentage) | The maximum percentage of accounts in which to create or update the stack set instance at the same time. | `number` | `null` | no |
| <a name="input_name"></a> [name](#input\_name) | The name of the stack set. Must be unique in the region in which you are creating the stack set. | `string` | n/a | yes |
| <a name="input_organizational_unit_ids"></a> [organizational\_unit\_ids](#input\_organizational\_unit\_ids) | A list of organization unit IDs to deploy the stack set instances to. | `list(string)` | `null` | no |
| <a name="input_parameters"></a> [parameters](#input\_parameters) | A map of parameters to pass to the CloudFormation template. | `map(string)` | `null` | no |
| <a name="input_permission_model"></a> [permission\_model](#input\_permission\_model) | The permissions model to use to create the stack set. Valid values are: SERVICE\_MANAGED, SELF\_MANAGED | `string` | `"SERVICE_MANAGED"` | no |
| <a name="input_region_concurrency_type"></a> [region\_concurrency\_type](#input\_region\_concurrency\_type) | The concurrency type of the stack set operation. Valid values are: SEQUENTIAL, PARALLEL | `string` | `"SEQUENTIAL"` | no |
| <a name="input_region_order"></a> [region\_order](#input\_region\_order) | The order of the regions in which to create or update stack set instances. | `list(string)` | `null` | no |
| <a name="input_retain_stacks_on_account_removal"></a> [retain\_stacks\_on\_account\_removal](#input\_retain\_stacks\_on\_account\_removal) | Whether to retain stack instances in accounts that are removed from the stack set. | `bool` | `false` | no |
| <a name="input_stack_set_instance_region"></a> [stack\_set\_instance\_region](#input\_stack\_set\_instance\_region) | The AWS region in which to create the stack set instances. When null, the provider's configured region is used. This is useful when the StackSet control-plane region differs from the instance deployment region (for example, the StackSet is managed in us-east-1 but instances should be deployed in us-west-2). Maps to the non-deprecated stack\_set\_instance\_region argument introduced in provider v6.0.0 (the successor to the deprecated region argument). Note: this argument is ForceNew — changing it on an existing deployment will destroy and re-create the stack instances. | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | A map of tags to assign to the stack. | `map(string)` | `{}` | no |
| <a name="input_template_body"></a> [template\_body](#input\_template\_body) | Structure containing the template body with a minimum length of 1 byte and a maximum length of 51,200 bytes. Conflicts with 'template\_url' parameter. | `string` | `null` | no |
| <a name="input_template_url"></a> [template\_url](#input\_template\_url) | URL of the CloudFormation template. Conflicts with 'template\_body' parameter. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | The ARN of the stack set. |
| <a name="output_id"></a> [id](#output\_id) | The unique ID of the stack set. |
| <a name="output_name"></a> [name](#output\_name) | The name of the stack set. |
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
