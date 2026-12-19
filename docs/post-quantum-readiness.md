# Post-quantum confidentiality inventory and migration

Evidence date: **2026-12-19**. Approved contract: [issue #565 spec](../.github/specs/issue-565-post-quantum-ready-defaults.md).
Baseline: [`89a3a6a1547213be68dfe57ab1c6fa8f0028f059`](https://github.com/zachreborn/terraform-modules/commit/89a3a6a1547213be68dfe57ab1c6fa8f0028f059).
The [machine-readable inventory](post-quantum-inventory.json) records the implementation source revision, tracked-file reconciliation, every module's resources/composition, constraints, cryptographic definitions and example/runtime references.

## What this change does and does not establish

This is a **major-release migration**, not a compliance or negotiated-security certification.
Hybrid ML-KEM key establishment mitigates harvest-now/decrypt-later exposure for compatible sessions.
It does not replace classical certificate signatures, SSH user/host authentication, DNSSEC, JWT/application signing or symmetric storage encryption.
Production hybrid-preference policies still permit classical fallback. TLS 1.3, a cipher suite, a policy name, an ARN or a successful plan is **not** evidence that ML-KEM was negotiated.

No live AWS deployment, circuit replacement, engine upgrade, key replacement or handshake is authorized by this implementation.
Offline tests establish configuration and wiring only. Approval-gated integration remains a separate release gate, especially REST enhanced-to-legacy rollback and region availability.
Do not release the changed REST defaults until the network/service owner records that evidence.
No global runtime override is set by this library.

### Outstanding release blockers

- [REST region/rollback/OpenAPI canary #580](https://github.com/zachreborn/terraform-modules/issues/580): source inspection and offline mocks are not remote service verification.
- [Transfer minimum-provider compatibility #581](https://github.com/zachreborn/terraform-modules/issues/581): exact AWS 6.0.0 initialization succeeds, but validation fails on unchanged child S3 `rule.blocked_encryption_types`. Current 6.75.0 works. The approved floor remains unchanged; an approved compatibility/spec amendment is required, not an invented mock schema.
- [Pre-existing LB branch defects #582](https://github.com/zachreborn/terraform-modules/issues/582): valid non-null logging/action/authentication probes expose existing map/object iteration failures. Current policy tests and existing tests pass, but full branch acceptance is not established. No unrelated repair or weakened assertion is substituted.

These blockers mean the implementation must remain a draft and must not be
represented as satisfying all acceptance criteria. The narrowly scoped code
changes can be reviewed independently of the release decision.

### Offline verification performed

- OpenTofu **1.13.12**, AWS **6.75.0**: all nine code-changed modules initialize and validate; the repository's hash-locked per-file supervisor passes **327 cases**: LB 28, REST 90, Transfer 33, legacy VPN 38, Cloud WAN VPN attachment 62, Direct Connect 17 + 15, RDS groups 23 + 21.
- Exact minimum AWS suites pass for LB 6.0.0, REST 6.53.0, legacy VPN 6.0.0, attachment 6.27.0, both Direct Connect modules 6.0.0 and both RDS groups 6.0.0. Transfer 6.0.0 fails the unchanged S3 child schema as recorded in #581.
- Exact Terraform language-floor initialization/validation passes: 1.0.0 legacy VPN, 1.2.0 Direct Connect, 1.3.0 LB/REST/attachment/RDS; Transfer 1.3.0 passes with current AWS and reproduces #581 with AWS 6.0.0. Native mocks run on the test-capable OpenTofu version, not these old Terraform binaries.
- Configured Checkov 3.4.15 scans return no failures or parsing errors: LB 5 checks, REST 11, Transfer 52. The other six scanned module types report **no applicable checks/resources**, not a positive cryptographic security assessment. No suppressions were added or broadened.
- CI-pinned terraform-docs **0.24.0**, recursive OpenTofu formatting, whitespace checks and the repository Unicode check pass. Documentation-only generated blocks remain unchanged.
- The supplemental Transfer native-plan verifier checks real private-child encryption/rotation/storage/IAM wiring; it augments, not replaces, native assertions. LB mutation probes prove computed-null mocks reject an incorrectly configured non-TLS policy rather than hiding it.
- All ten documentation-only modules initialize with current AWS; nine validate, while legacy RDS cluster fails on its pre-existing missing caller-identity data source ([#571](https://github.com/zachreborn/terraform-modules/issues/571)).

No offline result above is a negotiated-group measurement or a substitute for
the approval-gated integration procedure below.

## Reading and reconciling the inventory

`post-quantum-inventory.json` is the detailed appendix, not a keyword-match claim of readiness:

- Module roots are the parents of **all tracked non-test, non-example module `.tf` files**, not just matched cryptographic files.
- Each root records resource types, child-module calls, public input names, provider/tool constraints and an explicit applicability assessment even when it has no cryptographic setting.
- Input records retain complete type expressions (including nested optional defaults), explicit defaults, and validation rules. Resource/module/local records retain relevant expressions and source locations. These distinguish caller configuration from hard-coded settings.
- Current means the approved baseline; proposed means the implementation source revision. A missing side means newly added/removed, not a service default.
- Profiles below supply each record's direction, classification, evidence, prerequisites, fallback/telemetry limits, migration/rollback and follow-up. Per-surface context overrides a general management profile. A module can have several independent profiles.
- Full tracked README/example/configuration coverage is separately reconciled. Examples are not deployments; generated input tables are not additional defaults.
- Unknown vendor negotiation is explicitly `blocked`; it must not be inferred from an AWS policy, a generic resource name, or the absence of a keyword.

Classifications are `actionable`, `automatic-client-dependent`, `unchanged-symmetric`, `unsupported`, and `blocked`. An `actionable` configuration is not a claim of negotiated success.
No new controls outside the approved contracts are introduced; new actionable discoveries require a focused spec amendment.

## Service profiles, prerequisites and migration

### Load balancers: client edge and target connections are separate

**Classification:** client → ALB HTTPS / NLB TLS is `actionable`; encrypted LB → target is `automatic-client-dependent`; plaintext/passthrough/GWLB and CLB hybrid upgrades are `unsupported`.

Terminating listeners with omitted/null policy select `ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09`.
Explicit FIPS selection is `ELBSecurityPolicy-TLS13-1-2-Res-FIPS-PQ-2025-09`.
Supported non-null overrides win. HTTP, TCP passthrough, UDP and GENEVE do not acquire TLS termination or a policy; explicit policy on those listeners is rejected.
AWS provider >= 6.0.0 is sufficient; existing optional object attributes require language >= 1.3.0.
Commercial, US GovCloud and China Regions support the production PQ policies; check actual endpoint/client capabilities before cutover.

Backend policy is **service selected**, not the frontend policy string: standard PQ frontends select `ELBSecurityPolicy-TLS13-1-0-PQ-2025-09`, FIPS PQ selects its FIPS-PQ counterpart, subject to listener-policy precedence.
Targets independently need TLS/hybrid support. Plaintext targets remain plaintext.
ModifyListener is in place, but old clients/ciphers can stop working. Canary and measure fallback; pin the previous explicit listener policy to defer/roll back.
See complete caller examples in [LB README](../modules/aws/lb/README.md).

Evidence: [ALB policies](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/describe-ssl-policies.html), [NLB policies](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/describe-ssl-policies.html), [AWS 6.0 listener schema](https://github.com/hashicorp/terraform-provider-aws/blob/v6.0.0/internal/service/elbv2/listener.go).

### REST API Gateway: execute-api, domains, mTLS and integrations

**Classification:** compatible REGIONAL/PRIVATE ingress is `actionable`; EDGE hybrid negotiation is `blocked`/unverified, not proven absent; integration egress hybrid configuration is `unsupported`.

Independent execute-api and custom-domain policies select `SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09` for REGIONAL/PRIVATE and `SecurityPolicy_TLS12_PFS_2025_EDGE` for EDGE.
Null API endpoint configuration still means service-default EDGE; placement is not silently changed.
The regional/private FIPS override is `SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09`.
mTLS domains contextually retain `TLS_1_2`; enhanced policies are incompatible with mTLS and must not disable authentication to obtain PQ.
API/domain endpoint types and modes are independent. Legacy rollback values are resource/type constrained; an EDGE-family policy is not a regional policy.

AWS >= 6.53.0 supplies API policy/mode; domain mode first shipped in 6.28.0; language floor remains 1.3.0.
The enhanced-policy launch covers 29 commercial Regions, not blanket GovCloud/China coverage. **Actual deployment region must pass preflight.**
BASIC is the migration default. STRICT is opt-in and enforces endpoint-type and SNI matching.
STRICT → BASIC may make the endpoint unavailable for about 15 minutes; policy propagation and redeployment are required. Do not promise outage-free rollback.

Legacy policies omit the provider's access-mode argument (`null`, never configured `""`).
Source-level rollback review: both minimum-provider update handlers use `HasChange("endpoint_access_mode")` and a replace patch whose value is `d.Get(...).(string)`. Removal of an optional SDK string produces the empty patch value required by AWS.
This is **not** approval-gated remote service proof. Verify a real enhanced → legacy update, refreshed state, absence of residual mode, and a subsequent no-op plan before release.
OpenAPI import/overwrite must preserve typed policy/mode ownership; minimum-provider reconciliation explicitly reapplies configured fields. Test this remotely too.
API Gateway → integration TLS 1.2 egress remains a separate, non-PQ boundary.
Complete examples and rollback notes: [REST README](../modules/aws/api_gateway/rest_api/README.md).

Evidence: [policies/restrictions](https://docs.aws.amazon.com/apigateway/latest/developerguide/apigateway-security-policies.html), [policy list](https://docs.aws.amazon.com/apigateway/latest/developerguide/apigateway-security-policies-list.html), [updates/rollback](https://docs.aws.amazon.com/apigateway/latest/developerguide/apigateway-security-policies-update.html), [custom domains](https://docs.aws.amazon.com/apigateway/latest/developerguide/apigateway-custom-domain-tls-version.html), [minimum API source](https://github.com/hashicorp/terraform-provider-aws/blob/v6.53.0/internal/service/apigateway/rest_api.go), [minimum domain source](https://github.com/hashicorp/terraform-provider-aws/blob/v6.53.0/internal/service/apigateway/domain_name.go).
The [dated launch announcement](https://aws.amazon.com/about-aws/whats-new/2025/11/amazon-api-gateway-tls-security-rest-apis/) enumerates the 29 commercial Regions; it is not blanket GovCloud/China availability.

### HTTP/WebSocket v2 boundary

**Classification:** enhanced REST policies on v2 are `unsupported`.
Retain v2's `TLS_1_2` security policy and its rejection of `SecurityPolicy_*`; retain existing truststore and certificate verification.
No new tool/provider floor or synthetic PQ output is appropriate. Service support, provider support and telemetry must precede any interface change.
Evidence: [API Gateway considerations](https://docs.aws.amazon.com/apigateway/latest/developerguide/apigateway-security-policies.html).
Follow-up: [#568](https://github.com/zachreborn/terraform-modules/issues/568).
See [v2 README](../modules/aws/api_gateway/v2/README.md).

### Transfer Family

**Classification:** client → SFTP hybrid KEX is `actionable`; FTPS/FTP/AS2 and SSH authentication are separate `unsupported` hybrid claims.
Default `TransferSecurityPolicy-2025-03` prefers production hybrid SFTP KEX.
`TransferSecurityPolicy-FIPS-2025-03` is an explicit override; a FIPS policy does not itself select a FIPS data endpoint.
Existing supported policy overrides remain, including `TransferSecurityPolicy-2024-01` rollback; experimental policies are deprecated, never defaults.
AWS >= 6.0.0 suffices (2025-03 shipped in 5.95.0); language >= 1.3.0 supports existing optional objects.
The launch includes all Transfer Regions and a separate China launch, while the guide says "most"; verify DescribeSecurityPolicy and protocol/endpoint availability in the actual region.

OpenSSH 9.9 is a documented example, not a guarantee: inspect offered KEX and the selected algorithm.
UpdateServer changes policy in place. Canary handshakes and performance; do not promise active-session continuity.
Pin 2024-01 for deferral/rollback without changing host/user keys.
FTPS needs ACM certificate and valid endpoint/identity configuration; FTP uses VPC and no public address allocations; AS2 uses VPC/S3 and exactly `["HTTP"]` when a transport list is supplied.
Null transport remains allowed. None of those prerequisites makes non-SFTP traffic hybrid.
Storage encryption, rotation and authentication keys are unchanged.
See [Transfer caller examples](../modules/aws/transfer_family/README.md).

Evidence: [production policies](https://docs.aws.amazon.com/transfer/latest/userguide/post-quantum-security-policies.html), [protocol sections](https://docs.aws.amazon.com/transfer/latest/userguide/security-policies.html), [CreateServer prerequisites](https://docs.aws.amazon.com/transfer/latest/APIReference/API_CreateServer.html), [5.95 source](https://github.com/hashicorp/terraform-provider-aws/blob/v5.95.0/internal/service/transfer/server.go).

### Site-to-site VPN and Cloud WAN

**Classification:** additional hybrid key-exchange rounds are `blocked` by the provider; current proposals are classical.
Retain IKEv2, AES256/AES256-GCM-16, SHA2 and approved classical DH groups; 35/36/37 must not be inserted into ordinary DH proposal lists.
The desired future profile is optional ML-KEM-768 method 36 additional rounds in both phases of both tunnels. Required rounds need a separately reviewed device migration.
No released-provider minimum exists for the missing argument.

VGW now receives the same existing inputs as TGW. Previously ignored overrides/defaults becoming effective can reject IKEv1-only peers and disrupt/rekey each tunnel for minutes.
Coordinate the customer device, redundant tunnels and maintenance window; pin explicit supported classical proposals to defer/roll back.
Resource counts/addresses and customer order remain intact; normalized outputs are configuration, not proposal-order or negotiation guarantees.
Cloud WAN VPN attachment retains keyed resource relationships and its attachment toggle. Root Cloud WAN directly manages global-network/TGW registration; it is **not** a VPN wrapper.
Legacy VPN retains tool >= 1.0.0 / AWS >= 6.0.0; attachment retains tool >= 1.3.0 / AWS >= 6.27.0.
Service launch coverage is commercial and US GovCloud, not verified China.
See [VPN](../modules/aws/vpn/README.md), [attachment](../modules/aws/cloud_wan/vpn_attachment/README.md) and [root](../modules/aws/cloud_wan/README.md).

Evidence/follow-up: [tunnel options](https://docs.aws.amazon.com/vpn/latest/s2svpn/tunnel-configure.html), [data protection](https://docs.aws.amazon.com/vpn/latest/s2svpn/data-protection.html), [6.75 schema](https://github.com/hashicorp/terraform-provider-aws/blob/v6.75.0/internal/service/ec2/vpnsite_connection.go), [upstream #51497](https://github.com/hashicorp/terraform-provider-aws/issues/51497).

### Direct Connect: staged symmetric link protection

**Classification:** explicit steady-state AES-256 MACsec is `unchanged-symmetric`; automatic secure first create/default migration is `blocked`.
Both variants retain `request_macsec = false`. Older `direct_connect` mode remains nullable/default null; newer `directconnect` retains `no_encrypt` and literal `prevent_destroy = true`.
Older `skip_destroy` relinquishes management on destruction; it is **not** the replacement guard.
AWS >= 6.0.0 suffices (attributes shipped in 4.48.0); resource preconditions need language >= 1.2.0.
Requested MACsec requires dedicated 10/100/400 Gbps at selected capable PoPs. 100/400 Gbps require XPN; SCI must be enabled. Hosted circuits need a supported dedicated-circuit alternative, not a fictitious module capability switch.
The bandwidth precondition cannot establish PoP/hardware support.

Changing request_macsec is ForceNew and may require a new physical circuit; never disable prevent_destroy automatically.
Have the network owner approve a parallel capable circuit, wait for Available, separately provision/associate keys and configure the peer, then **update** mode to `must_encrypt`.
Creation does not send encryption mode: first-apply success is not enforcement.
Imported capable circuits may use encryption without setting the request-time flag true.
`should_encrypt` permits cleartext fallback and is only an explicit temporary compromise.
Verify Encryption Up, encrypted traffic and fail-closed behavior; monitor last-key removal/drift (removing the last CKN can change mode to should_encrypt).
Management TLS must be independently hybrid-verified before key upload. Never place CAK/CKN bytes in source, fixtures, logs or evidence.
Cutover/rollback requires network-owner approval.
See [older](../modules/aws/direct_connect/connection/README.md) and [newer](../modules/aws/directconnect/connection/README.md) complete caller examples.

Evidence: [MACsec](https://docs.aws.amazon.com/directconnect/latest/UserGuide/MACsec.html), [staged setup](https://docs.aws.amazon.com/directconnect/latest/UserGuide/direct-connect-mac-sec-getting-started.html), [provider implementation](https://github.com/hashicorp/terraform-provider-aws/blob/v6.75.0/internal/service/directconnect/connection.go).
Follow-up: [#573](https://github.com/zachreborn/terraform-modules/issues/573).

### SQL sessions and parameter groups

**Classification:** exactly DB family `postgres18` and cluster family `aurora-postgresql18` are `actionable`; eligible MySQL/MariaDB direct sessions are `automatic-client-dependent`; RDS Proxy hybrid groups are `unsupported`.

The exact default `ssl_groups` list is `X25519MLKEM768:SecP256r1MLKEM768:X25519:prime256v1:secp384r1`, apply method `immediate`.
TLS 1.3 and compatible actual application drivers are prerequisites. Classical groups remain in the preference list; this is not PQ-only enforcement.
Caller parameters override by name; arbitrary valid engine parameters and empty values remain expressible.
Only `postgres18` DB groups and `aurora-postgresql18` cluster groups receive defaults; no injection in PostgreSQL 17, Aurora instance groups, MySQL/MariaDB or unreviewed future families.
AWS >= 6.0.0; optional apply-method attributes require language >= 1.3.0.

Dedicated engine guides override broad readiness-table summaries:

- [Aurora MySQL](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/AuroraMySQL.Security.Post-Quantum-TLS.html): **3.14.0+ or 8.4.8+**, not a compulsory major upgrade.
- [RDS MySQL](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/MySQL.Concepts.SSLSupport.html): **8.4.11+ in 8.4, or 9.7**, a distinct threshold.
- [RDS MariaDB launch](https://aws.amazon.com/about-aws/whats-new/2026/09/amazon-rds-mariadb-community-versions/): **10.6.28, 10.11.19, 11.4.13, 11.8.9, 12.3.3**. Check each release line and region, not a single numerical comparison.
- [RDS Proxy](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/rds-proxy.howitworks.html#rds-proxy-security.pqc): no hybrid group support; a direct-engine success does not apply through Proxy.

Parameter updates affect new sessions; compatible PostgreSQL ssl_groups is dynamic. Group family/name/description can force replacement; group attachment and static parameters can require reboot/maintenance.
Use `pending-reboot` for static parameters. Removing an entry resets the service value.
Explicit classical rollback is `ssl_groups = { value = "prime256v1:X25519" }`.
Engine/version/association inputs stay caller-owned, with no implicit upgrade and no invented tls_kex/force_pqc/use_pqc_sign parameters.
See [cluster group](../modules/aws/rds/cluster_parameter_group/README.md), [DB group](../modules/aws/rds/db_parameter_group/README.md), [legacy cluster](../modules/aws/rds/cluster/README.md) and [instance](../modules/aws/rds/cluster_instance/README.md).
The association fixture deliberately uses native caller cluster/instance resources, not the unrelated broken legacy cluster module.

Evidence: [RDS PostgreSQL](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/PostgreSQL.Concepts.General.SSL.html), [Aurora PostgreSQL](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/AuroraPostgreSQL.Security.html), [DB schema](https://github.com/hashicorp/terraform-provider-aws/blob/v6.0.0/internal/service/rds/parameter_group.go), [cluster schema](https://github.com/hashicorp/terraform-provider-aws/blob/v6.0.0/internal/service/rds/cluster_parameter_group.go).
Follow-ups: [Proxy #569](https://github.com/zachreborn/terraform-modules/issues/569), [legacy baseline #571](https://github.com/zachreborn/terraform-modules/issues/571).
The legacy cluster's undeclared tags/caller-identity references predate this change and are not repaired here.

### CloudFront viewer, origin and authentication

**Classification:** TLS 1.3-compatible viewer → edge is `automatic-client-dependent`; edge → origin hybrid support is `blocked`; existing signing is `unsupported` as a PQ-authentication claim.
Keep `ssl_minimum_protocol_version = "TLSv1.2_2021"`; existing policies already support hybrid viewer KEX for compatible clients.
TLS 1.2 clients may fall back classically. Existing `default_cache_viewer_protocol_policy = "allow-all"` also permits HTTP; an HTTP request gets no TLS protection.
Custom origins default separately to **`http-only`** and **`["TLSv1", "TLSv1.1", "TLSv1.2"]`**.
These are plaintext/classical hardening gaps, not PQ readiness. They remain unchanged pending a focused breaking-change spec.
Signed URLs/cookies, trusted key groups/signers, certificate signatures and OAC `sigv4` authentication are not replaced by ML-KEM.
No module/provider floor changes or resource replacement are intended by this documentation.
Evidence: [readiness table](https://aws.amazon.com/security/post-quantum-cryptography/aws-pq-readiness-confidentiality/), [viewer algorithms](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/secure-connections-supported-viewer-protocols-ciphers.html).
Follow-up: [#567](https://github.com/zachreborn/terraform-modules/issues/567); [module notes](../modules/aws/cloudfront/README.md).

### Management APIs, client runtimes and execution

**Classification:** server support on explicitly listed AWS endpoints is `automatic-client-dependent`; actual provider transport readiness is `blocked` until independently verified.
This includes KMS, ACM, Secrets Manager, S3 and other service rows in the [AWS readiness inventory](https://aws.amazon.com/security/post-quantum-cryptography/aws-pq-readiness-confidentiality/), not every endpoint/partition by inference.
Each module's management entry is independent of storage encryption and workload traffic. Check commercial/GovCloud/China and FIPS endpoint coverage **per service**.

[Released provider 6.75.0](https://github.com/hashicorp/terraform-provider-aws/blob/v6.75.0/go.mod), also checked at 6.0.0/6.53.0, sets **`godebug tlsmlkem=0`**.
An installed Go version does not change an already built provider's effective defaults.
Review the upstream Network Firewall compatibility rationale and actual binary/process environment before any override; this change sets none.
Use a compatibility canary/rollback for a separately approved provider/runtime change, not an unsupported fork or out-of-state mutation.

[Client matrix](https://docs.aws.amazon.com/sdkref/latest/guide/pqtls-details.html): Go 1.24+, OpenSSL 3.5+, Node.js 22.20/24.9+ are relevant baselines, not universal guarantees.
Assess the actual linked Python/SQL/SSH library, OS cryptographic policy, browser, platform-native TLS, provider build, terminating proxies and environment.
CI setup actions, unlocked provider constraints and module example configurations do not attest actual management TLS.
CloudTrail TLS-version/cipher fields alone are insufficient; selected-key-exchange telemetry is service dependent.
Follow-up: [#572](https://github.com/zachreborn/terraform-modules/issues/572).

### Symmetric storage and service compositions

**Classification:** `unchanged-symmetric`. Preserve AES-256 / `SYMMETRIC_DEFAULT`, appropriate `ENCRYPT_DECRYPT`, existing encryption toggles and rotation.
Caller-supplied KMS ARNs configure keys, not transport negotiation. Do not silently tighten permissive storage defaults as part of this PQ migration.
There is no PQ provider/tool floor to add for unchanged storage.

The detailed appendix explicitly records:

- EBS volumes; EC2, imported and launch variants; launch templates; vendor appliance root volumes and key pairs.
- EFS encryption and mount-related settings; ECR AES256/KMS repository encryption; FSx and ONTAP KMS and volume boundaries.
- DRS staging/replication EBS keys, Storage Gateway volume/share encryption, and their service compositions.
- RDS storage/Performance Insights and Redshift encryption, distinct from SQL TLS.
- S3 bucket and access-log-bucket SSE, SNS/SQS encryption/data-key reuse, Firehose destination encryption.
- CloudTrail storage encryption, flow logs and VPC log-key forwarding; ECS execute-command/log/ephemeral/EFS volume settings.
- WorkSpaces directory/volume encryption, SageMaker keys, Athena output encryption, Scheduler/Lambda event-source keys.
- Backup organization/tiered and SIEM compositions and their child KMS/S3/CloudWatch relationships.

ECS-to-EFS `transit_encryption = "ENABLED"` and its port are a separate
**mount data-plane TLS** boundary, not at-rest symmetric storage. Preserve that
default and certificate verification; negotiated hybrid groups remain
blocked/unverified pending [#583](https://github.com/zachreborn/terraform-modules/issues/583)
and [EFS client/service evidence](https://docs.aws.amazon.com/efs/latest/ug/encryption-in-transit.html).

Unchanged storage has no migration or rollback action in this release; preserve the prior input explicitly if deferring an independent future storage migration.
Key rotation and encryption assertions remain in the existing suites.
Evidence: [KMS symmetric/asymmetric uses](https://docs.aws.amazon.com/kms/latest/developerguide/symmetric-asymmetric.html), exact released provider resource sources linked by appendix record, and each module's committed defaults.

### Signing, certificates and authentication

**Classification:** existing authentication/signing cannot be claimed PQ from this change (`unsupported`); new opt-in signing/key-establishment validation is `blocked` pending review.
Retain ACM `key_algorithm = "EC_prime256v1"` and certificate material.
Route53 DNSSEC requires **`ECC_NIST_P256` / `SIGN_VERIFY` in us-east-1**; never substitute ML-DSA.
Retain EC2 key-pair public keys, Transfer SSH user/host authentication, CloudFront trusted signers/cookies/URLs/OAC, OIDC bootstrap thumbprints/JWT trust and application client-certificate/signing material.
KMS ML-DSA signing and ML-KEM establishment have distinct key uses and consumer compatibility; they are not symmetric storage replacements.
No persistent-key/certificate replacement or authentication rollback is performed.
Evidence: [Route53 requirements](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/dns-configuring-dnssec-cmk-requirements.html), [KMS key types](https://docs.aws.amazon.com/kms/latest/developerguide/symmetric-asymmetric.html).
Follow-up: [#570](https://github.com/zachreborn/terraform-modules/issues/570).

### Non-AWS modules: vendor-specific boundaries

**Classification:** vendor negotiation is `blocked`/unverified unless a specific automatic service capability is documented below. No universal PQ control or version-floor increase is approved.
Preserve TLS verification. Documentation-only migration/rollback has no intended resource replacement; any runtime/provider change needs its own compatibility canary.

- **Cloudflare:** DNS-only records/zone resources do not terminate TLS. Proxied visitor TLS 1.3 supports hybrid KEX with compatible clients; origin support depends independently on origin/service settings. No AWS policy applies. [Vendor guide](https://developers.cloudflare.com/ssl/post-quantum-cryptography/), [#574](https://github.com/zachreborn/terraform-modules/issues/574).
- **AzureAD:** identity and conditional-access configuration, browser/app authentication and provider → Graph TLS are separate. No verified universal module control. [Microsoft cryptography guidance](https://learn.microsoft.com/en-us/security/engineering/cryptography), [provider](https://github.com/hashicorp/terraform-provider-azuread), [#575](https://github.com/zachreborn/terraform-modules/issues/575).
- **vSphere:** tracked datacenter/folder modules configure inventory placement, not guest TLS or vCenter/ESXi hybrid groups. Guest infrastructure and provider management require independent vendor/client evidence. [Vendor docs](https://techdocs.broadcom.com/us/en/vmware-cis/vsphere.html), [provider](https://github.com/hashicorp/terraform-provider-vsphere), [#576](https://github.com/zachreborn/terraform-modules/issues/576).
- **Scalr:** external state storage, encryption-key inputs, SSH authentication, workspace integrations and API transport are separate. No inferred hybrid negotiation from storage/SSH key fields. [Vendor docs](https://docs.scalr.io/docs), [provider](https://github.com/Scalr/terraform-provider-scalr), [#577](https://github.com/zachreborn/terraform-modules/issues/577).
- **HCP Terraform:** workspaces/state/control-plane TLS and OIDC bootstrap signing/trust need actual endpoint/agent/client evidence. `modules/terraform/` remains **Terraform-only**, not OpenTofu compatible. [Security model](https://developer.hashicorp.com/terraform/cloud-docs/architectural-details/security-model), [provider](https://github.com/hashicorp/terraform-provider-tfe), [#578](https://github.com/zachreborn/terraform-modules/issues/578).
- **Datadog:** managed/private synthetic probe TLS, proxy paths, client certificates and provider API transport differ. Certificate verification/caller insecure options are not PQ controls. No universal selected-group guarantee. [Synthetics](https://docs.datadoghq.com/synthetics/), [provider](https://github.com/DataDog/terraform-provider-datadog), [#579](https://github.com/zachreborn/terraform-modules/issues/579).

All follow-ups record evidence, @zachreborn as accountable owner (with delegation to service/vendor owners), affected paths and explicit unblock conditions.
Unsupported items remain visible in the inventory rather than disappearing after implementation.

## Operator-run integration gate

This procedure is **opt-in and approval gated**, outside normal offline CI. It has not been executed by the specification or offline implementation tests.

1. Obtain written service/network-owner approval naming account, region/partition, disposable resources or explicitly approved existing resources, engine/client/provider versions, maintenance window and teardown owner.
2. Estimate and approve hourly/resource costs: ALB/NLB/LCUs, API requests/domains, Transfer server hours/storage/logs, database instances/storage/I/O, VPN tunnel hours and Direct Connect port/circuit provisioning charges. Direct Connect may have lead time and cannot be treated as a disposable free test.
3. Establish the supported region, policy/engine release, hardware/PoP and endpoint availability **before applying**. Record versioned provider source and actual binary/runtime environment without printing credentials or environment secrets.
4. Prepare explicit prior-policy/proposal/parameter rollback, backup/state protection and classical control clients. No key destruction or circuit replacement is implied by this guide.
5. Apply only the approved canary. Capture redacted configuration and **selected key-exchange group** evidence with timestamps and client/server versions. A TLS version/cipher-only log is `unavailable` for hybrid evidence, never `pass`.
6. Test classical fallback independently, hostname/CA failure behavior, expected incompatible-client rejection, health/performance and new sessions after rollback.
7. Owner tears down disposable resources, verifies billing/resource cleanup and retains redacted evidence. For approved existing circuits/databases, execute only the approved cutover/rollback; do not destroy them.

Required per-surface evidence:

- **LB:** compatible TLS 1.3 client offering a verified hybrid group; record selected handshake group or supported `tls_keyexchange` telemetry. Test encrypted targets separately and show plaintext targets are not reported protected.
- **REST:** on **minimum AWS provider 6.53.0**, migrate enhanced BASIC/STRICT as approved, then select a legal legacy policy with argument removal. Verify the provider sends empty access-mode clearing, service/refreshed state clears mode, redeploy, confirm propagation and subsequent no-op plan. Test custom domain independently, mTLS legacy exception, typed OpenAPI import/overwrite preservation and actual region availability. Budget the documented STRICT → BASIC unavailability. Handshake evidence is required where observable; API TLS/cipher logs alone do not prove KEX.
- **SFTP:** inspect `ssh -Q kex`, then verbose selected `mlkem768x25519-sha256`, `mlkem768nistp256-sha256` or `mlkem1024nistp384-sha384`; verify DescribeSecurityPolicy in region. Verify classical fallback and unchanged host/user authentication; FTPS/FTP/AS2 are not evidence of hybrid SFTP KEX.
- **VPN:** report PQ **blocked** while additional-round fields are absent. Classical IKE tests may validate proposals but not additional rounds. Future implementation must observe both tunnels/phases and compare optional fallback versus required-round failure on incompatible devices.
- **Direct Connect:** Available/capable hardware, approved key association and peer configuration, subsequent `must_encrypt` update, Encryption Up, encrypted traffic and fail-closed negative test. This proves MACsec, not ML-KEM. Verify management hybrid TLS independently before key upload; no CAK/CKN in artifacts.
- **SQL:** test direct writer and every reader using actual application drivers. Aurora MySQL uses `Aurora_ssl_named_group` plus `Ssl_version`; RDS MySQL/MariaDB use `Ssl_named_group` plus TLS 1.3 where available. PostgreSQL pg_stat_ssl/protocol/cipher logs do not prove group: capture client handshake traces. Test CA/hostname failures, classical fallback and rollback on new sessions. Do not claim PQ-only Proxy support.
- **Automatic endpoints/CloudFront/non-AWS:** inspect actual SDK/provider/client binary, platform policy and process environment; separate terminating proxies. Use selected-group telemetry when supported, record missing visibility explicitly, and distinguish classical authentication and unsupported origin paths.

Release evidence must say `configured`, `negotiated`, `classical fallback`, `unavailable`, or `blocked` per path. Do not collapse these into a universal PQ/compliance boolean.
