# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [Français](README.fr.md) | [Italiano](README.it.md) | **Deutsch** | [Español](README.es.md) | [Polski](README.pl.md) | [Português (Brasil)](README.pt-BR.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md)

Eine Server-Mod mit Controlled Difficulty (CD) für **Killing Floor 2**. Sie führt die Funktionen der [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) von asapi weiter, die ihrerseits auf dem ursprünglichen [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) von Blackout beruht, und ergänzt Menüs für das, wofür früher ein Chatbefehl nötig war, Übungswerkzeuge, eine Tier-Liste der Spawn Cycles, ausführliche Statistik und Übersetzungen. Sie baut auf der Arbeit der Entwickler auf, die CD geschaffen und weitergeführt haben: siehe [Mitwirkende und Dank](#credits).

> **Stand: 0.12.0, Beta.** Sie läuft solo und auf einem Testserver, wurde aber noch nicht mit einem vollen Team getestet.

![Der Willkommensbildschirm](docs/images/welcome.jpg)
*Der Willkommensbildschirm, der sich beim Beitritt öffnet*

## Konzept
CD Evolved ist eine Mod mit drei Familien. Ein Server spielt eine davon.

| Familie | Was sie ist | Wertung |
|---|---|---|
| **Classic** (Standard) | Controlled Difficulty, wie du es kennst | Offizielle Wertung |
| **Labs** | Neue Regeln zum Ausprobieren, jede als eigene Vorlage | Eigene Wertung je Vorlage, außer bei Casual und „Eigenes Labs“ |
| **Training** | Übungen und Prüfungen | Nie gewertet |

- **Classic geht vor.** Labs und Training laufen nur, wenn der Admin sie wählt. Ohne sie ist ein Spiel reines CD.
- **Tasten und Befehle.** Die Chatbefehle funktionieren weiter, und was früher einen brauchte, hat jetzt ein Menü mit Erklärung.
- **Schwierigkeit in Zahlen.** Jeder Spawn Cycle wird nach derselben Methode bewertet, sodass sich zwei Cycles vergleichen lassen.
- **Faire Rekorde.** Durchläufe mit Wiederholung, Cheats, Übung oder mitten im Spiel geänderten Einstellungen werden nicht gewertet, und das Spiel sagt, warum.
- **Deine Daten bleiben auf deinem Server.** Nichts wird nach außen gesendet, außer der Admin richtet es ein.
- **Ein Aussehen.** Dieselben dunklen Flächen mit einem einzigen Bernsteinton im Spiel und im Browser.

## Funktionen

### Menüs und Hilfe
- **CD-Menü** (`!cdm`) mit einer **Einstellungsseite**, die jede Einstellung erklärt (`!cdset`), einer **Aktionsseite** für Abstimmungen, Händlerin und „Bereit“ (`!cdact`) und einer Seite, die alle Befehle auflistet und ausführt.
- **Befehlsleiste** (`/`): schlägt beim Tippen Befehle und Werte vor und versteht Tippfehler. Im Chat holen die Tasten hoch und runter deine früheren Eingaben zurück.
- **Willkommensbildschirm** (`!cdw`) und eine **Einsteiger-Anleitung** im Spiel (`!cdh`).
- **Raumprofile**, die per Abstimmung gewählt werden (`!cdprofile`), und **Einstellungscodes**, die eine ganze Konfiguration als eine Zeile teilen (`!cdcode`, `!cdload`).
- **Kartenwahl** (`!mv`), die zeigt, wie jede Karte auf diesem Server lief: Siegquote, durchschnittlich erreichte Welle, wo Teams ausgelöscht werden.

### Das Befehls-Overlay, Teil von CD Evolved (Windows, Beta)
Eine kleine Windows-App, die zu CD Evolved gehört: Drücke im Spiel `F10`, wähle einen Befehl aus einer Liste, und die App tippt ihn für dich ins Spiel.

- **Nichts auswendig lernen**: Suche danach, was ein Befehl bewirkt, mit Erklärung und Beispielen. Favoriten, Verlauf, Vorlagen für Einstellungen und ein Vergleich der Spawn Cycles sind auch dabei.
- **Du bestätigst**: Prüfe den Text im Spiel und drücke Enter. Die App kann Enter für dich drücken, wenn du das einschaltest, aber nie bei Einstellungen oder Admin-Befehlen.
- **[Herunterladen](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)**, die zip-Datei entpacken und `CDOverlay.exe` starten. Stelle KF2 auf „Randlos“ (Borderless). Es ist ein eigener Download, weil ein Workshop-Objekt keine Windows-App enthalten kann. Die App gibt es in denselben 12 Sprachen wie die Mod, der Quellcode liegt in [`Overlay/`](Overlay/README.md).
- **Bevor du es benutzt**: Es sendet nur Tastendrücke. Es liest nicht den Speicher des Spiels, ändert keine Dateien des Spiels und benutzt kein Netzwerk. Die Nutzungsvereinbarung von Steam verbietet Makros und andere Automatisierung, und weder Valve noch Tripwire haben diese App genehmigt; es gibt also keine Garantie, dass dein Konto unberührt bleibt. Die App ist nicht signiert, daher zeigt Windows eventuell eine Warnung.

![Das Befehls-Overlay](docs/images/overlay.jpg)

### Üben
- **Wellen-Wiederholung** (`!cdretry`): Nach einem Team-Wipe kann das Team dafür stimmen, dieselbe Welle noch einmal zu spielen, mit den Waffen und der Kohle von damals.
- **Übungsmodus** (`!cdpractice`): eine Welle wiederholen. Ohne Zahl wählt er die Welle mit den meisten Wipes auf diesem Server.
- **Übungs-HUD**: die lebenden Zeds, die großen darunter und die nächsten Squads.
- **Todesübersicht**: was dich in deinen letzten 5 Sekunden getroffen hat.

### Spawn Cycles und Schwierigkeit
- **Punkte und Tier** von S bis D für jeden Cycle, neben KF2s eigenem Hölle auf Erden (`!cdscore`).
- **Ergebnisse auf deinem Server**: Spiele, Siegquote, Tode und Bewertungen der Spieler je Cycle (`!cdrate`).
- **Deine eigenen Cycles** ohne neues Kompilieren, mit einem Web-Editor, der sie beim Tippen bewertet.
- **Automatische Schwierigkeit**, standardmäßig aus: „Adaptiv“ richtet sich danach, wie es dem Team geht, „Progressiv“ steigt nach jeder Welle. Cycles lassen sich auch aus einem Startwert erzeugen.
- **Raumregeln**: nur Kopfschüsse, keine Zed-Zeit, Tempo und Schaden der Zeds, mehrere Bosse, Zed-Ersatz, Wellen mit nur einer Zed-Art, Spawn-Orte.

### Statistik und Analyse
- **Nach jedem Spiel**: erlittener Schaden, große Zeds, Verlauf je Welle, Waffen, Kohle und eine Beitragswertung auf vier Achsen (Räumen, große Zeds, Unterstützung, Überleben), gemessen an deinem Vorteil. Kommando und Feldsanitäter bekommen eigene Werte.
- **Warum das Team ausgelöscht wurde**: ein Zeitverlauf mit den wahrscheinlichen Ursachen und der Richtung, aus der der meiste Druck kam.
- **Im Web**: Heatmaps, ein 2D-Replay, ein Vergleich Welle für Welle mit ähnlichen Spielen, Kartenfortschritt und ein Coach, der vorschlägt, was du als Nächstes üben solltest. Der Coach arbeitet mit festen Regeln, nicht mit KI.
- **Bestenlisten** (`!cdlb`), eine **wöchentliche Herausforderung** (`!cdweekly`) und **Abzeichen** (`!cdbadges`).

| Tier-Liste | Statistik (Beispieldaten) |
|---|---|
| ![Tier-Liste der Spawn Cycles](docs/images/tierlist.jpg) | ![Ein Spiel auf der Statistikseite](docs/images/stats.jpg) |

### Team und Moderation
- **Teamkohle** in der Händlerzeit: wem für die geplanten Waffen etwas fehlt und wer etwas übrig hat. Ein Team-HUD und ein Zuschauer-HUD gibt es auch.
- **Wiedereinstieg**: Wer die Verbindung verliert, bekommt Waffen, Rüstung und Kohle zurück. Der Platz bleibt ein paar Minuten frei, andere warten in einer Warteschlange.
- **Chatprotokoll**, Wortfilter, Meldungen über Spieler (`!cdreport`), Stummschalten, Kicken und Bannen.

### Labs (erste Fassungen)
Die Zahlen sind vorläufig und ändern sich mit der Spielerfahrung.

| Vorlage | Regeln |
|---|---|
| **Roguelite** | Wähle bei jeder Händlerin eines von drei Upgrades |
| **Chaos** | Ein angekündigtes Ereignis pro Welle: große Zeds, schnellere Zeds oder ein Kopfgeld |
| **Bossansturm** | Fünf Bosse hintereinander, dazwischen die Händlerin |
| **Hardcore**, **Extremes Hardcore** | Wenige oder keine Rückkehr nach dem Tod, weniger Kohle, teurere Munition, kurze Händlerzeit |
| **Casual** | Das Team kann eine verlorene Welle noch einmal versuchen, zweimal pro Spiel |
| **Director** | Das Spawn-Tempo steigt und ruht mit dem Team |
| **Eigenes Labs** | Mischungen aus zwei Vorlagen, die der Admin erlaubt |

### Training (erste Fassung)
- **Freies Üben** (Taste `L` oder `!cdtrain`): Ein Tastendruck, und die Zeds kommen immer wieder. Jeder Durchlauf bekommt Punkte für Zeit, Genauigkeit, Kopfschüsse und erlittenen Schaden, und das Fenster zeigt deinen Bestwert und deinen Fortschritt.
- **Ein Kurs für jeden Vorteil**: zehn Vorteile mit je drei Stufen, die Waffen sind geliehen. Schaffe 5 von 6 Durchläufen, um zu bestehen. Danach bekommst du deine eigenen Waffen zurück.
- **Einen Wipe noch einmal spielen**: Beginne etwa 25 Sekunden, bevor das Team fiel. Das kommt dem Geschehen nahe, ist aber keine genaue Kopie.
- **Vorteilsprüfung**: feste Prüfungen mit Noten von Bronze bis Master. Bisher Revolverheld, Scharfschütze und SWAT.

#### Die Übungskarte, Teil von CD Evolved
`KF-CDTrainingCenter` ist die eigene Karte von CD Evolved, nur für seine Übungsfunktionen gemacht. Sie ist Teil des Workshop-Objekts von CD Evolved, kein eigenes Objekt: Abonniere die Mod, und du hast die Karte.

- **Starte sie allein**, drücke „Bereit“, und das Übungsfenster öffnet sich von selbst. Die Seite [Solo spielen](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo) startet sie ohne Konsole. Dort gibt es auch ein [Startprogramm für Windows](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip), das die Installation prüft, auf den Download wartet und Desktop-Verknüpfungen anlegt.
- **Räume** für große Zeds, einen Schießstand, Nahkampf und Gänge, mit Entfernungsmarken auf dem Boden.
- **Server** bekommen sie mit der Mod, aber in der Kartenwahl steht sie nur, wenn der Admin sie hinzufügt.
- Ihre Dateien liegen nicht in diesem Repository, und sie steht nicht unter der GPL: siehe [die Bedingungen](NOTICE.md).

![Die Übungskarte im Einsatz, Entfernungen auf dem Boden markiert](docs/images/practice-map.jpg)

### WebAdmin, neu gestaltet
Der WebAdmin von KF2 bekommt unter `/ServerAdmin/cde/v2/` eine neue Admin-App. Sie wurde von Grund auf neu entworfen, weil die älteren CD-Seiten lang, verstreut und schwer zu durchsuchen waren.

- **Übersicht**: das Spiel, die Spieler, die Serverlast und die Schnellaktionen auf einem Bildschirm.
- **Spieleinstellungen**: zuerst Namen und Erklärungen, dann die ini-Schlüssel. Suche, sieh, was vom Standard abweicht, und übernimm alle Änderungen gemeinsam.
- **Spawn Cycles, Raumprofile, Spielmodi und Zeitplan**: Wähle einen Cycle nach Tier, wähle Classic, Labs oder Training und wechsle Profile nach Tag und Uhrzeit.
- **Server**: Schalte Funktionen an und ab, bearbeite den Willkommensbildschirm in jeder Sprache und sieh, wer was geändert hat, mit einem Weg zurück.
- Er funktioniert auf dem Handy und in 12 Sprachen. Spieler, Bans, Chat, Kartenwahl, Rekorde und die Servereinstellungen von KF2 selbst sind alle hier, jeweils mit dem Admin-Recht wie bisher. Die älteren Seiten sind über einen Schalter unten im Menü erreichbar.

| Spieleinstellungen | Spielmodi |
|---|---|
| ![Spieleinstellungen im neuen WebAdmin](docs/images/admin-settings.jpg) | ![Spielmodi im neuen WebAdmin](docs/images/admin-modes.jpg) |

### Einen Server betreiben
- **Einrichtungsskripte** für Windows und Linux und ein Starter für das Solo-Spiel.
- **Watchdog**, der einen gestoppten oder hängenden Server neu startet, mit Absturzberichten ohne persönliche Daten. Unter Windows kann er auch für Workshop-Updates neu starten, wenn niemand spielt.
- **Einstellungsprüfung** (`!cdcheck`) für Werte, die nicht zusammenpassen, und ein **Änderungsverlauf**, aus dem du wiederherstellen kannst (`!cdhistory`).
- **Festlegen, welche Vorteile Spieler nutzen können**. Die üblichen sechs sind aktiv; Berserker, Demolierer, Feuerteufel und Überlebenskünstler lassen sich im WebAdmin oder mit `!cdperks` hinzufügen. Beim Üben allein sind immer alle zehn verfügbar.
- **Mehrere Server auf einem Bildschirm**, eine JSON-Status-API und Discord-Meldungen bei Siegen und Neustarts.

### Behobene Fehler
- Der Absturz in der ersten Welle nach einem Kartenwechsel.
- An/Aus-Einstellungen, die in der Sprache des Spiels gespeichert wurden und die ein englischer Server nicht lesen konnte.
- Anfragen aus den Menüs, die einen dedizierten Server nicht erreichten.

## Installation

**Aus dem Steam Workshop:** Abonniere [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189). Für einen dedizierten Server führe `tools\New-CDServer.ps1 -ServerDir <folder> -WorkshopId 3862165189` (Windows) oder `tools/new-cdserver.sh --dir <folder> --workshop-id 3862165189` (Linux) aus: Der Server holt sich die Mod dann bei jedem Start mit SteamCMD, und die Spieler laden sie beim Beitritt herunter. `ServerSubscribedWorkshopItems=3862165189` von Hand einzutragen reicht nicht, denn in unseren Tests konnte der KF2-Server das Objekt nicht selbst herunterladen.

**Aus dem Quellcode** (Windows, mit Killing Floor 2 und seinem SDK):
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
Danach:
- **Solo:** Führe `tools\CDEvolved-Solo.bat -Unpublished` aus und wähle Karte, Schwierigkeit und Länge.
- **Dedizierter Server:** Erstelle das Paket mit `tools\Make-Dist.ps1` und richte den Server dann mit `tools\New-CDServer.ps1 -ServerDir <folder> -LocalPackage dist\package` (Windows) oder `tools/new-cdserver.sh --dir <folder> --local-package dist/package` (Linux) ein. Alle, die beitreten, brauchen dieselben Dateien.

Der Spielmodus ist `?Game=CDEvolved.CD_Survival`. Die Einstellungen stehen in `KFCDEvolved.ini`; die der Combined Edition werden nicht übernommen. Benutze CD Evolved anstelle der Combined Edition, nicht zusammen mit ihr.

## Erste Schritte im Spiel

| Eingabe | Wirkung |
|---|---|
| `!cdm` | das CD-Menü öffnen |
| `!cdh` | die Einsteiger-Anleitung lesen |
| `!cdw` | den Willkommensbildschirm wieder öffnen |
| `!mv` | für eine Karte stimmen |
| `/` | die Befehlsleiste öffnen |

## Sprachen und Übersetzung
- **12 Sprachen**: Englisch, Japanisch, Französisch, Italienisch, Deutsch, Spanisch (Spanien), Polnisch, brasilianisches Portugiesisch, Russisch, vereinfachtes Chinesisch, traditionelles Chinesisch und Koreanisch. Die Menüs und Meldungen im Spiel, der Willkommensbildschirm, die Einsteiger-Anleitung, der WebAdmin (samt den eigenen WebAdmin-Seiten von KF2), die Web-Tools und das Befehls-Overlay sind in allen verfügbar.
- **Jeder Spieler sieht seine eigene.** Das Spiel richtet sich nach der Sprache von KF2, der Willkommensbildschirm hat eine Sprachauswahl, und die Webseiten richten sich nach dem Browser.
- **Chat-Übersetzung** (standardmäßig aus): Wenn Spieler verschiedene Sprachen benutzen, bekommt jeder die Zeile auch in seiner eigenen. Sind englische, japanische und koreanische Spieler in einem Raum, erreicht eine japanische Zeile die anderen auf Englisch und auf Koreanisch. Der Admin wählt MyMemory, Google Cloud Translation oder Azure Translator, und jeder Spieler kann es abschalten. Solange sie an ist, werden Chatzeilen an diesen Dienst gesendet.
- **Stand der Übersetzungen**: Englisch und Japanisch werden gepflegt. Die anderen zehn sind maschinell unterstützte Entwürfe, die noch kein Muttersprachler geprüft hat. Korrekturen sind als Issue oder Pull Request willkommen.

## Datenschutz
Nichts wird an einen fremden Server gesendet, außer der Admin des Servers schaltet die Chat-Übersetzung oder Discord-Posts ein oder trägt einen Rekordserver ein. Die Spielstatistik bleibt als JSON-Dateien auf dem Server.

## Dokumentation
- [Referenz](docs/REFERENCE.md): alle Funktionen, Befehle und Einstellungen im Detail, Bauen und Verteilen
- [Funktionen](docs/FEATURES.md), [Roadmap](docs/ROADMAP.md), [Architektur](docs/ARCHITECTURE.md) und [Labs-Regeln](docs/LABS-RULES.md) (auf Japanisch)
- Web-Tools (Tier-Liste, Cycle-Analyse und -Editor, Statistik, Befehlsliste): Öffne `page/index.html` in einem Browser

<a id="credits"></a>
## Mitwirkende und Dank
CD Evolved gibt es, weil andere Controlled Difficulty geschaffen und über Jahre am Leben gehalten haben. Unser aufrichtiger Dank gilt allen Entwicklern, die vor uns kamen:

| Entwickler | Arbeit | Links |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — das Original | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — darauf baut CD Evolved auf | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: thailändische Übersetzung | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: chinesische Übersetzung | [GitHub](https://github.com/zeno0207) |

Die Combined Edition benutzt auch Code aus [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) & [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

Danke an die Spieler der CD-Community, die die Spawn Cycles geschrieben haben. Jeder Cycle behält den Namen seines Autors; gesammelt wurden sie aus [Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## Lizenz
[GNU General Public License v3.0](LICENSE), wie die Combined Edition, von der CD Evolved eine veränderte Fassung ist. Die Repositories der Editionen davor nennen keine Lizenz. [NOTICE.md](NOTICE.md) listet die Rechteinhaber, die Änderungen und die Inhalte anderer auf. Die Übungskarte im Workshop-Objekt steht nicht unter der GPL; sie hat eigene Bedingungen, ebenfalls in NOTICE.md.

Killing Floor 2 ist von Tripwire Interactive. CD Evolved wird von Tripwire Interactive weder hergestellt noch empfohlen noch unterstützt.
