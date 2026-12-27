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
mise run python:packages
mise run apm:install
mise run packages:install
mise run lint:markdown
```

* `apm` は `0.40.1` に固定する
* `node` は Active LTS の `26.15.1`。`npx` はこの Node に同梱される。Ubuntu 26.04 では Node 26 の実行に `libatomic1` が必要なので、これは `apt` で入れる
* `python` は bugfix 期間中の `3.14.11`。SKILL は `python3` を呼ぶので、同じ mise 環境の `python3` を使う
* skill-creator の検証・パッケージ化は `PyYAML` `6.0.5` を使う。導入は `scripts/mise/python-packages-install.sh` と `scripts/mise/python-requirements.txt` が正本で、Cloud Agent の install と Docker イメージビルドが同じスクリプトを呼ぶ
* description eval は Claude Code（`claude`）ではなく Cursor Agent CLI（`agent`）を使う。導入は `scripts/mise/install-cursor-agent-cli.sh` が正本で、版は `2026.12.23-045d656` に固定する。`CURSOR_AGENT_BIN=agent` を環境へ置く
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
* skill-creator 本体（`.agents/skills/skill-creator`）の `quick_validate.py` だけが `PyYAML` を必須とする。`anthropic` や `claude` CLI は入れない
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

### skill-creator の検証・パッケージ化・eval

`/skill-creator` の検証とパッケージ化は mise の `python3` で行う。`quick_validate.py` はスキルディレクトリを引数に取る。

```bash
python3 .agents/skills/skill-creator/scripts/quick_validate.py packages/cursor-extensions/.apm/skills/claude-alias-cursor
```

パッケージ化は `scripts.package_skill` をモジュール実行する。cwd は `.agents/skills/skill-creator` にする。別ディレクトリから `python3 -m scripts.package_skill` すると `scripts` パッケージを解決できない。

```bash
cd .agents/skills/skill-creator
python3 -m scripts.package_skill /tmp/example-skill /tmp
```

description 最適化の eval は skill-creator の `python -m scripts.run_loop` / `run_eval` / `improve_description` を実行しない。これらは `claude -p` 前提である。代わりに `claude-alias-cursor` の `scripts/trigger_opt_cursor.py` を使う。

```bash
python3 packages/cursor-extensions/.apm/skills/claude-alias-cursor/scripts/trigger_opt_cursor.py \
  --eval-set /path/to/trigger-eval.json \
  --skill-path /path/to/target-skill \
  --results-out /path/to/results.json \
  --max-iterations 5 \
  --verbose
```

* CLI 起動確認は `agent --version` と `agent --help`、および `trigger_opt_cursor.py --help`
* ライブ eval には認証が必要である。対話環境は `agent login`、スクリプト / CI / Cloud Agent は環境変数 `CURSOR_API_KEY` を使う
* 認証情報をコマンド引数やリポジトリへ書かない

## Cloud Agent

`.cursor/environment.json` は Ubuntu で `.cursor/Dockerfile` をビルドし、install で `scripts/mise/cloud-agent-install.sh` を実行する。イメージビルド時に `apm` / `node` / `npx` / `python` / `python3` / `PyYAML` / `agent` の起動確認を行う。このスクリプトを他リポジトリへ流用する場合は、`.mise.toml` の `apm:install` task か `scripts/mise/apm-install.sh` のどちらかが必要である。

```bash
docker build -f .cursor/Dockerfile -t agent-skills-apm .
bash scripts/mise/cloud-agent-install.sh
```
