# Coding-Commands

## AI駆動開発

* AI Agentによる開発を円滑に行うため、コード生成は3ステップに分割されている
    1. 要件定義
    2. 詳細設計
    3. 実施
* Cursorの `Auto` Agentモードに最適化されている
  * これは個人開発者の課金額に最適化したもので、業務利用のように課金額の上限が高い場合はより良いModel・大量のContext・高い並列性に最適化すべきである
* 1つのAgentチャットで行うことを推奨する
* Context量が増えた場合、適宜 `/Summarize` で要約して良い
* 計画ドキュメントとして出力されることで、初手からコードを変更するよりも設計上の考慮をしやすい利点がある
* レビュー・実装・情報収集は独立 Sub Agent ではなく `/xm3-assistant --agent …` で起動する
* `pstack` は Grok Plugin 導入済み前提。未導入時はインストールを促し、`/coding-requirement` を直ちに終了する

## 利用手順

起点は必ず `/coding-requirement` である。要件確定後は、エンジニア主導（`/coding-design` → `/coding-execute`）か、AI Agent 自律（`/loop /coding-loop`）へ分岐する。

### ステップ1: `/coding-requirement`

* 要件定義を行う粒度はコーディングを行うエンジニアの裁量であり、CursorのAutoモードのContext量（200k Token程度）に実装が収まるよう想定した分量する
* Cursor Autoモードは、一つの画面をすべて一度に実装するほどの現実的なContext量・実装能力を持たないため、 `状態設計` `UI設計` `統合`等、適宜エンジニア自身が分割することが望ましい
* 入力理解には `/in-your-own-words` / `/sharpen`、情報収集には `/how` / `/why` / `/recall` / `/blast-radius` を `/xm3-assistant --agent research` 経由で明示起動する
* 入力不足時のエラー終了契約は xm3 側で維持する
* `pstack` 未導入時はインストールを促し、本コマンドを直ちに終了する

利用例:

```text
/coding-requirement

# 要件

* ログインを行う画面のStateを実装する
* 要素
    * ユーザーメールアドレス入力フォーム
    * パスワード入力フォーム
    * 規約同意チェック
    * ログインボタン
```

* コマンドを実行すると、定義漏れや暗黙的要件の明文化を促されるため、適宜質問に回答する

```mermaid
sequenceDiagram
    participant U as ユーザー
    participant Main as Main Agent
    participant Hub as /xm3-assistant
    participant ReqRev as requirement-reviewer

    U->>Main: /coding-requirement（要件）
    loop ユーザーが承認するまで繰り返す
        Main->>Hub: --agent research（情報収集）
        Hub-->>Main: 事実・経緯・影響範囲
        Main->>Main: 計画更新（要件定義）
        Main->>Hub: --agent requirement-reviewer
        Hub->>ReqRev: 汎用 Sub Agent 起動
        ReqRev-->>Main: レビュー結果
        Main->>Main: 指摘反映・計画更新
        Main-->>U: 指摘・要件定義結果・質問
        U->>Main: 質問への回答・修正指示
    end
```

### ステップ2: `/coding-design` コマンド

* 要件がまとまったら、 `/coding-design` で、実際のコード差分の提案を受ける
* 調査・構造化には `/how` / `/why` / `/architect` を使う
* レビューは `software-design-reviewer` と xm3 固有の `software-design-audit`（DO NOT 監査）を維持する
* `/interrogate` は任意の敵対的レビューであり、既存レビューと DO NOT 監査を置き換えない

利用例:

```text
/coding-design
```

* 提案されたコードに対し、適宜修正を行う

```mermaid
sequenceDiagram
    participant U as ユーザー
    participant Main as Main Agent
    participant Hub as /xm3-assistant

    U->>Main: /coding-design
    loop ユーザーが承認するまで繰り返す
        Main->>Hub: --agent research（how / why / architect）
        Main->>Main: 計画更新（詳細設計）
        par 並列レビュー
            Main->>Hub: --agent software-design-reviewer
            Hub-->>Main: レビュー結果
            Main->>Hub: --agent software-design-audit
            Hub-->>Main: DO NOT 監査結果
        end
        Main->>Main: 指摘反映・詳細設計改善
        Main->>Hub: --agent plan-reviewer
        Hub-->>Main: 査読結果
        Main->>Main: 指摘反映・計画更新
        Main-->>U: 指摘・詳細設計結果
        U->>Main: 修正指示／承認
    end
```

### ステップ3: `/coding-execute` コマンド

* コード差分の提案に問題がないと判断したら、 `/coding-execute` で、実施を行う
* ステップ・バイ・ステップとして手順が文書化されているため、特定のステップだけを実施することが可能
* 完了判定は `/principle-prove-it-works` を使う。`/tdd` は明示要求時のみ

利用例: 計画をすべて承認し、実行完了させる

```text
/coding-execute
```

利用例: 計画の一部を承認し、実行させる

```text
/coding-execute ステップ1を完了させてください
```

```text
/coding-execute ステップ1, 3, 5を完了させてください
```

```mermaid
sequenceDiagram
    participant U as ユーザー
    participant Main as Main Agent
    participant Hub as /xm3-assistant

    U->>Main: /coding-execute（任意でステップ指定）
    Main->>Main: 実行範囲の確定・ハーネス解除
    Main->>Hub: --agent junior-engineer
    alt ジュニアが完遂
        Hub-->>Main: 実装結果
    else ジュニアが未完遂
        Hub-->>Main: 未完了報告
        Main->>Hub: --agent senior-engineer
        Hub-->>Main: 実装結果
    end
    Main->>Main: 結果統合・チェックリスト更新
    Main->>Hub: --agent senior-engineer（品質フォローアップ）
    Hub-->>Main: 指摘・修正反映
    Main-->>U: 実行結果サマリ
```

### オプション: `/loop` + SKILL `coding-loop`（ループエンジニアリング）

* `/coding-requirement` 済みの計画に対し、完了条件達成まで design → レビュー処分完了（DO NOT 残ゼロ＋保留なし。design の保留は loop が承認／否認を再判断）→ execute（各ステップ後は必ず `/coding-comment`）を自律反復する
* **呼び出し形式は必ず** `/loop /coding-loop …`（`/loop` に続けて SKILL `coding-loop` を指定。単体の skill 名だけでは起動しない）
* タイムアウト監視の既定は 120分
* 手順の正本は SKILL [`coding-loop`](../.apm/skills/coding-loop/SKILL.md)
* 各外側ループで計画を `{要件名}_{N}.md` に分割する
* 判断記録と作業単位分割には `/show-me-your-work` / `/principle-sequence-verifiable-units` を使う
* 未決解消の親モデル継承の 3 体合議は xm3 固有として維持し、`arena` / `swarm` で置き換えない

利用例:

```text
/loop /coding-loop .ai-agent/plan/login-home.md
完了条件: Analyzer Success かつ対象 Unit Test Success
```
