#!/usr/bin/env sh
set -eu

mode="${1:-}"
if [ -z "$mode" ]; then
  echo "usage: run_kokokamo_check.sh <zero-pollution|docs-check>" >&2
  exit 2
fi

case "$mode" in
  zero-pollution)
    if [ -e ".garden" ]; then
      echo "error: .garden directory must not exist in External target repository" >&2
      exit 1
    fi
    echo "zero-pollution verified: kokokamo has no .garden/"
    ;;
  docs-check)
    for required in README.md docs/DESIGN.md; do
      if [ ! -s "$required" ]; then
        echo "error: required document is missing or empty: $required" >&2
        exit 1
      fi
    done
    echo "docs-check verified: README.md and docs/DESIGN.md are present and non-empty"
    ;;
  *)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
