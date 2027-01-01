# CD Evolved

[English](README.md) | **日本語** | [Français](README.fr.md) | [Italiano](README.it.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Polski](README.pl.md) | [Português (Brasil)](README.pt-BR.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md)

**Killing Floor 2** の Controlled Difficulty（CD）サーバー mod です。asapi 氏の [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) の機能を引き継いでいます。その元になったのは、Blackout 氏の元祖 [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) です。そこに、コマンドを打たずに操作できるメニュー、練習用の機能、スポーンサイクルの Tier 表、詳しい戦績、多言語対応を加えました。CD を作り、受け継いできた開発者の皆さんの仕事の上に成り立っています（[前任の開発者への感謝](#credits)）。

> **今の状態：0.12.1（ベータ版）。** ソロとテスト用サーバーでは動いていますが、フルパーティーではまだ試していません。

![ウェルカム画面](docs/images/welcome-ja.jpg)
*参加すると開くウェルカム画面*

## 設計方針
CD Evolved は1つの mod で、遊び方を3つのファミリーに分けています。サーバーは、そのうちの1つで動きます。

| ファミリー | 内容 | ランキング |
|---|---|---|
| **Classic**（既定） | これまでどおりの Controlled Difficulty | 公式ランキング |
| **Labs** | 新しいルールを試す場。ルールごとにテンプレートがある | テンプレートごとの専用ランキング（Casual と Custom Labs は対象外） |
| **Training** | 練習と認定試験 | 対象外 |

- **Classic を第一に。** Labs と Training は、管理者が選んだときだけ動きます。選ばなければ、試合はいつもの CD です。
- **コマンドでも、ボタンでも。** チャットコマンドはそのまま使えます。コマンドが必要だった操作には、説明付きのメニューも用意しました。
- **難しさを数字で。** すべてのスポーンサイクルを同じ方法で採点するので、サイクルどうしを比べられます。
- **公平な記録。** やり直し・チート・練習・試合中の設定変更があった試合はランキングに入れず、その理由も表示します。
- **データはサーバーの中に。** 管理者が設定しない限り、外部には何も送りません。
- **見た目をそろえる。** ゲーム内もブラウザも、暗い色のパネルと琥珀色1色のデザインです。

## 機能

### メニューと案内
- **CD メニュー**（`!cdm`）。すべての設定に説明が付いた**設定ページ**（`!cdset`）、投票・トレーダー・準備完了などの**操作ページ**（`!cdact`）、全コマンドを探して実行できるページがあります。
- **コマンドバー**（`/`）：打つそばからコマンドと値の候補が出て、打ち間違いも拾います。チャット欄では、上下キーで前に打った内容を呼び出せます。
- **ウェルカム画面**（`!cdw`）と、ゲーム内で読める**初心者ガイド**（`!cdh`）。
- 投票で選ぶ**部屋プロファイル**（`!cdprofile`）と、設定一式を1行で共有できる**設定コード**（`!cdcode`、`!cdload`）。
- **マップ投票**（`!mv`）：そのサーバーでの勝率、平均到達 Wave、全滅の多い Wave がマップごとに出ます。

### CD Evolved に内包するコマンドオーバーレイ（Windows 用、ベータ）
CD Evolved 専用の小さな Windows アプリです。ゲーム中に `F10` を押して一覧からコマンドを選ぶと、アプリがゲームに入力します。

- **覚えることはありません**：したいことの言葉で検索でき、説明と例が付いています。お気に入り、履歴、設定のプリセット、サイクルの比較もあります。
- **確定は自分で**：ゲームに入った文字を確かめて Enter を押します。設定をオンにすると Enter も任せられますが、設定の変更と管理用のコマンドは自動では確定しません。
- **[ダウンロード](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)** して zip を展開し、`CDOverlay.exe` を起動します。KF2 は「ボーダレス」にします。Workshop のアイテムには Windows アプリを入れられないため、別のダウンロードです。画面は mod と同じ12言語に対応し、ソースコードは [`Overlay/`](Overlay/README.md) にあります。
- **使う前に**：キー入力を送るだけで、ゲームのメモリは読まず、ファイルも変えず、通信もしません。Steam の利用規約はマクロなどの自動操作を禁じており、このアプリは Valve や Tripwire が認めたものではありません。アカウントに影響がないとは保証できません。電子署名がないため、Windows の警告が出ることがあります。

![コマンドオーバーレイ](docs/images/overlay-ja.jpg)

### 練習
- **Wave のやり直し**（`!cdretry`）：全滅したら、投票で同じ Wave をやり直せます。武器と Dosh も Wave の始めに戻ります。
- **練習モード**（`!cdpractice`）：1つの Wave を繰り返します。番号を省くと、そのサーバーで全滅が一番多い Wave を選びます。
- **練習用 HUD**：生きている Zed、大型の数、次に湧く分隊が見えます。
- **デスリキャップ**：倒れる直前5秒間に、何から攻撃を受けたかが分かります。

### スポーンサイクルと難易度
- すべてのサイクルに S〜D の **Tier とスコア**。KF2 本体の Hell on Earth とも比べられます（`!cdscore`）。
- **そのサーバーでの実績**：サイクルごとの試合数、勝率、死亡数、プレイヤーの評価（`!cdrate`）。
- **自作サイクル**を再コンパイルなしで追加できます。Web のエディターは、編集するそばから採点します。
- **自動の難易度調整**（既定はオフ）：Adaptive はチームの状態に合わせ、Progressive は Wave ごとに難しくなります。シードからサイクルを自動で作ることもできます。
- **部屋のルール**：ヘッドショットのみ、ZED タイムなし、Zed の速さとダメージ、複数のボス、Zed の置き換え、1種類だけの Wave、湧き場所の調整。

### 戦績と分析
- **試合のあと**：受けたダメージ、大型の処理、Wave ごとの推移、武器、Dosh、4軸（処理・大型・支援・生存）の貢献度が出ます。貢献度はパークの基準と比べた値です。コマンドーとフィールドメディックには、専用の数字もあります。
- **全滅の原因**：時系列の出来事と推定される原因、一番押されていた方向を示します。
- **Web で**：ヒートマップ、2D リプレイ、似た試合との Wave ごとの比較、マップごとの攻略状況、次に練習することを提案するコーチ。コーチは AI ではなく、決まったルールで判定します。
- **ランキング**（`!cdlb`）、**週替わりの課題**（`!cdweekly`）、**バッジ**（`!cdbadges`）。

| Tier 表 | 戦績（サンプルデータ） |
|---|---|
| ![スポーンサイクルの Tier 表](docs/images/tierlist.jpg) | ![戦績ページの試合](docs/images/stats.jpg) |

### チームと部屋の管理
- トレーダー中の**チームの Dosh**：買う予定の武器に対して、だれが足りず、だれに余りがあるかが分かります。チーム HUD と観戦用 HUD もあります。
- **入り直し**：回線が切れても、戻れば武器・アーマー・Dosh が返ってきます。枠は数分間空けておき、その間に来た人は順番待ちになります。
- **チャットの記録**、禁止語、通報（`!cdreport`）、ミュート、キック、BAN。

### Labs（最初の版）
数字は仮のもので、実際に遊びながら調整します。

| テンプレート | ルール |
|---|---|
| **Roguelite** | トレーダーのたびに、3枚の強化から1枚を選ぶ |
| **Chaos** | Wave ごとに、予告付きのイベントが1つ（大型の侵攻、Zed の加速、賞金首） |
| **Boss Rush** | ボス5体と順番に戦う。間にトレーダーがある |
| **Hardcore**、**Extreme Hardcore** | 死亡後の復帰が少ないか、ない。Dosh は少なく、弾は高く、トレーダーは短い |
| **Casual** | 負けた Wave を、1試合に2回までチームでやり直せる |
| **Director** | チームの状態に合わせて、湧く速さに波ができる |
| **Custom Labs** | 管理者が許可した2つのテンプレートの組み合わせ |

### Training（最初の版）
- **自由練習**（`L` キーか `!cdtrain`）：ボタンを1つ押すと、Zed がくり返し出てきます。1回ごとに、時間・命中率・ヘッドショット・受けたダメージからスコアが出て、自己ベストと上達が画面で分かります。
- **パーク別コース**：10パークそれぞれに3段階あり、武器は貸し出されます。6回のうち5回倒しきれば合格です。終わると自分の武器が戻ります。
- **全滅場面の再挑戦**：チームが倒れる約25秒前から始められます。完全な再現ではなく、近い状況を作ります。
- **パークの認定試験**：内容の決まった課題で、Bronze〜Master のグレードが付きます。今はガンスリンガー、シャープシューター、SWAT の3つです。

#### CD Evolved に内包する練習専用マップ
`KF-CDTrainingCenter` は、CD Evolved の練習機能のためだけに作った専用マップです。単独のアイテムではなく、CD Evolved の Workshop アイテムに入っています。mod をサブスクライブすれば、マップも一緒に入ります。

- **ひとりで開いて準備完了を押すと**、練習の画面がひとりでに開きます。[ソロで遊ぶ](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo)のページから、コンソールを使わずに始められます。入っているかを確かめ、ダウンロードを待ち、デスクトップにショートカットも作る [Windows 用の起動ツール](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip)もあります。
- **部屋**は、大型処理、射撃場、近接、通路の4種類です。床に距離の目盛りが出ます。
- **サーバー**にも mod と一緒に入りますが、管理者が足さない限り、マップ投票には出ません。
- マップのファイルはこのリポジトリにはなく、GPL の対象でもありません。[利用条件](NOTICE.md)をご覧ください。

![練習専用マップ。床に距離の目盛りが出る](docs/images/practice-map.jpg)

### WebAdmin の刷新
KF2 の WebAdmin に、新しい管理画面（`/ServerAdmin/cde/v2/`）を加えました。以前の CD のページは長く、あちこちに分かれ、探しにくかったので、一から作り直しました。

- **ダッシュボード**：試合の状況、プレイヤー、サーバーの負荷、よく使う操作が1画面に収まります。
- **ゲーム設定**：設定の名前と説明が主役で、ini のキーは脇に添えています。検索、既定値と違う設定の絞り込み、変更のまとめての適用ができます。
- **サイクル・部屋プロファイル・ゲームモード・スケジュール**：Tier からサイクルを選び、Classic・Labs・Training を切り替え、曜日と時間帯でプロファイルを変えられます。
- **サーバー**：機能のオン/オフ、言語ごとのウェルカム画面の編集、だれが何を変えたかの履歴と復元。
- スマホでも使え、12言語に対応しています。プレイヤー、BAN、チャット、マップ投票、記録、KF2 本体のサーバー設定まで、すべてこの画面で扱えます。管理者ごとの権限は今までどおり効きます。以前の画面には、メニューの一番下の切り替えから戻れます。

| ゲーム設定（英語表示） | ゲームモード（英語表示） |
|---|---|
| ![新しい WebAdmin のゲーム設定](docs/images/admin-settings.jpg) | ![新しい WebAdmin のゲームモード](docs/images/admin-modes.jpg) |

### サーバーの運用
- Windows と Linux の**設置スクリプト**と、ソロ用の起動ツール。
- 止まったり固まったりしたサーバーを再起動する**見張り**。クラッシュ報告からは個人情報を除きます。Windows では、だれも遊んでいないときに Workshop の更新を入れて再起動もできます。
- かみ合わない値を見つける**設定のチェック**（`!cdcheck`）と、元に戻せる**変更履歴**（`!cdhistory`）。
- **使えるパークを選べます**。標準はいつもの6つで、WebAdmin か `!cdperks` で Berserker、Demolitionist、Firebug、Survivalist を足せます。ソロの練習では、いつでも10種類すべてを使えます。
- **複数のサーバーを1画面**で確認できる画面、JSON の状態 API、クリアと再起動の Discord 通知。

### 直した不具合
- マップ変更後の最初の Wave でゲームが落ちる。
- オン/オフの設定がゲームの言語で保存され、英語のサーバーで読めない。
- メニューの操作が、専用サーバーに届かないことがある。

## 入れ方

**Steam ワークショップ：** [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189) をサブスクライブします。専用サーバーは、Windows では `tools\New-CDServer.ps1 -ServerDir <フォルダ> -WorkshopId 3862165189`、Linux では `tools/new-cdserver.sh --dir <フォルダ> --workshop-id 3862165189` で設定します。サーバーは起動のたびに SteamCMD で mod を取り込み、参加する人には自動でダウンロードされます。`ServerSubscribedWorkshopItems=3862165189` を手で書くだけでは足りません。試した範囲では、KF2 のサーバーは自分でアイテムをダウンロードできませんでした。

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

## 言語と翻訳
- **12言語に対応**：日本語、英語、フランス語、イタリア語、ドイツ語、スペイン語（スペイン）、ポーランド語、ポルトガル語（ブラジル）、ロシア語、中国語（簡体字・繁体字）、韓国語。ゲーム内のメニューとメッセージ、ウェルカム画面、初心者ガイド、WebAdmin（KF2 本体のページも含む）、Web ツール、コマンド overlay のすべてで使えます。
- **それぞれの言語で表示。** ゲーム内は KF2 の言語、ウェルカム画面は画面内で選んだ言語、Web ページはブラウザの言語に合わせます。
- **チャットの自動翻訳**（既定はオフ）：言語の違うプレイヤーがいると、それぞれの言語の訳も届きます。日本語・英語・韓国語の人がいる部屋で日本語で話すと、ほかの2人には英語訳と韓国語訳が出ます。翻訳サービスは MyMemory、Google Cloud Translation、Azure Translator から管理者が選び、プレイヤーは自分の分をオフにできます。オンの間は、チャットの文がそのサービスに送られます。
- **翻訳の状態**：英語と日本語は手入れを続けています。ほかの10言語は機械翻訳をもとにした下訳で、ネイティブの確認はまだです。直したほうがよい訳は、Issue か Pull Request で教えてください。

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
Combined Edition と同じ [GNU General Public License v3.0](LICENSE) です。CD Evolved は Combined Edition の改変版です。それより前の版のリポジトリには、ライセンスの記載がありません。著作権者、変更点、ほかの人の素材は [NOTICE.md](NOTICE.md) にまとめてあります。Workshop のアイテムに入っている練習専用マップは GPL の対象ではなく、別の条件です（これも NOTICE.md にあります）。

Killing Floor 2 は Tripwire Interactive の作品です。CD Evolved は Tripwire Interactive が作ったものではなく、承認やサポートも受けていません。
