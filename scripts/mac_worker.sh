#!/bin/sh
# Mac のワーカーを1回動かす。
#
# 受け持つのは、garden.toml の [loops.implement].repos に書いていないガーデンだけ。
# 書いてあるガーデンはクラウドワーカーが実装するので、同じ garden:ready の Issue を取り合わない。
# エージェントは各ガーデンの [workflow].default_agent で決まる。PR を作ったら終わり、
# CI とレビューへの対応はクラウドが引き継ぐ（garden.toml の care_pr_authors）。
# 順番は、クラウドと同じ実行計画（garden.toml の [worker.schedule]）で決める。前提の Issue が
# 終わるまで、また同じファイルを変える PR がマージされるまで、次の Issue を待たせる。
# ファイルが重ならない Issue は、2 件まで同時に実装する。1 件終わると、次をすぐ始める。
# --max-issues は 1 回の起動で始める数の上限。使い切ったら、次の自動起動が続きを始める。
# 引数はそのまま `garden worker` に渡る（例: --dry-run）。
set -eu
cd "$(dirname "$0")/.."

CATALOG=garden.mac.toml
NURSERY=.garden/nursery-cli
REPO_URL=https://github.com/s-hiraoku/hiraoku-software-garden.git

# [worker] を残すと、クラウドの実行者 ID と状態ストアを共有してしまうため外す。
# [loops] は状態ストアを前提にするクラウド側の設定なので、一緒に外す。
# そのうえで [worker.schedule] だけを戻し、計画の保存先をこの Mac の中にする。
PLAN="$(python3 - "$CATALOG" <<'PY'
import json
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
cloud_worker = catalog.pop("worker", {})
loops = catalog.pop("loops", {})
if local != catalog:
    sys.exit("garden.toml から [worker] と [loops] だけを外せませんでした")
schedule = cloud_worker.get("schedule", {})
for key in ("max_parallel", "max_parallel_per_garden"):
    if schedule.get(key, 1) > 2:
        schedule[key] = 2  # Mac はメモリが少ないので、同時に実装するのは 2 件まで。
if schedule.get("mode", "off") != "off":
    # JSON の文字列、数、真偽値、文字列の配列は、そのまま TOML の値になる。
    values = [f"{key} = {json.dumps(value, ensure_ascii=False)}" for key, value in schedule.items()]
    text += "\n".join(
        ["", "[worker.state]", 'backend = "directory"', 'path = ".garden/mac-state"']
        + ["", "[worker.schedule]", *values, ""]
    )
    if tomllib.loads(text).get("worker", {}).get("schedule") != schedule:
        sys.exit("[worker.schedule] を Mac 用のカタログへ写せませんでした")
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

# ガーデンが必要とする共通ハーネスのスキルを、クラウドと同じくナーサリーが固定した版にそろえる。
# 足りないまま始めると、着手した Issue がすべて garden:needs-human で止まる。
# 手で入れたもの（.garden-*ref の印がないフォルダ）は、手元の変更を消さないように触らない。
for manifest in "$NURSERY"/harnesses/*.toml; do
  name="$(basename "$manifest" .toml)"
  dest="$HOME/.gemini/config/plugins/$name"
  if [ ! -e "$dest" ] || ls "$dest"/.garden-*ref >/dev/null 2>&1; then
    python3 "$NURSERY/garden.py" harness sync --name "$name" --adapter antigravity --apply >&2
  fi
done

# shellcheck disable=SC2086  # REPOS は ID を空白で並べたもの
exec python3 "$NURSERY/garden.py" --catalog "$CATALOG" worker --once $REPOS \
  --max-issues 10 --no-watch \
  --clean-clone-cache .garden/clones --json "$@"
