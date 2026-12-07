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

case "$mode" in
  toolchain)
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
