# Spec: guarded adoption of existing SERVICE_MANAGED StackSet instances
**Issue:** #318
**Status:** Implementation under review, local provider verification delivered, operational approval remains required
**Owners:** @zachreborn @Jakeasaurus
**Type:** Feature with a breaking tool-version requirement

## 1. Background
`modules/aws/cloudformation/stack_set` creates a StackSet and one
`aws_cloudformation_stack_set_instance.this`. The instance receives `accounts`,
`account_filter_type`, `accounts_url`, and `organizational_unit_ids` through its
`deployment_targets` block. Issue #314 already added `stack_set_instance_region`.

Importing an existing SERVICE_MANAGED deployment leaves `deployment_targets`
empty in provider state. The provider's organizational-unit read path uses
`ListStackInstances`, not `DescribeStackInstance`, and does not reconstruct this
block. Since `deployment_targets` is ForceNew, the next plan proposes replacement
when it compares that empty state with the caller's configured targets.

This matters for existing organization-wide integrations, where replacement
could delete account stacks and interrupt monitoring. The import gap still exists
in provider 6.0.0 and current upstream. It has not been resolved by subsequent
changes to this repository.

### A clean plan does not establish a working lifecycle
The provider also uses `deployment_targets` from state when deleting instances.
If it is empty, the delete path passes the identifier's account-or-organization
component through `Accounts`. An organization root or organizational unit
identifier is not a valid twelve-digit account number. Ignoring the block can
therefore hide the replacement diff while leaving deletion/replacement broken.

References:
- [Provider 6.0.0 read path](https://github.com/hashicorp/terraform-provider-aws/blob/v6.0.0/internal/service/cloudformation/stack_set_instance.go#L316-L374).
- [Provider 6.0.0 delete path](https://github.com/hashicorp/terraform-provider-aws/blob/v6.0.0/internal/service/cloudformation/stack_set_instance.go#L422-L451).
- [Provider source, current upstream](https://github.com/hashicorp/terraform-provider-aws/blob/main/internal/service/cloudformation/stack_set_instance.go).
- [DeleteStackInstances request requirements](https://docs.aws.amazon.com/AWSCloudFormation/latest/APIReference/API_DeleteStackInstances.html).

The design below is a **guarded adoption workaround**, not a provider fix or a
promise of full deployment-target lifecycle management. The implementation must
not ship until the verification and removal gates in sections 8–10 are met.

## 2. Non-goals
- The specification revision in #319 delivered baseline regressions only.
  That historical revision scope does not prohibit the later implementation
  explicitly described in sections 3–10 and authorized by the maintainer.
- No change to the StackSet resource, its template validation, or its outputs.
- No new instance outputs, map-based interface, or unrelated provider coverage.
- No automatic import or automatic selection based on the permission model.
- No automatic target reconciliation or provider-driven deletion/replacement of
  an adopted instance with missing deployment targets.
- No promise that `prevent_destroy` protects a resource after its configuration
  or entire module block has been removed.

## 3. Affected module path(s)
The implementation updates `modules/aws/cloudformation/stack_set/`:
- `variables.tf`: add the explicit adoption flag.
- `main.tf`: gated instance resources, static lifecycle guards, permanent moved
  block, and the corrected minimum tool version with an explanatory comment.
- `README.md`: prerequisites, import examples, lifecycle limitations, a reviewed
  removal runbook, migration notes, and regenerated terraform-docs.
- `tests/main.tftest.hcl`: index existing instance references without removing or
  weakening any assertions.
- `tests/validation.tftest.hcl`: preserve every existing validation case.
- `tests/adoption_baseline.tftest.hcl`: preserve and migrate the baseline
  regressions added with this revision.
- Additional offline state-migration/lifecycle fixtures and their automated
  runner as needed. The implementation must wire them into continuous
  integration, not leave them as unexecuted examples.

## 4. Proposed design
**Signatures only, not a full implementation.**

### `variables.tf`
Add `ignore_deployment_targets_changes` with:
- Type `bool`, default `false`, and `nullable = false`.
- Description: "Opt in to guarded adoption of an existing SERVICE_MANAGED
  StackSet deployment. Ignores deployment_targets changes and prevents planned
  destruction while the resource block remains configured. Target changes and
  removal require the documented out-of-band procedure. This does not repair
  missing provider state or make later replacement safe."

Supported adoption requires an existing SERVICE_MANAGED deployment. The flag is
not a general-purpose lifecycle switch and does not auto-detect imports.

### `outputs.tf`
Unchanged. Existing outputs expose only the StackSet's `arn`, `name`, and `id`.

### `main.tf`
`lifecycle.ignore_changes` requires a static attribute list, so the issue's
variable-dependent expression is invalid. Use two count-gated resources with
identical provider arguments and deployment-target wiring:
- `aws_cloudformation_stack_set_instance.this`: count is `0` when the flag is
  true and `1` otherwise. Default behavior remains unchanged.
- `aws_cloudformation_stack_set_instance.ignore_deployment_targets`: inverse
  count, with both static lifecycle settings:
  ```hcl
  lifecycle {
    ignore_changes  = [deployment_targets]
    prevent_destroy = true
  }
  ```
- Keep `aws_cloudformation_stack_set.this` unchanged.
- Keep a permanent `moved` block from
  `aws_cloudformation_stack_set_instance.this` to
  `aws_cloudformation_stack_set_instance.this[0]`.
- Set `required_version = ">= 1.9.0"` with a comment that the existing
  `template_body` validation references `template_url`. Both Terraform and
  OpenTofu first supported cross-input validation in 1.9.0. This corrects the
  spec revision's proposed 1.1.0 floor, which only accounted for moved blocks.
  Keep `hashicorp/aws >= 6.0.0` unless implementation research identifies a
  genuinely newer requirement.

An explicit moved block documents the address migration. Adding count to a
singleton can also trigger an implicit move to index zero, so the old claim that
count alone necessarily destroys the resource is incorrect. Verify the actual
plan rather than relying on either assumption.

References:
- [Lifecycle rules and removal limitations](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle).
- [Refactoring requirements and implicit count moves](https://developer.hashicorp.com/terraform/language/modules/develop/refactoring).
- [Terraform 1.9 cross-input validation](https://github.com/hashicorp/terraform/blob/v1.9.0/CHANGELOG.md).
- [OpenTofu 1.9 cross-input validation](https://github.com/opentofu/opentofu/blob/v1.9.0/CHANGELOG.md).

### Adoption workflow
Before import, match the existing StackSet configuration, import the StackSet
itself if not already managed, and confirm the provider's control-plane region,
`stack_set_instance_region`, `call_as`, and actual target inventory. Set the flag
to true **before** importing the instance. Do not apply a proposed creation
against the existing deployment.

Use OpenTofu by default. Terraform accepts the same import identifier syntax.
Quote indexed addresses so shell globbing, including fish globbing, cannot
interpret `[0]`. Examples use fictitious deployment names and target identifiers:

```fish
tofu import 'module.integration.aws_cloudformation_stack_set_instance.ignore_deployment_targets[0]' 'example-integration,r-abcd,us-west-2'
```

For multiple organizational units, separate their identifiers with `/`:

```fish
tofu import 'module.integration.aws_cloudformation_stack_set_instance.ignore_deployment_targets[0]' 'example-integration,ou-abcd-11111111/ou-abcd-22222222,us-west-2'
```

For a delegated administrator, set `call_as = "DELEGATED_ADMIN"` in the module
and append `,DELEGATED_ADMIN` to the identifier:

```fish
tofu import 'module.integration.aws_cloudformation_stack_set_instance.ignore_deployment_targets[0]' 'example-integration,ou-abcd-11111111/ou-abcd-22222222,us-west-2,DELEGATED_ADMIN'
```

There is no Terraform/OpenTofu import `--call-as` option. The general provider
also accepts account-number imports, but an account-scoped import is not a
substitute for adopting this module's organization-targeted deployment.

After import, inspect a read-only plan and verify the real account/region
inventory independently. A clean plan, or empty computed summaries for a root
identifier, does not prove every intended account is represented.

Reference: [provider import formats](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudformation_stack_set_instance#import).

### Target changes, mode changes, and removal
- While opted in, changes to all four targeting inputs are ignored. Do not
  describe them as reconciled or drift-detected.
- The static `prevent_destroy` must reject destroy/replacement plans while its
  resource block remains present, including a toggle back to false. Confirm
  this with a failing-plan regression, not a mocked successful delete.
- Turning the flag on for an already-managed default-path resource does not
  automatically move it to the adoption address. Never apply that address
  change blindly. Document explicit, reviewed state-address migration and
  require a subsequent no-replacement plan if supporting this workflow.
- Moving addresses alone does not reconstruct missing deployment targets.
  Turning the flag off is **not** a supported way to restore management or
  perform target replacement for an imported empty-target instance.
- `prevent_destroy` is not persisted as a universal state-level safeguard.
  Removing the resource/module configuration removes its protection. The
  README must warn callers before any removal instructions.

The implementation README must provide a reviewed, verified out-of-band runbook:
1. Pause automation and concurrent applies. Identify the exact deployment,
   accounts, regions, permissions, and any auto-deployment behavior.
2. Choose explicitly between leaving remote stacks intact and deleting them.
   Review retention and integration impact before any cloud operation.
3. With configuration and state changes coordinated, forget only the adopted
   instance address using `tofu state rm` under normal state locking. This
   forgets the binding, not the remote stacks. Do not print or commit state,
   plan files, or backups, which may contain secrets.
4. Prevent recreation before resuming applies. This module always configures an
   instance, so forgetting it while leaving the module unchanged is not a
   completed removal procedure. Remove the module only if StackSet teardown is
   intended and separately reviewed. If retaining the StackSet, hand its
   management to an appropriate configuration with explicit state migration.
5. If deletion is intended, use a separately approved CloudFormation operation
   with valid `DeploymentTargets` and an explicit retention choice. Verify
   completion and inventory before removing/managing the StackSet itself.

These are runbook requirements, not a claim that this revision has verified a
production removal procedure. No live cloud operation is authorized by the spec.

## 5. Breaking-change assessment
- **Breaking: yes for tool versions below 1.9.0.** Correcting the declared
  minimum must be included in the implementation's breaking-change/release notes.
  Existing cross-input validation already needs Terraform/OpenTofu 1.9.0,
  regardless of the moved block. Preserve that validation behavior.
- With default false and unchanged inputs, compatible toolchains must show no
  remote create/update/delete actions after the address migration. A plan may
  report the address move, so do not promise literally no plan output.
- Existing callers do not opt into adoption automatically. The new path has
  deliberately restricted destruction and target-management semantics.
- The spec-only revision in #319 changed no production `.tf` files or tool
  constraints. The subsequent implementation makes the changes above.

## 6. Checkov / tfsec considerations
- No new suppressions are proposed. Verify scans against the eventual
  implementation rather than treating duplication as proof of scan success.
- Preserve existing policy exceptions.
- The destruction guard reduces accidental operations but is not a fix for the
  provider's missing state or for configuration removal.

## 7. terraform-docs impact
The implementation must regenerate `README.md` locally:
- Requirements: Terraform/OpenTofu minimum becomes `>= 1.9.0`.
- Inputs: add the boolean flag, default false, with lifecycle limitations.
- Resources: add the adoption resource.
- Outputs: unchanged.

No generated documentation changes are needed for baseline tests alone.

## 8. Testing
### Coverage delivered with this specification revision
`tests/adoption_baseline.tftest.hcl` uses mocked providers and plan-only runs
against the current module. It characterizes root targeting, unordered multiple
unit targets, account filtering, accounts URL wiring, delegated administrator
propagation, and explicit deployment-region wiring.
These baseline tests do **not** exercise import, the adoption branch, provider read or
delete calls, moved state, or destruction guards.
The implementation's separate loopback runner verifies deployment-region
independence against real provider requests.

### Required implementation regressions
- Update **every** singleton instance assertion in existing and new tests to the
  indexed default path. Preserve all run blocks, assertions, and validation cases.
- Test omitted flag, explicit false, and true. Assert exactly one active resource
  in each case and identical wiring for `call_as`, name, deployment region, and
  all four target fields. Check meaningful StackSet outputs in both branches.
- Add an offline legacy-state upgrade fixture. Assert plan action lists contain
  no remote changes and the instance migrates to `.this[0]`.
- Add a separate synthetic imported-state fixture with empty targets. Assert
  default-path replacement is reproduced and the adoption path removes that
  replacement without populating fictional target state.
- From adoption state, assert destroy, a ForceNew region/name change, and
  switching the flag to false fail with the specific `prevent_destroy`
  diagnostic. Check the nonzero plan status and diagnostic through a command
  harness. Do not misuse native `expect_failures` for arbitrary lifecycle errors.
- Synthetic state and plans must use fictitious values, isolated temporary
  backends, and no credentials. Discard temporary state without attempting a
  mocked destroy of a protected fixture. Do not weaken the guard for test cleanup.
- Native mocks validate module wiring, not the provider's service calls. Require
  a provider-level reproduction using a local fake service endpoint or an
  explicitly authorized disposable deployment to verify the import/read/delete
  limitation and the proposed runbook at the minimum and selected provider
  versions. Record exact versions, diagnostics, and sanitized results. This is a
  release gate, not an implicit authorization for real cloud tests.
- Keep all normal automated tests offline. Wire offline regression commands into
  the existing workflow, preserving the supervised per-file runner and its
  negative-case budget. Never weaken tests or skip cases to obtain a pass.

Validation for the module uses backend-disabled initialization, `tofu validate`,
`tofu fmt -check -diff -recursive`, and
`.github/scripts/run_opentofu_tests.py --module modules/aws/cloudformation/stack_set`
with its hash-locked dependencies. The implementation also requires fresh
terraform-docs and no new Checkov findings.

## 9. Open questions and approval gates
- The maintainer authorized implementation after reviewing the issue comments.
  Review must still accept the restricted adoption contract and the corrected
  Terraform/OpenTofu 1.9.0 minimum before merge and release.
- `.github/scripts/stack_set_lifecycle.py` now provides reproducible local
  evidence with real AWS providers 6.0.0 and 6.75.0 on OpenTofu 1.13.11.
  Terraform 1.10.0 with provider 6.75.0 also passes the same local scenarios.
  All nine scenario groups pass, including the missing-state delete failure,
  guarded plans, legacy migration, and coordinated state handoff.
  The helper persists an independent imported StackSet operation-preferences
  setting before importing instances. It does not claim the entire module
  plans cleanly immediately after separately importing the StackSet.
- The README contains the coordinated removal/retention runbook. Local fake
  endpoint results do not establish real account inventory, organization
  automation behavior, or human operational approval. Review of that runbook
  remains a release gate even when every automated test passes.
- If the verified workflow cannot meet these constraints, stop and revise this
  spec or pursue an upstream provider fix. Do not ship an unguarded ignore-only
  workaround or claim that manual state editing fixes the provider.

## 10. Acceptance criteria
1. Add the non-null boolean flag with default false and the guarded-adoption
   description in section 4. Preserve default behavior and existing outputs.
2. Implement complementary count gates with equivalent provider arguments.
   The adoption resource must have both static `ignore_changes` and
   `prevent_destroy`. Do not condition lifecycle settings on variables.
3. Keep the explicit moved block, require Terraform/OpenTofu >= 1.9.0 with the reason
   documented, and publish the compatibility break.
4. Prove no remote changes for existing default-path state and prove a clean
   adoption plan for imported empty-target state without masking its contents.
5. Preserve all existing coverage, add both branch/wiring cases, and automate
   the migration, synthetic import, and guard-failure regressions in section 8.
6. Document quoted import addresses, root and slash-separated multiple-unit
   identifiers, the fourth delegated-administrator identifier component, and
   prerequisites for adopting the StackSet itself.
7. Document ignored target changes, address-migration hazards, missing-state
   limitations, configuration-removal bypass of the guard, and the unsupported
   toggle-off path.
8. Obtain provider-level evidence and a reviewed removal/retention runbook before
   releasing the implementation. A clean plan alone is not acceptance evidence.
9. Pass validation, formatting, supervised offline tests, documentation
   generation, and security checks without weakening assertions or guards.
