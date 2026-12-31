# Garden Control Plane (`hiraoku-hub`)

`s-hiraoku/hiraoku-software-garden` (`v0.6.0`) の外部コントロールプレーンリポジトリです。7 リポジトリの承認済み仕様・検証ハーネス・実行履歴を一元管理し、External モードで継続検証および Issue 起点の `propose_pr` 自律育成を行います。

## 登録リポジトリ（7 件・すべて `propose_pr` 対応）

| repo | 対象 | 許可パス (`allowed_paths`) | 既定エージェント |
| --- | --- | --- | --- |
| `hiraoku-agent-base` | `s-hiraoku/hiraoku-agent-base` | `src/**`, `test/**`, `docs/**`, `.claude/skills/verify-hab/features/**`, `verification/design/contract.json` | `claude` (`antigravity` / `codex` 併設) |
| `hirastack` | `s-hiraoku/hirastack` | `hirastack/**`, `tests/**` | `claude` (`antigravity` / `codex` 併設) |
| `kobitokey-studio` | `s-hiraoku/kobitokey-studio` | `src/**` | `claude` (`antigravity` / `codex` 併設) |
| `shift-log` | `s-hiraoku/shift-log` | `apps/**`, `packages/**`, `services/**` | `claude` (`antigravity` / `codex` 併設) |
| `hiraoku-software-garden` | `s-hiraoku/hiraoku-software-garden` | `src/**`, `tests/**`, `docs/**`, `templates/**` | `claude` (`antigravity` / `codex` 併設) |
| `kokokamo` | `s-hiraoku/kokokamo` | `Package.swift`, `.gitignore`, `src/**`, `tests/**`, `docs/**` | `antigravity` (`claude` / `codex` 併設) |
| `tane` | `s-hiraoku/tane` | `bin/**`, `test/**`, `見本/**`, `README.md`, `.claude/skills/**` | `claude` (`antigravity` / `codex` 併設) |

- 毎時の `hub-watch.yml` は `verify`（常に `observe_only`）のみを実行するため、Issue に `garden:ready` を付けてワーカーを起動しない限りコード変更や PR 作成は起きません。

## ナーサリーと実行環境の更新

`garden.toml` の `[hub].nursery_ref` と `.github/workflows/hub-watch.yml` の Nursery CLI の `ref` を同時に更新します。各 Node.js チェックは、使用する版に対応する変数だけを `env_allow` で受け取ります。

設定やハーネスを変更する PR では、対象のコードを実行せずに全定義を読み、実際のチェック起動処理とラッパーを通して Node.js と npm の版を記録します。定期実行と手動実行では引き続き実対象を検証します。クラウドワーカーを追加する PR では、ワークフローの Nursery CLI の版をカタログにそろえ、対象が宣言した Node.js の版を準備して `GARDEN_NODE*_BIN` を設定します。

`hiraoku-agent-base` は Node.js と npm の版の完全一致を求めるため、両ワークフローは対象の `main` の `.node-version` と `package.json` から版を読みます。このリポジトリに版を書き写す必要はありません。

`worker.yml` は、着手する Issue を決める `plan`、ガーデンごとに並列で処理する `lane`、結果を記録する `finish` の三つのジョブで動きます。`lane` は、対象を扱う前に依存を取得します。`shift-log` は `gardens/shift-log/harness/prepare_worker.sh`（固定版の pnpm を含む）、`hiraoku-agent-base`、`kobitokey-studio`、`tane` は `scripts/prepare_npm_worker.sh` を使います。PR の世話のチェックはネットワークのないサンドボックスで動くため、取得済みの依存から復元します。

PR の世話（`pr-care`、15 分ごと）と Issue の実装（`implement`、30 分ごと）は、`garden.toml` の `[loops]` に分けて書いた別々の運用ループです。実装が動いている間も PR の世話は待ちません。主に動かすのは対象リポジトリからの起床通知で、定期起動は届かなかった分を拾う保険です。間隔を変えるときは `garden.toml` を直し、`garden loop register <名前> --scheduler github_actions --apply` で `worker.yml` に反映します。登録と直近の実行は `garden loop check` で確かめます。

`kobitokey-studio`、`hiraoku-agent-base`、`shift-log` の `ui_smoke` は、対象が持つ Playwright の画面テストを必須チェックとして動かします。ブラウザは実行環境に入っている Chrome を使います。ブラウザがないとき、使うポートがふさがっているとき、画面テストが入る前のブランチのときは、不合格ではなく `INCONCLUSIVE` になります。

クラウドワーカーの対象は、リポジトリ変数 `GARDEN_WORKER_REPOS`（空白区切りの repo ID）で絞れます。変数がなければ、カタログに登録した全リポジトリが対象です。

### クラウドワーカーのエージェントを入れ替える

定義と認証が済んでいるエージェントは、リポジトリ変数だけで切り替えられます。変数がなければ、`garden.toml` の `[worker].default_agent` で動きます。

| 変数 | 内容 |
| --- | --- |
| `GARDEN_WORKER_AGENT` | 主に使うエージェント（例: `claude`） |
| `GARDEN_WORKER_FALLBACK_AGENTS` | 利用上限や認証エラーのときに切り替える順番（例: `codex`、空白区切り） |
| `GARDEN_AGENT_NPM_PACKAGES` | ランナーに入れる CLI の npm パッケージ（空白区切り） |
| `GARDEN_PSTACK_ADAPTER` | pstack のスキルを入れるエージェント（空白区切り） |

一回だけ試すときは、Actions → Garden Cloud Worker → Run workflow の `agent` に名前を入れます。

新しいエージェントを足すときは、各ガーデンの `garden.toml` に `[agents.<名前>]` を書き、`worker.yml` の `env` に認証のシークレットを渡す行を足します。従量課金の API キーには対応しません。登録しても、エージェントには渡りません。

### 出来事を Muse と dots に知らせる

PR がマージできる状態になったとき（`pr_ready`）、人の判断が要るとき（`needs_human`）、運用ループが止まったとき（`loop_stale`）に、`finish` ジョブがメールを送ります。宛先は `garden.toml` の `[hooks.<名前>]` に、秘密の名前で書いています。知らせを受けて何をするかは、エージェントの側で決めます。

次の四つを Settings → Secrets and variables → Actions に登録します。登録するまでは何も送らず、出来事があった実行の要約に注意が出るだけで、ワーカーの結果は変わりません。

| Secret | 内容 |
| --- | --- |
| `GARDEN_HOOK_MUSE_TO` | Muse Mail のアドレス |
| `GARDEN_HOOK_DOTS_TO` | Dotmail のアドレス |
| `GARDEN_HOOK_MAIL_FROM` | 送信元のアドレス。この通知だけに使うメールアカウントを用意する |
| `GARDEN_HOOK_MAIL_SMTP` | `smtps://<利用者名>:<パスワード>@<ホスト>:465`。利用者名とパスワードの記号は置き換えて書く（`@` は `%40`、`#` は `%23`、`/` は `%2F`、`?` は `%3F`、`:` は `%3A`、`%` は `%25`） |

登録したら、テスト送信で確かめます。ワーカーは動かず、`ping` だけが届きます。`loop` に実在しない名前（ここでは `ping`）を入れるのは、実行中のワーカーの終了を待たないためです。

```sh
gh workflow run worker.yml --repo s-hiraoku/garden-control-plane -f hook_test=muse -f loop=ping
gh workflow run worker.yml --repo s-hiraoku/garden-control-plane -f hook_test=dots -f loop=ping
```

`accepted` は、メールサーバーが受け付けたことだけを示します。エージェントが起きたかは、エージェントの側で確かめてください。

## 1. Commit Status 書き戻しの有効化

リポジトリ変数 `GARDEN_POST_COMMIT_STATUS=true` を設定済みです。対象リポジトリへ Commit Status（`garden/hiraoku-hub/verify`）を書き戻すには、`Commit statuses: Read and write` + `Contents: Read` 権限を持つ Fine-grained PAT を `GARDEN_TARGET_TOKEN` シークレットへ登録してください：

```sh
gh secret set GARDEN_TARGET_TOKEN --repo s-hiraoku/garden-control-plane
```

## 2. Issue 起点の自律育成（`garden work` / `garden worker`）

対象リポジトリで Issue を作成し **`garden:ready`** ラベルを付けたうえで、手元から実行します：

```sh
# 状態サマリ（全 7 リポジトリ）
garden --catalog garden.toml status --no-self --skip-network --json

# 対象リポジトリの garden:ready Issue をドライラン確認
garden --catalog garden.toml worker --clean-clone-cache .garden/clones --dry-run --once --json

# 1 巡だけ garden:ready Issue を自動実装 → PR 提案（propose_pr）
garden --catalog garden.toml worker --clean-clone-cache .garden/clones --once --flow implement --json

# 特定 Issue を直接実行する場合
garden --catalog garden.toml work --repo hiraoku-agent-base --issue <番号> --flow implement
```

## 3. Mac のワーカー

クラウドでは契約の枠で動かせないエージェントや、macOS でしか確かめられない仕事は、ログイン済みの Mac で動かします。

| 決めること | 書く場所 |
| --- | --- |
| クラウドが実装するガーデン | `garden.toml` の `[loops.implement].repos` |
| Mac が実装するガーデン | 上に書かなかったガーデン（今は kokokamo だけ） |
| クラウドが使うエージェント | `garden.toml` の `[worker].default_agent` |
| Mac が使うエージェント | 各ガーデンの `garden.toml` の `[workflow].default_agent` |

Issue に付けるラベルは、どこで実装する場合も `garden:ready` です。一つのガーデンを両方が受け持つことはないので、同じ Issue を取り合いません。エージェントや担当を替えるときも、設定だけを変え、Issue のラベルは変えません。ガーデンを足したら、クラウドで実装するものは `repos` にも足します。

```sh
# 候補の確認だけ（書き込みなし）
scripts/mac_worker.sh --dry-run

# Mac が受け持つガーデンの garden:ready の Issue を実装して PR を出す
scripts/mac_worker.sh
```

`garden:ready` は、まとめて付けてかまいません。順番はクラウドと同じ実行計画（`garden.toml` の `[worker.schedule]`）が決めます。各ガーデンのエージェントが、Issue ごとに前提の Issue と変えるファイルを見積もり、次のものを待たせます。

- 前提の Issue（GitHub の「Blocked by」と、エージェントが本文から読み取ったもの）が完了していない Issue
- まだマージされていないワーカーの PR と、同じファイルを変える Issue

変えるファイルが重ならない Issue は、Mac でも2件まで同時に実装します。

候補の Issue が1件だけで、ワーカーの PR も開いていないときは、見積もりを省きます。このとき、本文だけに書いた前提は読み取られません。必ず守りたい前提は、GitHub の「Blocked by」に登録してください。

待っている Issue は、PR がマージされると次の起動で選び直されます。計画と見積もりは、Mac の `.garden/mac-state/` に残ります。

Mac のワーカーは PR を作ったところで終わります。CI の失敗やレビュー指摘への対応は、クラウドワーカーが引き継ぎ、`garden:pr-ready` が付くまで進めます（`garden.toml` の `care_pr_authors`）。引き継ぐのはワーカーが作った PR だけで、手で作った PR には触りません。
