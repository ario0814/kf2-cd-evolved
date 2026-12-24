# CD Evolved

**English** | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md) | [Русский](README.ru.md) | [Português (Brasil)](README.pt-BR.md) | [ไทย](README.th.md)

A Controlled Difficulty (CD) server mod for **Killing Floor 2**. It carries on the features of [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) by asapi, itself based on the original [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) by Blackout, and adds menus for what used to need a chat command, practice tools, a Tier list of spawn cycles, detailed stats and translations. It is built on the work of the developers who made and carried on CD: see [Credits and thanks](#credits).

> **Status: 0.9.0, not released yet.** It works in solo and on a test server, but it has not been tested with a full team. The Steam Workshop item is not up yet.

![The welcome screen](docs/images/welcome.jpg)
*The welcome screen, which opens when you join*

## What it adds

**Play without memorizing commands**
- A CD menu (`!cdm`), a settings page that explains every setting (`!cdset`), and a command bar (`/`) that suggests commands as you type.
- A welcome screen and a beginner's guide in the game (`!cdh`), in 8 languages.
- Room profiles chosen by vote, and settings codes you can share as one line.

**Practice**
- After a team wipe, vote to play the same wave again (`!cdretry`), or repeat one wave as often as you like (`!cdpractice`).
- A practice HUD with the zeds alive and the next squads, and a death recap of your last 5 seconds.

**Know the cycle and your play**
- Every spawn cycle is scored the same way and ranked from S to D, next to KF2's own Hell on Earth.
- Damage, large zeds, contribution and per-perk numbers after each match, and web pages to go through them.
- Leaderboards and a weekly challenge. Runs with a retry, cheats, practice or settings changed mid-match do not rank.

**Run a server**
- WebAdmin pages for live status, settings, cycles, records, chat log and schedule.
- Players who drop get their weapons and Dosh back when they rejoin, and their slot is held for a few minutes.
- Chat log, word filter, reports, mute and ban. Optional chat translation and Discord posts, both off by default.

**Try something new** (first versions, off by default)
- **Labs**: Roguelite, Chaos, Boss Rush, Hardcore, Casual, Director and mixes of them.
- **Training**: call the zeds you want, play a team wipe again, or take a Perk Certification.

It also fixes the crash in the first wave after a map change.

| Tier list | Stats (sample data) |
|---|---|
| ![Tier list of spawn cycles](docs/images/tierlist.jpg) | ![A match on the stats page](docs/images/stats.jpg) |

## Install

**From the Steam Workshop:** not available yet. The link will be here once it is.

**From source** (Windows, with Killing Floor 2 and its SDK):
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
Then:
- **Solo:** run `tools\CDEvolved-Solo.bat -Unpublished` and pick a map, a difficulty and a length.
- **Dedicated server:** make the package with `tools\Make-Dist.ps1`, then set the server up with `tools\New-CDServer.ps1 -ServerDir <folder> -LocalPackage dist\package` (Windows) or `tools/new-cdserver.sh --dir <folder> --local-package dist/package` (Linux). Everyone who joins needs the same files.

The game mode is `?Game=CDEvolved.CD_Survival`. Settings are in `KFCDEvolved.ini`; those of Combined Edition are not carried over. Use CD Evolved instead of Combined Edition, not together with it.

## First steps in the game

| Type | To |
|---|---|
| `!cdm` | open the CD menu |
| `!cdh` | read the beginner's guide |
| `!cdw` | open the welcome screen again |
| `!mv` | vote for a map |
| `/` | open the command bar |

## Languages
English and Japanese. Simplified and Traditional Chinese, Korean, Russian, Brazilian Portuguese and Thai are machine-assisted drafts that no native speaker has checked yet. Corrections are welcome as an issue or a pull request.

## Privacy
Nothing is sent to an outside server unless the server's admin turns on chat translation or Discord posts, or sets a record server. Match stats stay on the server as JSON files.

## Documentation
- [Reference](docs/REFERENCE.md): every feature, command and setting in detail, building and distribution
- [Features](docs/FEATURES.md), [Roadmap](docs/ROADMAP.md), [Architecture](docs/ARCHITECTURE.md) and [Labs rules](docs/LABS-RULES.md) (in Japanese)
- Web tools (tier list, cycle analyzer and editor, stats, command list): open `page/index.html` in a browser

<a id="credits"></a>
## Credits and thanks
CD Evolved exists because others built and kept Controlled Difficulty alive for years. Our sincere thanks to every developer who came before:

| Developer | Work | Links |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — the original | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — CD Evolved is built on it | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: Thai translation | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: Chinese translation | [GitHub](https://github.com/zeno0207) |

Combined Edition also uses code from [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) & [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

Thank you to the players of the CD community who wrote the spawn cycles. Each cycle keeps its author's name; they were collected from [Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## License
[GNU General Public License v3.0](LICENSE), like Combined Edition, of which CD Evolved is a modified version. The repositories of the editions before it state no license. [NOTICE.md](NOTICE.md) lists the copyright holders, what was changed, and the content by others.

Killing Floor 2 is by Tripwire Interactive. CD Evolved is not made, endorsed or supported by Tripwire Interactive.
