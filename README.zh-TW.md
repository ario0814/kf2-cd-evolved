# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | **繁體中文** | [한국어](README.ko.md) | [Русский](README.ru.md) | [Português (Brasil)](README.pt-BR.md) | [ไทย](README.th.md)

> 本頁由機器輔助翻譯，尚未經母語者校對。內容以英文版為準。

**Killing Floor 2** 的 Controlled Difficulty（CD）伺服器 mod。它繼承了 asapi 的 [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) 的功能，而後者以 Blackout 的原版 [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) 為基礎。在此之上，CD Evolved 加入了不必輸入聊天指令的選單、練習工具、生怪循環 Tier 表、詳細戰績和多語言支援。它建立在創造並延續 CD 的各位開發者的成果之上，詳見[致謝](#credits)。

> **目前狀態：0.9.0，尚未正式發布。** 單人模式和測試伺服器上可以運作，但尚未在滿員隊伍中測試。Steam 工作坊項目也還沒有上傳。

![加入伺服器時開啟的歡迎畫面](docs/images/welcome.jpg)
*加入伺服器時開啟的歡迎畫面*

## 新增內容

**不用記指令**
- CD 選單（`!cdm`）、說明每項設定的設定頁（`!cdset`），以及邊輸入邊提示的指令列（`/`）。
- 8 種語言的歡迎畫面和遊戲內新手指南（`!cdh`）。
- 以投票選擇的房間設定檔，以及一行即可分享的設定代碼。

**練習**
- 全滅後可投票重打同一波（`!cdretry`），也可以反覆練習某一波（`!cdpractice`）。
- 練習 HUD 顯示存活的 Zed 和接下來的小隊；死亡回顧顯示最後 5 秒受到的傷害。

**了解循環和自己的表現**
- 所有生怪循環以同一標準評分，分為 S 到 D，並可與 KF2 本身的 Hell on Earth 比較。
- 每場比賽後顯示傷害、大型 Zed 處理、貢獻度和各職業數據，也可以在網頁上詳細查看。
- 排行榜和每週挑戰。使用過重試、作弊、練習或中途改過設定的比賽不計入排行榜。

**管理伺服器**
- WebAdmin 頁面：即時狀態、設定、循環、紀錄、聊天紀錄和排程。
- 斷線的玩家重新加入後會拿回武器和 Dosh，名額也會保留幾分鐘。
- 聊天紀錄、禁用詞、檢舉、禁言和封鎖。聊天翻譯和 Discord 通知為選用功能，預設關閉。

**新的玩法（初版，預設關閉）**
- **Labs**: Roguelite、Chaos、Boss Rush、Hardcore、Casual、Director 及其組合。
- **Training**: 召喚想練習的 Zed、重打全滅場面，或參加職業認證考試。

同時修正了更換地圖後第一波時遊戲當機的問題。

| Tier 表 | 戰績（範例資料） |
|---|---|
| ![Tier 表](docs/images/tierlist.jpg) | ![戰績（範例資料）](docs/images/stats.jpg) |

## 安裝

**Steam 工作坊：** 尚未提供。發布後會在這裡放上連結。

**從原始碼建置** （Windows，需要 Killing Floor 2 及其 SDK）：
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
- **單人：** 執行 `tools\CDEvolved-Solo.bat -Unpublished`，選擇地圖、難度和長度。
- **專用伺服器：** 用 `tools\Make-Dist.ps1` 產生安裝包，然後在 Windows 上用 `tools\New-CDServer.ps1 -ServerDir <DIR> -LocalPackage dist\package`、在 Linux 上用 `tools/new-cdserver.sh --dir <DIR> --local-package dist/package` 進行設定。所有加入的玩家都需要相同的檔案。

遊戲模式為 `?Game=CDEvolved.CD_Survival`，設定檔為 `KFCDEvolved.ini`。不會沿用 Combined Edition 的設定。請用它代替 Combined Edition，不要同時使用。

## 進入遊戲後

| 輸入 | 作用 |
|---|---|
| `!cdm` | 開啟 CD 選單 |
| `!cdh` | 閱讀新手指南 |
| `!cdw` | 再次開啟歡迎畫面 |
| `!mv` | 投票選擇地圖 |
| `/` | 開啟指令列 |

## 語言
支援英語和日語。簡體中文、繁體中文、韓語、俄語、巴西葡萄牙語和泰語為機器輔助翻譯的草稿，尚未經母語者校對。歡迎透過 Issue 或 Pull Request 指正。

## 隱私
除非伺服器管理員啟用聊天翻譯、Discord 通知或設定紀錄伺服器，否則不會向外部伺服器傳送任何內容。比賽資料以 JSON 檔案保存在伺服器上。

## 文件
- [參考手冊](docs/REFERENCE.md) （英語）：全部功能、指令、設定，以及建置和散布
- [Features](docs/FEATURES.md), [Roadmap](docs/ROADMAP.md), [Architecture](docs/ARCHITECTURE.md), [Labs rules](docs/LABS-RULES.md) （日語）
- 網頁工具（Tier 表、循環分析與編輯、戰績、指令列表）：用瀏覽器開啟 `page/index.html`

<a id="credits"></a>
## 感謝前任開發者
CD Evolved 能夠存在，要歸功於多年來創造並延續 Controlled Difficulty 的各位開發者。在此衷心感謝：

| 開發者 | 作品 | 連結 |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — 原版 | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — CD Evolved 的基礎 | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: 泰語翻譯 | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: 中文翻譯 | [GitHub](https://github.com/zeno0207) |

Combined Edition 還使用了以下 mod 的程式碼：[RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) & [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

感謝編寫生怪循環的 CD 社群玩家。每個循環都保留了作者名，收集自：[Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## 授權
與 Combined Edition 相同，採用 [GNU General Public License v3.0](LICENSE)。CD Evolved 是 Combined Edition 的修改版。更早各版本的儲存庫沒有註明授權。著作權人、修改內容和他人的素材見 [NOTICE.md](NOTICE.md)。

Killing Floor 2 是 Tripwire Interactive 的作品。CD Evolved 並非由 Tripwire Interactive 製作、認可或支援。
