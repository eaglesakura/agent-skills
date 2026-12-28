# coding-xm3

開発フローを最適化し、AI Agentが確実に開発を行うための SKILL / 共有アセットを提供する。

Coding-Commands（要件 → 詳細設計 → 実施）と `/xm3-assistant` ハブ、知識 SKILL、共有テンプレートである。
`plan.init`・コメント適正化も含む。`agentic-workspace`（`markdown-search` / `workspace-agent-temporary` 等）に依存する。

提案精度向上のため、`pstack` を Grok Plugin として導入済みであることを前提とする。`pstack` は `apm.yml` 依存に含めない。未導入時はインストールを促し、`/coding-requirement` を直ちに終了する。

メインの 3 ステップ（要件 → 詳細設計 → 実施）の手順は [coding-command](docs/coding-command.md) を参照する。

## Quick Start

```yaml
dependencies:
  apm:
    - eaglesakura/agent-skills/packages/agentic-workspace
    - eaglesakura/agent-skills/packages/coding-xm3
```

## 依存APM Package

* `eaglesakura/agentic-workspace`

## 前提: pstack

* Grok Plugin として `pstack` を導入する
* 対象 SKILL の多くは `disable-model-invocation: true` のため、`/xm3-assistant` 経由で明示起動する
* 未導入ならインストールを促し、`/coding-requirement` を直ちに終了する。調査の代替手順では続けない

## ユースケース

### 小規模タスク

* `/plan.init` + Planモードを使用する

```mermaid
flowchart TD
    Start["/plan.init + 要件情報"] --> PlanMode

    subgraph PlanMode["Planモードとして動作"]
        Ask["AI Agent: 要件の確認・質問"] --> Answer["ユーザー: 回答・修正指示"]
        Answer --> Decide{"要件が確定したか"}
        Decide -->|いいえ| Ask
        Decide -->|はい| Build["Build"]
    end
```

* 推奨するタスク規模
  * クラスリネーム + コメント追従等、IDE機能を代替するタスク
  * メソッド / クラス単位の実装
  * 単一レイヤー内の実装
  * 5ファイル以内の編集
  * 参考実装が存在する・テンプレートが存在する場合の実装タスク

### 中規模タスク もしくは AI Agentの詳細な制御を行いたい場合

1. `/coding-requirement` + Agentモードで要件定義
    * プロンプトとして、次の内容を与えると精度が上がる（例）
      * 対象のpackage/module/アーキテクチャレイヤー等、AI Agentの作業スコープを小さくできる要素
      * 対象画面デザイン
      * （存在するならば）既存コード
      * 参考実装
    * 実行すると、計画ファイルが1つ作成される
      * 要件が確定するまで、AI Agentと対話して改善を繰り返す
2. 要件確定後は次のいずれかを選ぶ
    * エンジニア主導: `/coding-design` → `/coding-execute`
    * AI Agent 自律: `/loop /coding-loop`

#### エンジニア主導ルート

1. `/coding-design` + Agentモードで詳細設計
    * 実行すると、計画ファイルに具体的なコード差分が提案される
    * 問題のある設計や具体実装がないか等、実装前に十分に検討する
    * 要件の間違いが見つかったら、 `/coding-requirement` に戻って要件定義をやり直す
2. `/coding-execute` + Agentモードで実装とフォローアップ
    * 詳細設計時に実装順が提案されるため、細かく区切りながら実装させることが可能
    * 実行すると、計画ファイルを元に差分が実装される

#### AI Agent 自律ルート

* `/loop /coding-loop` で詳細設計〜実装を完了条件まで自律反復
  * `/loop` に続けて SKILL `coding-loop` を指定する形式のみ（単体呼び出し不可）
  * 要件定義済みが前提。完了条件不明・規定時間超過は緊急停止
  * design のレビュー保留は loop が承認／否認を再判断し、DO NOT 残ゼロかつ未処理ゼロまで再レビューしてから execute する
  * 手順正本は SKILL `coding-loop`

```mermaid
flowchart TD
    Start["/coding-requirement + 要件情報"] --> Req

    subgraph Req["1. 要件定義（Agentモード）"]
        ReqAsk["計画更新・レビュー・質問"] --> ReqAnswer["ユーザー: 回答・修正指示"]
        ReqAnswer --> ReqDecide{"ユーザーが承認したか"}
        ReqDecide -->|いいえ| ReqAsk
    end

    ReqDecide -->|はい| Route{"進行ルート"}
    Route -->|エンジニア主導| Design
    Route -->|AI Agent 自律| Loop["/loop /coding-loop"]

    subgraph Design["2. 詳細設計（Agentモード）"]
        DesAsk["計画更新・並列レビュー・実現性確認"] --> DesAnswer["ユーザー: 修正指示／承認"]
        DesAnswer --> DesDecide{"ユーザーが承認したか"}
        DesDecide -->|いいえ| DesAsk
    end

    DesDecide -->|はい| Execute

    subgraph Execute["3. 実装とフォローアップ（Agentモード）"]
        Impl["/coding-execute（任意でステップ指定）"] --> Follow["実装・品質フォローアップ"]
        Follow --> Summary["実行結果サマリ"]
    end
```

詳細なシーケンスは [coding-command](docs/coding-command.md) を参照する。

* 推奨するタスク規模
  * 実装内容を事前に制御したい場合
  * 複数クラス・レイヤーにまたがる実装
  * 5ファイルを超える範囲の実装
  * 抽象的な要件の実装
  * 参考実装がない場合の実装

---

## SKILLS

※ `.apm/skills/` 配下（アルファベット順）。コマンド由来 SKILL と `/xm3-assistant` は `disable-model-invocation: true` で明示起動必須。

### coding-comment

* 指定スコープのコードコメント粒度をプロジェクト方針に合わせて適正化する。
* `/coding-comment` でのみ起動する。`no-comments` は使わない。

```text
/coding-comment path/to/user_service.go
```

### coding-design

* Coding-Commands のステップ 2 である（`/coding-requirement` → `/coding-design` → `/coding-execute`）。
* 要件を踏まえアーキテクチャを確認し、ジュニアエンジニアが実装可能な粒度の詳細設計を計画ファイルへ反映する。
* 出力フォーマットは `{assets}/design.md` に準ずる。
* `pstack` 未導入時はインストールを促し、本コマンドを直ちに終了する。

```text
/coding-design
```

### coding-execute

* Coding-Commands のステップ 3 である。事前に構築された計画に基づき実装を反映する。
* `/xm3-assistant --agent junior-engineer` 等へテンプレートに沿った指示を渡す。
* `pstack` 未導入時はインストールを促し、本コマンドを直ちに終了する。

```text
/coding-execute
```

### coding-format-plan

* 対象の計画ファイルを `{assets}/requirements.md` または `{assets}/design.md` の書式に沿って整理する。
* 書式整理のみとし、要件・詳細設計・実施内容の意味を変えない。

```text
/coding-format-plan .ai-agent/plan/login-home.md
```

### coding-loop

* `/loop /coding-loop` 形式でのみ起動する。
* 要件定義済み計画に対し、詳細設計〜実装を完了条件まで自律反復する。
* `pstack` 未導入時はインストールを促し、本コマンドを直ちに終了する。

```text
/loop /coding-loop .ai-agent/plan/login-home.md
```

### coding-requirement

* Coding-Commands の起点である。
* 要件の初期案から実装計画を `.ai-agent/plan/{計画名}.md` に保存する。出力フォーマットは `{assets}/requirements.md` に準ずる。
* `pstack` ベースの情報収集・整理ブロックを含む。
* `pstack` 未導入時はインストールを促し、本コマンドを直ちに終了する。

```text
/coding-requirement

# 要件

* ホーム画面を実装する
* ログインしていない場合は、ログイン画面に遷移する
```

### xm3-assistant

* 明示起動専用の薄いディスパッチャ。独立した Sub Agent 定義は持たない。
* 呼び出し契約:

```text
/xm3-assistant --agent requirement-reviewer
---
{レビューを受ける内容}
```

* `--agent` の許可値: `requirement-reviewer` / `software-design-reviewer` / `software-design-audit` / `plan-reviewer` / `senior-engineer` / `junior-engineer` / `research`
* model / agent は既定で親を引き継ぐ。明示指定があるときだけそれに従う。
* `research` で `pstack` が未導入ならインストールを促し、本コマンドを直ちに終了する。

### xm3-assistant-agent-job-description

* ジュニア／シニア等の職能ごとの技能範囲を定義し、依頼内容をその前提に合わせる。
* 「ジュニアエンジニアが作業可能」などレベル指定時に、許容される作業・避けるべき抽象度を揃える。

### xm3-software-design

* 要件を満たす詳細設計を行い、変更内容を提案する。実装計画（プランニング）時はロードすることが前提となる。
* **コード変更は行わず**、要件確認・関連ドキュメント調査・設計出力に特化する。

### xm3-software-requirement

* 要件定義に特化し、適切な要件定義ドキュメントの出力を行う。
* **コード変更は行わず**、`{assets}/requirements.md` に沿って整理する。

## Commands

※ Plan モード専用。Coding-Commands 本体は SKILL 化した。

### plan.init

* Plan モード開始前に Agent の初期化ルールを適用する。ユーザーへの提案書式は `{assets}/plan/plan-mode.md` に従う。
* 計画の粒度はシニアエンジニアが作業可能な水準を目安とし、詳細化指示時はジュニアエンジニアが扱えるレベルまで落とす。
* 積極的に SKILL（例: `xm3-software-requirement`・`xm3-software-design`）と `/xm3-assistant` レビュー（例: `--agent plan-reviewer`・`--agent requirement-reviewer`）を利用する。

```text
/plan.init
```

```text
/plan.init ログイン後ホーム遷移の実装計画を立てる
```

## 補助ファイル（テンプレート）

共有テンプレートの正本は `xm3-assistant` の同梱 `assets/` である。`/plan.init` 用の `plan-mode.md` だけ `.apm/assets/plan/` に残す。解決は `workspace-resolve-agent-assets`（`agentic-workspace`）に従う。

| ファイル | 参照元の例 |
| --- | --- |
| [skills/xm3-assistant/assets/design.md](.apm/skills/xm3-assistant/assets/design.md) | `/coding-design`、詳細設計レビュー、ジュニア／シニア実装 |
| [skills/xm3-assistant/assets/requirements.md](.apm/skills/xm3-assistant/assets/requirements.md) | `/coding-requirement`、要件レビュー、`xm3-software-requirement` |
| [skills/xm3-assistant/assets/work-orders.md](.apm/skills/xm3-assistant/assets/work-orders.md) | `/coding-execute` |
| [assets/plan/plan-mode.md](.apm/assets/plan/plan-mode.md) | `/plan.init` |
