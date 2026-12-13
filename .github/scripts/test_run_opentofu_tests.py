"""Coverage and failure semantics for bounded native test invocations."""

import contextlib
import io
import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import run_opentofu_tests as runner


def negative_suite(count, json_format=False):
    """Build actual run blocks, not repeated attributes in an invalid document."""
    if json_format:
        runs = {}
        for number in range(count):
            runs[f"case_{number}"] = {"expect_failures": ["var.value"]}
        return json.dumps({"run": runs})
    declarations = []
    for number in range(count):
        declarations.append(f'run "case_{number}" {{ expect_failures = [var.value] }}')
    return "\n".join(declarations)


def json_suite_variants(count):
    """Encode distinct runs using native JSON structural alternatives."""
    runs = []
    for number in range(count):
        runs.append({f"case_{number}": {"command": "plan", "expect_failures": []}})
    properties = []
    for run in runs:
        properties.append(f'"run":{json.dumps(run)}')
    repeated = "{" + ",".join(properties) + "}"
    return {
        "repeated_properties": repeated,
        "escaped_repeated_properties": repeated.replace('"run"', r'"\u0072un"'),
        "root_array": json.dumps([{"run": run} for run in runs]),
        "label_array": json.dumps({"run": runs}),
    }


class RunnerTests(unittest.TestCase):
    """Use fake supervision so these tests never need providers or credentials."""

    def test_discovery_overrides_and_fixture_exclusion(self):
        """Discover both formats and directories but not nested helper fixtures."""
        with tempfile.TemporaryDirectory() as temporary:
            module = Path(temporary)
            (module / "tests/fixtures").mkdir(parents=True)
            names = [
                "root.tftest.hcl",
                "root.tofutest.hcl",
                "tests/a.tftest.json",
                "tests/b.tofutest.json",
                "tests/c.tftest.hcl",
                "tests/c.tofutest.hcl",
                "tests/fixtures/ignored.tftest.hcl",
                "tests/ignored.py",
                "tests/.hidden.tftest.hcl",
                "tests/foo.tftest.bar.tftest.hcl",
                "tests/foo.tftest.bar.tofutest.hcl",
                "tests/distinct.tftest.bar.tftest.hcl",
                "tests/distinct.tofutest.bar.tofutest.hcl",
            ]
            for name in names:
                (module / name).touch()
            actual = [path.as_posix() for path in runner.discover(module)]
            self.assertEqual(
                actual,
                [
                    "root.tofutest.hcl",
                    "tests/a.tftest.json",
                    "tests/b.tofutest.json",
                    "tests/c.tofutest.hcl",
                    "tests/distinct.tftest.bar.tftest.hcl",
                    "tests/distinct.tofutest.bar.tofutest.hcl",
                    "tests/foo.tftest.bar.tofutest.hcl",
                ],
            )

    def test_exact_inventory_and_ordinary_failure(self):
        """Every file gets its own invocation even after an ordinary failure."""
        with tempfile.TemporaryDirectory() as temporary:
            module = Path(temporary)
            (module / "tests").mkdir()
            for name in ("a", "b", "c"):
                (module / "tests" / f"{name}.tftest.hcl").touch()
            with (
                patch.object(runner, "supervise", side_effect=[0, 7, 0]) as supervise,
                contextlib.redirect_stdout(io.StringIO()),
            ):
                code = runner.run_module(module)
            self.assertEqual(code, 7)
            prefix = ["tofu", f"-chdir={module}", "test", "-no-color"]
            expected = []
            for name in ("a", "b", "c"):
                expected.append((prefix + [f"-filter=tests/{name}.tftest.hcl"], "test"))
            self.assertEqual(
                [call.args for call in supervise.call_args_list],
                expected,
            )

    def test_interruption_stops_scheduling(self):
        """Never start later process groups after SIGINT/SIGTERM or launch error."""
        for status in (127, 130, 137, 143):
            with (
                self.subTest(status=status),
                tempfile.TemporaryDirectory() as temporary,
            ):
                module = Path(temporary)
                for name in ("a", "b"):
                    (module / f"{name}.tftest.hcl").touch()
                with (
                    patch.object(runner, "supervise", return_value=status) as supervise,
                    contextlib.redirect_stdout(io.StringIO()),
                ):
                    self.assertEqual(runner.run_module(module), status)
                self.assertEqual(supervise.call_count, 1)

    def test_preflight_rejects_whole_inventory_before_execution(self):
        """An oversized later file must not cause a partially executed green run."""
        for suffix in runner.SUFFIXES:
            with (
                self.subTest(suffix=suffix),
                tempfile.TemporaryDirectory() as temporary,
            ):
                module = Path(temporary)
                empty_document = "{}" if suffix.endswith(".json") else ""
                (module / f"a{suffix}").write_text(
                    empty_document,
                    encoding="utf-8",
                )
                (module / f"z{suffix}").write_text(
                    negative_suite(
                        runner.NEGATIVE_CASE_LIMIT + 1,
                        json_format=suffix.endswith(".json"),
                    ),
                    encoding="utf-8",
                )
                with (
                    patch.object(runner, "supervise") as supervise,
                    contextlib.redirect_stdout(io.StringIO()),
                    self.assertRaisesRegex(ValueError, "Partition"),
                ):
                    runner.run_module(module)
                supervise.assert_not_called()

    def test_budget_boundary_and_zero_case_file(self):
        """The exact budget and empty native scaffolding files remain supported."""
        with tempfile.TemporaryDirectory() as temporary:
            module = Path(temporary)
            (module / "a.tftest.hcl").write_text(
                negative_suite(runner.NEGATIVE_CASE_LIMIT),
                encoding="utf-8",
            )
            (module / "b.tftest.hcl").touch()
            files = runner.discover(module)
            self.assertEqual(runner.preflight(module, files), [20, 0])
            with (
                patch.object(runner, "supervise", return_value=0) as supervise,
                contextlib.redirect_stdout(io.StringIO()),
            ):
                self.assertEqual(runner.run_module(module), 0)
            self.assertEqual(supervise.call_count, 2)

    def test_hcl_comments_strings_and_nested_inputs_do_not_consume_budget(self):
        """Only direct run attributes count, regardless of surrounding examples."""
        example = "expect_failures = [var.value]\n" * 21
        text = (
            "/*\n" + example + "*/\n"
            "# expect_failures = [var.value]\n"
            "// expect_failures = [var.value]\n"
            "variables {\n  example = <<-EXAMPLE\n" + example + "EXAMPLE\n}\n"
            'run "baseline" {\n'
            "  variables {\n"
            '    expect_failures = ["not a run attribute"]\n'
            '    quoted = "expect_failures = [var.value] \\"quoted\\""\n'
            "  }\n"
            "}\n"
        )
        self.assertEqual(runner.negative_cases(text), 0)
        self.assertEqual(runner.negative_cases(text + negative_suite(20)), 20)

    def test_hcl_heredoc_markers(self):
        """Both heredoc forms, including one-letter markers, remain supported."""
        for introducer, marker in (("<<", "E"), ("<<-", "EXAMPLE")):
            with self.subTest(introducer=introducer, marker=marker):
                text = "\n".join(
                    (
                        "variables {",
                        f"  example = {introducer}{marker}",
                        "expect_failures = [var.value]",
                        marker,
                        "}",
                        "",
                    )
                )
                self.assertEqual(runner.negative_cases(text), 0)

    def test_hcl_inline_attribute_comments(self):
        """Native comments around '=' must not cause parser-only false failures."""
        for declaration in (
            "expect_failures /* reason */ = [var.value]",
            "expect_failures = /* reason */ [var.value]",
        ):
            with self.subTest(declaration=declaration):
                text = f'run "case" {{\n  {declaration}\n}}\n'
                self.assertEqual(runner.negative_cases(text), 1)
                self.assertEqual(
                    runner.negative_cases(text + negative_suite(19)),
                    runner.NEGATIVE_CASE_LIMIT,
                )

    def test_hcl_object_entry_comments(self):
        """Comments around either object separator must not reject native inputs."""
        for separator in ("=", ":"):
            for before, after in (
                ("/* before */", ""),
                ("", "/* after */"),
                ("/* before */", "/* after */"),
            ):
                with self.subTest(separator=separator, before=before, after=after):
                    entry = f'key {before} {separator} {after} "value"'
                    text = f"variables {{ config = {{ nested = {{ {entry} }} }} }}\n"
                    self.assertEqual(runner.negative_cases(text), 0)
                    text += negative_suite(runner.NEGATIVE_CASE_LIMIT)
                    self.assertEqual(
                        runner.negative_cases(text),
                        runner.NEGATIVE_CASE_LIMIT,
                    )

    def test_json_counts_run_attributes_in_both_block_representations(self):
        """Ignore nested inputs and strings; decode escaped attribute names."""
        body = {
            "expect_failures": ["var.value"],
            "variables": {
                "expect_failures": ["not a run attribute"],
                "example": '"expect_failures": ["var.value"]',
            },
        }
        for runs in ({"case": body}, [{"case": body}], {"case": [body]}):
            with self.subTest(runs=runs):
                self.assertEqual(
                    runner.negative_cases(json.dumps({"run": runs}), json_format=True),
                    1,
                )
        self.assertEqual(
            runner.negative_cases(
                r'{"run":{"case":{"\u0065xpect_failures":["var.value"]}}}',
                json_format=True,
            ),
            1,
        )

    def test_json_budget_boundary(self):
        """The exact JSON budget is accepted, not only the oversized rejection."""
        text = negative_suite(20, json_format=True)
        self.assertEqual(
            runner.negative_cases(text, json_format=True),
            20,
        )
        self.assertEqual(runner.negative_cases("{}", json_format=True), 0)

    def test_json_structural_alternatives_enforce_the_whole_inventory_budget(self):
        """Repeated properties and root/label arrays cannot hide a later run."""
        for count in (runner.NEGATIVE_CASE_LIMIT, runner.NEGATIVE_CASE_LIMIT + 1):
            for name, text in json_suite_variants(count).items():
                with (
                    self.subTest(count=count, encoding=name),
                    tempfile.TemporaryDirectory() as temporary,
                ):
                    module = Path(temporary)
                    (module / "a.tftest.hcl").touch()
                    (module / "z.tftest.json").write_text(text, encoding="utf-8")
                    self.assertEqual(
                        runner.negative_cases(text, json_format=True),
                        count,
                    )
                    with (
                        patch.object(runner, "supervise", return_value=0) as supervise,
                        contextlib.redirect_stdout(io.StringIO()),
                    ):
                        if count > runner.NEGATIVE_CASE_LIMIT:
                            with self.assertRaisesRegex(ValueError, "Partition"):
                                runner.run_module(module)
                            supervise.assert_not_called()
                        else:
                            self.assertEqual(runner.run_module(module), 0)
                            self.assertEqual(supervise.call_count, 2)

    def test_json_objects_arrays_and_null_labeled_bodies(self):
        """Distinguish empty objects from arrays, and null bodies from failures."""
        cases = [
            ([], 0),
            ([{}, {}], 0),
            ({"run": {"omitted": None}}, 0),
            ({"run": {"omitted": None, "case": {"expect_failures": []}}}, 1),
            ([{"run": {"omitted": None}}, {"run": {"case": {}}}], 0),
            ({"run": {"case": [[{"expect_failures": []}]]}}, 1),
            ({"//": {"run": {"example": {"expect_failures": []}}}}, 0),
        ]
        for document, expected in cases:
            with self.subTest(document=document):
                self.assertEqual(
                    runner.negative_cases(json.dumps(document), json_format=True),
                    expected,
                )

    def test_json_duplicate_label_and_attribute_properties_are_not_discarded(self):
        """Preserve pairs at every depth, even if native validation later rejects."""
        text = '{"run":{"case":{"expect_failures":[]},"case":{"expect_failures":[]}}}'
        self.assertEqual(runner.negative_cases(text, json_format=True), 2)
        text = '{"run":{"case":{"expect_failures":[],"expect_failures":[]}}}'
        self.assertEqual(runner.negative_cases(text, json_format=True), 2)

    def test_invalid_syntax_fails_before_execution_without_logging_source(self):
        """Bad syntax or block structure fails closed with redacted diagnostics."""
        cases = [
            (".tftest.hcl", 'run "excluded" {'),
            (".tftest.json", '{"excluded":'),
            (".tftest.json", '["excluded"]'),
            (".tftest.json", '{"run":{"excluded":"not a body"}}'),
            (".tftest.json", '{"run":[["excluded"]]}'),
            (".tftest.json", '{"run":{"excluded":[1]}}'),
            (".tftest.json", "null"),
            (".tftest.json", "[null]"),
            (".tftest.json", "[[]]"),
        ]
        for suffix, text in cases:
            with (
                self.subTest(suffix=suffix, text=text),
                tempfile.TemporaryDirectory() as temporary,
            ):
                module = Path(temporary)
                (module / f"invalid{suffix}").write_text(text, encoding="utf-8")
                output = io.StringIO()
                with (
                    patch.object(runner, "supervise") as supervise,
                    patch("sys.argv", ["runner", "--module", str(module)]),
                    contextlib.redirect_stdout(output),
                ):
                    self.assertEqual(runner.main(), 2)
                supervise.assert_not_called()
                self.assertIn("test_inventory_error", output.getvalue())
                self.assertNotIn("excluded", output.getvalue())

    def test_no_files_is_not_a_silent_success(self):
        """A broken discovery path must not skip required tests."""
        with (
            tempfile.TemporaryDirectory() as temporary,
            self.assertRaisesRegex(ValueError, "No native"),
        ):
            runner.run_module(Path(temporary))


@unittest.skipUnless(shutil.which("tofu"), "Native syntax parity requires OpenTofu")
class NativeSyntaxTests(unittest.TestCase):
    """Compare review regressions with the native parser without any providers."""

    def test_native_json_structural_alternatives(self):
        """Prove native execution sees every run in each supported encoding."""
        cases = list(json_suite_variants(21).items())
        null_body = '{"run":{"omitted":null,"baseline":{"command":"plan"}}}'
        cases.append(("null_body", null_body))
        for name, text in cases:
            with (
                self.subTest(encoding=name),
                tempfile.TemporaryDirectory() as temporary,
            ):
                module = Path(temporary)
                (module / "case.tftest.json").write_text(text, encoding="utf-8")
                native = subprocess.run(
                    ["tofu", f"-chdir={module}", "test", "-no-color"],
                    capture_output=True,
                    text=True,
                    check=False,
                    timeout=30,
                )
                self.assertEqual(native.returncode, 0, native.stderr)
                passed = 1 if name == "null_body" else 21
                self.assertIn(f"{passed} passed, 0 failed", native.stdout)
                expected = 0 if name == "null_body" else 21
                self.assertEqual(
                    runner.negative_cases(text, json_format=True),
                    expected,
                )

    def test_native_object_assignment_comments(self):
        """Native-valid assignment comments must also pass wrapper preflight."""
        for separator in ("=", ":"):
            with (
                self.subTest(separator=separator),
                tempfile.TemporaryDirectory() as temp,
            ):
                module = Path(temp)
                entry = f'key /* before */ {separator} /* after */ "value"'
                text = f"variables {{ config = {{ {entry} }} }}\n"
                text += 'run "baseline" { command = plan }\n'
                (module / "case.tftest.hcl").write_text(text, encoding="utf-8")
                native = subprocess.run(
                    ["tofu", f"-chdir={module}", "test", "-no-color"],
                    capture_output=True,
                    text=True,
                    check=False,
                    timeout=30,
                )
                self.assertEqual(native.returncode, 0, native.stderr)
                self.assertIn("1 passed, 0 failed", native.stdout)
                self.assertEqual(runner.preflight(module, runner.discover(module)), [0])


if __name__ == "__main__":
    unittest.main()
