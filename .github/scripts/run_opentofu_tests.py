"""Bound provider lifetimes while OpenTofu issue #4694 remains unresolved.

After backend-disabled init, run: python3 run_opentofu_tests.py --module MODULE
Every root/tests native file runs exactly once in a fresh supervised process.
Keep stateful/dependent runs together; split only independent plan cases when a
file exceeds the 20-negative-case budget. No runtime rewriting is performed.
Install requirements.txt beside this script before running. Preflight counts
parsed run attributes, never examples inside comments, strings or nested inputs.
"""

import argparse
import json
from functools import cache
from pathlib import Path

import hcl2
from hcl2.postlexer import PostLexer
from lark import Lark, Tree
from lark.exceptions import LarkError
from resource_telemetry import emit, supervise

NEGATIVE_CASE_LIMIT = 20
SUFFIXES = (".tftest.hcl", ".tftest.json", ".tofutest.hcl", ".tofutest.json")


@cache
def hcl_parser():
    """Reuse the pinned grammar, accepting native comments around assignments."""
    grammar = Path(hcl2.__file__).with_name("hcl2.lark").read_text(encoding="utf-8")
    # python-hcl2 8.2.0 omits these legal comment positions. Extend only these
    # productions; do not strip comments, which could corrupt quoted templates.
    name_rule = "_attribute_name new_line_or_comment?"
    attribute_rule = f"{name_rule} EQ new_line_or_comment? expression"
    grammar += f"\n%override attribute : {attribute_rule}\n"
    key_rule = "object_elem_key new_line_or_comment?"
    value_rule = "new_line_or_comment? expression"
    object_rule = f"{key_rule} (EQ | COLON) {value_rule}"
    grammar += f"\n%override object_elem : {object_rule}\n"
    return Lark(grammar, parser="lalr", postlex=PostLexer())


def child_nodes(tree, rule):
    """Select direct syntax-tree children, never nested input expressions."""
    for child in tree.children:
        if isinstance(child, Tree) and child.data == rule:
            yield child


class JsonObject(tuple):
    """Retain ordered, repeated JSON properties without conflating arrays/objects."""


def json_properties(value, allow_null=False):
    """Flatten one HCL JSON body/label level, preserving every object property."""
    if value is None and allow_null:
        return
    values = value if isinstance(value, list) else [value]
    for item in values:
        if not isinstance(item, JsonObject):
            raise TypeError("Native test bodies and labels must be JSON objects")
        yield from item


def json_negative_cases(document):
    """Follow the run block's one label level without traversing input expressions."""
    count = 0
    for name, labels in json_properties(document):
        if name != "run":
            continue
        for _label, bodies in json_properties(labels):
            if bodies is None:
                # Native HCL JSON omits a block whose labeled body is null.
                continue
            instances = bodies if isinstance(bodies, list) else [bodies]
            for body in instances:
                attributes = json_properties(body, allow_null=True)
                count += sum(key == "expect_failures" for key, _value in attributes)
    return count


def negative_cases(text, json_format=False):
    """Count only expect_failures attributes directly within top-level run bodies."""
    try:
        if not json_format:
            tree = hcl_parser().parse(text + "\n")
            return sum(
                attribute.children[0].children[0] == "expect_failures"
                for block in child_nodes(tree.children[0], "block")
                if block.children[0].children[0] == "run"
                for body in child_nodes(block, "body")
                for attribute in child_nodes(body, "attribute")
            )
        document = json.loads(text, object_pairs_hook=JsonObject)
    except LarkError as error:
        # Parser diagnostics may include source text; never serialize them.
        raise ValueError("Invalid native test syntax") from error
    return json_negative_cases(document)


def discover(module):
    """Match nonrecursive root/tests discovery and OpenTofu override precedence."""
    files = []
    for directory in (module, module / "tests"):
        if not directory.is_dir():
            continue
        for path in directory.iterdir():
            autosave = path.name.startswith("#") and path.name.endswith("#")
            ignored = path.name.startswith(".") or path.name.endswith("~") or autosave
            if not path.is_file() or ignored or not path.name.endswith(SUFFIXES):
                continue
            terraform_test = path.name.endswith((".tftest.hcl", ".tftest.json"))
            stem, _, extension = path.name.rpartition(".tftest.")
            override = path
            if terraform_test:
                override = path.with_name(f"{stem}.tofutest.{extension}")
            if terraform_test and override.is_file():
                continue
            files.append(path.relative_to(module))
    return sorted(files, key=lambda path: path.as_posix())


def preflight(module, files):
    """Fail before running any tests when an independent file needs partitioning."""
    if not files:
        raise ValueError("No native test files found")
    counts = []
    for path in files:
        text = (module / path).read_text(encoding="utf-8")
        count = negative_cases(text, json_format=path.suffix == ".json")
        if count > NEGATIVE_CASE_LIMIT:
            emit(
                "test_budget_exceeded",
                file=path.as_posix(),
                negative_cases=count,
                limit=NEGATIVE_CASE_LIMIT,
            )
            raise ValueError("Partition independent negative cases before running")
        counts.append(count)
    return counts


def run_module(module, engine="tofu"):
    """Run the whole inventory, preserving failure and interruption semantics."""
    files = discover(module)
    counts = preflight(module, files)
    emit(
        "test_inventory",
        files=[path.as_posix() for path in files],
        negative_cases=counts,
        limit=NEGATIVE_CASE_LIMIT,
    )
    result = 0
    for number, path in enumerate(files, start=1):
        emit("test_file_start", file=path.as_posix(), index=number, total=len(files))
        code = supervise(
            [
                engine,
                f"-chdir={module}",
                "test",
                "-no-color",
                f"-filter={path.as_posix()}",
            ],
            "test",
        )
        emit("test_file_exit", file=path.as_posix(), exit_code=code)
        if code >= 128 or code == 127:
            return code
        result = result or code
    emit("test_inventory_complete", files=len(files), exit_code=result)
    return result


def main():
    """Accept paths as arguments, never interpolated shell commands."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--module", type=Path, required=True)
    args = parser.parse_args()
    try:
        return run_module(args.module.resolve())
    except (OSError, TypeError, ValueError, UnicodeError) as error:
        emit("test_inventory_error", error_type=type(error).__name__)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
