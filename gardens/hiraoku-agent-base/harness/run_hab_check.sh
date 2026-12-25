#!/usr/bin/env sh
set -eu

mode="${1:-}"
if [ -z "$mode" ]; then
  echo "usage: run_hab_check.sh <toolchain|relay-e2e|typecheck-and-test|design-contract|ui-smoke>" >&2
  exit 2
fi

# Resolve Node & npm versions matching .node-version / packageManager (Actions or local Volta)
if [ -n "${GARDEN_NODE26_BIN:-}" ] && [ -d "${GARDEN_NODE26_BIN}" ]; then
  PATH="$GARDEN_NODE26_BIN:$PATH"
else
  if [ -f ".node-version" ]; then
    req_node="$(tr -d '[:space:]' < .node-version)"
    volta_node="$HOME/.volta/tools/image/node/$req_node/bin"
    if [ -d "$volta_node" ]; then
      PATH="$volta_node:$PATH"
    fi
  fi
  if [ -f "package.json" ]; then
    req_npm="$(python3 -c 'import json; pm=json.load(open("package.json")).get("packageManager",""); print(pm.split("@",1)[1] if pm.startswith("npm@") else "")' 2>/dev/null || true)"
    if [ -n "$req_npm" ] && [ -d "$HOME/.volta/tools/image/npm/$req_npm/bin" ]; then
      PATH="$HOME/.volta/tools/image/npm/$req_npm/bin:$PATH"
    fi
  fi
fi
export PATH

# prepare_npm_worker.sh が取得した依存があれば、ネットワークを使わずに復元する。
# 依存を変える PR などで復元できないときは、通常の npm ci に任せる。
restore_offline() {
  cache="$HOME/.cache/garden/hiraoku-agent-base-npm-cache"
  if [ -d node_modules ] || [ ! -d "$cache" ]; then
    return 0
  fi
  if ! npm ci --offline --no-audit --no-fund --cache "$cache"; then
    echo "offline restore failed; falling back to the normal install" >&2
    rm -rf node_modules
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
  if [ ! -f test/e2e/playwright.config.js ]; then
    ui_smoke_result 75 ui_tests_missing
  fi
  code=0
  node node_modules/@playwright/test/cli.js test --config test/e2e/playwright.config.js > "$log" 2>&1 || code=$?
  cat "$log"
  if [ "$code" -eq 0 ]; then
    # すべて飛ばされたときも終了コードは 0 なので、合格した件数があることを確かめる。
    if grep -Eq '^ +[1-9][0-9]* passed' "$log"; then
      ui_smoke_result 0 passed
    fi
    ui_smoke_result 75 no_tests_ran
  elif grep -q "distribution 'chrome' is not found" "$log"; then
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
  relay-e2e)
    [ -d "node_modules" ] || npm ci --no-audit --no-fund
    node .garden/harness/verify-relay.mjs
    ;;
  typecheck-and-test)
    [ -d "node_modules" ] || npm ci --no-audit --no-fund
    npm run typecheck
    npm run test:hab-mvp
    npm run test:hab-integration
    npm run test:communication-boundary
    ;;
  design-contract)
    python3 "$GARDEN_DIR/harness/check_contract_scope.py"
    # design:sync が入る前に作られたブランチでは、対象リポジトリの CI だけが確かめる。
    if [ -f scripts/design-sync.ts ]; then
      [ -d "node_modules" ] || npm ci --no-audit --no-fund
      npm run design:sync -- --check
    fi
    ;;
  ui-smoke)
    ui_smoke
    ;;
  *)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
