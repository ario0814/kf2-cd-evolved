# Claude / 開発アシスタントへの指示

以下はそのまま依頼文として使用できる。

---

KF2用MOD「CD Evolved」の追加開発を検討している。添付資料（改訂3）はChatGPTによる企画案であり、すべてを一度に実装する指示ではない。

## 目的
通常のControlled Difficultyとしての競技性・互換性・安定性を守りながら、プレイ支援、練習、分析、継続モチベーション、新しいゲームモードを追加する。別プロダクトへのフォークではなく、単一コードベースのモジュール化を第一案とする。サーバーインスタンスで Classic と Labs を分離可能にする。

## 最初に行うこと（読み取りのみ）
1. リポジトリの AGENTS.md、README、NOTICE、FEATURES、ROADMAP、UI、DYNAMIC-DIFFICULTY、PLAN-ANALYTICS、WEBADMIN-V2-SPEC、RELEASE を最新状態で読む。作業ツリーの変更を把握し、既存変更を上書きしない。
2. 02_ARCHITECTURE、03_FEATURES、04_ROADMAP_AND_TESTS、05_UI_GUIDE、06_MODE_SPEC、07_LABS_GAME_RULES、08_LABS_BALANCE_TEST_PLAN と全PNGを読む。画像は見た目の参考で、仕様判断は文章とソースを優先する。
3. 現行UnrealScript（CD_Survival、コマンド/RPC、設定、HUD、投票、難易度、記録/リプレイ、既存トレーダー、WebAdmin、パッケージ構成）を調査する。名称・利用可能なイベント・アクセス権限・レプリケーション・UE3の制約を確認する。
4. 15案と06_MODE_SPECの追加機能配分・7つのLabsテンプレート・7つのTrainingメニューについて既存 / 拡張 / 未実装 / SDK制約あり を表にして、重複・実装候補クラス・再利用箇所・副作用・代替実装を明記。QOLは重複なら改善だけ提案する。
5. 統合案、別モードクラス案、別フォーク案を比較し、最小で安全な変更を提案。SDK/APIが未確認なら推測で確定しない。違う設計が必要なら根拠を示す。
6. 提案を小さな実装単位に分け、工数概算、依存関係、テスト、互換性、ロールバック手順を示す。既存ROADMAPへの追記案は作成してよいが、承認前に実ファイルを書き換えない。

## ファミリー別の設計判断（重要）
- 06_MODE_SPEC.mdの全機能振り分けを基準に、Classicは競技/攻略、Labsは特殊ルール、Trainingは練習の3ファミリーとして実装計画を立てる。既存DifficultyModeと混ぜない。
- ClassicのStandard/Adaptive/Progressive/Customは既存ルールのプロファイル。LabsはRoguelite/Boss Rush/Director/Chaos/Hardcore/Casual/Custom。TrainingはFree/Perk/Wave/Scenario/Certification/Ghost/Teamの7メニュー。これらの名称は企画名で、既存クラス名を確認する。
- 新規のゲーム効果・任意スポーン・無限資源をClassicに持ち込まない。既存Classic設定は後方互換性を維持し、既存と新規の効果を区別する。
- モード別テンプレート・機能許可・設定組合せのバリデータと試合開始時のルール確定を設計。Custom Labsの未検証併用は拒否。Training認定試験は自由練習設定を継承しない。
- 試合/分析→Coach→Trainingレシピ→元条件の新試合への再挑戦を繋ぐ。統合プロフィールはモード別に区分し、ランキング・マスタリー・試験資格は完全分離。

## Labs詳細ルール（改訂3）
- 07_LABS_GAME_RULESの具体値は試験案。MVPと後期実装を分類し、既存SDK/フックとの整合・制約・代替案を確認する。既存Classicの値へ反映しない。
- 開発優先順位（Labs内）：Roguelite→Chaos→Boss Rush→Hardcore→Casual→Director→Custom Labs。各段階で単独効果を試験し、複合ルールは最後。最終目標のRoguelite+Chaos+Progressive Endlessは未解放の組合せとして検証する。
- 初期MVP：RogueliteはProgressive固定・3〜6種の安全なカード、Chaosは1イベントずつ、Boss Rushは固定順1体ずつ、Directorは固定キューの間隔調整のみ、Casualは有限の既存Wave Retryを優先。
- カード定義・効果上限・状態/クールダウン・イベント負荷予算・Dosh/復帰制約・救済残数・ルール互換性をサーバー権威で管理する。解除・リジョイン・Retry・途中終了で増殖や状態残留を起こさない。
- 08_LABS_BALANCE_TEST_PLANの指標定義と追加テストを確認し、既存戦績/ログを流用できるか調査。バランス版/ルール版/seed/実効条件で比較する。画像・数値は架空データ/仮値で、実測済みとみなさない。

## 承認後の開発ルール
- 既存Classic・Adaptive・Progressiveの意味、既定値、ランキング、API、設定コードを壊さない。実験機能は初期OFF。
- 新機能の入口（GUI/RPC・チャット・WebAdmin）が同じサーバー側認可済みハンドラを使う。クライアントからの任意値を信用しない。
- CDTheme / EvolvedStyle / 既存KFGUIを再利用。角丸なし、琥珀色は選択、赤緑は状態、翻訳は既存ローカライズキー。新規ハードコード文字列は禁止。
- 既存 DisabledFeatures・機能ページ・設定定義を拡張。重複管理を避ける。状態変更と重い処理は CD_Log.uci 経由で計測。再現可能なログを残す。
- ゲームを変える効果はサーバー権威。試合開始時にルールとランキング適格性を固定。無効になる操作の記録と表示を行い、通常ランキングへ絶対混入させない。
- 外部AI/API/分析送信はオプトイン。公開戦績はShareStats等の既存方針を守る。認証・プライバシー・ログ保護を確認。
- 現行の GPL-3.0 / NOTICE / クレジットを尊重し、既存帰属を除去しない。
- まず既存の未検証項目を確認（複数人、切断復帰、投票、メディック・観戦、動的難易度の負荷上昇、Linux、翻訳）。テストできない項目は明示。
- 実装は段階的。広範囲のリファクタを先に行わず、一機能ごとにコンパイル、テスト、ドキュメント、ロールバックを行う。

## 最初の納品
A. 現行との差分表  
B. 推奨アーキテクチャと互換性の懸念  
C. MVP候補3件と具体的な実装計画  
D. SDK制約・未確認事項と検証計画  
E. 開発順・テスト計画（Labsの各初期MVP・パラメーター・計測指標・テストL01〜L17を含む）

この段階ではコード・設定・既存ファイルは変更しない。確認結果を提示し、次の開発指示を待つ。

---
