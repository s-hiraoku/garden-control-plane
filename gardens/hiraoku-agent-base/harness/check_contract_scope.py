"""HAB の設計の検証契約に、ワーカーが変えてよい範囲の変更しかないことを確かめる。

対象リポジトリの最上位で動かす。main から分かれた時点の契約と比べ、文書の記録
（ハッシュ、要約への追記、新しい context 文書）と、引用の行番号だけを認める。
要件、検査、矛盾の記録が変わっていれば失敗にする。
"""

import copy
import json
import pathlib
import subprocess
import sys

CONTRACT = "verification/design/contract.json"


def git(*args: str) -> str:
    return subprocess.run(
        ["git", *args], check=True, capture_output=True, text=True
    ).stdout


def without_positions(contract: dict) -> dict:
    rest = copy.deepcopy(contract)
    del rest["documents"]
    for requirement in rest["requirements"]:
        for citation in requirement["citations"]:
            del citation["start"], citation["end"]
    return rest


def problems(before: dict, after: dict) -> list[str]:
    found = []
    if without_positions(before) != without_positions(after):
        found.append("文書の記録と引用の行番号のほかが変わっています")
    old = {doc["path"]: doc for doc in before["documents"]}
    new = {doc["path"]: doc for doc in after["documents"]}
    if len(new) != len(after["documents"]):
        found.append("同じ文書が 2 回登録されています")
    found += [f"{path}: 文書の記録が消えています" for path in old.keys() - new.keys()]
    for path, doc in new.items():
        if path not in old:
            if doc.get("role") != "context":
                found.append(f"{path}: 新しい文書の role は context だけです")
            continue
        fixed = {"sha256", "summary"}
        if {k: v for k, v in doc.items() if k not in fixed} != {
            k: v for k, v in old[path].items() if k not in fixed
        }:
            found.append(f"{path}: ハッシュと要約のほかが変わっています")
        if not doc["summary"].startswith(old[path]["summary"]):
            found.append(f"{path}: 要約は追記だけができます")
    return sorted(found)


def main() -> int:
    base = git("merge-base", "HEAD", "refs/remotes/origin/main").strip()
    before = json.loads(git("show", f"{base}:{CONTRACT}"))
    after = json.loads(pathlib.Path(CONTRACT).read_text(encoding="utf-8"))
    found = problems(before, after)
    for line in found:
        print(f"{CONTRACT}: {line}", file=sys.stderr)
    return 1 if found else 0


if __name__ == "__main__":
    raise SystemExit(main())
