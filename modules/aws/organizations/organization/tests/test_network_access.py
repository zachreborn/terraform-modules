"""Offline plan-wiring and condition checks; not a replacement for AWS tests.

Initialize this module and its parent with backend disabled, then run Python 3.
OpenTofu executes only their plan-only, mocked network_access.tftest.hcl suites.
Verbose plans stay in memory; no credentials, backend, or AWS calls are needed.
"""

import ipaddress
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

MODULE = Path(__file__).resolve().parents[1]
POLICY_MODULE = 'module.network_access_scp["network_access_scp"]'
POLICY_ADDRESS = f"{POLICY_MODULE}.aws_organizations_policy.this"
WRAPPER_POLICY_ADDRESS = f'module.organization["this"].{POLICY_ADDRESS}'
ATTACHMENT_ADDRESS = "aws_organizations_policy_attachment.network_access_scp"


def mocked_plans(module):
    """Collect verbose plans from one module's native plan-only test suite."""
    result = subprocess.run(
        [
            "tofu",
            f"-chdir={module}",
            "test",
            "-json",
            "-verbose",
            "-filter=tests/network_access.tftest.hcl",
        ],
        capture_output=True,
        text=True,
        check=False,
        timeout=120,
    )
    if result.returncode:
        # Do not dump verbose plans or arbitrary diagnostics to output.
        raise RuntimeError("Mocked native tests failed; run them directly.")
    plans = {}
    for line in result.stdout.splitlines():
        event = json.loads(line)
        if event.get("type") == "test_plan":
            plans[event["@testrun"]] = event["test_plan"]
    return plans


def planned_resources(plan):
    """Index actual planned resource attributes by their complete addresses."""
    resources = {}
    for change in plan["resource_changes"]:
        resources[change["address"]] = change["change"]["after"]
    return resources


def denied_by_network_statement(policy, context):
    """Evaluate only the four operators emitted here, rejecting unknown ones.

    This intentionally models this statement, not the entire AWS policy engine.
    Missing keys match each IfExists condition. Conditions and keys are AND-ed;
    values under the negated address/equality operators are NOR-ed.
    """
    statements = policy["Statement"]
    if len(statements) != 1:
        raise ValueError("Expected one network deny statement")
    statement = statements[0]
    scope = {"Effect": "Deny", "Action": "*", "Resource": "*"}
    if any(statement[key] != value for key, value in scope.items()):
        raise ValueError("Unexpected statement scope")
    results = []
    for operator, conditions in statement["Condition"].items():
        for key, expected in conditions.items():
            if operator not in {
                "BoolIfExists",
                "NotIpAddressIfExists",
                "StringNotEqualsIfExists",
                "ArnNotEqualsIfExists",
            }:
                raise ValueError("Unexpected condition operator")
            if key not in context:
                results.append(True)
            elif operator == "BoolIfExists":
                results.append(str(context[key]).lower() == expected)
            elif operator == "NotIpAddressIfExists":
                address = ipaddress.ip_address(context[key])
                results.append(
                    not any(address in ipaddress.ip_network(cidr) for cidr in expected),
                )
            else:
                results.append(context[key] not in expected)
    return all(results)


class NetworkAccessTests(unittest.TestCase):
    """Check child-resource wiring and network conditions using mocked plans."""

    @classmethod
    def setUpClass(cls):
        """Collect verbose plans from the native plan-only test suite."""
        cls.plans = mocked_plans(MODULE)

    def resource(self, run, address=POLICY_ADDRESS):
        """Return the planned attributes of an expected child resource."""
        return planned_resources(self.plans[run])[address]

    def policy(self, run):
        """Decode the policy content passed to the actual child resource."""
        return json.loads(self.resource(run)["content"])

    def test_default_child_wiring(self):
        """Verify default metadata, tags, retention, and policy-content wiring."""
        run = "public_only_policy_is_created_unattached"
        resource = self.resource(run)
        self.assertEqual(resource["name"], "DenyAccessOutsideApprovedNetworks")
        self.assertEqual(resource["type"], "SERVICE_CONTROL_POLICY")
        self.assertEqual(
            resource["description"],
            "Denies covered member-account requests outside approved public "
            "networks or private endpoints; not a country-based sign-in restriction.",
        )
        self.assertFalse(resource["skip_destroy"])
        self.assertEqual(
            resource["tags"],
            {"Name": "DenyAccessOutsideApprovedNetworks", "terraform": "true"},
        )
        output = self.plans[run]["output_changes"]["network_access_scp_content"]
        self.assertEqual(resource["content"], output["after"])

    def test_custom_metadata_and_retention_reach_child(self):
        """Verify caller overrides reach the child policy without substitution."""
        resource = self.resource("attachment_retention_is_explicit")
        self.assertEqual(resource["name"], "ReviewedNetworkPerimeter")
        self.assertEqual(
            resource["description"],
            "Reviewed deployment configuration.",
        )
        self.assertEqual(resource["type"], "SERVICE_CONTROL_POLICY")
        self.assertTrue(resource["skip_destroy"])
        self.assertEqual(
            resource["tags"],
            {"Name": "ExplicitTagOverride", "Team": "Security"},
        )

    def test_public_source_truth_table(self):
        """Check public sources, missing context, and AWS service exceptions."""
        policy = self.policy("public_only_policy_is_created_unattached")
        cases = [
            ({"aws:SourceIp": "203.0.113.42"}, False),
            ({"aws:SourceIp": "2001:db8:1234::42"}, False),
            ({"aws:SourceIp": "198.51.100.42"}, True),
            ({"aws:SourceIp": "2001:db8:ffff::42"}, True),
            ({"aws:SourceVpce": "vpce-0123456789abcdef0"}, True),
            ({}, True),
            ({"aws:PrincipalIsAWSService": "true"}, False),
            ({"aws:ViaAWSService": "true"}, False),
            ({"aws:ViaAWSService": "false"}, True),
            (
                {
                    "aws:PrincipalIsAWSService": "false",
                    "aws:ViaAWSService": "false",
                },
                True,
            ),
        ]
        for context, expected in cases:
            with self.subTest(context=context):
                self.assertEqual(denied_by_network_statement(policy, context), expected)

    def test_dual_path_and_exact_exception_truth_table(self):
        """Check alternative network paths and exact, rather than prefix, roles."""
        policy = self.policy("dual_path_and_exact_role_exceptions_share_one_condition")
        cases = [
            ({"aws:SourceIp": "203.0.113.42"}, False),
            ({"aws:SourceVpce": "vpce-0123456789abcdef0"}, False),
            (
                {
                    "aws:SourceIp": "198.51.100.42",
                    "aws:SourceVpce": "vpce-0123456789abcdef0",
                },
                False,
            ),
            (
                {
                    "aws:SourceIp": "203.0.113.42",
                    "aws:SourceVpce": "vpce-aaaaaaaaaaaaaaaaa",
                },
                False,
            ),
            ({"aws:SourceVpce": "vpce-aaaaaaaaaaaaaaaaa"}, True),
            ({"aws:PrincipalArn": "arn:aws:iam::111111111111:role/Recovery"}, False),
            (
                {
                    "aws:PrincipalArn": "arn:aws:iam::222222222222:role/platform/Automation",
                },
                False,
            ),
            (
                {"aws:PrincipalArn": "arn:aws:iam::111111111111:role/RecoveryExtra"},
                True,
            ),
            ({}, True),
        ]
        for context, expected in cases:
            with self.subTest(context=context):
                self.assertEqual(denied_by_network_statement(policy, context), expected)

    def test_private_only_fails_closed_for_public_and_missing_context(self):
        """Reject public or missing context when only endpoints are approved."""
        policy = self.policy("private_only_policy_has_no_public_exception")
        endpoint = {"aws:SourceVpce": "vpce-0123456789abcdef0"}
        public_source = {"aws:SourceIp": "************"}
        self.assertFalse(denied_by_network_statement(policy, endpoint))
        self.assertTrue(denied_by_network_statement(policy, public_source))
        self.assertTrue(denied_by_network_statement(policy, {}))

    def test_all_covered_identity_types_share_perimeter(self):
        """Keep root, users, workforce sessions, and ordinary roles covered."""
        policy = self.policy("dual_path_and_exact_role_exceptions_share_one_condition")
        principals = [
            "arn:aws:iam::123456789012:root",
            "arn:aws:iam::123456789012:user/Administrator",
            "arn:aws:iam::123456789012:role/AlternateFederation",
            "arn:aws:iam::123456789012:role/Workload",
            (
                "arn:aws:iam::123456789012:role/aws-reserved/"
                "sso.amazonaws.com/us-east-2/AWSReservedSSO_Admin_1234567890abcdef"
            ),
        ]
        for principal in principals:
            with self.subTest(principal=principal):
                context = {"aws:PrincipalArn": principal}
                self.assertTrue(denied_by_network_statement(policy, context))

    def test_requested_region_does_not_bypass_network(self):
        """Ensure a United States endpoint Region cannot bypass network checks."""
        policy = self.policy("dual_path_and_exact_role_exceptions_share_one_condition")
        for region in ("us-east-1", "us-west-2", "eu-west-1"):
            with self.subTest(region=region):
                context = {"aws:RequestedRegion": region}
                self.assertTrue(denied_by_network_statement(policy, context))

    def test_root_target_state_moves_preserve_attachment(self):
        """Exercise both documented address moves against temporary mock state."""
        attrs = self.resource(
            "root_attachment_requires_explicit_opt_in",
            f'{ATTACHMENT_ADDRESS}["root"]',
        )
        for source_key, target_key in (
            ("root", "r-abcd1234"),
            ("r-abcd1234", "root"),
        ):
            with (
                self.subTest(source=source_key),
                tempfile.TemporaryDirectory(prefix="network-state-move-") as tmp,
            ):
                before = Path(tmp) / "before.tfstate"
                after = Path(tmp) / "after.tfstate"
                state = {
                    "version": 4,
                    "serial": 1,
                    "lineage": "4590bc7a-ae77-4d13-a40b-2fa1a4fd6cf5",
                    "outputs": {},
                    "resources": [
                        {
                            "mode": "managed",
                            "type": "aws_organizations_policy_attachment",
                            "name": "network_access_scp",
                            "provider": 'provider["registry.opentofu.org/hashicorp/aws"]',
                            "instances": [
                                {
                                    "index_key": source_key,
                                    "schema_version": 0,
                                    "attributes": attrs,
                                }
                            ],
                        }
                    ],
                }
                before.write_text(json.dumps(state), encoding="utf-8")
                result = subprocess.run(
                    [
                        "tofu",
                        f"-chdir={MODULE}",
                        "state",
                        "mv",
                        f"-state={before}",
                        f"-state-out={after}",
                        f'{ATTACHMENT_ADDRESS}["{source_key}"]',
                        f'{ATTACHMENT_ADDRESS}["{target_key}"]',
                    ],
                    capture_output=True,
                    text=True,
                    check=False,
                    timeout=30,
                )
                self.assertEqual(result.returncode, 0)
                moved = json.loads(after.read_text(encoding="utf-8"))
                instance = moved["resources"][0]["instances"][0]
                self.assertEqual(instance["index_key"], target_key)
                self.assertEqual(instance["attributes"], attrs)


class OrganizationWrapperTests(unittest.TestCase):
    """Inspect actual child resources reached through the composed wrapper."""

    @classmethod
    def setUpClass(cls):
        """Collect the parent module's native network-policy plans."""
        cls.plans = mocked_plans(MODULE.parent)

    def test_all_network_fields_reach_actual_resources(self):
        """Verify all ten settings affect the composed policy and attachment."""
        for run in (
            "wrapper_network_all_fields_are_forwarded",
            "wrapper_network_top_level_overrides_are_forwarded",
        ):
            with self.subTest(run=run):
                self.check_wrapper_resource_forwarding(run)

    def check_wrapper_resource_forwarding(self, run):
        """Inspect each actual resource reached through either input interface."""
        plan = self.plans[run]
        resources = planned_resources(plan)
        policy = resources[WRAPPER_POLICY_ADDRESS]
        expected = {
            "name": "WrapperNetworkPerimeter",
            "description": "Wrapper-specific network policy.",
            "type": "SERVICE_CONTROL_POLICY",
            "skip_destroy": True,
            "tags": {"Name": "WrapperNetworkPerimeter", "Team": "Security"},
        }
        for key, value in expected.items():
            with self.subTest(attribute=key):
                self.assertEqual(policy[key], value)
        output = plan["output_changes"]["organization"]["after"]
        self.assertEqual(policy["content"], output["network_access_scp_content"])
        attachments = []
        for address, attrs in resources.items():
            if f".{ATTACHMENT_ADDRESS}[" in address:
                attachments.append(attrs)
        self.assertEqual(len(attachments), 1)
        self.assertEqual(attachments[0]["target_id"], "222222222222")
        self.assertEqual(attachments[0]["policy_id"], output["network_access_scp_id"])
        self.assertTrue(attachments[0]["skip_destroy"])

    def test_wrapper_defaults_do_not_create_a_network_policy(self):
        """Keep omitted wrapper settings from enabling policy enforcement."""
        plan = self.plans["wrapper_network_defaults_remain_disabled"]
        resources = planned_resources(plan)
        self.assertNotIn(WRAPPER_POLICY_ADDRESS, resources)
        self.assertFalse(any(f".{ATTACHMENT_ADDRESS}[" in addr for addr in resources))

    def test_false_retention_overrides_reach_resources(self):
        """Keep explicit false retention overrides from falling back to true."""
        resources = planned_resources(
            self.plans["wrapper_explicit_false_overrides_retention"],
        )
        policy = resources[WRAPPER_POLICY_ADDRESS]
        prefix = 'module.organization["this"]'
        address = f'{prefix}.{ATTACHMENT_ADDRESS}["222222222222"]'
        self.assertFalse(policy["skip_destroy"])
        self.assertFalse(resources[address]["skip_destroy"])

    def test_empty_lists_clear_actual_network_resources(self):
        """Ensure empty override lists clear exceptions and managed targets."""
        plan = self.plans["wrapper_empty_lists_clear_nested_configuration"]
        resources = planned_resources(plan)
        policy = resources[WRAPPER_POLICY_ADDRESS]
        output = plan["output_changes"]["organization"]["after"]
        self.assertEqual(policy["content"], output["network_access_scp_content"])
        self.assertFalse(any(f".{ATTACHMENT_ADDRESS}[" in addr for addr in resources))


if __name__ == "__main__":
    unittest.main()
