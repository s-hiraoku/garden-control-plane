"""Exercise the control plane's pinned CLI and Node wrappers without target access."""

import json
from pathlib import Path
from tempfile import TemporaryDirectory
import tomllib

from garden import __version__
from garden.checks import run_check
from garden.definition import load_definition

NODE_MAJORS = {"kobitokey-studio": 24, "shift-log": 24, "hiraoku-agent-base": 26}
PROBE = """
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const npm = execFileSync('npm', ['--version'], {encoding: 'utf8'}).trim();
writeFileSync(process.env.GARDEN_EVIDENCE_DIR + '/toolchain-diagnostic.json',
              JSON.stringify({node: process.versions.node, npm}));
"""


def main():
    catalog = tomllib.loads(Path("garden.toml").read_text())
    ref = catalog["hub"]["nursery_ref"]
    errors = []
    if ref != f"v{__version__}":
        errors.append(f"catalog {ref} differs from checked-out Nursery v{__version__}")
    for repo, entry in catalog["repositories"].items():
        root = Path(entry["garden_dir"])
        checks = load_definition(root / "garden.toml").checks
        print(f"{repo}: {len(checks)} checks, Nursery v{__version__}")
        if repo not in NODE_MAJORS:
            continue
        major = NODE_MAJORS[repo]
        key = f"GARDEN_NODE{major}_BIN"
        for check in checks.values():
            if check.status == "active" and key not in check.env_allow:
                errors.append(f"{repo}/{check.name}: missing {key} in env_allow")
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
    if errors:
        raise SystemExit("\n".join(errors))


if __name__ == "__main__":
    main()
