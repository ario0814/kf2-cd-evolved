# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [Français](README.fr.md) | [Italiano](README.it.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Polski](README.pl.md) | [Português (Brasil)](README.pt-BR.md) | [Русский](README.ru.md) | **简体中文** | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md)

> 本页由机器辅助翻译，尚未经母语者校对。内容以英文版为准。

**Killing Floor 2** 的 Controlled Difficulty（CD）服务器 mod。它继承了 asapi 的 [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) 的功能，而后者基于 Blackout 的原版 [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty)。在此之上，CD Evolved 增加了无需聊天命令的菜单、练习工具、刷怪循环 Tier 表、详细战绩和多语言支持。它建立在创造并延续 CD 的各位开发者的工作之上，详见[致谢](#credits)。

> **当前状态：0.12.0，测试版。** 单人模式和测试服务器上可以运行，但尚未在满员队伍中测试。

![加入服务器时打开的欢迎界面](docs/images/welcome.jpg)
*加入服务器时打开的欢迎界面*

## 设计方针
CD Evolved 是一个 mod，玩法分为三个系列。一个服务器运行其中之一。

| 系列 | 内容 | 排行榜 |
|---|---|---|
| **Classic**（默认） | 你熟悉的 Controlled Difficulty | 官方排行榜 |
| **Labs** | 尝试新规则，每种规则是一个模板 | 每个模板有自己的排行榜（Casual 和 Custom Labs 除外） |
| **Training** | 练习与考核 | 不计入排行 |

- **Classic 优先。** Labs 和 Training 只有在管理员选择后才会运行；不选时，比赛就是原来的 CD。
- **命令和按钮都能用。** 聊天命令照常可用，以前必须输入命令的操作现在也有带说明的菜单。
- **用数字表示难度。** 所有刷怪循环都用同一种方法评分，可以互相比较。
- **公平的记录。** 用过重试、作弊、练习或中途改过设置的比赛不计入排行，并会显示原因。
- **数据留在你的服务器上。** 除非管理员设置，否则不会向外发送任何内容。
- **统一的外观。** 游戏内和浏览器中都是深色面板加一种琥珀色。

## 功能

### 菜单与指引
- **CD 菜单**（`!cdm`）：带说明的**设置页**（`!cdset`）、用于投票、商人和准备的**操作页**（`!cdact`），以及可查找并执行所有命令的页面。
- **命令栏**（`/`）：输入时提示命令和数值，也能识别拼写错误。在聊天框中，按上下键可调出之前输入过的内容。
- **欢迎画面**（`!cdw`）和游戏内的**新手指南**（`!cdh`）。
- 通过投票选择的**房间配置**（`!cdprofile`），以及用一行文字分享整套设置的**设置代码**（`!cdcode`、`!cdload`）。
- **地图投票**（`!mv`）：显示每张地图在本服务器的胜率、平均到达波次和最常团灭的波次。

### CD Evolved 内置的指令悬浮窗（Windows，测试版）
CD Evolved 专用的 Windows 小程序：在游戏中按 `F10`，从列表中选择指令，程序会替你输入到游戏里。

- **无需记忆**：可按用途搜索，并附有说明和示例。还有收藏、历史记录、设置预设和刷怪循环比较。
- **由你确认**：检查游戏中的文字后按 Enter。也可以开启自动按 Enter，但更改设置和管理指令始终需要手动确认。
- **[下载](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)**，解压 zip 后运行 `CDOverlay.exe`，并将 KF2 设为无边框窗口。Workshop 物品无法包含 Windows 程序，因此需要单独下载。界面支持与 mod 相同的 12 种语言，源代码在 [`Overlay/`](Overlay/README.md)。
- **使用前请注意**：它只发送按键，不读取游戏内存、不修改文件，也不联网。Steam 的协议禁止宏等自动化操作，本程序未获 Valve 或 Tripwire 认可，无法保证账号不受影响。程序没有数字签名，Windows 可能会显示警告。

![指令悬浮窗](docs/images/overlay.jpg)

### 练习
- **重打波次**（`!cdretry`）：团灭后可投票重打同一波，武器和 Dosh 恢复到该波开始时。
- **练习模式**（`!cdpractice`）：反复打同一波。不写波次时，会选择本服务器团灭最多的一波。
- **练习 HUD**：显示存活的 Zed、大型 Zed 数量和接下来的小队。
- **死亡回顾**：显示倒下前最后 5 秒受到了哪些攻击。

### 刷怪循环与难度
- 每个循环都有从 S 到 D 的 **Tier 和分数**，并与 KF2 自带的 Hell on Earth 对照（`!cdscore`）。
- **本服务器的实际结果**：每个循环的场数、胜率、死亡数和玩家评分（`!cdrate`）。
- 无需重新编译即可加入**自制循环**，网页编辑器会边编辑边评分。
- **自动难度**（默认关闭）：Adaptive 随队伍状况变化，Progressive 每波变难。也可以用种子自动生成循环。
- **房间规则**：仅爆头有效、无 ZED 时间、Zed 速度与伤害、多个 Boss、替换 Zed、单一 Zed 波次、刷怪位置。

### 战绩与分析
- **比赛结束后**：受到的伤害、大型 Zed 处理、每波走势、武器、Dosh，以及按四个方面（清怪、大型、支援、生存）与职业标准比较的贡献度。突击兵和战地医生还有专属数据。
- **团灭原因**：按时间列出事件和可能的原因，并指出压力最大的方向。
- **网页上**：热力图、2D 回放、与相似比赛的逐波比较、各地图进度，以及建议下一步练什么的教练。教练使用固定规则，不是 AI。
- **排行榜**（`!cdlb`）、**每周挑战**（`!cdweekly`）和**徽章**（`!cdbadges`）。

| Tier 表 | 战绩（示例数据） |
|---|---|
| ![刷怪循环 Tier 表](docs/images/tierlist.jpg) | ![战绩页面中的一场比赛](docs/images/stats.jpg) |

### 队伍与管理
- 商人时间的**队伍 Dosh**：按各自计划购买的武器，显示谁不够、谁有富余。另有队伍 HUD 和观战 HUD。
- **重新加入**：掉线的玩家回来后可取回武器、护甲和 Dosh。位置会保留几分钟，其他人排队等候。
- **聊天记录**、违禁词、举报（`!cdreport`）、禁言、踢出和封禁。

### Labs（初版）
数值是暂定的，会根据实际游玩调整。

| 模板 | 规则 |
|---|---|
| **Roguelite** | 每次商人时间从三个强化中选一个 |
| **Chaos** | 每波一个预告过的事件：大型 Zed、Zed 加速或悬赏 |
| **Boss Rush** | 连续五个 Boss，中间有商人 |
| **Hardcore**、**Extreme Hardcore** | 死后复活次数很少或没有，Dosh 更少，弹药更贵，商人时间更短 |
| **Casual** | 队伍可以重打失败的波次，每场两次 |
| **Director** | 刷怪节奏随队伍状况起伏 |
| **Custom Labs** | 管理员允许的两个模板的组合 |

### Training（初版）
- **自由练习**（`L` 键或 `!cdtrain`）：按一个按钮，Zed 就会反复出现。每次根据用时、命中率、爆头和承受伤害给出得分，窗口会显示你的最佳成绩和进步。
- **每个职业的课程**：十个职业各有三个级别，武器可借用。6 次中成功 5 次即为合格，结束后会归还您自己的武器。
- **重打团灭场面**：从队伍倒下前约 25 秒开始。情况相近，但不是完全复现。
- **职业考核**：内容固定的课题，评级从 Bronze 到 Master。目前有枪手、神枪手和 SWAT。

#### CD Evolved 内置的练习专用地图
`KF-CDTrainingCenter` 是专为 CD Evolved 的练习功能制作的地图。它不是单独的物品，而是包含在 CD Evolved 的 Workshop 物品中：订阅本 mod 即可获得地图。

- **单人打开，在大厅按下准备后**，练习窗口会自动打开。可从 [Play solo](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo) 页面开始，无需控制台。还有一个 [Windows 启动工具](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip)，可检查安装、等待下载并创建桌面快捷方式。
- **房间**包括大型 Zed、射击场、近战和通道，地面上标有距离。
- **服务器**会随 mod 一起获得该地图，但除非管理员添加，否则不会出现在地图投票中。
- 地图文件不在本仓库中，也不适用 GPL。请参阅[使用条款](NOTICE.md)。

![练习专用地图，地面上标有距离](docs/images/practice-map.jpg)

### 重新设计的 WebAdmin
KF2 的 WebAdmin 新增了管理界面（`/ServerAdmin/cde/v2/`）。以前的 CD 页面又长又分散，难以查找，所以从头重新设计。

- **仪表板**：在一个画面中显示比赛、玩家、服务器负载和常用操作。
- **游戏设置**：以名称和说明为主，ini 键名为辅。可以搜索、只看非默认的设置，并一次应用所有更改。
- **循环、房间配置、游戏模式和日程**：按 Tier 选循环，切换 Classic、Labs 或 Training，并按星期和时段更换配置。
- **服务器**：开关各项功能，编辑各语言的欢迎画面，查看谁改了什么并可恢复。
- 可在手机上使用，支持 12 种语言。玩家、封禁、聊天、地图投票、记录以及 KF2 自身的服务器设置都在这里，管理员权限与以前相同。旧页面可通过菜单底部的切换按钮打开。

| 游戏设置 | 游戏模式 |
|---|---|
| ![新 WebAdmin 的游戏设置](docs/images/admin-settings.jpg) | ![新 WebAdmin 的游戏模式](docs/images/admin-modes.jpg) |

### 服务器运营
- 适用于 Windows 和 Linux 的**安装脚本**，以及单人游戏启动工具。
- **监视程序**：服务器停止或卡死时自动重启，崩溃报告会去除个人信息。在 Windows 上，还可以在无人游玩时重启以更新 Workshop 内容。
- 找出不合理数值的**设置检查**（`!cdcheck`），以及可恢复的**更改历史**（`!cdhistory`）。
- **选择玩家可用的职业**。默认开启通常的六个，可在 WebAdmin 中或用 `!cdperks` 添加狂战士、爆破手、纵火犯和生存主义者。单人练习始终提供全部十个。
- **在一个画面中查看多个服务器**、JSON 状态 API，以及通关和重启的 Discord 通知。

### 修复
- 更换地图后第一波崩溃的问题。
- 开关设置以游戏语言保存，导致英文服务器无法读取的问题。
- 菜单操作有时无法送达专用服务器的问题。

## 安装

**Steam 创意工坊：** 订阅 [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189)。专用服务器请运行 `tools\New-CDServer.ps1 -ServerDir <DIR> -WorkshopId 3862165189`（Windows）或 `tools/new-cdserver.sh --dir <DIR> --workshop-id 3862165189`（Linux）：服务器每次启动时用 SteamCMD 获取模组，玩家加入时会自动下载。只手动设置 `ServerSubscribedWorkshopItems=3862165189` 是不够的，因为在我们的测试中 KF2 服务器无法自行下载该物品。

**从源代码构建** （Windows，需要 Killing Floor 2 及其 SDK）：
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
- **单人：** 运行 `tools\CDEvolved-Solo.bat -Unpublished`，选择地图、难度和长度。
- **专用服务器：** 用 `tools\Make-Dist.ps1` 生成安装包，然后在 Windows 上用 `tools\New-CDServer.ps1 -ServerDir <DIR> -LocalPackage dist\package`、在 Linux 上用 `tools/new-cdserver.sh --dir <DIR> --local-package dist/package` 进行设置。所有加入的玩家都需要相同的文件。

游戏模式为 `?Game=CDEvolved.CD_Survival`，设置文件为 `KFCDEvolved.ini`。不会沿用 Combined Edition 的设置。请用它代替 Combined Edition，不要同时使用。

## 进入游戏后

| 输入 | 作用 |
|---|---|
| `!cdm` | 打开 CD 菜单 |
| `!cdh` | 阅读新手指南 |
| `!cdw` | 再次打开欢迎界面 |
| `!mv` | 投票选择地图 |
| `/` | 打开命令栏 |

## 语言与翻译
- **支持 12 种语言**：英语、日语、法语、意大利语、德语、西班牙语（西班牙）、波兰语、巴西葡萄牙语、俄语、简体中文、繁体中文和韩语。游戏内的菜单和消息、欢迎画面、新手指南、WebAdmin（包括 KF2 自带的页面）、网页工具和指令 overlay 均支持这些语言。
- **每位玩家看到自己的语言。** 游戏内跟随 KF2 的语言，欢迎画面可自行选择，网页跟随浏览器。
- **聊天翻译**（默认关闭）：玩家使用不同语言时，每个人还会收到自己语言的译文。例如房间里有英语、日语和韩语玩家时，一句日语会以英语和韩语分别显示给另外两人。管理员可选择 MyMemory、Google Cloud Translation 或 Azure Translator，每位玩家也可以自行关闭。开启期间，聊天内容会发送到该服务。
- **翻译状态**：英语和日语持续维护。其余十种是机器辅助的初稿，尚未经母语者检查。欢迎通过 Issue 或 Pull Request 指正。

## 隐私
除非服务器管理员启用聊天翻译、Discord 通知或设置记录服务器，否则不会向外部服务器发送任何内容。比赛数据以 JSON 文件保存在服务器上。

## 文档
- [参考手册](docs/REFERENCE.md) （英语）：全部功能、命令、设置，以及构建和分发
- [Features](docs/FEATURES.md), [Roadmap](docs/ROADMAP.md), [Architecture](docs/ARCHITECTURE.md), [Labs rules](docs/LABS-RULES.md) （日语）
- 网页工具（Tier 表、循环分析与编辑、战绩、命令列表）：用浏览器打开 `page/index.html`

<a id="credits"></a>
## 致谢前任开发者
CD Evolved 能够存在，要归功于多年来创造并延续 Controlled Difficulty 的各位开发者。在此衷心感谢：

| 开发者 | 作品 | 链接 |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — 原版 | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — CD Evolved 的基础 | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: 泰语翻译 | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: 中文翻译 | [GitHub](https://github.com/zeno0207) |

Combined Edition 还使用了以下 mod 的代码：[RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) & [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

感谢编写刷怪循环的 CD 社区玩家。每个循环都保留了作者名，收集自：[Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## 许可证
与 Combined Edition 相同，采用 [GNU General Public License v3.0](LICENSE)。CD Evolved 是 Combined Edition 的修改版。更早各版本的仓库没有注明许可证。版权所有者、修改内容和他人的素材见 [NOTICE.md](NOTICE.md)。Workshop 物品中的练习专用地图不适用 GPL，另有条款，同样见 NOTICE.md。

Killing Floor 2 是 Tripwire Interactive 的作品。CD Evolved 并非由 Tripwire Interactive 制作、认可或支持。
