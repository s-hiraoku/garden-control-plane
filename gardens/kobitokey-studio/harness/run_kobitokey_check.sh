#!/usr/bin/env sh
set -eu

mode="${1:-}"
if [ -z "$mode" ]; then
  echo "usage: run_kobitokey_check.sh <toolchain|frontend-verify|ui-smoke>" >&2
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

# 画面テスト（対象の Playwright スモーク）を動かし、結果を ui-smoke-result.json に残す。
# 終了コード: 0 = 合格, 1 = 画面の挙動が不一致, 75 = 環境不備（ブラウザがない、ポートが使用中など）
ui_smoke() {
  evidence="${GARDEN_EVIDENCE_DIR:-.}"
  log="$evidence/ui-smoke.log"
  if [ ! -d node_modules ]; then
    ui_smoke_result 75 node_modules_missing
  fi
  # スモークは 1420 番で動いているサーバーがあれば、それを使う。別のコードを検査しないように先に確かめる。
  if node -e 'require("net").connect(1420, "127.0.0.1").on("connect", () => process.exit(0)).on("error", () => process.exit(1))'; then
    ui_smoke_result 75 port_1420_in_use
  fi
  code=0
  node scripts/check-browser-firmware-ui-smoke.mjs > "$log" 2>&1 || code=$?
  cat "$log"
  if [ "$code" -eq 0 ]; then
    ui_smoke_result 0 passed
  elif grep -q 'Unable to launch a Playwright-compatible browser' "$log"; then
    ui_smoke_result 75 browser_unavailable
  fi
  ui_smoke_result 1 ui_smoke_failed
}

ui_smoke_result() {
  passed=false
  [ "$1" -ne 0 ] || passed=true
  printf '{"passed": %s, "reason": "%s"}\n' "$passed" "$2" > "${GARDEN_EVIDENCE_DIR:-.}/ui-smoke-result.json"
  echo "ui smoke: $2"
  exit "$1"
}

case "$mode" in
  toolchain)
    restore_offline
    node .garden/harness/check-toolchain.mjs
    ;;
  frontend-verify)
    node .garden/harness/verify-frontend.mjs
    ;;
  ui-smoke)
    ui_smoke
    ;;
  *)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
