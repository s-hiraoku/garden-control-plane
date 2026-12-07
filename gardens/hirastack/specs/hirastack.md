---
spec_id: hirastack-external-core
version: 1
status: approved
title: hirastack 外部継続検証仕様
owner: "@s-hiraoku"
---

# hirastack 外部継続検証仕様

対象リポジトリ `s-hiraoku/hirastack` を無汚染（External モード）で継続検証するための承認済み仕様。

## Acceptance Criteria

- **AC-001**: `python3 -m hirastack audit --target . --spec projects/hirastack/contract.json` が終了コード 0 でコントラクト監査に合格すること。
- **AC-002**: `python3 -m hirastack run --target . --spec projects/hirastack/contract.json --execute` が終了コード 0 で自己検証と全リグレッションテストに合格し、証拠レポート（`hirastack-proof/report.json`）を残すこと。

## Invariants

- **INV-001**: 対象リポジトリ（`s-hiraoku/hirastack`）に `.garden/` を追加せず、標準ライブラリのみで外部検証が完結すること。
