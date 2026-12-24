---
spec_id: kokokamo-external-core
version: 1
status: approved
title: ここかも (kokokamo) 外部継続検証仕様
owner: "@s-hiraoku"
---

# ここかも (kokokamo) 外部継続検証仕様

対象リポジトリ `s-hiraoku/kokokamo` をコントロールプレーン `hiraoku-hub` から External モードで継続検証するための承認済み仕様（技術選定前の最小構成）。

## Acceptance Criteria

- **AC-001**: 必須ドキュメント（`README.md` および `docs/DESIGN.md`）が存在し、空でないこと。

## Invariants

- **INV-001**: 対象リポジトリ（`s-hiraoku/kokokamo`）に `.garden/` を追加せず、標準環境のみで外部検証が完結すること。
