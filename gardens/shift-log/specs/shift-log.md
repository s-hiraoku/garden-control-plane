---
spec_id: shift-log-external-core
version: 3
status: approved
title: ShiftLog 外部継続検証仕様
owner: "@s-hiraoku"
---

# ShiftLog 外部継続検証仕様

対象リポジトリ `s-hiraoku/shift-log` をコントロールプレーン `hiraoku-hub` から External モードで継続検証するための承認済み仕様。

## Acceptance Criteria

- **AC-001**: `.nvmrc`（Node 26 系）および固定 `pnpm` で依存復元と `@shift-log/schema` ビルド（`.garden/harness/check-toolchain.mjs`）が成功すること。
- **AC-002**: 全ワークスペースの自動テストおよび型検査を統合検証する `.garden/harness/verify-workspace.mjs` が成功すること。
- **AC-003**: 実ブラウザで Web の画面を操作する Playwright の画面テスト（`apps/web/e2e/`）が成功すること。

## Invariants

- **INV-001**: 外部検証はローカル完結で実行され、本番の API 認証情報や実ユーザーデータに接続しないこと。
