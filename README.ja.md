# CD Evolved

[English](README.md) | **日本語** | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md) | [Русский](README.ru.md) | [Português (Brasil)](README.pt-BR.md) | [ไทย](README.th.md)

**Killing Floor 2** の Controlled Difficulty（CD）サーバー mod です。asapi 氏の [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) の機能を引き継いでいます。その元になったのは、Blackout 氏の元祖 [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) です。そこに、コマンドを打たずに操作できるメニュー、練習用の機能、スポーンサイクルの Tier 表、詳しい戦績、多言語対応を加えました。CD を作り、受け継いできた開発者の皆さんの仕事の上に成り立っています（[前任の開発者への感謝](#credits)）。

> **今の状態：0.9.0（正式公開の前）。** ソロとテスト用サーバーでは動いていますが、フルパーティーではまだ試していません。Steam ワークショップにもまだ出していません。

![ウェルカム画面](docs/images/welcome-ja.jpg)
*参加すると開くウェルカム画面*

## 加わったもの

**コマンドを覚えなくても遊べる**
- CD メニュー（`!cdm`）、各設定の説明が読める設定ページ（`!cdset`）、打つそばから候補が出るコマンドバー（`/`）。
- 8言語のウェルカム画面と、ゲーム内の初心者ガイド（`!cdh`）。
- 投票で選ぶ部屋プロファイルと、1行で共有できる設定コード。

**練習**
- 全滅しても、投票で同じ Wave をやり直せます（`!cdretry`）。1つの Wave を繰り返す練習もできます（`!cdpractice`）。
- 生きている Zed と次の分隊が見える練習用 HUD と、倒れる直前5秒間の記録。

**サイクルと自分のプレイを知る**
- すべてのスポーンサイクルを同じ基準で採点し、S〜D に分けています。KF2 本体の Hell on Earth とも比べられます。
- 試合後に、ダメージ・大型の処理・貢献度・パーク別の数字が出ます。Web ページで詳しく見返せます。
- ランキングと、週替わりの課題。やり直し・チート・練習・試合中の設定変更があった試合は、ランキングに入りません。

**サーバーの運営**
- WebAdmin で、試合の状況、設定、サイクル、記録、チャット、スケジュールを扱えます。
- 回線が切れても、戻れば武器と Dosh が返ってきます。枠も数分間は空けておきます。
- チャットの記録、禁止語、通報、ミュート、BAN。チャット翻訳と Discord への投稿も使えます（どちらも既定はオフ）。

**新しい遊び方**（最初の版。既定はオフ）
- **Labs**: Roguelite、Chaos、Boss Rush、Hardcore、Casual、Director と、その組み合わせ。
- **Training**: 好きな Zed を呼ぶ練習、全滅した場面の再挑戦、パークの認定試験。

マップ変更後の最初の Wave でゲームが落ちる問題も直しています。

| Tier 表 | 戦績（サンプルデータ） |
|---|---|
| ![スポーンサイクルの Tier 表](docs/images/tierlist.jpg) | ![戦績ページの試合](docs/images/stats.jpg) |

## 入れ方

**Steam ワークショップ：** まだありません。公開したら、ここにリンクを載せます。

**ソースから**（Windows。Killing Floor 2 本体と SDK が必要）：
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
そのあと：
- **ソロ：** `tools\CDEvolved-Solo.bat -Unpublished` を実行し、マップ・難易度・長さを選びます。
- **専用サーバー：** `tools\Make-Dist.ps1` で配布物を作り、Windows は `tools\New-CDServer.ps1 -ServerDir <フォルダ> -LocalPackage dist\package`、Linux は `tools/new-cdserver.sh --dir <フォルダ> --local-package dist/package` で設定します。参加する人にも同じファイルが必要です。

ゲームモードは `?Game=CDEvolved.CD_Survival`、設定ファイルは `KFCDEvolved.ini` です。Combined Edition の設定は引き継がれません。Combined Edition と同時には使わず、代わりに使ってください。

## ゲームに入ったら

| 打つもの | できること |
|---|---|
| `!cdm` | CD メニューを開く |
| `!cdh` | 初心者ガイドを読む |
| `!cdw` | ウェルカム画面をもう一度開く |
| `!mv` | マップに投票する |
| `/` | コマンドバーを開く |

## 言語
英語と日本語に対応しています。中国語（簡体・繁体）、韓国語、ロシア語、ポルトガル語（ブラジル）、タイ語は機械翻訳をもとにした下訳で、ネイティブの確認はまだです。直したほうがよい訳は、Issue か Pull Request で教えてください。

## 外部への送信
サーバーの管理者がチャット翻訳・Discord への投稿・記録サーバーを設定しない限り、外部のサーバーには何も送りません。試合の記録は、サーバーの中に JSON で残ります。

## 文書
- [機能の一覧](docs/FEATURES.md)、[今後の予定](docs/ROADMAP.md)、[構成](docs/ARCHITECTURE.md)、[Labs のルール](docs/LABS-RULES.md)
- [リファレンス](docs/REFERENCE.md)（英語）：機能・コマンド・設定の詳細、ビルド、配布
- Web のツール（Tier 表、サイクルの分析と編集、戦績、コマンド一覧）：`page/index.html` をブラウザで開く

<a id="credits"></a>
## 前任の開発者への感謝
CD Evolved は、長年にわたって Controlled Difficulty を作り、受け継いできた方々のおかげで成り立っています。前任の開発者の皆さんに、心から感謝します。

| 開発者 | 作ったもの | リンク |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — 元祖 | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — CD Evolved の土台 | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: タイ語訳 | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: 中国語訳 | [GitHub](https://github.com/zeno0207) |

Combined Edition には、次の mod のコードも使われています：[RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) & [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

スポーンサイクルを作った CD コミュニティの皆さんにも感謝します。サイクルには作者名を残してあります。集めた元：[Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## ライセンス
Combined Edition と同じ [GNU General Public License v3.0](LICENSE) です。CD Evolved は Combined Edition の改変版です。それより前の版のリポジトリには、ライセンスの記載がありません。著作権者、変更点、ほかの人の素材は [NOTICE.md](NOTICE.md) にまとめてあります。

Killing Floor 2 は Tripwire Interactive の作品です。CD Evolved は Tripwire Interactive が作ったものではなく、承認やサポートも受けていません。
