---
name: xm3-assistant
description: >-
  XM3 のレビュー・実装・情報収集を汎用 Sub Agent へ渡す明示起動専用の薄いディスパッチャ。
  `/xm3-assistant --agent {役割}` の形式でのみ起動する。`--agent` には
  requirement-reviewer / software-design-reviewer / software-design-audit /
  plan-reviewer / senior-engineer / junior-engineer / research を指定する。
  独立した coding-assistant Sub Agent は持たない。XM3 以外の文脈では使わない。
disable-model-invocation: true
---
# XM3 / アシスタント起動

`/xm3-assistant` は、同梱 `assets/` のプロンプト・共有テンプレート・`pstack` 参照を解決し、汎用 Sub Agent を起動する薄い目次である。
独立した `.apm/agents/` 定義は持たない。XM3 の Coding-Commands 文脈以外で Sub Agent として誤用しない。

## Help情報

親 Agent は次の契約で呼び出す。

```text
/xm3-assistant --agent requirement-reviewer
---
{レビューを受ける内容}
```

* `--agent` で役割を指定する
* `---` より下の本文が Sub Agent への payload である
* 本 SKILL が対応プロンプト、テンプレート path、必要な `pstack` 参照を解決する
* 解決済みテンプレート path は Sub Agent へ渡す。プロンプト資産側の `{assets}/` 解決より、渡された path を優先する
* `research` は `pstack` 導入済みが前提である。未導入ならインストールを促し、本コマンドを直ちに終了する
* Sub Agent の model / agent は、明示指定が無い限り親 Agent を引き継ぐ（Auto）
* `--model` または `--agent-model` があるときだけ、その指定に従う
* 確認レビューで同一 Agent を続けるときは `--resume {agent ID}` を付ける。起動結果には agent ID を含めて親へ返す

### Example

```text
/xm3-assistant --agent requirement-reviewer
---
計画ファイル: .ai-agent/plan/login-home.md
要件定義をレビューしてください。
```

```text
/xm3-assistant --agent software-design-audit
---
計画ファイル: .ai-agent/plan/login-home.md
指摘ファイル: .ai-agent/plan/login-home_review.md
DO NOT 監査を実施してください。
```

```text
/xm3-assistant --agent research
---
主題: ログイン後ホーム遷移
工程: coding-requirement
使う pstack: how, why, recall, blast-radius
```

```text
/xm3-assistant --agent junior-engineer --model inherit
---
計画ファイル: .ai-agent/plan/login-home.md
ステップ1のみ実装してください。
```

```text
/xm3-assistant --agent software-design-reviewer --resume {agent ID}
---
モード: 差分検証。主対象は 再レビュー待ち の解消確認のみ
計画ファイル: .ai-agent/plan/login-home_1.md
指摘ファイル: .ai-agent/plan/login-home_1_review.md
```

## 関連ファイル

* `/coding-requirement`
* `/coding-design`
* `/coding-execute`
* `/coding-loop`
* `xm3-software-requirement`
* `xm3-software-design`
* `xm3-assistant-agent-job-description`
* `{assets}/requirement-reviewer.md`
* `{assets}/software-design-reviewer.md`
* `{assets}/software-design-audit.md`
* `{assets}/plan-reviewer.md`
* `{assets}/senior-engineer.md`
* `{assets}/junior-engineer.md`
* `{assets}/research.md`
* `{assets}/requirements.md`
* `{assets}/design.md`
* `{assets}/work-orders.md`

## アセットディレクトリ

* `assets/`
* `apm_modules/**/coding-xm3/.apm/skills/xm3-assistant/assets/`

## 入力

### Required: 役割

* `--agent {役割}` から確定する
* 許可値: `requirement-reviewer` / `software-design-reviewer` / `software-design-audit` / `plan-reviewer` / `senior-engineer` / `junior-engineer` / `research`
* 欠落・未知の値は対話せずエラー終了する

### Required: payload

* 呼び出し本文の `---` より下から確定する
* `---` が無い、または下が空なら対話せずエラー終了する

### Optional: model / agent

* `--model` または `--agent-model` があるときだけ使う
* 未指定なら親 Agent を引き継ぐ（Auto）

### Optional: resume 対象の agent ID

* `--resume {agent ID}` があるときだけ使う
* 確認レビュー（イテレーション ≥ 2）で、作業メモに当該種別の agent ID があるときに指定する
* 未指定なら新規起動する
* ID が解釈不能な場合は対話せずエラー終了する

## 出力

### Required: Sub Agent 結果

* 起動または resume した汎用 Sub Agent の返却を、親へ渡す
* 返却には agent ID を含める。親は作業メモへ残し、次回の `--resume` に使う
* 成功条件: 対応プロンプトを解決し、payload を渡し、結果と agent ID を受け取っていること

## 手順

```mermaid
flowchart TD
    Start["/xm3-assistant を実行"] --> StepV["バリデーション"]
    StepV --> Decision{"全て ✅️ か"}
    Decision -->|⛔️ あり| Abort["エラー文言を出力して終了"]
    Decision -->|全て ✅️| Step1["ステップ1 プロンプトとテンプレートを解決"]
    Step1 --> Step2["ステップ2 model 継承を確定"]
    Step2 --> Research{"役割が research か"}
    Research -->|はい| Pstack{"pstack 導入済みか"}
    Research -->|いいえ| Resume{"--resume があるか"}
    Resume -->|はい| Step3BResume["ステップ3-B resume。不能なら新規起動"]
    Resume -->|いいえ| Step3B["ステップ3-B 汎用 Sub Agent を新規起動"]
    Pstack -->|いいえ| AbortPstack["インストールを促して終了"]
    Pstack -->|はい| Step3A["ステップ3-A pstack 明示起動"]
    Step3A --> Done["Sub Agent 結果と agent ID を親へ返す"]
    Step3B --> Done
    Step3BResume --> Done
```

### バリデーション

入力:

| Label | 値 | バリデーション |
| --- | --- | --- |
| 役割 | {確定した --agent 値、または空} | ✅️ |
| payload | {--- より下の本文、または空} | ✅️ |
| model / agent | {明示指定、または「親を引き継ぐ」} | ✅️ |
| resume 対象の agent ID | {確定した ID、または空（新規起動）} | ✅️ |

* 役割が許可値に無い、または空なら `役割` を ⛔️ とする
* payload が空なら `payload` を ⛔️ とする
* model / agent が未指定なら値を「親を引き継ぐ」とし ✅️ とする
* `--resume` が指定されているが ID が空／解釈不能なら `resume 対象の agent ID` を ⛔️ とする
* `--resume` が無い場合は値を空（新規起動）とし ✅️ とする
* 1つでも ⛔️ なら対話せず終了する

```markdown
役割 が不明確です。
コマンドを終了します。
```

### ステップ1: プロンプトとテンプレートを解決

* `{assets}/{役割}.md` を `workspace-resolve-agent-assets` で解決してロードする
* 役割に応じて共有テンプレートも解決する
  * 要件系: `{assets}/requirements.md`
  * 設計・実装系: `{assets}/design.md`
  * 実装指示: `{assets}/work-orders.md`
* 解決できない場合は次で終了する

```markdown
対応プロンプト が不明確です。
コマンドを終了します。
```

### ステップ2: model 継承を確定

* `--model` / `--agent-model` が無い → 親 Agent を引き継ぐ（指定しない、または inherit）
* 明示指定がある → その値だけを使う
* プロンプト資産側に model を固定しない

### ステップ3-A: research

* 利用可能な SKILL 一覧で `pstack` の SKILL（例: `how` / `why` / `in-your-own-words` / `setup-pstack`）が見えるか確認する
* 1つも見つからない場合は未導入とし、次を返して直ちに終了する。Sub Agent は起動しない

```markdown
pstack が導入されていません。
Grok Plugin として pstack をインストールしてください。
/xm3-assistant を終了します。
```

* 導入済みなら `{assets}/research.md` に従い、指定された `pstack` SKILL を明示起動する
* 汎用 Sub Agent を起動し、payload と解決済み path を渡す

### ステップ3-B: 汎用 Sub Agent を起動

* 独立した XM3 専用 Sub Agent 名は使わない
* `--resume {agent ID}` がある場合は、同一 Agent を resume する。新規起動しない
* resume が失効・エラーで不能なときだけ、当該呼び出しを新規起動へ切り替え、新しい agent ID を返す
* `--resume` が無い場合は新規起動する
* 汎用 Sub Agent に次を渡す
  * 解決したプロンプト本文
  * `---` より下の payload
  * 解決したテンプレート path
  * プロンプトが要求する Required SKILL（`agent-call-sub-agent` に従う）
* 結果と agent ID を親へ返す

## ガードレール

* ユーザーと対話して入力を補完しない
* 入力・出力が不明確な場合は次の形式のみを返して終了する

```markdown
{XXXX} が不明確です。
コマンドを終了します。
```

* `/xm3-assistant` 以外の暗黙起動をしない
* 独立した `coding-assistant.*` Sub Agent を起動・再定義しない
* XM3 文脈以外の一般作業へ本 SKILL を流用しない
* `pstack` を `apm.yml` 依存として扱わない。導入済み前提で明示起動する
* `research` で `pstack` が未導入ならインストールを促して直ちに終了する。調査の代替手順へ進まない
* Sub Agent の model を、明示指定が無いのに特定モデルへ固定しない

## ナレッジベース

### DO: 呼び出し契約を守る

* `--agent` と `---` 以下の payload が揃ってから起動する
* プロンプト・テンプレート・`pstack` 参照は本 SKILL が解決する
* 起動結果の agent ID を親へ返し、確認レビューでは `--resume {agent ID}` で同一 Agent を続ける
* resume 不能時だけ新規起動へ切り替え、新しい ID を返す

### DO: 親の model / agent を既定で引き継ぐ

* Auto で呼び出し側の最適化に追従する
* 明示指定があるときだけ上書きする

### DO NOT: 旧 Sub Agent 名で直接起動する

* 理由: 独立定義を廃止し、XM3 以外での誤用を防ぐためである

### DO NOT: pstack SKILL の暗黙起動に頼る

* 理由: 大半が `disable-model-invocation: true` であり、明示起動しないと使われない

### DO NOT: pstack 未導入時に research を代替調査で続ける

* 理由: XM3 の情報収集は `pstack` 前提であり、未導入時はインストールを促して終了するためである
