#!/usr/bin/env sh
# クラウドワーカーの実行前に、npm を使う対象リポジトリの依存パッケージを取得しておく。
#
# 使い方: prepare_npm_worker.sh <repo ID> <使う Node の bin フォルダ> [リモート URL]
#
# PR の世話では、チェックがネットワークのないサンドボックスで動く。ここで npm のキャッシュを
# 作り、各ガーデンの run_*_check.sh がオフラインで復元できるようにする。
# main の依存が更新されると、先に作られた PR の依存とずれる。そのため、main に加えて
# ワーカーが作ったブランチ（garden/*）の依存も取得する。
# 取り出すのは package.json と package-lock.json だけで、インストールスクリプトは動かさない。
set -eu

repo="${1:?repo ID が必要です}"
node_bin="${2:?Node の bin フォルダが必要です}"
remote="${3:-https://github.com/s-hiraoku/$repo.git}"
cache="$HOME/.cache/garden/$repo-npm-cache"

PATH="$node_bin:$PATH"
export PATH

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

git init --quiet --bare "$work/git"
git -C "$work/git" fetch --quiet --depth 1 "$remote" \
  '+refs/heads/main:refs/heads/main' '+refs/heads/garden/*:refs/heads/garden/*'

fetch_deps() {
  lock="$(git -C "$work/git" rev-parse "$1:package-lock.json")" || return 1
  dir="$work/$lock"
  [ ! -d "$dir" ] || return 0
  mkdir "$dir"
  git -C "$work/git" show "$1:package.json" > "$dir/package.json" &&
    git -C "$work/git" show "$1:package-lock.json" > "$dir/package-lock.json" &&
    (cd "$dir" && npm ci --ignore-scripts --no-audit --no-fund --cache "$cache")
}

fetch_deps refs/heads/main
for ref in $(git -C "$work/git" for-each-ref --format='%(refname)' refs/heads/garden/); do
  fetch_deps "$ref" || echo "could not fetch dependencies of $ref; continuing" >&2
done
echo "prepared $cache (node $(node -v), npm $(npm -v))"
