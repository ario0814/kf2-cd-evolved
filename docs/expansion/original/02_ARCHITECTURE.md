# アーキテクチャ判断（提案）

## 1. これは別のCDサーバーになるのか
プレイヤーの能力を変えるRoguelite、救済、Wave内の湧きを変えるDirector、Boss RushはClassic CDとは明確に異なるプレイ体験になる。対してHUD、装備計画、戦績、管理機能はCD本体を強化するもの。全部を通常CDに常時適用する必要はない。

**結論：製品・配布・コードは統合、試合ルールと公開サーバーは分離。**
Classicを守りながら採用率に応じてLabsを追加する。名前は仮称。

| 選択肢 | 利点 | リスク | 判断 |
|---|---|---|---|
| すべてClassicへ常時統合 | 1台で済む | 競技性と比較可能性を損なう | 非推奨 |
| 1 MOD・機能フラグ・プロファイル・別インスタンス | 共通機能を再利用、移行少、運営柔軟 | 機能間の競合防止が必要 | **推奨** |
| 1 MOD・共通Core＋派生ゲームモードクラス | 大きく異なるWave進行を隔離 | UE3の互換性、クラス間依存・起動方式の検証 | 必要時のみ |
| 別MOD/別フォーク | 独立したリリース | バグ修正・翻訳・記録機能の二重保守、ユーザーが分散 | 原則避ける |

例：同じバージョンのCD Evolvedから、JP ClassicとJP Labsを起動。それぞれ独自ini、試合ID、ログ、記録、ランキングを持つ。少人数時はClassic 1台で運営し、空室時の投票でLabsを切り替えられるとよい。実戦中の切替は禁止。構築方法は既存配布スクリプトの実態に合わせる。

![モジュール](../images/11_architecture.png)

## 2. 独立した設定軸
[06_MODE_SPEC.md](06_MODE_SPEC.md) が機能許可・テンプレートの基準。Labsのゲーム内詳細値は [07_LABS_GAME_RULES.md](07_LABS_GAME_RULES.md) の試験案を参照。既存 DifficultyMode は負荷の決め方（classic/adaptive/progressive）。そこにRogueliteやBossRushを混ぜない。

| 概念名（仮） | 役割 | 候補 |
|---|---|---|
| PlayFamily | UI・機能許可・試合記録の大分類 | classic / labs / training |
| TemplateId | 選択したプレイプロファイル・課題 | Classic 4 / Labs 7 / Training 7（06_MODE_SPEC参照） |
| RunRuleset | 進行ルールの実装軸 | standard / roguelite / bossrush / training / scenario など必要最小限 |
| DifficultyMode | **既存の**難易度制御 | classic / adaptive / progressive |
| CycleSource | **既存の**スポーンサイクル | existing / generated |
| FeatureSnapshot | 有効な機能・実効設定・ルール版 | 既存DisabledFeaturesやプロファイルを再利用 |

- LabsのDirector/Chaos/Hardcore/Casualはstandard進行＋検証済みルール効果で実現できる場合がある。テンプレートごとに新GameTypeを量産せず、既存フックを確認。
- 任意機能（BattleEvents / SpawnDirector / TeamRescue等）は明示フラグ。既定OFF。Family/Templateで許可リストを固定、無効な組合せは適用前に拒否。
- RankedEligible はユーザーが直接 true にできる設定ではなく、サーバーがルールと変更履歴から算出する資格。Familyだけでは決まらない。
- Family/Templateの選択は試合開始時固定。既存設定のWave間反映は現行互換性を守り、記録資格を既存判定で処理する。実験効果を途中から注入しない。
- GameType は現行 ?Game=CDEvolved.CD_Survival を維持する案を最優先。ルール進行が十分異なり共通フック方式で安全に隔離できない場合のみ同パッケージの派生クラスを検証する。

![モード選択](../images/12_mode_select.png)

### モード互換性（初期提案）
| PlayFamily / Template | RunRuleset / DifficultyMode | 許可効果 | 記録 |
|---|---|---|---|
| classic / standard | standard / classic | 既存ルールと許可リストのみ | 既存通常資格判定 |
| classic / adaptive | standard / adaptive | 新Labs効果OFF | 既存の非通常ランキング扱い |
| classic / progressive | standard / progressive | 既存ProgressiveEndless | 既存Progressive専用 |
| classic / custom | standard / 既存許可値 | 既存設定、追加Labs効果OFF | 現行資格判定と実効設定 |
| labs / roguelite | roguelite / progressive（MVP） | 強化選択のみ、他イベント・Director・救済OFF | Roguelite専用 |
| labs / bossrush | bossrush / classic（MVP） | ボス連戦、短Trader | Boss Rush専用 |
| labs / director | standard / classic（MVP） | SpawnDirectorのみ、Adaptive・Progressiveとの併用はMVPで禁止 | 同一ルール専用 |
| labs / chaos | standard / classic（MVP） | BattleEvents、競合禁止 | Chaos専用 |
| labs / hardcore | standard / 検証済み | 縛り複合、復活禁止 | 同一ルール専用 |
| labs / casual | standard / 検証済み | TeamRescue等 | 非Ranked参考 |
| labs / custom | standard又は検証済み進行 / 検証済み | 段階解放した組合せのみ | 初期非Ranked、承認済み専用記録 |
| training / free/perk/wave/team/ghost | training / 検証済み | 許可された練習条件 | 練習（非Ranked） |
| training / scenario | scenario / classic（MVP） | 失敗場面の近似再現 | 練習（非Ranked） |
| training / certification | training / 固定条件 | 自由練習チート等は不可、版付き試験定義 | 専用認定記録（非通常Ranked） |

### 効果の分類
- Passive：結果画面、履歴、個人の表示設定。基本的に戦闘状態を変えない。
- Assist：戦闘中の味方・敵状態、送金提案、装備計画。情報優位やタイマー変更を生みうるのでClassic許可リストを管理者が定義し、運営ルールを明示。
- Mutator：能力、資源、復活、スポーン、時間変更。標準のランキング資格を原則失う。
- Training：任意条件の再現・テスト。必ず通常ランキング対象外。

## 3. 共通Coreと境界
- MatchContext：試合ID、サーバーID、map・cycle・設定の確定スナップショット、family/template、ruleset、difficulty、フラグ、build、シード、参加者と人数変化、資格と除外理由。既存形式を壊さず追加。
- ModeLifecycle（概念名）：ロビー→Trader→Wave→終了/全滅→結果→マップ移動。各モードに必要なイベントを既存フックから発行。モード独自状態は終了・マップ移動時必ず破棄。
- FeatureRegistry：既存設定定義、DisabledFeatures、認可、コマンド登録・ローカライズを再利用。実験フラグはFamily/Templateの許可表（06_MODE_SPEC）・依存関係を検証し、競合時に説明を表示。Trainingの自由設定を認定試験に持ち込まない。
- MatchTelemetry：既存JSON、2Dリプレイ、貢献・余力の記録を一次データとする。各分析サービスが別々の戦績を再収集しない。
- Trader / Inventory Service：既存トレーダーと装備復元の処理を確認し、ロードアウト、計画、送金をサーバーの既存取引経路へ集約。複製防止。
- RankingPolicy：既存ランキング判定の上位でルール資格を管理。試合開始後の変更、リトライ、管理者操作、戦闘アシスト、記録欠損を監査。
- Web：Coach・マスタリー・比較は既存静的Web/公開戦績の上に構築。Fleet Managerはゲームプロセスの外部管理層。ゲームから任意のシェル操作を行わない。

## 4. 記録分離・移行
既存試合JSONへオプショナルな拡張キーを追加する案。旧JSONの解釈を変えない。例（概念）：
```json
{
  "family": "labs",
  "templateId": "roguelite",
  "ruleset": "roguelite",
  "difficultyMode": "progressive",
  "cycleSource": "generated",
  "rulesetVersion": "1",
  "featureSnapshot": ["roguelite"],
  "seed": 123456,
  "ranking": {"board": "labs:roguelite", "eligible": true, "classicEligible": false, "classicExclusionReasons": ["family:labs"]},
  "runEvents": [{"wave": 4, "type": "upgrade_choice", "id": "max_hp_1"}]
}
```
比較キーはfamily、templateId、マップ、サイクル、難易度と人数、実効設定、モード/効果バージョン、必要に応じシードやパーク。既存Tier採点は固定条件の理論難易度として残し、新モードへ無条件に流用しない。モード専用のスコアを設ける。過去の記録はスキーマ・資格が確認できる場合のみ従来ボードに残す。欠損はUnknownとして勝手に認定しない。
- 旧iniは新規キーがなくても従来通り。初回保存で意図しないフラグをONにしない。
- 現行の練習モード、!cdpractice 等の既存コマンドは名称・権限・設定互換を維持。既存の練習状態をモード表示上はTrainingとして扱い、通常Ranked除外を維持する。旧コマンドの挙動を変えずに区分できるか先に確認し、もし新試合への遷移が必要なら既存動作の変更点・移行策を提示し承認を得る。
- 既存 cde1 設定コードは維持。新項目の読み込みは認可、有効な値、互換性を検証し、不明なキーは現行仕様に合わせる。
- Webの公開・匿名化はShareStats、既存公開設定、外部送信の任意設定を遵守。
- 新しいモードの導入前後でClassicを比較テスト。モード変更時・マップ移動・クラッシュで状態残留がないこと。

## 5. 高コスト箇所は先に技術検証
- Wave途中から任意のZedのAI状態を完全復元するのはSDK上で未確認。シナリオ再現MVPは近似生成。
- Roguelite能力の乗算、パークとの重複、リスポーン/リジョイン、武器と弾の扱いを検証し、復元されない場合は対象能力を縮小。
- Directorは既存スポーンキューと安全な調整点を利用できるか確認し、処理数無制限/高頻度な全Actor走査は禁止。
- 戦闘HUDでは正当な味方情報だけを対象にする。敵の壁越し情報やスポーン予告はClassic禁止。Trainingと明示したLabs専用条件に限定し、記録資格を区別。
- 外部サービス導入は初期段階不要。ルールベース・ローカルJSONで実現後に拡張。

## 6. 公開・運営案
Classicを既定の競技/攻略ファミリー、Labsは新モード、Trainingは練習。別インスタンスにしても同じパッケージをロード。Webは1つの入口にしてモード別にフィルタ（記録資格は別）。プレイヤーにサーバー入室前・ロビー・終了画面でモードとランキング資格を示す。正式稼働中に設定切替しない。

## 7. モード間遷移と練習レシピ
試合は「次のテンプレート（pending）」と「実効テンプレート（effective）」を区別する。既存投票/管理者権限でロビーまたは試合終了後に適用し、進行中には新しいFamily/Templateを切り替えない。サーバー単位の許可Familyを定め、Classic専用サーバーではLabs・Trainingへの投票を拒否する。

Replay/全滅分析・CoachからTrainingレシピを生成する場合、元試合に変更を加えない。Trainingへの遷移は独立した試合として扱い、元試合ID / レシピID / 元設定・版 / 近似度を記録し、同条件の新試合へ再挑戦できるようにする。過去試合のルールを読み込む場合も現在の権限・許可・版を再検証する。

## 8. Labsの効果・バランス・版管理（改訂3）
- [07_LABS_GAME_RULES.md](07_LABS_GAME_RULES.md) のカード/イベント・状態定義・Sandbox効果は、現行設定の独立した部分として定義し、サーバー側で深い検証を行う。既存パーク/武器の基礎値への恒久的な上書きを避け、ラン単位の効果を適用・解除する。カード/イベントのプール版、効果ID、実効設定、変更理由、各効果の有効期限と使用済み回数を記録。
- Custom Labsの許可表は未検証・排他コンビを拒否。UIに組合せの説明を示し、管理者の設定操作でも一部適用・競合時の強制変更を行わない。
- Directorは固定キュー/総Zed数を前提にスポーン間隔のみ操作。Chaosとの併用はキュー変更・予算・倍率の競合解消後に別ルール版として検証。
- 既存ログ・戦績JSONの互換を保持し、[08_LABS_BALANCE_TEST_PLAN.md](08_LABS_BALANCE_TEST_PLAN.md) に沿って各MVPの単独効果からログ/計測を実証。集計はルール・バランス版と実効条件を分離。画像や試算は実測でない。
