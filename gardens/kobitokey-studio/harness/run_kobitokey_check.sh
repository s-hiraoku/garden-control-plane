#!/usr/bin/env sh
set -eu

mode="${1:-}"
if [ -z "$mode" ]; then
  echo "usage: run_kobitokey_check.sh <toolchain|frontend-verify>" >&2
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

# prepare_npm_worker.sh が取得した依存があれば、ネットワークを使わずに復元する。
# 依存を変える PR などで復元できないときは、通常の npm ci に任せる。
restore_offline() {
  cache="$HOME/.cache/garden/kobitokey-studio-npm-cache"
  if [ -d node_modules ] || [ ! -d "$cache" ]; then
    return 0
  fi
  if ! npm ci --offline --no-audit --no-fund --cache "$cache"; then
    echo "offline restore failed; falling back to the normal install" >&2
    rm -rf node_modules
  fi
}

case "$mode" in
  toolchain)
    restore_offline
    node .garden/harness/check-toolchain.mjs
    ;;
  frontend-verify)
    node .garden/harness/verify-frontend.mjs
    ;;
  *)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
