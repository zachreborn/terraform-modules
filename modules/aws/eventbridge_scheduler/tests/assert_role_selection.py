"""Verify verbose native-test evidence; never substitute absent evidence for success."""

import argparse
import json
import re
import sys
from pathlib import Path

ACCOUNT = "123456789012"
ROLE = f"arn:aws:iam::{ACCOUNT}:role/mock-scheduler-role"
POLICY = f"arn:aws:iam::{ACCOUNT}:policy/mock-invoke-policy"
EXTERNAL = f"arn:aws:iam::{ACCOUNT}:role/external-role"
COMPUTED = f"arn:aws:iam::{ACCOUNT}:role/computed-external-role"
TARGET = f"arn:aws:lambda:us-east-1:{ACCOUNT}:function:example"
CREATED_ONLY = (
    "target_role_name",
    "target_invoke_policy_arn",
    "target_assume_role_policy_json",
    "target_invoke_policy_json",
)
MATRIX = {
    "legacy_internal_baseline": True,
    "explicit_null_internal": True,
    "legacy_external_literal": False,
    "explicit_null_external": False,
    "explicit_internal": True,
    "explicit_external_literal": False,
    "explicit_external_ecs": False,
    "explicit_external_universal": False,
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def equal(actual, expected, label):
    require(
        type(actual) is type(expected) and actual == expected,
        f"{label}: expected {expected!r}, got {actual!r}",
    )


def inventory(module):
    """Flatten actual instances, not static configuration or depends_on entries."""
    result = {}
    for resource in module.get("resources", []):
        address = resource["address"]
        require(address not in result, f"Duplicate resource: {address}")
        result[address] = resource["values"]
    for child in module.get("child_modules", []):
        nested = inventory(child)
        require(not result.keys() & nested.keys(), "Duplicate child resource")
        result.update(nested)
    return result


def output_values(values):
    return {name: item["value"] for name, item in values["outputs"].items()}


def external_outputs(outputs, role):
    equal(outputs["target_role_created"], False, "external creation decision")
    if role is not None:
        equal(outputs["target_role_arn"], role, "external role output")
    for name in CREATED_ONLY:
        equal(outputs[name], None, name)


def counts(resources, internal, prefix=""):
    expected = int(internal)
    for kind in ("aws_caller_identity", "aws_partition", "aws_region"):
        stem = f"{prefix}data.{kind}.current["
        found = [address for address in resources if address.startswith(stem)]
        equal(len(found), expected, f"{stem} instance count")
        if internal:
            equal(found, [f"{stem}0]"], f"{stem} stable address")
    for name, kind in (
        ("target_role", "aws_iam_role"),
        ("target_invoke_policy", "aws_iam_policy"),
    ):
        stem = f"{prefix}module.{name}["
        found = {
            address.split(f".{kind}.")[0]
            for address in resources
            if address.startswith(stem) and f".{kind}." in address
        }
        equal(len(found), expected, f"{stem} instance count")
        if internal:
            equal(found, {f"{prefix}module.{name}[0]"}, "stable child address")
        else:
            require(
                not any(address.startswith(stem) for address in resources),
                f"Unexpected internal child instances: {stem}",
            )


def trust_document(group="default"):
    schedule_arn = f"arn:aws:scheduler:us-east-1:{ACCOUNT}:schedule/{group}"
    return {
        "Version": "2012-10-17",
        "Statement": [
            {
                "Sid": "AllowSchedulerAssumeRole",
                "Effect": "Allow",
                "Action": "sts:AssumeRole",
                "Principal": {"Service": "scheduler.amazonaws.com"},
                "Condition": {
                    "StringEquals": {"aws:SourceAccount": ACCOUNT},
                    "ArnEquals": {
                        "aws:SourceArn": f"{schedule_arn}/example-schedule",
                    },
                },
            },
        ],
    }


def invoke_document(actions=None, resources=None):
    return {
        "Version": "2012-10-17",
        "Statement": [
            {
                "Sid": "AllowScheduleTargetInvoke",
                "Effect": "Allow",
                "Action": actions or ["lambda:InvokeFunction"],
                "Resource": resources or [TARGET],
            },
        ],
    }


def verify_computed(plan, state):
    changes = {item["address"]: item["change"] for item in plan["resource_changes"]}
    equal(
        set(changes),
        {
            "terraform_data.external_role_identity",
            "module.schedule.aws_scheduler_schedule.this",
        },
        "fresh computed plan address inventory",
    )
    identity = changes["terraform_data.external_role_identity"]
    equal(identity["actions"], ["create"], "fresh built-in identity")
    equal(identity["after"]["input"], COMPUTED, "built-in input")
    equal(identity["after_unknown"]["output"], True, "built-in computed output")
    equal(
        plan["output_changes"]["external_role_arn"]["after_unknown"],
        True,
        "fixture identity output unknown marker",
    )
    schedule_change = changes["module.schedule.aws_scheduler_schedule.this"]
    equal(
        schedule_change["after_unknown"]["target"][0]["role_arn"],
        True,
        "private schedule target unknown marker",
    )
    public = plan["output_changes"]["schedule"]
    equal(
        public["after_unknown"]["target_role_arn"],
        True,
        "public schedule role unknown marker",
    )
    external_outputs(public["after"], None)
    for name in (*CREATED_ONLY, "target_role_created"):
        equal(public["after_unknown"].get(name, False), False, f"known {name}")
    planned = inventory(plan["planned_values"]["root_module"])
    equal(set(planned), set(changes), "planned instance inventory")
    counts(planned, False, "module.schedule.")
    resources = inventory(state["values"]["root_module"])
    equal(set(resources), set(changes), "applied computed instance inventory")
    counts(resources, False, "module.schedule.")
    outputs = output_values(state["values"])
    equal(outputs["external_role_arn"], COMPUTED, "resolved fixture identity")
    equal(
        resources["terraform_data.external_role_identity"]["output"],
        COMPUTED,
        "resolved built-in output",
    )
    schedule = resources["module.schedule.aws_scheduler_schedule.this"]
    equal(schedule["target"][0]["role_arn"], COMPUTED, "resolved private target")
    external_outputs(outputs["schedule"], COMPUTED)


def verify_matrix(name, plan, state):
    resources = inventory(state["values"]["root_module"])
    outputs = {}
    for key, change in plan["output_changes"].items():
        equal(change["after_unknown"], False, f"{name} known output.{key}")
        outputs[key] = change["after"]
    state_outputs = output_values(state["values"])
    for key, value in outputs.items():
        if value is None:
            require(key not in state_outputs, f"{name}: null state output {key}")
        else:
            equal(state_outputs[key], value, f"{name}: applied output.{key}")
    internal = MATRIX[name]
    counts(resources, internal)
    target = TARGET
    if name == "explicit_external_ecs":
        target = f"arn:aws:ecs:us-east-1:{ACCOUNT}:cluster/example-cluster"
    elif name == "explicit_external_universal":
        target = "arn:aws:scheduler:::aws-sdk:sqs:sendMessage"
    expected = {
        "arn": f"arn:aws:scheduler:us-east-1:{ACCOUNT}:schedule/default/example-schedule",
        "id": "default/example-schedule",
        "name": "example-schedule",
        "group_name": "default",
        "state": "ENABLED",
        "schedule_expression": "rate(1 day)",
        "schedule_expression_timezone": "UTC",
        "target_arn": target,
        "target_role_arn": ROLE if internal else EXTERNAL,
        "target_role_created": internal,
    }
    for key, value in expected.items():
        equal(outputs[key], value, f"{name} output.{key}")
    equal(
        resources["aws_scheduler_schedule.this"]["target"][0]["role_arn"],
        expected["target_role_arn"],
        f"{name} schedule target role",
    )
    if internal:
        equal(outputs["target_role_name"], "mock-scheduler-role", "role name")
        equal(outputs["target_invoke_policy_arn"], POLICY, "invoke policy ARN")
        equal(
            json.loads(outputs["target_assume_role_policy_json"]),
            trust_document(),
            "exact trust document",
        )
        equal(
            json.loads(outputs["target_invoke_policy_json"]),
            invoke_document(),
            "exact invoke document",
        )
    else:
        external_outputs(outputs, EXTERNAL)


def verify_wiring(state):
    resources = inventory(state["values"]["root_module"])
    outputs = output_values(state["values"])
    role = resources["module.target_role[0].aws_iam_role.this"]
    policy = resources["module.target_invoke_policy[0].aws_iam_policy.this"]
    trust = trust_document("custom-group")
    invoke = invoke_document(
        ["lambda:InvokeFunction", "lambda:GetFunction"],
        [TARGET, f"arn:aws:lambda:us-east-1:{ACCOUNT}:function:secondary"],
    )
    for actual, expected, label in (
        (json.loads(role["assume_role_policy"]), trust, "private role trust"),
        (json.loads(policy["policy"]), invoke, "private invoke policy"),
        (
            json.loads(outputs["target_assume_role_policy_json"]),
            trust,
            "public trust",
        ),
        (json.loads(outputs["target_invoke_policy_json"]), invoke, "public invoke"),
    ):
        equal(actual, expected, label)
    for item in (role, policy):
        equal(item["name"], "scheduler-invoke", "explicit IAM name")
        equal(item["path"], "/scheduler/", "IAM path")
        equal(
            item["tags"],
            {"Team": "platform", "Name": "caller-name"},
            "merged caller tags",
        )
    equal(role["max_session_duration"], 7200, "role session duration")
    equal(
        role["permissions_boundary"],
        f"arn:aws:iam::{ACCOUNT}:policy/scheduler-boundary",
        "role permissions boundary",
    )
    equal(role["arn"], ROLE, "private role ARN")
    equal(policy["arn"], POLICY, "private policy ARN")
    equal(outputs["target_role_arn"], ROLE, "public role wiring")
    equal(outputs["target_role_name"], "scheduler-invoke", "public role name")
    equal(outputs["target_invoke_policy_arn"], POLICY, "public policy wiring")
    equal(
        resources["aws_scheduler_schedule.this"]["target"][0]["role_arn"],
        ROLE,
        "private schedule role wiring",
    )
    attachment_kind = ".aws_iam_role_policy_attachment."
    attachments = {}
    for address, values in resources.items():
        if attachment_kind in address:
            attachments[address] = values
    arns = [
        POLICY,
        "arn:aws:iam::aws:policy/SecretsManagerReadWrite",
        f"arn:aws:iam::{ACCOUNT}:policy/application-extra",
    ]
    equal(len(attachments), len(arns), "attachment count")
    attachment_prefix = "module.target_role[0].aws_iam_role_policy_attachment"
    for index, arn in enumerate(arns):
        address = f'{attachment_prefix}.this["policy-{index}"]'
        equal(attachments[address]["policy_arn"], arn, "attachment policy wiring")
        equal(attachments[address]["role"], "scheduler-invoke", "attachment role")


def load_records(path):
    records = {}
    passed = set()
    order = {}
    summaries = 0
    with path.open(encoding="utf-8") as stream:
        for number, line in enumerate(stream, 1):
            record = json.loads(line)
            kind = record["type"]
            require(record.get("@level") != "error", f"Error record at line {number}")
            if kind == "test_summary":
                summary = record["test_summary"]
                equal(summary["status"], "pass", "test summary status")
                for key in ("failed", "errored", "skipped"):
                    equal(summary[key], 0, f"test summary {key}")
                summaries += 1
            if kind == "test_run":
                run = record["test_run"]
                if run["status"] == "pass":
                    passed.add((record["@testfile"], record["@testrun"]))
            if kind not in ("test_plan", "test_state"):
                continue
            key = (record["@testfile"], record["@testrun"], kind)
            require(key not in records, f"Duplicate evidence record: {key}")
            records[key] = record[kind]
            order[key] = number
    require(summaries > 0, "Missing completed test summary")
    return records, passed, order


def verify_diagnostics():
    """Expected-failure tests suppress diagnostics, so inspect their declarations."""
    source = Path(__file__).resolve().parent.parent / "main.tf"
    blocks = re.findall(
        r"precondition\s*\{(.*?)^\s*\}",
        source.read_text(encoding="utf-8"),
        flags=re.MULTILINE | re.DOTALL,
    )
    for mode, requirement in (("false", "provided"), ("true", "null")):
        prefix = f"target_role_arn must be {requirement}"
        message = f"{prefix} when create_target_role is {mode}."
        declaration = rf'^\s*error_message\s*=\s*"{re.escape(message)}"\s*$'
        pattern = re.compile(declaration, flags=re.MULTILINE)
        matches = [block for block in blocks if pattern.search(block)]
        equal(len(matches), 1, f"exact {mode}-mode precondition diagnostic")
        condition = matches[0].split("error_message", 1)[0]
        has_override = "var.create_target_role" in condition
        has_identity = "var.target_role_arn" in condition
        require(
            has_override and has_identity,
            f"{mode}-mode diagnostic must belong to the role-input precondition",
        )


def verify(path):
    verify_diagnostics()
    records, passed, order = load_records(path)

    def evidence(file, run, kind):
        testfile = f"tests/{file}.tftest.hcl"
        require((testfile, run) in passed, f"Missing passing run: {run}")
        key = (testfile, run, kind)
        require(key in records, f"Missing {kind} evidence: {run}")
        return records[key]

    fixture = "computed_external_role"
    initial = evidence(fixture, "computed_external_initial_plan", "test_plan")
    applied = evidence(fixture, "computed_external_wiring", "test_state")
    prefix = "tests/computed_external_role.tftest.hcl"
    require(
        order[(prefix, "computed_external_initial_plan", "test_plan")]
        < order[(prefix, "computed_external_wiring", "test_state")],
        "Fresh plan must precede offline apply",
    )
    verify_computed(initial, applied)
    for name in MATRIX:
        plan = evidence("role_selection", name, "test_plan")
        state = evidence("role_selection", f"{name}_state", "test_state")
        verify_matrix(name, plan, state)
    for name in ("legacy_internal_wiring", "explicit_internal_wiring"):
        plan = evidence("iam_role", name, "test_plan")
        verify_wiring({"values": plan["planned_values"]})
        state = evidence("iam_role", f"{name}_state", "test_state")
        verify_wiring(state)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--test-output", type=Path, required=True)
    args = parser.parse_args()
    try:
        verify(args.test_output)
    except (OSError, ValueError, KeyError, TypeError, IndexError) as error:
        print(f"Role-selection evidence failed: {error}", file=sys.stderr)
        return 1
    print("Role-selection evidence passed: computed identity, mode matrix, IAM wiring.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
