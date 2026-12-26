/* Fleet page of CD Evolved (ROADMAP #76): draws what tools/Start-CDFleet.ps1 collected.
 * Read only. Every text of a server (names, map, settings) is put in as text, never as HTML. */
(function (root, make) {
  if (typeof module === 'object' && module.exports) { module.exports = make(); }
  else { root.CDFleet = make(); root.CDFleet.start(); }
}(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const TEXT = {
    en: { name: 'English', lang: 'Language', sum: '{n} of {m} servers online, {p} players', stale: 'This page lost its connection to Start-CDFleet.ps1.', alerts: 'Needs a look',
      online: 'Online', empty: 'Online, empty', loading: 'Changing map', offline: 'Offline', waiting: 'Asking…',
      e_offline: 'no answer', e_token: 'the token is missing or wrong (StatusToken)', e_answer: 'an answer that is not the status API', e_insecure: 'not asked: the token would go over plain http to a public address', e_url: 'the address in CDEvolved-Fleet.json cannot be read',
      seen: 'last seen {s} ago', map: 'Map', match: 'Match', players: 'Players', rules: 'Rules', cycle: 'Cycle', tick: 'Tick rate', ping: 'Ping', proc: 'CPU / memory', up: 'Running for', version: 'Version', sched: 'Schedule', admin: 'Open the WebAdmin',
      lobby: 'Lobby', wave: 'Wave {w} / {m}', boss: 'Boss wave', trader: 'Trader time', ended: 'Match over', spec: '+{n} watching',
      schedOff: 'off', schedNone: 'no rule now', next: 'next: {d} {t} {w}', nothing: 'no rule', days: 'Mon,Tue,Wed,Thu,Fri,Sat,Sun',
      a_tick: 'low tick rate ({n})', a_check: '{n} setting(s) cannot work', a_version: 'the servers run different versions: {v}', a_crash: '{n} crash report(s) in the last 7 days',
      who: 'Name', perk: 'Perk', hp: 'Health', kills: 'Kills', watchdog: 'Watchdog', diff: 'Settings that differ', diffNone: 'All servers that answer have the same settings.', diffOne: 'Settings are compared when two or more servers answer.', setting: 'Setting' },
    ja: { name: '日本語', lang: '言語', sum: '{m} 台のうち {n} 台が稼働中、プレイヤー {p} 人', stale: 'Start-CDFleet.ps1 との接続が切れています。', alerts: '確認が必要です',
      online: '稼働中', empty: '稼働中（無人）', loading: 'マップの切り替え中', offline: '応答なし', waiting: '問い合わせ中…',
      e_offline: '応答がありません', e_token: 'トークン（StatusToken）がないか、違います', e_answer: '状態 API ではない応答が返りました', e_insecure: '問い合わせていません：暗号化なしの http で外部にトークンを送ることになるためです', e_url: 'CDEvolved-Fleet.json のアドレスを読み取れません',
      seen: '最後の応答は {s} 前', map: 'マップ', match: '試合', players: 'プレイヤー', rules: 'ルール', cycle: 'サイクル', tick: 'ティックレート', ping: 'Ping', proc: 'CPU / メモリ', up: '起動してから', version: '版', sched: 'スケジュール', admin: 'WebAdmin を開く',
      lobby: 'ロビー', wave: 'Wave {w} / {m}', boss: 'ボス', trader: 'トレーダー', ended: '試合終了', spec: '観戦 {n} 人',
      schedOff: 'オフ', schedNone: '今の予定なし', next: '次：{d} {t} {w}', nothing: '予定なし', days: '月,火,水,木,金,土,日',
      a_tick: 'ティックレートが低い（{n}）', a_check: '使えない設定が {n} 件', a_version: 'サーバーの版がそろっていません：{v}', a_crash: '7日以内のクラッシュ報告 {n} 件',
      who: '名前', perk: 'パーク', hp: '体力', kills: 'キル', watchdog: '見張りの記録', diff: '違っている設定', diffNone: '応答しているサーバーの設定は、すべて同じです。', diffOne: '2台以上が応答すると、設定を比べられます。', setting: '設定' },
    'pt-BR': {
      name: "Português (Brasil)",
      lang: "Idioma",
      sum: "{n} de {m} servidores online, {p} jogadores",
      stale: "Esta página perdeu a conexão com o Start-CDFleet.ps1.",
      alerts: "Requer atenção",
      online: "Online",
      empty: "Online, vazio",
      loading: "Trocando de mapa",
      offline: "Offline",
      waiting: "Consultando…",
      e_offline: "sem resposta",
      e_token: "o token está ausente ou incorreto (StatusToken)",
      e_answer: "uma resposta que não é da API de status",
      e_insecure: "não consultado: o token passaria por http sem criptografia para um endereço público",
      e_url: "não foi possível ler o endereço em CDEvolved-Fleet.json",
      seen: "visto por último há {s}",
      map: "Mapa",
      match: "Partida",
      players: "Jogadores",
      rules: "Regras",
      cycle: "Ciclo",
      tick: "Tick rate",
      ping: "Ping",
      proc: "CPU / memória",
      up: "Em execução há",
      version: "Versão",
      sched: "Agenda",
      admin: "Abrir o WebAdmin",
      lobby: "Lobby",
      wave: "Leva {w} / {m}",
      boss: "Leva do chefe",
      trader: "Tempo do comerciante",
      ended: "Partida encerrada",
      spec: "+{n} assistindo",
      schedOff: "desligada",
      schedNone: "nenhuma regra agora",
      next: "próxima: {d} {t} {w}",
      nothing: "nenhuma regra",
      days: "Seg,Ter,Qua,Qui,Sex,Sáb,Dom",
      a_tick: "tick rate baixo ({n})",
      a_check: "{n} configuração(ões) não funcionam",
      a_version: "os servidores usam versões diferentes: {v}",
      a_crash: "{n} relatório(s) de falha nos últimos 7 dias",
      who: "Nome",
      perk: "Classe",
      hp: "Vida",
      kills: "Abates",
      watchdog: "Vigilância",
      diff: "Configurações diferentes",
      diffNone: "Todos os servidores que respondem têm as mesmas configurações.",
      diffOne: "As configurações são comparadas quando dois ou mais servidores respondem.",
      setting: "Configuração"
    },
    fr: {
      name: "Français",
      lang: "Langue",
      sum: "{n} serveurs en ligne sur {m}, {p} joueurs",
      stale: "Cette page a perdu sa connexion à Start-CDFleet.ps1.",
      alerts: "À vérifier",
      online: "En ligne",
      empty: "En ligne, vide",
      loading: "Changement de carte",
      offline: "Hors ligne",
      waiting: "Interrogation…",
      e_offline: "pas de réponse",
      e_token: "le jeton est absent ou incorrect (StatusToken)",
      e_answer: "une réponse qui n'est pas l'API de statut",
      e_insecure: "non interrogé : le jeton passerait en http simple vers une adresse publique",
      e_url: "l'adresse dans CDEvolved-Fleet.json est illisible",
      seen: "vu il y a {s}",
      map: "Carte",
      match: "Match",
      players: "Joueurs",
      rules: "Règles",
      cycle: "Cycle",
      tick: "Tick rate",
      ping: "Ping",
      proc: "CPU / mémoire",
      up: "En marche depuis",
      version: "Version",
      sched: "Programme",
      admin: "Ouvrir le WebAdmin",
      lobby: "Lobby",
      wave: "Vague {w} / {m}",
      boss: "Vague de boss",
      trader: "Chez la marchande",
      ended: "Match terminé",
      spec: "+{n} spectateurs",
      schedOff: "désactivé",
      schedNone: "aucune règle en ce moment",
      next: "suivant : {d} {t} {w}",
      nothing: "aucune règle",
      days: "Lun,Mar,Mer,Jeu,Ven,Sam,Dim",
      a_tick: "tick rate faible ({n})",
      a_check: "{n} paramètre(s) inutilisable(s)",
      a_version: "les serveurs ont des versions différentes : {v}",
      a_crash: "{n} rapport(s) de crash ces 7 derniers jours",
      who: "Nom",
      perk: "Classe",
      hp: "Santé",
      kills: "Tués",
      watchdog: "Surveillance",
      diff: "Paramètres différents",
      diffNone: "Tous les serveurs qui répondent ont les mêmes paramètres.",
      diffOne: "Les paramètres sont comparés quand au moins deux serveurs répondent.",
      setting: "Paramètre"
    },
    it: {
      name: "Italiano",
      lang: "Lingua",
      sum: "{n} server su {m} online, {p} giocatori",
      stale: "Questa pagina ha perso la connessione con Start-CDFleet.ps1.",
      alerts: "Da controllare",
      online: "Online",
      empty: "Online, vuoto",
      loading: "Cambio mappa",
      offline: "Offline",
      waiting: "Richiesta…",
      e_offline: "nessuna risposta",
      e_token: "il token manca o è errato (StatusToken)",
      e_answer: "una risposta che non è l'API di stato",
      e_insecure: "non richiesto: il token viaggerebbe in http semplice verso un indirizzo pubblico",
      e_url: "l'indirizzo in CDEvolved-Fleet.json non è leggibile",
      seen: "visto {s} fa",
      map: "Mappa",
      match: "Partita",
      players: "Giocatori",
      rules: "Regole",
      cycle: "Ciclo",
      tick: "Tick rate",
      ping: "Ping",
      proc: "CPU / memoria",
      up: "In funzione da",
      version: "Versione",
      sched: "Programmazione",
      admin: "Apri WebAdmin",
      lobby: "Lobby",
      wave: "Ondata {w} / {m}",
      boss: "Ondata del boss",
      trader: "Fase commerciante",
      ended: "Partita finita",
      spec: "+{n} spettatori",
      schedOff: "disattivata",
      schedNone: "nessuna regola ora",
      next: "poi: {d} {t} {w}",
      nothing: "nessuna regola",
      days: "Lun,Mar,Mer,Gio,Ven,Sab,Dom",
      a_tick: "tick rate basso ({n})",
      a_check: "{n} impostazioni che non possono funzionare",
      a_version: "i server usano versioni diverse: {v}",
      a_crash: "{n} rapporti di crash negli ultimi 7 giorni",
      who: "Nome",
      perk: "Classe",
      hp: "Salute",
      kills: "Uccisioni",
      watchdog: "Watchdog",
      diff: "Impostazioni diverse",
      diffNone: "Tutti i server che rispondono hanno le stesse impostazioni.",
      diffOne: "Le impostazioni si confrontano quando rispondono almeno due server.",
      setting: "Impostazione"
    },
    de: {
      name: "Deutsch",
      lang: "Sprache",
      sum: "{n} von {m} Servern online, {p} Spieler",
      stale: "Diese Seite hat die Verbindung zu Start-CDFleet.ps1 verloren.",
      alerts: "Bitte ansehen",
      online: "Online",
      empty: "Online, leer",
      loading: "Kartenwechsel",
      offline: "Offline",
      waiting: "Abfrage läuft …",
      e_offline: "keine Antwort",
      e_token: "das Token fehlt oder ist falsch (StatusToken)",
      e_answer: "eine Antwort, die nicht von der Status-API stammt",
      e_insecure: "nicht abgefragt: Das Token ginge unverschlüsselt über http an eine öffentliche Adresse",
      e_url: "die Adresse in CDEvolved-Fleet.json ist nicht lesbar",
      seen: "zuletzt gesehen vor {s}",
      map: "Karte",
      match: "Spiel",
      players: "Spieler",
      rules: "Regeln",
      cycle: "Cycle",
      tick: "Tickrate",
      ping: "Ping",
      proc: "CPU / Speicher",
      up: "Läuft seit",
      version: "Version",
      sched: "Zeitplan",
      admin: "WebAdmin öffnen",
      lobby: "Lobby",
      wave: "Welle {w} / {m}",
      boss: "Bosswelle",
      trader: "Händlerzeit",
      ended: "Spiel beendet",
      spec: "+{n} schauen zu",
      schedOff: "aus",
      schedNone: "gerade keine Regel",
      next: "danach: {d} {t} {w}",
      nothing: "keine Regel",
      days: "Mo,Di,Mi,Do,Fr,Sa,So",
      a_tick: "niedrige Tickrate ({n})",
      a_check: "{n} Einstellung(en) können nicht funktionieren",
      a_version: "die Server haben unterschiedliche Versionen: {v}",
      a_crash: "{n} Absturzbericht(e) in den letzten 7 Tagen",
      who: "Name",
      perk: "Vorteil",
      hp: "Gesundheit",
      kills: "Kills",
      watchdog: "Watchdog",
      diff: "Abweichende Einstellungen",
      diffNone: "Alle antwortenden Server haben dieselben Einstellungen.",
      diffOne: "Einstellungen werden verglichen, sobald zwei oder mehr Server antworten.",
      setting: "Einstellung"
    },
    es: {
      name: "Español",
      lang: "Idioma",
      sum: "{n} de {m} servidores en línea, {p} jugadores",
      stale: "Esta página ha perdido la conexión con Start-CDFleet.ps1.",
      alerts: "Necesita atención",
      online: "En línea",
      empty: "En línea, vacío",
      loading: "Cambiando de mapa",
      offline: "Desconectado",
      waiting: "Consultando…",
      e_offline: "sin respuesta",
      e_token: "falta el token o no es correcto (StatusToken)",
      e_answer: "una respuesta que no es de la API de estado",
      e_insecure: "sin consultar: el token iría por http sin cifrar a una dirección pública",
      e_url: "no se puede leer la dirección de CDEvolved-Fleet.json",
      seen: "visto hace {s}",
      map: "Mapa",
      match: "Partida",
      players: "Jugadores",
      rules: "Reglas",
      cycle: "Ciclo",
      tick: "Tick rate",
      ping: "Latencia",
      proc: "CPU / memoria",
      up: "En marcha desde hace",
      version: "Versión",
      sched: "Horario",
      admin: "Abrir WebAdmin",
      lobby: "Sala",
      wave: "Oleada {w} / {m}",
      boss: "Oleada de jefe",
      trader: "Mercader",
      ended: "Partida terminada",
      spec: "+{n} mirando",
      schedOff: "desactivado",
      schedNone: "ninguna regla ahora",
      next: "siguiente: {d} {t} {w}",
      nothing: "ninguna regla",
      days: "Lun,Mar,Mié,Jue,Vie,Sáb,Dom",
      a_tick: "tick rate bajo ({n})",
      a_check: "{n} ajuste(s) no puede(n) funcionar",
      a_version: "los servidores tienen versiones distintas: {v}",
      a_crash: "{n} informe(s) de cuelgue en los últimos 7 días",
      who: "Nombre",
      perk: "Especialización",
      hp: "Salud",
      kills: "Bajas",
      watchdog: "Vigilante",
      diff: "Ajustes distintos",
      diffNone: "Todos los servidores que responden tienen los mismos ajustes.",
      diffOne: "Los ajustes se comparan cuando responden dos servidores o más.",
      setting: "Ajuste"
    },
    pl: {
      name: "Polski",
      lang: "Język",
      sum: "Serwery online: {n} z {m}, gracze: {p}",
      stale: "Ta strona utraciła połączenie ze Start-CDFleet.ps1.",
      alerts: "Wymaga uwagi",
      online: "Online",
      empty: "Online, pusty",
      loading: "Zmiana mapy",
      offline: "Offline",
      waiting: "Pytanie…",
      e_offline: "brak odpowiedzi",
      e_token: "brak tokenu lub jest błędny (StatusToken)",
      e_answer: "odpowiedź nie pochodzi z API stanu",
      e_insecure: "nie zapytano: token trafiłby zwykłym http pod publiczny adres",
      e_url: "nie można odczytać adresu z CDEvolved-Fleet.json",
      seen: "ostatnio widziany {s} temu",
      map: "Mapa",
      match: "Mecz",
      players: "Gracze",
      rules: "Zasady",
      cycle: "Cykl",
      tick: "Tick rate",
      ping: "Ping",
      proc: "CPU / pamięć",
      up: "Działa od",
      version: "Wersja",
      sched: "Harmonogram",
      admin: "Otwórz WebAdmin",
      lobby: "Lobby",
      wave: "Fala {w} / {m}",
      boss: "Fala z bossem",
      trader: "Czas handlu",
      ended: "Koniec meczu",
      spec: "+{n} ogląda",
      schedOff: "wył.",
      schedNone: "teraz bez reguły",
      next: "następna: {d} {t} {w}",
      nothing: "bez reguły",
      days: "Pn,Wt,Śr,Cz,Pt,So,Nd",
      a_tick: "niski tick rate ({n})",
      a_check: "ustawienia, które nie mogą działać: {n}",
      a_version: "serwery mają różne wersje: {v}",
      a_crash: "raporty o awariach z ostatnich 7 dni: {n}",
      who: "Nazwa",
      perk: "Specjalizacja",
      hp: "Zdrowie",
      kills: "Zabójstwa",
      watchdog: "Watchdog",
      diff: "Ustawienia, które się różnią",
      diffNone: "Wszystkie odpowiadające serwery mają te same ustawienia.",
      diffOne: "Ustawienia są porównywane, gdy odpowiadają co najmniej dwa serwery.",
      setting: "Ustawienie"
    },
    'zh-CN': { name: '简体中文', lang: '语言', sum: '{m} 台服务器中 {n} 台在线，玩家 {p} 人', stale: '与 Start-CDFleet.ps1 的连接已断开。', alerts: '需要查看',
      online: '在线', empty: '在线（无人）', loading: '正在切换地图', offline: '无响应', waiting: '查询中…',
      e_offline: '没有响应', e_token: '令牌（StatusToken）缺失或错误', e_answer: '返回的不是状态 API', e_insecure: '未查询：令牌会以明文 http 发往公网地址', e_url: '无法读取 CDEvolved-Fleet.json 中的地址',
      seen: '上次响应在 {s} 前', map: '地图', match: '比赛', players: '玩家', rules: '规则', cycle: '循环', tick: '刷新率', ping: '延迟', proc: 'CPU / 内存', up: '已运行', version: '版本', sched: '日程', admin: '打开 WebAdmin',
      lobby: '大厅', wave: '第 {w} / {m} 波', boss: 'Boss', trader: '商人时间', ended: '比赛结束', spec: '观战 {n} 人',
      schedOff: '关闭', schedNone: '当前无规则', next: '下一项：{d} {t} {w}', nothing: '无规则', days: '周一,周二,周三,周四,周五,周六,周日',
      a_tick: '刷新率过低（{n}）', a_check: '{n} 项设置无法生效', a_version: '服务器版本不一致：{v}', a_crash: '7 天内 {n} 份崩溃报告',
      who: '名称', perk: '专精', hp: '生命', kills: '击杀', watchdog: '守护记录', diff: '不同的设置', diffNone: '所有响应的服务器设置相同。', diffOne: '两台以上服务器响应时才能比较设置。', setting: '设置' },
    'zh-TW': { name: '繁體中文', lang: '語言', sum: '{m} 台伺服器中 {n} 台在線，玩家 {p} 人', stale: '與 Start-CDFleet.ps1 的連線已中斷。', alerts: '需要查看',
      online: '在線', empty: '在線（無人）', loading: '正在切換地圖', offline: '無回應', waiting: '查詢中…',
      e_offline: '沒有回應', e_token: '權杖（StatusToken）缺少或錯誤', e_answer: '回傳的不是狀態 API', e_insecure: '未查詢：權杖會以明文 http 送往公開位址', e_url: '無法讀取 CDEvolved-Fleet.json 中的位址',
      seen: '上次回應在 {s} 前', map: '地圖', match: '比賽', players: '玩家', rules: '規則', cycle: '循環', tick: '更新率', ping: '延遲', proc: 'CPU / 記憶體', up: '已執行', version: '版本', sched: '排程', admin: '開啟 WebAdmin',
      lobby: '大廳', wave: '第 {w} / {m} 波', boss: 'Boss', trader: '商人時間', ended: '比賽結束', spec: '觀戰 {n} 人',
      schedOff: '關閉', schedNone: '目前無規則', next: '下一項：{d} {t} {w}', nothing: '無規則', days: '週一,週二,週三,週四,週五,週六,週日',
      a_tick: '更新率過低（{n}）', a_check: '{n} 項設定無法生效', a_version: '伺服器版本不一致：{v}', a_crash: '7 天內 {n} 份當機報告',
      who: '名稱', perk: '專精', hp: '生命', kills: '擊殺', watchdog: '監看記錄', diff: '不同的設定', diffNone: '所有回應的伺服器設定相同。', diffOne: '兩台以上伺服器回應時才能比較設定。', setting: '設定' },
    ko: { name: '한국어', lang: '언어', sum: '서버 {m}대 중 {n}대 가동 중, 플레이어 {p}명', stale: 'Start-CDFleet.ps1과의 연결이 끊겼습니다.', alerts: '확인이 필요합니다',
      online: '가동 중', empty: '가동 중 (빈 방)', loading: '맵 전환 중', offline: '응답 없음', waiting: '확인 중…',
      e_offline: '응답이 없습니다', e_token: '토큰(StatusToken)이 없거나 틀립니다', e_answer: '상태 API가 아닌 응답입니다', e_insecure: '확인하지 않음: 암호화되지 않은 http로 외부에 토큰을 보내게 됩니다', e_url: 'CDEvolved-Fleet.json의 주소를 읽을 수 없습니다',
      seen: '마지막 응답 {s} 전', map: '맵', match: '경기', players: '플레이어', rules: '규칙', cycle: '사이클', tick: '틱레이트', ping: '핑', proc: 'CPU / 메모리', up: '가동 시간', version: '버전', sched: '일정', admin: 'WebAdmin 열기',
      lobby: '로비', wave: '웨이브 {w} / {m}', boss: '보스', trader: '트레이더', ended: '경기 종료', spec: '관전 {n}명',
      schedOff: '꺼짐', schedNone: '지금 규칙 없음', next: '다음: {d} {t} {w}', nothing: '규칙 없음', days: '월,화,수,목,금,토,일',
      a_tick: '틱레이트가 낮음 ({n})', a_check: '쓸 수 없는 설정 {n}개', a_version: '서버 버전이 서로 다릅니다: {v}', a_crash: '최근 7일 충돌 보고 {n}건',
      who: '이름', perk: '퍼크', hp: '체력', kills: '킬', watchdog: '감시 기록', diff: '서로 다른 설정', diffNone: '응답하는 서버의 설정이 모두 같습니다.', diffOne: '두 대 이상 응답하면 설정을 비교할 수 있습니다.', setting: '설정' },
    ru: { name: 'Русский', lang: 'Язык', sum: 'Серверов в сети: {n} из {m}, игроков: {p}', stale: 'Нет связи со Start-CDFleet.ps1.', alerts: 'Требует внимания',
      online: 'В сети', empty: 'В сети, пусто', loading: 'Смена карты', offline: 'Нет ответа', waiting: 'Запрос…',
      e_offline: 'сервер не отвечает', e_token: 'токен (StatusToken) не указан или неверен', e_answer: 'ответ не от API состояния', e_insecure: 'не запрошено: токен ушёл бы по обычному http на внешний адрес', e_url: 'не удалось прочитать адрес в CDEvolved-Fleet.json',
      seen: 'последний ответ {s} назад', map: 'Карта', match: 'Матч', players: 'Игроки', rules: 'Правила', cycle: 'Цикл', tick: 'Тикрейт', ping: 'Пинг', proc: 'ЦП / память', up: 'Работает', version: 'Версия', sched: 'Расписание', admin: 'Открыть WebAdmin',
      lobby: 'Лобби', wave: 'Волна {w} / {m}', boss: 'Босс', trader: 'Время торговца', ended: 'Матч окончен', spec: 'зрителей: {n}',
      schedOff: 'выключено', schedNone: 'сейчас правила нет', next: 'далее: {d} {t} {w}', nothing: 'без правила', days: 'Пн,Вт,Ср,Чт,Пт,Сб,Вс',
      a_tick: 'низкий тикрейт ({n})', a_check: 'неработающих настроек: {n}', a_version: 'на серверах разные версии: {v}', a_crash: 'отчётов о сбоях за 7 дней: {n}',
      who: 'Имя', perk: 'Перк', hp: 'Здоровье', kills: 'Убийства', watchdog: 'Журнал сторожа', diff: 'Различающиеся настройки', diffNone: 'У всех отвечающих серверов настройки одинаковы.', diffOne: 'Настройки сравниваются, когда отвечают хотя бы два сервера.', setting: 'Настройка' }
  };
  const LOW_TICK = 20;   // a KF2 server aims at 30

  let lang = 'en';
  function t(k, v) {
    let s = (TEXT[lang] || TEXT.en)[k];
    if (s == null) { s = TEXT.en[k] != null ? TEXT.en[k] : k; }
    return v ? s.replace(/\{(\w+)\}/g, (m, n) => (v[n] != null ? v[n] : m)) : s;
  }
  function pickLang(want) {
    const w = String(want || '').toLowerCase();
    if (/^zh/.test(w)) { return /tw|hk|mo|hant/.test(w) ? 'zh-TW' : 'zh-CN'; }
    if (/^pt/.test(w)) { return 'pt-BR'; }
    return Object.keys(TEXT).find(k => k === w.slice(0, 2)) || 'en';
  }

  const list = v => (Array.isArray(v) ? v : (v ? [v] : []));

  /* waiting | offline | loading | empty | online */
  function stateOf(s) {
    if (s.error) { return 'offline'; }
    if (!s.status) { return 'waiting'; }
    if (!s.status.running) { return 'loading'; }
    return list(s.status.players).length ? 'online' : 'empty';
  }
  function live(s) { const k = stateOf(s); return k === 'online' || k === 'empty'; }

  /* the average of the newest three samples (30 s), null without any. busy: only those with players on,
     as an empty server rests at 5 ticks */
  function tickOf(s, busy) {
    const p = list(s.status && s.status.perf).slice(0, 3).filter(x => !busy || x.players > 0).map(x => x.tickRate).filter(x => typeof x === 'number');
    return p.length ? Math.round(p.reduce((a, b) => a + b, 0) / p.length) : null;
  }
  function matchOf(d) {
    if (d.state === 'PendingMatch') { return t('lobby'); }
    if (d.state === 'MatchEnded') { return t('ended'); }
    if (d.trader) { return t('trader') + ' (' + t('wave', { w: d.wave, m: d.waveMax - 1 }) + ')'; }
    return d.wave >= d.waveMax ? t('boss') : t('wave', { w: d.wave, m: d.waveMax - 1 });
  }
  function span(sec) {
    if (sec < 90) { return sec + ' s'; }
    const m = Math.round(sec / 60);
    if (m < 90) { return m + ' min'; }
    return m < 2880 ? Math.floor(m / 60) + ' h ' + (m % 60) + ' min' : Math.round(m / 1440) + ' d';
  }
  function scheduleOf(c) {
    if (!c) { return ''; }
    if (!c.on) { return t('schedOff'); }
    const what = x => [x.profile, x.template].filter(Boolean).join(' + ') || t('nothing');
    const day = d => t('days').split(',')[d];
    return (c.now ? what(c.now) : t('schedNone')) + (c.next ? ' · ' + t('next', { d: day(c.next.day), t: c.next.time, w: what(c.next) }) : '');
  }

  function alerts(all) {
    const out = [];
    all.forEach(s => {
      if (s.error) { out.push(s.name + ': ' + t('e_' + s.error) + (s.age != null ? ' (' + t('seen', { s: span(s.age) }) + ')' : '')); }
      if (live(s)) {
        const n = tickOf(s, true), bad = list(s.status.checks).filter(c => c.level === 'error').length;
        if (n != null && n < LOW_TICK) { out.push(s.name + ': ' + t('a_tick', { n })); }
        if (bad) { out.push(s.name + ': ' + t('a_check', { n: bad })); }
      }
      if (s.watchdog && s.watchdog.crashes) { out.push(s.name + ': ' + t('a_crash', { n: s.watchdog.crashes })); }
    });
    const v = Array.from(new Set(all.filter(live).map(s => s.status.mod).filter(Boolean)));
    if (v.length > 1) { out.push(t('a_version', { v: v.join(' / ') })); }
    return out;
  }

  /* settings that are not the same on every server that answers: [{key, values: per server}], servers in order */
  function differences(all) {
    const on = all.filter(live), keys = [];
    on.forEach(s => Object.keys(s.status.settings || {}).forEach(k => { if (keys.indexOf(k) < 0) { keys.push(k); } }));
    const rows = keys.map(key => ({ key, values: on.map(s => { const v = (s.status.settings || {})[key]; return v == null ? '-' : String(v); }) }))
      .filter(r => r.values.some(v => v !== r.values[0]));
    return { servers: on.map(s => s.name), rows };
  }

  /* ------------------------------------------------------------ drawing */

  let data = null, stale = false;
  const open = {};      // which <details> are open, by server and part

  function el(tag, cls, kids) {
    const e = document.createElement(tag);
    if (cls) { e.className = cls; }
    list(kids).forEach(k => e.append(k));
    return e;
  }
  function table(heads, rows) {
    return el('div', 'tw', el('table', '', [el('thead', '', el('tr', '', heads.map(x => el('th', '', x)))),
      el('tbody', '', rows.map(r => el('tr', '', r.map(x => el('td', '', x == null || x === '' ? '-' : String(x))))))]));
  }
  function fold(key, title, body) {
    const d = el('details', '', [el('summary', '', title), body]);
    d.open = !!open[key];
    d.addEventListener('toggle', () => { open[key] = d.open; });
    return d;
  }
  function spark(hist) {
    const v = list(hist).map(x => x.tick).filter(x => typeof x === 'number');
    if (v.length < 2) { return ''; }
    const NS = 'http://www.w3.org/2000/svg', svg = document.createElementNS(NS, 'svg'), p = document.createElementNS(NS, 'polyline');
    const top = Math.max(30, ...v);
    svg.setAttribute('viewBox', '0 0 100 30');
    svg.setAttribute('preserveAspectRatio', 'none');
    svg.setAttribute('aria-hidden', 'true');
    p.setAttribute('points', v.map((x, i) => (100 * i / (v.length - 1)).toFixed(1) + ',' + (29 - 28 * x / top).toFixed(1)).join(' '));
    svg.append(p);
    return svg;
  }

  function card(s, i) {
    const st = stateOf(s), d = s.status, c = el('article', 'card' + (st === 'offline' ? ' off' : ''));
    c.append(el('div', 'hd', [el('h2', '', s.name), el('span', 'chip' + (st === 'offline' ? ' off' : live(s) ? ' on' : ''), t(st))]));
    if (d && d.server && d.server !== s.name) { c.append(el('div', 'muted', d.server)); }
    if (s.error) { c.append(el('div', 'neg', t('e_' + s.error) + (s.age != null ? ' (' + t('seen', { s: span(s.age) }) + ')' : ''))); }
    const dl = el('dl');
    const row = (k, v) => { if (v != null && v !== '') { dl.append(el('dt', '', t(k)), el('dd', '', String(v))); } };
    if (live(s)) {
      const p = list(d.players), n = tickOf(s), perf = list(d.perf)[0], tpl = d.template ? ' / ' + d.template : '';
      row('map', d.map);
      row('match', matchOf(d));
      row('players', p.length + (d.maxPlayers ? ' / ' + d.maxPlayers : '') + (d.spectators ? ' · ' + t('spec', { n: d.spectators }) : ''));
      row('rules', d.family ? d.family.charAt(0).toUpperCase() + d.family.slice(1) + tpl : '');
      row('cycle', d.settings && d.settings.SpawnCycle);
      row('sched', scheduleOf(d.schedule));
      row('tick', n);
      row('ping', perf && perf.pingMs != null ? perf.pingMs + ' ms' : null);
      row('version', d.mod);
    }
    if (s.memMB != null) {
      row('proc', (s.cpu != null ? s.cpu + ' %' : '-') + ' / ' + (s.memMB / 1024).toFixed(1) + ' GB');
      row('up', span(s.upMin * 60));
    }
    c.append(dl);
    if (live(s)) {
      c.append(spark(s.hist));
      if (list(d.players).length) {
        c.append(fold(i + 'p', t('players'), table([t('who'), t('perk'), t('hp'), t('kills'), t('ping')],
          list(d.players).map(x => [x.name, String(x.perk || '').replace(/^KFPerk_/, '') + (x.level ? ' ' + x.level : ''), x.health, x.kills, x.pingMs]))));
      }
    }
    if (s.watchdog && list(s.watchdog.lines).length) { c.append(fold(i + 'w', t('watchdog'), el('pre', '', list(s.watchdog.lines).join('\n')))); }
    if (/^https?:\/\//.test(s.admin || '')) {
      const a = el('a', '', t('admin'));
      a.href = s.admin; a.target = '_blank'; a.rel = 'noopener noreferrer';
      c.append(el('p', '', a));
    }
    return c;
  }

  function draw() {
    const $ = id => document.getElementById(id);
    document.documentElement.lang = lang;
    $('langL').textContent = t('lang');
    if (!data) { $('sum').textContent = stale ? t('stale') : t('waiting'); return; }
    const all = list(data.servers), on = all.filter(live);
    $('sum').textContent = stale ? t('stale') : t('sum', { n: on.length, m: all.length, p: on.reduce((a, s) => a + list(s.status.players).length, 0) });
    $('sum').className = stale ? 'neg' : '';
    const al = alerts(all);
    $('alerts').hidden = !al.length;
    $('alerts').replaceChildren(el('b', '', t('alerts')), el('ul', '', al.map(x => el('li', '', x))));
    $('cards').replaceChildren(...all.map(card));
    const df = differences(all);
    $('diff').replaceChildren(el('h2', '', t('diff')), df.servers.length < 2 ? el('p', 'muted', t('diffOne'))
      : df.rows.length ? table([t('setting')].concat(df.servers), df.rows.map(r => [r.key].concat(r.values))) : el('p', 'muted', t('diffNone')));
  }

  function poll() {
    fetch('api/fleet', { cache: 'no-store' }).then(r => { if (!r.ok) { throw new Error(r.status); } return r.json(); })
      .then(d => { data = d; stale = false; }, () => { stale = true; })
      .then(() => { draw(); setTimeout(poll, 3000); });
  }

  function start() {
    let kept = '';
    try { kept = localStorage.getItem('cdfleet.lang') || ''; } catch (e) { /* storage off */ }
    lang = TEXT[kept] ? kept : pickLang(navigator.language);
    const sel = document.getElementById('lang');
    Object.keys(TEXT).forEach(k => { const o = el('option', '', TEXT[k].name); o.value = k; o.selected = k === lang; sel.append(o); });
    sel.addEventListener('change', () => { lang = sel.value; try { localStorage.setItem('cdfleet.lang', lang); } catch (e) { /* storage off */ } draw(); });
    poll();
  }

  return { start, TEXT, stateOf, tickOf, matchOf, scheduleOf, alerts, differences, pickLang, span, setLang: l => { lang = l; } };
}));
