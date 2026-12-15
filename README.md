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
- Match settings page: open it from the CD menu rail, with `!cdset` in chat, or with the `MatchSettings` console command. Changes are applied through the same chat commands, so the same permissions apply.
- Settings code: `!cdcode` shows the current settings as one line such as `cde1/sc=ts_mig_v2/mm=40/sp=0.8/cs=8/wsf=12`; `!cdload <code>` loads one. The settings page has Copy code / Paste code buttons for the same code.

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
