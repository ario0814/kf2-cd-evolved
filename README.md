# CD Evolved

**English** | [日本語](README.ja.md) | [Français](README.fr.md) | [Italiano](README.it.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Polski](README.pl.md) | [Português (Brasil)](README.pt-BR.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md)

A Controlled Difficulty (CD) server mod for **Killing Floor 2**. It carries on the features of [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) by asapi, itself based on the original [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) by Blackout, and adds menus for what used to need a chat command, practice tools, a Tier list of spawn cycles, detailed stats and translations. It is built on the work of the developers who made and carried on CD: see [Credits and thanks](#credits).

> **Status: 0.12.0, beta.** It works in solo and on a test server, but it has not been tested with a full team.

![The welcome screen](docs/images/welcome.jpg)
*The welcome screen, which opens when you join*

## Design
CD Evolved is one mod with three families. A server plays one of them.

| Family | What it is | Ranking |
|---|---|---|
| **Classic** (default) | Controlled Difficulty as you know it | Official ranking |
| **Labs** | New rules to try, each one a template | A ranking of its own per template, except Casual and Custom Labs |
| **Training** | Practice and trials | Never ranked |

- **Classic comes first.** Labs and Training run only when the admin chooses them. Without them, a match is plain CD.
- **Buttons as well as commands.** The chat commands still work, and what used to need one now has a menu with an explanation.
- **Difficulty in numbers.** Every spawn cycle is scored by the same method, so two cycles can be compared.
- **Fair records.** Runs with a retry, cheats, practice or settings changed mid-match do not rank, and the match says why.
- **Your data stays on your server.** Nothing is sent out unless the admin sets it up.
- **One look.** The same dark panels and single amber accent in the game and in the browser.

## Features

### Menus and guidance
- **CD menu** (`!cdm`), with a **settings page** that explains every setting (`!cdset`), an **actions page** for votes, trader and ready (`!cdact`), and a page that lists and runs every command.
- **Command bar** (`/`): suggests commands and values as you type, and understands typos. In chat, the up and down keys bring back what you typed before.
- **Welcome screen** (`!cdw`) and a **beginner's guide** in the game (`!cdh`).
- **Room profiles** chosen by vote (`!cdprofile`), and **settings codes** that share a whole setup as one line (`!cdcode`, `!cdload`).
- **Map vote** (`!mv`) that shows how each map has gone on this server: win rate, average wave, where teams wipe.

### The command overlay, built into CD Evolved (Windows, beta)
A small Windows app of CD Evolved's own: press `F10` over the game, pick a command from a list, and the app types it into the game for you.

- **Nothing to memorize**: search by what a command does, with an explanation and examples. Favorites, history, presets of settings and a comparison of the spawn cycles are in it too.
- **You confirm**: check the text in the game and press Enter. The app can press Enter for you if you turn that on, but never for settings or admin commands.
- **[Download it](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)**, extract the zip and run `CDOverlay.exe`. Set KF2 to Borderless. It is a separate download, because a Workshop item cannot carry a Windows app. The app is in the same 12 languages as the mod, and its source is in [`Overlay/`](Overlay/README.md).
- **Before you use it**: it only sends key presses. It does not read the game's memory, change its files or use the network. Steam's agreement forbids macros and other automation, and neither Valve nor Tripwire has approved this app, so there is no guarantee that your account is unaffected. It is not code-signed, so Windows may show a warning.

![The command overlay](docs/images/overlay.jpg)

### Practice
- **Wave retry** (`!cdretry`): after a team wipe, vote to play the same wave again with the weapons and Dosh you had.
- **Practice mode** (`!cdpractice`): repeat one wave. Without a number, it picks the wave this server wipes on most.
- **Practice HUD**: the zeds alive, the large ones, and the next squads.
- **Death recap**: what hit you in your last 5 seconds.

### Spawn cycles and difficulty
- **Score and Tier** from S to D for every cycle, next to KF2's own Hell on Earth (`!cdscore`).
- **Results on your server**: matches, win rate, deaths and player ratings per cycle (`!cdrate`).
- **Your own cycles** without recompiling, with a web editor that scores them as you type.
- **Automatic difficulty**, off by default: Adaptive follows how the team is doing, Progressive rises after each wave. Cycles can also be generated from a seed.
- **Room rules**: headshots only, no zed time, zed speed and damage, several bosses, zed replacement, one-zed waves, spawn locations.

### Stats and analysis
- **After each match**: damage taken, large zeds, trends per wave, weapons, Dosh, and a contribution rating on four axes (clearing, large zeds, support, survival) measured against your perk. Commando and Field Medic get numbers of their own.
- **Why the team wiped**: a timeline with the likely causes, and which direction was under the most pressure.
- **On the web**: heatmaps, a 2D replay, a wave-by-wave comparison with similar matches, map progress, and a coach that suggests what to practice next. The coach uses fixed rules, not AI.
- **Leaderboards** (`!cdlb`), a **weekly challenge** (`!cdweekly`) and **badges** (`!cdbadges`).

| Tier list | Stats (sample data) |
|---|---|
| ![Tier list of spawn cycles](docs/images/tierlist.jpg) | ![A match on the stats page](docs/images/stats.jpg) |

### Team and moderation
- **Team Dosh** in trader time: who is short and who has some to spare for the weapons they plan to buy. A team HUD and a spectator HUD are there too.
- **Rejoin**: a player who drops gets their weapons, armor and Dosh back. Their slot is held for a few minutes, and others wait in a queue.
- **Chat log**, word filter, player reports (`!cdreport`), mute, kick and ban.

### Labs (first versions)
The numbers are provisional and will change with play.

| Template | Rules |
|---|---|
| **Roguelite** | Pick one of three upgrades at each trader |
| **Chaos** | One announced event per wave: large zeds, faster zeds or a bounty |
| **Boss Rush** | Five bosses in a row, with a trader between them |
| **Hardcore**, **Extreme Hardcore** | Few returns after death or none, less Dosh, dearer ammo, a short trader |
| **Casual** | The team can try a lost wave again, twice per match |
| **Director** | The pace of the spawns rises and rests with the team |
| **Custom Labs** | Mixes of two templates that the admin allows |

### Training (first version)
- **Free Practice** (`L` key or `!cdtrain`): press one button and the zeds come again and again. Each run gets a score from your time, accuracy, headshots and the damage you took, and the window shows your best and your progress.
- **A course for each perk**: ten perks, three levels each, with the weapons lent to you. Clear 5 of 6 runs to pass. Your own weapons come back afterwards.
- **Play a wipe again**: start from about 25 seconds before the team went down. It is close to what happened, not an exact copy.
- **Perk Certification**: fixed trials with grades from Bronze to Master. Gunslinger, Sharpshooter and SWAT so far.

#### The practice map, built into CD Evolved
`KF-CDTrainingCenter` is CD Evolved's own map, made only for its practice features. It is part of the CD Evolved Workshop item, not an item of its own: subscribe to the mod and you have the map.

- **Start it alone**, press Ready, and the practice window opens by itself. The [Play solo](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo) page starts it without the console. It also has a [start tool for Windows](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip) that checks the install, waits for the download and makes desktop shortcuts.
- **Rooms** for large zeds, a shooting range, melee and lanes, with the distance marked on the floor.
- **Servers** get it with the mod, but it is not in the map vote unless the admin adds it.
- Its files are not in this repository, and it is not under the GPL: see [the terms](NOTICE.md).

![The practice map in action, distances marked on the floor](docs/images/practice-map.jpg)

### WebAdmin, redesigned
KF2's WebAdmin gets a new admin app at `/ServerAdmin/cde/v2/`. It was drawn from scratch, because the older CD pages were long, scattered and hard to search.

- **Dashboard**: the match, the players, the server load and the quick actions on one screen.
- **Game settings**: names and explanations first, ini keys second. Search, see what is not at its default, and apply all changes together.
- **Spawn cycles, room profiles, game modes and schedule**: pick a cycle by Tier, choose Classic, Labs or Training, and switch profiles by day and hour.
- **Server**: turn features on and off, edit the welcome screen in each language, and see who changed what, with a way back.
- It works on a phone and in 12 languages. Players, bans, chat, map vote, records and KF2's own server settings are all here, each behind the admin right it had before. The older pages stay one switch away at the bottom of the menu.

| Game settings | Game modes |
|---|---|
| ![Game settings in the new WebAdmin](docs/images/admin-settings.jpg) | ![Game modes in the new WebAdmin](docs/images/admin-modes.jpg) |

### Running a server
- **Setup scripts** for Windows and Linux, and a launcher for solo play.
- **Watchdog** that restarts a server that stops or hangs, with crash reports that leave out personal data. On Windows it can also restart for Workshop updates while nobody is playing.
- **Settings check** (`!cdcheck`) for values that do not fit together, and a **change history** you can restore from (`!cdhistory`).
- **Choose which perks players can use**. The usual six are on, and Berserker, Demolitionist, Firebug and Survivalist can be added in WebAdmin or with `!cdperks`. Solo practice always has all ten.
- **Several servers on one screen**, a JSON status API, and Discord notices for clears and restarts.

### Fixes
- The crash in the first wave after a map change.
- On and off settings saved in the game's language, which an English server could not read.
- Requests from the menus that did not reach a dedicated server.

## Install

**From the Steam Workshop:** subscribe to [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189). For a dedicated server, run `tools\New-CDServer.ps1 -ServerDir <folder> -WorkshopId 3862165189` (Windows) or `tools/new-cdserver.sh --dir <folder> --workshop-id 3862165189` (Linux): the server then gets the mod with SteamCMD each time it starts, and players download it when they join. Setting `ServerSubscribedWorkshopItems=3862165189` by hand is not enough, because the KF2 server could not download the item by itself in our tests.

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

## Languages and translation
- **12 languages**: English, Japanese, French, Italian, German, Spanish (Spain), Polish, Brazilian Portuguese, Russian, Simplified Chinese, Traditional Chinese and Korean. The menus and messages in the game, the welcome screen, the beginner's guide, WebAdmin (including KF2's own WebAdmin pages), the web tools and the command overlay are all in them.
- **Each player sees their own.** The game follows KF2's language, the welcome screen has a language picker, and web pages follow the browser.
- **Chat translation** (off by default): when players use different languages, each of them also gets the line in their own. With English, Japanese and Korean players in one room, a Japanese line reaches the others in English and in Korean. The admin picks MyMemory, Google Cloud Translation or Azure Translator, and each player can turn it off. While it is on, chat lines are sent to that service.
- **State of the translations**: English and Japanese are maintained. The other ten are machine-assisted drafts that no native speaker has checked yet. Corrections are welcome as an issue or a pull request.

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
[GNU General Public License v3.0](LICENSE), like Combined Edition, of which CD Evolved is a modified version. The repositories of the editions before it state no license. [NOTICE.md](NOTICE.md) lists the copyright holders, what was changed, and the content by others. The practice map in the Workshop item is not under the GPL; it has its own terms, also in NOTICE.md.

Killing Floor 2 is by Tripwire Interactive. CD Evolved is not made, endorsed or supported by Tripwire Interactive.
