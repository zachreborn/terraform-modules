"""Verify successful unknown-role plans followed by expected apply failures."""

import argparse
import json
import os
import subprocess
from pathlib import Path

from check_scheduler_role_evidence import require, safe_error

CASES = {
    "external_null": "target_role_arn must be provided when create_target_role is false.",
    "internal_nonnull": "target_role_arn must be null when create_target_role is true.",
}
ROLE_ARG = "target.0.role_arn"
MISSING_ROLE = f'The argument "{ROLE_ARG}" is required, but no definition was found.'


def verify_case(records, name, message):
    """Require the intended apply diagnostic before any cleanup diagnostics."""
    passed = []
    rejected = []
    plans = []
    summaries = []
    apply_errors = []
    cleanup = False
    for record in records:
        kind = record.get("type")
        if kind == "test_cleanup":
            cleanup = True
        if kind == "test_summary":
            summaries.append(record["test_summary"])
        if kind == "test_run" and record["test_run"]["status"] == "pass":
            passed.append(record["@testrun"])
        if kind == "test_run" and record["test_run"]["status"] in ("fail", "error"):
            rejected.append(record["@testrun"])
        if kind == "test_plan":
            require(record["@testrun"] == f"{name}_plan", "Unexpected plan")
            plans.append(record["test_plan"])
        if kind != "diagnostic" or record["diagnostic"]["severity"] != "error":
            continue
        diagnostic = record["diagnostic"]
        expected = (
            record.get("@testrun") == f"{name}_apply"
            and diagnostic["summary"] == "Resource precondition failed"
            and diagnostic["detail"] == message
        )
        if not cleanup:
            require(expected, "Unexpected apply error")
            apply_errors.append(diagnostic)
        else:
            # With a resolved null, native cleanup may re-evaluate the same
            # precondition and the SDK's required role argument. Allow only
            # those exact errors, never a generic provider/initialization error.
            null_cleanup = (
                name == "external_null"
                and diagnostic["summary"] == "Missing required argument"
                and diagnostic["detail"] == MISSING_ROLE
            )
            require(expected or null_cleanup, "Unexpected cleanup error")
    require(passed == [f"{name}_plan"], "The independent plan must pass")
    require(rejected == [f"{name}_apply"], "Only the apply run may fail")
    require(len(plans) == 1 and len(apply_errors) == 1, "Missing plan/apply evidence")
    require(
        plans[0]["output_changes"]["external_role_arn"]["after_unknown"] is True,
        "The input role identity must remain genuinely unknown during planning",
    )
    require(len(summaries) == 1, "Missing completed summary")
    summary = summaries[0]
    require(
        summary["status"] in ("fail", "error")
        and summary["passed"] == 1
        and summary["failed"] + summary["errored"] == 1
        and summary["skipped"] == 0,
        "Expected one successful plan and one rejected apply",
    )


def initialize(module, fixture):
    """Reuse installed providers offline without touching the global cache."""
    providers = module / ".terraform/providers"
    mirror = fixture / ".terraform/negative-mirror"
    cache = fixture / ".terraform/negative-cache"
    cache.mkdir(parents=True, exist_ok=True)
    packages = [path for path in providers.glob("*/*/*/*/*") if path.is_dir()]
    require(packages, "Initialize the Scheduler module before checking fixtures")
    for package in packages:
        target = mirror / package.relative_to(providers)
        target.mkdir(parents=True, exist_ok=True)
        for item in package.resolve().iterdir():
            destination = target / item.name
            if item.is_file() and not destination.is_symlink():
                destination.symlink_to(item.resolve())
    # A real directory mirror avoids provider scanners ignoring directory
    # symlinks. A separate cache avoids the mirror/global-cache linking cycle.
    subprocess.run(
        [
            "tofu",
            f"-chdir={fixture}",
            "init",
            "-backend=false",
            "-input=false",
            "-test-directory=cases",
            f"-plugin-dir={mirror}",
        ],
        env={**os.environ, "TF_PLUGIN_CACHE_DIR": str(cache)},
        capture_output=True,
        text=True,
        check=True,
    )


def main():
    """Run only mocked negative fixtures and reject missing failure evidence."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--module", type=Path, required=True)
    args = parser.parse_args()
    module = args.module.resolve()
    fixture = module / "tests/fixtures/deferred_role"
    stage = "initialization"
    try:
        initialize(module, fixture)
        for name, message in CASES.items():
            stage = name
            result = subprocess.run(
                [
                    "tofu",
                    f"-chdir={fixture}",
                    "test",
                    "-test-directory=cases",
                    f"-filter=cases/{name}.tftest.hcl",
                    "-json",
                    "-verbose",
                ],
                capture_output=True,
                text=True,
                check=False,
            )
            require(result.returncode == 1, "Expected an engine-rejected apply")
            verify_case(
                [json.loads(line) for line in result.stdout.splitlines()],
                name,
                message,
            )
            print(f"Deferred role check passed: {name}")
    except subprocess.CalledProcessError:
        parser.exit(1, "Deferred Scheduler role initialization failed.\n")
    except (OSError, ValueError, KeyError, TypeError) as error:
        parser.exit(1, f"Deferred role check failed ({stage}): {safe_error(error)}.\n")


if __name__ == "__main__":
    main()
