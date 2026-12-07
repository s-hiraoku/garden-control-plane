#!/usr/bin/env sh
set -eu

mode="${1:-}"
if [ -z "$mode" ]; then
  echo "usage: run_nursery_check.sh <unit-tests|formal-verify|template-gate>" >&2
  exit 2
fi

case "$mode" in
  unit-tests)
    empty_home="$(mktemp -d)"
    trap 'rm -rf "$empty_home"' EXIT
    HOME="$empty_home" PYTHONPATH=src python3 -m unittest discover -s tests -q
    HOME="$empty_home" python3 -m unittest test_garden.py -q
    ;;
  formal-verify)
    python3 .agents/skills/formal-verify-garden-engine/scripts/verify_invariants.py
    ;;
  template-gate)
    empty_home="$(mktemp -d)"
    trap 'rm -rf "$empty_home"' EXIT
    out_file="${GARDEN_EVIDENCE_DIR:-.}/template-gate.json"
    HOME="$empty_home" python3 garden.py template-gate --all --output "$out_file"
    ;;
  *)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
