"""Exercise the control plane's pinned CLI and Node wrappers without target access."""

import json
import os
import re
import shlex
from pathlib import Path
from tempfile import TemporaryDirectory
import tomllib

from garden import __version__
from garden.core.checks import run_check
from garden.core.definition import load_definition

NODE_BIN = re.compile(r"\bGARDEN_NODE(\d+)_BIN\b")
PROBE = """
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const npm = execFileSync('npm', ['--version'], {encoding: 'utf8'}).trim();
writeFileSync(process.env.GARDEN_EVIDENCE_DIR + '/toolchain-diagnostic.json',
              JSON.stringify({node: process.versions.node, npm}));
"""


def node_major(root, checks, errors):
    majors = set()
    for check in checks.values():
        if check.status != "active":
            continue
        command = " ".join(check.command)
        referenced = set(NODE_BIN.findall(command))
        for token in shlex.split(command):
            if token.startswith("$GARDEN_DIR/harness/"):
                wrapper = root / token.removeprefix("$GARDEN_DIR/")
                if wrapper.is_file():
                    referenced.update(NODE_BIN.findall(wrapper.read_text()))
        allowed = {match[1] for key in check.env_allow if (match := NODE_BIN.fullmatch(key))}
        if referenced - allowed:
            errors.append(f"{root}/{check.name}: missing Node path in env_allow: {sorted(referenced - allowed)}")
        if len(allowed) > 1:
            errors.append(f"{root}/{check.name}: multiple Node versions in env_allow")
        majors.update(allowed)
    if len(majors) > 1:
        errors.append(f"{root}: conflicting Node versions: {sorted(majors)}")
    return next(iter(majors)) if len(majors) == 1 else None


def check_worker_workflow(ref, majors, errors):
    workflow = Path(".github/workflows/worker.yml")
    if not workflow.exists():
        return
    source = workflow.read_text()
    refs = re.findall(
        r"^ +repository: s-hiraoku/hiraoku-software-garden\s*\n +ref: ([^\n]+)",
        source,
        re.MULTILINE,
    )
    # One checkout per job: plan, lane and finish.
    if {value.strip().strip("\"'") for value in refs} != {ref}:
        errors.append(f"{workflow}: every Nursery checkout must use catalog ref {ref}")
    for major in sorted(majors):
        if not re.search(rf"\bGARDEN_NODE{major}_BIN=", source):
            errors.append(f"{workflow}: missing GARDEN_NODE{major}_BIN setup")


def main():
    catalog = tomllib.loads(Path("garden.toml").read_text())
    ref = catalog["hub"]["nursery_ref"]
    errors = []
    if ref != f"v{__version__}":
        errors.append(f"catalog {ref} differs from checked-out Nursery v{__version__}")
    majors = set()
    for repo, entry in catalog["repositories"].items():
        root = Path(entry["garden_dir"])
        checks = load_definition(root / "garden.toml").checks
        print(f"{repo}: {len(checks)} checks, Nursery v{__version__}")
        major = node_major(root, checks, errors)
        if major is None:
            continue
        majors.add(major)
        if "toolchain" not in checks or checks["toolchain"].status != "active":
            errors.append(f"{repo}: Node checks require an active toolchain probe")
            continue
        with TemporaryDirectory() as tmp:
            work = Path(tmp)
            harness = work / ".garden/harness"
            harness.mkdir(parents=True)
            (harness / "check-toolchain.mjs").write_text(PROBE)
            result = run_check(
                checks["toolchain"], worktree=work, run_id="runtime", step_id=repo,
                step_dir=work / "step", garden_dir=root,
            )
            if result.status != "passed":
                errors.append(f"{repo}: {result.reason} {Path(result.stderr_path).read_text()}")
                continue
            diagnostic = Path(result.evidence_dir) / "toolchain-diagnostic.json"
            versions = json.loads(diagnostic.read_text())
            node, npm = versions["node"], versions["npm"]
            print(f"{repo}: Node {node}, npm {npm}")
            if not node.startswith(f"{major}."):
                errors.append(f"{repo}: expected Node {major}, got {node}")
            expected_npm = os.environ.get("GARDEN_NPM26_VERSION") if major == "26" else None
            if major == "26" and (not expected_npm or npm != expected_npm):
                errors.append(f"{repo}: expected pinned npm {expected_npm}, got {npm}")
    check_worker_workflow(ref, majors, errors)
    if errors:
        raise SystemExit("\n".join(errors))


if __name__ == "__main__":
    main()
