# Spec: Scheduler cannot plan with a computed external role ARN
**Issue:** #585
**Status:** Draft — pending CODEOWNERS review
**Owners:** @zachreborn @Jakeasaurus
**Type:** Bug fix

## 1. Background
[Issue #585](https://github.com/zachreborn/terraform-modules/issues/585)
reports an initial-plan failure in `modules/aws/eventbridge_scheduler` on
release `v18.0.0`, also present on `main`. The reported toolchain is OpenTofu
1.13.3 with `hashicorp/aws` 6.66.0. The triage comment confirms this is distinct
from the original module introduction in #501.

The module infers internal role creation from whether `target_role_arn` is
null. A caller creating an external role in the same configuration can supply
an ARN whose value, including its nullness, remains unknown until apply.
That makes the creation decision unknown at all five conditional counts:
three AWS context data sources and two composed IAM modules. Planning fails
with `Invalid count argument` before ordinary dependency ordering can help.
Existing literal-ARN mocks do not reproduce this failure.

Separate the plan-known creation decision from the potentially computed role
identity, while preserving automatic selection for existing known-input
callers. The external-role path must plan without internal IAM resources or
AWS context lookups and forward the supplied identity unchanged.

Provider references consulted:
- [Official AWS provider Scheduler schema](https://github.com/hashicorp/terraform-provider-aws/blob/main/internal/service/scheduler/schedule.go).
- [Scheduler resource documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/scheduler_schedule).
- [OpenTofu native testing reference](https://opentofu.org/docs/cli/commands/test/).

The existing Scheduler target requires a role ARN; this fix changes module
control flow, not that provider interface or any AWS permissions.

## 2. Non-goals
- No new service module, schedule-group management, target provisioning,
  schedule fan-out interface, or changes to target parameter schemas.
- No IAM module refactor, inline cross-domain IAM resources, permission
  broadening, trust-policy changes, or new security suppressions.
- No automatic inference of whether an unknown ARN will eventually be null.
  Callers with computed external identities must select explicit external mode.
- No targeted/excluded resources, staged deployment, caller-side ARN
  construction requirement, added ordering-only dependencies, or live AWS apply.
- No release publication from this specification PR; the reviewed fix follows
  the normal implementation and release gates.

## 3. Affected module path(s)
- `modules/aws/eventbridge_scheduler/` (existing): later implementation changes
  `variables.tf`, `main.tf`, input-related output descriptions in `outputs.tf`,
  `README.md`, and native tests.
- `modules/aws/eventbridge_scheduler/tests/fixtures/computed_external_role/`
  (new, test-only composition fixture described in § 8), and
  `tests/assert_role_selection.py` beneath the Scheduler module (new,
  test-evidence verifier).
- `modules/aws/iam/role/` and `modules/aws/iam/policy/` remain unchanged
  dependencies.
- This specification PR adds only
  `.github/specs/issue-585-scheduler-computed-role-arn.md`. All module changes
  above belong to the subsequent implementation PR.

## 4. Proposed design
**Signatures and behavior contracts only — no full implementations.**
Retain the existing four-file module layout and `tests/` convention.

### `variables.tf`
- Add `create_target_role`: type `bool`, default `null`, nullable.
  Description: "(Optional) Override creation of the internal invoke role and
  policy. Set false when supplying an external target_role_arn, including an
  ARN computed during the same apply. Set true to create the role and require
  target_role_arn to be null. Null preserves automatic selection for known
  target_role_arn values. An explicit override must be known during planning."
- Retain `target_role_arn`: type `string`, default `null`, nullable.
  Update its description to identify it as the external invoke role identity,
  required in explicit external mode and prohibited in explicit internal mode.
  Document that an unknown ARN requires `create_target_role = false`.
  Preserve its existing optional ARN-format validation unchanged.
- No other variable names, types, defaults, or validation rules change.
  Created-role inputs continue to be ignored for role provisioning in external
  mode; existing independent variable validations still apply.
- Do not add cross-variable `validation` blocks: use the resource preconditions
  below to retain the existing Terraform language floor.

### Role-selection and diagnostic contract
- Override omitted or explicitly null, ARN known null: create the internal role.
- Override omitted or explicitly null, ARN known non-null: use the external role.
- Override false, ARN known non-null: use the external role.
- Override false, ARN unknown: use external mode immediately; do not wait for
  the ARN to resolve to decide any instance count.
- Override false, ARN known null: reject with
  `target_role_arn must be provided when create_target_role is false.`
- Override true, ARN known null: create the internal role.
- Override true, ARN known non-null: reject with
  `target_role_arn must be null when create_target_role is true.`
- Override true, ARN unknown: internal cardinality is known; defer the
  contradictory-input precondition until the ARN resolves. Null is accepted;
  non-null fails with the same explicit-internal diagnostic.
- Null override and an ARN with unknown nullness retain the legacy inference
  limitation; document explicit external mode as the supported interface.
  An unknown override is not a plan-known choice and is outside this guarantee.

Known invalid combinations fail at plan time. When identity-dependent checks
cannot yet be evaluated, defer those checks without changing counts. An
external identity that resolves to null must fail before scheduling, not
silently select an internal role.

### `outputs.tf`
No outputs are added, removed, renamed, or structurally changed. Output types
below describe inferred values, not new output type declarations:
- `arn` (`string`): provider-returned schedule ARN.
- `id` (`string`): provider-returned schedule ID; retain its current value
  unchanged rather than deriving an ID from the name.
- `name` (`string`): resolved schedule name, including generated names.
- `group_name` (`string`): effective schedule group.
- `state` (`string`): effective schedule state.
- `schedule_expression` (`string`): applied schedule expression.
- `schedule_expression_timezone` (`string`): applied expression timezone.
- `target_arn` (`string`): target ARN from the schedule target block.
- `target_role_arn` (`string`): effective invoke role ARN, forwarded unchanged
  from the external input or the composed role output.
- `target_role_created` (`bool`): effective creation decision; false must be
  known at plan time for explicit external mode even if the ARN is unknown.
- `target_role_name` (nullable `string`): composed role name in internal mode,
  otherwise null.
- `target_invoke_policy_arn` (nullable `string`): composed policy ARN in internal
  mode, otherwise null.
- `target_assume_role_policy_json` (nullable `string`): generated trust document
  in internal mode, otherwise null.
- `target_invoke_policy_json` (nullable `string`): generated invoke document in
  internal mode, otherwise null.

Descriptions referring only to the presence/absence of `target_role_arn` must
instead describe the effective role mode. External-mode nullable outputs are
known null during planning, not unknown placeholders.

### `main.tf`
Preserve these block signatures and addresses:
- `data "aws_caller_identity" "current"`.
- `data "aws_partition" "current"`.
- `data "aws_region" "current"`.
- `module "target_invoke_policy"`, source `../iam/policy`.
- `module "target_role"`, source `../iam/role`.
- `resource "aws_scheduler_schedule" "this"`.

Keep `local.create_target_role` as the single effective decision: a non-null
explicit override takes precedence; only null invokes the legacy ARN-nullness
inference. All five blocks above except the schedule retain conditional
zero-or-one `count`, driven only by that effective decision. Preserve `[0]`
addresses for internal instances; the schedule remains uncounted. Do not add
new production blocks or replace counted blocks with a different addressing
scheme.

Use that same decision for trust/invoke JSON generation, role selection,
creation-related outputs, the named-schedule SourceArn branch, and existing
P3 action-derivation enforcement. In external mode, ECS/universal targets do
not require internal invoke-policy actions. Preserve all other preconditions,
target dynamic blocks, action derivation, additional policy attachments, and
DLQ permissions.

Add two lifecycle preconditions on `aws_scheduler_schedule.this`, one for each
explicit-mode invalid combination and diagnostic in the contract above.
They must tolerate unknown identities without changing resource cardinality.
No new variable validation is planned.

Composition remains policy output ARN into the role's policy attachments,
role output ARN into schedule `target.role_arn`, and generated JSON into the
corresponding child inputs. Internal tags retain the repository merge pattern
`merge(tomap({ Name = local.schedule_name_label }), var.tags)`; schedules still
have no tags argument. Preserve the current absence of lifecycle ignores:
nothing here requires the EC2-specific AMI/user-data ignore pattern.

Retain `required_version >= 1.3.0` and `hashicorp/aws >= 6.14.0`.
Nullable inputs, conditional expressions, and lifecycle preconditions add no
newer production language or provider requirement. Native test tooling has
its own version needs and must not inflate the module's runtime floor.

## 5. Breaking-change assessment
- Breaking: **no**. The new input is optional and defaults to null.
- Existing known-null/known-external-ARN callers retain their creation choices,
  resource/module addresses, defaults, permissions, and output values.
- No state migration, import, replacement, or moved blocks are needed when the
  effective mode is unchanged. Selecting a different mode intentionally changes
  managed IAM ownership and is not promised to be a no-op.
- Computed-ARN consumers adopt `create_target_role = false` alongside the
  existing ARN reference. No account-specific identifier construction is needed.
- Plan for a `fix:` implementation PR and the normal repo-wide PATCH release
  contribution. Release-please computes the final `vMAJOR.MINOR.PATCH` version;
  a maintainer reviews/merges its Release PR. No per-module tag or bypass of
  review gates is introduced. This spec alone does not publish the fix.

## 6. Checkov / tfsec considerations
- New suppressions: **none**.
- Existing suppressions affected: **none**. Do not change `.checkov.yaml` or
  existing inline `#tfsec:ignore:<check>` annotations.
- Preserve least-privilege invoke resource/action scopes, the Scheduler service
  principal, SourceAccount protection, and existing SourceArn behavior.
  Explicit external mode does not create, attach, or widen IAM policies.

## 7. terraform-docs impact
**Yes**, the later implementation changes the generated
`<!-- BEGIN_TF_DOCS -->` block in
`modules/aws/eventbridge_scheduler/README.md`: add the nullable bool input and
refresh the external-role input and mode-related output descriptions. Resource,
module, and provider inventories remain unchanged.

Update the handwritten caller-supplied-role example to pair
`create_target_role = false` with a same-configuration IAM module ARN reference.
Explain true/false/null behavior, both invalid explicit combinations, plan-known
override requirements, legacy unknown-ARN limitations, and unchanged default
internal-role behavior. Clarify that dependencies may be created in the same
apply, rather than implying that role pre-creation is required.

Regenerate with
`terraform-docs markdown table --output-file README.md --output-mode inject modules/aws/eventbridge_scheduler`
and commit the generated result in the implementation PR; CI verifies but does
not repair it. This spec-only PR does not regenerate module documentation.

## 8. Testing
### Execution and conventions
The implementation must pass:
- `tofu -chdir=modules/aws/eventbridge_scheduler init -backend=false`.
- `tofu -chdir=modules/aws/eventbridge_scheduler validate`.
- `tofu fmt -check -diff -recursive`.
- `tofu -chdir=modules/aws/eventbridge_scheduler test`.
- `checkov -d modules/aws/eventbridge_scheduler` with no new suppression.
- The repository's supervised native-test runner after installing the
  hash-locked dependencies in `.github/scripts/requirements.txt`:
  `python3 .github/scripts/run_opentofu_tests.py --module modules/aws/eventbridge_scheduler`.
- Terraform initialization/validation and compatible native-test execution
  with a mocking-capable Terraform version, in addition to OpenTofu coverage.
  Include the reported OpenTofu 1.13.3/AWS 6.66.0 combination in regression
  verification, and validate the production configuration at its declared
  minimum supported language/provider versions.

Use `modules/module_template/tests/` scaffolding and the `mock_provider`,
`run`, `expect_failures`, and value-specific wiring style in
`modules/aws/organizations/tests/`. Mock all AWS access. Retain every existing
Scheduler test and assertion. Keep each test file at or below 20
`expect_failures` declarations; use independent static shards of approximately
10 negative runs. Keep dependent plan/apply fixture runs together.

### Mode and count matrix: `tests/role_selection.tftest.hcl`
Add named native `run` cases with otherwise valid name, schedule expression,
and target inputs:
1. `legacy_internal_baseline`: omit both role inputs. A normal plan succeeds;
   all five conditional instance collections have length one, the role-created
   output is true, and the schedule receives the composed role ARN.
2. `explicit_null_internal`: explicitly null override and null ARN reproduce
   case 1, proving null is not coerced to false.
3. `legacy_external_literal`: omit override and supply a valid literal ARN.
   All five collections have length zero, target and output role ARNs equal
   the input, role-created is false, and all four created-only nullable outputs
   are null.
4. `explicit_null_external`: null override and known external ARN reproduce
   case 3, exercising the other legacy-inference branch.
5. `explicit_internal`: true override and null ARN reproduce internal mode,
   including counts, composition, and output values.
6. `explicit_external_literal`: false override and known ARN reproduce external
   mode, including exact ARN pass-through and all five zero counts.
7. `explicit_external_ecs` and `explicit_external_universal`: false override
   with corresponding targets and an external ARN succeeds without internal
   action overrides; P3 does not demand policy actions in external mode.

These cases cover both branches of each of the five counts, the explicit
override versus fallback decision, both explicit boolean values, and all
mode-dependent policy/role/output branches. Known internal policy assertions
must use realistic deterministic mock ARNs, not random mock strings.

### New preconditions: `tests/role_selection_validation.tftest.hcl`
- `rejects_external_without_arn`: false override and null ARN;
  `expect_failures = [aws_scheduler_schedule.this]`; verify the external-mode
  diagnostic from § 4.
- `rejects_internal_with_external_arn`: true override and valid external ARN;
  the same resource-level expected failure and the explicit-internal diagnostic.

Use the Scheduler module as the native test root for these negative runs so
its resource is directly checkable by `expect_failures`. Each run has exactly
one invalid combination so the expected failure identifies the intended check;
verify the corresponding precondition declares the exact diagnostic in § 4.
The computed external success case below proves that the same missing-input
check accepts a deferred, valid identity without blocking the first plan.

There are **no new variable `validation` rules**. Preserve the existing
`expect_failures = [var.<name>]` coverage across `validation*.tftest.hcl` for
every existing rule: name/prefix/group syntax and length, description length,
expression syntax, timezone, timestamps, enums, ARN inputs, all three flexible
window rules, both retry bounds, all five ECS rules, EventBridge detail length,
Kinesis partition length, SageMaker parameter count, session duration, actions,
policy resources, and additional policy ARNs.

Complete distinct failure paths not already represented: empty/oversized
name-prefix and group-name inputs, empty name, flexible window below one,
retry event age above 86400, retry attempts below zero, ECS task count below
one, Kinesis key above 256 characters, session duration above 43200, and empty
policy resources. Retain separate cases for malformed ARNs versus empty lists.
Each case must expect the relevant variable, not a broad provider failure.
Preserve P1–P4 failure cases, including ECS/universal missing actions in internal
mode; add equal start/end timestamps for P4's strict ordering requirement.

### Genuine unknown identity: `tests/computed_external_role.tftest.hcl`
Add a test-only local composition fixture under
`tests/fixtures/computed_external_role/`, loaded through native `run.module`.
It must pass a provider-computed string with unknown nullness into the real
Scheduler module with `create_target_role = false`, on fresh state.

A concrete portable fixture uses an unmocked built-in
`terraform_data.external_role_identity`: its input is a synthetic valid role
ARN and only its computed `output` supplies the Scheduler input. Do not use
its known `input` in place of its computed output. Expose fixture outputs
`external_role_arn` (computed identity, string) and `schedule` (the Scheduler
module's public output object). Observe the private schedule target in verbose
plan/state JSON, not through an added production output.
The built-in resource remains real and engine-evaluated; mock only AWS. Do not
override the built-in computed output or the Scheduler/IAM modules. No
production output is added merely for test observation.

- `computed_external_initial_plan` (`command = plan`): succeeds with no prior
  apply. Assert known false `target_role_created` and known null created-only
  outputs. Capture machine-readable verbose plan evidence that both the
  fixture identity output and the schedule's `target[0].role_arn` have unknown
  markers, and that no internal role/policy or conditional AWS data-source
  instances occur below the Scheduler module. Absence of a known value alone
  is insufficient; check the explicit unknown metadata and address inventory.
- `computed_external_wiring` (offline `command = apply` of the same fixture):
  assert exact equality of the resolved computed identity, schedule target role,
  and `target_role_arn`; verify false creation and null created-only outputs.
  The first plan must independently succeed before this run. No live AWS
  infrastructure is created by the mocked apply.
- Include a regression sensitivity check in implementation verification:
  restoring the old ARN-derived creation decision must make this same
  initial-plan case fail at conditional counts while the fixture input remains
  genuinely unknown. Do not commit that intentional regression.

Native plan assertions cover values that are actually known at that phase;
unknown-marker checks use machine-readable plan evidence rather than pretending
that equality of two unknown strings is an evaluable native assertion.
Add `tests/assert_role_selection.py` with CLI signature
`--test-output <json-lines-file>`; it reads OpenTofu's verbose native-test JSON,
identifies runs by name, and exits nonzero on missing records or mismatches.
Its checks cover the `test_plan` unknown metadata/address inventory and the
`test_state` resolved target value described above. Also check the mode matrix
and child-resource wiring below in the corresponding run records. It must not
need credentials, execute cloud operations, or treat absent evidence as success.

Verification runs
`tofu -chdir=modules/aws/eventbridge_scheduler test -json -verbose` with stdout
captured to a temporary JSON-lines file, checks that command's exit status,
then passes that file to the verifier. Both commands must pass alongside the
normal native suite. The implementation PR must include this automated
verification result. This fixture exercises real dependency/unknown propagation,
not a literal-ARN substitute for the regression.

### Composition, outputs, and unchanged branches
Extend `tests/iam_role.tftest.hcl` with explicit-internal counterparts to the
legacy wiring cases. Prove exact values for:
- Generated trust JSON into the IAM role's trust input.
- Generated invoke JSON into the IAM policy's policy input.
- Generated policy ARN plus every additional policy ARN into role attachments.
- Role ARN into the schedule target and the role-ARN output.
- Explicit role name, path, permissions boundary, max session duration, and
  merged Name/caller tags into the corresponding child resources/inputs.

Use native assertions for root resources and public child outputs. For private
child resources, the evidence verifier inspects their actual planned/state
attributes under `module.target_role[0]` and
`module.target_invoke_policy[0]`, including attachment instances. Do not attempt
unsupported HCL traversal into child internals, replace child modules with fixed
outputs, or infer correct input wiring solely from a non-null output.

Retain/add named and generated role-name cases, explicit/default policy actions
and resources, each derivable service action, default/custom schedule groups,
name/name-prefix trust branches, and DLQ absent/present policy statements.
Assert SourceAccount, conditional SourceArn, exact invoke actions/resources,
and no wildcard broadening.

Preserve `main.tftest.hcl` and `target.tftest.hcl` coverage and fill absent sides:
each optional target block absent/present; ECS strategy/constraint/placement
lists empty/populated and network object absent/present; SageMaker parameter
list empty/populated; retry policy absent/present; flexible window OFF/FLEXIBLE.
Use valid minimal ECS and SageMaker cases for empty nested collections.

Across these runs assert every output in § 4 against exact configured or
deterministic provider-returned values: schedule ARN/ID, resolved name, group,
state, expression/timezone, target ARN, role ARN/name, creation flag, policy ARN,
and decoded trust/invoke JSON. In particular strengthen role-name coverage from
non-nullness to the expected child result. Test generated schedule names after
mocked apply when needed to assert their resolved value. Preserve existing
assertions; do not skip cases, mock away the behavior under test, or relax
conditions to obtain a passing suite.

## 9. Open questions
- None. The nullable override, compatibility behavior, diagnostic ownership,
  unknown-value contract, and scope of release follow-up are fixed by this
  specification. CODEOWNERS review remains required before implementation.

## 10. Acceptance criteria
1. A fresh initial plan succeeds in explicit external mode with a genuinely
   unknown-until-apply role ARN and ordinary graph dependencies.
2. External mode creates zero internal invoke-role/policy instances and zero
   conditional AWS context data-source instances. It forwards the supplied
   identity unchanged to the real schedule target and public role-ARN output.
3. Tests prove unknown metadata in the first plan, exact resolved wiring in
   offline execution, and regression sensitivity to the original decision.
   No known mocked ARN substitutes for the identity under test.
4. Default internal mode, legacy known-external mode, null fallback, and
   explicit true/false modes meet the § 4 contract. Mode-related outputs are
   correct even when external identity resolution is deferred.
5. Missing or contradictory inputs produce the specified plan-time or deferred
   precondition diagnostics, never a count failure for a valid explicit choice
   or silent internal-role fallback.
6. Existing addresses, permissions, trust restrictions, defaults, and applicable
   assertions remain intact. No inline IAM, forced staged deployment,
   caller-constructed ARN requirement, or security suppression is introduced.
7. Native baseline, validation, conditional branch, meaningful output, and
   composition wiring tests satisfy `AGENTS.md` § 6; formatting, initialization,
   validation, docs verification, and applicable security checks pass.
8. Handwritten and generated documentation explain the override and legacy
   fallback, including a same-configuration external-role composition example.
9. The later implementation follows normal review gates and contributes a
   repo-wide PATCH fix through release-please. A maintainer-reviewed release
   must be published before downstream users can pin the released fix; this
   spec PR neither publishes a release nor deploys infrastructure.
