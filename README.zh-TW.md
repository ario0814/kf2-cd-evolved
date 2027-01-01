# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [Français](README.fr.md) | [Italiano](README.it.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Polski](README.pl.md) | [Português (Brasil)](README.pt-BR.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | **繁體中文** | [한국어](README.ko.md)

> 本頁由機器輔助翻譯，尚未經母語者校對。內容以英文版為準。

**Killing Floor 2** 的 Controlled Difficulty（CD）伺服器 mod。它繼承了 asapi 的 [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) 的功能，而後者以 Blackout 的原版 [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) 為基礎。在此之上，CD Evolved 加入了不必輸入聊天指令的選單、練習工具、生怪循環 Tier 表、詳細戰績和多語言支援。它建立在創造並延續 CD 的各位開發者的成果之上，詳見[致謝](#credits)。

> **目前狀態：0.12.0，測試版。** 單人模式和測試伺服器上可以運作，但尚未在滿員隊伍中測試。

![加入伺服器時開啟的歡迎畫面](docs/images/welcome.jpg)
*加入伺服器時開啟的歡迎畫面*

## 設計方針
CD Evolved 是一個 mod，玩法分為三個系列。一個伺服器執行其中之一。

| 系列 | 內容 | 排行榜 |
|---|---|---|
| **Classic**（預設） | 你熟悉的 Controlled Difficulty | 官方排行榜 |
| **Labs** | 嘗試新規則，每種規則是一個範本 | 每個範本有自己的排行榜（Casual 和 Custom Labs 除外） |
| **Training** | 練習與考核 | 不計入排行 |

- **Classic 優先。** Labs 和 Training 只有在管理員選擇後才會執行；不選時，比賽就是原來的 CD。
- **指令和按鈕都能用。** 聊天指令照常可用，以前必須輸入指令的操作現在也有附說明的選單。
- **用數字表示難度。** 所有生怪循環都用同一種方法評分，可以互相比較。
- **公平的記錄。** 用過重試、作弊、練習或中途改過設定的比賽不計入排行，並會顯示原因。
- **資料留在你的伺服器上。** 除非管理員設定，否則不會向外傳送任何內容。
- **一致的外觀。** 遊戲內和瀏覽器中都是深色面板加一種琥珀色。

## 功能

### 選單與指引
- **CD 選單**（`!cdm`）：附說明的**設定頁**（`!cdset`）、用於投票、商人和準備的**操作頁**（`!cdact`），以及可搜尋並執行所有指令的頁面。
- **指令列**（`/`）：輸入時提示指令和數值，也能辨識拼字錯誤。在聊天欄中，按上下鍵可叫出之前輸入過的內容。
- **歡迎畫面**（`!cdw`）和遊戲內的**新手指南**（`!cdh`）。
- 透過投票選擇的**房間設定檔**（`!cdprofile`），以及用一行文字分享整套設定的**設定代碼**（`!cdcode`、`!cdload`）。
- **地圖投票**（`!mv`）：顯示每張地圖在本伺服器的勝率、平均到達波次和最常團滅的波次。

### CD Evolved 內建的指令懸浮視窗（Windows，測試版）
CD Evolved 專用的 Windows 小程式：在遊戲中按 `F10`，從清單選擇指令，程式會替你輸入到遊戲裡。

- **不必背指令**：可依用途搜尋，並附有說明和範例。還有收藏、歷史記錄、設定預設組和生怪循環比較。
- **由你確認**：檢查遊戲中的文字後按 Enter。也可以開啟自動按 Enter，但變更設定和管理指令一律需要手動確認。
- **[下載](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)**，解壓縮 zip 後執行 `CDOverlay.exe`，並將 KF2 設為無邊框視窗。Workshop 物品無法包含 Windows 程式，因此需要另外下載。介面支援與 mod 相同的 12 種語言，原始碼在 [`Overlay/`](Overlay/README.md)。
- **使用前請注意**：它只送出按鍵，不讀取遊戲記憶體、不修改檔案，也不連線。Steam 的協議禁止巨集等自動化操作，本程式未獲 Valve 或 Tripwire 認可，無法保證帳號不受影響。程式沒有數位簽章，Windows 可能會顯示警告。

![指令懸浮視窗](docs/images/overlay.jpg)

### 練習
- **重打波次**（`!cdretry`）：團滅後可投票重打同一波，武器和 Dosh 恢復到該波開始時。
- **練習模式**（`!cdpractice`）：反覆打同一波。不寫波次時，會選擇本伺服器團滅最多的一波。
- **練習 HUD**：顯示存活的 Zed、大型 Zed 數量和接下來的小隊。
- **死亡回顧**：顯示倒下前最後 5 秒受到了哪些攻擊。

### 生怪循環與難度
- 每個循環都有從 S 到 D 的 **Tier 和分數**，並與 KF2 內建的 Hell on Earth 對照（`!cdscore`）。
- **本伺服器的實際結果**：每個循環的場數、勝率、死亡數和玩家評分（`!cdrate`）。
- 不必重新編譯即可加入**自製循環**，網頁編輯器會邊編輯邊評分。
- **自動難度**（預設關閉）：Adaptive 隨隊伍狀況變化，Progressive 每波變難。也可以用種子自動產生循環。
- **房間規則**：僅爆頭有效、無 ZED 時間、Zed 速度與傷害、多個 Boss、替換 Zed、單一 Zed 波次、生怪位置。

### 戰績與分析
- **比賽結束後**：受到的傷害、大型 Zed 處理、每波走勢、武器、Dosh，以及按四個面向（清怪、大型、支援、生存）與職業標準比較的貢獻度。突擊兵和戰地醫生還有專屬數據。
- **團滅原因**：按時間列出事件和可能的原因，並指出壓力最大的方向。
- **網頁上**：熱力圖、2D 重播、與相似比賽的逐波比較、各地圖進度，以及建議下一步練什麼的教練。教練使用固定規則，不是 AI。
- **排行榜**（`!cdlb`）、**每週挑戰**（`!cdweekly`）和**徽章**（`!cdbadges`）。

| Tier 表 | 戰績（範例資料） |
|---|---|
| ![生怪循環 Tier 表](docs/images/tierlist.jpg) | ![戰績頁面中的一場比賽](docs/images/stats.jpg) |

### 隊伍與管理
- 商人時間的**隊伍 Dosh**：依各自計畫購買的武器，顯示誰不夠、誰有剩餘。另有隊伍 HUD 和觀戰 HUD。
- **重新加入**：斷線的玩家回來後可取回武器、護甲和 Dosh。位置會保留幾分鐘，其他人排隊等候。
- **聊天記錄**、禁用詞、檢舉（`!cdreport`）、禁言、踢出和封鎖。

### Labs（初版）
數值是暫定的，會根據實際遊玩調整。

| 範本 | 規則 |
|---|---|
| **Roguelite** | 每次商人時間從三個強化中選一個 |
| **Chaos** | 每波一個預告過的事件：大型 Zed、Zed 加速或懸賞 |
| **Boss Rush** | 連續五個 Boss，中間有商人 |
| **Hardcore**、**Extreme Hardcore** | 死後復活次數很少或沒有，Dosh 更少，彈藥更貴，商人時間更短 |
| **Casual** | 隊伍可以重打失敗的波次，每場兩次 |
| **Director** | 生怪節奏隨隊伍狀況起伏 |
| **Custom Labs** | 管理員允許的兩個範本的組合 |

### Training（初版）
- **自由練習**（`L` 鍵或 `!cdtrain`）：按一個按鈕，Zed 就會反覆出現。每次根據用時、命中率、爆頭和承受傷害給出得分，視窗會顯示你的最佳成績和進步。
- **每個職業的課程**：十個職業各有三個級別，武器可借用。6 次中成功 5 次即為合格，結束後會歸還您自己的武器。
- **重打團滅場面**：從隊伍倒下前約 25 秒開始。情況相近，但不是完全重現。
- **職業考核**：內容固定的課題，評級從 Bronze 到 Master。目前有槍手、神槍手和 SWAT。

#### CD Evolved 內建的練習專用地圖
`KF-CDTrainingCenter` 是專為 CD Evolved 的練習功能製作的地圖。它不是單獨的物品，而是包含在 CD Evolved 的 Workshop 物品中：訂閱本 mod 即可取得地圖。

- **單人開啟，在大廳按下準備後**，練習視窗會自動開啟。可從 [Play solo](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo) 頁面開始，不需要主控台。還有一個 [Windows 啟動工具](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip)，可檢查安裝、等待下載並建立桌面捷徑。
- **房間**包括大型 Zed、射擊場、近戰和通道，地面上標有距離。
- **伺服器**會隨 mod 一起取得該地圖，但除非管理員加入，否則不會出現在地圖投票中。
- 地圖檔案不在本儲存庫中，也不適用 GPL。請參閱[使用條款](NOTICE.md)。

![練習專用地圖，地面上標有距離](docs/images/practice-map.jpg)

### 重新設計的 WebAdmin
KF2 的 WebAdmin 新增了管理介面（`/ServerAdmin/cde/v2/`）。以前的 CD 頁面又長又分散，難以尋找，所以從頭重新設計。

- **儀表板**：在一個畫面中顯示比賽、玩家、伺服器負載和常用操作。
- **遊戲設定**：以名稱和說明為主，ini 鍵名為輔。可以搜尋、只看非預設的設定，並一次套用所有變更。
- **循環、房間設定檔、遊戲模式和排程**：依 Tier 選循環，切換 Classic、Labs 或 Training，並按星期和時段更換設定檔。
- **伺服器**：開關各項功能，編輯各語言的歡迎畫面，查看誰改了什麼並可還原。
- 可在手機上使用，支援 12 種語言。玩家、封鎖、聊天、地圖投票、記錄以及 KF2 本身的伺服器設定都在這裡，管理員權限與以前相同。舊頁面可透過選單底部的切換按鈕開啟。

| 遊戲設定 | 遊戲模式 |
|---|---|
| ![新 WebAdmin 的遊戲設定](docs/images/admin-settings.jpg) | ![新 WebAdmin 的遊戲模式](docs/images/admin-modes.jpg) |

### 伺服器營運
- 適用於 Windows 和 Linux 的**安裝指令碼**，以及單人遊戲啟動工具。
- **監視程式**：伺服器停止或卡死時自動重新啟動，當機報告會去除個人資訊。在 Windows 上，還可以在無人遊玩時重新啟動以更新 Workshop 內容。
- 找出不合理數值的**設定檢查**（`!cdcheck`），以及可還原的**變更歷史**（`!cdhistory`）。
- **選擇玩家可用的職業**。預設開啟通常的六個，可在 WebAdmin 中或用 `!cdperks` 加入狂戰士、殲滅、縱火狂和生存者。單人練習一律提供全部十個。
- **在一個畫面中查看多個伺服器**、JSON 狀態 API，以及通關和重新啟動的 Discord 通知。

### 修正
- 更換地圖後第一波當機的問題。
- 開關設定以遊戲語言儲存，導致英文伺服器無法讀取的問題。
- 選單操作有時無法送達專用伺服器的問題。

## 安裝

**Steam 工作坊：** 訂閱 [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189)。專用伺服器請執行 `tools\New-CDServer.ps1 -ServerDir <DIR> -WorkshopId 3862165189`（Windows）或 `tools/new-cdserver.sh --dir <DIR> --workshop-id 3862165189`（Linux）：伺服器每次啟動時用 SteamCMD 取得模組，玩家加入時會自動下載。只手動設定 `ServerSubscribedWorkshopItems=3862165189` 是不夠的，因為在我們的測試中 KF2 伺服器無法自行下載該項目。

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

## 語言與翻譯
- **支援 12 種語言**：英語、日語、法語、義大利語、德語、西班牙語（西班牙）、波蘭語、巴西葡萄牙語、俄語、簡體中文、繁體中文和韓語。遊戲內的選單和訊息、歡迎畫面、新手指南、WebAdmin（包括 KF2 內建的頁面）、網頁工具和指令 overlay 都支援這些語言。
- **每位玩家看到自己的語言。** 遊戲內跟隨 KF2 的語言，歡迎畫面可自行選擇，網頁跟隨瀏覽器。
- **聊天翻譯**（預設關閉）：玩家使用不同語言時，每個人還會收到自己語言的譯文。例如房間裡有英語、日語和韓語玩家時，一句日語會以英語和韓語分別顯示給另外兩人。管理員可選擇 MyMemory、Google Cloud Translation 或 Azure Translator，每位玩家也可以自行關閉。開啟期間，聊天內容會傳送到該服務。
- **翻譯狀態**：英語和日語持續維護。其餘十種是機器輔助的初稿，尚未經母語者檢查。歡迎透過 Issue 或 Pull Request 指正。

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
與 Combined Edition 相同，採用 [GNU General Public License v3.0](LICENSE)。CD Evolved 是 Combined Edition 的修改版。更早各版本的儲存庫沒有註明授權。著作權人、修改內容和他人的素材見 [NOTICE.md](NOTICE.md)。Workshop 物品中的練習專用地圖不適用 GPL，另有條款，同樣見 NOTICE.md。

Killing Floor 2 是 Tripwire Interactive 的作品。CD Evolved 並非由 Tripwire Interactive 製作、認可或支援。
