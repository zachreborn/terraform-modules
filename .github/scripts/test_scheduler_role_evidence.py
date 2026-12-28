"""Ensure the focused Scheduler evidence checker rejects false positives."""

import copy
import unittest

from check_scheduler_deferred_roles import CASES, verify_case
from check_scheduler_role_evidence import (
    APPLIED,
    IDENTITY,
    INITIAL,
    SCHEDULE,
    TESTFILE,
    EvidenceError,
    safe_error,
    verify,
)


def fixture():
    """Build the minimal successful native-test evidence envelope."""
    instances = [
        {"address": IDENTITY, "values": {"output": "synthetic-role"}},
        {"address": SCHEDULE, "values": {"target": [{"role_arn": "synthetic-role"}]}},
    ]
    changes = [
        {
            "address": IDENTITY,
            "change": {"actions": ["create"], "after_unknown": {"output": True}},
        },
        {
            "address": SCHEDULE,
            "change": {
                "actions": ["create"],
                "after_unknown": {"target": [{"role_arn": True}]},
            },
        },
    ]
    plan = {
        "resource_changes": changes,
        "planned_values": {"root_module": {"resources": copy.deepcopy(instances)}},
        "output_changes": {
            "external_role_arn": {"after_unknown": True},
            "schedule": {"after_unknown": {"target_role_arn": True}},
        },
    }
    return [
        {
            "type": "test_plan",
            "@testfile": TESTFILE,
            "@testrun": INITIAL,
            "test_plan": plan,
        },
        {
            "type": "test_run",
            "@testfile": TESTFILE,
            "@testrun": INITIAL,
            "test_run": {"status": "pass"},
        },
        {
            "type": "test_state",
            "@testfile": TESTFILE,
            "@testrun": APPLIED,
            "test_state": {"values": {"root_module": {"resources": instances}}},
        },
        {
            "type": "test_run",
            "@testfile": TESTFILE,
            "@testrun": APPLIED,
            "test_run": {"status": "pass"},
        },
        {
            "type": "test_summary",
            "test_summary": {
                "status": "pass",
                "passed": 2,
                "failed": 0,
                "errored": 0,
                "skipped": 0,
            },
        },
    ]


class EvidenceTests(unittest.TestCase):
    """Fail on absent evidence, known identities, hidden resources or bad wiring."""

    def test_valid_evidence(self):
        """Accept the complete successful envelope."""
        verify([{"type": "test_file", "@testfile": TESTFILE}, *fixture()])

    def test_safe_failure_details(self):
        """Useful static reasons survive while arbitrary exception data does not."""
        self.assertEqual(safe_error(EvidenceError("Missing plan")), "Missing plan")
        self.assertEqual(
            safe_error(KeyError("after_unknown")),
            "Missing evidence key: after_unknown",
        )
        for error in (
            KeyError("synthetic-private-value"),
            ValueError("synthetic-private-value"),
            TypeError("synthetic-private-value"),
        ):
            with self.subTest(kind=type(error).__name__):
                self.assertEqual(safe_error(error), type(error).__name__)

    def test_missing_records(self):
        """Every record is necessary to establish success."""
        for index in range(len(fixture())):
            records = fixture()
            del records[index]
            with self.subTest(index=index), self.assertRaises((ValueError, KeyError)):
                verify(records)

    def test_rejects_known_identity(self):
        """A literal substitute must not satisfy the unknown-value regression."""
        records = fixture()
        records[0]["test_plan"]["resource_changes"][0]["change"]["after_unknown"] = {}
        with self.assertRaises(KeyError):
            verify(records)

    def test_rejects_nested_context_lookup(self):
        """Data reads may appear only in planned values, not resource changes."""
        records = fixture()
        records[0]["test_plan"]["planned_values"]["root_module"]["child_modules"] = [
            {
                "resources": [
                    {
                        "address": "module.schedule.data.aws_region.current[0]",
                        "values": {},
                    }
                ]
            },
        ]
        with self.assertRaises(ValueError):
            verify(records)

    def test_rejects_incorrect_target(self):
        """Public output assertions alone cannot prove private target wiring."""
        records = fixture()
        state = records[2]["test_state"]["values"]["root_module"]["resources"]
        state[1]["values"]["target"][0]["role_arn"] = "wrong-role"
        with self.assertRaises(ValueError):
            verify(records)


def deferred_fixture(name):
    """Represent a deferred precondition failure before native test cleanup."""
    return [
        {
            "type": "test_run",
            "@testrun": f"{name}_plan",
            "test_run": {"status": "pass"},
        },
        {
            "type": "test_plan",
            "@testrun": f"{name}_plan",
            "test_plan": {
                "output_changes": {"external_role_arn": {"after_unknown": True}},
            },
        },
        {
            "type": "test_run",
            "@testrun": f"{name}_apply",
            "test_run": {"status": "error"},
        },
        {
            "type": "diagnostic",
            "@testrun": f"{name}_apply",
            "diagnostic": {
                "severity": "error",
                "summary": "Resource precondition failed",
                "detail": CASES[name],
            },
        },
        {"type": "test_cleanup"},
        {
            "type": "test_summary",
            "test_summary": {
                "status": "error",
                "passed": 1,
                "failed": 0,
                "errored": 1,
                "skipped": 0,
            },
        },
    ]


class DeferredEvidenceTests(unittest.TestCase):
    """Do not confuse initialization/cleanup failures with the intended failure."""

    def test_expected_apply_failures(self):
        """Both semantic failure paths satisfy the checker."""
        for name, message in CASES.items():
            with self.subTest(name=name):
                verify_case(deferred_fixture(name), name, message)

    def test_cleanup_only_failure_is_insufficient(self):
        """A precondition encountered only during cleanup does not prove apply."""
        records = deferred_fixture("external_null")
        records[3], records[4] = records[4], records[3]
        with self.assertRaises(ValueError):
            verify_case(records, "external_null", CASES["external_null"])

    def test_wrong_diagnostic_fails(self):
        """Unrelated engine/provider failures are never accepted."""
        records = deferred_fixture("external_null")
        records[3]["diagnostic"]["summary"] = "Missing required provider"
        with self.assertRaises(ValueError):
            verify_case(records, "external_null", CASES["external_null"])

    def test_known_identity_fails(self):
        """A known null or literal must not substitute for a deferred identity."""
        records = deferred_fixture("external_null")
        records[1]["test_plan"]["output_changes"]["external_role_arn"] = {
            "after_unknown": False,
        }
        with self.assertRaises(ValueError):
            verify_case(records, "external_null", CASES["external_null"])


if __name__ == "__main__":
    unittest.main()
