"""Ensure the focused Scheduler evidence checker rejects false positives."""

import copy
import unittest

from check_scheduler_role_evidence import (
    APPLIED,
    IDENTITY,
    INITIAL,
    SCHEDULE,
    TESTFILE,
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


if __name__ == "__main__":
    unittest.main()
