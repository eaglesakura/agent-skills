# eaglesakura/agent-skills

このリポジトリで SKILL / APM パッケージを開発するときの注意と、よく使うコマンドをまとめる。

## レイアウト

* 配布単位は `packages/<name>/`。各ディレクトリに `apm.yml` と `.apm/skills/`（必要なら prompts / assets）がある
* ルートの `apm.yml` はこのリポジトリ自身の開発用で、現状は `agent-creator` / `agentic-workspace` / `cursor-extensions` だけを path 依存している
* 全パッケージを入れる確認はルート `apm.yml` を書き換えず、`mise run packages:install` を使う
* `apm install` の生成物（`apm_modules/`、`.agents/`、`apm.lock.yaml`、`.cursor/` 配下の展開スキル）はコミットしない
* Cloud Agent 環境定義の `.cursor/environment.json` と `.cursor/Dockerfile` だけは追跡する

## ツールと task

ツールと task の正本はルートの `.mise.toml`。

```bash
mise trust
mise install
mise run tools:check
mise run apm:install
mise run packages:install
mise run lint:markdown
```

* `apm` は `0.40.1` に固定する
* `node` は Active LTS の `26.15.1`。`npx` はこの Node に同梱される。Ubuntu 26.04 では Node 26 の実行に `libatomic1` が必要なので、これは `apt` で入れる
* `python` は bugfix 期間中の `3.14.11`。SKILL は `python3` を呼ぶので、同じ mise 環境の `python3` を使う
* Markdown 検査用に `markdownlint-cli2` `0.25.0` を入れる
* Flutter / Dart / Go など、SKILL が説明する対象リポジトリのツールはこの環境には入れない
* `packages/` の Python スクリプトにバージョン制約ファイルは無い。標準ライブラリと `from __future__ import annotations` だけを使う

## npx / python スクリプト実行

Agent は Node 系を `npx`、Python 系を `python` / `python3` で実行する。

* 実行前に `mise run tools:check` で、システム側ではなく `.mise.toml` の `node` / `python` が使われていることを確認する
* SKILL 本文の例は `npx markdownlint-cli2` や `python3 "$SCRIPT"` のようにツール本体だけを書く。実行時はこのリポジトリの `.mise.toml` に従う
* `npx` は未固定パッケージをその場で取得できる。検査は mise で固定した `markdownlint-cli2` を直接使い、未知のパッケージを `npx --yes` で実行しない
* `npx` に token や秘密情報を引数・環境変数として渡さない
* リポジトリ内 Python スクリプトは標準ライブラリのみ。`workspace-count-tokens` の `tiktoken` は任意で、入れる場合も内容を確認してからにする
* システム Python / システム Node と混ぜない。バージョン差で `python3` と `npx` の結果が変わる

```bash
markdownlint-cli2 --config .markdownlint.json "packages/**/SKILL.md"
python3 packages/agentic-workspace/.apm/skills/markdown-search/scripts/md_section.py toc README.md
python3 packages/agentic-workspace/.apm/skills/workspace-count-tokens/scripts/count_workspace_tokens.py --root .
```

## apm と git 認証

`apm` 0.30 以降は、credential を含む `url.*.insteadOf` があると GitHub 依存の取得を拒否する。Cloud Agent はその rewrite を gitconfig に書く。

* 手動でも `apm install` を直接叩かず、`mise run apm:install` か `bash scripts/mise/cloud-agent-install.sh` を使う
* 実装は `scripts/mise/apm-run.sh`。`git config --file --includes --null --list` で設定を読み、credential 付き rewrite だけを外した一時 `GIT_CONFIG_GLOBAL` を `apm` に渡す
* 認証そのものは `GITHUB_TOKEN` / git credential に残す

## SKILL の書き方と検証

* SKILL 本文のコマンドはツール本体だけを書く。`mise exec --` などの wrapper は埋め込まない（`packages/agent-creator` の skill-creator 補足を参照）
* Markdown 整形は `markdownlint-cli2`。設定は `.markdownlint.json`
* `cspell.json` と `.vscode/settings.json` は VS Code の Code Spell Checker 用。この環境に cspell CLI は入れていない

## Cloud Agent

`.cursor/environment.json` は Ubuntu で `.cursor/Dockerfile` をビルドし、install で `scripts/mise/cloud-agent-install.sh` を実行する。イメージビルド時に `apm` / `node` / `npx` / `python` / `python3` の起動確認を行う。このスクリプトを他リポジトリへ流用する場合は、`.mise.toml` の `apm:install` task か `scripts/mise/apm-install.sh` のどちらかが必要である。

```bash
docker build -f .cursor/Dockerfile -t agent-skills-apm .
bash scripts/mise/cloud-agent-install.sh
```
