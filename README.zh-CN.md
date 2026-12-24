# CD Evolved

[English](README.md) | [日本語](README.ja.md) | **简体中文** | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md) | [Русский](README.ru.md) | [Português (Brasil)](README.pt-BR.md) | [ไทย](README.th.md)

> 本页由机器辅助翻译，尚未经母语者校对。内容以英文版为准。

**Killing Floor 2** 的 Controlled Difficulty（CD）服务器 mod。它继承了 asapi 的 [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) 的功能，而后者基于 Blackout 的原版 [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty)。在此之上，CD Evolved 增加了无需聊天命令的菜单、练习工具、刷怪循环 Tier 表、详细战绩和多语言支持。它建立在创造并延续 CD 的各位开发者的工作之上，详见[致谢](#credits)。

> **当前状态：0.9.0，尚未正式发布。** 单人模式和测试服务器上可以运行，但尚未在满员队伍中测试。Steam 创意工坊项目也还没有上传。

![加入服务器时打开的欢迎界面](docs/images/welcome.jpg)
*加入服务器时打开的欢迎界面*

## 新增内容

**不用记命令**
- CD 菜单（`!cdm`）、解释每项设置的设置页（`!cdset`），以及边输入边提示的命令栏（`/`）。
- 8 种语言的欢迎界面和游戏内新手指南（`!cdh`）。
- 通过投票选择的房间配置，以及一行即可分享的设置代码。

**练习**
- 全灭后可投票重打同一波（`!cdretry`），也可以反复练习某一波（`!cdpractice`）。
- 练习 HUD 显示存活的 Zed 和接下来的小队；死亡回顾显示最后 5 秒受到的伤害。

**了解循环和自己的表现**
- 所有刷怪循环用同一标准评分，分为 S 到 D，并可与 KF2 自带的 Hell on Earth 比较。
- 每场比赛后显示伤害、大型 Zed 处理、贡献度和各职业数据，也可以在网页上详细查看。
- 排行榜和每周挑战。使用过重试、作弊、练习或中途改过设置的比赛不计入排行榜。

**管理服务器**
- WebAdmin 页面：实时状态、设置、循环、记录、聊天日志和日程。
- 掉线的玩家重新加入后会拿回武器和 Dosh，位置也会保留几分钟。
- 聊天日志、屏蔽词、举报、禁言和封禁。聊天翻译和 Discord 通知为可选功能，默认关闭。

**新的玩法（初版，默认关闭）**
- **Labs**: Roguelite、Chaos、Boss Rush、Hardcore、Casual、Director 及其组合。
- **Training**: 召唤想练习的 Zed、重打全灭场面，或参加职业认证考试。

同时修复了更换地图后第一波时游戏崩溃的问题。

| Tier 表 | 战绩（示例数据） |
|---|---|
| ![Tier 表](docs/images/tierlist.jpg) | ![战绩（示例数据）](docs/images/stats.jpg) |

## 安装

**Steam 创意工坊：** 尚未提供。发布后会在这里放上链接。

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

## 语言
支持英语和日语。简体中文、繁体中文、韩语、俄语、巴西葡萄牙语和泰语为机器辅助翻译的草稿，尚未经母语者校对。欢迎通过 Issue 或 Pull Request 指正。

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
与 Combined Edition 相同，采用 [GNU General Public License v3.0](LICENSE)。CD Evolved 是 Combined Edition 的修改版。更早各版本的仓库没有注明许可证。版权所有者、修改内容和他人的素材见 [NOTICE.md](NOTICE.md)。

Killing Floor 2 是 Tripwire Interactive 的作品。CD Evolved 并非由 Tripwire Interactive 制作、认可或支持。
