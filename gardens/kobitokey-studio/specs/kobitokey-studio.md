---
spec_id: kobitokey-studio-external-core
version: 2
status: approved
title: KobitoKey Studio 外部継続検証仕様
owner: "@s-hiraoku"
---

# KobitoKey Studio 外部継続検証仕様

対象リポジトリ `s-hiraoku/kobitokey-studio` をコントロールプレーン `hiraoku-hub` から External モードで継続検証するための承認済み仕様。

## Acceptance Criteria

- **AC-001**: `.node-version`（Node 24 系）で依存復元・ツールチェーン検査（`.garden/harness/check-toolchain.mjs`）が成功すること。
- **AC-002**: 静的解析（ESLint）・ユニットテスト（Vitest）・本番ビルド（`tsc && vite build`）を統合検証する `.garden/harness/verify-frontend.mjs` が成功すること。
- **AC-003**: 実ブラウザで主要な画面を操作する Playwright の画面テスト（`scripts/check-browser-firmware-ui-smoke.mjs`）が成功すること。

## Invariants

- **INV-001**: 外部検証はオフライン・非破壊で完結し、本番環境デプロイや外部 OAuth 接続を行わないこと。
