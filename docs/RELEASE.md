# 配布の手順（Steam Workshop）

CD Evolved は、ほかのスクリプト mod と同じく Steam Workshop で配る。サーバーは起動のたびに SteamCMD でアイテムを取り込み（4章）、入ってくるプレイヤーは Workshop から自動でダウンロードする。

## 1. 公開前に決めること・やること
- [ ] **GitHub Pages を有効にする**（リポジトリを公開にしたあと、`main` ブランチのルート）。`page/` が https://ario0814.github.io/kf2-cd-evolved/page/ で開けるようになる。ソロのウェルカム画面のガイドのボタン（`CD_GuideWeb.DEFAULT_SOLO_GUIDE`）と、Workshop の説明文の「Play solo」のリンクがここを指している。有効にしたら、`guide.html#solo` が開けることを確かめる。
- [ ] **ソースコードを公開する**（GPL-3.0 の条件）。リポジトリは https://github.com/ario0814/kf2-cd-evolved（`Make-Dist.ps1` の `-SourceUrl` の既定値）。Workshop のアイテムを公開する前に、このリポジトリを公開にする。URL は Workshop の説明文と、配布物の `SOURCE.txt` に入る。
  - 配布物は、コミットして push した状態から作る。`SOURCE.txt` にビルド元のコミット（とその URL）が入る。4つのパッケージフォルダに未コミット・未追跡の `.uc`・`.uci`・`.upk` があると `Make-Dist.ps1` は止まる（KFEditor はフォルダにある `.uc` を全部コンパイルするので、公開したソースと mod の中身が食い違う）。ほかの未コミットの変更と、push していないコミットは警告する。自分で試すだけなら `-DevOnly` で続けられるが、`workshop.txt` を作らないのでアップロードできない。
  - リリースごとにタグを付けて push する（例：`git tag v0.1.0` → `git push origin v0.1.0`）。
  - 配布物には `LICENSE.txt`（GPL-3.0 本文）、`NOTICE.txt`（著作権者、変更した旨と日付、ほかの人の素材）、`SOURCE.txt` が入る。中身は [NOTICE.md](../NOTICE.md)。
- [ ] **バージョン**：`CDEvolved/CD_BuildInfo.uci` の `CD_VERSION`（今は 0.10.0。版の付け方は下の「バージョン」）と `CD_AUTHOR_TIMESTAMP`。
- [ ] **説明文**：`config/workshop/description.txt`（BBCode）。英語だけで書く（ほかの言語は GitHub の README）。Steam の上限は 8000 **バイト**（日本語は1文字3バイト）。ダブルクォート `"` は使えない（アップロードツールが `"` で区切って読むため）。`{{VERSION}}` と `{{SOURCE_URL}}` は自動で埋まる。
- [ ] **プレビュー画像**：`config/workshop/preview.jpg`（1280×720、1MB 未満。Steam の枠は 16:9）。作り直すときは `python tools/Make-WorkshopPreview.py config/workshop/preview.jpg`。
- [ ] **翻訳**：韓国語・繁体字中国語・ロシア語は AI の下訳。説明文にもそう書いてある。
- [ ] **複数人でのテスト**：ROADMAP の「未確認」を参照。

## バージョン
- 形式は `MAJOR.MINOR.PATCH`。不具合の修正は PATCH、機能の追加は MINOR、ini や試合 JSON の互換を壊す変更は MAJOR を上げる。テスト用サーバーに入れる版は `1.3.0-beta.1` のように印を付ける。
- 予定：`v0.9.0` は Classic / Labs / Training の拡張に入る前の基準点（2026-12-23）。`v1.0.0` は複数人のテストを通った Workshop の初公開版。拡張は `v1.1.0`（共通基盤）から MINOR を上げていく。
- **版は3つに分ける**（2026-12-23 決定）。
  | 版 | 場所 | 上げるとき |
  |---|---|---|
  | mod の版 | `CD_BuildInfo.uci` の `CD_VERSION`、git のタグ `vX.Y.Z` | リリースごと |
  | 試合 JSON の版 | 試合 JSON の `version`（今は 2） | キーの意味や形を変えるとき。キーを足すだけなら上げない |
  | ゲームルールの版 | Labs のテンプレートごと（`roguelite-r1` など）。Classic のランキングの判定はルール版 `rk`（v1.0.0 から 2） | 数値やルールを変えるとき。版が違う記録は混ぜて集計しない |
- 開発の順番：Classic を v1.0.0 として仕上げ（複数人での検証、安定性と負荷の確認）、そのあと Labs と Training を段階的に足す（[ROADMAP.md](ROADMAP.md) の K 節、[ARCHITECTURE.md](ARCHITECTURE.md)）。**Workshop への正式な公開は、最終確認のあとに行う。**
- 前の版に戻すときは `git checkout v0.9.0`（タグ）。

## 2. 配布物を作る
```powershell
.\tools\Make-Dist.ps1 -Build
```

マップも入れるときは `-MapDir <Cook 済みの .kfm があるフォルダ>` を付ける。`package\BrewedPC\Maps` にコピーし、SHA-256 を `SOURCE.txt` に書く。説明文に `KF-CD…` のマップ名があるのに入っていないときは止まる。`-OutDir <フォルダ>` を付けると、`dist` に触らず別の場所に作る（試すとき用）。

`dist\`（git 管理外）に次ができる。アップロードはしない。
- `dist\package\`：Workshop アイテムの中身
  - `BrewedPC\`：`CDEvolvedUI.u`、`CDEvolvedCycles.u`、`CDEvolved.u`、`CDEvolvedContent.u`、`CombinedSound.upk`
  - `Localization\<言語>\`：`CDEvolved.<拡張子>`、`CDEvolvedContent.<拡張子>`（`CDEvolvedWeb.*` はビルドで `CD_WebDict.uc` に取り込まれるので入れない）
  - `LICENSE.txt`、`SOURCE.txt`
- `dist\workshop.txt`：アップロードツールの設定（タイトル、説明文、プレビュー画像、タグ `GameModes`、中身のフォルダ）
- `dist\preview.jpg`
- `dist\CDEvolved-Solo.zip`：ソロの起動ツール（中身は `dist\solo\`）。GitHub のリリースに付ける

スクリプトは、ソースがビルドより新しいとき（ビルドし忘れ）と、説明文にダブルクォートがあるときに止まる。

## 3. アップロード（公開にあたる操作）
Steam を起動し、KF2 を持っているアカウントでログインした状態で：
```powershell
Copy-Item .\dist\workshop.txt "$([Environment]::GetFolderPath('MyDocuments'))\My Games\KillingFloor2\cde-workshop.txt"
& 'D:\SteamLibrary\steamapps\common\killingfloor2\Binaries\WorkshopUserTool.exe' 'cde-workshop.txt'
```
- 設定ファイルは `ドキュメント\My Games\KillingFloor2` に置き、名前だけを渡す（ツールはそのフォルダの中しか見ない）。
- 成功すると「Successfully uploaded workshop file to Steam」と出る。アイテムは Steam の「Killing Floor 2 → コミュニティハブ → ワークショップ → あなたのワークショップファイル」にある。
- **公開範囲**：最初のアップロードは「非公開」で作られた（2026-12-24 に確認）。Steam でアイテムのページを開き、「公開設定変更」から切り替える。**更新のたびに確かめて、「公開」に戻す**（0.9.1 の更新のあと、アイテムがほかの人から見えなくなった。2026-12-24）。見えない間は、サーバーもプレイヤーも新しく取り込めない。アイテムは https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189 。
- **更新**：ツールには既存アイテムを更新する処理がある。同じタイトルで再アップロードすると、同じアイテムが更新される（0.9.1 で確認。Steam の `logs\workshop_log.txt` にアイテムの番号が出る）。
- Steam ワークショップの利用規約への同意を求められたら、本人が Steam 上で同意する。

## 4. サーバーでの使い方
`PCServer-KFEngine.ini`：
```ini
[IpDrv.TcpNetDriver]
DownloadManagers=OnlineSubsystemSteamworks.SteamWorkshopDownload

[OnlineSubsystemSteamworks.KFWorkshopSteamworks]
ServerSubscribedWorkshopItems=3862165189
```
**この設定だけではサーバーに入らない**（2026-12-24 に Windows と Linux で確認）。KF2 サーバーは設定を読むが、Steam から `Access Denied` が返り、ダウンロードが始まらない。SteamCMD で、サーバーが見に行く場所へ先に入れておくと読み込む：
```
steamcmd +force_install_dir <サーバー>/Binaries/Win64 +login anonymous +workshop_download_item 232090 3862165189 +quit
```
サーバーは中身を `KFGame/Cache/3862165189` にコピーし、古くなっても使い続ける。更新したら、このフォルダを消してから起動する。下の設置スクリプトは、ここまでを起動のたびに自動で行う。プレイヤーのほうは、参加すると Workshop から自動で入る（Steam から普通に起動したゲームで確認）。

起動：`KF-<マップ>?Game=CDEvolved.CD_Survival`。設定は `KFCDEvolved.ini`。Combined Edition の設定は引き継がれない。

上の設定と WebAdmin の有効化・管理パスワード・起動用のファイルは、`tools/New-CDServer.ps1` でまとめて用意できる：
```powershell
.\tools\New-CDServer.ps1 -ServerDir C:\kf2server -WorkshopId 3862165189 -ServerName 'CD Evolved'
```
- サーバーを一度も起動していなければ、設定ファイルを作るために一度だけ起動して止める。
- 管理パスワードは新しく作り、`<ServerDir>\CDEvolved-1-admin.txt` に保存する（ユーザー名は Admin）。
- `Start-CDEvolved-1.cmd` で起動する。ポートはゲーム 7777（UDP）、クエリ 27015（UDP）、WebAdmin 8080（TCP）。
- 同じ PC で2つ目以降は `-Instance 2` など。設定フォルダ（`KFGame\Config\CDEvolved-2`）とポート（7778 / 27016 / 8081）が分かれる。
- Workshop に上げる前に試すときは、`-WorkshopId` の代わりに `-LocalPackage .\dist\package`（`Make-Dist.ps1` で作る）。この場合はプレイヤーにも同じファイルが要る。
- ウェルカム画面の画像3枚（`config\web\images\cdevolved\welcome-1.png`〜`3.png`）を、サーバーの `KFGame\Web\images\cdevolved\` にコピーする。Workshop のアイテムには Web のファイルを入れられないため。手で用意するサーバーでは、`dist\server\Web` の中身を `KFGame\Web` にコピーする。

### Linux のサーバー（VPS など）
`tools/new-cdserver.sh` が同じことを Linux で行う（`Make-Dist.ps1` が `dist/server/` に Web の画像と一緒にコピーするので、`dist/server` をサーバーに送って使う）。サーバーを動かすユーザー（root 以外）で実行する。
```bash
sudo apt install python3 curl lib32gcc-s1 lib32stdc++6      # SteamCMD に 32 ビットのライブラリが要る
./new-cdserver.sh --dir ~/kf2server --install --workshop-id 3862165189 --name 'CD Evolved'
./new-cdserver.sh --dir ~/kf2server --mode vanilla --instance 2 --name 'KF2 HoE' --difficulty 3
```
- `--install`：SteamCMD（なければ `~/steamcmd` に Valve の公式版を取ってくる）で KF2 サーバーを入れる・更新する（初回は約30GB）。
- `--mode vanilla`：mod なしの KF2 Survival。CD と同じインストールを使い、設定フォルダ（`KFGame/Config/Vanilla-2`）とポートだけ分ける。CD と違うインスタンス番号にする。
- 設定ファイルは `LinuxServer-KFGame.ini`・`LinuxServer-KFEngine.ini`・`KFWeb.ini`。行末はファイルのまま、サーバー名に日本語などがあれば、KF2 が読める UTF-16LE（BOM 付き）で書く。
- Workshop を使うとき、起動スクリプトが SteamCMD でアイテムを取り込む・更新する。`steamclient.so` は替えない（SteamCMD の新しいものに替えると、サーバーが起動時に落ちた。2026-12-24）。以前の版のスクリプトが作ったリンクは元に戻す。
- `--takeover off`（既定）：空のサーバーをマッチメイキングが別の難易度・長さで使う「テイクオーバー」を止める（`bUsedForTakeover=FALSE`）。`on` で許す。
- 管理パスワードは `<dir>/<CDEvolved|Vanilla>-<n>-admin.txt`（本人だけ読める）。起動は `start-cdevolved-1.sh` など。
- `kf2-cdevolved-1.service`（systemd）も書く。`--systemd` を付けて sudo で実行すると登録し、マシンの起動時に立ち上げ、落ちたら15秒後に再起動する。`--ufw` で ufw のポートも開ける。VPS のパケットフィルターは別に開ける。

## 5. 公開後
- GitHub にリリースを作り、起動ツールとオーバーレイ（コミットして push したあとに `Overlay\package.ps1` で作る `Overlay\dist\CDEvolved-Overlay.zip`）を付ける。README は `releases/latest/download/CDEvolved-Overlay.zip` も指している。サイトの「ソロで遊ぶ」と README は `releases/latest/download/CDEvolved-Solo.zip` を指しているので、**どのリリースにも同じ名前で付ける**（付け忘れるとリンクが切れる）。プレリリースにすると `latest` にならない。
  ```powershell
  gh release create vX.Y.Z dist\CDEvolved-Solo.zip Overlay\dist\CDEvolved-Overlay.zip Overlay\dist\CDEvolved-Overlay.zip.sha256 --title 'CD Evolved X.Y.Z (beta)' --notes-file <変更点のファイル>
  ```
- 公開範囲を「公開」に切り替える。
- 説明文を変えたら、Steam のアイテムのページにも反映する（`config/workshop/description.txt` とずれないようにする）。
