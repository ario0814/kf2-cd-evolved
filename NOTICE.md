# Notices

CD Evolved, a Controlled Difficulty server mod for Killing Floor 2.

- Copyright (C) 2026 ario0814: the changes and new files since 2026-12-15.
- Copyright (C) asapi (Asapi1020) and contributors: Controlled Difficulty - Combined Edition,
  https://github.com/Asapi1020/CD-Combined-Edition
- Copyright (C) Treedestroyed (HUNTER): Controlled Difficulty - Blackout Edition (2020), a branch of
  the original, https://github.com/Treedestroyed/kf2-controlled-difficulty
- Copyright (C) Tiger (LazyT1ger), DarkDarkington and Akathiiro313: the builds between the two
  (2018-2019), whose changes the Blackout Edition carries,
  https://github.com/LazyT1ger/kf2-controlled-difficulty (Tiger's Build)
- Copyright (C) Blackout (notblackout): Controlled Difficulty, the original (2016-2018),
  https://github.com/notblackout/kf2-controlled-difficulty

The repositories of the original, Tiger's Build and the Blackout Edition state no license (the
original's Workshop page and Tiger's Build call the mod open source).
Combined Edition, which is based on the Blackout Edition, is licensed under GPL-3.0 since its first commit
(2022-09-15), and CD Evolved is a modified version of Combined Edition under the same license.

This program is free software: you can redistribute it and/or modify it under the terms of the
GNU General Public License as published by the Free Software Foundation, version 3 of the
License (see [LICENSE](LICENSE)).

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY;
without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
See the GNU General Public License for more details.

## Modified version (GPL-3.0 section 5a)

CD Evolved is a modified version of Combined Edition. It was forked from Combined Edition at
commit `0071bcb` (2026-10-24, "Merge pull request #109 from Asapi1020/2026-autumn") and has been
changed by ario0814 since 2026-12-15. Among the changes:

- the packages are renamed (CustomHUD to CDEvolvedUI, SpawnCycle to CDEvolvedCycles,
  CombinedCD2 to CDEvolved, CombinedCDContent to CDEvolvedContent) and the config files to
  `KFCDEvolved.ini` and `KFCDEvolved_LocalData.ini`, so the two mods do not clash;
- the menus, HUD and scoreboard have a new look, and most features of the
  [roadmap](docs/ROADMAP.md) are added (translations, settings pages, practice HUD, stats,
  tier list, WebAdmin pages, chat moderation, welcome screen and others);
- the records are no longer sent to the Combined Edition record server;
- the crash on map change is fixed by spawning the game's own zed classes;
- `Overlay/` is new: a Windows app that types CD commands, under the same license. Its zip on
  GitHub Releases names its commit in `SOURCE.txt` and carries the notices of the .NET runtime
  that is inside the exe.

Every change, with its date, is in the git history: `git log 0071bcb..`, and
`git diff --stat 0071bcb` lists the changed files. Files that came from Combined Edition keep
their names, except for the package folders above.

## The practice map

`KF-CDTrainingCenter.kfm` is CD Evolved's own map, made only for its practice features, and it comes
inside the CD Evolved Workshop item. It is a separate work, it is **not** under
the GPL, and its editable files are not published. It is not in this repository; `SOURCE.txt` in
the item records its SHA-256.

- Copyright (C) 2026 ario0814: the layout and the target points. All rights reserved, except that
  you may play the map, alone or on a server, and pass on unchanged copies free of charge together
  with these terms. You may not sell it, change it, or use it or parts of it in another map or mod.
- The floor, wall and trader pod models and the materials are stock assets of Killing Floor 2 and
  belong to Tripwire Interactive.
- No model, texture, sound or font by anyone else is used.
- These terms do not limit what the Killing Floor 2 EULA and the Steam terms say about content
  made for the game.

## Content by others

- **Spawn cycles** (`CDEvolvedCycles/Classes`, `cycles/`): written by players of the CD
  community; the prefix of most names is the author's tag. The mod carries those collected in
  Combined Edition. `cycles/` keeps every cycle we know of as data, and `cycles/catalog.json`
  says for each one its author and date (as the cycle states them) and where it was found
  (Combined Edition, the Blackout Edition, SpawnCycler, the Graphite Edition, with the commit).
  A cycle is removed if its author asks.
- **`CDEvolved/CombinedSound.upk`**: the sound package of Combined Edition, unchanged.
- **Code adapted by Combined Edition** from other KF2 mods, listed in its README:
  [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes),
  [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension),
  [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard),
  [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod).
- **`page/tierlist/wiki.json`**: the cycle groups of the Japanese CD wiki
  (https://w.atwiki.jp/kf2_cd/pages/24.html), kept as data to compare the tier list with; the
  scores do not use it.
- **Welcome screen pictures** (`config/web/images/cdevolved/`): made for CD Evolved with an
  image generator (Google Gemini). They are not part of the Workshop item. One of them is in
  the screenshot `docs/images/welcome-ja.jpg`.
- **Killing Floor 2** is by Tripwire Interactive. CD Evolved needs the game and its SDK classes
  to build and run, and is not made, endorsed or supported by Tripwire Interactive.

## Getting the source of a build

Each Workshop build names the commit it was built from in `SOURCE.txt`, and the Workshop
description links to https://github.com/ario0814/kf2-cd-evolved. To build it yourself, see
"Build" in [docs/REFERENCE.md](docs/REFERENCE.md) (`tools/Build-CD.ps1` with the KF2 SDK).
