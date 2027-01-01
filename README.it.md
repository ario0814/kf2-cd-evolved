# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [Français](README.fr.md) | **Italiano** | [Deutsch](README.de.md) | [Español](README.es.md) | [Polski](README.pl.md) | [Português (Brasil)](README.pt-BR.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md)

Una mod Controlled Difficulty (CD) per server di **Killing Floor 2**. Porta avanti le funzioni di [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) di asapi, a sua volta basata sull'originale [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) di Blackout, e aggiunge menu per ciò che prima richiedeva un comando in chat, strumenti di pratica, un elenco dei Tier degli spawn cycle, statistiche dettagliate e traduzioni. È costruita sul lavoro degli sviluppatori che hanno creato e portato avanti CD: vedi [Crediti e ringraziamenti](#credits).

> **Stato: 0.12.0, beta.** Funziona in solitaria e su un server di prova, ma non è stata provata con una squadra al completo.

![La schermata di benvenuto](docs/images/welcome.jpg)
*La schermata di benvenuto, che si apre quando entri*

## Struttura
CD Evolved è una sola mod con tre famiglie. Un server ne usa una.

| Famiglia | Che cos'è | Classifica |
|---|---|---|
| **Classic** (predefinita) | Controlled Difficulty come lo conosci | Classifica ufficiale |
| **Labs** | Nuove regole da provare, ognuna un modello | Una classifica propria per ogni modello, tranne Casual e Labs personalizzato |
| **Training** | Pratica e prove | Mai in classifica |

- **Classic viene prima di tutto.** Labs e Training sono attivi solo se li sceglie l'admin. Senza di loro, una partita è semplice CD.
- **Pulsanti oltre ai comandi.** I comandi in chat funzionano ancora, e ciò che prima ne richiedeva uno ora ha un menu con una spiegazione.
- **La difficoltà in numeri.** Ogni spawn cycle è valutato con lo stesso metodo, così due cicli si possono confrontare.
- **Record corretti.** Le partite con ripetizioni, trucchi, pratica o impostazioni cambiate a metà non entrano in classifica, e la partita dice perché.
- **I tuoi dati restano sul tuo server.** Non viene inviato nulla all'esterno, a meno che non lo imposti l'admin.
- **Un solo stile.** Gli stessi pannelli scuri con un unico accento ambra, nel gioco e nel browser.

## Funzioni

### Menu e guida
- **Menu CD** (`!cdm`), con una **pagina delle impostazioni** che le spiega tutte (`!cdset`), una **pagina delle azioni** per voti, commerciante e pronto (`!cdact`) e una pagina che elenca ed esegue ogni comando.
- **Barra dei comandi** (`/`): suggerisce comandi e valori mentre scrivi e capisce gli errori di battitura. In chat, i tasti su e giù richiamano ciò che hai scritto prima.
- **Schermata di benvenuto** (`!cdw`) e una **guida per principianti** nel gioco (`!cdh`).
- **Profili della stanza** scelti con un voto (`!cdprofile`) e **codici impostazioni** che condividono un'intera configurazione in una riga (`!cdcode`, `!cdload`).
- **Voto mappa** (`!mv`) che mostra com'è andata ogni mappa su questo server: percentuale di vittorie, ondata media, dove le squadre vengono eliminate.

### L'overlay dei comandi, parte di CD Evolved (Windows, beta)
Una piccola app per Windows propria di CD Evolved: premi `F10` sopra il gioco, scegli un comando da un elenco e l'app lo scrive nel gioco per te.

- **Niente da memorizzare**: cerca in base a ciò che fa un comando, con spiegazioni ed esempi. Ci sono anche preferiti, cronologia, preset di impostazioni e un confronto tra gli spawn cycle.
- **Confermi tu**: controlla il testo nel gioco e premi Invio. L'app può premere Invio per te se lo attivi, ma mai per le impostazioni o i comandi admin.
- **[Scaricala](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)**, estrai lo zip ed esegui `CDOverlay.exe`. Imposta KF2 su Senza bordi. È un download separato, perché un elemento del Workshop non può contenere un'app per Windows. L'app è nelle stesse 12 lingue della mod e il suo codice sorgente è in [`Overlay/`](Overlay/README.md).
- **Prima di usarla**: invia soltanto pressioni di tasti. Non legge la memoria del gioco, non ne modifica i file e non usa la rete. Il contratto di Steam vieta le macro e altre automazioni, e né Valve né Tripwire hanno approvato questa app, quindi non c'è garanzia che il tuo account non ne risenta. Non ha una firma digitale, quindi Windows potrebbe mostrare un avviso.

![L'overlay dei comandi](docs/images/overlay.jpg)

### Pratica
- **Ripetizione dell'ondata** (`!cdretry`): dopo che la squadra è stata eliminata, votate per rigiocare la stessa ondata con le armi e il denaro che avevate.
- **Modalità pratica** (`!cdpractice`): ripeti un'ondata. Senza un numero, sceglie quella con più disfatte su questo server.
- **HUD di pratica**: gli Zed vivi, quelli giganti e i prossimi gruppi.
- **Riepilogo morte**: che cosa ti ha colpito negli ultimi 5 secondi.

### Spawn cycle e difficoltà
- **Punteggio e Tier** da S a D per ogni ciclo, accanto all'Inferno in Terra di KF2 (`!cdscore`).
- **Risultati sul tuo server**: partite, percentuale di vittorie, morti e valutazioni dei giocatori per ciclo (`!cdrate`).
- **I tuoi cicli** senza ricompilare, con un editor web che li valuta mentre scrivi.
- **Difficoltà automatica**, disattivata di base: Adattiva segue l'andamento della squadra, Progressiva sale dopo ogni ondata. I cicli si possono anche generare da un seme.
- **Regole della stanza**: solo colpi alla testa, niente Zed time, velocità e danni degli Zed, più boss, sostituzione degli Zed, ondate con un solo tipo di Zed, punti di spawn.

### Statistiche e analisi
- **Dopo ogni partita**: danni subiti, Zed giganti, andamento per ondata, armi, denaro e una valutazione del contributo su quattro assi (pulizia, Zed giganti, supporto, sopravvivenza) misurata rispetto alla tua classe. Commando e Medico da campo hanno numeri propri.
- **Perché la squadra ha perso**: una cronologia con le cause probabili e la direzione sotto maggiore pressione.
- **Sul web**: mappe di calore, un replay 2D, un confronto ondata per ondata con partite simili, i progressi sulle mappe e un allenatore che suggerisce che cosa provare dopo. L'allenatore usa regole fisse, non l'IA.
- **Classifiche** (`!cdlb`), una **sfida settimanale** (`!cdweekly`) e **medaglie** (`!cdbadges`).

| Elenco dei Tier | Statistiche (dati di esempio) |
|---|---|
| ![Elenco dei Tier degli spawn cycle](docs/images/tierlist.jpg) | ![Una partita nella pagina delle statistiche](docs/images/stats.jpg) |

### Squadra e moderazione
- **Denaro della squadra** nella fase commerciante: a chi manca e a chi avanza per le armi che intende comprare. Ci sono anche un HUD della squadra e uno per gli spettatori.
- **Rientro**: un giocatore che cade riottiene armi, armatura e denaro. Il suo posto resta riservato per qualche minuto e gli altri aspettano in coda.
- **Registro della chat**, filtro delle parole, segnalazioni dei giocatori (`!cdreport`), silenziamento, espulsione e ban.

### Labs (prime versioni)
I numeri sono provvisori e cambieranno giocando.

| Modello | Regole |
|---|---|
| **Roguelite** | Scegli uno di tre potenziamenti a ogni commerciante |
| **Caos** | Un evento annunciato per ondata: Zed giganti, Zed più veloci o una taglia |
| **Assalto ai Boss** | Cinque boss in fila, con un commerciante tra l'uno e l'altro |
| **Hardcore**, **Hardcore estremo** | Pochi ritorni dopo la morte o nessuno, meno denaro, munizioni più care, commerciante breve |
| **Casual** | La squadra può riprovare un'ondata persa, due volte a partita |
| **Regista** | Il ritmo degli spawn sale e si calma insieme alla squadra |
| **Labs personalizzato** | Combinazioni di due modelli consentite dall'admin |

### Training (prima versione)
- **Pratica libera** (tasto `L` o `!cdtrain`): premi un pulsante e gli Zed arrivano più e più volte. Ogni tentativo riceve un punteggio in base a tempo, precisione, colpi alla testa e danni subiti, e la finestra mostra il tuo record e i tuoi progressi.
- **Un corso per ogni classe**: dieci classi, tre livelli ciascuna, con le armi in prestito. Supera 5 tentativi su 6 per passare. Alla fine riavrai le tue armi.
- **Rigioca una disfatta**: riparti da circa 25 secondi prima che la squadra cadesse. È vicino a ciò che è successo, non una copia esatta.
- **Certificazione di classe**: prove fisse con voti da Bronzo a Maestro. Per ora Pistolero, Cecchino e SWAT.

#### La mappa di pratica, inclusa in CD Evolved
`KF-CDTrainingCenter` è la mappa propria di CD Evolved, creata solo per le sue funzioni di pratica. Fa parte dell'elemento Workshop di CD Evolved, non è un elemento a sé: iscriviti alla mod e hai anche la mappa.

- **Avviala da solo**, premi Pronto e la finestra di pratica si apre da sola. La pagina [Gioca da solo](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo) la avvia senza la console. Ha anche uno [strumento di avvio per Windows](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip) che controlla l'installazione, aspetta il download e crea collegamenti sul desktop.
- **Sale** per gli Zed giganti, un poligono di tiro, la mischia e i corridoi, con le distanze segnate sul pavimento.
- **I server** la ricevono con la mod, ma non compare nel voto mappa se l'admin non la aggiunge.
- I suoi file non sono in questo repository e non è sotto GPL: vedi [le condizioni](NOTICE.md).

![La mappa di pratica in azione, con le distanze segnate sul pavimento](docs/images/practice-map.jpg)

### WebAdmin, ridisegnato
Il WebAdmin di KF2 riceve una nuova app di amministrazione in `/ServerAdmin/cde/v2/`. È stata disegnata da zero, perché le vecchie pagine CD erano lunghe, sparse e difficili da consultare.

- **Pannello**: la partita, i giocatori, il carico del server e le azioni rapide in una sola schermata.
- **Impostazioni partita**: prima i nomi e le spiegazioni, poi le chiavi ini. Cerca, guarda che cosa non è al valore predefinito e applica tutte le modifiche insieme.
- **Spawn cycle, profili della stanza, modalità di gioco e programmazione**: scegli un ciclo per Tier, scegli Classic, Labs o Training e cambia profilo per giorno e ora.
- **Server**: attiva e disattiva le funzioni, modifica la schermata di benvenuto in ogni lingua e guarda chi ha cambiato che cosa, con la possibilità di tornare indietro.
- Funziona su un telefono e in 12 lingue. Giocatori, ban, chat, voto mappa, record e le impostazioni del server di KF2 stesso sono tutti qui, ognuno con il permesso di amministratore che aveva già. Le pagine più vecchie restano raggiungibili con un pulsante in fondo al menu.

| Impostazioni partita | Modalità di gioco |
|---|---|
| ![Impostazioni partita nel nuovo WebAdmin](docs/images/admin-settings.jpg) | ![Modalità di gioco nel nuovo WebAdmin](docs/images/admin-modes.jpg) |

### Gestire un server
- **Script di configurazione** per Windows e Linux, e un programma di avvio per giocare da soli.
- **Watchdog** che riavvia un server che si ferma o si blocca, con rapporti di crash senza dati personali. Su Windows può anche riavviarlo per gli aggiornamenti del Workshop quando nessuno gioca.
- **Controllo delle impostazioni** (`!cdcheck`) per i valori che non vanno d'accordo, e una **cronologia delle modifiche** da cui ripristinare (`!cdhistory`).
- **Scegli le classi che i giocatori possono usare**. Le sei abituali sono attive; Berserker, Demolitore, Piromane e Survivalista si aggiungono in WebAdmin o con `!cdperks`. La pratica in solitaria offre sempre tutte e dieci.
- **Più server in una schermata**, un'API di stato JSON e avvisi Discord per vittorie e riavvii.

### Correzioni
- Il crash nella prima ondata dopo un cambio di mappa.
- Le impostazioni sì/no salvate nella lingua del gioco, che un server in inglese non riusciva a leggere.
- Le richieste dei menu che non arrivavano a un server dedicato.

## Installazione

**Dal Workshop di Steam:** iscriviti a [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189). Per un server dedicato, esegui `tools\New-CDServer.ps1 -ServerDir <folder> -WorkshopId 3862165189` (Windows) o `tools/new-cdserver.sh --dir <folder> --workshop-id 3862165189` (Linux): il server scarica la mod con SteamCMD a ogni avvio e i giocatori la scaricano quando entrano. Impostare a mano `ServerSubscribedWorkshopItems=3862165189` non basta, perché nelle nostre prove il server di KF2 non è riuscito a scaricare l'elemento da solo.

**Dal codice sorgente** (Windows, con Killing Floor 2 e il suo SDK):
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
Poi:
- **In solitaria:** esegui `tools\CDEvolved-Solo.bat -Unpublished` e scegli mappa, difficoltà e lunghezza.
- **Server dedicato:** crea il pacchetto con `tools\Make-Dist.ps1`, poi configura il server con `tools\New-CDServer.ps1 -ServerDir <folder> -LocalPackage dist\package` (Windows) o `tools/new-cdserver.sh --dir <folder> --local-package dist/package` (Linux). Chiunque entri deve avere gli stessi file.

La modalità di gioco è `?Game=CDEvolved.CD_Survival`. Le impostazioni sono in `KFCDEvolved.ini`; quelle di Combined Edition non vengono trasferite. Usa CD Evolved al posto di Combined Edition, non insieme.

## Primi passi nel gioco

| Scrivi | Per |
|---|---|
| `!cdm` | aprire il menu CD |
| `!cdh` | leggere la guida per principianti |
| `!cdw` | riaprire la schermata di benvenuto |
| `!mv` | votare una mappa |
| `/` | aprire la barra dei comandi |

## Lingue e traduzione
- **12 lingue**: inglese, giapponese, francese, italiano, tedesco, spagnolo (Spagna), polacco, portoghese brasiliano, russo, cinese semplificato, cinese tradizionale e coreano. I menu e i messaggi nel gioco, la schermata di benvenuto, la guida per principianti, WebAdmin (comprese le pagine WebAdmin di KF2), gli strumenti web e l'overlay dei comandi sono disponibili in tutte.
- **Ogni giocatore vede la propria.** Il gioco segue la lingua di KF2, la schermata di benvenuto ha un selettore della lingua e le pagine web seguono il browser.
- **Traduzione della chat** (disattivata di base): quando i giocatori usano lingue diverse, ognuno riceve la riga anche nella propria. Con giocatori inglesi, giapponesi e coreani in una stanza, una riga in giapponese arriva agli altri in inglese e in coreano. L'admin sceglie MyMemory, Google Cloud Translation o Azure Translator, e ogni giocatore può disattivarla. Finché è attiva, le righe della chat vengono inviate a quel servizio.
- **Stato delle traduzioni**: inglese e giapponese sono curati direttamente. Le altre dieci sono bozze realizzate con l'aiuto di strumenti automatici che nessun madrelingua ha ancora controllato. Le correzioni sono benvenute come issue o pull request.

## Privacy
Non viene inviato nulla a un server esterno, a meno che l'admin del server non attivi la traduzione della chat o i messaggi su Discord, oppure imposti un server dei record. Le statistiche delle partite restano sul server come file JSON.

## Documentazione
- [Riferimento](docs/REFERENCE.md): ogni funzione, comando e impostazione nel dettaglio, compilazione e distribuzione
- [Funzioni](docs/FEATURES.md), [Roadmap](docs/ROADMAP.md), [Architettura](docs/ARCHITECTURE.md) e [Regole di Labs](docs/LABS-RULES.md) (in giapponese)
- Strumenti web (elenco dei Tier, analizzatore ed editor dei cicli, statistiche, elenco dei comandi): apri `page/index.html` in un browser

<a id="credits"></a>
## Crediti e ringraziamenti
CD Evolved esiste perché altri hanno creato Controlled Difficulty e l'hanno tenuto in vita per anni. Un grazie sincero a tutti gli sviluppatori venuti prima:

| Sviluppatore | Lavoro | Link |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — l'originale | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — CD Evolved è costruita su questa | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: traduzione in thailandese | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: traduzione in cinese | [GitHub](https://github.com/zeno0207) |

Combined Edition usa anche codice di [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) e [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

Grazie ai giocatori della comunità CD che hanno scritto gli spawn cycle. Ogni ciclo mantiene il nome del suo autore; sono stati raccolti da [Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## Licenza
[GNU General Public License v3.0](LICENSE), come Combined Edition, di cui CD Evolved è una versione modificata. I repository delle edizioni precedenti non indicano una licenza. [NOTICE.md](NOTICE.md) elenca i titolari del copyright, che cosa è stato cambiato e i contenuti di altri. La mappa di pratica nell'elemento Workshop non è sotto GPL; ha condizioni proprie, anch'esse in NOTICE.md.

Killing Floor 2 è di Tripwire Interactive. CD Evolved non è realizzata, approvata o supportata da Tripwire Interactive.
