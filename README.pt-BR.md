# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md) | [Русский](README.ru.md) | **Português (Brasil)** | [ไทย](README.th.md)

> Esta página é um rascunho de tradução automática, ainda não revisado por um falante nativo. A versão em inglês é a de referência.

Um mod de servidor Controlled Difficulty (CD) para **Killing Floor 2**. Ele dá continuidade ao [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), de asapi, que por sua vez se baseia no [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) original, de Blackout, e acrescenta menus para o que antes exigia comandos de chat, ferramentas de treino, uma Tier list dos ciclos de spawn, estatísticas detalhadas e traduções. Ele se apoia no trabalho dos desenvolvedores que criaram e continuaram o CD: veja os [agradecimentos](#credits).

> **Situação: 0.9.0, ainda não lançado.** Funciona no modo solo e em um servidor de teste, mas ainda não foi testado com uma equipe completa. O item da Oficina Steam ainda não foi publicado.

![A tela de boas-vindas, que abre ao entrar no servidor](docs/images/welcome.jpg)
*A tela de boas-vindas, que abre ao entrar no servidor*

## O que há de novo

**Jogue sem decorar comandos**
- Um menu do CD (`!cdm`), uma página que explica cada configuração (`!cdset`) e uma barra de comandos (`/`) que dá sugestões enquanto você digita.
- Tela de boas-vindas e guia para iniciantes dentro do jogo (`!cdh`), em 8 idiomas.
- Perfis de sala escolhidos por votação e códigos de configuração que cabem em uma linha.

**Treino**
- Depois de uma derrota da equipe, votem para repetir a mesma onda (`!cdretry`) ou repitam uma onda quantas vezes quiserem (`!cdpractice`).
- Um HUD de treino com os zeds vivos e os próximos esquadrões, e um resumo do dano dos últimos 5 segundos antes da morte.

**Conheça o ciclo e o seu jogo**
- Todos os ciclos de spawn são avaliados do mesmo jeito, de S a D, e comparados com o Hell on Earth do próprio KF2.
- Dano, zeds grandes, contribuição e números por perk após cada partida, com páginas web para ver os detalhes.
- Rankings e um desafio semanal. Partidas com repetição de onda, trapaças, treino ou configurações alteradas no meio não entram no ranking.

**Administre um servidor**
- Páginas do WebAdmin com estado ao vivo, configurações, ciclos, recordes, registro do chat e agenda.
- Quem cai recupera as armas e o Dosh ao voltar, e a vaga fica reservada por alguns minutos.
- Registro do chat, filtro de palavras, denúncias, silenciar e banir. Tradução do chat e avisos no Discord são opcionais e vêm desligados.

**Novas formas de jogar (primeiras versões, desligadas por padrão)**
- **Labs**: Roguelite, Chaos, Boss Rush, Hardcore, Casual, Director e combinações deles.
- **Training**: chame os zeds que quiser, refaça uma derrota da equipe ou faça uma prova de perk.

Também corrige o travamento na primeira onda após a troca de mapa.

| Tier list | Estatísticas (dados de exemplo) |
|---|---|
| ![Tier list](docs/images/tierlist.jpg) | ![Estatísticas (dados de exemplo)](docs/images/stats.jpg) |

## Instalação

**Oficina Steam:** ainda não disponível. O link ficará aqui quando for publicado.

**A partir do código-fonte** (Windows, com Killing Floor 2 e o SDK):
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
- **Solo:** execute `tools\CDEvolved-Solo.bat -Unpublished` e escolha o mapa, a dificuldade e a duração.
- **Servidor dedicado:** crie o pacote com `tools\Make-Dist.ps1` e configure o servidor com `tools\New-CDServer.ps1 -ServerDir <DIR> -LocalPackage dist\package` (Windows) ou `tools/new-cdserver.sh --dir <DIR> --local-package dist/package` (Linux). Todos os jogadores precisam dos mesmos arquivos.

O modo de jogo é `?Game=CDEvolved.CD_Survival` e as configurações ficam em `KFCDEvolved.ini`. As do Combined Edition não são aproveitadas. Use o CD Evolved no lugar do Combined Edition, não junto com ele.

## Primeiros passos no jogo

| Digite | Para |
|---|---|
| `!cdm` | abrir o menu do CD |
| `!cdh` | ler o guia para iniciantes |
| `!cdw` | abrir de novo a tela de boas-vindas |
| `!mv` | votar em um mapa |
| `/` | abrir a barra de comandos |

## Idiomas
Inglês e japonês. Chinês simplificado e tradicional, coreano, russo, português do Brasil e tailandês são rascunhos de tradução automática que nenhum falante nativo revisou ainda. Correções são bem-vindas por Issue ou Pull Request.

## Privacidade
Nada é enviado a servidores externos, a menos que o administrador ative a tradução do chat ou os avisos no Discord, ou defina um servidor de recordes. Os dados das partidas ficam no servidor em arquivos JSON.

## Documentação
- [Referência](docs/REFERENCE.md) (em inglês): todos os recursos, comandos e configurações, compilação e distribuição
- [Features](docs/FEATURES.md), [Roadmap](docs/ROADMAP.md), [Architecture](docs/ARCHITECTURE.md), [Labs rules](docs/LABS-RULES.md) (em japonês)
- Ferramentas web (Tier list, análise e editor de ciclos, estatísticas, lista de comandos): abra `page/index.html` no navegador

<a id="credits"></a>
## Agradecimentos aos desenvolvedores anteriores
O CD Evolved existe graças a quem criou e manteve vivo o Controlled Difficulty durante anos. Nosso sincero agradecimento a todos os desenvolvedores anteriores:

| Desenvolvedor | Trabalho | Links |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — o original | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — a base do CD Evolved | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: tradução para o tailandês | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: tradução para o chinês | [GitHub](https://github.com/zeno0207) |

O Combined Edition também usa código de: [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) & [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

Obrigado aos jogadores da comunidade CD que escreveram os ciclos de spawn. Cada ciclo mantém o nome do autor; eles foram reunidos de: [Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## Licença
[GNU General Public License v3.0](LICENSE), a mesma do Combined Edition, do qual o CD Evolved é uma versão modificada. Os repositórios das edições anteriores a ele não informam licença. [NOTICE.md](NOTICE.md) lista os detentores dos direitos, o que foi alterado e o conteúdo de terceiros.

Killing Floor 2 é da Tripwire Interactive. O CD Evolved não é feito, aprovado nem mantido pela Tripwire Interactive.
