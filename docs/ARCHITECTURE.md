# CD Evolved のアーキテクチャ（Classic / Labs / Training）

最終更新: 2026-12-23
状態: **決定済みの方針。** Labs は Roguelite・Chaos・Boss Rush・Hardcore・Casual・Director・Custom Labs、Training は自由練習（Free Practice）・Coach・全滅場面の再挑戦・Perk Certification の最小限の形まで作った。Web の戦績ページにはゴーストとマップ攻略がある。運用では、曜日と時間のスケジューラーと、複数サーバーを見る Fleet の画面がある（進み具合は ROADMAP の K 節）。

CD Evolved を、元の CD の価値を守ったまま、ゲーム性の拡張（Labs）、競技（Classic）、プレイヤーの育成（Training）まで持つ CD のプラットフォームにする。この文書はその土台の決めごとを書く。

- 原案は [expansion/original/](expansion/original/)（2026-12-23 の拡張仕様書、改訂3）。画像は [expansion/images/](expansion/images/)。原案とこの文書が食い違うときは、**この文書と下の関連文書が優先**する。
- Labs のルールと数値: [LABS-RULES.md](LABS-RULES.md)
- バランスの計測とテスト: [LABS-BALANCE-TEST.md](LABS-BALANCE-TEST.md)
- UI: [UI.md](UI.md)
- 版の付け方とリリース: [RELEASE.md](RELEASE.md)
- 作る順番と進み具合: [ROADMAP.md](ROADMAP.md) の「K. Classic / Labs / Training」

---

## 1. 決定事項（2026-12-23）

1. **Classic を先に v1.0.0 として仕上げる。** 今の状態を v0.9.0 として保存し（済み）、複数人での検証、安定性と負荷の確認をしてから v1.0.0 にする。Labs と Training はそのあと段階的に足す。Workshop への正式な公開は、最終確認のあとに行う。
2. **版は3つに分ける。** mod の版、試合 JSON の版、ゲームルールの版（[RELEASE.md](RELEASE.md)）。
3. **統合案を採る。** Classic・Labs・Training を別の mod にせず、CD Evolved 1つの中で作る。ゲームモードは `CD_Survival` のまま。
4. **同じ mod で、Classic 専用・Labs 専用・Training 専用のサーバーをそれぞれ運用できるようにする**（6章）。
5. **名前を統一する**（2章）。
6. **ランキングの資格を見直す**（7章）。
7. **Labs の仕様を調整する**: Roguelite は確認できた能力から4種類程度、Director は Adaptive・Progressive の両方と併用禁止、Chaos の発生条件を統一、Boss Rush は固定順で1体ずつから（[LABS-RULES.md](LABS-RULES.md)）。
8. **Training は、なるべく今あるマップで動かす。** 専用の練習マップが要る機能は分けて、別に作る（9章）。
9. **作る順番は Phase 0〜12**（[ROADMAP.md](ROADMAP.md)）。小さな単位で作り、そのたびにビルド、複数人のテスト、コミットをする。半年は目安で、進み具合と検証の結果で見直す。

## 2. 名前

| 分類 | 正式名称 | 内部の識別子（案） |
|---|---|---|
| ファミリー | Classic / Labs / Training | `classic` / `labs` / `training` |
| 従来の CD の難易度モード | **Standard** | `classic`（ini の `DifficultyMode=classic` は互換のため変えない） |
| ローグライト | Roguelite | `roguelite` |
| ボス連戦 | Boss Rush | `bossrush` |
| 動的スポーン制御 | Director | `director` |
| 特殊イベント | Chaos | `chaos` |
| 高難易度 | Hardcore | `hardcore` |
| 超高難易度 | Extreme Hardcore | `hardcore_x` |
| 救済機能付きモード | Casual | `casual` |
| カスタムモード | Custom Labs | `custom` |
| パーク別認定試験 | Perk Certification | `cert` |

- **Battle Events** と **Team Rescue** は独立したモードの名前ではなく、Chaos と Casual を作る**機能の名前**として使う。
- 「Classic」はファミリーの名前だけに使う。画面では、難易度モードの `classic` を **Standard** と表示する。ini や内部の識別子は、互換のため無理に変えない。
- 「Tier」は難易度 Tier（サイクルの採点）だけに使う。マップ攻略の段階は「ランク S〜D」、認定試験は「グレード Bronze〜Master」と呼ぶ。

## 3. 全体の構成

```
CD_Survival（ゲームモード。1つだけ）
 ├─ 今の CD の機能（Classic のすべて。変えない）
 ├─ MatchContext ……… 試合のファミリー・テンプレート・ルールの版を、開始時に1回だけ決めて固定する
 ├─ RankingPolicy ……… 記録の資格を判定する（7章）
 └─ ActiveModule ……… Labs / Training のテンプレートを選んだときだけ作る（Classic では None）
      ├─ CD_Labs_Roguelite / CD_Labs_Chaos / CD_Labs_BossRush / …
      └─ CD_Training_* …
```

### 3.1 MatchContext（試合の文脈）
- 持つもの: Family、TemplateId、RulesetVersion、DifficultyMode（今の値）、CycleSource（今の値）、Seed。
- **決まる時点は `InitGame` の1回だけ。** 決め方は次の順。
  1. サーバーの固定設定（6章）で、ファミリーが1つに決まっていればそれ。
  2. マップ投票・`open` の URL オプション `?Template=<id>`。そのサーバーで**公開中**のテンプレートだけ受け付ける。
  3. どれもなければ Classic（今の動き）。
- 試合中は、管理者でも変えられない。変えるのは次のマップから（マップの移動で自然にそうなる）。受け付けない指定は、理由をログとチャットに出して Classic で始める（黙って別の設定に変えない）。
- 今の設定（MaxMonsters など）は、今までどおり Wave の合間に変えられる。開始時に固定するのはファミリーとテンプレートだけ。

### 3.2 モジュール（ActiveModule）
- Labs と Training の機能は、テンプレートごとのクラス（`Info` の子）に分ける。**そのテンプレートを選んだときだけ Spawn する。** Classic の試合では1つも作らない。
- `CD_Survival` から呼ぶ入口は、決まった数か所だけにする（Wave の開始・終了、トレーダーの開始・終了、ダメージ、Zed のスポーン、試合の終了、プレイヤーの参加・退出）。入口では `if ( ActiveModule != None )` だけを見る。Classic の負荷はこの比較だけ。
- モジュールが変えた値（速度、価格、スポーン間隔など）は、モジュール自身が元に戻す。Wave の終了、全滅、勝利、マップの移動、モジュールの停止のどれでも、同じ後片付けを通す。
- クライアントに送るもの（カードの選択肢、イベントの予告、残り回数など）は、そのテンプレートのときだけ送る。

### 3.3 機能スイッチとの関係
- 今の機能スイッチ（`CD_Features`、`!cdfeature`）は、サーバーの機能の ON/OFF のまま使う。テンプレートの公開・非公開は、機能スイッチとは別の設定にする（6章）。
- プレイヤー個人の表示設定（HUD を出すかなど）と、サーバーの機能スイッチは別に持つ。サーバーで切った機能は、個人の設定では出せない。
- 機能スイッチのクライアントへの送信は 32 ビットのビットマスク（今7件）。足りなくなったら2つ目のマスクを足す。

## 4. 後方互換
- 新しい ini のキーはすべて任意。**キーがない旧 ini では、今の Classic と同じに動く。**
- 起動は今までどおり `?Game=CDEvolved.CD_Survival`。新しいゲームモードのクラスは作らない。
- 試合 JSON は、キーを足すだけにする（`version` は 2 のまま）。足すキーがない古い JSON も、Web で今までどおり読める。
- 設定コード（`cde1/…`）、プロファイル投票、Wave Retry、`!cdpractice`、Weekly は今のまま残す。`!cdpractice` は Training の入口の1つとして使う。
- 既存のランキングの記録は、消さず、書き換えない（7章）。

## 5. 負荷
- Classic では、モジュールを作らない。増えるのは入口での None の比較だけ。
- モジュールの定期処理は、低い頻度のタイマーにする（Director の判定は5秒ごと）。全 Actor を毎回なめる処理は作らない。
- クライアントへの送信は、変わったときだけにする。大きなものは今と同じく分けて送る。
- 各 Phase で、同じ条件の Classic の基準試合と比べて、サーバーの tick、メモリ、RPC の数、試合 JSON の大きさ、クライアントの FPS を測る（[LABS-BALANCE-TEST.md](LABS-BALANCE-TEST.md)）。

## 6. サーバーごとの固定設定と公開・非公開
`KFCDEvolved.ini` の `[CDEvolved.CD_Survival]` に足した（Phase 1 で実装、2026-12-23。名前はこのとおりに確定）。テンプレートの一覧は `CD_Templates`（Labs: roguelite・chaos・bossrush・hardcore・hardcore_x・casual・director・custom、Training: free・wave・wipe・cert。使えるのは roguelite・chaos・bossrush・hardcore・hardcore_x・casual・director・custom・free・cert。残りは「開発中」で受け付けない。ほかに、何も変えずに入口の呼び出しを数える `selftest`）。

```ini
; このサーバーのファミリー。空なら Classic（今の動き）
ServerFamily=classic
; 投票やマップの URL で選べるテンプレート（公開中のもの）
PublishedTemplates=roguelite
PublishedTemplates=chaos
; 何も指定がないときのテンプレート
DefaultTemplate=
; Custom Labs（custom）で出す組み合わせ。先頭が既定。URL の ?Mix=chaos+hardcore で選ぶ
CustomMixes=chaos+hardcore
CustomMixes=hardcore+director
```

| 運用 | 設定 |
|---|---|
| Classic 専用 | `ServerFamily=classic`（または何も書かない）。Labs / Training の投票は出ない |
| Labs 専用 | `ServerFamily=labs`、`PublishedTemplates` に出すテンプレート、`DefaultTemplate=roguelite` など |
| Training 専用 | `ServerFamily=training`、出す練習メニュー |

- 管理者は、WebAdmin とチャットコマンドで、テンプレートの公開・非公開を切り替えられる（変更は次の試合から。変更履歴に残す）。
- 非公開のテンプレートは、投票にも URL にも出ない。
- **実装（Phase 1）**: 決めるのは `CD_Survival.ResolveMatchContext`（InitGame の1回）。使えない指定（知らない名前・別のファミリー・非公開・開発中、Classic のサーバーでのテンプレート、ファミリーの書き間違い、テンプレートの指定なし）は、理由（`MatchNote`）をログに書き、参加した人のチャットに出して Classic で始める。マップ投票（`xVotingHandler.FilterGameModes`）は、受け付けない `?Template=` を持つ項目を一覧から外す（ini の一覧は消さない。投票が設定を保存するときは元の一覧のまま書く）。管理者は `!cdtemplate publish|unpublish|default <id>` で切り替える（次の試合から、設定の履歴に残る）。
- **WebAdmin の画面（2026-12-24）**: v2 の「ゲームモード」で、ファミリー、公開するテンプレート、既定、Custom Labs の組み合わせをまとめて保存する（`CD_Survival.SaveTemplates`。どれか1つでも使えない指定なら、何も保存しない）。使えない組み合わせは理由つきで出す。次のマップから反映し、今の試合には触れない。

## 7. ランキングの資格

### 7.1 判定（新しいルール）
| 条件 | Classic 公式ランキング |
|---|---|
| Classic・Standard | 対象 |
| Adaptive / Progressive | 対象外（Progressive は今の専用記録のまま） |
| Wave Retry を使った | 対象外 |
| チートを使った（コンソールの `EndCurrentWave`・`SetWave`・`WinMatch`、`EnableCheats`） | 対象外 |
| 練習コマンドを使った（`!cdpractice`、Wave の指定開始など） | 対象外 |
| Training | 対象外（練習の記録だけ） |
| Labs | テンプレートとルールの版ごとの専用ランキング |
| Custom Labs | 原則対象外 |
| 競技性に影響する設定を試合中に変えた | 対象外 |

- **競技性に影響する設定**: スポーン（サイクル、MaxMonsters、CohortSize、SpawnPoll、WaveSizeFakes、SpawnMod、ZED タイム中のスポーン）、Zed の HP と種類（Fakes、ボスの設定、アルビノなど）、難易度と長さ、トレーダーの時間など、敵や経済を変えるもの。
- **表示・利便性の設定**: 自動トレーダー、HUD やスコアボードの表示、チャット、ウェルカム画面、翻訳など。変えても資格に影響しない。
- **分類（Phase 0 で実装、`CD_Survival.NonCompetitiveSettings`）**: 表示・利便性として扱うのは `AutoPause`、`EnableReadySystem`、`ShareStats`、`RejoinRestore`、`RejoinHoldMinutes`、`DisabledFeatures`、`CountHeadshotsPerPellet` の7つだけ。**それ以外の設定と、今後足す設定は、すべて競技性に影響するものとして扱う**（入れ忘れても公式ランキングが甘くならないように）。
- 「試合中」は、最初の Wave が始まってから試合が終わるまで。その間に競技性に影響する設定が反映されると、その試合は対象外になる（トレーダー中の即時反映も、Wave の合間の反映も同じ）。試合前の変更は、その試合の条件として記録する。
- **同じ条件で比べる鍵**: ルール版 2 の記録は、サイクル・MaxMonsters・WaveSizeFakes・難易度・長さに加えて、CohortSize、記録の設定文字列（SpawnPoll、SpawnMod、HP の Fakes、アルビノ、開始時の武器や弾など）、それ以外で既定値から変えた競技性の設定（`u=`。ZedSpeed、TraderTime、HeadshotOnly など）がすべて同じ記録とだけ比べる。

### 7.2 適用の開始
- 新しい判定は **ランキングのルール版 2（`rk=2`）** として、**v1.0.0 から**記録する（Phase 0 で実装済み、2026-12-23）。新しい記録には `rk=2` と、対象外になった理由（`q=retry,cheat,practice,setting,mode`）、既定値から変えた競技性の設定（`u=`）を残す。試合 JSON には `ranking`（`rule`、`eligible`、`reasons`）を書く。
- それより前の記録（`rk` がないもの）は、消さず、書き換えない。旧ルール（Retry なし、かつ Standard）で判定したまま、ゲーム内の一覧では「（旧判定）」の印を付けて表示する。旧判定の記録は、チートや練習を使ったかが分からないため。順位はルール版ごとに別に数える（旧判定とルール版 2 の記録を比べない）。
- WebAdmin v1 のランキングの画面は更新しない方針なので、旧来の比べ方のまま（対象外の判定だけは新しいルールになる）。
- Labs の専用ランキングは、テンプレートとルールの版ごとに分ける。ルールの版が違う記録は混ぜない。

## 8. 試合 JSON に足すキー（すべて任意）
`family`、`templateId`、`rulesetVersion`、`difficultyMode`、`cycleSource`、`seed`、`ranking`（`rule`、`eligible`、`reasons`）、`labsEvents`（カードの提示・選択、イベント、ボスのステージなど）。取れない値は null にし、0 として集計しない。
- **実装済み（Phase 1）**: `family`（`classic`・`labs`・`training`）、`templateId`・`rulesetVersion`（Classic では null）、`ranking.board`（Classic では null、Labs では `labs/<テンプレート>/<ルールの版>`）。キーのない古い JSON は Classic として読む。`difficultyMode`・`cycleSource`・`seed` は今までどおり `dynamicDifficulty` の中にある。

## 9. Training: 今のマップでできること・専用マップが要ること
| 機能 | 今のマップ | 専用マップ | 備考 |
|---|---|---|---|
| Wave 練習 | ○ | | 今の `!cdpractice` と Wave Retry を使う |
| Zed の種類・数を指定した練習 | ○ | | 今のスポーンの仕組みで出せる。出す場所はマップのスポーン地点 |
| パーク別の練習 | ○（一部） | ○（課題による） | 敵の出し方だけで作れる課題から始める |
| 大型 Zed の処理練習 | ○ | | |
| 武器性能の検証 | △ | ○ | 距離と的を決めて測るには、専用マップのほうがよい |
| 全滅場面の近似再現 | ○（近似） | | 位置と AI の状態は完全には戻せない。再現の精度を表示する |
| Perk Certification | ○（MVP） | あると公平 | 今のマップの開始地点から、広くて平らな場所を1つ決めて使う。記録はマップごとに分けて比べる。マップをまたいで公平に比べるには専用マップが要る |
| 自由練習 | ○ | | 無敵、無限弾、Dosh などは Training のサーバーだけ |

- 今ある下書き（`CD_Training*.uc`、リポジトリに入れていない）は、専用マップ `KF-CDTrainingCenter` を前提にしている。今のマップで動く部分（敵の出し方、記録の止め方）を取り出して使い、専用マップ前提の部分は「専用マップ」の機能として別に作る。
- Training は、ただの練習モードではなく、自分の課題を見つけ（分析・Coach）、練習し、上達を確かめる（同じ条件での比較）流れにする。

## 10. 技術検証の状態（2026-12-23）
**確認済み**は SDK とコードを読んで入口を確かめたもの。ゲーム内で動かしたものではない。

| 機能 | 状態 | 根拠・課題 |
|---|---|---|
| Roguelite: ヘッドショットのダメージ、与ダメージ | 確認済み | `KFGameInfo.ModifyDamageGiven`（部位の番号つき） |
| Roguelite: 被ダメージ軽減 | 確認済み | `GameInfo.ReduceDamage` |
| Roguelite: 最大 HP | 確認済み | `Pawn.HealthMax`（CD は Zed で使っている） |
| Roguelite: 移動速度 | 確認済み | `KFGameInfo.ModifyGroundSpeed` / `ModifySprintSpeed` |
| Roguelite: Dosh 獲得量 | 確認済み | Dosh の加算（CD は #51 で `PRI.AddDosh` を見ている） |
| Roguelite: リロード速度 | **困難** | 武器とパークの中で決まる。ゲームモードから変える入口がない |
| Roguelite: 予備弾薬 | 未検証 | 武器ごとの `SpareAmmoCapacity`。変えたあとの同期を確かめる必要がある |
| Director: スポーン間隔 | 確認済み（ゲーム内、ソロ） | CD 自身のタイマー（`SpawnManagerWakeup`）と `CalcNextGroupSpawnTime` に、別に持つ倍率 `SpawnPace` を掛ける（#73）。`SpawnPollFloat` は変えない |
| Custom Labs: テンプレートを重ねる | 確認済み（ゲーム内、ソロ） | `CD_Module_Custom` が部品のモジュールを起動し、入口の呼び出しを順に渡す（#74）。使える組は `CD_Templates.MixPairs` で決める |
| チーム HUD: 味方の HP、パーク | 確認済み | KF2 本体が `PlayerHealthPercent` と `CurrentPerkClass` を全員に送っている |
| チーム HUD: 味方の残弾、アーマー | 未検証 | サーバーは分かる。全員に送る仕組みが新しく要る |
| Dosh の受け渡し | 確認済み（今の操作） | KF2 の Dosh を投げる操作（`ServerThrowMoney`）。直接の送金は未検証 |
| Boss Rush: ボスを順に1体ずつ | 確認済み（ゲーム内、ソロ） | 全ステージを本体のボスの Wave として扱い、最後のステージだけ勝利にする（#67） |
| Hardcore: 弾薬の値段 | 確認済み（ゲーム内、ソロ） | 本体の `GameAmmoCostScale`。サーバーの購入の確認も同じ値を使う（#71） |
| Hardcore: アーマーの値段 | **困難** | `ArmorPrice` が整数の 3 で、全試合で共有する値。細かく変えられず、変えると参加者側に残る恐れがある |
| Hardcore: 復帰の回数 | 確認済み（ゲーム内、ソロ）、切断と複数人は未検証 | `RestartPlayer` の前で止めて観戦にする（#71） |
| Chaos: 大型の侵攻、速度上昇、賞金首 | 未検証 | CD のスポーンの仕組みと Zed の速度で作れる見込み |
| Chaos: Blackout | **困難**（後回し） | クライアントの画面効果が要る |
| Training: 任意の Zed を出す | 確認済み（ゲーム内、ソロ） | `CD_Module_Training`（#68）。トレーダーの時間は本体が人へのダメージを消すので、課題の間だけ外す |
| 全滅場面の再現 | 実装、ソロで確認済み（近似のみ）、複数人は未検証 | `CD_WipeScene`（#70）。2D リプレイは表示用なので使わず、全滅の前の Zed と装備を別に控える |
| Fleet Manager の CPU・メモリ | 実装、確認済み（同じ PC のサーバーだけ） | UnrealScript では取れないので、`tools/Start-CDFleet.ps1` がプロセスから読む。別の PC のサーバーでは出ない |
