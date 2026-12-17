# ウェルカム画面の画像：Gemini への指示書

サーバーに入ったときに出るウェルカム画面（`xUI_Welcome`）の上部に表示する画像です。画像がなくても、画面は琥珀色の波形の帯を自前で描くので動きます。

## 1. 仕上がりの仕様

| 項目 | 値 |
|---|---|
| 作る大きさ | **2048 × 1024**（横:縦 = 2:1）で作り、最後に **1024 × 512** に縮小して使う |
| 形式 | PNG（24bit、透過なし）。1MB 以下が目安 |
| 置き場所 | サーバーの `KFGame\Web\images\cdevolved\`。既定では `welcome-1.png`〜`welcome-3.png` の3枚と、画面が自前で描く動く波形の4通りを、ログインのたびに順番に使います（画像はリポジトリの `config\web\images\cdevolved\` にあり、`tools\New-CDServer.ps1` がサーバーへコピーします） |
| 枚数や名前を変えるとき | `KFCDEvolved.ini` の `[CDEvolved.CD_Welcome]` に `ImageURLs=` を1行1枚で書く（`my.png` なら同じフォルダ、`http://…` なら外部、`banner` なら動く波形） |
| 順番 | `ImageOrder=next`（既定。ログインごとに次の1枚）か `random` |
| KF2 のポップアップ | ロビーに出る KF2 標準のウェルカム画面にも、その回の画像が出ます（波形の回は次の画像）。`KFPopup=kf2` で KF2 の `BannerLink` のまま、`off` で出さない |

- ゲームが読める画像は PNG と BMP だけです。JPEG や WebP は表示されません。
- **http** の URL を使ってください。https で読めるかは確認していません。
- 外部に置くときは、サーバーが `Content-Length` を返す必要があります。ゲームの画像ダウンロードは、これがないと失敗します。KF2 標準の `/images/` はこれを返さないので、CD はサーバー内の画像を `/cdguide/img/` から `Content-Length` 付きで配信しています。
- 縦横を2の累乗（1024×512）にしておくと、ゲーム内で確実に表示されます。
- 既定の場所を使う場合、サーバーの WebAdmin（Web サーバー）が有効で、そのポートにプレイヤーが接続できる必要があります。
- Web サーバーがないとき（WebAdmin が無効なサーバーや、1人プレイ）は画像を送れないので、動く波形だけを出します。KF2 の `BannerLink` を自分の画像に変えてある場合は、その画像を出します（KF2 の初期値の画像は KF2 のロゴなので使いません）。

## 2. 画面上での見え方（構図の注意）

画像は横長の帯（横:縦 ≒ 3.3:1）に切り抜かれます。

```
┌──────────────────────────────────────────────┐ ← 画像の上 16% は切れる
│ CD EVOLVED            [English][日本語]…     │ ← 右上に言語ボタンが乗る
│                                              │
│                         ★ 主役はここ（中央〜右） │
│ サーバー名（大きな白文字）                      │ ← 左下に文字が乗る。下半分は暗くぼかす
│ Controlled Difficulty server                 │
└──────────────────────────────────────────────┘ ← 画像の下 24% は切れる
```

- **見える範囲は、上から 16%〜76% の帯**です。大事なものはこの帯の中に置いてください。表示し始めは少し拡大していて、ゆっくり引いていきます。
- **左3分の1は暗く、静かに**しておいてください。サーバー名と説明文が白い文字で乗ります。
- **右上の角**には言語ボタンが並びます。明るすぎる物は置かないでください。
- 画像の下半分には、こちらで暗いグラデーションをかけます。
- **文字・ロゴ・UI は画像に入れないでください。** サーバー名や言語に合わせた文字は、ゲーム側で描きます。

## 3. 色とトーン

UI の配色（`docs/UI.md`）に合わせます。

- 地の色：ほぼ黒の青灰色 `#101318`〜`#191E26`
- 差し色：琥珀色 `#F5A623`（非常灯、火花、モニターの光など、画面の1〜2か所だけ）
- 雰囲気：映画的、暗い、湿った工業施設、霧、逆光。ホラーだが流血は控えめ

## 4. Gemini に渡すプロンプト（英語の方が安定します）

### 案A：防衛線（おすすめ）
```
Cinematic wide banner, 2:1 aspect ratio, 2048x1024. A small squad of four armed survivors seen from behind, silhouetted, holding a barricaded doorway in a ruined industrial biotech facility at night. Beyond them, deep in thick fog, dozens of glowing eyes and the vague shapes of grotesque bio-engineered creatures approach. Amber emergency strobe lights (#F5A623) cut through the haze and rim-light the survivors; everything else is near-black blue-grey (#101318). The squad and the light source sit in the center-right of the frame; the left third is dark, empty fog, calm enough to put white text over. Important content stays inside the middle horizontal band (between 16% and 76% of the height). Gritty, moody, film still, shallow depth of field, volumetric light, subtle film grain. No text, no letters, no logos, no watermark, no user interface, no gore.
```

### 案B：波形（抽象・軽い）
```
Abstract cinematic banner, 2:1 aspect ratio, 2048x1024. A dark blue-grey background (#101318) with a glowing amber (#F5A623) waveform rising from left to right like a spawn-rate graph, made of thin vertical light bars, partly dissolving into sparks and smoke. Faint tactical grid lines and blurred silhouettes of monsters inside the smoke on the right side. Left third mostly empty and dark for text. Keep the main shapes inside the middle horizontal band (16%–76% of the height). Minimal, premium, high contrast, volumetric glow. No text, no numbers, no logos, no watermark, no user interface.
```

### 案C：廊下（奥行き）
```
Cinematic wide banner, 2:1 aspect ratio, 2048x1024. Long abandoned laboratory corridor with broken containment pods, wet floor reflecting a single flickering amber warning light (#F5A623) at the far end. A hulking monstrous silhouette stands in the light, partly hidden by drifting fog. Dark blue-grey palette (#101318), strong one-point perspective with the vanishing point on the right third of the frame. Left third dark and calm for white text overlay. Main subject inside the middle horizontal band (16%–76% of the height). Moody horror atmosphere, volumetric light, film still. No text, no logos, no watermark, no user interface, no gore.
```

### 生成後に頼む修正の例
- 「左側をもっと暗くして、主役を右に寄せて」
- 「琥珀色の光を1か所に絞って、全体の彩度を下げて」
- 「上下の端には大事なものを置かないで」

## 5. 権利の注意

- Killing Floor 2 の公式ロゴ、キャラクター、Zed のデザインをそのまま描かせないでください（Tripwire Interactive の著作物です）。プロンプトは「生物兵器の怪物」のような一般的な表現にしてあります。
- Gemini の利用規約で、生成した画像の商用・公開利用ができるかを確認してください。Workshop の説明やサーバーで公開する前提です。

## 6. 入れたあとの確認

1. 縮小した画像を `KFGame\Web\images\cdevolved\` に置く（`welcome-1.png` などの名前で上書きするか、`ImageURLs` に書く。サーバーの再起動は不要）。
2. ブラウザで `http://<サーバーのIP>:<WebAdminのポート>/cdguide/img/cdevolved/welcome-1.png` を開き、表示されるか確かめる。
3. ゲームでサーバーに入る。チャットに `!cdwelcome` と打てば、いつでも画面を開き直せます。
