"""Verify the computed-role fixture's unknown metadata and private target wiring."""

import argparse
import json
from pathlib import Path

TESTFILE = "tests/computed_external_role.tftest.hcl"
INITIAL = "computed_external_initial_plan"
APPLIED = "computed_external_wiring"
IDENTITY = "terraform_data.external_role_identity"
SCHEDULE = "module.schedule.aws_scheduler_schedule.this"
SCHEMA_KEYS = {
    "@testrun",
    "actions",
    "address",
    "after_unknown",
    "change",
    "detail",
    "diagnostic",
    "errored",
    "external_role_arn",
    "failed",
    "output",
    "output_changes",
    "passed",
    "planned_values",
    "resource_changes",
    "role_arn",
    "root_module",
    "schedule",
    "severity",
    "skipped",
    "status",
    "summary",
    "target",
    "target_role_arn",
    "test_run",
    "test_summary",
    "type",
    "values",
}


class EvidenceError(ValueError):
    """A validation failure whose message is a static, safe diagnostic."""


def require(condition, message):
    """Reject missing or mismatched evidence without printing state values."""
    if not condition:
        raise EvidenceError(message)


def safe_error(error):
    """Expose static reasons and allowlisted schema keys, never arbitrary data."""
    if isinstance(error, EvidenceError):
        return str(error)
    if isinstance(error, KeyError) and error.args:
        key = error.args[0]
        if isinstance(key, str) and key in SCHEMA_KEYS:
            return f"Missing evidence key: {key}"
    return type(error).__name__


def resources(module):
    """Flatten actual instances, including data sources in nested modules."""
    result = {item["address"]: item["values"] for item in module.get("resources", [])}
    for child in module.get("child_modules", []):
        result.update(resources(child))
    return result


def verify(records):
    """Require a passing fresh plan and apply, not just absent known values."""
    evidence = {}
    passed = []
    summary = None
    for record in records:
        require(record.get("@level") != "error", "Engine reported an error")
        kind = record["type"]
        if kind == "test_summary":
            require(summary is None, "Duplicate summary")
            summary = record["test_summary"]
        if record.get("@testfile") != TESTFILE or kind not in (
            "test_run",
            "test_plan",
            "test_state",
        ):
            continue
        run = record["@testrun"]
        if kind == "test_run" and record["test_run"]["status"] == "pass":
            passed.append(run)
        if kind in ("test_plan", "test_state"):
            key = (run, kind)
            require(key not in evidence, "Duplicate evidence")
            evidence[key] = record[kind]
    require(passed == [INITIAL, APPLIED], "Both runs must pass in plan/apply order")
    require(
        summary is not None
        and summary["status"] == "pass"
        and summary["passed"] == 2
        and all(summary[key] == 0 for key in ("failed", "errored", "skipped")),
        "Missing or unsuccessful two-run summary",
    )
    plan = evidence[(INITIAL, "test_plan")]
    changes = plan["resource_changes"]
    require(len(changes) == 2, "Expected exactly two resource changes")
    require(
        {item["address"] for item in changes} == {IDENTITY, SCHEDULE},
        "Fresh plan must contain only the built-in identity and schedule",
    )
    changes = {item["address"]: item["change"] for item in changes}
    require(
        all(change["actions"] == ["create"] for change in changes.values()),
        "Fixture must start with fresh state",
    )
    role_unknown = plan["output_changes"]["schedule"]["after_unknown"]
    require(
        changes[IDENTITY]["after_unknown"]["output"] is True
        and changes[SCHEDULE]["after_unknown"]["target"][0]["role_arn"] is True
        and plan["output_changes"]["external_role_arn"]["after_unknown"] is True
        and role_unknown["target_role_arn"] is True,
        "Identity, actual target and role outputs must be explicitly unknown",
    )
    require(
        set(resources(plan["planned_values"]["root_module"])) == {IDENTITY, SCHEDULE},
        "External mode must not include internal IAM or context lookups",
    )
    state = resources(evidence[(APPLIED, "test_state")]["values"]["root_module"])
    require(set(state) == {IDENTITY, SCHEDULE}, "Unexpected applied instances")
    require(
        state[SCHEDULE]["target"][0]["role_arn"] == state[IDENTITY]["output"],
        "Resolved computed identity must reach the actual schedule target",
    )


def main():
    """Read only the focused fixture's verbose native-test JSON lines."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("test_output", type=Path)
    args = parser.parse_args()
    try:
        with args.test_output.open(encoding="utf-8") as stream:
            verify(json.loads(line) for line in stream)
    except (OSError, ValueError, KeyError, TypeError, IndexError) as error:
        parser.exit(
            1,
            f"Scheduler computed-role evidence failed: {safe_error(error)}.\n",
        )
    print("Scheduler computed-role evidence passed.")


if __name__ == "__main__":
    main()
