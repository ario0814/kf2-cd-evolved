# CD Evolved

[English](README.md) | [日本語](README.ja.md) | **Français** | [Italiano](README.it.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Polski](README.pl.md) | [Português (Brasil)](README.pt-BR.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md)

Un mod de serveur Controlled Difficulty (CD) pour **Killing Floor 2**. Il reprend les fonctions de [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) d'asapi, lui-même basé sur le [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) original de Blackout, et ajoute des menus pour ce qui demandait une commande de chat, des outils d'entraînement, une liste des Tiers des spawn cycles, des stats détaillées et des traductions. Il repose sur le travail des développeurs qui ont créé et poursuivi CD : voir [Crédits et remerciements](#credits).

> **Statut : 0.12.0, bêta.** Il fonctionne en solo et sur un serveur de test, mais il n'a pas été testé avec une équipe complète.

![L'écran d'accueil](docs/images/welcome.jpg)
*L'écran d'accueil, qui s'ouvre à votre arrivée*

## Conception
CD Evolved est un seul mod avec trois familles. Un serveur en joue une.

| Famille | Ce que c'est | Classement |
|---|---|---|
| **Classic** (par défaut) | Controlled Difficulty tel que vous le connaissez | Classement officiel |
| **Labs** | De nouvelles règles à essayer, chacune sous forme de modèle | Un classement propre à chaque modèle, sauf Casual et Custom Labs |
| **Training** | Entraînement et épreuves | Jamais classé |

- **Classic d'abord.** Labs et Training ne sont actifs que si l'admin les choisit. Sans eux, un match est du CD pur.
- **Des boutons en plus des commandes.** Les commandes de chat fonctionnent toujours, et ce qui en demandait une a maintenant un menu avec une explication.
- **La difficulté en chiffres.** Tous les spawn cycles sont évalués avec la même méthode : on peut donc en comparer deux.
- **Des records équitables.** Les parties avec une reprise de vague, de la triche, de l'entraînement ou des paramètres modifiés en cours de match ne sont pas classées, et le match dit pourquoi.
- **Vos données restent sur votre serveur.** Rien n'est envoyé à l'extérieur, sauf si l'admin le met en place.
- **Un seul style.** Les mêmes panneaux sombres et le même accent ambré dans le jeu et dans le navigateur.

## Fonctions

### Menus et aide
- **Menu CD** (`!cdm`), avec une **page des paramètres** qui explique chaque paramètre (`!cdset`), une **page Actions** pour les votes, la marchande et se déclarer prêt (`!cdact`), et une page qui liste et exécute toutes les commandes.
- **Barre de commandes** (`/`) : suggère des commandes et des valeurs pendant la saisie, et comprend les fautes de frappe. Dans le chat, les flèches haut et bas rappellent ce que vous avez déjà tapé.
- **Écran d'accueil** (`!cdw`) et **guide du débutant** dans le jeu (`!cdh`).
- **Profils de salon** choisis par vote (`!cdprofile`), et **codes de paramètres** qui partagent toute une configuration en une ligne (`!cdcode`, `!cdload`).
- **Vote de carte** (`!mv`) qui montre les résultats de chaque carte sur ce serveur : taux de victoire, vague moyenne, vagues où les équipes tombent.

### L'overlay de commandes, intégré à CD Evolved (Windows, bêta)
Une petite application Windows propre à CD Evolved : appuyez sur `F10` par-dessus le jeu, choisissez une commande dans une liste, et l'application la saisit dans le jeu pour vous.

- **Rien à mémoriser** : cherchez selon l'effet d'une commande, avec une explication et des exemples. Les favoris, l'historique, des préréglages de paramètres et une comparaison des spawn cycles s'y trouvent aussi.
- **C'est vous qui confirmez** : vérifiez le texte dans le jeu et appuyez sur Entrée. L'application peut appuyer sur Entrée pour vous si vous activez cette option, mais jamais pour les paramètres ni les commandes admin.
- **[Téléchargez-la](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)**, extrayez le zip et lancez `CDOverlay.exe`. Mettez KF2 en fenêtre sans bordure (Borderless). C'est un téléchargement séparé, car un élément du Workshop ne peut pas contenir d'application Windows. L'application existe dans les mêmes 12 langues que le mod, et son code source se trouve dans [`Overlay/`](Overlay/README.md).
- **Avant de l'utiliser** : elle ne fait qu'envoyer des appuis de touches. Elle ne lit pas la mémoire du jeu, ne modifie pas ses fichiers et n'utilise pas le réseau. L'accord de Steam interdit les macros et autres automatisations, et ni Valve ni Tripwire n'ont approuvé cette application : rien ne garantit que votre compte ne sera pas affecté. Elle n'est pas signée, donc Windows peut afficher un avertissement.

![L'overlay de commandes](docs/images/overlay.jpg)

### Entraînement
- **Reprise de vague** (`!cdretry`) : après une défaite de l'équipe, votez pour rejouer la même vague avec les armes et le fric que vous aviez.
- **Mode entraînement** (`!cdpractice`) : répétez une vague. Sans numéro, il choisit celle qui cause le plus de défaites sur ce serveur.
- **ATH d'entraînement** : les zeds en vie, les grands, et les prochaines escouades.
- **Récapitulatif de la mort** : ce qui vous a touché pendant vos 5 dernières secondes.

### Spawn cycles et difficulté
- **Score et Tier** de S à D pour chaque cycle, à côté de l'Enfer sur Terre de KF2 (`!cdscore`).
- **Résultats sur votre serveur** : matchs, taux de victoire, morts et notes des joueurs par cycle (`!cdrate`).
- **Vos propres cycles** sans recompiler, avec un éditeur web qui les évalue pendant la saisie.
- **Difficulté automatique**, désactivée par défaut : Adaptatif suit l'état de l'équipe, Progressif augmente après chaque vague. Les cycles peuvent aussi être générés à partir d'une graine.
- **Règles de salon** : tirs à la tête seuls, sans Zed Time, vitesse et dégâts des zeds, plusieurs boss, remplacement de zeds, vagues d'un seul type de zed, lieux d'apparition.

### Stats et analyse
- **Après chaque match** : dégâts subis, grands zeds, tendances par vague, armes, fric, et une note de contribution sur quatre axes (nettoyage, grands zeds, soutien, survie) mesurée selon votre classe. Le Commando et le Médecin ont des chiffres qui leur sont propres.
- **Pourquoi l'équipe est tombée** : une chronologie avec les causes probables, et le côté qui a subi le plus de pression.
- **Sur le web** : cartes de chaleur, replay 2D, comparaison vague par vague avec des matchs similaires, progression par carte, et un coach qui suggère quoi travailler ensuite. Le coach utilise des règles fixes, pas d'IA.
- **Classements** (`!cdlb`), **défi hebdomadaire** (`!cdweekly`) et **badges** (`!cdbadges`).

| Liste des Tiers | Stats (données d'exemple) |
|---|---|
| ![Liste des Tiers des spawn cycles](docs/images/tierlist.jpg) | ![Un match sur la page de stats](docs/images/stats.jpg) |

### Équipe et modération
- **Fric de l'équipe** chez la marchande : qui en manque et qui en a de reste pour les armes prévues. Il y a aussi un ATH d'équipe et un ATH de spectateur.
- **Retour en partie** : un joueur déconnecté récupère ses armes, son armure et son fric. Sa place est gardée quelques minutes, et les autres patientent dans une file d'attente.
- **Journal du chat**, filtre de mots, signalement de joueurs (`!cdreport`), mise en silence, expulsion et bannissement.

### Labs (premières versions)
Les chiffres sont provisoires et évolueront avec le jeu.

| Modèle | Règles |
|---|---|
| **Roguelite** | Choisissez une amélioration sur trois à chaque passage chez la marchande |
| **Chaos** | Un événement annoncé par vague : grands zeds, zeds plus rapides ou prime |
| **Boss Rush** | Cinq boss à la suite, avec la marchande entre eux |
| **Hardcore**, **Extreme Hardcore** | Peu ou pas de retours après la mort, moins de fric, munitions plus chères, marchande courte |
| **Casual** | L'équipe peut retenter une vague perdue, deux fois par match |
| **Director** | Le rythme des apparitions monte et se calme avec l'équipe |
| **Custom Labs** | Des mélanges de deux modèles autorisés par l'admin |

### Training (première version)
- **Free Practice** (touche `L` ou `!cdtrain`) : appuyez sur un bouton et les zeds reviennent encore et encore. Chaque essai reçoit un score selon votre temps, votre précision, vos tirs à la tête et les dégâts subis, et la fenêtre affiche votre record et vos progrès.
- **Un parcours par classe** : dix classes, trois niveaux chacune, avec des armes prêtées. Réussissez 5 essais sur 6 pour valider. Vos armes vous sont rendues ensuite.
- **Rejouer une défaite** : reprenez environ 25 secondes avant la chute de l'équipe. C'est proche de ce qui s'est passé, pas une copie exacte.
- **Perk Certification** : des épreuves fixes avec des rangs de Bronze à Master. Flingueur, Tireur d'élite et SWAT pour l'instant.

#### La carte d'entraînement, intégrée à CD Evolved
`KF-CDTrainingCenter` est la carte propre à CD Evolved, conçue uniquement pour ses fonctions d'entraînement. Elle fait partie de l'élément Workshop de CD Evolved, ce n'est pas un élément à part : abonnez-vous au mod et vous avez la carte.

- **Lancez-la seul**, appuyez sur Prêt, et la fenêtre d'entraînement s'ouvre d'elle-même. La page [Jouer en solo](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo) la lance sans la console. Elle propose aussi un [outil de lancement pour Windows](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip) qui vérifie l'installation, attend le téléchargement et crée des raccourcis sur le bureau.
- **Des salles** pour les grands zeds, un stand de tir, la mêlée et des couloirs, avec la distance marquée au sol.
- **Les serveurs** la reçoivent avec le mod, mais elle n'est pas dans le vote de carte, sauf si l'admin l'ajoute.
- Ses fichiers ne sont pas dans ce dépôt, et elle n'est pas sous GPL : voir [les conditions](NOTICE.md).

![La carte d'entraînement en action, distances marquées au sol](docs/images/practice-map.jpg)

### WebAdmin, repensé
Le WebAdmin de KF2 reçoit une nouvelle application d'administration à l'adresse `/ServerAdmin/cde/v2/`. Elle a été dessinée à partir de zéro, car les anciennes pages CD étaient longues, dispersées et difficiles à parcourir.

- **Tableau de bord** : le match, les joueurs, la charge du serveur et les actions rapides sur un seul écran.
- **Paramètres de jeu** : les noms et les explications d'abord, les clés ini ensuite. Recherchez, voyez ce qui n'est pas à sa valeur par défaut, et appliquez tous les changements ensemble.
- **Spawn cycles, profils de salon, modes de jeu et programme** : choisissez un cycle par Tier, choisissez Classic, Labs ou Training, et changez de profil selon le jour et l'heure.
- **Serveur** : activez ou désactivez des fonctions, modifiez l'écran d'accueil dans chaque langue, et voyez qui a changé quoi, avec un retour en arrière possible.
- Elle fonctionne sur téléphone et en 12 langues. Les joueurs, les bannissements, le chat, le vote de carte, les records et les réglages serveur de KF2 lui-même sont tous ici, chacun avec le droit d'administrateur qu'il avait déjà. Les anciennes pages restent accessibles par un bouton en bas du menu.

| Paramètres de jeu | Modes de jeu |
|---|---|
| ![Paramètres de jeu dans le nouveau WebAdmin](docs/images/admin-settings.jpg) | ![Modes de jeu dans le nouveau WebAdmin](docs/images/admin-modes.jpg) |

### Gérer un serveur
- **Scripts d'installation** pour Windows et Linux, et un lanceur pour jouer en solo.
- **Surveillance** qui redémarre un serveur arrêté ou bloqué, avec des rapports de crash sans données personnelles. Sous Windows, elle peut aussi redémarrer pour les mises à jour du Workshop quand personne ne joue.
- **Vérification des paramètres** (`!cdcheck`) pour repérer les valeurs qui ne vont pas ensemble, et **historique des changements** à partir duquel vous pouvez restaurer (`!cdhistory`).
- **Choix des classes autorisées**. Les six habituelles sont activées ; Fou Furieux, Démolisseur, Pyromane et Survivant s'ajoutent dans WebAdmin ou avec `!cdperks`. L'entraînement en solo propose toujours les dix.
- **Plusieurs serveurs sur un seul écran**, une API de statut en JSON, et des annonces Discord pour les victoires et les redémarrages.

### Corrections
- Le crash à la première vague après un changement de carte.
- Les paramètres activé/désactivé enregistrés dans la langue du jeu, qu'un serveur anglais ne pouvait pas lire.
- Les demandes des menus qui n'arrivaient pas jusqu'à un serveur dédié.

## Installation

**Depuis le Steam Workshop :** abonnez-vous à [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189). Pour un serveur dédié, lancez `tools\New-CDServer.ps1 -ServerDir <folder> -WorkshopId 3862165189` (Windows) ou `tools/new-cdserver.sh --dir <folder> --workshop-id 3862165189` (Linux) : le serveur récupère alors le mod avec SteamCMD à chaque démarrage, et les joueurs le téléchargent en arrivant. Régler `ServerSubscribedWorkshopItems=3862165189` à la main ne suffit pas, car le serveur KF2 n'a pas pu télécharger l'élément tout seul lors de nos tests.

**Depuis les sources** (Windows, avec Killing Floor 2 et son SDK) :
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
Ensuite :
- **Solo :** lancez `tools\CDEvolved-Solo.bat -Unpublished` et choisissez une carte, une difficulté et une durée.
- **Serveur dédié :** créez le paquet avec `tools\Make-Dist.ps1`, puis installez le serveur avec `tools\New-CDServer.ps1 -ServerDir <folder> -LocalPackage dist\package` (Windows) ou `tools/new-cdserver.sh --dir <folder> --local-package dist/package` (Linux). Tous ceux qui rejoignent le serveur ont besoin des mêmes fichiers.

Le mode de jeu est `?Game=CDEvolved.CD_Survival`. Les paramètres sont dans `KFCDEvolved.ini` ; ceux de Combined Edition ne sont pas repris. Utilisez CD Evolved à la place de Combined Edition, pas en même temps.

## Premiers pas dans le jeu

| Tapez | Pour |
|---|---|
| `!cdm` | ouvrir le menu CD |
| `!cdh` | lire le guide du débutant |
| `!cdw` | rouvrir l'écran d'accueil |
| `!mv` | voter pour une carte |
| `/` | ouvrir la barre de commandes |

## Langues et traduction
- **12 langues** : anglais, japonais, français, italien, allemand, espagnol (Espagne), polonais, portugais brésilien, russe, chinois simplifié, chinois traditionnel et coréen. Les menus et messages du jeu, l'écran d'accueil, le guide du débutant, WebAdmin (y compris les pages WebAdmin d'origine de KF2), les outils web et l'overlay de commandes existent dans toutes ces langues.
- **Chaque joueur voit la sienne.** Le jeu suit la langue de KF2, l'écran d'accueil a un sélecteur de langue, et les pages web suivent le navigateur.
- **Traduction du chat** (désactivée par défaut) : quand les joueurs utilisent des langues différentes, chacun reçoit aussi le message dans la sienne. Avec des joueurs anglais, japonais et coréens dans un même salon, un message en japonais parvient aux autres en anglais et en coréen. L'admin choisit MyMemory, Google Cloud Translation ou Azure Translator, et chaque joueur peut la désactiver. Tant qu'elle est activée, les messages du chat sont envoyés à ce service.
- **État des traductions** : l'anglais et le japonais sont suivis. Les dix autres sont des brouillons assistés par machine qu'aucune personne de langue maternelle n'a encore vérifiés. Les corrections sont les bienvenues, sous forme d'issue ou de pull request.

## Confidentialité
Rien n'est envoyé à un serveur extérieur, sauf si l'admin du serveur active la traduction du chat ou les publications Discord, ou définit un serveur de records. Les stats des matchs restent sur le serveur sous forme de fichiers JSON.

## Documentation
- [Référence](docs/REFERENCE.md) : toutes les fonctions, commandes et tous les paramètres en détail, compilation et distribution
- [Fonctions](docs/FEATURES.md), [Feuille de route](docs/ROADMAP.md), [Architecture](docs/ARCHITECTURE.md) et [Règles de Labs](docs/LABS-RULES.md) (en japonais)
- Outils web (liste des Tiers, analyseur et éditeur de cycles, stats, liste des commandes) : ouvrez `page/index.html` dans un navigateur

<a id="credits"></a>
## Crédits et remerciements
CD Evolved existe parce que d'autres ont créé Controlled Difficulty et l'ont fait vivre pendant des années. Nos sincères remerciements à tous les développeurs qui nous ont précédés :

| Développeur | Travail | Liens |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — l'original | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop : Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop : Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — CD Evolved est construit dessus | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition : traduction thaïe | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition : traduction chinoise | [GitHub](https://github.com/zeno0207) |

Combined Edition utilise aussi du code de [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) et [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

Merci aux joueurs de la communauté CD qui ont écrit les spawn cycles. Chaque cycle garde le nom de son auteur ; ils proviennent de [Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## Licence
[GNU General Public License v3.0](LICENSE), comme Combined Edition, dont CD Evolved est une version modifiée. Les dépôts des éditions précédentes n'indiquent aucune licence. [NOTICE.md](NOTICE.md) liste les détenteurs des droits d'auteur, ce qui a été modifié et le contenu d'autres personnes. La carte d'entraînement de l'élément Workshop n'est pas sous GPL ; elle a ses propres conditions, elles aussi dans NOTICE.md.

Killing Floor 2 est un jeu de Tripwire Interactive. CD Evolved n'est ni créé, ni approuvé, ni pris en charge par Tripwire Interactive.
