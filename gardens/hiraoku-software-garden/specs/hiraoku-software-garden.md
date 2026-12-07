---
spec_id: nursery-external-core
version: 1
status: approved
title: Software Garden ナーサリー外部独立検証仕様
owner: "@s-hiraoku"
---

# Software Garden ナーサリー外部独立検証仕様

リリース済み固定版のナーサリー CLI から、`s-hiraoku/hiraoku-software-garden` の `main` を外部独立検証するための承認済み仕様。

## Acceptance Criteria

- **AC-001**: 隔離 `HOME` 環境で全ユニットテスト（`tests/` および `test_garden.py`）が失敗なく通過すること。
- **AC-002**: 全 4 テンプレート（`cli` / `http-api` / `library` / `web-frontend`）の新規初期化・アップグレード回帰（`garden template-gate --all`）がすべて合格し、`template-gate.json` 証拠を残すこと。

## Invariants

- **INV-001**: 有界全探索形式検証（`verify_invariants.py`）が監視対象モジュールの指紋一致と全安全不変条件の反例 0 を証明し、`formal.json` 証拠を残すこと。
