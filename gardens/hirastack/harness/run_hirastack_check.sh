#!/usr/bin/env sh
set -eu

mode="${1:-}"
if [ -z "$mode" ]; then
  echo "usage: run_hirastack_check.sh <zero-pollution|audit|self-proof>" >&2
  exit 2
fi

case "$mode" in
  zero-pollution)
    if [ -e ".garden" ]; then
      echo "error: .garden directory must not exist in External target repository" >&2
      exit 1
    fi
    echo "zero-pollution verified: hirastack has no .garden/"
    ;;
  audit)
    python3 -m hirastack audit --target "$PWD" --spec projects/hirastack/contract.json
    ;;
  self-proof)
    out_dir="${GARDEN_EVIDENCE_DIR:-.}/hirastack-proof"
    rm -rf "$out_dir"
    python3 -m hirastack run --target "$PWD" --spec projects/hirastack/contract.json --out "$out_dir" --execute
    ;;
  *)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
