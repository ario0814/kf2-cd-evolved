# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | **한국어** | [Русский](README.ru.md) | [Português (Brasil)](README.pt-BR.md) | [ไทย](README.th.md)

> 이 페이지는 기계 번역을 바탕으로 한 초안이며 원어민의 검수를 받지 않았습니다. 영어판을 기준으로 합니다.

**Killing Floor 2**용 Controlled Difficulty(CD) 서버 모드입니다. asapi의 [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) 기능을 이어받았으며, 그 바탕은 Blackout의 원조 [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty)입니다. 여기에 채팅 명령어 없이 쓰는 메뉴, 연습 도구, 스폰 사이클 Tier 표, 자세한 전적, 다국어 지원을 더했습니다. CD를 만들고 이어 온 개발자들의 작업 위에 만들어졌습니다. [감사의 말](#credits)을 참고하세요.

> **현재 상태: 0.9.0, 정식 공개 전.** 솔로와 테스트 서버에서는 작동하지만 6인 파티로는 아직 시험하지 않았습니다. Steam 창작마당에도 아직 올리지 않았습니다.

![서버에 참가하면 열리는 환영 화면](docs/images/welcome.jpg)
*서버에 참가하면 열리는 환영 화면*

## 추가된 기능

**명령어를 외우지 않아도 됩니다**
- CD 메뉴(`!cdm`), 모든 설정을 설명하는 설정 페이지(`!cdset`), 입력하는 동안 명령어를 추천하는 명령 바(`/`).
- 8개 언어의 환영 화면과 게임 내 초보자 가이드(`!cdh`).
- 투표로 고르는 방 프로필과 한 줄로 공유하는 설정 코드.

**연습**
- 전멸하면 투표로 같은 웨이브를 다시 시작하거나(`!cdretry`), 한 웨이브를 원하는 만큼 반복합니다(`!cdpractice`).
- 살아 있는 Zed와 다음 분대를 보여 주는 연습 HUD, 마지막 5초 동안 받은 피해를 보여 주는 사망 요약.

**사이클과 내 플레이 알기**
- 모든 스폰 사이클을 같은 기준으로 채점해 S~D로 나누며, KF2 기본 Hell on Earth와 비교할 수 있습니다.
- 경기 후 피해량, 대형 Zed 처리, 기여도, 퍽별 수치를 보여 주고 웹 페이지에서 자세히 볼 수 있습니다.
- 리더보드와 주간 도전. 재시도, 치트, 연습, 경기 중 설정 변경이 있었던 경기는 순위에 들지 않습니다.

**서버 운영**
- WebAdmin 페이지: 실시간 상태, 설정, 사이클, 기록, 채팅 로그, 일정.
- 연결이 끊긴 플레이어는 다시 들어오면 무기와 Dosh를 돌려받고, 자리도 몇 분 동안 유지됩니다.
- 채팅 로그, 금지어, 신고, 음소거, 차단. 채팅 번역과 Discord 알림은 선택 기능이며 기본은 꺼짐입니다.

**새로운 플레이(첫 버전, 기본은 꺼짐)**
- **Labs**: Roguelite, Chaos, Boss Rush, Hardcore, Casual, Director와 그 조합.
- **Training**: 원하는 Zed를 불러 연습하거나, 전멸 장면에 다시 도전하거나, 퍽 인증 시험을 봅니다.

맵 변경 후 첫 웨이브에서 게임이 튕기는 문제도 고쳤습니다.

| Tier 표 | 전적(샘플 데이터) |
|---|---|
| ![Tier 표](docs/images/tierlist.jpg) | ![전적(샘플 데이터)](docs/images/stats.jpg) |

## 설치

**Steam 창작마당:** 아직 없습니다. 공개하면 여기에 링크를 올립니다.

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

## 언어
영어와 일본어를 지원합니다. 중국어 간체와 번체, 한국어, 러시아어, 브라질 포르투갈어, 태국어는 기계 번역을 바탕으로 한 초안이며 아직 원어민이 확인하지 않았습니다. 고칠 곳은 Issue나 Pull Request로 알려 주세요.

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
Combined Edition과 같은 [GNU General Public License v3.0](LICENSE)입니다. CD Evolved는 Combined Edition의 수정판입니다. 그 이전 판들의 저장소에는 라이선스 표시가 없습니다. 저작권자, 변경 내용, 다른 사람의 자료는 [NOTICE.md](NOTICE.md)에 있습니다.

Killing Floor 2는 Tripwire Interactive의 작품입니다. CD Evolved는 Tripwire Interactive가 만들거나 승인하거나 지원하는 모드가 아닙니다.
