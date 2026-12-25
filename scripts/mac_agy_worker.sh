#!/bin/sh
# Mac で agy（Antigravity CLI）のワーカーを1回動かす。
#
# クラウドワーカー（Claude）は garden:ready、こちらは garden:ready-agy だけを拾うので、
# 同じ Issue を取り合わない。PR を作ったら終わり、CI とレビューへの対応はクラウドが引き継ぐ
# （garden.toml の care_pr_authors）。引数はそのまま `garden worker` に渡る（例: --dry-run）。
set -eu
cd "$(dirname "$0")/.."

CATALOG=garden.mac.toml
NURSERY=.garden/nursery-cli
REPO_URL=https://github.com/s-hiraoku/hiraoku-software-garden.git

# [worker] を残すと、クラウドの実行者 ID・状態ストア・計画を共有してしまうため外す。
# [loops] は状態ストアを前提にするクラウド側の設定なので、一緒に外す。
REF="$(python3 - "$CATALOG" <<'PY'
import re
import sys
import tomllib
from pathlib import Path

source = Path("garden.toml").read_text(encoding="utf-8")
kept, skip = [], False
for line in source.splitlines(keepends=True):
    header = re.match(r"\s*\[+\s*([A-Za-z0-9_-]+)", line)
    if header:
        skip = header[1] in ("worker", "loops")
    if not skip:
        kept.append(line)
text = "".join(kept)
catalog, local = tomllib.loads(source), tomllib.loads(text)
catalog.pop("worker", None)
catalog.pop("loops", None)
if local != catalog:
    sys.exit("garden.toml から [worker] と [loops] だけを外せませんでした")
Path(sys.argv[1]).write_text(text, encoding="utf-8")
print(catalog["hub"]["nursery_ref"])
PY
)"

[ -d "$NURSERY/.git" ] || git clone --quiet "$REPO_URL" "$NURSERY"
if [ "$(git -C "$NURSERY" describe --tags --exact-match 2>/dev/null || true)" != "$REF" ]; then
  git -C "$NURSERY" fetch --quiet "$REPO_URL" "refs/tags/$REF:refs/tags/$REF"
  git -C "$NURSERY" checkout --quiet "$REF"
fi

exec python3 "$NURSERY/garden.py" --catalog "$CATALOG" worker --once \
  --ready-label garden:ready-agy --agent antigravity --max-issues 1 --no-watch \
  --clean-clone-cache .garden/clones --json "$@"
