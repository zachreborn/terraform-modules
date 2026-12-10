"""Offline migration proof: mock legacy state, then plan with refresh disabled.

Every CLI operation, including state removal, runs in a new temporary directory.
No production backend, AWS credentials, or state files are used.
Run after module init: python -m unittest discover -s tests -p test_migration.py -v
"""

import json
import os
import shutil
import subprocess
import tempfile
import time
import unittest
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOFU = os.environ.get("TOFU", "tofu")
ARN = "arn:aws:wafv2:us-east-1:123456789012:regional/webacl/migration-acl/00000000-0000-0000-0000-000000000001"
IP_ARN = "arn:aws:wafv2:us-east-1:123456789012:regional/ipset/example/00000000-0000-0000-0000-000000000002"
LEGACY = """
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      version = ">= 6.5.0"
    }
  }
}
resource "aws_wafv2_web_acl" "this" {
  name = "migration-acl"
  description = "WAF WebACL managed by Terraform"
  scope = "REGIONAL"
  default_action {
    block {}
  }
  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name = "migration-acl"
    sampled_requests_enabled = true
  }
  tags = { Name = "migration-acl" }
  lifecycle { ignore_changes = [rule] }
}
resource "aws_wafv2_web_acl_rule" "this" {
  for_each = toset(["block-test-ips"])
  name = each.key
  priority = 1
  web_acl_arn = aws_wafv2_web_acl.this.arn
  action {
    block {}
  }
  statement {
    ip_set_reference_statement {
      arn = "IP_ARN"
    }
  }
  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name = "block-test-ips"
    sampled_requests_enabled = true
  }
}
""".replace("IP_ARN", IP_ARN)
MOCK = """
mock_provider "aws" {
  mock_resource "aws_wafv2_web_acl" {
    defaults = {
      id = "00000000-0000-0000-0000-000000000001"
      arn = "ACL_ARN"
    }
  }
}
run "legacy" {
  command = apply
}
""".replace("ACL_ARN", ARN)
PROVIDER = """
provider "aws" {
  region = "us-east-1"
  skip_credentials_validation = true
  skip_metadata_api_check = true
  skip_region_validation = true
  skip_requesting_account_id = true
}
"""
ASSOCIATION = """
resource "aws_wafv2_web_acl_association" "this" {
  count = 1
  resource_arn = "arn:aws:apigateway:us-east-1::/restapis/example123/stages/test"
  web_acl_arn = aws_wafv2_web_acl.this.arn
}
"""


def cleanup(temporary):
    for attempt in range(10):
        try:
            temporary.cleanup()
            return
        except PermissionError:
            if os.name != "nt" or attempt == 9:
                raise
            time.sleep(0.5)


class MigrationTests(unittest.TestCase):
    def test_state_handoff_preserves_acl_and_avoids_rule_delete(self):
        self.exercise_state_transition(recovery=False)

    def test_empty_acl_recovery_preserves_acl_and_association(self):
        self.exercise_state_transition(recovery=True)

    def exercise_state_transition(self, recovery):
        temporary = tempfile.TemporaryDirectory(prefix="waf-migration-test-")
        self.addCleanup(cleanup, temporary)
        directory = Path(temporary.name)
        env = {
            key: value
            for key, value in os.environ.items()
            if not key.startswith(("TF_", "AWS_"))
        }
        env.update(
            {
                "AWS_ACCESS_KEY_ID": "offline-test-only",
                "AWS_SECRET_ACCESS_KEY": "offline-test-only",
                "AWS_EC2_METADATA_DISABLED": "true",
                "AWS_CONFIG_FILE": str(directory / "empty-config"),
                "AWS_SHARED_CREDENTIALS_FILE": str(directory / "empty-config"),
                "TF_PLUGIN_CACHE_DIR": str(ROOT / ".terraform/providers"),
            }
        )
        (directory / "empty-config").write_text("", encoding="utf-8")

        def cli(*args):
            result = subprocess.run(
                [TOFU, f"-chdir={directory}", *args],
                env=env,
                capture_output=True,
                encoding="utf-8",
                timeout=120,
                check=False,
            )
            if result.returncode:
                raise RuntimeError(result.stdout + result.stderr)
            return result.stdout

        legacy = LEGACY
        if recovery:
            legacy = legacy.split('resource "aws_wafv2_web_acl_rule"')[0]
            legacy = legacy.replace("    block {}", "    allow {}")
        (directory / "main.tf").write_text(legacy + ASSOCIATION, encoding="utf-8")
        (directory / "legacy.tftest.hcl").write_text(MOCK, encoding="utf-8")
        shutil.copy2(ROOT / ".terraform.lock.hcl", directory)
        cli("init", "-backend=false", "-input=false", "-lockfile=readonly")
        events = [
            json.loads(line) for line in cli("test", "-json", "-verbose").splitlines()
        ]
        states = [e["test_state"] for e in events if e.get("type") == "test_state"]
        self.assertEqual(len(states), 1)
        resources = {}
        for item in states[0]["values"]["root_module"]["resources"]:
            key = (item["mode"], item["type"], item["name"])
            resource = resources.setdefault(
                key,
                {
                    "mode": item["mode"],
                    "type": item["type"],
                    "name": item["name"],
                    "provider": f'provider["{item["provider_name"]}"]',
                    "instances": [],
                },
            )
            instance = {
                "schema_version": item["schema_version"],
                "attributes": item["values"],
            }
            if "index" in item:
                instance["index_key"] = item["index"]
            resource["instances"].append(instance)
        snapshot = {
            "version": 4,
            "terraform_version": states[0]["terraform_version"],
            "serial": 1,
            "lineage": str(uuid.uuid4()),
            "outputs": {},
            "resources": list(resources.values()),
        }
        (directory / "terraform.tfstate").write_text(
            json.dumps(snapshot), encoding="utf-8"
        )
        for filename in ("main.tf", "variables.tf", "outputs.tf"):
            shutil.copy2(ROOT / filename, directory)
        (directory / "provider.tf").write_text(PROVIDER, encoding="utf-8")
        rule = {
            "name": "block-test-ips",
            "priority": 1,
            "action": "block",
            "statement": {"ip_set_reference_statement": {"arn": IP_ARN}},
            "visibility_config": {
                "cloudwatch_metrics_enabled": True,
                "metric_name": "block-test-ips",
                "sampled_requests_enabled": True,
            },
        }
        if recovery:
            rule["statement"] = {
                "rate_based_statement": {
                    "aggregate_key_type": "IP",
                    "evaluation_window_sec": 300,
                    "limit": 100,
                }
            }
        variables = {
            "name": "migration-acl",
            "default_action": "allow" if recovery else "block",
            "associate_with_resource": (
                "arn:aws:apigateway:us-east-1::/restapis/example123/stages/test"
            ),
            "rule": {"blocked": rule},
        }
        (directory / "fixture.auto.tfvars.json").write_text(
            json.dumps(variables),
            encoding="utf-8",
        )

        def plan(filename):
            cli(
                "plan",
                "-refresh=false",
                "-input=false",
                "-no-color",
                f"-out={filename}",
            )
            return json.loads(cli("show", "-json", filename))["resource_changes"]

        if not recovery:
            unsafe = plan("unsafe.plan")
            old_rule = 'aws_wafv2_web_acl_rule.this["block-test-ips"]'
            self.assertEqual(
                next(c for c in unsafe if c["address"] == old_rule)["change"][
                    "actions"
                ],
                ["delete"],
            )
            cli("state", "rm", old_rule)
        safe = plan("safe.plan")
        changed = {
            c["address"]: c["change"]["actions"]
            for c in safe
            if c["change"]["actions"] != ["no-op"]
        }
        self.assertEqual(changed, {"aws_wafv2_web_acl.this": ["update"]})
        acl = next(c for c in safe if c["address"] == "aws_wafv2_web_acl.this")
        self.assertEqual(acl["change"]["before"]["id"], acl["change"]["after"]["id"])
        self.assertEqual(acl["change"]["after"]["arn"], ARN)
        self.assertEqual(len(acl["change"]["after"]["rule"]), 1)
        association = next(
            c for c in safe if c["address"] == "aws_wafv2_web_acl_association.this[0]"
        )
        self.assertEqual(association["change"]["actions"], ["no-op"])
        self.assertEqual(
            association["change"]["before"], association["change"]["after"]
        )
        if recovery:
            self.assertEqual(
                acl["change"]["after"]["default_action"][0]["allow"],
                [{"custom_request_handling": []}],
            )
            statement = acl["change"]["after"]["rule"][0]["statement"][0]
            rate = statement["rate_based_statement"][0]
            self.assertEqual(rate["aggregate_key_type"], "IP")
            self.assertEqual(rate["evaluation_window_sec"], 300)
            self.assertEqual(rate["limit"], 100)
            self.assertEqual(
                acl["change"]["after"]["rule"][0]["action"][0]["block"],
                [{"custom_response": []}],
            )

        # Simulate that reviewed update in synthetic local state, not in AWS.
        state_path = directory / "terraform.tfstate"
        current = json.loads(state_path.read_text(encoding="utf-8"))
        acl_state = next(
            r for r in current["resources"] if r["type"] == "aws_wafv2_web_acl"
        )
        acl_state["instances"][0]["attributes"] = acl["change"]["after"]
        current["serial"] += 1
        state_path.write_text(json.dumps(current), encoding="utf-8")
        variables["rule"] = {}
        (directory / "fixture.auto.tfvars.json").write_text(
            json.dumps(variables), encoding="utf-8"
        )
        removal = plan("remove-last-rule.plan")
        changed = {
            c["address"]: c["change"]["actions"]
            for c in removal
            if c["change"]["actions"] != ["no-op"]
        }
        self.assertEqual(changed, {"aws_wafv2_web_acl.this": ["update"]})
        empty_acl = next(c for c in removal if c["address"] == "aws_wafv2_web_acl.this")
        self.assertEqual(empty_acl["change"]["after"]["rule"], [])
        self.assertEqual(
            empty_acl["change"]["after"]["id"], acl["change"]["before"]["id"]
        )


if __name__ == "__main__":
    unittest.main()
