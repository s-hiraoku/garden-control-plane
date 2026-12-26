#!/usr/bin/env python3
"""Read-only weekly Samwise scan and gardening offer generator.

Reads ``samwise.toml`` in the control plane root, inspects each target repo's
``docs/samwise/ledger.md`` and recent merged/open PRs via ``gh`` (read-only),
optionally synthesizes a gardening offer with Claude Code using hirastack's
samwise skills, and writes a Markdown report (and optional GitHub Issue).
"""

from __future__ import annotations

import argparse
import base64
from datetime import datetime, timezone
import json
from pathlib import Path
import subprocess
import sys
import tomllib
from typing import Any


REPO_ROOT = Path(__file__).resolve().parents[1]


def _run(cmd: list[str], *, input_text: str | None = None, timeout: int = 120) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        cmd,
        input=input_text,
        text=True,
        capture_output=True,
        timeout=timeout,
        check=False,
    )


def load_samwise_targets(config_path: Path, filter_repo: str = "") -> list[str]:
    data = tomllib.loads(config_path.read_text(encoding="utf-8"))
    raw = (data.get("repos") or {}).get("targets") or []
    targets = [str(item).strip() for item in raw if str(item).strip()]
    if filter_repo.strip():
        needle = filter_repo.strip()
        targets = [t for t in targets if t == needle or t.endswith(f"/{needle}")]
    return targets


def _fetch_ledger(repo: str) -> str | None:
    proc = _run(["gh", "api", f"repos/{repo}/contents/docs/samwise/ledger.md", "--jq", ".content"])
    if proc.returncode != 0 or not proc.stdout.strip():
        return None
    try:
        return base64.b64decode(proc.stdout.strip()).decode("utf-8", errors="replace")
    except Exception:
        return None


def _parse_ledger_summary(ledger_md: str | None) -> dict[str, Any]:
    if ledger_md is None:
        return {"has_ledger": False, "failing_rows": [], "pass_count": 0}
    failing: list[str] = []
    pass_count = 0
    for line in ledger_md.splitlines():
        s = line.strip()
        if not s.startswith("|") or s.startswith("| ---") or s.startswith("|---"):
            continue
        cells = [c.strip() for c in s.strip("|").split("|")]
        if len(cells) < 3:
            continue
        joined_lower = " ".join(cells).lower()
        if "| pass |" in f"| {' | '.join(c.lower() for c in cells)} |":
            pass_count += 1
        elif any(tok in joined_lower for tok in ("fail", "missing", "drift", "stale", "broken")):
            failing.append(f"`{cells[0]}` (L{cells[1]}): {cells[2]}")
    return {"has_ledger": True, "failing_rows": failing, "pass_count": pass_count}


def _fetch_recent_prs(repo: str, limit: int = 8) -> list[dict[str, Any]]:
    proc = _run(
        [
            "gh",
            "pr",
            "list",
            "-R",
            repo,
            "--state",
            "all",
            "--limit",
            str(limit),
            "--json",
            "number,title,state,mergedAt,updatedAt,url",
        ]
    )
    if proc.returncode != 0 or not proc.stdout.strip():
        return []
    try:
        data = json.loads(proc.stdout)
        return data if isinstance(data, list) else []
    except json.JSONDecodeError:
        return []


def collect_snapshot(targets: list[str]) -> list[dict[str, Any]]:
    snapshots: list[dict[str, Any]] = []
    for repo in targets:
        ledger_md = _fetch_ledger(repo)
        ledger_summary = _parse_ledger_summary(ledger_md)
        prs = _fetch_recent_prs(repo)
        snapshots.append(
            {
                "repo": repo,
                "ledger": ledger_summary,
                "recent_prs": prs,
            }
        )
    return snapshots


def render_deterministic_markdown(snapshots: list[dict[str, Any]], today: str) -> str:
    lines = [
        f"# Samwise Weekly Gardening Offer ({today})",
        "",
        "Read-only weekly scan based on `samwise.toml`. No target repository files were modified.",
        "",
        "| Repository | Ledger | Pass | Failing / Attention Rows | Recent PRs |",
        "| --- | --- | ---: | ---: | ---: |",
    ]
    for item in snapshots:
        repo = item["repo"]
        led = item["ledger"]
        has_led = "present" if led["has_ledger"] else "none (offer survey)"
        lines.append(
            f"| `{repo}` | {has_led} | {led['pass_count']} | {len(led['failing_rows'])} | {len(item['recent_prs'])} |"
        )
    lines.append("")
    for item in snapshots:
        repo = item["repo"]
        led = item["ledger"]
        lines.append(f"## {repo}")
        if not led["has_ledger"]:
            lines.append("- `docs/samwise/ledger.md` が未作成です（`samwise-survey` 候補）。")
        elif led["failing_rows"]:
            lines.append("- **要確認 / Failing ledger rows:**")
            for row in led["failing_rows"][:10]:
                lines.append(f"  - {row}")
        else:
            lines.append(f"- Ledger は全件パスまたは要対応行なし（pass={led['pass_count']}）。")
        if item["recent_prs"]:
            lines.append("- **直近 PR:**")
            for pr in item["recent_prs"][:5]:
                lines.append(f"  - #{pr.get('number')} [{pr.get('state')}] {pr.get('title')} ({pr.get('url')})")
        lines.append("")
    return "\n".join(lines).strip() + "\n"


def synthesize_with_claude(
    snapshots: list[dict[str, Any]],
    *,
    hirastack_dir: Path | None,
    today: str,
) -> str | None:
    skill_notes: list[str] = []
    if hirastack_dir is not None:
        for rel in (
            "skills/samwise-gardening/SKILL.md",
            "skills/samwise-survey/SKILL.md",
        ):
            p = hirastack_dir / rel
            if p.is_file():
                skill_notes.append(f"- {p}")
    prompt = (
        f"今日は {today} です。あなたは Samwise として、週次の read-only スキャン結果から"
        "オーナー向けの短い日本語 Gardening Offer レポートを作成してください。\n"
        "- これは提案（offer）のみであり、まだコード変更や PR 作成は行わないでください。\n"
        "- 各リポジトリについて (1) ledger が無ければ `samwise-survey` を提案、"
        "(2) failing 行や繰り返しそうな問題があれば優先度の高い雑草を最大 2 件まで提案、"
        "(3) 特に無ければ 1 行で異常なしと書いてください。\n"
        "- 参照用スキル:\n"
        + ("\n".join(skill_notes) if skill_notes else "- (none)")
        + "\n\nスキャン結果 JSON:\n```json\n"
        + json.dumps(snapshots, ensure_ascii=False, indent=2)
        + "\n```\n"
    )
    proc = _run(
        [
            "claude",
            "-p",
            "--model",
            "sonnet",
            "--permission-mode",
            "plan",
            "--allowedTools",
            "Read,Glob,Grep",
            "--max-turns",
            "10",
        ],
        input_text=prompt,
        timeout=300,
    )
    if proc.returncode == 0 and proc.stdout.strip():
        return proc.stdout.strip() + "\n"
    return None


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Run weekly read-only Samwise scan")
    parser.add_argument("--config", type=Path, default=REPO_ROOT / "samwise.toml")
    parser.add_argument("--repo", default="", help="Optional single repo filter")
    parser.add_argument("--hirastack-dir", type=Path, default=None)
    parser.add_argument("--no-agent", action="store_true", help="Skip Claude synthesis")
    parser.add_argument("--output", type=Path, default=None, help="Write report markdown to file")
    parser.add_argument("--create-issue", action="store_true", help="Create a weekly offer Issue in this repo")
    parser.add_argument("--issue-repo", default="s-hiraoku/garden-control-plane")
    args = parser.parse_args(argv)

    today = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    targets = load_samwise_targets(args.config, args.repo)
    if not targets:
        print("No matching targets in samwise.toml", file=sys.stderr)
        return 1

    snapshots = collect_snapshot(targets)
    base_md = render_deterministic_markdown(snapshots, today)
    report_md = base_md
    if not args.no_agent:
        ai_offer = synthesize_with_claude(
            snapshots,
            hirastack_dir=args.hirastack_dir,
            today=today,
        )
        if ai_offer:
            report_md = ai_offer + "\n---\n\n<details>\n<summary>Deterministic scan snapshot</summary>\n\n" + base_md + "\n</details>\n"

    if args.output is not None:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(report_md, encoding="utf-8")
    else:
        print(report_md)

    if args.create_issue:
        title = f"[samwise] Weekly gardening offer ({today})"
        proc = _run(
            [
                "gh",
                "issue",
                "create",
                "--repo",
                args.issue_repo,
                "--title",
                title,
                "--body",
                report_md,
            ]
        )
        if proc.returncode != 0:
            print(f"Failed to create issue: {proc.stderr}", file=sys.stderr)
            return 1
        print(f"Created issue: {proc.stdout.strip()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
