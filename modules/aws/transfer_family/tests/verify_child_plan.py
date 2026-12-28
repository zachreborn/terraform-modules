"""Check real child configuration from the verbose native wiring-test plan.

Native HCL assertions cannot traverse a child's private resources. This
standard-library-only supplement inspects those actual planned resources,
without replacing child modules or adding public outputs just for tests.
"""

import argparse
import json
from pathlib import Path


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def verify(path):
    events = [json.loads(line) for line in path.read_text().splitlines() if line]
    run_name = "multiple_users_real_child_wiring"
    plans = []
    for event in events:
        if event.get("type") == "test_plan" and event.get("@testrun") == run_name:
            plans.append(event["test_plan"])
    require(len(plans) == 1, "Expected exactly one native wiring-test plan.")
    plan = plans[0]
    require(not plan.get("errored", False), "The native plan must not have errors.")
    changes = plan["resource_changes"]
    resources = {c["address"]: c["change"]["after"] for c in changes}

    key = resources["module.kms_key.aws_kms_key.this"]
    require(
        key["customer_master_key_spec"] == "SYMMETRIC_DEFAULT"
        and key["key_usage"] == "ENCRYPT_DECRYPT"
        and key["enable_key_rotation"] is True,
        "Logging KMS key must retain symmetric encryption and rotation.",
    )
    logs = resources["module.cloudwatch_log_group.aws_cloudwatch_log_group.this"]
    require(logs["kms_key_id"] == key["arn"], "Logs must use the actual child KMS ARN.")
    require(
        logs["retention_in_days"] == 90 and logs["log_group_class"] == "STANDARD",
        "Existing logging defaults must remain unchanged.",
    )
    key_prefix = "module.bucket.aws_kms_key."
    require(
        not any(a.startswith(key_prefix) for a in resources),
        "Transfer must not start creating a new bucket KMS key.",
    )
    encryption_type = "aws_s3_bucket_server_side_encryption_configuration"
    encryption_address = f"module.bucket.{encryption_type}.this"
    encryption = resources[encryption_address]["rule"][0]
    default_encryption = encryption["apply_server_side_encryption_by_default"][0]
    require(
        default_encryption["sse_algorithm"] == "aws:kms"
        and encryption["bucket_key_enabled"] is True
        and set(encryption["blocked_encryption_types"]) == {"SSE-C"},
        "Existing storage encryption choices must remain unchanged.",
    )
    versioning_prefix = "module.bucket.aws_s3_bucket_versioning."
    require(
        not any(a.startswith(versioning_prefix) for a in resources),
        "Do not silently change the existing storage versioning default.",
    )
    bucket = resources["module.bucket.aws_s3_bucket.this"]
    require(
        bucket["force_destroy"] is False,
        "Keep the existing bucket destroy default.",
    )

    iam = "module.transfer_family"
    log_policy = resources[f"{iam}_logging_iam_role_policy.aws_iam_policy.this"]
    user_policy = resources[f"{iam}_iam_role_policy.aws_iam_policy.this"]
    for child, policy in (
        ("transfer_family_logging_iam_role", log_policy),
        ("transfer_family_iam_role", user_policy),
    ):
        prefix = f"module.{child}."
        attachment_address = f'{prefix}aws_iam_role_policy_attachment.this["policy-0"]'
        attachment = resources[attachment_address]
        role = resources[f"module.{child}.aws_iam_role.this"]
        require(
            all(
                [
                    attachment["policy_arn"] == policy["arn"],
                    attachment["role"] == role["name"],
                ],
            ),
            "IAM attachments must reference their own real child outputs.",
        )
    log_statements = json.loads(log_policy["policy"])["Statement"]
    log_arn = logs["arn"]
    require(
        all(
            [
                log_statements[0]["Resource"] == log_arn,
                log_statements[1]["Resource"] == f"{log_arn}:log-stream:*",
            ],
        ),
        "Logging policy must reference the real child log group.",
    )
    user_statements = json.loads(user_policy["policy"])["Statement"]
    bucket_arn = bucket["arn"]
    require(
        all(
            [
                user_statements[0]["Resource"] == [bucket_arn],
                user_statements[1]["Resource"] == f"{bucket_arn}/*",
            ],
        ),
        "User policy must reference the real child bucket.",
    )
    print("PASS: real child encryption, rotation, storage defaults and IAM wiring.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("plan_file", type=Path)
    verify(parser.parse_args().plan_file)
