# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [Français](README.fr.md) | [Italiano](README.it.md) | [Deutsch](README.de.md) | **Español** | [Polski](README.pl.md) | [Português (Brasil)](README.pt-BR.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md)

Un mod de servidor de Controlled Difficulty (CD) para **Killing Floor 2**. Continúa las funciones de [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), de asapi, que a su vez se basa en el [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) original de Blackout, y añade menús para lo que antes exigía un comando de chat, herramientas de práctica, una lista de Tier de los spawn cycles, estadísticas detalladas y traducciones. Se apoya en el trabajo de los desarrolladores que crearon y continuaron CD: consulta [Créditos y agradecimientos](#credits).

> **Estado: 0.12.0, beta.** Funciona en solitario y en un servidor de pruebas, pero no se ha probado con un equipo completo.

![La pantalla de bienvenida](docs/images/welcome.jpg)
*La pantalla de bienvenida, que se abre al entrar*

## Diseño
CD Evolved es un solo mod con tres familias. Cada servidor usa una de ellas.

| Familia | Qué es | Clasificación |
|---|---|---|
| **Classic** (por defecto) | Controlled Difficulty tal como lo conoces | Clasificación oficial |
| **Labs** | Reglas nuevas que probar, cada una en una plantilla | Una clasificación propia por plantilla, salvo Casual y Custom Labs |
| **Training** | Práctica y pruebas | Nunca clasifica |

- **Classic va primero.** Labs y Training solo se usan si el admin los elige. Sin ellos, una partida es CD puro.
- **Botones además de comandos.** Los comandos de chat siguen funcionando, y lo que antes exigía uno ahora tiene un menú con una explicación.
- **La dificultad, en números.** Todos los spawn cycles se puntúan con el mismo método, así que se pueden comparar entre sí.
- **Récords justos.** Las partidas con repeticiones, trucos, práctica o ajustes cambiados a mitad de partida no clasifican, y la partida dice por qué.
- **Tus datos se quedan en tu servidor.** No se envía nada fuera salvo que el admin lo configure.
- **Un solo estilo.** Los mismos paneles oscuros con un único tono ámbar, en el juego y en el navegador.

## Funciones

### Menús y ayuda
- **Menú de CD** (`!cdm`), con una **página de ajustes** que explica cada ajuste (`!cdset`), una **página de acciones** para votar, el mercader y marcarte como listo (`!cdact`), y una página que enumera y ejecuta todos los comandos.
- **Barra de comandos** (`/`): sugiere comandos y valores mientras escribes, y entiende las erratas. En el chat, las flechas arriba y abajo recuperan lo que escribiste antes.
- **Pantalla de bienvenida** (`!cdw`) y **guía para principiantes** dentro del juego (`!cdh`).
- **Perfiles de sala** elegidos por votación (`!cdprofile`) y **códigos de ajustes** que comparten toda una configuración en una línea (`!cdcode`, `!cdload`).
- **Votación de mapa** (`!mv`) que muestra cómo ha ido cada mapa en este servidor: porcentaje de victorias, oleada media, dónde caen los equipos.

### La ventana de comandos, integrada en CD Evolved (Windows, beta)
Una pequeña aplicación de Windows propia de CD Evolved: pulsa `F10` sobre el juego, elige un comando de una lista y la aplicación lo escribe en el juego por ti.

- **Nada que memorizar**: busca por lo que hace un comando, con explicación y ejemplos. También incluye favoritos, historial, ajustes guardados y una comparación de los spawn cycles.
- **Tú confirmas**: revisa el texto en el juego y pulsa Intro. La aplicación puede pulsar Intro por ti si lo activas, pero nunca con los comandos de ajustes o de admin.
- **[Descárgala](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)**, extrae el zip y ejecuta `CDOverlay.exe`. Pon KF2 en modo sin bordes (Borderless). Se descarga aparte porque un elemento del Workshop no puede incluir una aplicación de Windows. Está en los mismos 12 idiomas que el mod, y su código fuente está en [`Overlay/`](Overlay/README.md).
- **Antes de usarla**: solo envía pulsaciones de teclas. No lee la memoria del juego, no cambia sus archivos ni usa la red. El acuerdo de Steam prohíbe las macros y otras formas de automatización, y ni Valve ni Tripwire han aprobado esta aplicación, así que no hay garantía de que tu cuenta no se vea afectada. No tiene firma de código, por lo que Windows puede mostrar un aviso.

![La ventana de comandos](docs/images/overlay.jpg)

### Práctica
- **Repetir oleada** (`!cdretry`): cuando cae el equipo, votad para volver a jugar la misma oleada con las armas y el dinero que teníais.
- **Modo de práctica** (`!cdpractice`): repite una oleada. Sin número, elige aquella en la que más caen los equipos en este servidor.
- **HUD de práctica**: los zeds vivos, los grandes y los próximos escuadrones.
- **Resumen de tu muerte**: qué te golpeó en tus últimos 5 segundos.

### Spawn cycles y dificultad
- **Puntuación y Tier** de S a D para cada ciclo, junto al Infernal propio de KF2 (`!cdscore`).
- **Resultados en tu servidor**: partidas, porcentaje de victorias, muertes y valoraciones de los jugadores por ciclo (`!cdrate`).
- **Tus propios ciclos** sin volver a compilar, con un editor web que los puntúa mientras escribes.
- **Dificultad automática**, desactivada por defecto: la adaptativa sigue cómo le va al equipo y la progresiva sube tras cada oleada. También se pueden generar ciclos a partir de una semilla.
- **Reglas de sala**: solo disparos a la cabeza, sin momento zed, velocidad y daño de los zeds, varios jefes, sustitución de zeds, oleadas de un solo tipo de zed, zonas de aparición.

### Estadísticas y análisis
- **Tras cada partida**: daño recibido, zeds grandes, tendencias por oleada, armas, dinero y una valoración de la contribución en cuatro ejes (limpieza, zeds grandes, apoyo, supervivencia) medida según tu especialización. El comando y el médico de campo tienen datos propios.
- **Por qué cayó el equipo**: una cronología con las causas probables y la dirección que estuvo bajo más presión.
- **En la web**: mapas de calor, una repetición 2D, una comparación oleada a oleada con partidas similares, el progreso por mapa y un entrenador que sugiere qué practicar a continuación. El entrenador usa reglas fijas, no IA.
- **Clasificaciones** (`!cdlb`), un **desafío semanal** (`!cdweekly`) e **insignias** (`!cdbadges`).

| Lista de Tier | Estadísticas (datos de ejemplo) |
|---|---|
| ![Lista de Tier de los spawn cycles](docs/images/tierlist.jpg) | ![Una partida en la página de estadísticas](docs/images/stats.jpg) |

### Equipo y moderación
- **Dinero del equipo** en el tiempo de mercader: a quién le falta y a quién le sobra para las armas que piensa comprar. También hay un HUD de equipo y otro de espectador.
- **Volver a entrar**: quien pierde la conexión recupera sus armas, su armadura y su dinero. Su puesto se reserva unos minutos y los demás esperan en una cola.
- **Registro del chat**, filtro de palabras, denuncias de jugadores (`!cdreport`), silenciar, expulsar y vetar.

### Labs (primeras versiones)
Los números son provisionales y cambiarán a medida que se juegue.

| Plantilla | Reglas |
|---|---|
| **Roguelite** | Elige una de tres mejoras en cada mercader |
| **Chaos** | Un evento anunciado por oleada: zeds grandes, zeds más rápidos o una recompensa |
| **Boss Rush** | Cinco jefes seguidos, con un mercader entre ellos |
| **Hardcore**, **Extreme Hardcore** | Pocos regresos tras morir o ninguno, menos dinero, munición más cara, un mercader corto |
| **Casual** | El equipo puede repetir una oleada perdida, dos veces por partida |
| **Director** | El ritmo de aparición sube y descansa según el equipo |
| **Custom Labs** | Mezclas de dos plantillas que permite el admin |

### Training (primera versión)
- **Free Practice** (tecla `L` o `!cdtrain`): pulsa un botón y los zeds vienen una y otra vez. Cada intento recibe una puntuación según tu tiempo, tu precisión, tus disparos a la cabeza y el daño recibido, y la ventana muestra tu mejor marca y tu progreso.
- **Un curso para cada clase**: diez clases con tres niveles cada una y armas prestadas. Supera 5 de 6 intentos para aprobar. Al terminar recuperas tus armas.
- **Volver a jugar una caída**: empieza unos 25 segundos antes de que cayera el equipo. Se parece a lo que pasó, pero no es una copia exacta.
- **Perk Certification**: pruebas fijas con notas de Bronze a Master. Por ahora, pistolero, tirador y SWAT.

#### El mapa de práctica, integrado en CD Evolved
`KF-CDTrainingCenter` es el mapa propio de CD Evolved, hecho solo para sus funciones de práctica. Forma parte del elemento de CD Evolved en el Workshop, no es un elemento aparte: si te suscribes al mod, ya tienes el mapa.

- **Empiézalo en solitario**, pulsa Listo y la ventana de práctica se abre sola. La página [Jugar solo](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo) lo inicia sin la consola. También tiene una [herramienta de inicio para Windows](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip) que comprueba la instalación, espera a la descarga y crea accesos directos en el escritorio.
- **Salas** para zeds grandes, una galería de tiro, cuerpo a cuerpo y pasillos, con la distancia marcada en el suelo.
- **Los servidores** lo reciben con el mod, pero no está en la votación de mapa salvo que el admin lo añada.
- Sus archivos no están en este repositorio y no tiene licencia GPL: consulta [las condiciones](NOTICE.md).

![El mapa de práctica en acción, con las distancias marcadas en el suelo](docs/images/practice-map.jpg)

### WebAdmin, rediseñado
El WebAdmin de KF2 recibe una nueva aplicación de administración en `/ServerAdmin/cde/v2/`. Se diseñó desde cero, porque las páginas antiguas de CD eran largas, estaban dispersas y costaba buscar en ellas.

- **Panel**: la partida, los jugadores, la carga del servidor y las acciones rápidas en una sola pantalla.
- **Ajustes de partida**: primero los nombres y las explicaciones, después las claves del ini. Busca, mira qué no tiene su valor por defecto y aplica todos los cambios juntos.
- **Spawn cycles, perfiles de sala, modos de juego y horario**: elige un ciclo por Tier, elige Classic, Labs o Training, y cambia de perfil según el día y la hora.
- **Servidor**: activa y desactiva funciones, edita la pantalla de bienvenida en cada idioma y mira quién cambió qué, con posibilidad de deshacerlo.
- Funciona en el móvil y en 12 idiomas. Los jugadores, los baneos, el chat, la votación de mapa, los récords y los ajustes del servidor del propio KF2 están todos aquí, cada uno con el permiso de administrador que ya tenía. Las páginas antiguas siguen a un cambio de distancia, al final del menú.

| Ajustes de partida | Modos de juego |
|---|---|
| ![Ajustes de partida en el nuevo WebAdmin](docs/images/admin-settings.jpg) | ![Modos de juego en el nuevo WebAdmin](docs/images/admin-modes.jpg) |

### Llevar un servidor
- **Scripts de instalación** para Windows y Linux, y un lanzador para jugar solo.
- **Vigilante** que reinicia un servidor que se detiene o se cuelga, con informes de cuelgue que omiten los datos personales. En Windows también puede reiniciar para actualizar el Workshop cuando nadie está jugando.
- **Revisión de ajustes** (`!cdcheck`) para valores que no encajan entre sí, y un **historial de cambios** desde el que puedes restaurar (`!cdhistory`).
- **Elige qué clases pueden usar los jugadores**. Las seis habituales están activas; Berserker, Exp. en demolición, Pirómano y Superviviente se añaden en WebAdmin o con `!cdperks`. La práctica en solitario ofrece siempre las diez.
- **Varios servidores en una pantalla**, una API de estado en JSON y avisos en Discord de victorias y reinicios.

### Correcciones
- El cuelgue en la primera oleada tras un cambio de mapa.
- Los ajustes de sí o no guardados en el idioma del juego, que un servidor en inglés no podía leer.
- Las peticiones de los menús que no llegaban a un servidor dedicado.

## Instalación

**Desde Steam Workshop:** suscríbete a [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189). Para un servidor dedicado, ejecuta `tools\New-CDServer.ps1 -ServerDir <folder> -WorkshopId 3862165189` (Windows) o `tools/new-cdserver.sh --dir <folder> --workshop-id 3862165189` (Linux): así el servidor obtiene el mod con SteamCMD cada vez que arranca y los jugadores lo descargan al entrar. No basta con poner a mano `ServerSubscribedWorkshopItems=3862165189`, porque en nuestras pruebas el servidor de KF2 no pudo descargar el elemento por sí solo.

**Desde el código fuente** (Windows, con Killing Floor 2 y su SDK):
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
Después:
- **En solitario:** ejecuta `tools\CDEvolved-Solo.bat -Unpublished` y elige un mapa, una dificultad y una duración.
- **Servidor dedicado:** crea el paquete con `tools\Make-Dist.ps1` y configura el servidor con `tools\New-CDServer.ps1 -ServerDir <folder> -LocalPackage dist\package` (Windows) o `tools/new-cdserver.sh --dir <folder> --local-package dist/package` (Linux). Todos los que entren necesitan los mismos archivos.

El modo de juego es `?Game=CDEvolved.CD_Survival`. Los ajustes están en `KFCDEvolved.ini`; los de Combined Edition no se conservan. Usa CD Evolved en lugar de Combined Edition, no junto a él.

## Primeros pasos en el juego

| Escribe | Para |
|---|---|
| `!cdm` | abrir el menú de CD |
| `!cdh` | leer la guía para principiantes |
| `!cdw` | volver a abrir la pantalla de bienvenida |
| `!mv` | votar un mapa |
| `/` | abrir la barra de comandos |

## Idiomas y traducción
- **12 idiomas**: inglés, japonés, francés, italiano, alemán, español (España), polaco, portugués de Brasil, ruso, chino simplificado, chino tradicional y coreano. Están en todos ellos los menús y mensajes del juego, la pantalla de bienvenida, la guía para principiantes, WebAdmin (incluidas las páginas propias del WebAdmin de KF2), las herramientas web y la ventana de comandos.
- **Cada jugador ve el suyo.** El juego sigue el idioma de KF2, la pantalla de bienvenida tiene un selector de idioma y las páginas web siguen el del navegador.
- **Traducción del chat** (desactivada por defecto): cuando los jugadores usan idiomas distintos, cada uno recibe además la línea en el suyo. Con jugadores ingleses, japoneses y coreanos en una sala, una línea en japonés llega a los demás en inglés y en coreano. El admin elige MyMemory, Google Cloud Translation o Azure Translator, y cada jugador puede desactivarla. Mientras está activada, las líneas del chat se envían a ese servicio.
- **Estado de las traducciones**: el inglés y el japonés se mantienen al día. Los otros diez son borradores hechos con ayuda de una máquina que ningún hablante nativo ha revisado aún. Se agradecen las correcciones en forma de issue o pull request.

## Privacidad
No se envía nada a un servidor externo salvo que el admin del servidor active la traducción del chat o las publicaciones en Discord, o configure un servidor de récords. Las estadísticas de las partidas se quedan en el servidor como archivos JSON.

## Documentación
- [Referencia](docs/REFERENCE.md): todas las funciones, comandos y ajustes en detalle, compilación y distribución
- [Funciones](docs/FEATURES.md), [Hoja de ruta](docs/ROADMAP.md), [Arquitectura](docs/ARCHITECTURE.md) y [Reglas de Labs](docs/LABS-RULES.md) (en japonés)
- Herramientas web (lista de Tier, analizador y editor de ciclos, estadísticas, lista de comandos): abre `page/index.html` en un navegador

<a id="credits"></a>
## Créditos y agradecimientos
CD Evolved existe porque otros crearon Controlled Difficulty y lo mantuvieron vivo durante años. Nuestro sincero agradecimiento a todos los desarrolladores anteriores:

| Desarrollador | Trabajo | Enlaces |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — el original | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — la base de CD Evolved | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: traducción al tailandés | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: traducción al chino | [GitHub](https://github.com/zeno0207) |

Combined Edition también usa código de [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) y [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

Gracias a los jugadores de la comunidad de CD que escribieron los spawn cycles. Cada ciclo conserva el nombre de su autor; se recopilaron de [Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## Licencia
[GNU General Public License v3.0](LICENSE), igual que Combined Edition, de la que CD Evolved es una versión modificada. Los repositorios de las ediciones anteriores no indican ninguna licencia. [NOTICE.md](NOTICE.md) enumera los titulares de los derechos de autor, lo que se ha cambiado y el contenido de terceros. El mapa de práctica del elemento del Workshop no tiene licencia GPL; tiene sus propias condiciones, también en NOTICE.md.

Killing Floor 2 es de Tripwire Interactive. Tripwire Interactive no ha creado CD Evolved, no lo respalda ni le da soporte.
