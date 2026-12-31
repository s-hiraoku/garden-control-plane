#!/usr/bin/env sh
set -eu

mode="${1:-}"

# prepare_npm_worker.sh が取得した依存があれば、ネットワークを使わずに復元する。
# 依存を変える PR などで復元できないときは、通常の npm ci に任せる。
restore() {
  [ ! -d node_modules ] || return 0
  cache="$HOME/.cache/garden/tane-npm-cache"
  if [ -d "$cache" ]; then
    if npm ci --offline --no-audit --no-fund --cache "$cache"; then
      return 0
    fi
    echo "offline restore failed; falling back to the normal install" >&2
  fi
  npm ci --no-audit --no-fund
}

# 見本は下書きでもよい（終了コード 1）。読めないとき（2）と、ツールが異常終了したときは不合格にする。
samples() {
  count=0
  for sample in 見本/*; do
    [ -e "$sample" ] || continue
    count=$((count + 1))
    code=0
    output="$(node bin/tane.js "$sample" 2>&1)" || code=$?
    printf '%s\n' "$output"
    # 異常終了も 1 を返すので、最後の「結果:」まで出たことを確かめる。
    if [ "$code" -gt 1 ] || ! printf '%s\n' "$output" | grep -q '^結果: '; then
      echo "見本を読めない: $sample (exit $code)" >&2
      return 1
    fi
    if ! printf '%s\n' "$output" | grep -q '^4\. これだけで作れる: 機械ではわからない'; then
      echo "機械で判定できないことを、判定したように言っている: $sample" >&2
      return 1
    fi
  done
  if [ "$count" -eq 0 ]; then
    echo "見本がない" >&2
    return 1
  fi
}

case "$mode" in
  tests)
    restore || exit 75
    npm test
    ;;
  samples)
    restore || exit 75
    samples
    ;;
  *)
    echo "usage: run_tane_check.sh <tests|samples>" >&2
    exit 2
    ;;
esac
