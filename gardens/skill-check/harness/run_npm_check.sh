#!/usr/bin/env sh
set -eu

mode="${1:-}"
if [ -z "$mode" ]; then
  echo "usage: run_npm_check.sh <zero-pollution|test|typecheck-and-lint|build>" >&2
  exit 2
fi

if [ "$mode" = "zero-pollution" ]; then
  if [ -e ".garden" ]; then
    echo "error: .garden directory must not exist in External target repository" >&2
    exit 1
  fi
  echo "zero-pollution verified: target repository has no .garden/"
  exit 0
fi

if [ ! -d "node_modules" ]; then
  npm ci --no-audit --no-fund
fi

case "$mode" in
  test)
    npm test
    ;;
  typecheck-and-lint)
    npx next typegen
    npx tsc --noEmit
    npm run lint
    ;;
  build)
    npm run build
    ;;
  *)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
