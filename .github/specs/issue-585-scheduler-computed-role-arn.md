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
The shared IAM role/policy modules and general test infrastructure remain
unchanged. No Scheduler-specific Python scripts, provider-mirror/cache harness,
or dedicated computed/deferred-role fixtures are included.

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

At the explicit request of the maintainer, remove the custom Python evidence
checkers, their unit tests, and the dedicated computed/deferred-role fixture
suites. Do not add a replacement harness in this change. The retained native
tests use mock providers to check local configuration logic and value wiring;
they do not establish that AWS accepts the permissions or executes the schedule.
There is no longer an automated genuinely-unknown identity or deferred-invalid
apply regression in this pull request.

Keep existing native test assertions and the focused ownership cases. Validate
the native/supervised suite, formatting, generated documentation, and applicable
security checks. Live AWS acceptance and the full tool/provider compatibility
matrix remain unverified; no sandbox deployment or cloud credentials are
authorized by this specification.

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
- Retained native tests check configuration logic only; AWS acceptance and the
  removed unknown/deferred fixture coverage are not claimed as verified.
- Handwritten/generated documentation and the major-release upgrade note match
  the implemented contract. No live infrastructure or state is changed.

## References
- [Provider schema](https://github.com/hashicorp/terraform-provider-aws/blob/main/internal/service/scheduler/schedule.go)
- [Provider documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/scheduler_schedule)
- [OpenTofu test reference](https://opentofu.org/docs/cli/commands/test/)
- [AWS schedule-group trust scoping](https://docs.aws.amazon.com/scheduler/latest/UserGuide/cross-service-confused-deputy-prevention.html)
