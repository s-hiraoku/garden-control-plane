#!/bin/sh
# Mac のワーカーを1回動かす。
#
# 受け持つガーデンとエージェントは garden.toml の [worker.runners.mac] で決める。
# Issue のラベルはクラウドと同じ garden:ready で、クラウドは Mac のガーデンの Issue に着手しない。
# PR を作ったら終わり、CI とレビューへの対応はクラウドが引き継ぐ（garden.toml の care_pr_authors）。
# 引数はそのまま `garden worker` に渡る（例: --dry-run）。
set -eu
cd "$(dirname "$0")/.."

NURSERY=.garden/nursery-cli
REPO_URL=https://github.com/s-hiraoku/hiraoku-software-garden.git
REF="$(python3 -c 'import tomllib; print(tomllib.load(open("garden.toml", "rb"))["hub"]["nursery_ref"])')"

[ -d "$NURSERY/.git" ] || git clone --quiet "$REPO_URL" "$NURSERY"
if [ "$(git -C "$NURSERY" describe --tags --exact-match 2>/dev/null || true)" != "$REF" ]; then
  git -C "$NURSERY" fetch --quiet "$REPO_URL" "refs/tags/$REF:refs/tags/$REF"
  git -C "$NURSERY" checkout --quiet "$REF"
fi

exec python3 "$NURSERY/garden.py" --catalog garden.toml worker --once \
  --runner-id mac --max-issues 1 --clean-clone-cache .garden/clones --json "$@"
