# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [Français](README.fr.md) | [Italiano](README.it.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Polski](README.pl.md) | **Português (Brasil)** | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md)

> Esta página é um rascunho de tradução automática, ainda não revisado por um falante nativo. A versão em inglês é a de referência.

Um mod de servidor Controlled Difficulty (CD) para **Killing Floor 2**. Ele dá continuidade ao [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), de asapi, que por sua vez se baseia no [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) original, de Blackout, e acrescenta menus para o que antes exigia comandos de chat, ferramentas de treino, uma Tier list dos ciclos de spawn, estatísticas detalhadas e traduções. Ele se apoia no trabalho dos desenvolvedores que criaram e continuaram o CD: veja os [agradecimentos](#credits).

> **Situação: 0.12.0, beta.** Funciona no modo solo e em um servidor de teste, mas ainda não foi testado com uma equipe completa.

![A tela de boas-vindas, que abre ao entrar no servidor](docs/images/welcome.jpg)
*A tela de boas-vindas, que abre ao entrar no servidor*

## Princípios
O CD Evolved é um único mod com três famílias de modos. Cada servidor roda uma delas.

| Família | O que é | Ranking |
|---|---|---|
| **Classic** (padrão) | O Controlled Difficulty que você já conhece | Ranking oficial |
| **Labs** | Regras novas para experimentar, cada uma em um modelo | Um ranking próprio por modelo, exceto Casual e Custom Labs |
| **Training** | Treino e provas | Fora do ranking |

- **O Classic vem primeiro.** Labs e Training só rodam quando o administrador escolhe. Sem eles, a partida é o CD de sempre.
- **Comandos e botões.** Os comandos de chat continuam funcionando, e o que antes exigia um agora também tem um menu com explicação.
- **Dificuldade em números.** Todos os ciclos de spawn são pontuados pelo mesmo método e podem ser comparados.
- **Registros justos.** Partidas com nova tentativa, trapaças, treino ou configurações alteradas no meio não entram no ranking, e o motivo é mostrado.
- **Seus dados ficam no seu servidor.** Nada é enviado para fora, a menos que o administrador configure.
- **Um só visual.** Os mesmos painéis escuros com um único tom âmbar no jogo e no navegador.

## Recursos

### Menus e orientação
- **Menu do CD** (`!cdm`): **página de configurações** que explica cada uma (`!cdset`), **página de ações** para votos, comerciante e pronto (`!cdact`) e uma página que lista e executa todos os comandos.
- **Barra de comandos** (`/`): sugere comandos e valores enquanto você digita e entende erros de digitação. No chat, as teclas para cima e para baixo trazem o que você digitou antes.
- **Tela de boas-vindas** (`!cdw`) e **guia para iniciantes** dentro do jogo (`!cdh`).
- **Perfis de sala** escolhidos por voto (`!cdprofile`) e **códigos de configuração** que compartilham tudo em uma linha (`!cdcode`, `!cdload`).
- **Votação de mapa** (`!mv`): mostra, para cada mapa neste servidor, a taxa de vitória, a onda média alcançada e as ondas em que as equipes mais caem.

### O overlay de comandos, parte do CD Evolved (Windows, beta)
Um pequeno aplicativo do CD Evolved para Windows: aperte `F10` sobre o jogo, escolha um comando na lista e o aplicativo o digita no jogo para você.

- **Nada para decorar**: busque pelo que o comando faz, com explicação e exemplos. Há também favoritos, histórico, predefinições de configurações e comparação dos ciclos de spawn.
- **Você confirma**: confira o texto no jogo e aperte Enter. Dá para deixar o aplicativo apertar Enter, mas nunca para configurações ou comandos de administrador.
- **[Baixe](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)**, extraia o zip e execute `CDOverlay.exe`. Deixe o KF2 em janela sem bordas. É um download separado, porque um item do Workshop não pode conter um aplicativo do Windows. A interface está nos mesmos 12 idiomas do mod, e o código-fonte está em [`Overlay/`](Overlay/README.md).
- **Antes de usar**: ele só envia teclas. Não lê a memória do jogo, não altera arquivos e não usa a rede. O acordo do Steam proíbe macros e outras automações, e nem a Valve nem a Tripwire aprovaram este aplicativo, então não há garantia de que sua conta não seja afetada. Ele não tem assinatura digital, e o Windows pode mostrar um aviso.

![O overlay de comandos](docs/images/overlay.jpg)

### Treino
- **Repetir a onda** (`!cdretry`): depois que a equipe cai, vote para jogar a mesma onda de novo com as armas e o Dosh do início dela.
- **Modo de treino** (`!cdpractice`): repete uma onda. Sem número, escolhe aquela em que este servidor mais cai.
- **HUD de treino**: os Zeds vivos, os grandes e os próximos esquadrões.
- **Resumo da morte**: o que atingiu você nos últimos 5 segundos.

### Ciclos de spawn e dificuldade
- **Pontuação e Tier** de S a D para cada ciclo, ao lado do Hell on Earth do próprio KF2 (`!cdscore`).
- **Resultados no seu servidor**: partidas, taxa de vitória, mortes e notas dos jogadores por ciclo (`!cdrate`).
- **Seus próprios ciclos** sem recompilar, com um editor na web que pontua enquanto você edita.
- **Dificuldade automática** (desligada por padrão): Adaptive acompanha a situação da equipe, Progressive aumenta a cada onda. Também dá para gerar ciclos a partir de uma semente.
- **Regras da sala**: só tiros na cabeça, sem ZED time, velocidade e dano dos Zeds, vários chefes, troca de Zeds, ondas de um só Zed, locais de spawn.

### Estatísticas e análise
- **Depois da partida**: dano recebido, Zeds grandes, evolução por onda, armas, Dosh e uma nota de contribuição em quatro eixos (limpeza, grandes, apoio, sobrevivência) comparada ao padrão da sua classe. Comando e Médico de Campo têm números próprios.
- **Por que a equipe caiu**: uma linha do tempo com as causas prováveis e a direção que sofreu mais pressão.
- **Na web**: mapas de calor, replay 2D, comparação onda a onda com partidas parecidas, progresso por mapa e um treinador que sugere o que praticar. O treinador usa regras fixas, não IA.
- **Ranking** (`!cdlb`), **desafio semanal** (`!cdweekly`) e **medalhas** (`!cdbadges`).

| Tabela de Tier | Estatísticas (dados de exemplo) |
|---|---|
| ![Tabela de Tier dos ciclos de spawn](docs/images/tierlist.jpg) | ![Uma partida na página de estatísticas](docs/images/stats.jpg) |

### Equipe e moderação
- **Dosh da equipe** durante o comerciante: quem está sem dinheiro e quem tem sobrando para as armas que pretende comprar. Há também um HUD da equipe e um para espectadores.
- **Volta à partida**: quem cai recupera armas, armadura e Dosh ao voltar. A vaga fica reservada por alguns minutos, e os outros esperam em fila.
- **Registro do chat**, filtro de palavras, denúncias (`!cdreport`), silenciar, expulsar e banir.

### Labs (primeiras versões)
Os números são provisórios e vão mudar conforme o jogo.

| Modelo | Regras |
|---|---|
| **Roguelite** | Escolha uma entre três melhorias a cada comerciante |
| **Chaos** | Um evento anunciado por onda: Zeds grandes, Zeds mais rápidos ou uma recompensa |
| **Boss Rush** | Cinco chefes seguidos, com comerciante entre eles |
| **Hardcore**, **Extreme Hardcore** | Poucos retornos após a morte ou nenhum, menos Dosh, munição mais cara, comerciante curto |
| **Casual** | A equipe pode repetir uma onda perdida, duas vezes por partida |
| **Director** | O ritmo dos spawns sobe e descansa conforme a equipe |
| **Custom Labs** | Combinações de dois modelos permitidas pelo administrador |

### Training (primeira versão)
- **Treino livre** (tecla `L` ou `!cdtrain`): aperte um botão e os Zeds voltam várias vezes. Cada tentativa recebe uma pontuação pelo tempo, precisão, tiros na cabeça e dano recebido, e a janela mostra seu melhor resultado e seu progresso.
- **Um curso para cada classe**: dez classes, três níveis cada, com armas emprestadas. Conclua 5 de 6 tentativas para passar. No fim, suas armas voltam para você.
- **Rejogar uma derrota**: começa cerca de 25 segundos antes da queda da equipe. É uma situação parecida, não uma cópia exata.
- **Certificação de classe**: provas fixas com notas de Bronze a Master. Por enquanto, Pistoleiro, Atirador de Elite e SWAT.

#### O mapa de treino, incluído no CD Evolved
`KF-CDTrainingCenter` é o mapa próprio do CD Evolved, feito só para os recursos de treino dele. Não é um item separado: faz parte do item do CD Evolved no Workshop, e quem assina o mod já recebe o mapa.

- **Abra sozinho**, clique em Pronto no lobby e a janela de treino abre sozinha. A página [Play solo](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo) inicia o mapa sem o console. Há também uma [ferramenta de início para Windows](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip) que confere a instalação, espera o download e cria atalhos na área de trabalho.
- **Salas** para Zeds grandes, campo de tiro, corpo a corpo e corredores, com a distância marcada no chão.
- **Servidores** recebem o mapa com o mod, mas ele não aparece na votação de mapas a menos que o administrador o adicione.
- Os arquivos do mapa não estão neste repositório, e ele não está sob a GPL: veja [os termos](NOTICE.md).

![O mapa de treino, com a distância marcada no chão](docs/images/practice-map.jpg)

### WebAdmin redesenhado
O WebAdmin do KF2 ganhou um novo painel de administração (`/ServerAdmin/cde/v2/`). Ele foi refeito do zero porque as páginas antigas do CD eram longas, espalhadas e difíceis de pesquisar.

- **Painel**: a partida, os jogadores, a carga do servidor e as ações rápidas em uma só tela.
- **Configurações do jogo**: primeiro o nome e a explicação, com a chave do ini ao lado. Pesquise, veja só o que não está no padrão e aplique tudo de uma vez.
- **Ciclos, perfis de sala, modos de jogo e agenda**: escolha um ciclo pelo Tier, alterne entre Classic, Labs e Training e troque de perfil por dia e hora.
- **Servidor**: ligue e desligue recursos, edite a tela de boas-vindas em cada idioma e veja quem mudou o quê, com opção de restaurar.
- Funciona no celular e em 12 idiomas. Jogadores, banimentos, chat, votação de mapa, registros e as configurações de servidor do próprio KF2 estão todos aqui, cada um com a permissão de administrador que já tinha. As páginas antigas continuam a um botão de distância, no fim do menu.

| Configurações do jogo | Modos de jogo |
|---|---|
| ![Configurações do jogo no novo WebAdmin](docs/images/admin-settings.jpg) | ![Modos de jogo no novo WebAdmin](docs/images/admin-modes.jpg) |

### Operação do servidor
- **Scripts de instalação** para Windows e Linux e um iniciador para jogar solo.
- **Vigia** que reinicia o servidor quando ele para ou trava, com relatórios de falha sem dados pessoais. No Windows, também pode reiniciar para atualizações do Workshop quando ninguém está jogando.
- **Verificação das configurações** (`!cdcheck`) para valores que não combinam e **histórico de mudanças** que pode ser restaurado (`!cdhistory`).
- **Escolha quais classes os jogadores podem usar**. As seis de sempre vêm ativas; Berserker, Demolidora, Incendiária e Sobrevivente podem ser adicionadas no WebAdmin ou com `!cdperks`. O treino solo sempre oferece as dez.
- **Vários servidores em uma tela**, API de status em JSON e avisos no Discord sobre vitórias e reinícios.

### Correções
- A falha na primeira onda depois de trocar de mapa.
- Opções de ligar e desligar salvas no idioma do jogo, que um servidor em inglês não conseguia ler.
- Ações dos menus que às vezes não chegavam ao servidor dedicado.

## Instalação

**Oficina Steam:** inscreva-se em [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189). Para um servidor dedicado, execute `tools\New-CDServer.ps1 -ServerDir <DIR> -WorkshopId 3862165189` (Windows) ou `tools/new-cdserver.sh --dir <DIR> --workshop-id 3862165189` (Linux): o servidor obtém o mod com o SteamCMD a cada início, e os jogadores o baixam ao entrar. Definir `ServerSubscribedWorkshopItems=3862165189` manualmente não basta, porque o servidor do KF2 não conseguiu baixar o item sozinho nos nossos testes.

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

## Idiomas e tradução
- **12 idiomas**: inglês, japonês, francês, italiano, alemão, espanhol (Espanha), polonês, português do Brasil, russo, chinês simplificado, chinês tradicional e coreano. Os menus e mensagens do jogo, a tela de boas-vindas, o guia para iniciantes, o WebAdmin (incluindo as páginas do próprio KF2), as ferramentas web e o overlay de comandos estão em todos eles.
- **Cada jogador vê o seu.** O jogo segue o idioma do KF2, a tela de boas-vindas permite escolher, e as páginas web seguem o navegador.
- **Tradução do chat** (desligada por padrão): quando os jogadores usam idiomas diferentes, cada um também recebe a mensagem no seu. Em uma sala com inglês, japonês e coreano, uma frase em japonês chega aos outros em inglês e em coreano. O administrador escolhe MyMemory, Google Cloud Translation ou Azure Translator, e cada jogador pode desligar a sua. Enquanto estiver ligada, as mensagens do chat são enviadas a esse serviço.
- **Situação das traduções**: inglês e japonês são mantidos. Os outros dez são rascunhos feitos com ajuda de tradução automática que nenhum falante nativo revisou ainda. Correções são bem-vindas por Issue ou Pull Request.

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
[GNU General Public License v3.0](LICENSE), a mesma do Combined Edition, do qual o CD Evolved é uma versão modificada. Os repositórios das edições anteriores a ele não informam licença. [NOTICE.md](NOTICE.md) lista os detentores dos direitos, o que foi alterado e o conteúdo de terceiros. O mapa de treino do item do Workshop não está sob a GPL; ele tem termos próprios, também em NOTICE.md.

Killing Floor 2 é da Tripwire Interactive. O CD Evolved não é feito, aprovado nem mantido pela Tripwire Interactive.
