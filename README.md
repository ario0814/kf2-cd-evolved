# CD Evolved
A KF2 server mod derived from [Controlled Difficulty - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) by asapi,
which is itself based on the [Blackout Edition](https://github.com/notblackout/kf2-controlled-difficulty).
It keeps the GPL-3.0 license of the original work. See [docs/ROADMAP.md](docs/ROADMAP.md) for the plan.

- Launch: `?Game=CDEvolved.CD_Survival`
- Config files: `KFCDEvolved.ini` (server), `KFCDEvolved_LocalData.ini` (client)
- Match records are not sent anywhere by default. To post them to your own record server, set it in `KFCDEvolved.ini`:
  ```ini
  [CDEvolved.CD_HTTPRequestHandler]
  RecordServerURL=https://example.com/api/
  ```
  The upstream Combined Edition record server is never used.
- Game settings page: open it from the CD menu rail, with `!cdset` in chat, or with the `GameSettings` (or `MatchSettings`) console command. Hover over or select a setting to see what it does. Changes are applied through the same chat commands, so the same permissions apply.
- Settings code: `!cdcode` shows the current settings as one line such as `cde1/sc=ts_mig_v2/mm=40/sp=0.8/cs=8/wsf=12`; `!cdload <code>` loads one. The settings page has Copy code / Paste code buttons for the same code.
- Room profiles: named settings codes in `[CDEvolved.CD_ProfileVote]` of `KFCDEvolved.ini` (samples easy / normal / hard are written on first start). `!cdprofile` lists them, `!cdvote <name>` starts a vote, `!cdyes` agrees; a majority of players (spectators excluded) applies the profile, and the vote fails after `VoteSeconds`. Set `MinSettingsAuthLevel` above 0 to keep direct setting changes to authorized players, so everyone else votes for a profile instead. The settings page has a profile selector and a vote button.
- Wave retry: when the whole team is wiped out, `!cdretry` within `VoteSeconds` (a majority of players) takes everyone back to the start of the same wave: the zeds and dropped weapons are removed, the trader opens again, and each player gets back the Dosh, weapons (with upgrades and ammo), grenades and armor they had when the wave started. Set it in `[CDEvolved.CD_WaveRetry]` of `KFCDEvolved.ini`: `RetryMode=0` off, `1` vote (default), `2` automatic. A match that used a retry gets `WaveRetry` in the cheat list of its match record.
- Cycle difficulty score and Tier (same scoring as the web tier list, `page/tierlist.html`): the spawn cycle menu has Tier and Score columns (sortable; right-click a cycle for the details). `!cdscore [cycle|ini]` (or `!cdtier`) shows the score, Tier, tags and the metrics that add the most, at the baseline (Long / HoE / WSF 12 / MM 32 / CS 6) and with the room's current settings. `!cdsc tier:A` picks a random cycle of that Tier (S, A, B, C or D) that fits the game length. See `docs/TIERLIST.md`.
- Practice HUD: during a wave, shows the zeds alive against MaxMonsters, the large zeds alive (SC / FP / QP), the zeds left, how many have spawned, and the next squads of the cycle (`2SC_1FP*` style; "random" for unmodded). Each player turns it on in the client settings menu or with the `PracticeHUD` console command (off by default). A server can hide it from everyone with `bDisablePracticeHUD=True` in `[CDEvolved.CD_Survival]`.
- Death recap: when you die, a panel on the right (and one chat line) shows what killed you and the damage you took in the last 5 seconds, grouped by source and kind (melee, ranged, fire, bile, scream, explosion ...), with armor shown apart from HP. It can be turned off in the client settings menu.
- Actions page (`!cdact`, or `Actions` in the console): buttons for what used to need a chat command — agree with a vote, pause/resume/skip the trader, ready, switch player/spectator, buy ammo for dropped weapons, pick a random cycle of a Tier, reset unusual settings — and information (CD settings, players, restrictions, version, leaderboard, stats) shown in the page instead of the chat. While a wave retry or room profile vote runs, the HUD shows it and the game's vote key (F1 by default) agrees.
- Detailed stats: the result screen has a Details tab with your damage taken by source and kind, your deaths and their cause, large zeds you killed (share killed before they were enraged, average time to kill) and your numbers per wave. At the end of each match the server writes every player's stats as JSON to `KFGame/Stats/CDEvolved_Match-<time>.json` (under `Documents\My Games\KillingFloor2` on a client). The same file has a team record for each wave attempt (`teamWaves`): how soon the zeds alive first reached MaxMonsters and the share of the wave spent there, when the whole wave had spawned, peak and average zeds alive, the spawn backlog, the result, the trader time before it and the team's kills, deaths, damage and heals; the reach time and share also show in chat at the end of each wave. Nothing is sent anywhere. Turn it off with `bWriteMatchStatsJSON=False` in `[CDEvolved.CD_Survival]`.
- Contribution: the result screen's Contribution tab rates each player on four axes instead of one number — clear (damage to normal zeds, as a share of each zed's health times the zed's worth from the game's own XP value, so overkill and splash past a zed's health do not count), large (the same for scrakes, fleshpounds, quarter pounds and bosses, plus stuns and knockdowns of them), support (heals on others, ZED time extensions, ammo/armor/grenades handed out) and survival (damage taken, deaths, grabs). Each index is the player's share of the team's total divided by the share their perk and time alive would get, so 100 is what the perk is expected to do (a medic is expected to heal more, a commando gets credit for extending ZED time). Alone, the indices are an estimate from points per minute and support is not rated. The best of each axis shows in chat at the end of each wave, and the match JSON has the indices (`contribution`) and the raw numbers of each wave attempt (`contribWaves`).
- Other players' stats: with the room setting `ShareStats` (`!cdsharestats` / `!cdshs`, default true) the Player Stats, Details and Contribution tabs get a menu to pick which player to show, and the contribution table and the wave-end chat line show everyone. With false, everyone sees only their own numbers and the server sends nothing else. Other players' kill counts come from the server's own records.
- True/false settings are now always saved as `true` / `false`. They used to be written in the game's language (正/誤 in Japanese), so an English server read 正 as false; such saved values are read correctly.
- WebAdmin pages (KF2 dedicated server, `http://<server>:8080/ServerAdmin`), shown in the visitor's language even though a dedicated server itself always runs in English. A Language menu at the top of the WebAdmin's navigation (else the browser's language) switches every WebAdmin page, KF2's own pages and their help text included, to English, Japanese, Simplified or Traditional Chinese, Korean or Russian:
  - CD Status: match state, trader time left, spawn cycle with its Tier, settings that differ from the default, players with kills, deaths and dosh, running vote; live update; admin actions (pause, resume or skip the trader, random cycle of a Tier, apply a room profile).
  - CD Settings: every setting by category with what it does, menus for fixed values, search, defaults; changes go through the same chat commands, so they apply at once in the lobby and trader time, otherwise from the next wave, and players see them in chat. Room profiles (apply, delete, save the current settings) and the settings code (copy or load).
  - CD Cycles: every spawn cycle with its Tier, score, lengths, zed count and large zed share; sort, filter and pick one.
  - CD Records: cleared runs with the team's names and perks; filter and CSV download.
  - CD Leaderboard: the hardest clears and the fastest clears of each set of settings, and the Discord notice (webhook URL, test, turn off).
  - CD Map Vote: vote timing and the game modes on offer, with classes and mutators the server does not have marked.
- Leaderboard: each cleared run's record (`[CDEvolved.CD_Recorder]`, now 300 kept) also holds the difficulty, length, WSF, cohort size, wave time (time in waves, trader time left out), wave retries, deaths and the run's challenge score (the cycle's score at the run's difficulty, length, MM, WSF and cohort size). Runs without a wave retry are ranked two ways: hardest clears by challenge score, and fastest clears by wave time among runs with the same cycle, MM, WSF, difficulty and length. A new clear's ranks show in chat; `!cdlb` (and the Leaderboard button of the Actions page) shows both rankings for the current settings. Set `DiscordWebhookURL` in `[CDEvolved.CD_Leaderboard]` of `KFCDEvolved.ini` (or on the WebAdmin page) to post every new clear to a Discord channel (`bDiscordRankedOnly=True` for ranked clears only); nothing is sent while it is empty. Records from before this version have no wave time or score and are listed but not ranked.
- Room settings added in this version (chat command, game settings page or WebAdmin):
  - `DisabledFeatures` (`!cddf`): a comma-separated list of CD features the room turns off: `scoreboard` (players get the game's own), `deathrecap`, `leaderboard`, `badges`, `profilevote`; `none` keeps everything.
  - `HeadshotOnly` (`!cdhso`): only headshots hurt zeds (explosions, fire and bleeding still do). `NoZedTime` (`!cdnzt`): no ZED time.
  - `ZedSpeed` (`!cdzs`, 0.5 - 2.0) and `ZedDamage` (`!cdzd`, 0.25 - 4.0) multiply the zeds' speed and the damage they deal. `BossCount` (`!cdbc`, 1 - 5): bosses in the boss wave.
  - `LoopWaves` (`!cdloop`): with `DisableBoss=true`, clearing the last wave starts wave 1 again; a run is recorded once, when the first loop is cleared.
  - `ExcludedVolumes` (`!cdev`): spawn volumes zeds never use (names as shown by the volume overlay); it never removes every volume of a map.
- Weekly CD: `!cdweekly` (`!cdwk`) shows this week's fixed settings (a Tier S or A cycle and MM 32 / 40 / 48 in turn, the same on every server) and its ranking; `!cdweekly apply` sets them. The result screen's map vote header shows the week's settings.
- Badges: at the end of a cleared match, players earn badges (survivor, large hunter, ZED time master, medic, MVP, sharpshooter, iron wall, HoE, S tier); they are announced in chat, written to the match JSON, and counted per player (`!cdbadges`).
- Spectators get an overlay with every player's perk, health, kills, damage and dosh.
- The spawn cycle menu can filter by Tier; the game settings page has a Default button for each setting.
- Health log: the server writes a health line to the log every 60 seconds (zeds, actors, dropped weapons, projectiles, players, frame time) and keeps the last events of the match, written to the log at the end of every match and on `!cdhealth` (admin). Dropped weapons on the ground are capped at 120 (the oldest go first). Set it in `[CDEvolved.CD_HealthLog]`: `HealthLogInterval`, `EventBufferSize`, `MaxDroppedPickups`. `tools/Analyze-Log.ps1` counts the warnings in `Launch.log` (`-OursOnly` for CD Evolved's own); `tools/Run-Checks.ps1` runs the build, the localization check and the web tests.
- In game, CD Evolved is fully translated into Japanese, Korean, Traditional Chinese and Russian (the Korean, Traditional Chinese and Russian text is a machine-assisted draft waiting for native review), with Simplified Chinese, Brazilian Portuguese and Thai partly translated. The game picks the language from the Steam language setting of Killing Floor 2.
- `tools/Make-WebText.ps1` (run by `Build-CD.ps1`) copies the WebAdmin text of every language into `CD_WebText.uc`, and the translations of KF2's own WebAdmin text (`Localization/<LANG>/CDEvolvedWeb.<ext>`, sections `[WebAdminText]` and `[CD_SettingName]`) with the page script `CDEvolved/Web/cde-i18n.js` into `CD_WebDict.uc`; add an `[xVoteWebApp]` section to a language's file to add that language to the pages.
- Cycle editor: `page/editor.html` edits a cycle wave by wave and shows its score, Tier and per-wave numbers as you type, for any of the game's difficulties (Normal to Hell on Earth) and lengths, with a table of the score and rank at each difficulty. It imports existing cycles, `.uc` files, `SpawnCycleDefs` ini lines and JSON, and exports `SpawnCycle=ini` lines (for one game length), a `.uc` preset class or JSON. Serve the `page` folder (for example `python -m http.server --directory page`) and open `editor.html`.

Original Combined Edition links:
- [Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598)
- [Steam Guide](https://steamcommunity.com/sharedfiles/filedetails/?id=2859078261)

## Build

This mod consists of 4 packages, "CDEvolvedCycles", "CDEvolvedUI", "CDEvolved", "CDEvolvedContent".
Be careful of their dependencies.
`tools/Build-CD.ps1` builds them in the right order with the KF2 SDK.
CDEvolved depends on CDEvolvedCycles and CDEvolvedUI, and CDEvolvedContent does on CDEvolved.

## Reference
- [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes)
- [Server Extention](https://github.com/GenZmeY/KF2-Server-Extension)
- [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard)
- [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod)

## Spawn Cycle Analyzer
You can use this iframe tag below.

```html
<iframe sandbox="allow-scripts" src="https://asapi1020.github.io/CD-Combined-Edition/page/index.html" frameborder=0 title="spawn cycle analyzer" width=800 height=1900></iframe>
```
