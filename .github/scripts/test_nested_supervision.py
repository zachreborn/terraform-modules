"""Offline integration tests for nested supervisor interruption ownership."""

import contextlib
import io
import os
import re
import shlex
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

import resource_telemetry as telemetry

SCRIPTS = Path(__file__).parent
LIFECYCLE = SCRIPTS / "stack_set_lifecycle.py"
WORKFLOW = SCRIPTS.parent / "workflows/test.yml"
PROVIDER = """import os, signal, sys, time
from pathlib import Path
signal.signal(signal.SIGTERM, signal.SIG_IGN)
signal.signal(signal.SIGINT, signal.SIG_IGN)
Path(sys.argv[1], "provider.pid").write_text(str(os.getpid()), encoding="ascii")
time.sleep(60)
"""
ENGINE = """import os, signal, subprocess, sys
from pathlib import Path
root = Path(sys.argv[1])
signal.signal(signal.SIGTERM, signal.SIG_IGN)
signal.signal(signal.SIGINT, signal.SIG_IGN)
(root / "engine.pid").write_text(str(os.getpid()), encoding="ascii")
with subprocess.Popen([sys.executable, "-B", str(root / "provider.py"), str(root)]) as child:
    child.wait()
"""
DRIVER = """import importlib.util, os, signal, sys
from pathlib import Path
root = Path(sys.argv[1])
spec = importlib.util.spec_from_file_location("actual_lifecycle", sys.argv[2])
module = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = module
spec.loader.exec_module(module)
signal.signal(signal.SIGTERM, module.interrupted)
signal.signal(signal.SIGINT, module.interrupted)
(root / "driver.pid").write_text(str(os.getpid()), encoding="ascii")
try:
    with module.FakeCloudFormation():
        module.run_process(
            [sys.executable, "-B", str(root / "engine.py"), str(root)],
            root, module.clean_environment(root), timeout=60,
        )
except KeyboardInterrupt:
    raise SystemExit(130)
"""


def workflow_graces():
    """Read both actual lifecycle commands, not an independent safe test value."""
    commands = WORKFLOW.read_text().replace("\\\n", " ").splitlines()
    lifecycle = [line for line in commands if "stack_set_lifecycle.py" in line]
    if len(lifecycle) != 2:
        raise AssertionError("Expected both StackSet lifecycle workflow commands")
    graces = []
    for command in lifecycle:
        tokens = shlex.split(command)
        if "--" not in tokens:
            raise AssertionError("Lifecycle supervisor lacks a command separator")
        outer = " ".join(tokens[: tokens.index("--")])
        match = re.search(r"--grace(?:=|\s+)([^\s]+)", outer)
        if match is None:
            raise AssertionError("Lifecycle command lacks an explicit cleanup grace")
        graces.append(telemetry.positive_grace(match[1]))
    return graces


def process_state(pid):
    """Read only a synthetic process state, accepting reaped or zombie children."""
    if sys.platform == "linux":
        try:
            contents = Path(f"/proc/{pid}/stat").read_text(encoding="ascii")
        except FileNotFoundError:
            return ""
        return contents.rsplit(")", 1)[1].split()[0]
    return subprocess.run(
        ["ps", "-o", "stat=", "-p", str(pid)],
        capture_output=True,
        text=True,
        check=False,
        timeout=5,
    ).stdout.strip()


def ready_processes(root):
    """Wait until all synthetic children have installed their signal handlers."""
    files = [root / f"{name}.pid" for name in ("driver", "engine", "provider")]
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline:
        if all(path.exists() and path.stat().st_size for path in files):
            return [int(path.read_text(encoding="ascii")) for path in files]
        time.sleep(0.02)
    raise AssertionError("Synthetic nested children did not become ready")


def cleanup(process, root):
    """Bound failure cleanup even if interruption occurs before test readiness."""
    for name in ("engine", "provider", "driver"):
        path = root / f"{name}.pid"
        if path.exists() and path.stat().st_size:
            pid = int(path.read_text(encoding="ascii"))
            with contextlib.suppress(ProcessLookupError):
                if name == "engine":
                    os.killpg(pid, signal.SIGKILL)
                else:
                    os.kill(pid, signal.SIGKILL)
    if process.poll() is None:
        process.kill()
    process.communicate(timeout=5)


class GraceTests(unittest.TestCase):
    """Keep default compatibility and reject unsafe command-line budgets."""

    def test_default_and_explicit_grace_are_forwarded(self):
        """Unchanged callers keep two seconds; explicit values reach supervision."""
        for options, expected in (
            ([], 2.0),
            (["--grace", "15"], 15.0),
            (["--grace", "0.25"], 0.25),
        ):
            with (
                self.subTest(options=options),
                patch.object(
                    sys,
                    "argv",
                    ["telemetry", "--phase", "test", *options, "--", "synthetic"],
                ),
                patch.object(telemetry, "supervise", return_value=0) as supervised,
            ):
                self.assertEqual(telemetry.main(), 0)
                supervised.assert_called_once_with(
                    ["synthetic"],
                    "test",
                    grace=expected,
                )

    def test_invalid_grace_is_rejected_before_launch(self):
        """Nonfinite, nonnumeric and nonpositive budgets cannot run children."""
        for value in ("nan", "inf", "-inf", "1e309", "0", "-1", "-0", "invalid"):
            with (
                self.subTest(value=value),
                patch.object(
                    sys,
                    "argv",
                    [
                        "telemetry",
                        "--phase",
                        "test",
                        f"--grace={value}",
                        "--",
                        "unused",
                    ],
                ),
                patch.object(telemetry, "supervise") as supervised,
                contextlib.redirect_stderr(io.StringIO()),
                self.assertRaises(SystemExit) as stopped,
            ):
                telemetry.main()
            self.assertEqual(stopped.exception.code, 2)
            supervised.assert_not_called()

    def test_inner_grace_cannot_satisfy_workflow_budget(self):
        """An inner command option must not satisfy outer cleanup policy."""
        actual = WORKFLOW.read_text()
        misplaced = re.sub(r"--grace(?:=|\s+)\S+\s+--", "-- --grace 15", actual)
        self.assertNotEqual(actual, misplaced)
        with tempfile.TemporaryDirectory() as temporary:
            workflow = Path(temporary) / "test.yml"
            workflow.write_text(misplaced)
            with (
                patch(f"{__name__}.WORKFLOW", workflow),
                self.assertRaisesRegex(AssertionError, "explicit cleanup grace"),
            ):
                workflow_graces()


class NestedSupervisorTests(unittest.TestCase):
    """Exercise actual CLI and lifecycle cleanup without mocking process control."""

    def test_workflow_budgets_cover_nested_cleanup(self):
        """Both workflow calls must exceed the full bounded inner cleanup path."""
        for grace in workflow_graces():
            self.assertGreaterEqual(grace, 15)

    def test_signals_reap_stubborn_engine_and_provider_before_outer_deadline(self):
        """Preserve interruption status while actual nested cleanup completes."""
        for signum, grace in zip(
            (signal.SIGTERM, signal.SIGINT),
            workflow_graces(),
            strict=True,
        ):
            with self.subTest(signal=signum):
                self.check_nested(signum, grace)

    def check_nested(self, signum, grace):
        """Interrupt the outer CLI after the separate inner group is ready."""
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for name, source in (
                ("driver", DRIVER),
                ("engine", ENGINE),
                ("provider", PROVIDER),
            ):
                (root / f"{name}.py").write_text(source)
            with subprocess.Popen(
                [
                    sys.executable,
                    "-B",
                    str(Path(telemetry.__file__)),
                    "--phase",
                    "test",
                    "--grace",
                    str(grace),
                    "--",
                    sys.executable,
                    "-B",
                    str(root / "driver.py"),
                    str(root),
                    str(LIFECYCLE),
                ],
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                encoding="utf-8",
                start_new_session=True,
            ) as process:
                try:
                    pids = ready_processes(root)
                    process.send_signal(signum)
                    stdout, stderr = process.communicate(timeout=grace + 5)
                    self.assertEqual(process.returncode, 128 + signum, stderr)
                    self.assertIn('"event": "signal"', stdout)
                    self.assertIn(f'"exit_code": {128 + signum}', stdout)
                    self.assertNotIn('"event": "forced_cleanup"', stdout)
                    self.assertNotIn(str(root), stdout)
                    for pid in pids:
                        state = process_state(pid)
                        self.assertTrue(
                            not state or state.startswith("Z"),
                            "Synthetic driver, engine or provider survived",
                        )
                finally:
                    cleanup(process, root)


if __name__ == "__main__":
    unittest.main()
