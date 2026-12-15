"""Verify StackSet adoption with real providers and a loopback-only fake service.

No native mocks, cloud credentials, external backend, or live AWS calls are used.
Only synthetic plans/state are parsed, in a private temporary directory. Failures
never echo subprocess output, request headers, state, or plan contents.
"""

import argparse
import contextlib
import ipaddress
import json
import os
import platform
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import urllib.parse
import urllib.request
from dataclasses import dataclass
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from xml.sax.saxutils import escape

NAME = "example-integration"
OU = "ou-abcd-11111111"
REGION = "us-west-2"
ACCOUNT = "111111111111"
TEMPLATE = json.dumps(
    {"Resources": {"Example": {"Type": "AWS::CloudFormation::WaitConditionHandle"}}},
)
STACKSET = "module.subject.aws_cloudformation_stack_set.this"
INSTANCE = "module.subject.aws_cloudformation_stack_set_instance"
DEFAULT = f"{INSTANCE}.this[0]"
ADOPTED = f"{INSTANCE}.ignore_deployment_targets[0]"
READ_ACTIONS = {"DescribeStackSet", "ListStackInstances", "DescribeStackSetOperation"}


LOOPBACK = str(ipaddress.IPv4Address(2130706433))


class VerificationError(Exception):
    """A sanitized, actionable verification failure."""


def require(condition, message):
    """Raise a value-free diagnostic when a verification assertion fails."""
    if not condition:
        raise VerificationError(message)


def clean_environment(home):
    """Allowlist instead of attempting to enumerate every credential/debug knob."""
    return {
        "PATH": "/opt/homebrew/bin:/usr/local/bin:" + os.defpath,
        "HOME": str(home),
        "TMPDIR": str(home),
        "LANG": "C",
        "CHECKPOINT_DISABLE": "1",
        "TF_IN_AUTOMATION": "1",
        "TF_INPUT": "0",
        "TF_CLI_CONFIG_FILE": str(home / "cli.tfrc"),
        "AWS_EC2_METADATA_DISABLED": "true",
        "AWS_SHARED_CREDENTIALS_FILE": str(home / "empty-credentials"),
        "AWS_CONFIG_FILE": str(home / "empty-config"),
        "NO_PROXY": LOOPBACK,
    }


def validate_source(source):
    """Guard the trusted fixture's scope; this is not a general HCL sandbox."""
    require(not source.is_symlink(), "Module source must not be a symlink")
    text = source.read_text()
    forbidden = r'(?m)^\s*(?:provider|data|module|provisioner|backend)\s+"'
    require(not re.search(forbidden, text), "Unsupported module fixture block")
    allowed = {
        ("aws_cloudformation_stack_set", "this"),
        ("aws_cloudformation_stack_set_instance", "this"),
        ("aws_cloudformation_stack_set_instance", "ignore_deployment_targets"),
    }
    resources = re.findall(r'(?m)^\s*resource\s+"([^"]+)"\s+"([^"]+)"', text)
    require(all(pair in allowed for pair in resources), "Unsupported fixture resource")


def engine_binary(engine, explicit=None):
    """Resolve one executable before isolating subprocess configuration."""
    if explicit is None:
        # Select the executable once from the caller's PATH (e.g. hosted toolcache).
        # No inherited environment settings are passed to the engine/provider.
        executable = shutil.which(engine)
        require(executable, "Requested engine executable unavailable")
        explicit = Path(executable).absolute()
    else:
        require(explicit.is_absolute(), "Engine path must be absolute")
    resolved = explicit.resolve()
    require(
        resolved.is_file() and os.access(resolved, os.X_OK),
        "Engine path must name an executable file",
    )
    return str(resolved)


def terminate_group(process):
    """Kill descendants even when the group leader has already exited."""
    with contextlib.suppress(ProcessLookupError):
        os.killpg(process.pid, signal.SIGTERM)
    try:
        process.wait(timeout=2)
    except subprocess.TimeoutExpired:
        pass
    with contextlib.suppress(ProcessLookupError):
        os.killpg(process.pid, signal.SIGKILL)
    process.wait(timeout=5)


def run_process(command, cwd, environment, timeout=90):
    """Own the subprocess pipes and terminate its group on every exit path."""
    with subprocess.Popen(
        command,
        cwd=cwd,
        env=environment,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        start_new_session=True,
    ) as process:
        try:
            stdout, stderr = process.communicate(timeout=timeout)
        finally:
            # Provider children must not outlive even a successful engine command.
            terminate_group(process)
        return subprocess.CompletedProcess(command, process.returncode, stdout, stderr)


def xml_response(action, body):
    """Wrap synthetic service data in an AWS Query response envelope."""
    return (
        f'<{action}Response xmlns="http://cloudformation.amazonaws.com/doc/2010-05-15/">'
        f"<{action}Result>{body}</{action}Result>"
        "<ResponseMetadata><RequestId>synthetic-request</RequestId>"
        f"</ResponseMetadata></{action}Response>"
    ).encode()


@dataclass
class Inventory:
    """Synthetic remote inventory and the setup-only operation permission."""

    attached: bool = True
    stacks: int = 1
    operation: str | None = None
    allow_create: bool = False


@dataclass(frozen=True)
class EngineSettings:
    """Immutable caller-selected engine and provider installation inputs."""

    engine: str
    version: str
    cache: Path
    executable: str


def provider_installation(root, settings):
    """Use an absolute warm mirror or an isolated cache for cold downloads."""
    engine = settings.engine
    version = settings.version
    host = "registry.opentofu.org" if engine == "tofu" else "registry.terraform.io"
    machine = {"arm64": "arm64", "aarch64": "arm64", "x86_64": "amd64"}
    target = f"{sys.platform}_{machine[platform.machine()]}"
    mirrors = list(settings.cache.glob(f"*/hashicorp/aws/{version}/{target}"))
    if mirrors:
        mirror = root / "mirror" / host / "hashicorp" / "aws" / version / target
        mirror.parent.mkdir(parents=True)
        mirror.symlink_to(mirrors[0].resolve(), target_is_directory=True)
        mirror_path = json.dumps(str(root / "mirror"))
        installation = "provider_installation { filesystem_mirror { "
        installation += f"path = {mirror_path} }}"
        return installation + " }"
    # Registry verification stays enabled. The first successful init supplies
    # the lock that allows subsequent fixtures to trust this private cache.
    private_cache = root / "provider-cache"
    private_cache.mkdir(mode=0o700)
    installation = f"plugin_cache_dir = {json.dumps(str(private_cache))}\n"
    return installation + "provider_installation { direct {} }"


class FakeCloudFormation:
    """Small strict AWS Query endpoint, intentionally not a cloud emulator."""

    def __init__(self):
        """Initialize synthetic inventory and local transport state."""
        self.requests = []
        self.unexpected = []
        self.inventory = Inventory()
        self.server = None
        self.thread = None

    def actions(self, action, start=0):
        """Return recorded synthetic requests of one operation type."""
        return [item for item in self.requests[start:] if item["Action"] == action]

    def dispatch(self, fields):
        """Record a request and route it to its narrowly scoped handler."""
        action = fields.get("Action", "")
        self.requests.append(dict(fields))
        handlers = {
            "DescribeStackSet": self.describe_stackset,
            "ListStackInstances": self.list_instances,
            "DeleteStackInstances": self.delete_instances,
            "CreateStackInstances": self.start_operation,
            "UpdateStackSet": self.start_operation,
            "DescribeStackSetOperation": self.describe_operation,
        }
        return handlers.get(action, self.unexpected_action)(fields)

    def describe_stackset(self, fields):
        """Return the preexisting synthetic StackSet configuration."""
        action = fields["Action"]
        arn = f"arn:aws:cloudformation:us-east-1:{ACCOUNT}"
        arn += f":stackset/{NAME}:synthetic"
        return 200, xml_response(
            action,
            "<StackSet>"
            f"<StackSetName>{NAME}</StackSetName>"
            f"<StackSetId>{NAME}:synthetic</StackSetId>"
            f"<StackSetARN>{arn}</StackSetARN>"
            "<Status>ACTIVE</Status><PermissionModel>SERVICE_MANAGED</PermissionModel>"
            "<AutoDeployment><Enabled>true</Enabled>"
            "<RetainStacksOnAccountRemoval>false</RetainStacksOnAccountRemoval>"
            "</AutoDeployment>"
            "<ManagedExecution><Active>false</Active></ManagedExecution>"
            "<OperationPreferences><FailureToleranceCount>0</FailureToleranceCount>"
            "<MaxConcurrentCount>1</MaxConcurrentCount>"
            "<RegionConcurrencyType>SEQUENTIAL</RegionConcurrencyType>"
            "</OperationPreferences>"
            f"<TemplateBody>{escape(TEMPLATE)}</TemplateBody>"
            "</StackSet>",
        )

    def list_instances(self, fields):
        """Return the currently attached synthetic stack inventory."""
        action = fields["Action"]
        members = ""
        if self.inventory.attached:
            members = (
                "<member>"
                f"<StackSetId>{NAME}:synthetic</StackSetId>"
                f"<Account>{ACCOUNT}</Account><Region>{REGION}</Region>"
                f"<OrganizationalUnitId>{OU}</OrganizationalUnitId>"
                "<StackId>synthetic-stack</StackId><Status>CURRENT</Status>"
                "</member>"
            )
        return 200, xml_response(action, f"<Summaries>{members}</Summaries>")

    def delete_instances(self, fields):
        """Reject malformed target context or apply explicit retention."""
        action = fields["Action"]
        valid = (
            fields.get("DeploymentTargets.OrganizationalUnitIds.member.1") == OU
            and fields.get("Regions.member.1") == REGION
            and fields.get("StackSetName") == NAME
            and fields.get("CallAs") == "SELF"
            and fields.get("RetainStacks") in {"true", "false"}
            and not any(key.startswith("Accounts.") for key in fields)
        )
        if not valid:
            body = (
                b"<ErrorResponse><Error><Type>Sender</Type>"
                b"<Code>ValidationError</Code>"
                b"<Message>Accounts must contain twelve-digit account IDs; "
                b"organization identifiers require DeploymentTargets.</Message>"
                b"</Error><RequestId>synthetic-request</RequestId></ErrorResponse>"
            )
            return 400, body
        self.inventory.attached = False
        self.inventory.stacks = int(fields["RetainStacks"] == "true")
        self.inventory.operation = "synthetic-operation"
        return 200, xml_response(
            action,
            f"<OperationId>{self.inventory.operation}</OperationId>",
        )

    def start_operation(self, fields):
        """Permit create or update only during isolated fixture setup."""
        action = fields["Action"]
        if not self.inventory.allow_create:
            return self.unexpected_action(fields)
        self.inventory.operation = "synthetic-create"
        return 200, xml_response(
            action,
            f"<OperationId>{self.inventory.operation}</OperationId>",
        )

    def describe_operation(self, fields):
        """Return successful completion only for an existing operation."""
        action = fields["Action"]
        if not self.inventory.operation:
            return self.unexpected_action(fields)
        return 200, xml_response(
            action,
            "<StackSetOperation>"
            f"<OperationId>{self.inventory.operation}</OperationId>"
            "<Action>DELETE</Action><Status>SUCCEEDED</Status>"
            "</StackSetOperation>",
        )

    def unexpected_action(self, fields):
        """Reject and record an unsupported service operation."""
        action = fields.get("Action", "")
        self.unexpected.append(action)
        return (
            400,
            b"<ErrorResponse><Error><Code>ValidationError</Code></Error></ErrorResponse>",
        )

    def __enter__(self):
        """Start the loopback service and return its request inventory."""
        service = self

        class Handler(BaseHTTPRequestHandler):
            """Serve synthetic AWS Query requests without logging their details."""

            # BaseHTTPRequestHandler dispatches POST by this exact method name.
            def do_POST(self):  # pylint: disable=invalid-name
                """Implement the BaseHTTPRequestHandler POST method contract."""
                length = int(self.headers.get("Content-Length", "0"))
                fields = dict(
                    urllib.parse.parse_qsl(self.rfile.read(length).decode()),
                )
                status, body = service.dispatch(fields)
                self.send_response(status)
                self.send_header("Content-Type", "text/xml")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *_args):
                """Suppress HTTP logs so request details cannot leak."""

        self.server = ThreadingHTTPServer((LOOPBACK, 0), Handler)
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        return self

    @property
    def endpoint(self):
        """Return the bound loopback CloudFormation endpoint."""
        return f"http://{LOOPBACK}:{self.server.server_port}"

    def __exit__(self, *_args):
        """Stop the fake service and join its serving thread."""
        self.server.shutdown()
        self.server.server_close()
        self.thread.join(timeout=5)

    def query(self, action, **fields):
        """Send one proxy-free bounded request to the fake service."""
        # Disable proxy discovery, including inherited proxy environment settings.
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        data = urllib.parse.urlencode(
            {"Action": action, "Version": "2010-05-15", **fields},
        ).encode()
        with opener.open(self.endpoint, data, timeout=5) as response:
            return response.read()


class Harness:
    """Run isolated configurations against one strictly local fake service."""

    def __init__(self, root, module, settings, service):
        """Prepare isolated process configuration and provider installation."""
        self.root = root
        self.module = module
        self.settings = settings
        self.service = service
        self.environment = clean_environment(root)
        self.environment["TF_CLI_CONFIG_FILE"] = str(root / "cli.tfrc")
        (root / "empty-config").touch()
        (root / "empty-credentials").touch()
        (root / "cli.tfrc").write_text(provider_installation(root, settings))
        self.executable = settings.executable

    def command(self, directory, *arguments, expected=(0,)):
        """Run one supervised command without exposing captured output."""
        try:
            result = run_process(
                [self.executable, *arguments],
                directory,
                self.environment,
            )
        except subprocess.TimeoutExpired as exc:
            message = "Engine command timed out; group terminated"
            raise VerificationError(message) from exc
        require(
            result.returncode in expected,
            f"Engine {arguments[0]} failed ({result.returncode}); output withheld",
        )
        require(not self.service.unexpected, "Unexpected fake-service action")
        return result

    def configuration(self, directory, adopted=True, **overrides):
        """Write fictitious provider configuration with explicit loopback routing."""
        inputs = {
            "source": "./subject",
            "name": NAME,
            "template_body": TEMPLATE,
            "stack_set_instance_region": REGION,
            "organizational_unit_ids": [OU],
            "ignore_deployment_targets_changes": adopted,
            **overrides,
        }
        document = {
            "terraform": {
                "required_providers": {
                    "aws": {
                        "source": "hashicorp/aws",
                        "version": f"= {self.settings.version}",
                    },
                },
            },
            "provider": {
                "aws": {
                    "region": "us-east-1",
                    "access_key": "synthetic-access-key",
                    "secret_key": "synthetic-secret-key",
                    "skip_credentials_validation": True,
                    "skip_requesting_account_id": True,
                    "skip_metadata_api_check": True,
                    "skip_region_validation": True,
                    "max_retries": 0,
                    "endpoints": {"cloudformation": self.service.endpoint},
                },
            },
            "module": {"subject": inputs},
        }
        (directory / "main.tf.json").write_text(json.dumps(document))

    def fixture(self, name, adopted=True):
        """Copy only trusted module sources into fresh isolated storage."""
        directory = self.root / name
        directory.mkdir()
        subject = directory / "subject"
        subject.mkdir()
        # Never copy initialized state, credentials, plans, symlinks or tests.
        for filename in ("main.tf", "variables.tf", "outputs.tf"):
            source = self.module / filename
            validate_source(source)
            shutil.copyfile(source, subject / filename)
        self.configuration(directory, adopted)
        shared_lock = self.root / "provider.lock.hcl"
        fixture_lock = directory / ".terraform.lock.hcl"
        if shared_lock.exists():
            shutil.copyfile(shared_lock, fixture_lock)
        self.command(directory, "init", "-backend=false", "-input=false", "-no-color")
        if not shared_lock.exists():
            shutil.copyfile(fixture_lock, shared_lock)
        return directory

    def import_fixture(self, directory, address, target=OU, call_as="SELF"):
        """Import through the real provider and assert its empty target state."""
        self.command(directory, "import", "-no-color", STACKSET, f"{NAME},{call_as}")
        # CloudFormation does not return operation_preferences on DescribeStackSet.
        # Persist this independent StackSet-only setting before importing instances.
        self.service.inventory.allow_create = True
        self.command(
            directory,
            "apply",
            "-auto-approve",
            "-input=false",
            "-no-color",
            f"-target={STACKSET}",
        )
        self.service.inventory.allow_create = False
        self.command(
            directory,
            "import",
            "-no-color",
            address,
            f"{NAME},{target},{REGION},{call_as}",
        )
        state = json.loads(self.command(directory, "show", "-json").stdout)
        resources = state["values"]["root_module"]["child_modules"][0]["resources"]
        instance = next(item for item in resources if item["address"] == address)
        require(
            instance["values"].get("deployment_targets", []) == [],
            "Real import/read unexpectedly populated deployment_targets",
        )
        actions = [item["Action"] for item in self.service.requests]
        require(
            "ListStackInstances" in actions,
            "Real import did not call ListStackInstances",
        )

    def plan(self, directory, *extra):
        """Create a synthetic plan and reject any service mutation."""
        start = len(self.service.requests)
        result = self.command(
            directory,
            "plan",
            "-input=false",
            "-no-color",
            "-out=synthetic.plan",
            *extra,
            expected=(0, 1),
        )
        requests = self.service.requests[start:]
        require(
            all(item["Action"] in READ_ACTIONS for item in requests),
            "Plan performed a remote mutation",
        )
        return result

    def changes(self, directory):
        """Read only this fixtures synthetic plan action inventory."""
        document = json.loads(
            self.command(directory, "show", "-json", "synthetic.plan").stdout,
        )
        return document.get("resource_changes", [])

    def clean_plan(self, directory):
        """Require all planned resource actions to be no-ops."""
        require(self.plan(directory).returncode == 0, "Expected successful plan")
        changes = self.changes(directory)
        for item in changes:
            require(
                item["change"]["actions"] == ["no-op"],
                "Expected no remote actions",
            )
        return changes

    def guarded(self, directory, *extra):
        """Require the specific prevent_destroy failure diagnostic."""
        result = self.plan(directory, *extra)
        diagnostic = result.stdout + result.stderr
        require(result.returncode != 0, "Destructive plan unexpectedly succeeded")
        guard_named = "prevent_destroy" in diagnostic
        require(
            guard_named and "cannot be destroyed" in diagnostic.lower(),
            "Missing specific prevent_destroy diagnostic",
        )

    @staticmethod
    def passed(case):
        """Report one value-free verification case label."""
        print(f"PASS {case}", flush=True)

    def verify_adoption(self):
        """Verify clean import, ignored target inputs and every destruction guard."""
        adopted = self.fixture("adopted")
        self.import_fixture(adopted, ADOPTED)
        self.clean_plan(adopted)
        self.passed("real import/read leaves empty targets; guarded adoption clean")
        for field, value in (
            ("organizational_unit_ids", ["ou-abcd-22222222"]),
            ("accounts", ["222222222222"]),
            ("account_filter_type", "INTERSECTION"),
            ("accounts_url", "s3://synthetic-bucket/accounts.csv"),
        ):
            self.configuration(adopted, **{field: value})
            self.clean_plan(adopted)
        self.configuration(adopted)
        self.passed("all four deployment target changes ignored")
        self.guarded(adopted, "-destroy")
        self.configuration(adopted, stack_set_instance_region="eu-west-1")
        self.guarded(adopted)
        self.configuration(adopted, name="example-renamed")
        self.guarded(adopted)
        self.configuration(adopted, adopted=False)
        self.guarded(adopted)
        self.configuration(adopted)
        self.passed(
            "prevent_destroy rejects destroy, region/name replacement, mode off",
        )
        return adopted

    def verify_import_formats(self):
        """Exercise root, multiple-unit and delegated-administrator identifiers."""
        for label, target, call_as in (
            ("root", "r-abcd", "SELF"),
            ("multiple-units", f"{OU}/ou-abcd-22222222", "SELF"),
            ("delegated-admin", f"{OU}/ou-abcd-22222222", "DELEGATED_ADMIN"),
        ):
            imported = self.fixture(label)
            self.configuration(
                imported,
                organizational_unit_ids=target.split("/"),
                call_as=call_as,
            )
            start = len(self.service.requests)
            self.import_fixture(imported, ADOPTED, target, call_as)
            self.clean_plan(imported)
            reads = self.service.actions("ListStackInstances", start)
            require(
                reads and all(item.get("CallAs") == call_as for item in reads),
                "Import/read did not propagate CallAs",
            )
        self.passed("root, multiple-unit and delegated-administrator imports")

    def verify_default_replacement(self):
        """Reproduce replacement when imported targets are not ignored."""
        default = self.fixture("default", adopted=False)
        self.import_fixture(default, DEFAULT)
        require(self.plan(default).returncode == 0, "Default import plan failed")
        candidates = self.changes(default)
        instance = next(item for item in candidates if item["address"] == DEFAULT)
        require(
            set(instance["change"]["actions"]) == {"delete", "create"},
            "Default imported target replacement not reproduced",
        )
        self.passed("default-path imported empty-target replacement reproduced")

    def verify_legacy_migration(self):
        """Create real provider state and verify its singleton address migration."""
        # Build legacy state through real import/create, not hand-edited JSON.
        legacy = self.fixture("legacy", adopted=False)
        legacy_main = legacy / "subject" / "main.tf"
        current = legacy_main.read_text()
        singleton = re.sub(
            r"(?ms)^moved \{.*?^\}\n?",
            "",
            current,
        )
        singleton = re.sub(
            r'(?ms)^resource "aws_cloudformation_stack_set_instance" '
            r'"ignore_deployment_targets" \{.*?^\}\n?',
            "",
            singleton,
        )
        singleton = re.sub(r"(?m)^  count\s*=.*\n", "", singleton)
        legacy_main.write_text(singleton)
        legacy_address = DEFAULT.removesuffix("[0]")
        self.import_fixture(legacy, legacy_address)
        # Supply real target state through a disposable successful create before
        # restoring production sources, so legacy migration tests realistic state.
        self.command(legacy, "state", "rm", legacy_address)
        self.service.inventory.allow_create = True
        self.command(legacy, "apply", "-auto-approve", "-input=false", "-no-color")
        self.service.inventory.allow_create = False
        legacy_main.write_text(current)
        changes = self.clean_plan(legacy)
        moved = next(item for item in changes if item["address"] == DEFAULT)
        require(
            moved.get("previous_address") == legacy_address,
            "Legacy singleton did not move to this[0]",
        )
        self.passed("legacy singleton migrates to this[0] without remote actions")

    def verify_unguarded_delete(self):
        """Prove the provider sends organization identifiers as account numbers."""
        # Disposable separate resource: never weaken the production guard.
        bug = self.fixture("unguarded")
        bug_main = bug / "subject" / "main.tf"
        bug_main.write_text(
            bug_main.read_text().replace("prevent_destroy = true", ""),
        )
        self.import_fixture(bug, ADOPTED)
        start = len(self.service.requests)
        result = self.command(
            bug,
            "destroy",
            "-auto-approve",
            "-input=false",
            "-no-color",
            f"-target={ADOPTED}",
            expected=(1,),
        )
        deletes = self.service.actions("DeleteStackInstances", start)
        require(len(deletes) == 1, "Expected one rejected provider delete")
        require(
            deletes[0].get("Accounts.member.1") == OU
            and not any(key.startswith("DeploymentTargets") for key in deletes[0]),
            "Provider delete bug not reproduced",
        )
        require(
            "ValidationError" in result.stdout + result.stderr,
            "Provider did not report fake service rejection",
        )
        self.passed("unguarded provider delete incorrectly sends OU in Accounts")

    def verify_retention_handoff(self, adopted):
        """Coordinate configuration and state changes without remote mutations."""
        start = len(self.service.requests)
        # Prepare the standalone configuration before handing off the binding.
        document = json.loads((adopted / "main.tf.json").read_text())
        del document["module"]
        document["resource"] = {
            "aws_cloudformation_stack_set": {
                "retained": {
                    "name": NAME,
                    "permission_model": "SERVICE_MANAGED",
                    "template_body": TEMPLATE,
                    "auto_deployment": {
                        "enabled": True,
                        "retain_stacks_on_account_removal": False,
                    },
                    "operation_preferences": {
                        "failure_tolerance_count": 0,
                        "max_concurrent_count": 1,
                        "region_concurrency_type": "SEQUENTIAL",
                    },
                },
            },
        }
        # Automation stays paused throughout this coordinated local handoff.
        self.command(
            adopted,
            "state",
            "mv",
            STACKSET,
            "aws_cloudformation_stack_set.retained",
        )
        (adopted / "main.tf.json").write_text(json.dumps(document))
        self.command(adopted, "state", "rm", ADOPTED)
        self.clean_plan(adopted)
        requests = self.service.requests[start:]
        require(
            self.service.inventory.attached and self.service.inventory.stacks == 1,
            "Stacks not retained",
        )
        require(
            all(item["Action"] in READ_ACTIONS for item in requests),
            "Retention handoff mutated remote objects",
        )
        self.passed("state-rm plus coordinated StackSet handoff prevents recreation")

    def verify_valid_deletion(self):
        """Check explicit target deletion, retention choices and final inventory."""
        for retain in ("true", "false"):
            self.service.inventory.attached = True
            self.service.inventory.stacks = 1
            self.service.query(
                "DeleteStackInstances",
                StackSetName=NAME,
                CallAs="SELF",
                **{
                    "DeploymentTargets.OrganizationalUnitIds.member.1": OU,
                    "Regions.member.1": REGION,
                    "RetainStacks": retain,
                },
            )
            completion = self.service.query(
                "DescribeStackSetOperation",
                StackSetName=NAME,
                OperationId="synthetic-operation",
            )
            inventory = self.service.query("ListStackInstances", StackSetName=NAME)
            require(b"SUCCEEDED" in completion, "Delete operation incomplete")
            require(b"<member>" not in inventory, "StackSet inventory not empty")
            require(
                self.service.inventory.stacks == int(retain == "true"),
                "Explicit retention choice not respected",
            )
        self.passed("valid DeploymentTargets delete; retention choices and inventory")

    def verify(self):
        """Execute every provider-level lifecycle scenario in order."""
        version = json.loads(
            self.command(self.root, "version", "-json").stdout,
        )["terraform_version"]
        engine = self.settings.engine
        provider = self.settings.version
        print(
            f"Engine {engine} {version}; AWS provider {provider}",
            flush=True,
        )
        adopted = self.verify_adoption()
        self.verify_import_formats()
        self.verify_default_replacement()
        self.verify_legacy_migration()
        self.verify_unguarded_delete()
        self.verify_retention_handoff(adopted)
        self.verify_valid_deletion()
        print(
            "Local evidence only; cloud verification and human review remain gates.",
        )


def main(argv=None):
    """Validate explicit inputs and run the matrix in disposable storage."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--module", required=True, type=Path)
    parser.add_argument("--provider-version", default="6.75.0")
    parser.add_argument("--engine", choices=("tofu", "terraform"), default="tofu")
    parser.add_argument("--engine-path", type=Path)
    parser.add_argument(
        "--provider-cache",
        type=Path,
        default=Path.home() / ".terraform.d" / "plugin-cache",
    )
    args = parser.parse_args(argv)
    require(
        re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", args.provider_version),
        "Provider version must be an exact release",
    )
    module = args.module.resolve()
    require(module.is_dir(), "Module directory does not exist")
    executable = engine_binary(args.engine, args.engine_path)
    settings = EngineSettings(
        args.engine,
        args.provider_version,
        args.provider_cache,
        executable,
    )
    with (
        tempfile.TemporaryDirectory(prefix="stack-set-lifecycle-") as temporary,
        FakeCloudFormation() as service,
    ):
        Harness(Path(temporary), module, settings, service).verify()
    return 0


def interrupted(_signum, _frame):
    """Translate termination into normal Python resource cleanup."""
    raise KeyboardInterrupt


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, interrupted)
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("FAIL interrupted; subprocess groups terminated.")
        sys.exit(130)
    except VerificationError as error:
        print(f"FAIL {error}")
        sys.exit(1)
    except (OSError, ValueError, KeyError):
        # Exception details might include output, configuration or sensitive paths.
        print("FAIL lifecycle verification; subprocess/state/plan details withheld.")
        sys.exit(1)
