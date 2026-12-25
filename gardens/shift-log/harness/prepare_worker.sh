#!/usr/bin/env sh
# クラウドワーカーの実行前に、ShiftLog が固定する pnpm と依存パッケージを用意する。
#
# PR の世話では、チェックがネットワークのないサンドボックスで動く。ここで pnpm と
# 依存を取得しておき、run_shiftlog_check.sh がオフラインで復元できるようにする。
# エージェントも同じ pnpm でテストを実行する。
# パッケージのインストールスクリプトは動かさない（pnpm fetch は取得だけを行う）。
set -eu

remote="${1:-https://github.com/s-hiraoku/shift-log.git}"
store="$HOME/.cache/garden/shift-log-pnpm-store"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

git clone --quiet --depth 1 "$remote" "$work/repo"
cd "$work/repo"

version="$(node -p "(require('./package.json').packageManager.match(/^pnpm@([0-9][0-9A-Za-z.-]*)/) || [])[1] || ''")"
if [ -z "$version" ]; then
  echo "package.json の packageManager に pnpm の版がありません" >&2
  exit 1
fi

npm install --global --no-fund --no-audit --allow-scripts=pnpm "pnpm@$version"
mkdir -p "$store"
pnpm fetch --ignore-scripts --store-dir "$store"
echo "prepared pnpm $version and $store"
