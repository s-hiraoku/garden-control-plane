#!/usr/bin/env sh
set -eu

mode="${1:-}"
if [ -z "$mode" ]; then
  echo "usage: run_shiftlog_check.sh <toolchain|workspace-verify>" >&2
  exit 2
fi

if [ -n "${GARDEN_NODE24_BIN:-}" ] && [ -d "${GARDEN_NODE24_BIN}" ]; then
  PATH="$GARDEN_NODE24_BIN:$PATH"
elif ! node -v 2>/dev/null | grep -q '^v24\.'; then
  volta_n24="$(ls -1d "$HOME/.volta/tools/image/node"/24.* 2>/dev/null | sort | tail -n 1 || true)"
  if [ -n "$volta_n24" ] && [ -d "$volta_n24/bin" ]; then
    PATH="$volta_n24/bin:$PATH"
  fi
fi
export PATH

# prepare_worker.sh が取得した依存があれば、ネットワークを使わずに復元する。
# PR の世話のサンドボックスでは保存先も /tmp も読み取り専用なので、保存先は --frozen-store で読むだけにし、
# pnpm が /tmp に作るロックは XDG_RUNTIME_DIR で書き込める一時フォルダへ移す。
# 依存を変える PR などで復元できないときは、check-toolchain.mjs の通常の復元に任せる。
restore_offline() {
  store="$HOME/.cache/garden/shift-log-pnpm-store"
  if [ -d node_modules ] || [ ! -d "$store" ] || ! command -v pnpm >/dev/null 2>&1; then
    return 0
  fi
  if ! XDG_RUNTIME_DIR="$(mktemp -d)" pnpm install --frozen-lockfile --offline --frozen-store --store-dir "$store"; then
    echo "offline restore failed; falling back to the normal install" >&2
    rm -rf node_modules apps/*/node_modules packages/*/node_modules services/*/node_modules
  fi
}

case "$mode" in
  toolchain)
    restore_offline
    node .garden/harness/check-toolchain.mjs
    ;;
  workspace-verify)
    node .garden/harness/verify-workspace.mjs
    ;;
  *)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
