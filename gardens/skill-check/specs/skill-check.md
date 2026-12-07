---
spec_id: skill-check-core
version: 1
status: approved
title: SkillCheck 外部品質検証仕様
---

# SkillCheck 外部品質検証仕様

対象リポジトリ `s-hiraoku/skill-check` を無汚染（External モード）で継続検証するための承認済み仕様。

## Acceptance Criteria

- **AC-001**: 5 段階検証パイプライン（スキーマ・依存・セキュリティ・静的解析・品質スコア）と HTML レポート生成の自動テスト（`npm test`）がすべて通過すること。
- **AC-002**: TypeScript 型検査（`npx tsc --noEmit`）および ESLint（`npm run lint`）がエラーなく通過すること。
- **AC-003**: Next.js 本番ビルド（`npm run build`）が正常に完了すること。

## Invariants

- **INV-001**: 対象リポジトリ（`s-hiraoku/skill-check`）に `.garden/` 等の管理ファイルを追加せずに外部検証が完結すること。
