# サイクルの Tier list と難易度ランキング（ROADMAP #25）

ゲームに入っている全スポーンサイクルを、サイクルの中身だけから自動で採点し、Tier（S〜D）とタグを付ける。ROADMAP #25 の「設計 1. 客観スコア」「3. Tier」「4. タグ」と、Web版の Tier list ページにあたる。
「2. 実測スコア」（クリア率・平均死亡数・プレイヤー評価）は、#13・#23 の記録ができてから足す。

## 使い方

| やりたいこと | 方法 |
|---|---|
| ページを見る | `page/index.html` の「Tier list」（`page/tierlist.html` を直接開いても、上部メニューのある `index.html` に移る）。`file://` でも開けるが、ブラウザによってはローカルのスクリプトを止めるので、`python -m http.server --directory page` などで開くと確実 |
| データを作り直す | `node page/tierlist/build.js`（`page` で `npm run build:tierlist` でも同じ） |
| テスト | `page` で `npm test`（`node test.js && node tierlist/test.js && node editor/test.js`） |
| ゲーム内の採点と比べる | `tools/Check-CycleScores.ps1`（ビルド後、Steam 起動中に） |
| サイクルを作る・直す | `page/editor.html`（サイクルエディター） |
| 重み・境界・タグの条件を変える | `page/tierlist/scoring.js` の `CONFIG`（ここだけ）→ 再生成 → テスト |
| Tier やタグを手で直す | `page/tierlist/overrides.json` → 再生成 |

サイクルを追加・変更したら、`build.js` を実行して生成物をコミットする。生成物が古いと「published tierlist.json is up to date」や「published ini matches tierlist.json」のテストが落ちる。

## ファイル

| ファイル | 内容 |
|---|---|
| `page/tierlist/scoring.js` | 採点のすべて（`CONFIG`、ゾンビ略号の解決、Wave展開、指標、スコア、Tier、タグ）。Node とブラウザの両方で動く |
| `page/tierlist/build.js` | `.uc` を読んで生成物を書き出す。Wiki との比較も表示する |
| `page/tierlist/overrides.json` | 手動の補正（Tier、タグの追加・削除、メモ） |
| `page/tierlist/wiki.json` | 日本 CD wiki の分類（比較用。スコアには使わない） |
| `page/tierlist/test.js` | 採点と `.uc` 読み込みのテスト |
| `page/tierlist.html`, `page/tierlist/app.js`, `page/tierlist/tierlist.css` | Web ページ |
| `page/tierlist/data/tierlist.json` | **生成物：ゲーム側が読むデータ**（下記） |
| `page/tierlist/data/KFCDEvolved_CycleTier.ini` | **生成物：同じデータの UnrealScript 用 ini**（下記） |
| `page/tierlist/data/cycles.json` | 生成物：全サイクルの作者・日付・カタログ登録の有無・Wave定義 |
| `page/tierlist/data/bundle.js` | 生成物：ページ用（サイクル＋補正＋Wiki＋KF2 標準の目安） |
| `page/tierlist/vanilla.js`, `tools/Dump-VanillaCycles.ps1` | KF2 標準の難易度の目安を作る（下記） |
| `page/tierlist/data/vanilla.json` | 生成物：KF2 標準の難易度ごとの平均・幅・Tier（プリセット条件ごと） |
| `page/cycleDefs.js`, `page/spawnCycle.json` | 生成物：既存アナライザー用の Wave 定義 |

## データの元

- **`CDEvolvedCycles/Classes/*.uc` を正とする。** ゲームに入っているサイクルクラスは79個（`CD_SpawnCycle_Preset*` を除く）。そのうち `CD_SpawnCycleCatalog` に登録されてゲームから選べるのは74個で、`aio_v1`、`aio_v2`、`gg_v1`、`gso_v1`、`kuy_v1` の5つは未登録。79個すべてを採点し、`inCatalog` で区別する。ページは既定で登録済みの74個だけを表示する。
- `.uc` の書き方は3通りある（1行の文字列、`$` でつないだ複数行、ファイル全体が1行）。`build.js` は関数本体の `sink[...] = "..." $ "...";` を読んで文字列をつなぐ。作者名がマクロ（`` `GE_HOT_POT_AUTHOR ``、UTF-16 の `CycleMeta.uci`）のものも展開する。
- ゾンビの略号は `CD_ZedNameUtils.uc` と同じ規則で解決する（`CC`→Cyst、`CS`→Slasher、`MFP`/`MF`/`QP`→Quarter Pound、`F`→FP など）。空の要素（`,,` や `_,`）はゲームの `SplitString(..., true)` と同じく無視する。生成物では略号を正規化して書く（CY, SL, AL, GF, ST, CR, BL, SI, HU, SC, FP, QP, DE, DL, DR, AS）。
- 既存のアナライザーのデータ（`page/spawnCycle.json`、`dom.js` に埋め込まれていた61サイクル）は、外部の SpawnCycler のファイルから作られた古いものだった。今回 `.uc` から作り直して79サイクルにした。61個のうち59個は中身が完全に一致し、`bl_v1` は `.uc` 版に EDAR が入っている（新しい版）、`dtf_v1` は空の要素の扱いだけが違った。

## 採点のしかた

### Wave の展開
1. Wave の Zed 数は KF2 と同じ式で計算する：`floor(基本数 × 難易度補正 × 人数補正)`。人数の代わりに WSF を使い、7以上は KF2 と同じ `Lerp(4.5, 10, (WSF − 6) / 26)`（1増えるごとに約0.2115）。計算は KF2 と同じ 32bit 浮動小数で行い、KF2 は結果を int に代入するので切り捨て。
   - 本家のアナライザーは `4.5 + (WSF − 6) × 0.211718` を使っていたが、ゲームが実際に使う値（`GetRawPlayerNumMaxAIModifier` をゲーム内でログに出して確認）より少し大きく、WSF 12 の Long で Wave あたり最大1体多く数えていた。Web・ゲーム内の採点、両方のアナライザーをゲームの式に直した。
2. スクワッドの一覧を先頭から順に繰り返し、Zed 数に達したところで最後のグループを切る（ゲームのスポーンマネージャーと同じ）。これで湧く順番がそのまま得られる。
3. Medium は Long の Wave 1,2,4,6,7,9,10、Short は 1,4,7,10 を使う（`CD_SpawnCycle_PresetBase` と同じ）。Short 専用の4サイクル（`doom_v2_short`、`machine_solo`、`pro_short`、`su_v1_short`）は常に Short で計算する。
4. 区分：Large＝SC・FP・QP、Medium＝Bloat・Siren・Husk・EDAR、ほかは Trash。Albino＝`AL*`（Rioter）・`GF*`（Gorefiend）・`CR*`（Elite Crawler）。`ST*`・`HU*` は EDAR（Medium）。`!` はレイジ湧き（FP・QP のみ有効）。

### ピーク密度（同時に存在しうる Large の最大数）
「マップが常に MM 体で埋まっていて、湧いた順に倒していく」と仮定すると、ある瞬間に生きている Zed は、湧く順番の中の連続した MM 体になる。そこで、長さ MM の窓を Wave の最初から最後まで滑らせ、窓に入る Large の最大数をその Wave のピークとする。同じことを長さ CS（1回に湧く数）の窓でやったものが「CS内Large」。
実際には雑魚を先に倒すので、Large はこれより溜まりやすい。この値は下限の目安であり、サイクル同士の比較に使う。

### 指標と重み
スコア = 100 × Σ 重み × (値 − 下限) ÷ (上限 − 下限)。値は丸めず、0未満や100超もある。

| 指標 | 重み | 下限 | 上限 | 理由 |
|---|---|---|---|---|
| Large率（全Wave） | 0.14 | 2 % | 22 % | 時間・弾薬・事故の主な原因 |
| 最終Wave Large率 | 0.14 | 5 % | 30 % | Wiki が最初に見る指標。終盤の山の高さ |
| ピークLarge | 0.16 | 0.10 | 0.50 | 同時に存在しうる Large の数 ÷ 基準MM(32)。最悪のWaveとWave平均の中間（0.5:0.5） |
| FP圧 | 0.11 | 0.5 % | 10 % | (FP + 0.5×QP + 0.5×レイジ湧き) ÷ 全Zed。レイジ対応に専任が要る |
| SC率 | 0.05 | 1.5 % | 15 % | Large率への上乗せ。倒すのに時間がかかり誤射で事故になる |
| 序盤Large率 | 0.10 | 0 % | 11 % | Long W1-3、Medium W1-2、Short W1。装備がそろう前の負担 |
| Medium率 | 0.10 | 8 % | 18 % | Husk・Siren・Bloat・EDAR。遠距離攻撃と叫びで陣形が崩れる |
| Albino率 | 0.08 | 0 % | 20 % | 硬く速い雑魚 |
| 平均スクワッド | 0.06 | 1.5 | 6.0 | 定義上のスクワッドの平均人数。大きいほどまとまって来る |
| CS内Large | 0.06 | 0.30 | 0.90 | 1回の湧きに入る Large の最大数（Wave平均）÷ 基準CS(6) |

- 下限・上限は、79サイクルの基準条件での分布のおおよそ5〜95パーセンタイルを丸めた**固定値**。サイクルが増えても既存のスコアは変わらない。
- 重みは「大型の量（Large率・最終Wave・FP・SC）」に約0.44、「大型の重なり（ピーク・CS内）」に0.22、「序盤」0.10、「雑魚・中型の質（Medium・Albino・スクワッド）」0.24。CD の難しさの中心は大型の処理なので、そこを重くした。
- QP の有無は FP圧（QP は FP の0.5倍）に入り、タグ「QPあり」でも示す。
- CS内Large は「Wave の中で最悪の1回」だとほとんどのサイクルで CS 体すべてが Large になり差が出ないため、Wave平均を使う。

### 基準条件
**Long / Hell on Earth / WSF 12 / MM 32 / CS 6**（6人部屋で WSF 12 にした、CD サーバーでよくある条件。ROADMAP の例「WSF12 / MM32」に CS 6 を加えた）。公開するスコアと Tier（`tierlist.json`）はすべてこの条件で計算する。

ページでは条件を切り替えて再計算できる（プリセット：Light WSF6/MM24/CS4、Standard、High WSF12/MM48/CS8、Max WSF32/MM64/CS12、または任意の値）。Tier の境界は同じものを使う。ピークLarge と CS内Large は基準の MM・CS で割るので、MM や CS を上げると同時に存在しうる Large が増え、スコアも上がる。例（スコア / Tier）：

| サイクル | Light | Standard（基準） | High | Max |
|---|---|---|---|---|
| nam_pro_v5 | 32.6 D | 33.5 D | 35.6 C | 39.0 C |
| bl_v2 | 47.0 C | 51.6 B | 53.8 B | 57.8 B |
| doom_v2_plus_rmk | 60.5 A | 61.1 A | 66.6 A | 72.9 A |
| ts_mig_v3 | 66.6 A | 70.7 A | 76.1 A | 82.7 S |
| asp_v2 | 75.0 A | 77.9 A | 81.0 S | 88.0 S |

## Tier

S が一番難しい。

| Tier | 名前 | スコア | 基準条件での数（79中） |
|---|---|---|---|
| S | 極 | 80 以上 | 11 |
| A | エリート | 60 以上 | 20 |
| B | 上級 | 50 以上 | 16 |
| C | 中級 | 35 以上 | 18 |
| D | 初心者 | 35 未満 | 14 |

Tier は表示しているスコア（小数1桁に丸めたもの）で決める。境界は、切りのよい数で、なるべく均等に分かれ、下の Wiki の分類とのずれが最も少なくなるものを選んだ（80/65/50/35 だと1段ずれが10件、80/60/50/35 だと7件）。

Web ページでは Tier ごとに色を付ける（S 赤 → A 珊瑚 → B 砂 → C 灰緑 → D 青灰。難しいほど暖色）。Tier 表の行の見出しとサイクルの左端、ランキングの Tier 欄・スコアの棒・行の左端、詳細、Tier の絞り込みに使う。文字（S〜D）も必ず出すので、色だけに頼らない。琥珀色は「選択中」専用のまま。

## タグ

しきい値は基準条件の値で、おおよそ上位2割に付くようにした。ID はゲーム側やローカライズのキーに使う想定で、表示名はページ用。

| ID | 表示 | 条件 |
|---|---|---|
| `husk` | Husk多め | Husk 5.5 % 以上 |
| `siren` | Siren多め | Siren 6.0 % 以上 |
| `bloat` | Bloat多め | Bloat 5.5 % 以上 |
| `edar` | EDARあり | EDAR が湧く |
| `fp_heavy` | FP重 | FP圧 8.0 % 以上 |
| `sc_heavy` | SC重 | SC 11 % 以上 |
| `qp` | QPあり | QP が湧く |
| `raged` | レイジ湧き | `!` 付きの FP・QP がある |
| `albino` | Albino多め | Albino 16 % 以上 |
| `early_large` | 序盤から大型 | 序盤Large率 8 % 以上 |
| `big_squads` | 大型スクワッド | 平均スクワッド 5.5 以上 |
| `short` | Short | Short 専用サイクル |
| `run` | ラン前提 | 手動（`overrides.json`）。Wiki の RUN 分類に付けた |

ROADMAP にある「キャンプ可」は数えられる指標がないので、まだ作っていない。付けるなら `overrides.json` で手動にする。

## Wiki の分類との比較と手動補正

日本 CD wiki の [Spawn Cycle](https://w.atwiki.jp/kf2_cd/pages/24.html)（2024-06-23 更新、2026-12-15 に参照）は、最終Waveの大型割合（WSF 12）で RUN / 超難関 / 難関 / 中堅 / 初等 / 簡単 に分け、QP の有無も載せている。これを `wiki.json` にデータとして写し、比較に使う（スコアには使わない）。

- **検算**：こちらで計算した最終Waveの大型割合と QP の有無は、Wiki に載っている全サイクル（ゲームにある62個）で一致した（差は1.5ポイント以内）。`.uc` の読み込みと Wave の Zed 数の式が正しいことの確認になる。テストにも入れてある。
- **Tier の対応**：RUN→S、超難関→S/A、難関→A/B、中堅→B/C、初等→C/D、簡単→D とみなす。ずれは1段のものが7件、2段以上は `aio_v2` だけ。

| サイクル | こちら | Wiki | 理由の見立て |
|---|---|---|---|
| ts_mig_v1_p | A 73.0 | RUN | 最終Wave 37 % と高いが、全Wave平均の Large 率は13 %と低い |
| pro_short | A 72.3 | 中堅 | Short 専用。序盤から大型が多く（序盤Large率 17 %）、短い試合では重い |
| rd_sam | A 61.1 | 中堅 | ピーク Large が多い（22体/MM32） |
| su_v1_short, who_v2, asp_fp_v2 | B 56〜58 | 超難関 | 最終Waveは21〜22 %だが、Medium率や重なりが中くらい |
| dtf_v1 | C 40.5 | 難関 | 最終Wave 20 %だが、全体の Large 率は9.7 %と低い |
| aio_v2 | C 36.4 | RUN（0 %） | 最終Waveが Abomination Spawn だけのギミック。カタログ未登録 |

2段以上ずれる登録済みサイクルがないので、**Tier の手動補正はしていない**。`overrides.json` では Wiki の RUN 分類の6サイクルに `run` タグとメモを付けただけ。補正するときは `"<サイクル名>": { "tier": "S", "note": "理由" }` のように書く（`autoTier` に自動判定が残り、ページには「手動」と出る）。

## KF2 標準の難易度の目安

KF2 本体の湧き方（`SpawnCycle=unmodded`）には決まったサイクルがない。Wave ごとに、長さと難易度に応じた分隊の表（`KFAIWaveInfo`）から無作為に分隊を選ぶ（`KFAISpawnManager`）。そこで Tier 表と難易度ランキングに、難易度ごとの「目安の線」を引く。

- **作り方**：`tools\Dump-VanillaCycles.ps1 -Samples 50` がゲームを `?CDVanillaDump=50` で起動する。ゲーム（`CD_Survival.VanillaDumpTick`）が難易度ごと（Normal〜Hell on Earth）に Long を50試合分、`CD_SpawnCycleAnalyzer.GetVanillaCycleSized` で CD の Wave 定義に書き出し（体数は基準条件の HoE・WSF 12）、ログを書いて終了する。`page/tierlist/vanilla.js` がそれをサイクルと同じように採点し、ページのプリセット条件ごとに平均・10〜90% の幅・最小最大・Tier を `data/vanilla.json` に書く。そのあと `build.js` でページに入れる。KF2 の分隊の表が変わったときだけやり直せばよい（`test.js` は採点式の版が変わると取り直しを求める）。
- **表示**：Tier 表では、平均のスコアの位置に点線の枠（「KF2 Hell on Earth ≈ 25.4」）。難易度ランキングでは、スコア・順位・Tier で並べたときに点線の行。マウスを乗せると、試合数と幅が出る。「KF2 標準の難易度を表示」で消せる。プリセット以外の条件では出さない（注記が出る）。「採点方法」にも表を出す。
- **注意**：比べているのは CD の条件（MM・CS・WSF）で湧く中身で、普通の KF2 で遊んだときの難しさそのものではない。基準条件より大きい WSF では、書き出した分隊を繰り返して数を合わせる。

基準条件での結果（2026-12-16、各50試合）：

| 難易度 | 平均 | 10〜90% | Tier | Large% | 最終W Large% |
|---|---|---|---|---|---|
| Normal | 0.0 | -0.6〜0.7 | D | 1.1 | 2.4 |
| Hard | 1.4 | 0.9〜2.2 | D | 1.1 | 2.4 |
| Suicidal | 13.6 | 12.4〜14.9 | D | 2.1 | 4.2 |
| Hell on Earth | 25.4 | 23.3〜27.9 | D | 3.4 | 9.8 |

KF2 の HoE でも D（`rd_kta` 25.4 と `machine_solo` 23.7 の間）で、ゲームから選べる74サイクルの 63 番目と 64 番目の間にあたる。CD のサイクルの多くは、KF2 標準よりかなり大型が多い。

書き出しの途中で、既存のゲーム標準アナライザー（`!cd` の vanilla 分析が使う `GetVanillaCycle`）の不具合を2つ直した：分隊のリストを毎回空にしておらず、前の分隊が全部くっついていた（平均28体の分隊になっていた）こと、Wave の表を1つ前の Wave から読んでいたこと。

## 結果（基準条件、ゲームから選べる74サイクル）

上位10：

| # | サイクル | Tier | スコア | Large% | 最終W% | ピーク | タグ | Wiki |
|---|---|---|---|---|---|---|---|---|
| 1 | nbd_v1 | S | 98.4 | 24.6 | 31.9 | 14 | husk, siren, bloat, fp_heavy, sc_heavy, early_large, big_squads | - |
| 2 | asp_v3 | S | 91.6 | 19.9 | 25.6 | 21 | husk, siren, bloat, fp_heavy, early_large | 超難関 |
| 3 | ge_niubi_v2 | S | 89.5 | 25.9 | 35.0 | 16 | fp_heavy, sc_heavy, early_large, big_squads | - |
| 4 | ts_mig_v4 | S | 84.5 | 21.3 | 32.1 | 14 | sc_heavy, albino, big_squads | - |
| 5 | bomb_plus | S | 82.9 | 22.5 | 34.1 | 17 | sc_heavy, albino, early_large, big_squads | - |
| 6 | ge_niubi_v1 | S | 82.3 | 22.6 | 32.1 | 17 | sc_heavy, early_large, big_squads | - |
| 7 | mko_v1 | S | 80.1 | 22.1 | 32.1 | 14 | husk, sc_heavy, run | RUN |
| 8 | ge_hotpot_plus | S | 80.0 | 20.6 | 29.7 | 15 | husk, sc_heavy, early_large, big_squads | - |
| 9 | jhscc_v3 | A | 79.0 | 21.2 | 31.1 | 14 | husk, siren, bloat, fp_heavy, sc_heavy, early_large | - |
| 10 | asp_v2 | A | 77.9 | 17.8 | 23.1 | 20 | bloat, fp_heavy, early_large | 超難関 |

下位10：

| # | サイクル | Tier | スコア | Large% | 最終W% | ピーク | Wiki |
|---|---|---|---|---|---|---|---|
| 65 | nam_pro_v3 | D | 23.6 | 4.0 | 6.6 | 9 | 簡単 |
| 66 | nam_pro_v4 | D | 22.6 | 4.1 | 6.3 | 7 | 簡単 |
| 67 | nam_pro_v2 | D | 20.5 | 3.7 | 6.6 | 9 | 簡単 |
| 68 | nam_semi_pro_v2 | D | 18.1 | 2.9 | 4.6 | 7 | 簡単 |
| 69 | nam_semi_pro | D | 17.9 | 2.9 | 4.4 | 7 | 簡単 |
| 70 | nam_pro_v1 | D | 15.7 | 3.4 | 5.8 | 6 | 簡単 |
| 71 | albino_heavy | D | 12.1 | 2.2 | 4.9 | 5 | 簡単 |
| 72 | basic_heavy | D | 6.2 | 2.3 | 5.1 | 5 | 簡単 |
| 73 | basic_light | D | 4.1 | 1.8 | 4.6 | 4 | 簡単 |
| 74 | basic_moderate | D | 3.2 | 2.1 | 4.6 | 4 | 簡単 |

未登録の5サイクルは gg_v1（S 137.5）、gso_v1（S 117.3）、aio_v1（S 104.8）、kuy_v1（A 77.6）、aio_v2（C 36.4）。最上位の3つは最終Waveの7割が大型で、Wiki の RUN 分類と同じ。
よく遊ばれる中堅どころの例：ts_mig_v3 A 70.7、doom_v2_plus_rmk A 61.1、bl_v2 B 51.6、nam_pro_v5 D 33.5（Wiki の初等。C との境目）。

## ゲーム側で読むデータ（`page/tierlist/data/tierlist.json`）

UTF-8 の JSON。サイクルメニューの Tier 列や `!cdsc tier:A` に使う想定。

```json
{
 "version": 1,
 "generatedFrom": "CDEvolvedCycles/Classes/*.uc (node page/tierlist/build.js)",
 "baseline": { "gameLength": "long", "difficulty": 3, "wsf": 12, "mm": 32, "cs": 6 },
 "tiers": [ { "id": "S", "min": 80, "label": "極" }, ..., { "id": "D", "min": null, "label": "初心者" } ],
 "tags": [ { "id": "husk", "label": "Husk多め" }, ... ],
 "cycles": {
  "ts_mig_v3": {
   "score": 70.7, "tier": "A", "autoTier": "A", "rank": 20,
   "tags": ["sc_heavy", "albino"], "inCatalog": true, "length": "long",
   "largePct": 18.48, "finalLargePct": 27.25, "peakLarge": 12, "wiki": "超難関"
  }
 }
}
```

- キーはクラス名（`CD_SpawnCycle_Preset.GetName()` と同じ）。
- `tier` は手動補正込みの最終値。`autoTier` は自動判定。
- `rank` は登録済み74サイクルの中の順位（1が最も難しい）。未登録は `null`。
- `tags` はタグ ID の配列。表示名は `tags[].label`（日本語）。

### UnrealScript 用の ini（`page/tierlist/data/KFCDEvolved_CycleTier.ini`）

`tierlist.json` と同じ内容を、config クラスでそのまま読める形にしたもの。`build.js` が一緒に書き出す。

```ini
[CDEvolved.CD_CycleTierList]
Version=1
BaselineGameLength=Long
BaselineDifficulty=3
BaselineWSF=12
BaselineMM=32
BaselineCS=6
TierBounds=(Tier=S,Min=80.0)
...
TagIds=husk
...
Cycles=(Cycle="ts_mig_v3",Score=70.7,Tier=A,AutoTier=A,Rank=20,InCatalog=True,bShort=False,Tags=(sc_heavy,albino),LargePct=18.48,FinalLargePct=27.25,PeakLarge=12)
```

ゲームはこの ini も読まない（採点は `CD_CycleScorer.uc` が自分で計算する）。外部ツールや、手動補正込みの Tier を config で配りたくなったときのためのもの。読むなら次のような宣言になる（`build.js` の `iniText` のコメントと同じ。このクラスはゲームにない）：

```unrealscript
class CD_CycleTierList extends Object
	config(CDEvolved_CycleTier);   // KFCDEvolved_CycleTier.ini

struct CycleTierInfo
{
	var string Cycle;
	var float Score;
	var name Tier, AutoTier;
	var int Rank;                   // 0 = カタログ外
	var bool InCatalog, bShort;
	var array<name> Tags;           // タグがないサイクルは Tags 自体を書かない
	var float LargePct, FinalLargePct;
	var int PeakLarge;
};
struct TierBound { var name Tier; var float Min; };

var config int Version;
var config string BaselineGameLength;
var config int BaselineDifficulty, BaselineWSF, BaselineMM, BaselineCS;
var config array<TierBound> TierBounds;   // 上から順に Score >= Min。どれにも当たらなければ D
var config array<name> TagIds;
var config array<CycleTierInfo> Cycles;   // 難しい順
```

- セクション名・ファイル名・クラス名を変えるときは `build.js` の `INI_SECTION` と `INI_NAME` を直す。
- 中身は ASCII だけ（日本語の表示名は入れない。Tier やタグの表示名はローカライズ側で ID から引く）。そのため KF2 の ini で問題になる UTF-16 と UTF-8 の違いは起きない。改行は CRLF で書く（git の autocrlf で LF になっても KF2 は読める）。
- `Wiki` の分類は日本語なので ini には入れていない。
- サーバーの Config フォルダーに置く設定ファイルなので、配布時に既存の ini を上書きするか、ワークショップの中身から読ませるかは組み込み時に決める。値を `.uc` の `defaultproperties` に焼き込む方式に切り替えることもできる（`iniText` と同じ要領で書き出せる）。

ゲームはこれらのファイルを読まず、同じ採点を自分で計算する（次の節）。

## ゲーム内の採点（`CDEvolved/Classes/CD_CycleScorer.uc`）

`scoring.js` を UnrealScript に移したもの。重み・境界・Tier・タグの条件は `defaultproperties` に同じ値で持つ。`CONFIG` を変えたら、こちらも同じように変える。

- **使う場所**
  - サイクルメニュー（プリセット）：Tier 列とスコア列。どちらも並べ替えできる。右クリックの「難易度スコアを表示」で、スコア・Tier・タグと、スコアを押し上げている指標の上位3つを自分のチャットに出す。
  - `!cdscore [サイクル名|ini]`（別名 `!cdtier`）：基準条件のスコア・Tier・タグ・上位3指標と、部屋の今の設定（長さ・難易度・WSF・MM・CS）でのスコア。名前を省くと今のサイクル。`ini` は `SpawnCycle=ini` の `SpawnCycleDefs` を採点する。
  - `!cdsc tier:A`：その Tier のプリセットから、今のゲームの長さで遊べるものをランダムに選ぶ（今のサイクル以外を優先）。設定コードやゲーム設定ページから `tier:A` を入れても同じ。
- **手動補正は使わない**：ゲームは `overrides.json` を読まないので、Tier は常に自動判定（`autoTier`）。今の補正はタグ `run` の追加だけなので、違いは `run` タグの有無だけ。
- **エンジンのループ上限**：UnrealScript は1回の呼び出しでループが100万回を超えると止まる（Runaway loop）。そのため、Large の位置は1体ずつではなく「連続区間」で持ち、窓の最大値は区間の端だけを調べる。グループの読み取りも `int()`・`Repl()` などの組み込み関数で行う。採点は1サイクルずつ、最初に使ったときに行って覚えておく。
- **確認方法**：`tools/Check-CycleScores.ps1` がゲームを `?CDScoreDump=1` で起動し、全プリセットの基準条件と High 条件（MM48 / CS8）の結果をログに書かせて、`node page/tierlist/compare-game.js` で `scoring.js` と1件ずつ比べる（スコアは±0.1まで、Tier・タグ・体数・ピーク Large は一致）。ゲームが使う人数補正（1〜32）も `scoring.js` と比べる。先に `tools/Build-CD.ps1` でビルドし、Steam を起動しておく。ゲームは書き終えると自分で終了する（ログは終了時に書き出されるため）。
  - 2026-12-15 の結果：74サイクル×2条件の148行すべてで、スコア（差0.00）・Tier・タグ・体数・ピーク Large が一致。

## サイクルエディター（`page/editor.html`）

サイクルを作る・直すための Web ページ。採点はこのページと同じ `scoring.js` を使うので、編集しながらゲーム・Tier list と同じスコアが見られる。

- **編集**：Wave ごとに、スクワッドを行、グループを「数＋Zed＋*（アルビノ／EDAR）＋!（レイジ）」の部品で編集する。テキスト欄で直接書いてもよい。知らない Zed コードや読めないグループはその場で示す。
- **Wave の中身**：選んだ条件での体数、スクワッドが何周するか、Large・Medium・Albino の数と割合、同時に生きうる Large（MM 体の窓）と1回の湧きの Large（CS 体の窓）。
- **スコア**：条件（Light / Standard / High / Max）を選ぶと、スコア・Tier・タグ・指標ごとの寄与、ゲームの74サイクル中の順位、スコアの近いサイクルを出す。
- **ゲームの難易度と長さ**：KF2 標準の難易度（Normal / Hard / Suicidal / Hell on Earth）と長さ（Long / Medium / Short）を選べる。Wave の体数・スコア・順位はその条件で計算し直す（順位はゲームのサイクルも同じ条件で採点して比べる）。Medium・Short で使われない Wave はタブに「使われない」と出る。
  - 「ゲームの難易度ごと」の表で、4つの難易度の体数・スコア・Tier・順位を並べて見られる。難易度で変わるのは体数で、Zed の体力・攻撃力の違いはスコアに含まない。
- **読み込み**：ゲームの既存サイクル（一覧から選ぶ）、`.uc`・ini の `SpawnCycleDefs` 行・JSON・1行1 Wave の貼り付け、ファイル。
- **書き出し**：
  - ini：`[CDEvolved.CD_Survival]` に貼る `SpawnCycle=ini` と `SpawnCycleDefs=` の行。ゲームは行数とゲームの長さが一致しないと読まないので、Long・Medium・Short から選んで書き出す（Medium・Short はゲームと同じ Wave を抜き出す）。
  - `.uc`：`CDEvolvedCycles/Classes` に置くプリセットクラス（既存と同じ形）。カタログ（`CD_SpawnCycleCatalog.InitSpawnCyclePresetList`）に登録してビルドすると一覧に出る。
  - JSON：エディターで読み戻せる形。
- 編集中のサイクルはブラウザの `localStorage` に自動保存する。
- テスト：`page/editor/test.js`（`page` で `npm test` に含まれる）。ゲームの全 `.uc` を読み込み、`tierlist.json` と同じスコアになることも確かめる。

## 判断に迷った点

- **Tier の向き**：ROADMAP の「S/A/B/C/D（または 初心者/中級/上級/エリート/極）」は並びが逆なので、S＝極（最も難しい）、D＝初心者とした。
- **ピーク密度のモデル**：「湧いた順に倒す」という単純な仮定。雑魚を先に倒す実際の動きでは Large がもっと溜まる。モデルを変えるときは `analyzeWave` と `peakBlend` を直す。
- **Wiki との差**：Wiki は最終Waveの大型割合だけで分けるが、こちらは10指標の合成。doom_v2 系や ts_mig_v2 は、最終Wave指標を足し A の境界を60にしたことで A になったが、su_v1_short・who_v2・asp_fp_v2 は B のまま。どちらが実感に近いかは、#13・#23 の実測データで確かめる。
- **スコアの範囲**：下限・上限で固定的に正規化したので、gg_v1 は137.5と100を超える。分布の端を切らないほうが比較に使いやすいと考えた。
- **ゲーム内アナライザーの Wave の Zed 数**：`CD_SpawnCycleAnalyzer.GetWaveSize` は `Round` を使っていたが、KF2 本体は切り捨て（`WaveTotalAI` は int）。どちらも切り捨てにそろえた。

## 既存アナライザーの変更

- サイクルのデータを `dom.js` の埋め込みから、生成した `cycleDefs.js` に移した（61→79サイクル、ゲームと同じ中身）。
- `utils.js`：サイクルの配列を直接 `splice` していたため、Short や Medium で解析したあと Long に戻すと壊れていた。コピーしてから切るようにした。Abomination Spawn（`AS`、`aio_v2` の Wave 10）に対応した。ブラウザで `module.exports` がエラーになっていたのを直した。
- `test.js`：`analyzeWave` の呼び方が古く落ちていたのを直した。Wave の Zed 数の期待値を、切り捨ての値（313）に直した。
