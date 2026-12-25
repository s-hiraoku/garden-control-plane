#!/bin/sh
# 前の名前。Mac の自動起動がまだこの名前を呼ぶ間だけ残す。
exec "$(dirname "$0")/mac_worker.sh" "$@"
