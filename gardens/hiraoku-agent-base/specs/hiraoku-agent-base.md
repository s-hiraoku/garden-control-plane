---
spec_id: hab-external-core
version: 3
status: approved
title: HAB 外部継続検証仕様
owner: "@s-hiraoku"
---

# HAB 外部継続検証仕様

対象リポジトリ `s-hiraoku/hiraoku-agent-base` をコントロールプレーン `hiraoku-hub` から External モードで継続検証するための承認済み仕様。

## Acceptance Criteria

- **AC-001**: `.node-version` と `package.json` のツールチェーン要件を満たし、`npm ci` および `npm run check:toolchain` が成功すること。
- **AC-002**: HAB ローカル MVP シミュレーション（`node scripts/hab-mvp-demo.mjs --simulate`）が終了コード 0 で 13 段階すべて `passed`・配送 4 件すべて ACK・クリーンアップ完了を返すこと。
- **AC-003**: TypeScript 型検査（`npm run typecheck`）および HAB コア自動テスト（`test:hab-mvp`・`test:hab-integration`・`test:communication-boundary`）がすべて通過すること。
- **AC-004**: 文書と設計の検証契約（`verification/design/contract.json`）の記録が一致し、契約の変更が、文書の記録と引用の行番号に限られること。
- **AC-005**: 実ブラウザで管理ダッシュボードを操作する Playwright の画面テスト（`test/e2e/`）が成功すること。

## Invariants

- **INV-001**: 外部検証は `production_connected == false` で完結し、実運用の認証情報や実メッセージに接続しないこと。
