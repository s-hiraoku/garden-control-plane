# Garden Control Plane (`hiraoku-hub`)

`s-hiraoku/hiraoku-software-garden` (`v0.4.1`) の外部コントロールプレーンリポジトリです。複数リポジトリの承認済み仕様・検証ハーネス・実行履歴を一元管理し、対象リポジトリを汚さずに External モードで継続検証します。

## 登録リポジトリ（5 件）

- `hiraoku-agent-base` (`s-hiraoku/hiraoku-agent-base` — Node 26.14.0 / npm 12.2.3)
- `hirastack` (`s-hiraoku/hirastack` — Python 3.11+・`.garden/` 無汚染)
- `kobitokey-studio` (`s-hiraoku/kobitokey-studio` — Node 24 / Vite / Vitest)
- `shift-log` (`s-hiraoku/shift-log` — Node 24 / pnpm モノレポ)
- `hiraoku-software-garden` (`s-hiraoku/hiraoku-software-garden` — Python 3.11+・リリース固定版によるナーサリー本体の外部独立検証)

## 手元での実行例

```sh
# 5 リポジトリ横断の状態サマリ
garden --catalog garden.toml status --no-self --skip-network --json

# 全対象リポジトリのクリーン隔離クローン同期＋検証
garden --catalog garden.toml hub watch --flow verify --json
```
