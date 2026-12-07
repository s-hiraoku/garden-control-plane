# Garden Control Plane (`hiraoku-hub`)

`s-hiraoku/hiraoku-software-garden` (`v0.4.1`) の外部コントロールプレーンリポジトリです。対象リポジトリに `.garden/` やワークフローを追加せず（External モード）、承認済み仕様・検証ハーネス・実行履歴を一元管理します。

## 構成

- `garden.toml`: 対象リポジトリのカタログ（`[hub].id = "hiraoku-hub"`）
- `gardens/<repo-id>/`: 各対象リポジトリの `garden.toml`・`specs/`・`harness/`・`interventions/`
- `.github/workflows/hub-watch.yml`: 定期および手動の External 一括検証ワークフロー

## 手元での実行例

```sh
# 状態サマリ
garden --catalog garden.toml status --no-self --skip-network --json

# 対象リポジトリのクリーン隔離クローン同期＋検証
garden --catalog garden.toml hub watch --flow verify --json
```
