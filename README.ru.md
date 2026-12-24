# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md) | **Русский** | [Português (Brasil)](README.pt-BR.md) | [ไทย](README.th.md)

> Это черновой машинный перевод, носитель языка его ещё не проверял. Основной считается английская версия.

Серверный мод Controlled Difficulty (CD) для **Killing Floor 2**. Он продолжает [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) от asapi, в основе которого лежит оригинальный [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) от Blackout, и добавляет меню вместо команд чата, инструменты для тренировки, Tier-лист циклов спавна, подробную статистику и переводы. Мод опирается на труд разработчиков, которые создали и развивали CD: см. [благодарности](#credits).

> **Состояние: 0.9.0, ещё не выпущен.** Работает в одиночной игре и на тестовом сервере, но с полной командой не проверялся. В Мастерской Steam его пока нет.

![Экран приветствия, который открывается при входе на сервер](docs/images/welcome.jpg)
*Экран приветствия, который открывается при входе на сервер*

## Что нового

**Не нужно помнить команды**
- Меню CD (`!cdm`), страница настроек с пояснением каждой из них (`!cdset`) и командная строка (`/`) с подсказками по мере ввода.
- Экран приветствия и руководство для новичков прямо в игре (`!cdh`) на 8 языках.
- Профили комнаты, которые выбирают голосованием, и коды настроек в одну строку.

**Тренировка**
- После гибели команды можно проголосовать за повтор той же волны (`!cdretry`) или повторять одну волну сколько угодно (`!cdpractice`).
- HUD для тренировки с живыми зедами и следующими отрядами, а также сводка урона за последние 5 секунд перед смертью.

**Понять цикл и свою игру**
- Все циклы спавна оценены по одной шкале, от S до D, и сравниваются с Hell on Earth самой KF2.
- После матча: урон, крупные зеды, вклад и показатели по перкам. Подробный разбор — на веб-страницах.
- Таблицы лидеров и недельное испытание. Матчи с повтором волны, читами, тренировкой или сменой настроек по ходу игры в рейтинг не идут.

**Управление сервером**
- Страницы WebAdmin: текущее состояние, настройки, циклы, рекорды, журнал чата и расписание.
- Игрок, потерявший связь, при возвращении получает своё оружие и Dosh, а место держится за ним несколько минут.
- Журнал чата, фильтр слов, жалобы, заглушение и бан. Перевод чата и сообщения в Discord — по желанию, по умолчанию выключены.

**Новые режимы (первые версии, по умолчанию выключены)**
- **Labs**: Roguelite, Chaos, Boss Rush, Hardcore, Casual, Director и их сочетания.
- **Training**: вызывайте нужных зедов, переиграйте гибель команды или пройдите испытание по перку.

Также исправлен вылет игры в первой волне после смены карты.

| Tier-лист | Статистика (примерные данные) |
|---|---|
| ![Tier-лист](docs/images/tierlist.jpg) | ![Статистика (примерные данные)](docs/images/stats.jpg) |

## Установка

**Мастерская Steam:** пока недоступно. Ссылка появится здесь после выпуска.

**Из исходного кода** (Windows, нужны Killing Floor 2 и её SDK):
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
- **Одиночная игра:** запустите `tools\CDEvolved-Solo.bat -Unpublished` и выберите карту, сложность и длину.
- **Выделенный сервер:** соберите пакет с помощью `tools\Make-Dist.ps1`, затем настройте сервер: в Windows — `tools\New-CDServer.ps1 -ServerDir <DIR> -LocalPackage dist\package`, в Linux — `tools/new-cdserver.sh --dir <DIR> --local-package dist/package`. Всем игрокам нужны те же файлы.

Режим игры: `?Game=CDEvolved.CD_Survival`, файл настроек: `KFCDEvolved.ini`. Настройки Combined Edition не переносятся. Используйте мод вместо Combined Edition, а не вместе с ним.

## Первые шаги в игре

| Введите | Чтобы |
|---|---|
| `!cdm` | открыть меню CD |
| `!cdh` | прочитать руководство для новичков |
| `!cdw` | снова открыть экран приветствия |
| `!mv` | проголосовать за карту |
| `/` | открыть командную строку |

## Языки
Английский и японский. Упрощённый и традиционный китайский, корейский, русский, бразильский португальский и тайский — черновые машинные переводы, которые носители языка ещё не проверяли. Исправления присылайте через Issue или Pull Request.

## Конфиденциальность
На внешние серверы ничего не отправляется, пока администратор не включит перевод чата или сообщения в Discord либо не укажет сервер рекордов. Данные матчей хранятся на сервере в файлах JSON.

## Документация
- [Справочник](docs/REFERENCE.md) (на английском): все функции, команды и настройки, сборка и распространение
- [Features](docs/FEATURES.md), [Roadmap](docs/ROADMAP.md), [Architecture](docs/ARCHITECTURE.md), [Labs rules](docs/LABS-RULES.md) (на японском)
- Веб-инструменты (Tier-лист, анализ и редактор циклов, статистика, список команд): откройте `page/index.html` в браузере

<a id="credits"></a>
## Благодарность прежним разработчикам
CD Evolved существует благодаря тем, кто годами создавал и поддерживал Controlled Difficulty. Искренне благодарим всех прежних разработчиков:

| Разработчик | Работа | Ссылки |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — оригинал | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — основа CD Evolved | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: тайский перевод | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: китайский перевод | [GitHub](https://github.com/zeno0207) |

В Combined Edition также использован код модов: [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) & [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

Спасибо игрокам сообщества CD, написавшим циклы спавна. Имя автора сохранено в каждом цикле; источники: [Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## Лицензия
[GNU General Public License v3.0](LICENSE), как и у Combined Edition: CD Evolved — его изменённая версия. В репозиториях более ранних версий лицензия не указана. Правообладатели, список изменений и чужие материалы перечислены в [NOTICE.md](NOTICE.md).

Killing Floor 2 создана Tripwire Interactive. CD Evolved не создан, не одобрен и не поддерживается Tripwire Interactive.
