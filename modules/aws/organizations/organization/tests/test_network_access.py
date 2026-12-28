"""Offline plan-wiring and condition checks; not a replacement for AWS tests.

After backend-disabled module initialization, run this file with Python 3.
OpenTofu executes only the plan-only, mocked network_access.tftest.hcl suite.
Verbose plans stay in memory; no credentials, backend, or AWS calls are needed.
"""

import ipaddress
import json
import subprocess
import unittest
from pathlib import Path

MODULE = Path(__file__).resolve().parents[1]
POLICY_MODULE = 'module.network_access_scp["network_access_scp"]'
POLICY_ADDRESS = f"{POLICY_MODULE}.aws_organizations_policy.this"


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
        result = subprocess.run(
            [
                "tofu",
                f"-chdir={MODULE}",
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
        events = [json.loads(line) for line in result.stdout.splitlines()]
        cls.plans = {}
        for event in events:
            if event.get("type") == "test_plan":
                cls.plans[event["@testrun"]] = event["test_plan"]

    def resource(self, run, address=POLICY_ADDRESS):
        """Return the planned attributes of an expected child resource."""
        changes = self.plans[run]["resource_changes"]
        for change in changes:
            if change["address"] == address:
                return change["change"]["after"]
        raise LookupError(f"Missing expected mocked resource: {address}")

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


if __name__ == "__main__":
    unittest.main()
