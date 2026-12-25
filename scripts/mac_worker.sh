#!/bin/sh
# Mac のワーカーを1回動かす。
#
# 受け持つのは、garden.toml の [loops.implement].repos に書いていないガーデンだけ。
# 書いてあるガーデンはクラウドワーカーが実装するので、同じ garden:ready の Issue を取り合わない。
# エージェントは各ガーデンの [workflow].default_agent で決まる。PR を作ったら終わり、
# CI とレビューへの対応はクラウドが引き継ぐ（garden.toml の care_pr_authors）。
# 引数はそのまま `garden worker` に渡る（例: --dry-run）。
set -eu
cd "$(dirname "$0")/.."

CATALOG=garden.mac.toml
NURSERY=.garden/nursery-cli
REPO_URL=https://github.com/s-hiraoku/hiraoku-software-garden.git

# [worker] を残すと、クラウドの実行者 ID・状態ストア・計画を共有してしまうため外す。
# [loops] は状態ストアを前提にするクラウド側の設定なので、一緒に外す。
PLAN="$(python3 - "$CATALOG" <<'PY'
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
loops = catalog.pop("loops", {})
if local != catalog:
    sys.exit("garden.toml から [worker] と [loops] だけを外せませんでした")
Path(sys.argv[1]).write_text(text, encoding="utf-8")
cloud = loops.get("implement", {}).get("repos")
if cloud is None:
    # repos を省くと、クラウドが全部のガーデンを受け持つ。
    cloud = list(catalog["repositories"])
unknown = [r for r in cloud if r not in catalog["repositories"]]
if unknown:
    # 書き間違えたガーデンを、Mac の担当とみなさない。
    sys.exit(f"[loops.implement].repos に知らないガーデンがあります: {', '.join(unknown)}")
print(catalog["hub"]["nursery_ref"], *(r for r in catalog["repositories"] if r not in cloud))
PY
)"

REF="${PLAN%% *}"
if [ "$PLAN" = "$REF" ]; then
  echo "Mac が受け持つガーデンはありません" >&2
  exit 0
fi
REPOS=
for repo in ${PLAN#* }; do REPOS="$REPOS --repo $repo"; done

[ -d "$NURSERY/.git" ] || git clone --quiet "$REPO_URL" "$NURSERY"
if [ "$(git -C "$NURSERY" describe --tags --exact-match 2>/dev/null || true)" != "$REF" ]; then
  git -C "$NURSERY" fetch --quiet "$REPO_URL" "refs/tags/$REF:refs/tags/$REF"
  git -C "$NURSERY" checkout --quiet "$REF"
fi

# shellcheck disable=SC2086  # REPOS は ID を空白で並べたもの
exec python3 "$NURSERY/garden.py" --catalog "$CATALOG" worker --once $REPOS \
  --max-issues 1 --no-watch \
  --clean-clone-cache .garden/clones --json "$@"
