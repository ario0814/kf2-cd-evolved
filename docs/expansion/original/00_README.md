# CD Evolved — Expansion Pack
改訂3 — 2026-12-23 / Claude への開発企画引き継ぎ用 / 仕様提案・未実装

## 結論
別MOD・別リポジトリへのフォークは推奨しない。CD Evolvedを単一のコードベースとして維持し、通常CDをClassic（Standard / Adaptive / Progressive / Custom CD）、ゲーム体験を変えるものをLabs（7テンプレート）、練習をTraining（7メニュー）として扱う。実サーバーは必要に応じて別インスタンスにする。

- **統合する**：UI・認証・コマンド・多言語・戦績・リプレイ・WebAdmin・設定・ログ・リリース。
- **分離する**：ゲームルール、処理フック、試合データの種別、ランキング資格、実験モード、練習データ。
- **移行しない**：既存Classicの既定値、既存設定の意味、従来のランキング、既存のコマンド互換性。
- **推奨の公開構成**：CD Evolved Classic（通常）、CD Evolved Labs（選択式実験モード）、Training（練習）。同じWorkshopパッケージ・バージョンを使う。人口の状況に応じ最初は1台で運営し、需要が出たらインスタンスを分ける。

## 3ファミリーの具体的な振り分け
- Classic：既存CD、チームHUD、Trader、ロードアウト、分析、競技記録。Adaptive/Progressiveは既存の記録資格を維持。
- Labs：Roguelite、Boss Rush、Director、Chaos、Hardcore、Casual、Custom Labs。ルール別専用記録。
- Training：自由練習、パーク別、Wave、シナリオ再現、認定試験、ゴースト、チーム練習。通常Ranked対象外。
- 統合プロフィールとReplay・Coachを共用し、Classic/Labsの試合からTrainingへ課題をつなぐ。すべての機能の配分・条件は [06_MODE_SPEC.md](06_MODE_SPEC.md) を優先する。

## 改訂3：Labsの詳細ルール・数値案
- Roguelite：能力カード・パーク固有効果・レアリティ・スタック上限・敵成長。
- Boss Rush：6Stageの進行目標、初期Dosh・報酬・Trader・複数ボスの負荷調整。
- Director：4状態、スポーン間隔、余力評価、判定周期と上限。
- Chaos：10種類のイベント、予告、正負負荷ポイント予算、同時発生制限。
- Hardcore / Casual：経済と生存制約、有限救済、既存Retryの活用。
- Custom Labs：未検証組合せ拒否、承認済みルールの複合効果・記録資格。
- 各モード共通の計測指標、A/B比較、ログ、調整方法、17件の追加受入テスト。詳細なゲームルール案は [07_LABS_GAME_RULES.md](07_LABS_GAME_RULES.md)、検証方針は [08_LABS_BALANCE_TEST_PLAN.md](08_LABS_BALANCE_TEST_PLAN.md)。数値は未検証の仮値。

## Claude に渡すファイル
| ファイル | 内容 |
|---|---|
| [01_CLAUDE_INSTRUCTIONS.md](01_CLAUDE_INSTRUCTIONS.md) | 貼り付け可能な開発指示。まず現行コードと照合し、計画を出す |
| [02_ARCHITECTURE.md](02_ARCHITECTURE.md) | 統合/分離の判断、モード、ランキング、互換性、データ境界 |
| [03_FEATURES.md](03_FEATURES.md) | 前回提案の全15機能＋小規模QOLの詳細仕様 |
| [04_ROADMAP_AND_TESTS.md](04_ROADMAP_AND_TESTS.md) | 優先順位、段階的実装、受入条件・回帰テスト |
| [05_UI_GUIDE.md](05_UI_GUIDE.md) | 画像一覧、画面ごとの意図、既存UIのルール |
| [06_MODE_SPEC.md](06_MODE_SPEC.md) | 3ファミリーの全機能配分、個別テンプレート、UI、ランキング、モード連携（改訂2の基準） |
| [07_LABS_GAME_RULES.md](07_LABS_GAME_RULES.md) | 7モード詳細・MVPと後期候補・初期設定・コンセプト画像（改訂3のルール詳細基準） |
| [08_LABS_BALANCE_TEST_PLAN.md](08_LABS_BALANCE_TEST_PLAN.md) | 共通計測・指標定義・調整手順・ログ例・モード固有テスト |
| images/ | PNG形式の29枚の画面・図解（サンプルデータ） |
| mockups/index.html | 全画面の静的HTML/CSS資料（オフラインで閲覧可） |

## 最初に見る図
![統合設計](../images/11_architecture.png)
![モード選択](../images/12_mode_select.png)
![機能区分](../images/20_matrix_overview.png)
![学習サイクル](../images/18_learning_loop.png)
![Roguelite成長バランス](../images/21_roguelite_balance.png)
![Labs共通分析](../images/29_balance_analytics.png)

## 改訂履歴
- 改訂1：15機能＋15件のQOL、単一コードベースの設計、12枚のコンセプト。
- 改訂2：Classic/Labs/Trainingごとの機能配分・テンプレート・ルール互換性・記録資格を詳細化。全体設計・開発指示・受入試験を更新。画像11/12を再構成し、13〜20を追加。

- 改訂3：Labsの7モードの詳細ルール・初期パラメーター・調整/計測/受入条件を追加。画像01/02を再構成し、21〜29を追加。

## 確認した既存資料
ユーザー提供の FEATURES(1).md、ROADMAP.md（機能一覧・該当実装記録）、UI.md、CD_Evolved_Development_Ideas(2).md を参照。最新のリポジトリが正。これはソースコードの解析・実装・動作テストではなく、企画提案を引き継ぐパッケージである。既存資料は改変・同梱していない。UI画像は前回回答のコンセプトを既存CDThemeの配色・フラットルールに沿って描き直したもので、KF2の実画面ではない。数値・プレイヤー名・サーバー等はすべて例示。コマンド名・iniキー・データ項目は特記のない限り提案名であり、実装確定を意味しない。

既存リポジトリにこのZIPをそのまま上書き展開しないこと。Claude に資料として添付し、既存ファイルは確認のみから始める。
