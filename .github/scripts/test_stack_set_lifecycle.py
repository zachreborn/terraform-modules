"""Safeguard tests; provider behavior is separately exercised by the CLI."""

import importlib.util
import ipaddress
import json
import os
import signal
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    "stack_set_lifecycle",
    Path(__file__).with_name("stack_set_lifecycle.py"),
)
if SPEC is None or SPEC.loader is None:
    raise ImportError("Lifecycle tooling module loader unavailable")
runner = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(runner)


class EnvironmentTests(unittest.TestCase):
    """Check caller configuration cannot escape subprocess isolation."""

    def test_custom_caller_path_selects_binary_without_child_path_inheritance(self):
        """Verify custom caller path selects binary without child path inheritance."""
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            binary = directory / "synthetic-engine"
            binary.write_text("")
            binary.chmod(0o700)
            with mock.patch.dict(os.environ, {"PATH": str(directory)}):
                self.assertEqual(
                    runner.engine_binary("synthetic-engine"),
                    str(binary.resolve()),
                )
                child = runner.clean_environment(directory)
            self.assertNotIn(str(directory), child["PATH"])

    def test_explicit_engine_requires_absolute_executable_file(self):
        """Verify explicit engine requires absolute executable file."""
        with self.assertRaises(runner.VerificationError):
            runner.engine_binary("terraform", Path("relative-engine"))
        with tempfile.TemporaryDirectory() as temporary:
            binary = Path(temporary) / "synthetic-engine"
            binary.write_text("")
            with self.assertRaises(runner.VerificationError):
                runner.engine_binary("terraform", binary)
            binary.chmod(0o700)
            with mock.patch.object(runner.shutil, "which") as which:
                self.assertEqual(
                    runner.engine_binary("terraform", binary),
                    str(binary.resolve()),
                )
                which.assert_not_called()

    def test_no_inherited_credentials_debug_or_cli_arguments(self):
        """Verify no inherited credentials debug or cli arguments."""
        with mock.patch.dict(
            os.environ,
            {
                "AWS_ACCESS_KEY_ID": "synthetic-marker",
                "AWS_PROFILE": "synthetic-marker",
                "AWS_ENDPOINT_URL": "https://invalid.example",
                "TF_LOG": "TRACE",
                "TF_CLI_ARGS": "-destroy",
                "TF_CLI_CONFIG_FILE": "/synthetic/config",
                "HTTPS_PROXY": "https://invalid.example",
            },
        ):
            environment = runner.clean_environment(Path("/synthetic/home"))
        self.assertNotIn("synthetic-marker", environment.values())
        self.assertNotIn("TF_LOG", environment)
        self.assertNotIn("TF_CLI_ARGS", environment)
        self.assertNotIn("HTTPS_PROXY", environment)
        self.assertEqual(environment["HOME"], "/synthetic/home")
        self.assertEqual(environment["AWS_EC2_METADATA_DISABLED"], "true")
        self.assertEqual(
            environment["TF_CLI_CONFIG_FILE"],
            "/synthetic/home/cli.tfrc",
        )

    def test_only_loopback_binding(self):
        """Verify only loopback binding."""
        with runner.FakeCloudFormation() as service:
            address, _port = service.server.server_address
            self.assertTrue(ipaddress.ip_address(address).is_loopback)
            self.assertIn(b"Summaries", service.query("ListStackInstances"))

    def test_provider_configuration_is_explicit_and_fictitious(self):
        """Verify provider configuration is explicit and fictitious."""
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            harness = object.__new__(runner.Harness)
            harness.settings = mock.Mock(version="6.75.0")
            harness.service = mock.Mock(endpoint="http://localhost:12345")
            harness.configuration(directory)
            document = json.loads((directory / "main.tf.json").read_text())
        provider = document["provider"]["aws"]
        self.assertTrue(provider["skip_credentials_validation"])
        self.assertTrue(provider["skip_metadata_api_check"])
        self.assertTrue(provider["skip_requesting_account_id"])
        self.assertTrue(provider["skip_region_validation"])
        self.assertEqual(provider["access_key"], "synthetic-access-key")
        self.assertEqual(
            provider["endpoints"]["cloudformation"],
            "http://localhost:12345",
        )


class SupervisionTests(unittest.TestCase):
    """Check process-group cleanup and value-free failure diagnostics."""

    def process(self):
        """Build a context-managed subprocess double with stable outputs."""
        process = mock.MagicMock(pid=123456789, returncode=0)
        process.__enter__.return_value = process
        process.communicate.return_value = ("synthetic-output", "")
        return process

    def test_success_also_cleans_descendants(self):
        """Verify success also cleans descendants."""
        process = self.process()
        with (
            mock.patch.object(
                runner.subprocess,
                "Popen",
                return_value=process,
            ) as popen,
            mock.patch.object(runner.os, "killpg") as killpg,
        ):
            result = runner.run_process(["synthetic"], Path("/tmp"), {})
        self.assertEqual(result.returncode, 0)
        self.assertTrue(popen.call_args.kwargs["start_new_session"])
        killpg.assert_any_call(process.pid, signal.SIGTERM)
        killpg.assert_any_call(process.pid, signal.SIGKILL)

    def test_timeout_and_interruption_clean_descendants(self):
        """Verify timeout and interruption clean descendants."""
        for failure in (
            subprocess.TimeoutExpired(["synthetic"], 1),
            KeyboardInterrupt(),
        ):
            with self.subTest(failure=type(failure).__name__):
                process = self.process()
                process.communicate.side_effect = failure
                with (
                    mock.patch.object(
                        runner.subprocess,
                        "Popen",
                        return_value=process,
                    ),
                    mock.patch.object(runner.os, "killpg") as killpg,
                    self.assertRaises(type(failure)),
                ):
                    runner.run_process(["synthetic"], Path("/tmp"), {}, timeout=1)
                killpg.assert_any_call(process.pid, signal.SIGTERM)
                killpg.assert_any_call(process.pid, signal.SIGKILL)

    def test_subprocess_errors_do_not_expose_output(self):
        """Verify subprocess errors do not expose output."""
        harness = object.__new__(runner.Harness)
        harness.executable = "/synthetic/engine"
        harness.environment = {}
        harness.service = mock.Mock(unexpected=[])
        result = subprocess.CompletedProcess(
            [],
            1,
            "synthetic-marker",
            "synthetic-marker",
        )
        with (
            mock.patch.object(runner, "run_process", return_value=result),
            self.assertRaises(runner.VerificationError) as caught,
        ):
            harness.command(Path("/tmp"), "plan")
        self.assertNotIn("synthetic-marker", str(caught.exception))


class FixtureTests(unittest.TestCase):
    """Check trusted-source boundaries and fake deletion preconditions."""

    def test_unrelated_resources_and_provider_overrides_are_rejected(self):
        """Verify unrelated resources and provider overrides are rejected."""
        for content in (
            'resource "aws_s3_bucket" "unexpected" {}',
            'provider "aws" {}',
            'data "aws_caller_identity" "unexpected" {}',
            'module "unexpected" {}',
        ):
            with (
                self.subTest(content=content),
                tempfile.TemporaryDirectory() as temporary,
            ):
                source = Path(temporary) / "main.tf"
                source.write_text(content)
                with self.assertRaises(runner.VerificationError):
                    runner.validate_source(source)

    def test_symlink_source_rejected(self):
        """Verify symlink source rejected."""
        with tempfile.TemporaryDirectory() as temporary:
            source = Path(temporary) / "main.tf"
            destination = Path(temporary) / "actual.tf"
            destination.write_text("")
            source.symlink_to(destination)
            with self.assertRaises(runner.VerificationError):
                runner.validate_source(source)

    def test_invalid_delete_does_not_change_inventory(self):
        """Verify invalid delete does not change inventory."""
        service = runner.FakeCloudFormation()
        status, _body = service.dispatch(
            {"Action": "DeleteStackInstances", "Accounts.member.1": runner.OU},
        )
        self.assertEqual(status, 400)
        self.assertTrue(service.inventory.attached)
        self.assertEqual(service.inventory.stacks, 1)

    def test_explicit_retention_choice_required(self):
        """Verify explicit retention choice required."""
        for retain in (None, "true", "false"):
            service = runner.FakeCloudFormation()
            fields = {
                "Action": "DeleteStackInstances",
                "StackSetName": runner.NAME,
                "CallAs": "SELF",
                "DeploymentTargets.OrganizationalUnitIds.member.1": runner.OU,
                "Regions.member.1": runner.REGION,
            }
            if retain is not None:
                fields["RetainStacks"] = retain
            status, _body = service.dispatch(fields)
            self.assertEqual(status, 400 if retain is None else 200)
            self.assertEqual(service.inventory.stacks, int(retain != "false"))

    def test_delete_rejects_wrong_stackset_or_administrator_context(self):
        """Verify delete rejects wrong stackset or administrator context."""
        for field, value in (
            ("StackSetName", "wrong-synthetic-name"),
            ("CallAs", "DELEGATED_ADMIN"),
        ):
            service = runner.FakeCloudFormation()
            fields = {
                "Action": "DeleteStackInstances",
                "StackSetName": runner.NAME,
                "CallAs": "SELF",
                "DeploymentTargets.OrganizationalUnitIds.member.1": runner.OU,
                "Regions.member.1": runner.REGION,
                "RetainStacks": "false",
                field: value,
            }
            status, _body = service.dispatch(fields)
            self.assertEqual(status, 400)
            self.assertTrue(service.inventory.attached)
            self.assertEqual(service.inventory.stacks, 1)

    def test_unknown_service_operations_fail_closed(self):
        """Verify unknown service operations fail closed."""
        service = runner.FakeCloudFormation()
        status, _body = service.dispatch({"Action": "DeleteStackSet"})
        self.assertEqual(status, 400)
        self.assertEqual(service.unexpected, ["DeleteStackSet"])


if __name__ == "__main__":
    unittest.main()
