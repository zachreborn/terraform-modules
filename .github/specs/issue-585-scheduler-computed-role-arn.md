# Spec: Explicit Scheduler execution-role ownership
**Issue:** #585
**Status:** Revised design approved by the maintainer for implementation
**Owners:** @zachreborn @Jakeasaurus
**Type:** Breaking bug fix

## 1. Background
The initial nullable-override design in #586/#587 is superseded by this explicit
ownership contract. Retain optional role creation inside the Scheduler module;
do not retain automatic selection or introduce a third compatibility mode.
The abandoned schedule-only alternative is not part of this specification.

The original module compares a possibly computed external role ARN with null to
decide five counts. An unknown identity can therefore prevent the first plan.
Reported versions: OpenTofu 1.13.3 and hashicorp/aws 6.66.0. Creation decisions must
instead depend on a plan-known boolean, independent of the computed identity.

## 2. Non-goals
No shared IAM-module refactor, new wrapper, resource-address changes, permission
broadening, trust-policy redesign, general test-runner redesign, or comprehensive
unrelated validation expansion. No deployment, targeted apply, real state
migration, release publication, or changes to the existing pull request.

## 3. Affected module path(s)
- `modules/aws/eventbridge_scheduler/`: production inputs, role-selection branches,
  output descriptions, examples, and focused native tests.
- `tests/fixtures/computed_external_role/` beneath the module: test-only fixture.
- `.github/scripts/check_scheduler_role_evidence.py` and its unit tests: focused
  evidence checks not expressible as native plan assertions.
- `.github/workflows/test.yml`: execute that checker in the Scheduler matrix job.
The shared IAM role/policy modules remain unchanged.

## 4. Proposed design
### Inputs and diagnostics
Add `create_target_role`: bool, default true, nullable false. It must be known
at plan time. Explicit null uses the true default; it never selects auto mode.
Retain `target_role_arn`: nullable string, default null, existing ARN validation.
- True requires a null ARN and creates the existing role and invoke-policy modules.
- False requires an external ARN and creates zero internal role/policy/context
  instances, even while that ARN is unknown.
- False plus null fails: `target_role_arn must be provided when create_target_role is false.`
- True plus a non-null ARN fails: `target_role_arn must be null when create_target_role is true.`
- An omitted flag plus a supplied ARN is an invalid internal-mode combination.
Use schedule lifecycle preconditions, not newer cross-variable validations.
Unknown-dependent checks defer until values resolve; they never change ownership.
Created-role inputs retain their independent validations in external mode.

### Production wiring and outputs
Remove the ARN-derived ownership local. Use `var.create_target_role` directly
for all five existing counts and all ownership-dependent policy, role, output,
and action-derivation branches. Keep the schedule uncounted and retain child/data
instance addresses with `[0]`. Preserve the existing shared IAM module sources,
attachment order, tags, permissions, names/prefixes, defaults, target blocks,
and all 14 public outputs. Created-only outputs are known null in external mode;
`target_role_created` reflects the explicit flag. Keep production floors at
Terraform/OpenTofu >= 1.3.0 and hashicorp/aws >= 6.14.0.

## 5. Breaking-change assessment
Breaking: **yes**. Existing external-role consumers must set
`create_target_role = false`; no ARN-based fallback remains. Default internal-role
consumers need no change. Unchanged ownership retains addresses and requires no
state moves. Switching ownership can destroy generated IAM resources without a
separately reviewed ownership transfer; merely supplying an old ARN is not a
transfer. The eventual delivery is a breaking bug fix contributing to the normal
repository-wide major release, never a patch-only compatibility fix.

## 6. Checkov / tfsec considerations
No new suppressions. Preserve current invocation/trust behavior in this narrowly
scoped change. A separate known issue must remain documented: generated named
schedule trust currently uses an individual schedule ARN, whereas AWS requires
a schedule-group ARN. Correcting that authorization behavior is separate work;
new external-role examples must use the correct group-scoped trust pattern.

## 7. terraform-docs impact
Regenerate the README input/output block. Explain the two explicit modes, the
non-nullable default, plan-known selection, diagnostics, external-role permission
ownership, and the breaking upgrade. Include a concise created-role example and
a same-configuration external-role example with the false flag. Warn about the
separate generated-trust limitation and ownership-transfer hazards.

## 8. Testing
Keep every existing test and assertion; update existing external-role cases with
the false flag. Avoid repeating the full policy suite under each flag spelling.
Focused additions cover explicit true, null-to-true defaulting, external ECS and
universal targets, and both invalid input combinations including omitted-flag
external callers. Assert all five counts in both modes and retain exact role
pass-through and created-only output checks.
Keep instance-count assertions in a plan run and mock-derived identity assertions
in a separate apply run so the same tests work with Terraform mock timing.
The deferred-role fixture additionally proves that an unknown external identity
resolving to null and an internal-mode identity resolving to a non-null ARN are
both rejected at apply after independently successful plans. Run its negative
cases through `check_scheduler_deferred_roles.py`, verifying exact apply-time
diagnostics and rejecting unrelated errors; do not rely on child-resource
`expect_failures` references that the native framework cannot address.

Use an unmocked built-in `terraform_data.output` for the computed external ARN,
with AWS mocked and real module composition. A fresh plan must independently
pass before one offline apply resolves the identity. Native assertions check
known ownership/null outputs and resolved public role wiring. A small JSON
checker verifies explicit unknown metadata for the built-in output, actual
schedule target, and public role output, plus the initial/applied address
inventory and resolved private target wiring. Missing evidence fails closed.
Unit-test false positives; run the checker automatically in the Scheduler matrix
job under existing supervision, preserving engine and checker failures.

Do not add source-text diagnostic parsing, a broad evidence framework, or a
repeated plan/apply mode matrix. Keep test files within the negative-case budget.
Prove sensitivity by restoring the original count decision in an isolated copy;
that computed fixture must then fail at the five counts. Do not commit that copy.
Validate native/supervised suites, formatting, generated documentation, applicable
Python checks, Checkov, a mocking-capable Terraform, minimum production floors,
and the reported toolchain when available. Disclose version/tooling limitations.

## 9. Open questions
None for ownership. The generated-trust discrepancy is explicitly separate work,
not an unresolved choice in this design.

## 10. Acceptance criteria
- Exactly two ownership modes; no identity-derived counts or automatic fallback.
- First plan succeeds with a genuinely unknown external role and zero internal
  IAM/context instances, then resolved target/output wiring is exact.
- Clear diagnostics for contradictory inputs; no silent ownership switch.
- Existing addresses, permissions, settings, defaults, outputs, and applicable
  assertions remain intact.
- Focused regression evidence runs automatically and rejects missing evidence.
- Handwritten/generated documentation and the major-release upgrade note match
  the implemented contract. No live infrastructure or state is changed.

## References
- [Provider schema](https://github.com/hashicorp/terraform-provider-aws/blob/main/internal/service/scheduler/schedule.go)
- [Provider documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/scheduler_schedule)
- [OpenTofu test reference](https://opentofu.org/docs/cli/commands/test/)
- [AWS schedule-group trust scoping](https://docs.aws.amazon.com/scheduler/latest/UserGuide/cross-service-confused-deputy-prevention.html)
