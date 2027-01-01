# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [Français](README.fr.md) | [Italiano](README.it.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Polski](README.pl.md) | [Português (Brasil)](README.pt-BR.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | **한국어**

> 이 페이지는 기계 번역을 바탕으로 한 초안이며 원어민의 검수를 받지 않았습니다. 영어판을 기준으로 합니다.

**Killing Floor 2**용 Controlled Difficulty(CD) 서버 모드입니다. asapi의 [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) 기능을 이어받았으며, 그 바탕은 Blackout의 원조 [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty)입니다. 여기에 채팅 명령어 없이 쓰는 메뉴, 연습 도구, 스폰 사이클 Tier 표, 자세한 전적, 다국어 지원을 더했습니다. CD를 만들고 이어 온 개발자들의 작업 위에 만들어졌습니다. [감사의 말](#credits)을 참고하세요.

> **현재 상태: 0.12.1, 베타.** 솔로와 테스트 서버에서는 동작하지만, 정원이 찬 팀으로는 아직 시험하지 않았습니다.

![서버에 참가하면 열리는 환영 화면](docs/images/welcome.jpg)
*서버에 참가하면 열리는 환영 화면*

## 설계 방침
CD Evolved는 하나의 모드이며, 플레이 방식을 세 가지 계열로 나눕니다. 서버는 그중 하나로 동작합니다.

| 계열 | 내용 | 랭킹 |
|---|---|---|
| **Classic**(기본값) | 익숙한 그대로의 Controlled Difficulty | 공식 랭킹 |
| **Labs** | 새로운 규칙을 시험하는 곳. 규칙마다 템플릿이 있음 | 템플릿별 전용 랭킹(Casual과 Custom Labs는 제외) |
| **Training** | 연습과 시험 | 대상 아님 |

- **Classic이 먼저입니다.** Labs와 Training은 관리자가 선택했을 때만 동작합니다. 선택하지 않으면 경기는 평소의 CD입니다.
- **명령어로도, 버튼으로도.** 채팅 명령어는 그대로 쓸 수 있고, 명령어가 필요했던 조작에는 설명이 있는 메뉴도 있습니다.
- **난이도를 숫자로.** 모든 스폰 사이클을 같은 방법으로 채점하므로 서로 비교할 수 있습니다.
- **공정한 기록.** 재도전, 치트, 연습, 경기 중 설정 변경이 있었던 경기는 랭킹에 들어가지 않으며 이유도 표시됩니다.
- **데이터는 서버 안에.** 관리자가 설정하지 않는 한 외부로 아무것도 보내지 않습니다.
- **통일된 디자인.** 게임 안과 브라우저 모두 어두운 패널에 호박색 하나를 사용합니다.

## 기능

### 메뉴와 안내
- **CD 메뉴**(`!cdm`): 모든 설정에 설명이 있는 **설정 페이지**(`!cdset`), 투표·상인·준비를 위한 **조작 페이지**(`!cdact`), 모든 명령어를 찾아 실행하는 페이지.
- **명령어 바**(`/`): 입력하는 동안 명령어와 값을 추천하고 오타도 알아봅니다. 채팅창에서는 위아래 키로 이전에 입력한 내용을 불러옵니다.
- **환영 화면**(`!cdw`)과 게임 안에서 읽는 **초보자 가이드**(`!cdh`).
- 투표로 고르는 **방 프로필**(`!cdprofile`)과 설정 전체를 한 줄로 공유하는 **설정 코드**(`!cdcode`, `!cdload`).
- **맵 투표**(`!mv`): 이 서버에서의 승률, 평균 도달 웨이브, 전멸이 많은 웨이브를 맵마다 보여 줍니다.

### CD Evolved에 포함된 명령어 오버레이(Windows, 베타)
CD Evolved 전용 소형 Windows 앱입니다. 게임 중에 `F10`을 누르고 목록에서 명령어를 고르면 앱이 게임에 입력해 줍니다.

- **외울 것이 없습니다**: 하려는 일로 검색할 수 있고 설명과 예시가 있습니다. 즐겨찾기, 기록, 설정 프리셋, 스폰 사이클 비교도 있습니다.
- **확정은 직접**: 게임에 입력된 글자를 확인하고 Enter를 누릅니다. Enter까지 맡기도록 켤 수 있지만, 설정 변경과 관리자 명령어는 자동으로 확정하지 않습니다.
- **[다운로드](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Overlay.zip)** 후 zip을 풀고 `CDOverlay.exe`를 실행하세요. KF2는 테두리 없는 창으로 설정합니다. Workshop 아이템에는 Windows 앱을 넣을 수 없어 따로 받아야 합니다. 화면은 모드와 같은 12개 언어이며, 소스 코드는 [`Overlay/`](Overlay/README.md)에 있습니다.
- **사용 전에**: 키 입력만 보내며 게임 메모리를 읽거나 파일을 바꾸거나 통신하지 않습니다. Steam 약관은 매크로 등 자동화를 금지하며, 이 앱은 Valve나 Tripwire의 승인을 받지 않았습니다. 계정에 영향이 없다고 보장할 수 없습니다. 디지털 서명이 없어 Windows 경고가 나올 수 있습니다.

![명령어 오버레이](docs/images/overlay.jpg)

### 연습
- **웨이브 재도전**(`!cdretry`): 전멸하면 투표로 같은 웨이브를 다시 합니다. 무기와 Dosh도 웨이브 시작 때로 돌아갑니다.
- **연습 모드**(`!cdpractice`): 한 웨이브를 반복합니다. 번호를 생략하면 이 서버에서 전멸이 가장 많은 웨이브를 고릅니다.
- **연습용 HUD**: 살아 있는 Zed, 대형 Zed 수, 다음에 나올 분대를 표시합니다.
- **데스 리캡**: 쓰러지기 전 마지막 5초 동안 무엇에 맞았는지 보여 줍니다.

### 스폰 사이클과 난이도
- 모든 사이클에 S부터 D까지의 **Tier와 점수**. KF2 자체의 Hell on Earth와도 비교합니다(`!cdscore`).
- **이 서버의 실제 결과**: 사이클별 경기 수, 승률, 사망 수, 플레이어 평가(`!cdrate`).
- 다시 컴파일하지 않고 **직접 만든 사이클**을 추가할 수 있고, 웹 편집기는 편집하는 동안 바로 채점합니다.
- **자동 난이도**(기본값은 꺼짐): Adaptive는 팀 상태를 따르고, Progressive는 웨이브마다 어려워집니다. 시드로 사이클을 자동 생성할 수도 있습니다.
- **방 규칙**: 헤드샷만 유효, ZED 타임 없음, Zed의 속도와 피해, 여러 보스, Zed 교체, 한 종류만 나오는 웨이브, 스폰 위치.

### 전적과 분석
- **경기 후**: 받은 피해, 대형 Zed 처리, 웨이브별 추이, 무기, Dosh, 그리고 네 가지 축(처리, 대형, 지원, 생존)을 퍽 기준과 비교한 기여도. 코만도와 필드 메딕에는 전용 수치도 있습니다.
- **전멸 원인**: 시간순 사건과 추정 원인, 가장 압박이 컸던 방향을 보여 줍니다.
- **웹에서**: 히트맵, 2D 리플레이, 비슷한 경기와의 웨이브별 비교, 맵별 진행 상황, 다음에 연습할 것을 제안하는 코치. 코치는 AI가 아니라 정해진 규칙으로 판단합니다.
- **랭킹**(`!cdlb`), **주간 도전**(`!cdweekly`), **배지**(`!cdbadges`).

| Tier 표 | 전적(샘플 데이터) |
|---|---|
| ![스폰 사이클 Tier 표](docs/images/tierlist.jpg) | ![전적 페이지의 경기](docs/images/stats.jpg) |

### 팀과 방 관리
- 상인 시간의 **팀 Dosh**: 사려는 무기에 비해 누가 부족하고 누가 여유가 있는지 보여 줍니다. 팀 HUD와 관전용 HUD도 있습니다.
- **재접속**: 연결이 끊긴 플레이어가 돌아오면 무기, 방어구, Dosh를 되찾습니다. 자리는 몇 분간 비워 두고, 다른 사람은 대기열에서 기다립니다.
- **채팅 기록**, 금지어, 신고(`!cdreport`), 채팅 금지, 추방, 차단.

### Labs(첫 버전)
수치는 임시이며 실제로 플레이하면서 조정합니다.

| 템플릿 | 규칙 |
|---|---|
| **Roguelite** | 상인 시간마다 세 가지 강화 중 하나를 선택 |
| **Chaos** | 웨이브마다 예고된 이벤트 하나: 대형 Zed, Zed 가속, 현상금 |
| **Boss Rush** | 보스 다섯과 차례로 싸우며 사이에 상인 시간이 있음 |
| **Hardcore**, **Extreme Hardcore** | 사망 후 복귀가 적거나 없고, Dosh는 적고, 탄약은 비싸고, 상인 시간은 짧음 |
| **Casual** | 진 웨이브를 팀이 경기당 두 번까지 다시 할 수 있음 |
| **Director** | 팀 상태에 따라 스폰 속도가 오르내림 |
| **Custom Labs** | 관리자가 허용한 두 템플릿의 조합 |

### Training(첫 버전)
- **자유 연습**(`L` 키 또는 `!cdtrain`): 버튼 하나를 누르면 Zed가 반복해서 나옵니다. 매번 시간, 명중률, 헤드샷, 받은 피해로 점수가 나오고, 최고 기록과 향상을 창에서 볼 수 있습니다.
- **퍽별 코스**: 퍽 10개마다 3단계가 있고 무기를 빌려줍니다. 6회 중 5회 성공하면 합격이며, 끝나면 자신의 무기가 돌아옵니다.
- **전멸 장면 재도전**: 팀이 쓰러지기 약 25초 전부터 시작합니다. 비슷한 상황이며 완전한 재현은 아닙니다.
- **퍽 인증 시험**: 내용이 정해진 과제로 Bronze부터 Master까지 등급을 받습니다. 현재 건슬링어, 샤프슈터, SWAT이 있습니다.

#### CD Evolved에 내장된 연습 전용 맵
`KF-CDTrainingCenter`는 CD Evolved의 연습 기능만을 위해 만든 전용 맵입니다. 별도 아이템이 아니라 CD Evolved Workshop 아이템에 들어 있어, 모드를 구독하면 맵도 함께 받습니다.

- **혼자 열고 로비에서 준비를 누르면** 연습 창이 저절로 열립니다. [Play solo](https://ario0814.github.io/kf2-cd-evolved/page/guide.html#solo) 페이지에서 콘솔 없이 시작할 수 있습니다. 설치를 확인하고 다운로드를 기다리며 바탕 화면 바로 가기를 만드는 [Windows용 시작 도구](https://github.com/ario0814/kf2-cd-evolved/releases/latest/download/CDEvolved-Solo.zip)도 있습니다.
- **방**은 대형 Zed, 사격장, 근접, 통로가 있으며 바닥에 거리가 표시됩니다.
- **서버**에도 모드와 함께 들어가지만, 관리자가 추가하지 않으면 맵 투표에 나오지 않습니다.
- 맵 파일은 이 저장소에 없으며 GPL 대상이 아닙니다. [이용 조건](NOTICE.md)을 참고하세요.

![연습 전용 맵, 바닥에 거리가 표시됨](docs/images/practice-map.jpg)

### 새로 만든 WebAdmin
KF2의 WebAdmin에 새 관리 화면(`/ServerAdmin/cde/v2/`)을 추가했습니다. 이전의 CD 페이지는 길고 흩어져 있어 찾기 어려웠기 때문에 처음부터 다시 만들었습니다.

- **대시보드**: 경기, 플레이어, 서버 부하, 자주 쓰는 조작을 한 화면에 모았습니다.
- **게임 설정**: 이름과 설명이 먼저이고 ini 키는 곁에 작게 표시합니다. 검색하고, 기본값과 다른 것만 보고, 변경을 한꺼번에 적용합니다.
- **사이클, 방 프로필, 게임 모드, 일정**: Tier로 사이클을 고르고, Classic·Labs·Training을 전환하고, 요일과 시간대별로 프로필을 바꿉니다.
- **서버**: 기능 켜기/끄기, 언어별 환영 화면 편집, 누가 무엇을 바꿨는지 확인하고 되돌리기.
- 휴대폰에서도 쓸 수 있고 12개 언어를 지원합니다. 플레이어, 밴, 채팅, 맵 투표, 기록, KF2 자체의 서버 설정까지 모두 이 화면에서 다룹니다. 관리자별 권한은 이전과 같이 적용됩니다. 이전 화면은 메뉴 맨 아래의 전환 버튼으로 열 수 있습니다.

| 게임 설정 | 게임 모드 |
|---|---|
| ![새 WebAdmin의 게임 설정](docs/images/admin-settings.jpg) | ![새 WebAdmin의 게임 모드](docs/images/admin-modes.jpg) |

### 서버 운영
- Windows와 Linux용 **설치 스크립트**, 그리고 솔로용 실행 도구.
- 멈추거나 응답이 없는 서버를 다시 시작하는 **감시 도구**. 충돌 보고서에서는 개인 정보를 뺍니다. Windows에서는 아무도 플레이하지 않을 때 Workshop 업데이트를 위해 다시 시작할 수도 있습니다.
- 서로 맞지 않는 값을 찾는 **설정 검사**(`!cdcheck`)와 되돌릴 수 있는 **변경 기록**(`!cdhistory`).
- **플레이어가 쓸 수 있는 퍽을 선택**할 수 있습니다. 기본은 평소의 여섯 개이며, WebAdmin이나 `!cdperks`로 버서커, 데몰리셔니스트, 파이어버그, 서바이벌리스트를 추가할 수 있습니다. 혼자 하는 연습에서는 항상 열 개를 모두 쓸 수 있습니다.
- **여러 서버를 한 화면**에서 확인, JSON 상태 API, 클리어와 재시작의 Discord 알림.

### 고친 문제
- 맵이 바뀐 뒤 첫 웨이브에서 게임이 종료되는 문제.
- 켜기/끄기 설정이 게임 언어로 저장되어 영어 서버가 읽지 못하는 문제.
- 메뉴 조작이 전용 서버에 전달되지 않는 경우가 있던 문제.

## 설치

**Steam 창작마당:** [CD Evolved](https://steamcommunity.com/sharedfiles/filedetails/?id=3862165189)를 구독하세요. 전용 서버는 Windows에서는 `tools\New-CDServer.ps1 -ServerDir <DIR> -WorkshopId 3862165189`, Linux에서는 `tools/new-cdserver.sh --dir <DIR> --workshop-id 3862165189`로 설정합니다. 서버는 시작할 때마다 SteamCMD로 모드를 받아 오고, 참가하는 사람에게는 자동으로 다운로드됩니다. `ServerSubscribedWorkshopItems=3862165189`를 직접 적는 것만으로는 부족합니다. 테스트에서 KF2 서버는 스스로 항목을 다운로드하지 못했습니다.

**소스에서 빌드** (Windows, Killing Floor 2와 SDK 필요):
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
- **솔로:** `tools\CDEvolved-Solo.bat -Unpublished`를 실행하고 맵, 난이도, 길이를 고릅니다.
- **전용 서버:** `tools\Make-Dist.ps1`로 패키지를 만든 다음 Windows는 `tools\New-CDServer.ps1 -ServerDir <DIR> -LocalPackage dist\package`, Linux는 `tools/new-cdserver.sh --dir <DIR> --local-package dist/package`로 설정합니다. 참가하는 사람 모두 같은 파일이 필요합니다.

게임 모드는 `?Game=CDEvolved.CD_Survival`, 설정 파일은 `KFCDEvolved.ini`입니다. Combined Edition의 설정은 이어지지 않습니다. Combined Edition과 함께 쓰지 말고 대신 사용하세요.

## 게임에 들어가면

| 입력 | 기능 |
|---|---|
| `!cdm` | CD 메뉴 열기 |
| `!cdh` | 초보자 가이드 읽기 |
| `!cdw` | 환영 화면 다시 열기 |
| `!mv` | 맵 투표 |
| `/` | 명령 바 열기 |

## 언어와 번역
- **12개 언어 지원**: 영어, 일본어, 프랑스어, 이탈리아어, 독일어, 스페인어(스페인), 폴란드어, 브라질 포르투갈어, 러시아어, 중국어 간체와 번체, 한국어. 게임 안의 메뉴와 메시지, 환영 화면, 초보자 가이드, WebAdmin(KF2 자체 페이지 포함), 웹 도구, 명령어 오버레이를 모두 이 언어들로 볼 수 있습니다.
- **각자의 언어로 표시.** 게임 안은 KF2의 언어, 환영 화면은 화면에서 고른 언어, 웹 페이지는 브라우저의 언어를 따릅니다.
- **채팅 번역**(기본값은 꺼짐): 언어가 다른 플레이어가 있으면 각자의 언어로 된 번역도 표시됩니다. 영어, 일본어, 한국어 플레이어가 있는 방에서 일본어로 말하면 나머지 두 사람에게 영어와 한국어 번역이 보입니다. 관리자가 MyMemory, Google Cloud Translation, Azure Translator 중에서 고르고, 플레이어는 자기 것을 끌 수 있습니다. 켜져 있는 동안 채팅 내용이 그 서비스로 전송됩니다.
- **번역 상태**: 영어와 일본어는 계속 관리합니다. 나머지 10개 언어는 기계 번역을 바탕으로 한 초안이며 아직 원어민이 확인하지 않았습니다. 고칠 곳은 Issue나 Pull Request로 알려 주세요.

## 외부 전송
서버 관리자가 채팅 번역, Discord 알림, 기록 서버를 설정하지 않는 한 외부 서버로 아무것도 보내지 않습니다. 경기 기록은 서버에 JSON 파일로 남습니다.

## 문서
- [레퍼런스](docs/REFERENCE.md) (영어): 모든 기능, 명령어, 설정, 빌드와 배포
- [Features](docs/FEATURES.md), [Roadmap](docs/ROADMAP.md), [Architecture](docs/ARCHITECTURE.md), [Labs rules](docs/LABS-RULES.md) (일본어)
- 웹 도구(Tier 표, 사이클 분석과 편집, 전적, 명령어 목록): 브라우저에서 `page/index.html` 열기

<a id="credits"></a>
## 이전 개발자분들께 감사드립니다
CD Evolved는 오랫동안 Controlled Difficulty를 만들고 이어 온 분들 덕분에 존재합니다. 이전 개발자 여러분께 진심으로 감사드립니다.

| 개발자 | 작업 | 링크 |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — 원조 | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — CD Evolved의 바탕 | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: 태국어 번역 | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: 중국어 번역 | [GitHub](https://github.com/zeno0207) |

Combined Edition은 다음 모드의 코드도 사용합니다: [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) & [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

스폰 사이클을 만든 CD 커뮤니티 플레이어 여러분께도 감사드립니다. 사이클마다 제작자 이름을 남겨 두었으며, 수집한 곳은 다음과 같습니다: [Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## 라이선스
Combined Edition과 같은 [GNU General Public License v3.0](LICENSE)입니다. CD Evolved는 Combined Edition의 수정판입니다. 그 이전 판들의 저장소에는 라이선스 표시가 없습니다. 저작권자, 변경 내용, 다른 사람의 자료는 [NOTICE.md](NOTICE.md)에 있습니다. Workshop 아이템에 들어 있는 연습 전용 맵은 GPL 대상이 아니며 별도 조건이 적용됩니다(NOTICE.md 참고).

Killing Floor 2는 Tripwire Interactive의 작품입니다. CD Evolved는 Tripwire Interactive가 만들거나 승인하거나 지원하는 모드가 아닙니다.
