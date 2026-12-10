# Spec: Shared WAF inline rule ownership and rate-based statements
**Issue:** #560
**Status:** Draft — pending CODEOWNERS review
**Owners:** @zachreborn @Jakeasaurus
**Type:** Feature and bug fix

## 1. Background
`modules/aws/waf` currently uses standalone rule resources and ignores ACL rule changes. It lacks rate-based statement support. A standalone-rule configuration can encounter a CaptchaConfig/ChallengeConfig conversion error with AWS provider 6.66.0. This proposal changes the existing module itself to inline ownership rather than introducing an alternative module source.

## 2. Non-goals
- Publishing a release, applying infrastructure, or automatically migrating caller state.
- Replacing ACLs or changing association ownership.
- Expanding unrelated statement types or changing the managed-rule count-override interface.
- Claiming that synthetic-state tests establish live AWS behavior or a universally safe migration.

## 3. Affected module path(s)
- `modules/aws/waf/` — implementation, documentation, and regression tests.
- `.github/workflows/test.yml` — WAF-only offline state-plan regression step.
- `.checkov.yaml` — update existing skip explanations; no new suppressed checks.

## 4. Proposed design
### `variables.tf`
Retain existing module inputs and defaults. Extend the existing `rule` map's statement object with optional `rate_based_statement`, including an integer limit, aggregation type (default `IP`), evaluation window (default 300 seconds), forwarded-IP configuration, custom aggregation keys, and explicitly bounded scope-down support. Validate action/override-action exclusivity, supported statements, unique names/priorities, and rate-specific combinations.

Managed groups retain `rule_action_overrides` as a list of names to override to count. Top-level existing managed-group, direct IP-set, and negated IP-set statements remain supported.

### `outputs.tf`
Preserve existing output names and resource references: ACL ID/ARN/name, IP sets, association ID/resource ARN, and logging configuration ID.

### `main.tf`
Keep `aws_wafv2_web_acl.this` at the same uncounted resource address. Render rules inline from the existing input. Remove standalone rule resources and `ignore_changes = [rule]`; future plans must manage the ACL's complete inline rule set. Retain ACL configuration, tags, IP sets, logging, optional association resources, and CAPTCHA/challenge support.

Declare language compatibility `>= 1.3.0` for optional object attributes and AWS provider `>= 6.5.0` for ASN rate aggregation. Native mock tests require a CLI with mock-provider support.

## 5. Breaking-change assessment
Breaking: yes. Adopting this revision changes rule ownership and requires a major release.

Callers pinned to older immutable refs do not change automatically. Existing standalone-rule consumers must inventory complete rule ownership and obtain a reviewed state-handoff procedure before upgrading. A standalone resource cannot be moved directly into a nested ACL rule. Never apply an unprepared plan that deletes the old standalone rules.

Empty-ACL recovery with no standalone rules in state is tested separately. Preserve the caller module label, ACL resource address, and association ownership, and review a fresh exact-revision plan against current state before any apply. Referenced IP sets and rule groups require reviewed detach-before-delete sequencing.

## 6. Checkov / tfsec considerations
No new suppressions. Update the existing CKV_AWS_175 and CKV_AWS_342 explanations to reflect dynamic inline rules and validated action combinations. Keep caller-selected managed-rule and logging policy unchanged.

## 7. terraform-docs impact
Regenerate `modules/aws/waf/README.md` with repository-pinned terraform-docs 0.24.0. Provider/tool constraints and the extended rule input change. Generate without the ignored local lockfile to match the clean CI checkout.

## 8. Testing
- Backend-disabled initialization and validation with explicitly verified OpenTofu 1.13.0 and AWS provider 6.66.0.
- Repository-wide HCL formatting checks.
- All 82 native mock cases covering baseline configuration, retained features, invalid inputs, rate aggregation, optional branches, outputs, and recovery.
- Two offline synthetic-state regressions using the real provider with refresh disabled and dummy credentials: empty-ACL recovery and standalone-rule handoff behavior.
- Recovery asserts exactly one in-place ACL update, stable identity, unchanged association, default allow, and a block rule at 100 requests per source IP per 300 seconds.
- Both state-plan cases assert that removing the final inline rule remains an in-place update.
- Ruff lint/format, generated documentation verification, workflow YAML parsing, and patch whitespace checks.
- Hosted CI, live AWS runtime behavior, and production migration remain separate validation gates; no live applies are authorized.

## 9. Open questions
- Maintainers must approve the breaking ownership design and migration guidance before merge.
- Synthetic state does not model every existing caller; each standalone-rule consumer needs separate migration review and validation.
- A live non-production acceptance test is still needed to establish provider runtime behavior.

## 10. Acceptance criteria
- Inline rule changes remain visible in future plans, with no standalone rule resources or ignored ACL rules.
- Rate limits and windows are configurable, and unsupported configurations fail explicitly.
- Existing supported features and output names remain covered.
- Recovery preserves ACL identity and association ownership.
- Migration and referenced-resource ordering risks are documented without automatic state changes.
- Maintainer review, hosted CI, release procedures, and caller-specific rollout gates are completed separately; this draft does not authorize an apply.
