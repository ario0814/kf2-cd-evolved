# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [Français](README.fr.md) | [Italiano](README.it.md) | [Deutsch](README.de.md) | [Español](README.es.md) | **Polski** | [Português (Brasil)](README.pt-BR.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md)

Serwerowy mod Controlled Difficulty (CD) do **Killing Floor 2**. Kontynuuje funkcje [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) autorstwa asapi, opartego na oryginalnym [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) autorstwa Blackout, i dodaje menu do tego, co dotąd wymagało komendy czatu, narzędzia treningowe, listę Tier dla spawn cycle, szczegółowe statystyki i tłumaczenia. Powstał dzięki pracy twórców, którzy stworzyli i rozwijali CD: zobacz [Autorzy i podziękowania](#credits).

> **Stan: 0.12.0, beta.** Działa solo i na serwerze testowym, ale nie był testowany z pełną drużyną.

![Ekran powitalny](docs/images/welcome.jpg)
*Ekran powitalny, który otwiera się po dołączeniu*

## Założenia
CD Evolved to jeden mod z trzema rodzinami. Serwer używa jednej z nich.

| Rodzina | Czym jest | Ranking |
|---|---|---|
| **Classic** (domyślna) | Controlled Difficulty, jakie znasz | Oficjalny ranking |
| **Labs** | Nowe zasady do wypróbowania, każde jako szablon | Osobny ranking dla każdego szablonu, oprócz Casual i Custom Labs |
| **Training** | Trening i próby | Nigdy w rankingu |

- **Classic jest najważniejszy.** Labs i Training działają tylko wtedy, gdy wybierze je administrator. Bez nich mecz to zwykłe CD.
- **Przyciski obok komend.** Komendy czatu nadal działają, a to, co ich wymagało, ma teraz menu z objaśnieniem.
- **Trudność w liczbach.** Wynik każdego spawn cycle liczony jest tą samą metodą, więc dwa cykle da się porównać.
- **Uczciwe rekordy.** Mecze z powtórką, kodami, treningiem lub ustawieniami zmienionymi w trakcie nie wchodzą do rankingu, a mecz podaje powód.
- **Twoje dane zostają na twoim serwerze.** Nic nie jest wysyłane, chyba że administrator to skonfiguruje.
- **Jeden wygląd.** Te same ciemne panele i jeden bursztynowy akcent w grze i w przeglądarce.

## Funkcje

### Menu i pomoc
- **Menu CD** (`!cdm`) ze **stroną ustawień**, która objaśnia każde ustawienie (`!cdset`), **stroną Akcje** do głosowań, handlu i gotowości (`!cdact`) oraz stroną, która wypisuje i uruchamia wszystkie komendy.
- **Pasek komend** (`/`): podpowiada komendy i wartości podczas pisania i rozumie literówki. Na czacie strzałki w górę i w dół przywołują to, co wpisano wcześniej.
- **Ekran powitalny** (`!cdw`) i **przewodnik dla początkujących** w grze (`!cdh`).
- **Profile pokoju** wybierane w głosowaniu (`!cdprofile`) i **kody ustawień**, które mieszczą całą konfigurację w jednej linii (`!cdcode`, `!cdload`).
- **Głosowanie na mapę** (`!mv`), które pokazuje, jak szło na każdej mapie na tym serwerze: odsetek zwycięstw, średnia fala, gdzie drużyny ponoszą porażki.

### Nakładka z komendami, część CD Evolved (Windows, beta)
Mała, własna aplikacja CD Evolved dla Windows: naciśnij `F10` nad grą, wybierz komendę z listy, a aplikacja wpisze ją do gry za ciebie.

- **Nic do zapamiętywania**: szukaj według tego, co robi komenda, z objaśnieniem i przykładami. Są tu też ulubione, historia, zestawy ustawień i porównanie spawn cycle.
- **Ty zatwierdzasz**: sprawdź tekst w grze i naciśnij Enter. Aplikacja może nacisnąć Enter za ciebie, jeśli to włączysz, ale nigdy przy ustawieniach ani komendach administratora.
- **[Pobierz ją](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)**, rozpakuj plik zip i uruchom `CDOverlay.exe`. Ustaw KF2 w trybie okna bez ramek. To osobny plik do pobrania, bo element Warsztatu nie może zawierać aplikacji Windows. Aplikacja jest w tych samych 12 językach co mod, a jej kod źródłowy znajduje się w [`Overlay/`](Overlay/README.md).
- **Zanim jej użyjesz**: wysyła tylko naciśnięcia klawiszy. Nie czyta pamięci gry, nie zmienia jej plików i nie używa sieci. Umowa Steam zabrania makr i innej automatyzacji, a ani Valve, ani Tripwire nie zatwierdziły tej aplikacji, więc nie ma gwarancji, że nie wpłynie to na twoje konto. Nie ma podpisu cyfrowego, więc Windows może pokazać ostrzeżenie.

![Nakładka z komendami](docs/images/overlay.jpg)

### Trening
- **Powtórka fali** (`!cdretry`): po porażce drużyny zagłosujcie, aby rozegrać tę samą falę jeszcze raz z bronią i forsą z jej początku.
- **Tryb treningu** (`!cdpractice`): powtarzaj jedną falę. Bez numeru wybiera falę, na której drużyny na tym serwerze najczęściej przegrywają.
- **HUD treningu**: żywe zety, duże zety i następne oddziały.
- **Podsumowanie śmierci**: co trafiło cię w ostatnich 5 sekundach.

### Spawn cycle i trudność
- **Wynik i Tier** od S do D dla każdego cyklu, obok własnego Piekła na Ziemi z KF2 (`!cdscore`).
- **Rezultaty na twoim serwerze**: mecze, odsetek zwycięstw, śmierci i oceny graczy dla każdego cyklu (`!cdrate`).
- **Własne cykle** bez ponownej kompilacji, z edytorem internetowym, który liczy wynik podczas pisania.
- **Automatyczna trudność**, domyślnie wyłączona: tryb adaptacyjny podąża za tym, jak radzi sobie drużyna, a progresywny rośnie po każdej fali. Cykle można też generować z seeda.
- **Zasady pokoju**: tylko strzały w głowę, bez czasu zetów, szybkość i obrażenia zetów, kilku bossów, zamiana zetów, fale z jednym rodzajem zeta, miejsca spawnu.

### Statystyki i analiza
- **Po każdym meczu**: otrzymane obrażenia, duże zety, przebieg według fal, broń, forsa oraz ocena wkładu na czterech osiach (czyszczenie, duże zety, wsparcie, przetrwanie) względem twojej specjalizacji. Komandos i Sanitariusz mają też własne liczby.
- **Dlaczego drużyna poległa**: oś czasu z prawdopodobnymi przyczynami i kierunek, z którego presja była największa.
- **W przeglądarce**: mapy cieplne, zapis gry 2D, porównanie fala po fali z podobnymi meczami, postępy na mapach i trener, który podpowiada, co ćwiczyć dalej. Trener używa stałych reguł, a nie SI.
- **Rankingi** (`!cdlb`), **wyzwanie tygodniowe** (`!cdweekly`) i **odznaki** (`!cdbadges`).

| Lista Tier | Statystyki (przykładowe dane) |
|---|---|
| ![Lista Tier dla spawn cycle](docs/images/tierlist.jpg) | ![Mecz na stronie statystyk](docs/images/stats.jpg) |

### Drużyna i moderacja
- **Forsa drużyny** w czasie handlu: komu brakuje, a kto ma zapas na broń, którą planuje kupić. Jest też HUD drużyny i HUD widza.
- **Powrót do gry**: rozłączony gracz odzyskuje broń, pancerz i forsę. Jego miejsce jest rezerwowane przez kilka minut, a inni czekają w kolejce.
- **Dziennik czatu**, filtr słów, zgłoszenia graczy (`!cdreport`), wyciszanie, wyrzucanie i banowanie.

### Labs (pierwsze wersje)
Liczby są tymczasowe i zmienią się wraz z rozgrywką.

| Szablon | Zasady |
|---|---|
| **Roguelite** | Przy każdym handlu wybierz jedno z trzech ulepszeń |
| **Chaos** | Jedno zapowiedziane wydarzenie na falę: duże zety, szybsze zety lub nagroda za głowę |
| **Szarża na bossów** | Pięciu bossów z rzędu, z handlem pomiędzy |
| **Hardcore**, **Extreme Hardcore** | Mało powrotów po śmierci lub żadnego, mniej forsy, droższa amunicja, krótki handel |
| **Casual** | Drużyna może ponowić przegraną falę, dwa razy na mecz |
| **Director** | Tempo spawnów rośnie i słabnie razem z drużyną |
| **Custom Labs** | Połączenia dwóch szablonów, na które pozwala administrator |

### Training (pierwsza wersja)
- **Wolny trening** (klawisz `L` lub `!cdtrain`): naciśnij jeden przycisk, a zety będą przychodzić raz za razem. Każde podejście dostaje wynik za czas, celność, strzały w głowę i otrzymane obrażenia, a okno pokazuje twój rekord i postępy.
- **Kurs dla każdej specjalizacji**: dziesięć specjalizacji, po trzy poziomy, z wypożyczoną bronią. Aby zaliczyć, ukończ 5 z 6 podejść. Potem dostaniesz z powrotem własną broń.
- **Rozegraj porażkę ponownie**: zacznij około 25 sekund przed upadkiem drużyny. To przybliżenie tego, co się stało, a nie dokładna kopia.
- **Certyfikacja specjalizacji**: stałe próby z ocenami od brązu do mistrza. Na razie Rewolwerowiec, Strzelec wyborowy i SWAT.

#### Mapa treningowa, część CD Evolved
`KF-CDTrainingCenter` to własna mapa CD Evolved, stworzona wyłącznie do jego funkcji treningowych. Jest częścią elementu CD Evolved w Warsztacie, a nie osobnym elementem: zasubskrybuj moda, a dostaniesz też mapę.

- **Uruchom ją solo**, naciśnij „Gotowość”, a okno treningu otworzy się samo. Strona [Graj solo](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo) uruchamia ją bez konsoli. Jest tam też [program startowy dla Windows](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip), który sprawdza instalację, czeka na pobranie i tworzy skróty na pulpicie.
- **Pomieszczenia** do walki z dużymi zetami, strzelnica, walka wręcz i korytarze, z odległościami zaznaczonymi na podłodze.
- **Serwery** dostają ją razem z modem, ale nie ma jej w głosowaniu na mapę, dopóki administrator jej nie doda.
- Jej plików nie ma w tym repozytorium i nie jest objęta licencją GPL: zobacz [warunki](NOTICE.md).

![Mapa treningowa w akcji, z odległościami zaznaczonymi na podłodze](docs/images/practice-map.jpg)

### WebAdmin w nowej odsłonie
WebAdmin z KF2 dostaje nową aplikację administratora pod adresem `/ServerAdmin/cde/v2/`. Zaprojektowano ją od zera, bo starsze strony CD były długie, rozproszone i trudne do przeszukiwania.

- **Pulpit**: mecz, gracze, obciążenie serwera i szybkie akcje na jednym ekranie.
- **Ustawienia gry**: najpierw nazwy i objaśnienia, potem klucze ini. Szukaj, sprawdzaj, co odbiega od wartości domyślnych, i stosuj wszystkie zmiany razem.
- **Spawn cycle, profile pokoju, tryby gry i harmonogram**: wybierz cykl według Tier, zdecyduj się na Classic, Labs lub Training i przełączaj profile według dnia i godziny.
- **Serwer**: włączaj i wyłączaj funkcje, edytuj ekran powitalny w każdym języku i sprawdzaj, kto co zmienił, z możliwością cofnięcia.
- Działa na telefonie i w 12 językach. Gracze, bany, czat, głosowanie na mapę, rekordy i ustawienia serwera samego KF2 są teraz tutaj, każde z tym samym uprawnieniem administratora co wcześniej. Starsze strony są dostępne przez przełącznik na dole menu.

| Ustawienia gry | Tryby gry |
|---|---|
| ![Ustawienia gry w nowym WebAdmin](docs/images/admin-settings.jpg) | ![Tryby gry w nowym WebAdmin](docs/images/admin-modes.jpg) |

### Prowadzenie serwera
- **Skrypty konfiguracyjne** dla Windows i Linuksa oraz program uruchamiający do gry solo.
- **Watchdog**, który uruchamia ponownie zatrzymany lub zawieszony serwer i tworzy raporty o awariach bez danych osobowych. W Windows może też uruchomić serwer ponownie po aktualizacje z Warsztatu, gdy nikt nie gra.
- **Kontrola ustawień** (`!cdcheck`) pod kątem wartości, które do siebie nie pasują, i **historia zmian**, z której można je przywrócić (`!cdhistory`).
- **Wybór specjalizacji dostępnych dla graczy**. Zwykła szóstka jest włączona, a Berserkera, Destruktora, Podpalacza i Mistrza przetrwania można dodać w WebAdmin lub przez `!cdperks`. W treningu solo zawsze jest cała dziesiątka.
- **Kilka serwerów na jednym ekranie**, API stanu w formacie JSON oraz powiadomienia Discord o ukończeniach i ponownych uruchomieniach.

### Poprawki
- Awaria w pierwszej fali po zmianie mapy.
- Ustawienia włącz/wyłącz zapisywane w języku gry, których angielski serwer nie potrafił odczytać.
- Żądania z menu, które nie docierały do serwera dedykowanego.

## Instalacja

**Z Warsztatu Steam:** zasubskrybuj [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189). W przypadku serwera dedykowanego uruchom `tools\New-CDServer.ps1 -ServerDir <folder> -WorkshopId 3862165189` (Windows) lub `tools/new-cdserver.sh --dir <folder> --workshop-id 3862165189` (Linux): serwer będzie wtedy pobierał moda przez SteamCMD przy każdym uruchomieniu, a gracze pobiorą go po dołączeniu. Samo ręczne ustawienie `ServerSubscribedWorkshopItems=3862165189` nie wystarczy, bo w naszych testach serwer KF2 nie potrafił samodzielnie pobrać tego elementu.

**Ze źródeł** (Windows, z Killing Floor 2 i jego SDK):
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
Następnie:
- **Solo:** uruchom `tools\CDEvolved-Solo.bat -Unpublished` i wybierz mapę, poziom trudności i długość.
- **Serwer dedykowany:** utwórz pakiet przez `tools\Make-Dist.ps1`, a potem skonfiguruj serwer przez `tools\New-CDServer.ps1 -ServerDir <folder> -LocalPackage dist\package` (Windows) lub `tools/new-cdserver.sh --dir <folder> --local-package dist/package` (Linux). Każdy, kto dołącza, potrzebuje tych samych plików.

Tryb gry to `?Game=CDEvolved.CD_Survival`. Ustawienia są w `KFCDEvolved.ini`; ustawienia z Combined Edition nie są przenoszone. Używaj CD Evolved zamiast Combined Edition, a nie razem z nim.

## Pierwsze kroki w grze

| Wpisz | Aby |
|---|---|
| `!cdm` | otworzyć menu CD |
| `!cdh` | przeczytać przewodnik dla początkujących |
| `!cdw` | ponownie otworzyć ekran powitalny |
| `!mv` | zagłosować na mapę |
| `/` | otworzyć pasek komend |

## Języki i tłumaczenie
- **12 języków**: angielski, japoński, francuski, włoski, niemiecki, hiszpański (Hiszpania), polski, portugalski brazylijski, rosyjski, chiński uproszczony, chiński tradycyjny i koreański. Są w nich menu i komunikaty w grze, ekran powitalny, przewodnik dla początkujących, WebAdmin (razem z własnymi stronami WebAdmin z KF2), narzędzia internetowe i nakładka z komendami.
- **Każdy gracz widzi własny język.** Gra używa języka KF2, ekran powitalny ma wybór języka, a strony internetowe dostosowują się do przeglądarki.
- **Tłumaczenie czatu** (domyślnie wyłączone): gdy gracze używają różnych języków, każdy z nich dostaje linię także w swoim. Jeśli w jednym pokoju są gracze angielscy, japońscy i koreańscy, japońska linia dociera do pozostałych po angielsku i po koreańsku. Administrator wybiera MyMemory, Google Cloud Translation lub Azure Translator, a każdy gracz może tłumaczenie wyłączyć. Gdy jest włączone, linie czatu są wysyłane do tej usługi.
- **Stan tłumaczeń**: angielski i japoński są utrzymywane na bieżąco. Pozostałe dziesięć to szkice wspomagane maszynowo, których nie sprawdził jeszcze żaden rodzimy użytkownik języka. Poprawki są mile widziane jako issue lub pull request.

## Prywatność
Nic nie jest wysyłane na zewnętrzny serwer, chyba że administrator serwera włączy tłumaczenie czatu lub wpisy na Discordzie albo ustawi serwer rekordów. Statystyki meczów zostają na serwerze jako pliki JSON.

## Dokumentacja
- [Dokumentacja szczegółowa](docs/REFERENCE.md): wszystkie funkcje, komendy i ustawienia w szczegółach, kompilacja i dystrybucja
- [Funkcje](docs/FEATURES.md), [Plan rozwoju](docs/ROADMAP.md), [Architektura](docs/ARCHITECTURE.md) i [Zasady Labs](docs/LABS-RULES.md) (po japońsku)
- Narzędzia internetowe (lista Tier, analizator i edytor cykli, statystyki, lista komend): otwórz `page/index.html` w przeglądarce

<a id="credits"></a>
## Autorzy i podziękowania
CD Evolved istnieje, bo inni stworzyli Controlled Difficulty i przez lata utrzymywali je przy życiu. Szczerze dziękujemy wszystkim wcześniejszym twórcom:

| Twórca | Praca | Linki |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — oryginał | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Warsztat](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Warsztat](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Warsztat](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Warsztat: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Warsztat: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — na nim zbudowano CD Evolved | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Warsztat](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: tłumaczenie na tajski | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: tłumaczenie na chiński | [GitHub](https://github.com/zeno0207) |

Combined Edition używa też kodu z [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) i [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

Dziękujemy graczom ze społeczności CD, którzy napisali spawn cycle. Każdy cykl zachowuje nazwisko lub pseudonim autora; zebrano je z [Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## Licencja
[GNU General Public License v3.0](LICENSE), tak jak Combined Edition, którego zmodyfikowaną wersją jest CD Evolved. Repozytoria wcześniejszych wydań nie podają licencji. [NOTICE.md](NOTICE.md) wymienia właścicieli praw autorskich, wprowadzone zmiany i treści innych osób. Mapa treningowa w elemencie Warsztatu nie jest objęta GPL; ma własne warunki, także w NOTICE.md.

Killing Floor 2 jest dziełem Tripwire Interactive. CD Evolved nie jest tworzony, wspierany ani zatwierdzany przez Tripwire Interactive.
