#!/usr/bin/env sh
set -eu

mode="${1:-}"
if [ -z "$mode" ]; then
  echo "usage: run_shiftlog_check.sh <toolchain|workspace-verify|ui-smoke>" >&2
  exit 2
fi

if [ -n "${GARDEN_NODE26_BIN:-}" ] && [ -d "${GARDEN_NODE26_BIN}" ]; then
  PATH="$GARDEN_NODE26_BIN:$PATH"
elif ! node -v 2>/dev/null | grep -q '^v26\.'; then
  volta_n26="$(ls -1d "$HOME/.volta/tools/image/node"/26.* 2>/dev/null | sort | tail -n 1 || true)"
  if [ -n "$volta_n26" ] && [ -d "$volta_n26/bin" ]; then
    PATH="$volta_n26/bin:$PATH"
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

# 画面テスト（対象の Playwright）を動かし、結果を ui-smoke-result.json に残す。
# 終了コード: 0 = 合格, 1 = 画面の挙動が不一致, 75 = 環境不備（ブラウザがないなど）
ui_smoke() {
  log="${GARDEN_EVIDENCE_DIR:-.}/ui-smoke.log"
  if [ ! -d node_modules ]; then
    ui_smoke_result 75 node_modules_missing
  fi
  # 画面テストが入る前に作られたブランチは、main を取り込むまで判定できない。
  if [ ! -f apps/web/playwright.config.ts ]; then
    ui_smoke_result 75 ui_tests_missing
  fi
  code=0
  (cd apps/web && node node_modules/@playwright/test/cli.js test) > "$log" 2>&1 || code=$?
  cat "$log"
  if [ "$code" -eq 0 ]; then
    # すべて飛ばされたときも終了コードは 0 なので、合格した件数があることを確かめる。
    if grep -Eq '^ +[1-9][0-9]* passed' "$log"; then
      ui_smoke_result 0 passed
    fi
    ui_smoke_result 75 no_tests_ran
  elif grep -q "distribution 'chrome' is not found" "$log"; then
    ui_smoke_result 75 browser_unavailable
  elif grep -q 'is already used, make sure that nothing is running' "$log"; then
    ui_smoke_result 75 port_in_use
  elif grep -q 'Timed out waiting .* from config.webServer' "$log"; then
    ui_smoke_result 75 server_start_timeout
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
  workspace-verify)
    node .garden/harness/verify-workspace.mjs
    ;;
  ui-smoke)
    ui_smoke
    ;;
  *)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
