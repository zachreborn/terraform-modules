############################################################
# AWS Organization
############################################################

variable "aws_service_access_principals" {
  description = "(Optional) List of AWS service principal names for which you want to enable trusted access (integration) with your organization. This is typically in the form of a URL, such as service-abbreviation.amazonaws.com. Organization must have feature_set set to ALL. The default list enables the centralized security services this module library integrates with (Security Hub, GuardDuty, Config, IAM Access Analyzer, and Inspector) so that their delegated-administrator modules do not create trusted-access drift. Note: once a service has a registered delegated administrator, removing its principal from this list will fail until the delegated administrator is deregistered. For additional information, see the AWS Organizations User Guide."
  type        = list(string)
  nullable    = false
  default = [
    "access-analyzer.amazonaws.com",
    "account.amazonaws.com",
    "aws-artifact-account-sync.amazonaws.com",
    "backup.amazonaws.com",
    "cloudtrail.amazonaws.com",
    "config.amazonaws.com",
    "guardduty.amazonaws.com",
    "health.amazonaws.com",
    "inspector2.amazonaws.com",
    "securityhub.amazonaws.com",
    "sso.amazonaws.com",
  ]
}

variable "enabled_policy_types" {
  description = "(Optional) List of Organizations policy types to enable in the Organization Root. Organization must have feature_set set to ALL. Defaults to [\"SERVICE_CONTROL_POLICY\"] so the SCPs this module enables by default (Identity Center deny, Leave Organization deny, Root Access Key Creation deny) work out of the box without callers needing to set this explicitly. Override with a list that includes \"SERVICE_CONTROL_POLICY\" if you also need other policy types (e.g. [\"SERVICE_CONTROL_POLICY\", \"TAG_POLICY\"]), or set enable_identity_center_scp/enable_leave_organization_scp/enable_root_access_key_scp to false and this to [] if you don't want SCP support enabled at all. For additional information about valid policy types (e.g., AISERVICES_OPT_OUT_POLICY, BACKUP_POLICY, SERVICE_CONTROL_POLICY, and TAG_POLICY), see the AWS Organizations API Reference."
  type        = list(string)
  default     = ["SERVICE_CONTROL_POLICY"]
}

variable "feature_set" {
  description = "(Optional) Specify 'ALL' (default) or 'CONSOLIDATED_BILLING'."
  type        = string
  nullable    = false
  default     = "ALL"
  validation {
    condition     = can(regex("ALL|CONSOLIDATED_BILLING", var.feature_set))
    error_message = "Value must be ALL or CONSOLIDATED_BILLING."
  }
}

variable "enabled_features" {
  description = "A list of IAM organization features which will be enabled. Valid values are RootCredentialsManagement and RootSessions."
  type        = list(string)
  nullable    = false
  default = [
    "RootCredentialsManagement",
    "RootSessions"
  ]
}

############################################################
# Identity Center Service Control Policy
############################################################

variable "attach_identity_center_scp" {
  description = "(Optional) If true, attaches the Identity Center deny SCP to the targets in identity_center_scp_target_ids (defaulting to the organization root). When false, the policy is created but not attached. Defaults to true."
  type        = bool
  nullable    = false
  default     = true
}

variable "enable_identity_center_scp" {
  description = "(Optional) If true, creates a Service Control Policy (SCP) which denies sso:CreateInstance organization-wide so member accounts cannot create account-level IAM Identity Center instances. Defaults to true. Requires SERVICE_CONTROL_POLICY in enabled_policy_types."
  type        = bool
  nullable    = false
  default     = true
}

variable "identity_center_scp_description" {
  description = "(Optional) Description of the Identity Center deny SCP."
  type        = string
  nullable    = false
  default     = "Denies sso:CreateInstance org-wide so member accounts cannot create account-level IAM Identity Center instances."
}

variable "identity_center_scp_name" {
  description = "(Optional) Name of the Identity Center deny SCP. Used as the name of the aws_organizations_policy created via the policy module."
  type        = string
  nullable    = false
  default     = "DenyMemberAccountIdentityCenter"
}

variable "identity_center_scp_target_ids" {
  description = "(Optional) List of organization root, OU, or account IDs to attach the Identity Center deny SCP to. When null and attach_identity_center_scp is true, the SCP is attached to the organization root. Defaults to null."
  type        = list(string)
  default     = null
}

############################################################
# Region Restriction Service Control Policy
############################################################

variable "allowed_regions" {
  description = "(Required when enable_region_scp is true) List of AWS Regions where regional service actions remain allowed (e.g. [\"us-east-1\", \"us-west-2\"]). Used as the aws:RequestedRegion StringNotEquals value in the Region-deny SCP. Consider including us-east-1 because some global features route through it. Ignored when enable_region_scp is false."
  type        = list(string)
  nullable    = false
  default     = []
  validation {
    condition     = !var.enable_region_scp || length(var.allowed_regions) > 0
    error_message = "allowed_regions must contain at least one Region when enable_region_scp is true."
  }
}

variable "attach_region_scp" {
  description = "(Optional) If true, attaches the Region-deny SCP to the targets in region_scp_target_ids (defaulting to the organization root). When false, the policy is created but not attached. Defaults to true."
  type        = bool
  nullable    = false
  default     = true
}

variable "enable_region_scp" {
  description = "(Optional) If true, creates a Service Control Policy (SCP) which denies regional AWS service actions outside the Regions listed in allowed_regions (global/non-regional services are exempted via NotAction). Opt-in: defaults to false so existing callers see no change until they enable it. Requires SERVICE_CONTROL_POLICY in enabled_policy_types."
  type        = bool
  nullable    = false
  default     = false
}

variable "region_scp_description" {
  description = "(Optional) Description of the Region-deny SCP."
  type        = string
  nullable    = false
  default     = "Denies regional AWS service actions outside the approved Regions in var.allowed_regions, exempting global services."
}

variable "region_scp_exempted_actions" {
  description = "(Optional) Additional actions merged into the built-in global-service NotAction list, for callers who depend on global services not covered out of the box (e.g. [\"pricingplanmanager:*\"]). Defaults to []."
  type        = list(string)
  nullable    = false
  default     = []
}

variable "region_scp_exempted_principal_arns" {
  description = "(Optional) List of IAM principal ARNs (wildcards allowed, e.g. arn:aws:iam::*:role/BreakGlassRole) excluded from the Region deny via an ArnNotLike condition on aws:PrincipalARN, so break-glass / execution roles are not locked out. When empty, no ArnNotLike condition is added. Defaults to []."
  type        = list(string)
  nullable    = false
  default     = []
}

variable "region_scp_name" {
  description = "(Optional) Name of the Region-deny SCP. Used as the name of the aws_organizations_policy created via the policy module."
  type        = string
  nullable    = false
  default     = "DenyAccessOutsideApprovedRegions"
}

variable "region_scp_target_ids" {
  description = "(Optional) List of organization root, OU, or account IDs to attach the Region-deny SCP to. When null and attach_region_scp is true, the SCP is attached to the organization root. Defaults to null."
  type        = list(string)
  default     = null
}

############################################################
# Deny Leave Organization Service Control Policy
############################################################

variable "attach_leave_organization_scp" {
  description = "(Optional) If true, attaches the Deny Leave Organization SCP to the targets in leave_organization_scp_target_ids (defaulting to the organization root). When false, the policy is created but not attached. Defaults to true."
  type        = bool
  nullable    = false
  default     = true
}

variable "enable_leave_organization_scp" {
  description = "(Optional) If true, creates a Service Control Policy (SCP) which denies organizations:LeaveOrganization organization-wide so member accounts cannot remove themselves from the organization. Defaults to true. Requires SERVICE_CONTROL_POLICY in enabled_policy_types."
  type        = bool
  nullable    = false
  default     = true
}

variable "leave_organization_scp_description" {
  description = "(Optional) Description of the Deny Leave Organization SCP."
  type        = string
  nullable    = false
  default     = "Denies organizations:LeaveOrganization org-wide so member accounts cannot remove themselves from the organization."
}

variable "leave_organization_scp_name" {
  description = "(Optional) Name of the Deny Leave Organization SCP. Used as the name of the aws_organizations_policy created via the policy module."
  type        = string
  nullable    = false
  default     = "DenyLeaveOrganization"
}

variable "leave_organization_scp_target_ids" {
  description = "(Optional) List of organization root, OU, or account IDs to attach the Deny Leave Organization SCP to. When null and attach_leave_organization_scp is true, the SCP is attached to the organization root. Defaults to null."
  type        = list(string)
  default     = null
}

############################################################
# Deny Root Access Key Creation Service Control Policy
############################################################

variable "attach_root_access_key_scp" {
  description = "(Optional) If true, attaches the Deny Root Access Key Creation SCP to the targets in root_access_key_scp_target_ids (defaulting to the organization root). When false, the policy is created but not attached. Defaults to true."
  type        = bool
  nullable    = false
  default     = true
}

variable "enable_root_access_key_scp" {
  description = "(Optional) If true, creates a Service Control Policy (SCP) which denies iam:CreateAccessKey for the account root user organization-wide, preventing creation of long-lived root user access keys in member accounts. Defaults to true. Requires SERVICE_CONTROL_POLICY in enabled_policy_types."
  type        = bool
  nullable    = false
  default     = true
}

variable "root_access_key_scp_description" {
  description = "(Optional) Description of the Deny Root Access Key Creation SCP."
  type        = string
  nullable    = false
  default     = "Denies iam:CreateAccessKey for the account root user org-wide so member accounts cannot create long-lived root user access keys."
}

variable "root_access_key_scp_name" {
  description = "(Optional) Name of the Deny Root Access Key Creation SCP. Used as the name of the aws_organizations_policy created via the policy module."
  type        = string
  nullable    = false
  default     = "DenyRootAccessKeyCreation"
}

variable "root_access_key_scp_target_ids" {
  description = "(Optional) List of organization root, OU, or account IDs to attach the Deny Root Access Key Creation SCP to. When null and attach_root_access_key_scp is true, the SCP is attached to the organization root. Defaults to null."
  type        = list(string)
  default     = null
}

############################################################
# Deny Security Service Tampering Service Control Policy
############################################################

variable "attach_security_services_scp" {
  description = "(Optional) If true, attaches the Deny Security Service Tampering SCP to the targets in security_services_scp_target_ids (defaulting to the organization root). When false, the policy is created but not attached. Defaults to true."
  type        = bool
  nullable    = false
  default     = true
}

variable "enable_security_services_scp" {
  description = "(Optional) If true, creates a Service Control Policy (SCP) which denies actions that stop, disable, or delete CloudTrail, AWS Config, GuardDuty, and Security Hub in member accounts. Opt-in: defaults to false so existing callers see no change until they enable it, and so delegated-administrator/audit roles can be exempted first via security_services_scp_exempted_principal_arns. Requires SERVICE_CONTROL_POLICY in enabled_policy_types."
  type        = bool
  nullable    = false
  default     = false
}

variable "security_services_scp_description" {
  description = "(Optional) Description of the Deny Security Service Tampering SCP."
  type        = string
  nullable    = false
  default     = "Denies actions that stop, disable, or delete CloudTrail, AWS Config, GuardDuty, and Security Hub in member accounts."
}

variable "security_services_scp_exempted_principal_arns" {
  description = "(Optional) List of IAM principal ARNs (wildcards allowed, e.g. arn:aws:iam::*:role/DelegatedSecurityAdminRole) excluded from the deny via an ArnNotLike condition on aws:PrincipalARN, so delegated-administrator, break-glass, or automation roles that legitimately manage these security services are not locked out. When empty, no ArnNotLike condition is added. Defaults to []."
  type        = list(string)
  nullable    = false
  default     = []
}

variable "security_services_scp_name" {
  description = "(Optional) Name of the Deny Security Service Tampering SCP. Used as the name of the aws_organizations_policy created via the policy module."
  type        = string
  nullable    = false
  default     = "DenySecurityServiceTampering"
}

variable "security_services_scp_target_ids" {
  description = "(Optional) List of organization root, OU, or account IDs to attach the Deny Security Service Tampering SCP to. When null and attach_security_services_scp is true, the SCP is attached to the organization root. Defaults to null."
  type        = list(string)
  default     = null
}

############################################################
# Deny Root User Actions Service Control Policy
############################################################

variable "attach_root_actions_scp" {
  description = "(Optional) If true, attaches the Deny Root User Actions SCP to the targets in root_actions_scp_target_ids (defaulting to the organization root). When false, the policy is created but not attached. Defaults to true."
  type        = bool
  nullable    = false
  default     = true
}

variable "enable_root_actions_scp" {
  description = "(Optional) If true, creates a Service Control Policy (SCP) which denies all actions taken by the account root user in member accounts, except the actions in root_actions_scp_exempted_actions. Opt-in: defaults to false because an overly narrow exemption list can lock out legitimate root-only recovery flows; test in a non-production OU before wider rollout. Requires SERVICE_CONTROL_POLICY in enabled_policy_types."
  type        = bool
  nullable    = false
  default     = false
}

variable "root_actions_scp_description" {
  description = "(Optional) Description of the Deny Root User Actions SCP."
  type        = string
  nullable    = false
  default     = "Denies all actions taken by the account root user in member accounts, except the built-in and caller-supplied exempted actions."
}

variable "root_actions_scp_exempted_actions" {
  description = "(Optional) Additional actions merged into the built-in NotAction allowlist so legitimate root-only actions are not denied. The built-in list already covers the AWS-documented tasks that require root user credentials and are not exempted via the aws:AssumedRoot condition (S3 bucket-policy and MFA Delete recovery, SQS queue-policy recovery, billing/Support-plan changes, and EC2 Reserved Instance Marketplace seller registration). It deliberately does NOT exempt broad iam:* actions for the 'restore IAM user permissions if locked out' scenario -- add iam actions here yourself if you want that break-glass path. Defaults to []."
  type        = list(string)
  nullable    = false
  default     = []
}

variable "root_actions_scp_name" {
  description = "(Optional) Name of the Deny Root User Actions SCP. Used as the name of the aws_organizations_policy created via the policy module."
  type        = string
  nullable    = false
  default     = "DenyRootUserActions"
}

variable "root_actions_scp_target_ids" {
  description = "(Optional) List of organization root, OU, or account IDs to attach the Deny Root User Actions SCP to. When null and attach_root_actions_scp is true, the SCP is attached to the organization root. Defaults to null."
  type        = list(string)
  default     = null
}

############################################################
# Network Access Service Control Policy
############################################################

variable "enable_network_access_scp" {
  description = "(Optional) Creates a policy denying covered member-account requests outside approved networks, not a country-based authentication blocker. Requires ALL features, SERVICE_CONTROL_POLICY, and at least one approved public CIDR or private endpoint. Opt-in; creation alone does not attach it."
  type        = bool
  nullable    = false
  default     = false
}

variable "attach_network_access_scp" {
  description = "(Optional) Explicitly opts into enforcement. Requires enable_network_access_scp. Null targets select the organization root; supply pilot OU/account IDs first. Defaults to false, unlike the older SCP attachment toggles."
  type        = bool
  nullable    = false
  default     = false

  validation {
    condition     = !var.attach_network_access_scp || var.enable_network_access_scp
    error_message = "attach_network_access_scp requires enable_network_access_scp = true."
  }
}

variable "network_access_scp_allowed_public_cidrs" {
  description = "(Optional) Approved corporate public IPv4/IPv6 CIDR ranges. Both families are supported; unlisted sources are denied. CIDRs are canonicalized and deduplicated. No default addresses, no /0 ranges, and no country-database expansion. Callers must verify ownership, geography, and the combined scope of the ranges."
  type        = list(string)
  nullable    = false
  default     = []

  validation {
    condition = alltrue([
      for cidr in var.network_access_scp_allowed_public_cidrs :
      can(cidrsubnet(cidr, 0, 0)) && can(regex("/[0-9]+$", cidr)) &&
      can(cidrsubnet("${cidrhost(cidr, 0)}/${tonumber(split("/", cidr)[1])}", 0, 0))
    ])
    error_message = "network_access_scp_allowed_public_cidrs must contain valid IPv4 or IPv6 CIDR ranges with an explicit prefix length that remains valid after canonicalization."
  }

  validation {
    condition = alltrue([
      for cidr in var.network_access_scp_allowed_public_cidrs :
      try(tonumber(split("/", cidr)[1]) != 0, true)
    ])
    error_message = "network_access_scp_allowed_public_cidrs must not contain unrestricted /0 ranges."
  }

  validation {
    condition = alltrue([
      for cidr in var.network_access_scp_allowed_public_cidrs : !try(
        can(cidrnetmask(cidr)) ? (
          (split(".", cidrhost(cidr, 0))[0] == "10" && tonumber(split("/", cidr)[1]) >= 8) ||
          (split(".", cidrhost(cidr, 0))[0] == "172" && tonumber(split("/", cidr)[1]) >= 12 &&
          tonumber(split(".", cidrhost(cidr, 0))[1]) >= 16 && tonumber(split(".", cidrhost(cidr, 0))[1]) <= 31) ||
          (split(".", cidrhost(cidr, 0))[0] == "192" && split(".", cidrhost(cidr, 0))[1] == "168" &&
          tonumber(split("/", cidr)[1]) >= 16)
          ) : (
          tonumber(split("/", cidr)[1]) >= 7 && contains(["fc", "fd"], substr(lower(cidrhost(cidr, 0)), 0, 2))
        ),
        false
      )
    ])
    error_message = "Public source CIDRs must not be wholly inside RFC 1918 private IPv4 or unique-local IPv6 networks. For private connectivity, approve exact VPC endpoint IDs instead."
  }
}

variable "network_access_scp_allowed_vpce_ids" {
  description = "(Optional) Exact approved VPC endpoint IDs. An approved endpoint is an alternative to an approved public source IP; other endpoints and missing context are denied. Protect endpoint/network access separately. Empty means no private-path exception."
  type        = list(string)
  nullable    = false
  default     = []

  validation {
    condition = alltrue([
      for id in var.network_access_scp_allowed_vpce_ids :
      can(regex("^vpce-([0-9a-f]{8}|[0-9a-f]{17})$", id))
    ])
    error_message = "network_access_scp_allowed_vpce_ids must contain exact VPC endpoint IDs, not wildcards or VPC IDs."
  }
}

variable "network_access_scp_exempted_role_arns" {
  description = "(Optional) Exact IAM role ARNs exempt from this deny. Supports printable ASCII role paths up to 512 characters and role names up to 64 characters. Defaults to none. Wildcards, policy-variable expressions, users, root, and assumed-role session ARNs are rejected. Exceptions reduce coverage; restrict role trust, assumption, passing, and modification separately."
  type        = list(string)
  nullable    = false
  default     = []

  validation {
    condition = alltrue([
      for arn in var.network_access_scp_exempted_role_arns :
      can(regex("^arn:aws(-[a-z]+)*:iam::[0-9]{12}:role/([!-~]+/)?[A-Za-z0-9+=,.@_-]{1,64}$", arn)) &&
      !can(regex("[*?]|\\$\\{", arn))
    ])
    error_message = "network_access_scp_exempted_role_arns must contain exact IAM role ARNs with a 12-digit account ID, printable ASCII paths, valid role names, and no wildcards or policy-variable expressions."
  }

  validation {
    condition = alltrue([
      for arn in var.network_access_scp_exempted_role_arns :
      try(length(regex(":role(/.*/|/)[^/]+$", arn)[0]) <= 512, true)
    ])
    error_message = "Each exempted role ARN must have an IAM path of at most 512 characters, including its leading and trailing slashes."
  }
}

variable "network_access_scp_target_ids" {
  description = "(Optional) Organization root, OU, or account IDs. With creation and attachment enabled, null selects the root, [] attaches nowhere, and an explicit list selects pilot targets. Duplicates are ignored. Explicit IDs must be known at plan time. Switching between null and an explicit list containing the same root requires the state move documented in README.md to avoid detach/reattach."
  type        = list(string)
  default     = null

  validation {
    condition = var.network_access_scp_target_ids == null ? true : alltrue([
      for id in var.network_access_scp_target_ids :
      can(regex("^(r-[a-z0-9]{4,32}|ou-[a-z0-9]{4,32}-[a-z0-9]{8,32}|[0-9]{12})$", id))
    ])
    error_message = "network_access_scp_target_ids must contain organization root, OU, or 12-digit account IDs."
  }
}

variable "network_access_scp_name" {
  description = "(Optional) Name of the network access SCP."
  type        = string
  nullable    = false
  default     = "DenyAccessOutsideApprovedNetworks"
}

variable "network_access_scp_description" {
  description = "(Optional) Description of the network access SCP."
  type        = string
  nullable    = false
  default     = "Denies covered member-account requests outside approved public networks or private endpoints; not a country-based sign-in restriction."
}

variable "network_access_scp_skip_destroy" {
  description = "(Optional) Retain the policy when removed from state/configuration. This does not retain its attachments; attachment retention is controlled separately. Does not prevent policy updates."
  type        = bool
  nullable    = false
  default     = false
}

variable "network_access_scp_attachment_skip_destroy" {
  description = "(Optional) Retain attachments when removed from state/configuration. WARNING: retained attachments keep enforcing the policy even when attach_network_access_scp becomes false, and can prevent policy deletion. Leave false for normal managed rollback."
  type        = bool
  nullable    = false
  default     = false
}

############################################################
# General Variables
############################################################

variable "enable_organization_backup" {
  description = "(Optional) If true, enables the organization backup policy. Defaults to false."
  type        = bool
  nullable    = false
  default     = false
}

variable "tags" {
  description = "(Optional) A map of tags to assign to the AWS Organization. Tags are key-value pairs that help organize and manage resources."
  type        = map(string)
  nullable    = false
  default = {
    terraform = "true"
  }
}
