---
spec_id: tane-external-core
version: 1
status: approved
title: tane 外部継続検証仕様
owner: "@s-hiraoku"
---

# tane 外部継続検証仕様

対象リポジトリ `s-hiraoku/tane` をコントロールプレーン `hiraoku-hub` から External モードで継続検証するための仕様。

## Acceptance Criteria

- **AC-001**: 検査ツールが、遺伝子（`.feature`）に足りない項目、例のないルール、書き間違い、重なり、残っている `@未確認` を、行番号つきで見つけること。
- **AC-002**: 検査ツールのコマンドが、問題がなければ 0、下書きなら 1、読めなければ 2 を返すこと。
- **AC-003**: `見本/` にあるすべての遺伝子を、検査ツールが最後まで読めること。

## Invariants

- **INV-001**: 機械で判定できない「これだけで作れる」を、検査ツールが合格と言わないこと。
