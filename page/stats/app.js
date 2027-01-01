/* CD Evolved stats - pages: match list, match detail, player list, player page.
   Data comes from the match files the server writes. When the page is served by a
   server that sets <body data-api="...">, it loads the matches from there; otherwise
   the visitor drops the files in, or looks at the sample. */
(function () {
  'use strict';
  const M = window.CDStatsModel;
  const I = window.CDStatsI18n;
  const C = window.CDStatsCharts;
  const R = window.CDStatsReplay;
  const K = window.CDStatsCoach;
  const t = I.t;
  const h = C.h;
  const COLORS = ['#338ced', '#e76624', '#00a888', '#d28e05', '#e24d8b', '#0aac23'];
  const OTHER = '#7d8796';

  // replays (#38) by match time and map (CDStatsReplay.keyOf)
  const state = { matches: [], source: 'none', status: '', boards: null, boardsStatus: '', replays: new Map() };
  const app = document.getElementById('app');

  /* ---------- formatting ---------- */
  // one formatter per locale and precision: every table cell goes through these
  const nfCache = new Map();
  const nf = d => {
    const k = I.locale() + '|' + d;
    let f = nfCache.get(k);
    if (!f) { f = new Intl.NumberFormat(I.locale(), { maximumFractionDigits: d, minimumFractionDigits: d }); nfCache.set(k, f); }
    return f;
  };
  const n0 = v => (v === null || v === undefined || isNaN(v) ? t('noValue') : nf(0).format(v));
  const n1 = v => (v === null || v === undefined || isNaN(v) ? t('noValue') : nf(1).format(v));
  const n2 = v => (v === null || v === undefined || isNaN(v) ? t('noValue') : nf(2).format(v));
  const pct = r => (r === null || r === undefined || isNaN(r) ? t('noValue') : nf(1).format(r * 100) + '%');
  const secs = v => (v === null || v === undefined ? t('noValue') : nf(1).format(v) + 's');
  function dur(s) {
    if (!(s >= 0)) return t('noValue');
    const m = Math.floor(s / 60), r = Math.round(s % 60);
    if (m >= 60) return Math.floor(m / 60) + ':' + String(m % 60).padStart(2, '0') + ':' + String(r).padStart(2, '0');
    return m + ':' + String(r).padStart(2, '0');
  }
  const dfCache = new Map();
  const dateFmt = () => {
    const k = I.locale();
    let f = dfCache.get(k);
    if (!f) { f = new Intl.DateTimeFormat(k, { year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit' }); dfCache.set(k, f); }
    return f;
  };
  const when = d => (d ? dateFmt().format(d) : t('noValue'));
  const colorOf = (m, p) => { const i = m.players.indexOf(p); return i >= 0 && i < COLORS.length ? COLORS[i] : OTHER; };

  function el(tag, cls, kids) {
    const e = h(tag, cls);
    (kids || []).forEach(k => { if (k !== null && k !== undefined) e.appendChild(typeof k === 'string' ? document.createTextNode(k) : k); });
    return e;
  }
  function link(text, href, cls) { const a = h('a', cls, text); a.href = href; return a; }
  function panel(title, body) {
    const p = h('section', 'panel');
    if (title) p.appendChild(h('div', 'panel-head', title));
    const b = h('div', 'panel-body');
    (Array.isArray(body) ? body : [body]).forEach(x => x && b.appendChild(x));
    p.appendChild(b);
    return p;
  }
  function tile(k, v, text) { return el('div', 'tile', [h('div', 'k', k), h('div', 'v' + (text ? ' text' : ''), v)]); }
  function chips(items, current, onPick) {
    const box = h('div', 'chips');
    items.forEach(it => {
      const b = h('button', 'chip' + (it.value === current ? ' selected' : ''));
      if (it.color) { const s = h('span', 'swatch'); s.style.background = it.color; b.appendChild(s); }
      b.appendChild(document.createTextNode(it.label));
      b.setAttribute('aria-pressed', it.value === current ? 'true' : 'false');
      b.onclick = () => onPick(it.value);
      box.appendChild(b);
    });
    return box;
  }
  function swatchName(m, p, href) {
    const box = h('span');
    const s = h('span', 'swatch');
    s.style.background = colorOf(m, p);
    box.appendChild(s);
    box.appendChild(href ? link(p.name, href, 'name') : h('span', 'name', p.name));
    return leftTag(box, p);
  }
  /* "6 at the clear (11 took part in all, some left early)": the players in the server when the match ended and,
     when some left before that, how many played in all. A player who left and came back counts once. */
  function teamSizeText(m) { return m.teamSize > 0 || !m.teamSure ? n0(m.teamSize) + (m.teamSure ? '' : '+') : t('noValue'); }
  function peopleText(m) {
    const s = m.teamSize > 0 || !m.teamSure ? t(m.victory ? 'atClear' : 'atEnd', { n: teamSizeText(m) }) : '';
    return m.players.length > m.teamSize ? s + (s ? ' (' : '') + t('joinedAll', { n: n0(m.players.length) }) + (s ? ')' : '') : s;
  }
  function leftTag(box, p) {
    if (p.here === false) box.appendChild(h('span', 'left-tag', t('leftEarly')));
    return box;
  }
  function badges(list, counts) {
    const box = h('span');
    list.forEach(b => {
      const x = h('span', 'badge', I.badge(b));
      if (counts) x.appendChild(h('span', 'n', '×' + counts[b]));
      box.appendChild(x);
    });
    return box;
  }
  function resultText(m) { return m.victory ? t('victory') : t('defeatAt', { n: m.waveReached }); }
  function waveName(tw) {
    let s = tw.boss ? t('boss') : t('waveLabel', { w: tw.wave });
    if (tw.loop > 0) s += ' · ' + t('loop', { n: tw.loop + 1 });
    if ((tw.attempt || 1) > 1) s += ' · ' + t('colAttempt') + ' ' + tw.attempt;
    return s;
  }
  function waveResult(r) {
    return { cleared: t('resCleared'), wiped: t('resWiped'), unfinished: t('resUnfinished') }[r] || r || t('noValue');
  }

  /* A table with clickable headers. columns: {label, num, sort(row), cell(row) -> string|Node} */
  function sortTable(columns, rows, opts) {
    opts = opts || {};
    const wrap = h('div', 'table-wrap');
    const table = h('table');
    const thead = h('thead');
    const trh = h('tr');
    const tbody = h('tbody');
    let sortIdx = opts.sortIdx !== undefined ? opts.sortIdx : -1;
    let asc = !!opts.asc;
    columns.forEach((c, i) => {
      const th = h('th', c.num ? 'num' : null, c.label);
      if (c.sort) {
        th.onclick = () => { if (sortIdx === i) asc = !asc; else { sortIdx = i; asc = !c.num; } draw(); };
      } else th.style.cursor = 'default';
      trh.appendChild(th);
    });
    thead.appendChild(trh);
    table.appendChild(thead);
    table.appendChild(tbody);
    wrap.appendChild(table);
    function draw() {
      Array.from(trh.children).forEach((th, i) => {
        th.classList.toggle('sorted', i === sortIdx);
        th.classList.toggle('asc', i === sortIdx && asc);
      });
      let list = rows.slice();
      if (sortIdx >= 0) {
        const f = columns[sortIdx].sort;
        list.sort((a, b) => {
          const x = f(a), y = f(b);
          if (x === y) return 0;
          if (x === null || x === undefined) return 1;
          if (y === null || y === undefined) return -1;
          const r = typeof x === 'string' ? x.localeCompare(y) : x - y;
          return asc ? r : -r;
        });
      }
      tbody.innerHTML = '';
      list.forEach(r => {
        const tr = h('tr', opts.href ? null : 'nolink');
        columns.forEach(c => {
          const td = h('td', (c.num ? 'num' : '') + (c.cls ? ' ' + c.cls : ''));
          const v = c.cell(r, td);
          if (v instanceof Node) td.appendChild(v); else td.textContent = v;
          tr.appendChild(td);
        });
        if (opts.href) {
          tr.tabIndex = 0;
          tr.onclick = ev => { if (ev.target.closest('a')) return; location.hash = opts.href(r); };
          tr.onkeydown = ev => { if (ev.key === 'Enter') location.hash = opts.href(r); };
        }
        tbody.appendChild(tr);
      });
      (opts.footRows || []).forEach(fr => tbody.appendChild(fr));
      if (!list.length && opts.empty) {
        const tr = h('tr', 'nolink');
        const td = h('td', 'muted', opts.empty);
        td.colSpan = columns.length;
        tr.appendChild(td);
        tbody.appendChild(tr);
      }
    }
    draw();
    return wrap;
  }
  /* A number cell with a bar behind it, scaled to the column's max */
  function barCell(max, fmt) {
    return (v, td) => {
      td.classList.add('cellbar');
      if (max > 0 && v > 0) { const f = h('span', 'fill'); f.style.width = Math.min(100, v / max * 100) + '%'; td.appendChild(f); }
      return h('span', null, fmt(v));
    };
  }

  /* ---------- loading ---------- */
  function readFiles(files) {
    const list = Array.from(files).filter(f => /\.json$/i.test(f.name));
    let bad = 0, replays = 0;
    return Promise.all(list.map(f => f.text().then(txt => {
      try {
        const raw = JSON.parse(txt);
        // a replay file (#38) sits next to its match file
        if (R.isReplay(raw)) { const rp = R.parse(raw); state.replays.set(rp.key, rp); rememberReplay(raw); replays++; return null; }
        return M.normalize(raw);
      } catch (e) { bad++; return null; }
    }))).then(ms => {
      const ok = ms.filter(Boolean);
      if (!ok.length && replays && state.source !== 'sample') {
        // only replays: keep the matches already loaded
        state.status = t('rpLoadedAdd', { n: replays });
        route();
        return;
      }
      if (state.source === 'sample') { state.matches = []; }
      state.source = 'files';
      state.boards = null;
      const added = M.addMatches(state.matches, ok);
      try { sessionStorage.removeItem('cdstats.source'); } catch (e) { /* storage off */ }
      remember(ok);
      state.status = t('loadedAdd', { n: added }) + (replays ? ' · ' + t('rpLoadedAdd', { n: replays }) : '') + (bad ? ' · ' + t('loadBad', { n: bad }) : '');
      route();
    });
  }

  /* Loaded files survive a reload of the tab (not stored anywhere else) */
  let rememberedRaw = [];
  let rememberedReplays = [];
  function rememberReplay(raw) {
    try {
      rememberedReplays = rememberedReplays.filter(x => R.keyOf(x.time, x.map) !== R.keyOf(raw.time, raw.map)).concat([raw]);
      sessionStorage.setItem('cdstats.replays', JSON.stringify(rememberedReplays));
    } catch (e) { /* replays are large: keep them in memory only */ }
  }
  function remember(ms) {
    try {
      rememberedRaw = rememberedRaw.concat(ms.map(m => m._raw)).filter(Boolean);
      sessionStorage.setItem('cdstats.files', JSON.stringify(rememberedRaw));
    } catch (e) { /* too large or storage off: keep in memory only */ }
  }

  // made-up matches (stats/sample.js makes them in the browser, the same every time)
  const SAMPLE_MATCHES = 100;

  function loadSample() {
    const use = () => {
      const raws = window.CDStatsSample.generate(SAMPLE_MATCHES);
      raws.push(window.CDStatsSample.rematch(raws[raws.length - 1]));   // something for the Ghost tab to compare
      state.matches = [];
      M.addMatches(state.matches, raws.map(raw => M.normalize(raw)));
      state.source = 'sample';
      state.status = '';
      state.boards = null;
      try { sessionStorage.setItem('cdstats.source', 'sample'); } catch (e) { /* storage off */ }
      route();
    };
    if (window.CDStatsSample) return use();
    const s = document.createElement('script');
    s.src = 'stats/sample.js';
    s.onload = use;
    document.head.appendChild(s);
  }

  function clearAll() {
    state.matches = [];
    state.source = 'none';
    state.status = '';
    state.boards = null;
    rememberedRaw = [];
    rememberedReplays = [];
    state.replays = new Map();
    try { sessionStorage.removeItem('cdstats.files'); sessionStorage.removeItem('cdstats.source'); sessionStorage.removeItem('cdstats.replays'); } catch (e) { /* storage off */ }
    location.hash = '#/matches';
    route();
  }

  function loadPanel() {
    const drop = h('div', 'drop');
    drop.appendChild(h('span', null, t('loadDrop')));
    const input = h('input');
    input.type = 'file';
    input.multiple = true;
    input.accept = '.json,application/json';
    input.onchange = () => readFiles(input.files);
    const pick = h('button', 'btn', t('loadPick'));
    pick.onclick = () => input.click();
    drop.appendChild(input);
    drop.appendChild(pick);
    const sample = h('button', 'btn', t('loadSample'));
    sample.onclick = loadSample;
    drop.appendChild(sample);
    if (state.matches.length) {
      const clr = h('button', 'btn', t('loadClear'));
      clr.onclick = clearAll;
      drop.appendChild(clr);
    }
    if (state.status) drop.appendChild(h('span', 'load-status', state.status));
    ['dragenter', 'dragover'].forEach(ev => drop.addEventListener(ev, e => { e.preventDefault(); drop.classList.add('over'); }));
    ['dragleave', 'drop'].forEach(ev => drop.addEventListener(ev, e => { e.preventDefault(); drop.classList.remove('over'); }));
    drop.addEventListener('drop', e => readFiles(e.dataTransfer.files));
    const p = panel(t('loadHead'), [drop, h('p', 'hint', t('loadWhere'))]);
    return p;
  }

  /* ---------- top bar ---------- */
  function topbar(active) {
    const bar = h('header', 'topbar');
    bar.appendChild(h('div', 'brand', 'CD EVOLVED'));
    const nav = h('nav', 'tabs');
    [['matches', t('navMatches'), '#/matches'], ['players', t('navPlayers'), '#/players'], ['leaderboard', t('navLeaderboard'), '#/leaderboard'],
      ['weekly', t('navWeekly'), '#/weekly'], ['cycles', t('navCycles'), '#/cycles'], ['mastery', t('navMastery'), '#/mastery']].forEach(([k, label, href]) => {
      const a = link(label, href, 'tab' + (active === k ? ' selected' : ''));
      nav.appendChild(a);
    });
    bar.appendChild(nav);
    bar.appendChild(h('div', 'spacer'));
    const lp = h('label', 'lang-pick');
    lp.appendChild(h('span', null, t('language')));
    const sel = h('select');
    I.LANGS.forEach(([code, label]) => {
      const o = h('option', null, label);
      o.value = code;
      if (code === I.lang) o.selected = true;
      sel.appendChild(o);
    });
    sel.onchange = () => { I.setLang(sel.value); route(); };
    lp.appendChild(sel);
    bar.appendChild(lp);
    return bar;
  }

  function banner() {
    if (state.source === 'sample') return h('div', 'banner sample', t('sampleBanner'));
    if (state.source === 'server') return h('div', 'banner', t('serverBanner'));
    return null;
  }

  /* ---------- match list ---------- */
  const listState = { q: '', result: 'all' };
  function viewMatches(main) {
    if (state.source !== 'server') main.appendChild(loadPanel());
    if (!state.matches.length) {
      main.appendChild(el('div', 'panel empty-state', [h('h2', null, t('emptyTitle')), h('p', null, t(state.source === 'server' ? 'emptyServer' : 'emptyText'))]));
      return;
    }
    const all = state.matches;
    const wins = all.filter(m => m.victory).length;
    const people = new Set();
    all.forEach(m => m.players.forEach(p => people.add(p.steamId)));
    const tiles = el('div', 'tiles', [
      tile(t('matches'), n0(all.length)),
      tile(t('wins'), n0(wins)),
      tile(t('winRate'), pct(wins / all.length)),
      tile(t('playersN'), n0(people.size)),
      tile(t('playTime'), dur(all.reduce((s, m) => s + m.duration, 0)))
    ]);
    main.appendChild(tiles);

    const filters = h('div', 'filters');
    const q = h('input');
    q.type = 'search';
    q.placeholder = t('search');
    q.value = listState.q;
    q.setAttribute('aria-label', t('search'));
    filters.appendChild(q);
    const resBox = h('span');
    filters.appendChild(resBox);
    const count = h('span', 'count');
    filters.appendChild(count);
    main.appendChild(filters);
    const tableBox = h('div');
    main.appendChild(tableBox);

    function draw() {
      resBox.innerHTML = '';
      resBox.appendChild(chips([
        { value: 'all', label: t('resultAll') }, { value: 'win', label: t('resultWin') }, { value: 'loss', label: t('resultLoss') }
      ], listState.result, v => { listState.result = v; draw(); }));
      const needle = listState.q.trim().toLowerCase();
      const rows = all.filter(m => {
        if (listState.result === 'win' && !m.victory) return false;
        if (listState.result === 'loss' && m.victory) return false;
        if (!needle) return true;
        return [m.map, m.cycle].concat(m.players.map(p => p.name)).some(s => String(s).toLowerCase().includes(needle));
      });
      count.textContent = rows.length + ' / ' + all.length;
      tableBox.innerHTML = '';
      tableBox.appendChild(sortTable([
        { label: t('colDate'), sort: m => (m.time ? m.time.getTime() : 0), cell: m => when(m.time) },
        { label: t('colMap'), sort: m => M.mapName(m.map), cell: m => M.mapName(m.map) },
        { label: t('colCycle'), sort: m => m.cycle, cell: m => m.cycle || t('noValue') },
        { label: t('colDiff'), sort: m => m.difficulty, cell: m => I.diff(m.difficulty) },
        { label: t('colLength'), sort: m => m.gameLength, cell: m => I.length(m.gameLength) },
        { label: t('colResult'), sort: m => (m.victory ? 1000 : m.waveReached), cell: m => h('span', m.victory ? 'res-win' : 'res-loss', resultText(m)) },
        { label: t('colPlayers'), num: true, sort: m => m.teamSize, cell: m => teamSizeText(m) },
        { label: t('colMM'), num: true, sort: m => Number(m.maxMonsters) || 0, cell: m => mmCell(m.maxMonsters === null ? t('noValue') : String(m.maxMonsters), m) },
        { label: t('colWSF'), num: true, sort: m => Number(m.wsf) || 0, cell: m => (m.wsf === null ? t('noValue') : String(m.wsf)) },
        { label: t('colDuration'), num: true, sort: m => m.duration, cell: m => dur(m.duration) }
      ], rows, { sortIdx: 0, asc: false, href: m => '#/match/' + encodeURIComponent(m.id), empty: t('noRows') }));
    }
    q.oninput = () => { listState.q = q.value; draw(); };
    draw();
  }

  /* ---------- match detail ---------- */
  const TABS = [['overview', 'tabOverview'], ['waves', 'tabWaves'], ['timeline', 'tabTimeline'],
    ['contribution', 'tabContribution'], ['taken', 'tabTaken'], ['heatmap', 'tabHeatmap'], ['replay', 'tabReplay'], ['ghost', 'tabGhost']];
  const matchState = { wave: null, taken: null, heat: '', ghost: '', rp: { match: '', wave: null, speed: 1, follow: '', t: 0 } };

  function viewMatch(main, id, tab) {
    const m = state.matches.find(x => x.id === id);
    if (!m) { location.hash = '#/matches'; return; }
    if (!TABS.some(x => x[0] === tab)) tab = 'overview';
    const base = '#/match/' + encodeURIComponent(m.id);

    const head = h('div', 'panel-body');
    const top = h('div', 'match-head');
    top.appendChild(link('← ' + t('back'), '#/matches', 'btn'));
    top.appendChild(h('h2', null, M.mapName(m.map)));
    top.appendChild(h('span', m.victory ? 'res-win' : 'res-loss', resultText(m)));
    top.appendChild(h('span', 'meta', [when(m.time), m.cycle, I.diff(m.difficulty), I.length(m.gameLength), peopleText(m)].filter(Boolean).join(' · ')));
    head.appendChild(top);
    if (m.settingsCode) {
      const row = h('div', 'code-row');
      row.appendChild(h('span', 'muted', t('settingsCode')));
      row.appendChild(h('code', null, m.settingsCode));
      const b = h('button', 'btn small', t('copy'));
      b.onclick = () => copyText(m.settingsCode).then(() => { b.textContent = t('copied'); setTimeout(() => { b.textContent = t('copy'); }, 1500); });
      row.appendChild(b);
      head.appendChild(row);
    }
    const hp = h('section', 'panel');
    hp.appendChild(head);
    main.appendChild(hp);

    if (m.lite) { liteMatch(main, m); return; }

    const sub = h('nav', 'subtabs');
    TABS.forEach(([k, key]) => sub.appendChild(link(t(key), base + '/' + k, 'tab' + (k === tab ? ' selected' : ''))));
    main.appendChild(sub);

    const body = h('div');
    main.appendChild(body);
    ({ overview: tabOverview, waves: tabWaves, timeline: tabTimeline, contribution: tabContribution, taken: tabTaken, heatmap: tabHeatmap, replay: tabReplay, ghost: tabGhost })[tab](body, m);
  }

  /* A match older than the ones whose details the server keeps ready: its totals, and where the rest is */
  function liteMatch(main, m) {
    main.appendChild(panel(null, h('p', 'hint', state.loading ? t('liteLoading') : t('liteNote', { file: M.fileOf(m) }))));
    main.appendChild(sortTable([
      { label: t('colPlayer'), sort: p => p.name, cell: p => { const b = h('span'); b.appendChild(link(p.name, '#/player/' + encodeURIComponent(p.steamId))); return leftTag(b, p); } },
      { label: t('colPerk'), sort: p => I.perk(p.perk), cell: p => I.perk(p.perk) },
      { label: t('colKills'), num: true, sort: p => p.kills, cell: p => n0(p.kills) },
      { label: t('colLarge'), num: true, sort: p => p.largeKills, cell: p => n0(p.largeKills) },
      { label: t('colDealt'), num: true, sort: p => p.damageDealt, cell: p => n0(p.damageDealt) },
      { label: t('colTaken'), num: true, sort: p => p.damageTaken, cell: p => n0(p.damageTaken) },
      { label: t('colHeals'), num: true, sort: p => p.healsGiven, cell: p => n0(p.healsGiven) },
      { label: t('colAcc'), num: true, sort: p => p.accuracy, cell: p => pct(p.accuracy) },
      { label: t('colHS'), num: true, sort: p => p.headshotRate, cell: p => pct(p.headshotRate) },
      { label: t('colDeaths'), num: true, sort: p => p.deaths, cell: p => n0(p.deaths) }
    ], m.players, { sortIdx: 4 }));
  }

  function tabOverview(body, m) {
    const sum = k => m.players.reduce((s, p) => s + p[k], 0);
    const team = h('tr', 'team nolink');
    const cells = [t('teamTotal'), '', n0(sum('kills')), n0(sum('largeKills')), n0(sum('damageDealt')), n0(sum('damageTaken')),
      n0(sum('healsGiven')), '', '', n0(sum('deaths')), '', ''];
    cells.forEach((c, i) => team.appendChild(h('td', i >= 2 && i <= 10 ? 'num' : null, c)));
    const maxDealt = Math.max(...m.players.map(p => p.damageDealt), 0);
    body.appendChild(sortTable([
      { label: t('colPlayer'), sort: p => p.name, cell: p => swatchName(m, p, '#/player/' + encodeURIComponent(p.steamId)) },
      { label: t('colPerk'), sort: p => I.perk(p.perk), cell: p => I.perk(p.perk) },
      { label: t('colKills'), num: true, sort: p => p.kills, cell: p => n0(p.kills) },
      { label: t('colLarge'), num: true, sort: p => p.largeKills, cell: p => n0(p.largeKills) },
      { label: t('colDealt'), num: true, sort: p => p.damageDealt, cell: (p, td) => barCell(maxDealt, n0)(p.damageDealt, td) },
      { label: t('colTaken'), num: true, sort: p => p.damageTaken, cell: p => n0(p.damageTaken) },
      { label: t('colHeals'), num: true, sort: p => p.healsGiven, cell: p => n0(p.healsGiven) },
      { label: t('colAcc'), num: true, sort: p => p.accuracy, cell: p => pct(p.accuracy) },
      { label: t('colHS'), num: true, sort: p => p.headshotRate, cell: p => pct(p.headshotRate) },
      { label: t('colDeaths'), num: true, sort: p => p.deaths, cell: p => n0(p.deaths) },
      { label: t('colContribution'), num: true, sort: p => p.total, cell: p => n2(p.total) },
      { label: t('colBadges'), cell: p => badges(p.badges) }
    ], m.players, { sortIdx: 4, footRows: [team] }));

    const grid = h('div', 'section-grid');
    grid.style.marginTop = '12px';
    const weapons = [];
    m.players.forEach(p => p.weapons.forEach(w => weapons.push({ p, w })));
    const maxW = Math.max(...weapons.map(x => x.w.damage || 0), 0);
    // the weapon table is wide (#46): it takes the whole row
    const weapPanel = grid.appendChild(panel(t('weaponsHead'), sortTable([
      { label: t('colPlayer'), sort: x => x.p.name, cell: x => swatchName(m, x.p) },
      { label: t('colWeapon'), sort: x => M.weaponName(x.w.weapon), cell: x => M.weaponName(x.w.weapon) },
      { label: t('colDamage'), num: true, sort: x => x.w.damage || 0, cell: (x, td) => barCell(maxW, n0)(x.w.damage || 0, td) },
      { label: t('colKills'), num: true, sort: x => x.w.kills || 0, cell: x => n0(x.w.kills || 0) },
      { label: t('colLarge'), num: true, sort: x => x.w.largeKills || 0, cell: x => n0(x.w.largeKills || 0) },
      // #46: damage per second in hand, damage per round, seconds from a large zed's first hit to the kill
      { label: t('colWDps'), num: true, sort: x => x.w.dps || 0, cell: x => n0(x.w.dps) },
      { label: t('colPerAmmo'), num: true, sort: x => x.w.damagePerAmmo || 0, cell: x => n1(x.w.damagePerAmmo) },
      { label: t('colLargeTime'), num: true, sort: x => x.w.largeKillSeconds || 0, cell: x => secs(x.w.largeKillSeconds) }
    ], weapons, { sortIdx: 2 })));
    weapPanel.style.gridColumn = '1 / -1';
    const large = [];
    m.players.forEach(p => p.largeZeds.forEach(z => large.push({ p, z })));
    grid.appendChild(panel(t('largeHead'), sortTable([
      { label: t('colPlayer'), sort: x => x.p.name, cell: x => swatchName(m, x.p) },
      { label: t('colZed'), sort: x => x.z.zed, cell: x => x.z.zed },
      { label: t('colKills'), num: true, sort: x => x.z.kills || 0, cell: x => n0(x.z.kills || 0) },
      { label: t('colUnraged'), num: true, sort: x => x.z.killedUnraged || 0, cell: x => n0(x.z.killedUnraged || 0) },
      { label: t('colRaged'), num: true, sort: x => x.z.raged || 0, cell: x => n0(x.z.raged || 0) },
      { label: t('colTTK'), num: true, sort: x => x.z.avgTimeToKill || 0, cell: x => secs(x.z.avgTimeToKill) }
    ], large, { sortIdx: 2 })));
    // #51: where each player's Dosh went
    if (m.players.some(p => p.dosh)) {
      const ds = m.players.filter(p => p.dosh);
      const carried = p => {
        const c = (p.dosh.periods || []).filter(q => q.carried !== null && q.carried !== undefined && q.wave > 0);
        return c.length ? c.reduce((s, q) => s + q.carried, 0) / c.length : null;
      };
      const doshPanel = grid.appendChild(panel(t('doshHead'), sortTable([
        { label: t('colPlayer'), sort: p => p.name, cell: p => swatchName(m, p) },
        { label: t('colEarned'), num: true, sort: p => p.dosh.earned, cell: p => n0(p.dosh.earned) },
        { label: t('colSpent'), num: true, sort: p => p.dosh.spent, cell: p => n0(p.dosh.spent) },
        { label: t('colTossed'), num: true, sort: p => p.dosh.tossed, cell: p => n0(p.dosh.tossed) },
        { label: t('colPicked'), num: true, sort: p => p.dosh.pickedUp, cell: p => n0(p.dosh.pickedUp) },
        { label: t('colSold'), num: true, sort: p => p.dosh.sold, cell: p => n0(p.dosh.sold) },
        { label: t('colCarried'), num: true, sort: p => carried(p) || 0, cell: p => n0(carried(p)) }
      ], ds, { sortIdx: 1 })));
      doshPanel.style.gridColumn = '1 / -1';
    }
    body.appendChild(grid);
  }

  function tabWaves(body, m) {
    const tw = m.teamWaves;
    const maxDps = Math.max(...tw.map(w => w.damagePerSecond || 0), 0);
    body.appendChild(sortTable([
      { label: t('colWave'), sort: w => w.index, cell: w => waveName(w) },
      { label: t('colResult'), sort: w => w.result, cell: w => h('span', w.result === 'wiped' ? 'res-loss' : w.result === 'cleared' ? 'res-win' : null, waveResult(w.result)) },
      { label: t('colPlayers'), num: true, sort: w => w.players, cell: w => n0(w.players) },
      { label: t('colDuration'), num: true, sort: w => w.duration, cell: w => dur(w.duration) },
      { label: t('colMMReached'), num: true, sort: w => w.mmReachedAt, cell: w => secs(w.mmReachedAt) },
      { label: t('colAtMM'), num: true, sort: w => w.timeAtMMPct, cell: (w, td) => barCell(100, v => n1(v) + '%')(w.timeAtMMPct || 0, td) },
      { label: t('colPeakAlive'), num: true, sort: w => w.peakAlive, cell: w => n0(w.peakAlive) },
      { label: t('colAvgAlive'), num: true, sort: w => w.avgAlive, cell: w => n1(w.avgAlive) },
      { label: t('colKills'), num: true, sort: w => w.zedKills, cell: w => n0(w.zedKills) },
      { label: t('colLarge'), num: true, sort: w => w.largeKills, cell: w => n0(w.largeKills) },
      { label: t('colDeaths'), num: true, sort: w => w.deaths, cell: w => n0(w.deaths) },
      { label: t('colDPS'), num: true, sort: w => w.damagePerSecond, cell: (w, td) => barCell(maxDps, n0)(w.damagePerSecond || 0, td) },
      { label: t('colTrader'), num: true, sort: w => w.traderBefore, cell: w => (w.traderBefore ? dur(w.traderBefore) : t('noValue')) }
    ], tw, { sortIdx: 0, asc: true }));
    if (tw.some(w => w.lanes && w.lanes.length)) body.appendChild(lanesPanel(tw));
    tw.filter(w => w.wipe).forEach(w => body.appendChild(wipePanel(w)));
    if (m.dynamic) body.appendChild(dynamicPanel(m.dynamic));
  }

  /* Lanes (#44): each side of the team per wave: share of the zeds that came near, kills there, seconds under pressure */
  function lanesPanel(tw) {
    const SIDES = ['front', 'right', 'back', 'left'];
    const side = (w, s) => (w.lanes || []).find(x => x.side === s);
    const cell = s => w => {
      const x = side(w, s);
      return x ? n0(x.nearPct) + '% · ' + n0(x.kills) + (x.pressureSeconds >= 5 ? ' · ' + x.pressureSeconds + 's' : '') : t('noValue');
    };
    const rows = tw.filter(w => w.lanes && w.lanes.length);
    const table = sortTable([{ label: t('colWave'), sort: w => w.index, cell: w => waveName(w) }].concat(SIDES.map(s => ({
      label: I.wipe('Dir' + s[0].toUpperCase() + s.slice(1)), num: true, sort: w => (side(w, s) || {}).nearPct || 0, cell: cell(s)
    }))), rows, { sortIdx: 0, asc: true });
    return panel(t('lanesHead'), [h('p', 'muted', t('lanesNote')), table]);
  }

  /* Why a wave was lost (#36): the timed lines and the likely causes the server worked out */
  function wipePanel(w) {
    const mmss = s => { const v = Math.max(0, Math.round(s || 0)); return Math.floor(v / 60) + ':' + String(v % 60).padStart(2, '0'); };
    const head = (w.attempt || 1) > 1 ? I.wipe('TitleAttempt', [w.wave, w.attempt]) : I.wipe('Title', [w.wave]);
    const list = h('ul', 'wipe-lines');
    (w.wipe.events || []).forEach(e => {
      const li = h('li');
      li.appendChild(h('span', 'wipe-time', mmss(e.t)));
      const killer = e.killer && !/^Source/.test(e.killer) ? ' (' + e.killer + ')' : '';
      li.appendChild(document.createTextNode(I.wipe(e.key, e.args) + killer));
      list.appendChild(li);
    });
    const f = (w.wipe.factors || []).map(x => I.wipe(x.key, x.args));
    const causes = h('p', 'wipe-causes', I.wipe('Factors') + (f.length ? f.join(' / ') : I.wipe('FactorNone')));
    return panel(head, [list, causes].concat(w.wipe.scene && w.wipe.scene.id ? [h('h3', 'scene-head', t('scHead'))].concat(sceneBody(w.wipe.scene)) : []));
  }

  /* A practice command with its copy button */
  function command(text) {
    const box = h('span', 'practice');
    box.appendChild(h('code', null, '!cdtrain ' + text));
    const b = h('button', 'btn', t('copy'));
    b.onclick = () => copyText('!cdtrain ' + text).then(() => { b.textContent = t('copied'); setTimeout(() => { b.textContent = t('copy'); }, 1500); });
    box.appendChild(b);
    return box;
  }

  /* A wipe that can be played again in Training (#70): what it was, the command and what it leaves out */
  function sceneBody(s) {
    const zeds = Object.keys(s.zeds || {}).map(k => k + ' ' + s.zeds[k]).join(' / ');
    return [
      h('p', null, t('scWhat', { s: n0(s.before), zeds: zeds || t('noValue'), living: n0(s.living), players: n0(s.players) })),
      el('p', null, [command('scene ' + s.id)]),
      h('p', 'muted', t('scLimits', { later: n0(s.later), more: n0(s.more) })),
      h('p', 'muted', t('scWhere'))
    ];
  }

  /* Personal Coach (#69): up to three things to work on, from coach.js */
  function coachPanel(a) {
    const body = h('div', 'coach');
    const TEXT = { v: n2, calm: pct, deaths: n1, share: pct, source: x => x || t('noValue'), weapon: M.weaponName };
    const draw = wanted => {
      body.replaceChildren();
      const c = K.coach(a.entries, wanted);
      if (!c.set.length) { body.appendChild(h('p', 'muted', t('coachEmpty'))); return; }
      if (c.perks.length > 1) body.appendChild(chips(c.perks.map(x => ({ value: x.perk, label: I.perk(x.perk) + ' · ' + x.count })), c.perk, draw));
      body.appendChild(h('p', 'muted', t('coachSet', { n: c.set.length, perk: I.perk(c.perk), from: when(c.set[c.set.length - 1].match.time), to: when(c.set[0].match.time) })));
      const list = h('div', 'coach-items');
      c.items.forEach(it => {
        const vars = {};
        Object.keys(it.vars).forEach(k => {
          const f = k === 'now' || k === 'before' ? (it.key === 'Ammo' ? n1 : pct) : k === 'deaths' && it.key === 'Wave' ? n0 : TEXT[k] || n0;
          vars[k] = f(it.vars[k]);
        });
        list.appendChild(el('section', 'coach-item', [
          h('h3', null, t('co' + it.key)),
          h('p', null, t('co' + it.key + 'Why', vars)),
          el('p', null, [h('span', 'coach-k', t('coachPractice')), command(it.practice)]),
          el('p', null, [h('span', 'coach-k', t('coachNext')), h('span', null, t('co' + it.key + 'Next', vars))])
        ]));
      });
      if (c.items.length) { body.appendChild(list); body.appendChild(h('p', 'muted', t('coachWhere'))); }
      else if (c.missing.length < 4) body.appendChild(h('p', null, t('coachNone')));
      if (c.missing.length) {
        body.appendChild(h('p', 'muted', t('coachMissing', { list: c.missing.map(x => t('coachHave', { name: t('co' + x.key), have: x.have, need: x.need })).join(', ') })));
      }
      body.appendChild(h('p', 'muted', t('coachNote')));
    };
    draw('');
    return panel(t('coachHead'), body);
  }

  /* Dynamic difficulty (#39): each wave's team margin and the load it gave the next wave */
  function dynamicPanel(d) {
    const PARTS = ['zeds', 'survival', 'large', 'spawn', 'supply', 'support'];
    const summary = t('dynSummary', {
      mode: t('dm_' + (d.mode || 'classic')),
      gen: d.source === 'generated' ? t('dynGen', { seed: d.seed }) : '',
      start: d.start || 'custom', cleared: d.cleared || 0, peak: n2(d.peakLoad)
    }) + (d.settingsChanged ? t('dynChanged') : '');
    const rows = d.waves.map((w, i) => Object.assign({ index: i }, w));
    const table = sortTable([
      { label: t('colWave'), sort: w => w.index, cell: w => waveName({ wave: w.wave, loop: Math.max(0, (w.loop || 1) - 1), attempt: w.attempt, boss: w.reason === 'hold_boss' }) },
      { label: t('colResult'), sort: w => w.result, cell: w => h('span', w.result === 'wiped' ? 'res-loss' : w.result === 'cleared' ? 'res-win' : null, waveResult(w.result)) },
      { label: t('colMargin'), num: true, sort: w => w.score, cell: (w, td) => barCell(100, n1)(w.score || 0, td) },
      { label: t('colParts'), sort: w => w.score, cell: w => PARTS.map(k => (w.axes && w.axes[k] !== null && w.axes[k] !== undefined ? Math.round(w.axes[k]) : '-')).join(' / ') },
      { label: t('colLoad'), num: true, sort: w => w.loadAfter, cell: w => 'x' + n2(w.loadBefore) + ' → x' + n2(w.loadAfter) },
      { label: t('colStep'), num: true, sort: w => w.step, cell: w => (w.step > 0 ? '+' : '') + (w.step || 0) + '%' },
      { label: t('colReason'), sort: w => w.reason, cell: w => t('rs_' + w.reason) },
      { label: t('colKnobs'), sort: w => w.mm, cell: w => [w.mm, w.cs, n2(w.sp), w.wsf].join(' / ') },
      { label: t('colSquads'), sort: w => w.squads || '', cell: w => w.squads || t('noValue') }
    ], rows, { sortIdx: 0, asc: true });
    return panel(t('dynHead'), [h('p', null, summary), h('p', 'muted', t('dynNote')), table]);
  }

  const switchLabels = () => ({ chart: t('showChart'), table: t('showTable') });

  function tabTimeline(body, m) {
    const waves = M.seriesWaves(m);
    if (!waves.length) { body.appendChild(panel(null, h('p', 'muted', t('tlNone')))); return; }
    if (matchState.waveFor !== m.id || !waves.some(w => w.teamWave === matchState.wave)) {
      matchState.wave = waves[0].teamWave;
      matchState.waveFor = m.id;
    }
    const tools = h('div', 'row-tools');
    tools.appendChild(chips(waves.map(w => {
      const tw = m.teamWaves[w.teamWave] || { wave: w.wave, loop: w.loop, attempt: w.attempt };
      return { value: w.teamWave, label: waveName(Object.assign({}, tw, { loop: w.loop, attempt: w.attempt })) };
    }), matchState.wave, v => { matchState.wave = v; route(); }));
    body.appendChild(tools);
    const rows = M.seriesFor(m, matchState.wave);
    const step = rows[0] ? rows[0].step : 10;
    const xHead = s => t('tlSeconds') + ': ' + s;
    const mk = (title, key, yMax, fmt) => C.framed(title, box => C.lineChart(box, {
      series: rows.map(r => ({ name: r.player.name, color: colorOf(m, r.player), values: r[key] })),
      step, xLabel: t('tlSeconds'), xHead, yMax, yFmt: fmt
    }), () => {
      const n = Math.max(...rows.map(r => r[key].length));
      const tr = [];
      for (let i = 0; i < n; i++) tr.push([String(i * step)].concat(rows.map(r => (r[key][i] === undefined ? '' : n0(r[key][i])))));
      return C.simpleTable([t('tlSeconds')].concat(rows.map(r => r.player.name)), tr, 1);
    }, switchLabels());
    body.appendChild(mk(t('tlDamage'), 'damage', undefined, n0));
    body.appendChild(mk(t('tlHealth'), 'health', 100, n0));
  }

  function tabContribution(body, m) {
    const axes = [['clear', 'axClear'], ['large', 'axLarge'], ['support', 'axSupport'], ['survival', 'axSurvival'], ['total', 'axTotal']];
    const has = m.players.some(p => p.contribution);
    if (!has) { body.appendChild(panel(null, h('p', 'muted', t('noValue')))); return; }
    const solo = m.players.length === 1 || m.players.some(p => p.contribution && p.contribution.vsTeam === false);
    const groups = axes.map(([k, key]) => ({
      label: t(key),
      bars: m.players.map(p => ({ name: p.name + ' (' + I.perk(p.perk) + ')', color: colorOf(m, p), value: p.contribution ? p.contribution[k] : null }))
    }));
    body.appendChild(C.framed(t('tabContribution'), box => {
      C.barGroups(box, { groups, ref: 1, refLabel: t('perkStandard'), fmt: v => n2(v) });
      box.appendChild(h('p', 'note', t('contribNote')));
      if (solo) box.appendChild(h('p', 'note', t('contribSolo')));
    }, () => C.simpleTable([t('colPlayer'), t('colPerk')].concat(axes.map(a => t(a[1]))),
      m.players.map(p => [p.name, I.perk(p.perk)].concat(axes.map(([k]) => n2(p.contribution ? p.contribution[k] : null)))), 2),
    switchLabels()));

    // #45: each player's contribution wave by wave (100 = what the perk is expected to do)
    if (m.players.some(p => p.contribWaves.some(w => w.index && typeof w.index.total === 'number'))) {
      const n = m.teamWaves.length;
      const series = m.players.map(p => {
        const values = new Array(n).fill(0);
        p.contribWaves.forEach(w => { if (w.index && typeof w.index.total === 'number' && w.teamWave < n) values[w.teamWave] = Math.round(w.index.total * 100); });
        return { name: p.name, color: colorOf(m, p), values };
      });
      const xTick = i => (m.teamWaves[i] ? waveName(m.teamWaves[i]) : '');
      body.appendChild(h('div')).style.height = '12px';
      body.appendChild(C.framed(t('contribByWave'), box => {
        C.lineChart(box, { series, step: 1, xLabel: t('colWave'), xTick, refY: 100, markers: true, yFmt: n0 });
        box.appendChild(h('p', 'note', t('contribByWaveNote')));
      }, () => C.simpleTable([t('colWave')].concat(series.map(s => s.name)),
        m.teamWaves.map((w, i) => [waveName(w)].concat(series.map(s => n0(s.values[i])))), 1), switchLabels()));
    }

    const sumW = (p, k) => p.contribWaves.reduce((s, w) => s + (Number(w[k]) || 0), 0);
    if (m.players.some(p => p.contribWaves.length)) {
      body.appendChild(h('div')).style.height = '12px';
      body.appendChild(panel(t('colContribution') + ' · ' + t('tabWaves'), sortTable([
        { label: t('colPlayer'), sort: p => p.name, cell: p => swatchName(m, p) },
        { label: t('cbZed'), num: true, sort: p => sumW(p, 'zedPoints'), cell: p => n1(sumW(p, 'zedPoints')) },
        { label: t('cbLarge'), num: true, sort: p => sumW(p, 'largePoints'), cell: p => n1(sumW(p, 'largePoints')) },
        { label: t('cbStuns'), num: true, sort: p => sumW(p, 'stuns'), cell: p => n0(sumW(p, 'stuns')) },
        { label: t('colHeals'), num: true, sort: p => sumW(p, 'heal'), cell: p => n0(sumW(p, 'heal')) },
        { label: t('cbZT'), num: true, sort: p => sumW(p, 'ztExtensions'), cell: p => n0(sumW(p, 'ztExtensions')) },
        { label: t('cbSupplies'), num: true, sort: p => sumW(p, 'supplies'), cell: p => n0(sumW(p, 'supplies')) },
        { label: t('cbGrabs'), num: true, sort: p => sumW(p, 'grabs'), cell: p => n0(sumW(p, 'grabs')) }
      ], m.players, { sortIdx: 1 })));
    }
  }

  function tabTaken(body, m) {
    if (!m.players.some(p => p.steamId === matchState.taken)) matchState.taken = m.players[0] && m.players[0].steamId;
    const tools = h('div', 'row-tools');
    tools.appendChild(h('span', 'label', t('takenFor')));
    tools.appendChild(chips(m.players.map(p => ({ value: p.steamId, label: p.name, color: colorOf(m, p) })), matchState.taken, v => { matchState.taken = v; route(); }));
    body.appendChild(tools);
    const p = m.players.find(x => x.steamId === matchState.taken);
    if (!p) return;
    const grid = h('div', 'section-grid');
    const rows = [];
    M.takenBySource(p).forEach(r => r.kinds.forEach(k => rows.push(k)));
    const maxT = Math.max(...rows.map(r => (r.health || 0) + (r.armor || 0)), 0);
    grid.appendChild(panel(t('tabTaken'), sortTable([
      { label: t('colSource'), sort: r => r.source, cell: r => r.source },
      { label: t('colKind'), sort: r => I.kind(r.kind), cell: r => I.kind(r.kind) },
      { label: t('colHits'), num: true, sort: r => r.hits || 0, cell: r => n0(r.hits || 0) },
      { label: t('colHealth'), num: true, sort: r => (r.health || 0) + (r.armor || 0), cell: (r, td) => barCell(maxT, n0)(r.health || 0, td) },
      { label: t('colArmor'), num: true, sort: r => r.armor || 0, cell: r => n0(r.armor || 0) }
    ], rows, { sortIdx: 3 })));
    const deaths = h('div');
    if (!p.deathList.length) deaths.appendChild(h('p', 'muted', t('noDeaths')));
    p.deathList.forEach(d => deaths.appendChild(h('div', null, t('killedBy', { k: d.killer || '?', w: d.wave }))));
    grid.appendChild(panel(t('deathsHead'), deaths));
    body.appendChild(grid);
  }

  function tabHeatmap(body, m) {
    if (!m.hasPositions) { body.appendChild(panel(null, h('p', 'muted', t('heatNone')))); return; }
    if (matchState.heat && !m.players.some(p => p.steamId === matchState.heat)) matchState.heat = '';
    const tools = h('div', 'row-tools');
    tools.appendChild(chips([{ value: '', label: t('heatAll') }].concat(m.players.map(p => ({ value: p.steamId, label: p.name, color: colorOf(m, p) }))),
      matchState.heat, v => { matchState.heat = v; route(); }));
    body.appendChild(tools);
    // the frame stays the same when one player is picked, so places line up
    const everyone = M.positions(m, '');
    // the frame takes in the whole map when its shape is known (#26)
    const frame = everyone.hits.concat(everyone.deaths, m.shape ? m.shape.points.concat(m.shape.traders) : []);
    const bins = M.binPositions(frame, m.shape ? 32 : 24);
    const pos = M.positions(m, matchState.heat);
    const L = {
      hits: t('heatHits'), deaths: t('heatDeaths'), few: t('heatFew'), many: t('heatMany'),
      cell: n => t('heatCell', { n }), death: p => t('heatDeath', { p }),
      floor: t('heatFloor'), trader: t('heatTrader')
    };
    body.appendChild(C.framed(t('tabHeatmap'), box => {
      C.heatmap(box, { bins, hits: pos.hits, deaths: pos.deaths, shape: m.shape, labels: L });
      box.appendChild(h('p', 'note', t(m.shape ? 'heatNoteShape' : 'heatNote')));
    }, () => C.simpleTable([t('colPlayer'), t('heatHits'), t('heatDeaths')],
      m.players.filter(p => !matchState.heat || p.steamId === matchState.heat)
        .map(p => [p.name, n0(p.hitPositions.length), n0(p.deathPositions.length)]), 1),
    switchLabels()));
  }

  /* ---------- 2D replay (#38) ---------- */
  function replayFor(m) {
    const key = R.keyOf(m.timeText, m.map);
    let rp = state.replays.get(key);
    if (!rp && state.source === 'sample' && window.CDStatsSample && window.CDStatsSample.replay && m._raw) {
      rp = R.parse(window.CDStatsSample.replay(m._raw));
      state.replays.set(key, rp);
    }
    return rp || null;
  }

  function tabReplay(body, m) {
    const rp = replayFor(m);
    if (!rp || !rp.waves.length) {
      const box = [h('p', m.replayFile ? null : 'muted', m.replayFile ? t('rpLoad', { file: m.replayFile }) : t('rpNone'))];
      if (state.source === 'server') {
        box.push(h('p', 'muted', t('rpServer')));
      } else if (m.replayFile) {
        const input = document.createElement('input');
        input.type = 'file';
        input.accept = '.json,application/json';
        input.multiple = true;
        input.hidden = true;
        input.onchange = () => readFiles(input.files);
        const b = h('button', 'btn primary', t('rpPick'));
        b.type = 'button';
        b.onclick = () => input.click();
        box.push(input, b);
      }
      body.appendChild(panel(null, box));
      return;
    }
    const rs = matchState.rp;
    if (rs.match !== m.id) { rs.match = m.id; rs.wave = null; rs.t = 0; rs.follow = ''; }
    // the last wave first: the one that was lost, or the boss
    if (rs.wave === null || !rp.waves[rs.wave]) rs.wave = rp.waves.length - 1;
    const label = (w, i) => { const tw = m.teamWaves[w.teamWave]; return tw ? waveName(tw) + (tw.result === 'wiped' ? ' · ' + waveResult('wiped') : '') : t('waveLabel', { w: i + 1 }); };
    if (rp.waves.length > 1) {
      const tools = h('div', 'row-tools');
      tools.appendChild(chips(rp.waves.map((w, i) => ({ value: i, label: label(w, i) })), rs.wave, v => { rs.wave = v; rs.t = 0; route(); }));
      body.appendChild(tools);
    }
    // the replay names players in its own order: their colours follow the match's players
    const byId = new Map(m.players.map(p => [p.steamId, p]));
    const colorFor = i => { const rpP = rp.players[i]; const p = rpP && (byId.get(rpP.steamId) || m.players.find(x => x.name === rpP.name)); return p ? colorOf(m, p) : OTHER; };
    const w = rp.waves[rs.wave];
    const tw = m.teamWaves[w.teamWave];
    const wipeLines = () => (tw && tw.wipe && Array.isArray(tw.wipe.events) ? tw.wipe.events : [])
      .filter(e => e.key !== 'PlayerDied').map(e => ({ t: Number(e.t) || 0, text: I.wipe(e.key, e.args) }));
    const box = h('div', 'rp-box');
    body.appendChild(panel(t('tabReplay') + ' · ' + label(w, rs.wave), box));
    R.view(box, {
      h, rp, wave: rs.wave, shape: m.shape, colorOf: colorFor, wipeLines, state: rs,
      labels: {
        play: t('rpPlay'), pause: t('rpPause'), speed: t('rpSpeed'), follow: t('rpFollow'), whole: t('rpWhole'),
        time: t('rpTime'), mapLabel: t('rpMap'), events: t('rpEvents'), colTime: t('rpColTime'), colEvent: t('rpColEvent'),
        death: (p, k) => t('rpDeath', { p, k: k && !/^Source/.test(k) ? ' (' + k + ')' : '' }),
        largeKill: z => t('rpLargeKill', { z }), zedTime: t('rpZedTime'), note: t('rpNote'),
        legend: { players: t('rpLgPlayers'), trash: t('rpLgTrash'), medium: t('rpLgMedium'), large: t('rpLgLarge'),
          boss: t('rpLgBoss'), robot: t('rpLgRobot'), death: t('rpLgDeath'), trader: t('heatTrader') }
      }
    });
  }

  /* ---------- players ---------- */
  /* Ghost (#75): this match against another one, wave by wave */
  const signed = v => (v === null ? t('noValue') : h('span', v < -0.05 ? 'res-win' : v > 0.05 ? 'res-loss' : null, (v < 0 ? '−' : '+') + n1(Math.abs(v)) + 's'));
  function tabGhost(body, m) {
    const G = M.ghostsFor(state.matches, m);
    const all = G.same.concat(G.near);
    if (!all.length) { body.appendChild(panel(t('ghostHead'), h('p', 'muted', t('ghostNone')))); return; }
    const g = all.find(x => x.id === matchState.ghost) || all[0];
    const same = G.same.includes(g);
    const pick = h('select', 'group-pick');
    pick.setAttribute('aria-label', t('ghostPick'));
    const group = (label, list) => {
      if (!list.length) return;
      const og = h('optgroup');
      og.label = label;
      list.forEach(x => {
        const o = h('option', null, when(x.time) + ' · ' + resultText(x) + ' · ' + dur(x.duration) + ' · ' + x.players.map(p => p.name).join(', '));
        o.value = x.id;
        if (x === g) o.selected = true;
        og.appendChild(o);
      });
      pick.appendChild(og);
    };
    group(t('ghostSame'), G.same);
    group(t('ghostNear'), G.near);
    pick.onchange = () => { matchState.ghost = pick.value; route(); };
    const rows = M.ghostRows(m, g);
    const last = rows.filter(r => r.total !== null).pop();
    const kids = [el('div', 'filters', [h('span', 'muted', t('ghostPick')), pick]), h('p', 'hint', t(same ? 'ghostNote' : 'ghostNearNote'))];
    if (last) kids.push(el('div', 'tiles', [tile(t('ghostTotal', { w: waveName(last.wave) }), (last.total < 0 ? '−' : '+') + n1(Math.abs(last.total)) + 's'),
      tile(t('colLarge'), n0(last.large) + ' / ' + n0(last.ghostLarge))]));
    kids.push(sortTable([
      { label: t('colWave'), sort: r => r.wave.index, cell: r => waveName(r.wave) },
      { label: t('colResult'), sort: r => r.wave.result, cell: r => waveResult(r.wave.result) },
      { label: t('colDuration'), num: true, sort: r => r.time, cell: r => dur(r.time) },
      { label: t('ghostTime'), num: true, sort: r => r.ghostTime, cell: r => (r.ghostTime === null ? t('noValue') : dur(r.ghostTime)) },
      { label: t('ghostDiff'), num: true, sort: r => r.diff, cell: r => signed(r.diff) },
      { label: t('ghostSum'), num: true, sort: r => r.total, cell: r => signed(r.total) },
      { label: t('ghostLarge'), num: true, sort: r => r.large, cell: r => (r.large === null ? t('noValue') : n0(r.large) + ' / ' + n0(r.ghostLarge)) }
    ], rows, { sortIdx: 0, asc: true }));
    body.appendChild(panel(t('ghostHead'), kids));
  }

  /* Map mastery (#75): the hardest Tier cleared on each map, and what to try next */
  const masteryState = { who: 'all' };
  function viewMastery(main) {
    if (boardsMissing(main)) return;
    const B = boards();
    const R1 = M.mastery(B ? B.runs : [], state.matches, masteryState.who);
    const tools = el('div', 'filters', [chips(['all', 'solo', 'team'].map(v => ({ value: v, label: t('ms_' + v) })), masteryState.who, v => { masteryState.who = v; route(); })]);
    const kids = [tools, h('p', 'hint', t('msNote'))];
    if (!R1.rows.length) kids.push(h('p', 'muted', t('msEmpty')));
    else {
      kids.push(h('p', null, t('msCount', { n: R1.ranked, m: R1.rows.length })));
      kids.push(sortTable([
        { label: t('colMap'), sort: r => M.mapName(r.map), cell: r => M.mapName(r.map) },
        { label: t('msRank'), sort: r => M.TIERS.indexOf(r.rank), num: true, cell: r => (r.rank ? tierTag(r.rank) : r.unknown ? t('msUnknown') : t('noValue')) }
      ].concat(M.TIERS.map(v => ({ label: 'Tier ' + v, num: true, sort: r => r.cells[v], cell: r => (r.cells[v] ? '✓ ' + n0(r.cells[v]) : t('noValue')) })), [
        { label: t('msNoTier'), num: true, sort: r => r.unknown, cell: r => (r.unknown ? n0(r.unknown) : t('noValue')) }
      ]), R1.rows));
    }
    main.appendChild(panel(t('navMastery'), kids));
    if (R1.next.length) {
      const ul = h('ul');
      R1.next.forEach(r => ul.appendChild(h('li', null, t(r.rank ? 'msNextTier' : 'msNextFirst', { map: M.mapName(r.map), tier: r.next }))));
      main.appendChild(panel(t('msNext'), ul));
    }
  }

  function viewPlayers(main) {
    if (!state.matches.length) { viewMatches(main); return; }
    const players = M.aggregatePlayers(state.matches);
    main.appendChild(sortTable([
      { label: t('colPlayer'), sort: a => a.name, cell: a => link(a.name, '#/player/' + encodeURIComponent(a.steamId), 'name') },
      { label: t('matches'), num: true, sort: a => a.matches, cell: a => n0(a.matches) },
      { label: t('wins'), num: true, sort: a => a.wins, cell: a => n0(a.wins) },
      { label: t('winRate'), num: true, sort: a => a.wins / a.matches, cell: a => pct(a.wins / a.matches) },
      { label: t('mainPerk'), sort: a => I.perk(a.mainPerk), cell: a => I.perk(a.mainPerk) },
      { label: t('killsPerMatch'), num: true, sort: a => a.kills / a.matches, cell: a => n0(a.kills / a.matches) },
      { label: t('damagePerMatch'), num: true, sort: a => a.damageDealt / a.matches, cell: a => n0(a.damageDealt / a.matches) },
      { label: t('deathsPerMatch'), num: true, sort: a => a.deaths / a.matches, cell: a => n2(a.deaths / a.matches) },
      { label: t('avgContribution'), num: true, sort: a => a.avgTotal, cell: a => n2(a.avgTotal) },
      { label: t('lastPlayed'), sort: a => (a.lastPlayed ? a.lastPlayed.getTime() : 0), cell: a => when(a.lastPlayed) }
    ], players, { sortIdx: 1, href: a => '#/player/' + encodeURIComponent(a.steamId) }));
  }

  function viewPlayer(main, steamId) {
    const a = M.aggregatePlayers(state.matches).find(x => x.steamId === steamId);
    if (!a) { location.hash = '#/players'; return; }
    const head = h('div', 'profile-head');
    head.appendChild(link('← ' + t('back'), '#/players', 'btn'));
    head.appendChild(h('h2', null, a.name));
    head.appendChild(h('span', 'muted', I.perk(a.mainPerk)));
    main.appendChild(panel(null, head));
    main.appendChild(el('div', 'tiles', [
      tile(t('matches'), n0(a.matches)),
      tile(t('winRate'), pct(a.wins / a.matches)),
      tile(t('killsPerMatch'), n0(a.kills / a.matches)),
      tile(t('damagePerMatch'), n0(a.damageDealt / a.matches)),
      tile(t('deathsPerMatch'), n2(a.deaths / a.matches)),
      tile(t('colAcc'), pct(a.accuracy)),
      tile(t('avgContribution'), n2(a.avgTotal))
    ]));
    main.appendChild(coachPanel(a));
    const again = K.scenes(a.entries, 3);
    if (again.length) {
      main.appendChild(panel(t('coachScenes'), again.map(x => el('div', 'scene', [
        el('p', null, [link(when(x.match.time) + ' · ' + M.mapName(x.match.map) + ' · ' + waveName(x.wave), '#/match/' + encodeURIComponent(x.match.id) + '/waves')]),
        ...sceneBody(x.scene).slice(0, 2)
      ])).concat([h('p', 'muted', t('scWhere'))])));
    }

    const grid = h('div', 'section-grid');
    const axes = [['clear', 'axClear'], ['large', 'axLarge'], ['support', 'axSupport'], ['survival', 'axSurvival']];
    grid.appendChild(C.framed(t('axesHead'), box => C.barGroups(box, {
      groups: axes.map(([k, key]) => ({ label: t(key), bars: [{ name: a.name, color: COLORS[0], value: a.avgAxes[k] }] })),
      ref: 1, refLabel: t('perkStandard'), fmt: v => n2(v)
    }), () => C.simpleTable([t('colContribution'), t('avgContribution')], axes.map(([k, key]) => [t(key), n2(a.avgAxes[k])]), 1), switchLabels()));

    const chrono = a.entries.slice().reverse().filter(e => e.p.total !== null);
    grid.appendChild(C.framed(t('trendHead'), box => {
      if (chrono.length < 2) { box.appendChild(h('p', 'muted', chrono.length ? n2(chrono[0].p.total) : t('noValue'))); return; }
      C.lineChart(box, {
        series: [{ name: a.name, color: COLORS[0], values: chrono.map(e => e.p.total) }],
        step: 1, refY: 1, markers: true, yFmt: n2,
        yMax: Math.max(2, Math.ceil(Math.max(...chrono.map(e => e.p.total)) * 2) / 2),
        xLabel: t('matches'), xTick: v => v + 1,
        xHead: i => when(chrono[i].match.time) + ' · ' + M.mapName(chrono[i].match.map),
        onPick: i => { location.hash = '#/match/' + encodeURIComponent(chrono[i].match.id); }
      });
    }, () => C.simpleTable([t('colDate'), t('colMap'), t('colContribution')], chrono.map(e => [when(e.match.time), M.mapName(e.match.map), n2(e.p.total)]), 2), switchLabels()));
    main.appendChild(grid);

    const side = h('div', 'section-grid');
    const bnames = Object.keys(a.badgeCounts).sort((x, y) => a.badgeCounts[y] - a.badgeCounts[x]);
    side.appendChild(panel(t('badgesEarned'), bnames.length ? badges(bnames, a.badgeCounts) : h('p', 'muted', t('noBadges'))));
    const perks = Object.keys(a.perkCounts).sort((x, y) => a.perkCounts[y] - a.perkCounts[x]);
    side.appendChild(panel(t('perksPlayed'), C.simpleTable([t('colPerk'), t('matches')], perks.map(p => [I.perk(p), n0(a.perkCounts[p])]), 1)));
    main.appendChild(side);

    main.appendChild(panel(t('recentMatches'), sortTable([
      { label: t('colDate'), sort: e => (e.match.time ? e.match.time.getTime() : 0), cell: e => when(e.match.time) },
      { label: t('colMap'), sort: e => M.mapName(e.match.map), cell: e => M.mapName(e.match.map) },
      { label: t('colCycle'), sort: e => e.match.cycle, cell: e => e.match.cycle },
      { label: t('colPerk'), sort: e => I.perk(e.p.perk), cell: e => I.perk(e.p.perk) },
      { label: t('colResult'), sort: e => (e.match.victory ? 1000 : e.match.waveReached), cell: e => h('span', e.match.victory ? 'res-win' : 'res-loss', resultText(e.match)) },
      { label: t('colKills'), num: true, sort: e => e.p.kills, cell: e => n0(e.p.kills) },
      { label: t('colDealt'), num: true, sort: e => e.p.damageDealt, cell: e => n0(e.p.damageDealt) },
      { label: t('colDeaths'), num: true, sort: e => e.p.deaths, cell: e => n0(e.p.deaths) },
      { label: t('colContribution'), num: true, sort: e => e.p.total, cell: e => n2(e.p.total) },
      { label: t('colBadges'), cell: e => badges(e.p.badges) }
    ], a.entries, { sortIdx: 0, asc: false, href: e => '#/match/' + encodeURIComponent(e.match.id) })));
  }

  /* ---------- helpers ---------- */
  function copyText(s) {
    if (navigator.clipboard && window.isSecureContext) return navigator.clipboard.writeText(s);
    const ta = h('textarea');
    ta.value = s;
    document.body.appendChild(ta);
    ta.select();
    try { document.execCommand('copy'); } catch (e) { /* nothing more to try */ }
    ta.remove();
    return Promise.resolve();
  }

  /* ---------- boards: leaderboard, Weekly CD, measured cycles ---------- */
  /* From the server (its records go further back than the stored matches), or else
     made from the loaded matches (no challenge score, no Weekly) */
  function boards() {
    if (state.boards) return state.boards;
    if (state.source === 'server') return null;
    if (state.source === 'sample' && window.CDStatsSample && window.CDStatsSample.boards) {
      return (state.boards = M.normalizeBoards(window.CDStatsSample.boards(state.matches.map(m => m._raw))));
    }
    return state.matches.length ? M.boardsFromMatches(state.matches) : null;
  }

  function tierTag(tier) {
    if (!tier) return t('noValue');
    const s = h('span', 'tier', tier);
    s.dataset.t = tier;
    return s;
  }
  const hpfText = r => (r.hpf === null || r.hpf === undefined ? '' : 'HPF' + r.hpf);
  /* the MM, with a mark when the large zeds had less health than usual */
  function mmCell(mm, r) {
    if (!hpfText(r)) return mm;
    const s = h('span', null, mm + ' ' + hpfText(r));
    s.title = t('hpfNote', { n: r.hpf });
    return s;
  }
  const settingsText = r => (r.board ? '[' + M.boardLabel(r.board) + '] ' : '') + [r.cycle, I.diff(r.diff), I.length(r.len), 'MM ' + r.mm, 'WSF ' + r.wsf, hpfText(r)].filter(Boolean).join(' · ');

  function boardsMissing(main) {
    if (state.source === 'server') {
      if (state.boards) return false;
      main.appendChild(panel(null, h('p', 'muted', state.boardsStatus || t('boardsLoading'))));
      return true;
    }
    if (!state.matches.length) { viewMatches(main); return true; }
    return false;
  }

  /* "wave retried, settings changed in the match" */
  function whyOff(r) {
    const why = String(r.off || '').split(',').filter(Boolean);
    if (!why.length) { if (r.retries < 0) return t('noValue'); why.push(r.retries > 0 ? 'retry' : 'mode'); }   // records of the first ranking rule have no reasons
    return why.map(x => t('off_' + x)).join(', ');
  }

  const lbState = { group: '' };
  function viewLeaderboard(main) {
    if (boardsMissing(main)) return;
    const B = boards();
    if (!B || !B.runs.length) { main.appendChild(panel(null, h('p', 'muted', t('lbEmpty')))); return; }
    const retried = B.runs.filter(r => r.retries > 0).length;

    // hardest clears
    const hard = M.hardest(B.runs).slice(0, 50);
    if (B.source === 'matches' && !hard.length) {
      main.appendChild(panel(t('lbHardest'), h('p', 'muted', t('lbNoScore'))));
    } else {
      main.appendChild(panel(t('lbHardest'), [h('p', 'hint', t('lbHardestNote')), sortTable([
        { label: '#', num: true, sort: r => hard.indexOf(r), cell: r => n0(hard.indexOf(r) + 1) },
        { label: t('colScore'), num: true, sort: r => r.score, cell: r => n0(r.score) },
        { label: t('colTier'), sort: r => r.tier, cell: r => tierTag(r.tier) },
        { label: t('colCycle'), sort: r => r.cycle, cell: r => r.cycle },
        { label: t('colDiff'), sort: r => r.diff, cell: r => I.diff(r.diff) },
        { label: t('colLength'), sort: r => r.len, cell: r => I.length(r.len) },
        { label: t('colMM'), num: true, sort: r => r.mm, cell: r => mmCell(n0(r.mm), r) },
        { label: t('colWSF'), num: true, sort: r => r.wsf, cell: r => n0(r.wsf) },
        { label: t('colPlayers'), num: true, sort: r => r.players, cell: r => n0(r.players) },
        { label: t('colTeam'), sort: r => r.team, cell: r => r.team || t('noValue') },
        { label: t('colWaveTime'), num: true, sort: r => r.waveTime || 1e9, cell: r => dur(r.waveTime) },
        { label: t('colDate'), sort: r => (r.when ? r.when.getTime() : 0), cell: r => (r.when ? when(r.when) : r.whenText) }
      ], hard, { sortIdx: 0, asc: true, empty: t('lbEmpty') })]));
    }

    // fastest clears with the same settings
    const groups = M.fastestGroups(B.runs);
    if (groups.length) {
      if (!groups.some(g => g.key === lbState.group)) lbState.group = groups[0].key;
      const g = groups.find(x => x.key === lbState.group);
      const pick = h('select', 'group-pick');
      pick.setAttribute('aria-label', t('lbFastestPick'));
      groups.forEach(x => {
        const o = h('option', null, settingsText(x) + '  (' + x.runs.length + ')');
        o.value = x.key;
        if (x.key === g.key) o.selected = true;
        pick.appendChild(o);
      });
      pick.onchange = () => { lbState.group = pick.value; route(); };
      const tools = el('div', 'filters', [h('span', 'muted', t('lbFastestPick')), pick]);
      main.appendChild(panel(t('lbFastest'), [tools, sortTable([
        { label: '#', num: true, sort: r => g.runs.indexOf(r), cell: r => n0(g.runs.indexOf(r) + 1) },
        { label: t('colWaveTime'), num: true, sort: r => r.waveTime, cell: r => dur(r.waveTime) },
        { label: t('colTeam'), sort: r => r.team, cell: r => r.team || t('noValue') },
        { label: t('colMM'), num: true, sort: r => r.mm, cell: r => mmCell(n0(r.mm), r) },
        { label: t('colPlayers'), num: true, sort: r => r.players, cell: r => n0(r.players) },
        { label: t('colDeaths'), num: true, sort: r => r.deaths, cell: r => (r.deaths < 0 ? t('noValue') : n0(r.deaths)) },
        { label: t('colMap'), sort: r => M.mapName(r.map), cell: r => M.mapName(r.map) },
        { label: t('colDate'), sort: r => (r.when ? r.when.getTime() : 0), cell: r => (r.when ? when(r.when) : r.whenText) }
      ], g.runs, { sortIdx: 0, asc: true })]));
    }
    if (retried) main.appendChild(h('p', 'note', t('lbRetried', { n: retried })));

    // the clears that are kept but not ranked, and why
    const off = M.offRanking(B.runs);
    if (off.length) {
      main.appendChild(panel(t('lbOff'), [h('p', 'hint', t('lbOffNote')), sortTable([
        { label: t('colDate'), sort: r => (r.when ? r.when.getTime() : 0), cell: r => (r.when ? when(r.when) : r.whenText) },
        { label: t('colMap'), sort: r => M.mapName(r.map), cell: r => M.mapName(r.map) },
        { label: t('colCycle'), sort: r => settingsText(r), cell: r => settingsText(r) },
        { label: t('colPlayers'), num: true, sort: r => r.players, cell: r => n0(r.players) },
        { label: t('colTeam'), sort: r => r.team, cell: r => r.team || t('noValue') },
        { label: t('colWaveTime'), num: true, sort: r => r.waveTime || 1e9, cell: r => dur(r.waveTime) },
        { label: t('colWhy'), sort: r => whyOff(r), cell: r => whyOff(r) }
      ], off, { sortIdx: 0, asc: false })]));
    }
  }

  function viewWeekly(main) {
    if (boardsMissing(main)) return;
    const B = boards();
    if (!B || B.source === 'matches') { main.appendChild(panel(t('navWeekly'), h('p', 'muted', t('wkServerOnly')))); return; }
    const weeks = M.weeklyRuns(B.runs);
    const cur = weeks.find(w => w.week === B.week);
    const head = [];
    if (B.weekly) {
      head.push(h('p', 'wk-dates', t('wkDates', { from: B.weekFrom, to: B.weekTo })));
      head.push(el('div', 'tiles', [
        tile(t('colCycle'), B.weekly.cycle, true), tile(t('colMM'), String(B.weekly.mm)),
        tile(t('colWSF'), String(B.weekly.wsf)), tile(t('colLength'), I.length(B.weekly.len), true)
      ]));
      head.push(h('p', 'hint', t('wkHowTo')));
    } else {
      head.push(h('p', 'muted', t('wkNoPreset')));
    }
    main.appendChild(panel(t('wkThisWeek'), head));
    const list = cur ? cur.runs : [];
    main.appendChild(panel(t('wkRanking'), sortTable([
      { label: '#', num: true, sort: r => list.indexOf(r), cell: r => n0(list.indexOf(r) + 1) },
      { label: t('colWaveTime'), num: true, sort: r => r.waveTime, cell: r => dur(r.waveTime) },
      { label: t('colDiff'), sort: r => r.diff, cell: r => I.diff(r.diff) },
      { label: t('colMM'), num: true, sort: r => r.mm, cell: r => mmCell(n0(r.mm), r) },
      { label: t('colPlayers'), num: true, sort: r => r.players, cell: r => n0(r.players) },
      { label: t('colTeam'), sort: r => r.team, cell: r => r.team || t('noValue') },
      { label: t('colMap'), sort: r => M.mapName(r.map), cell: r => M.mapName(r.map) },
      { label: t('colDate'), sort: r => (r.when ? r.when.getTime() : 0), cell: r => (r.when ? when(r.when) : r.whenText) }
    ], list, { sortIdx: 0, asc: true, empty: t('wkNone') })));
    const past = weeks.filter(w => w.week !== B.week);
    if (past.length) {
      main.appendChild(panel(t('wkPast'), sortTable([
        { label: t('colWeek'), sort: w => w.week, cell: w => { const d = M.weekDates(w.week); return d.from + ' – ' + d.to; } },
        { label: t('colCycle'), sort: w => w.runs[0].cycle, cell: w => w.runs[0].cycle + ' · MM ' + w.runs[0].mm + ' · WSF ' + w.runs[0].wsf },
        { label: t('colRuns'), num: true, sort: w => w.runs.length, cell: w => n0(w.runs.length) },
        { label: t('colBest'), num: true, sort: w => w.runs[0].waveTime, cell: w => dur(w.runs[0].waveTime) },
        { label: t('colTeam'), sort: w => w.runs[0].team, cell: w => w.runs[0].team || t('noValue') }
      ], past, { sortIdx: 0, asc: false })));
    }
  }

  function viewCycles(main) {
    if (boardsMissing(main)) return;
    const B = boards();
    if (!B || !B.cycles.length) { main.appendChild(panel(null, h('p', 'muted', t('cyEmpty')))); return; }
    main.appendChild(panel(t('cyTitle'), [h('p', 'hint', t(B.source === 'matches' ? 'cyNoteFiles' : 'cyNote')), sortTable([
      { label: t('colCycle'), sort: c => c.cycle, cell: c => c.cycle },
      { label: t('colLength'), sort: c => c.len, cell: c => I.length(c.len) },
      { label: t('matches'), num: true, sort: c => c.matches, cell: c => n0(c.matches) },
      { label: t('wins'), num: true, sort: c => c.wins, cell: c => n0(c.wins) },
      { label: t('winRate'), num: true, sort: c => (c.winRate === null ? -1 : c.winRate), cell: c => pct(c.winRate) },
      { label: t('colDeathsPP'), num: true, sort: c => (c.deathsPerPlayer === null ? -1 : c.deathsPerPlayer), cell: c => n2(c.deathsPerPlayer) },
      { label: t('colRating'), num: true, sort: c => (c.rating === null ? -1 : c.rating), cell: c => (c.rating === null ? t('noValue') : n1(c.rating) + ' / 5') },
      { label: t('colWeakWave'), sort: c => (c.weakWave ? c.weakWave.wipes : 0), cell: c => (c.weakWave ? t('weakWave', { w: c.weakWave.wave, n: c.weakWave.wipes }) : t('noValue')) }
    ], B.cycles, { sortIdx: 2, asc: false })]));
    main.appendChild(h('p', 'note', t('cyPractice')));
  }

  /* ---------- routing ---------- */
  function route() {
    C.hideTip();
    const parts = (location.hash || '#/matches').slice(2).split('/').map(decodeURIComponent);
    const view = parts[0] || 'matches';
    document.title = t('title');
    app.innerHTML = '';
    app.appendChild(topbar(view === 'player' ? 'players' : view === 'match' ? 'matches' : view));
    const main = h('main', 'stats');
    const b = banner();
    if (b) main.appendChild(b);
    app.appendChild(main);
    if (view === 'match') viewMatch(main, parts[1], parts[2]);
    else if (view === 'players') viewPlayers(main);
    else if (view === 'player') viewPlayer(main, parts[1]);
    else if (view === 'leaderboard') viewLeaderboard(main);
    else if (view === 'weekly') viewWeekly(main);
    else if (view === 'cycles') viewCycles(main);
    else if (view === 'mastery') viewMastery(main);
    else viewMatches(main);
    app.appendChild(h('footer', 'page-foot', t(document.body.dataset.api ? 'footerServer' : 'footer')));
  }

  /* The list of all matches first, then the details of the newest ones, a few at a time: the game
     server stands still while it answers */
  async function loadServer(base) {
    const get = path => fetch(base + path, { credentials: 'same-origin' }).then(r => (r.ok ? r.json() : Promise.reject(r.status)));
    const each = (list, make) => {
      const ms = [];
      list.forEach(x => { try { ms.push(make(x)); } catch (e) { /* skip a broken match */ } });
      M.addMatches(state.matches, ms);
    };
    const typing = () => document.activeElement && document.activeElement.tagName === 'INPUT';
    const LINES = 200, DETAILS = 5;
    let details = 0;
    state.loading = true;
    try {
      for (let from = 0; ; from += LINES) {
        const page = await get('summary/' + from + '/' + LINES);
        details = page.details || 0;
        each(page.rows || [], M.fromSummary);
        if (from === 0) route();
        if ((page.rows || []).length < LINES) break;
      }
      for (let from = 0; from < details; from += DETAILS) {
        const list = await get('matches/' + from + '/' + DETAILS);
        if (!list.length) break;
        each(list, M.normalize);
        if (/^#\/match\//.test(location.hash) && !typing()) route();
      }
    } catch (e) { state.status = t('loadBad', { n: 1 }); }
    state.loading = false;
    if (!typing()) route();
  }

  function start() {
    I.setLang(I.pickLang(), false);
    // the frame (or another CD Evolved page) changed the language: draw again
    const follow = (l) => { if (l && l !== I.lang) { I.setLang(l, false); route(); } };
    window.addEventListener('message', ev => { const d = ev.data; if (d && d.cde === true && typeof d.lang === 'string') follow(d.lang); });
    window.addEventListener('storage', ev => { if (ev.key === 'cde.lang') follow(ev.newValue); });
    window.addEventListener('hashchange', () => { route(); window.scrollTo(0, 0); });
    const api = document.body.dataset.api;
    if (api) {
      state.source = 'server';
      loadServer(api.replace(/matches$/, ''));
      // the leaderboard, Weekly and cycles live next to the matches (CD_StatsWeb: api/boards)
      fetch(api.replace(/matches$/, 'boards'), { credentials: 'same-origin' }).then(r => (r.ok ? r.json() : Promise.reject(r.status)))
        .then(raw => { state.boards = M.normalizeBoards(raw); route(); })
        .catch(() => { state.boardsStatus = t('boardsFailed'); route(); });
      return;
    }
    let restored = false;
    try {
      if (sessionStorage.getItem('cdstats.source') === 'sample') { loadSample(); return; }
      const saved = JSON.parse(sessionStorage.getItem('cdstats.files') || '[]');
      const savedReplays = JSON.parse(sessionStorage.getItem('cdstats.replays') || '[]');
      savedReplays.forEach(raw => { if (R.isReplay(raw)) { const rp = R.parse(raw); state.replays.set(rp.key, rp); } });
      rememberedReplays = savedReplays;
      if (saved.length) {
        rememberedRaw = saved;
        M.addMatches(state.matches, saved.map(raw => M.normalize(raw)));
        state.source = 'files';
        restored = true;
      }
    } catch (e) { /* nothing saved */ }
    if (!restored && !location.hash) location.hash = '#/matches';
    route();
  }

  start();
})();
