/* WebAdmin v2 of CD Evolved (docs/WEBADMIN-V2-SPEC.md).
 *
 * A single-page app served by CD_AdminV2 at <WebAdmin>/cde/v2/.  Data comes from
 * its JSON API (api/<name>); every change goes through the server's own code
 * (the chat commands), as on the v1 pages.  The texts are the [CD_AdminV2] keys of
 * the localization files, sent by api/boot in the admin's language (HTML).
 * Screens that v2 does not have yet open the v1 page.
 */
(function () {
  'use strict';

  var BASE = location.pathname.replace(/[^\/]*$/, '');
  var API = BASE + 'api/';
  var B = null;           // api/boot: language, texts, links
  var S = null;           // the latest api/status
  var cur = null;         // the screen shown: {key, page}
  var pollTimer = null;
  var offline = false;

  /* ---------------------------------------------------------------- helpers */

  function $(s, r) { return (r || document).querySelector(s); }
  function $$(s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); }
  function esc(s) {
    return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }
  /* a text of the page as HTML; %1, %2... become the (escaped) values */
  function t(k) {
    var s = (B && B.t && B.t[k] != null) ? B.t[k] : esc(k);
    for (var i = 1; i < arguments.length; i++) { s = s.split('%' + i).join(esc(arguments[i])); }
    return s;
  }
  var decEl = document.createElement('textarea');
  function dec(h) { decEl.innerHTML = h; return decEl.value; }
  function tx() { return dec(t.apply(null, arguments)); }
  function same(a, b) { return String(a).toLowerCase() === String(b).toLowerCase(); }
  function h(tag, attrs, html) {
    var e = document.createElement(tag);
    if (attrs) { Object.keys(attrs).forEach(function (k) { e.setAttribute(k, attrs[k]); }); }
    if (html != null) { e.innerHTML = html; }
    return e;
  }
  function clock(sec) { sec = Math.max(0, sec | 0); return Math.floor(sec / 60) + ':' + ('0' + sec % 60).slice(-2); }

  /* ---------------------------------------------------------------- API */

  function LoginError() { this.login = true; }
  function TooLong(n) { this.tooLong = n; }

  function parse(r) {
    if (!r.ok) { throw new Error('HTTP ' + r.status); }
    if ((r.headers.get('content-type') || '').indexOf('json') < 0) { throw new LoginError(); }
    return r.json();
  }
  function get(name) {
    return fetch(API + name, { credentials: 'same-origin', cache: 'no-store' }).then(parse);
  }
  /* KF2 reads at most 4096 bytes of a form.  tilde: characters outside ASCII as ~XXXX
     (CD_AdminV2.Dec); else as &#N; (xVoteWebApp.Arg, used by the v1 code it calls) */
  function post(name, data, tilde) {
    var enc = tilde
      ? function (s) { return s.replace(/[~]|[^\x00-\x7f]/g, function (c) { return '~' + ('000' + c.charCodeAt(0).toString(16).toUpperCase()).slice(-4); }); }
      : function (s) { return s.replace(/[^\x00-\x7f]/g, function (c) { return '&#' + c.charCodeAt(0) + ';'; }); };
    var body = Object.keys(data).map(function (k) { return encodeURIComponent(k) + '=' + encodeURIComponent(enc(String(data[k]))); }).join('&');
    if (body.length > 4000) { return Promise.reject(new TooLong(body.length)); }
    return fetch(API + name, {
      method: 'POST', credentials: 'same-origin', cache: 'no-store',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'X-CDE': '1' }, body: body
    }).then(parse);
  }
  function fail(e) {
    if (e && e.login) { showLogin(); return; }
    if (e && e.tooLong) { toast(t('TooLong', e.tooLong + ' B'), true); return; }
    toast(t('Failed'), true);
  }
  function notes(res) {
    (res && res.notes || []).forEach(function (n) { toast(n.html, n.warn); });
    return res;
  }

  /* ---------------------------------------------------------------- toasts, dialog */

  function toast(html, warn) {
    var el = h('div', { 'class': 'toast' + (warn ? ' warn' : '') }, '<div>' + html + '</div>');
    if (warn) {
      var x = h('button', { 'class': 'x', type: 'button', 'aria-label': tx('Close') }, '&times;');
      x.onclick = function () { el.remove(); };
      el.appendChild(x);
    } else {
      setTimeout(function () { el.remove(); }, 4000);
    }
    $('#toasts').appendChild(el);
  }

  function ask(html, okHtml, danger) {
    return new Promise(function (done) {
      var bg = h('div', { 'class': 'dlg-bg' });
      var d = h('div', { 'class': 'dlg', role: 'dialog', 'aria-modal': 'true' },
        '<p>' + html + '</p><div class="row"><button class="btn" type="button" data-a="0">' + t('Cancel') +
        '</button><button class="btn ' + (danger ? 'danger' : 'pri') + '" type="button" data-a="1">' + okHtml + '</button></div>');
      bg.appendChild(d);
      function close(v) { bg.remove(); document.removeEventListener('keydown', key); done(v); }
      function key(e) { if (e.key === 'Escape') { close(false); } }
      bg.onclick = function (e) { var b = e.target.closest('[data-a]'); if (b) { close(b.getAttribute('data-a') === '1'); } else if (e.target === bg) { close(false); } };
      document.addEventListener('keydown', key);
      document.body.appendChild(bg);
      $('[data-a="1"]', d).focus();
    });
  }

  /* ---------------------------------------------------------------- side menu */

  var ICO = {
    dashboard: '<rect x="2" y="2" width="5" height="5" rx="1"/><rect x="9" y="2" width="5" height="5" rx="1"/><rect x="2" y="9" width="5" height="5" rx="1"/><rect x="9" y="9" width="5" height="5" rx="1"/>',
    settings: '<path d="M2 4h8M12 4h2M2 12h3M7 12h7M10 2v4M5 10v4"/>',
    cycles: '<path d="M3 13V8M7 13V3M11 13V6M14 13H2"/>',
    profiles: '<path d="M3 3h10v3H3zM3 10h10v3H3z"/>',
    templates: '<rect x="2" y="2" width="5" height="5" rx="1"/><rect x="9" y="2" width="5" height="5" rx="1"/><rect x="2" y="9" width="5" height="5" rx="1"/><path d="M11.5 9v5M9 11.5h5"/>',
    schedule: '<circle cx="8" cy="8" r="6"/><path d="M8 4v4l3 2"/>',
    mapvote: '<path d="M2 4l4-2 4 2 4-2v10l-4 2-4-2-4 2z"/>',
    players: '<circle cx="8" cy="5" r="3"/><path d="M2 14c1-3 3.5-4 6-4s5 1 6 4"/>',
    chat: '<path d="M2 3h12v8H6l-3 3v-3H2z"/>',
    records: '<path d="M3 2h10v12H3zM6 5h4M6 8h4M6 11h2"/>',
    ranking: '<path d="M5 14V8M8 14V4M11 14V10"/>',
    features: '<rect x="1.5" y="5" width="13" height="6" rx="3"/><circle cx="11" cy="8" r="1.5"/>',
    welcome: '<rect x="2" y="3" width="12" height="10" rx="1"/><path d="M2 6h12"/>',
    services: '<path d="M8 2a6 6 0 100 12A6 6 0 008 2zM2 8h12M8 2c2 2 2 10 0 12M8 2c-2 2-2 10 0 12"/>',
    health: '<path d="M1 8h3l2-4 3 8 2-4h4"/>'
  };
  var NAV = [
    { items: [['dashboard', 'NavDashboard']] },
    { g: 'NavGroupMatch', items: [['settings', 'NavSettings'], ['cycles', 'NavCycles'], ['profiles', 'NavProfiles'], ['templates', 'NavTemplates'], ['schedule', 'NavSchedule'], ['mapvote', 'NavMapVote', 'mapvote']] },
    { g: 'NavGroupPlayers', items: [['players', 'NavPlayers', 'chat'], ['chat', 'NavChat', 'chat']] },
    { g: 'NavGroupRecords', items: [['records', 'NavRecords', 'records'], ['ranking', 'NavRanking', 'ranking']] },
    { g: 'NavGroupServer', items: [['features', 'NavFeatures'], ['welcome', 'NavWelcome'], ['services', 'NavServices', 'chat'], ['health', 'NavHealth']] }
  ];

  function renderNav() {
    var nav = $('#nav'), html = '<div class="brand"><div class="tag">CD EVOLVED</div><div class="srv" id="navSrv">' + esc(B.server || 'CD Evolved') +
      '</div><div class="st"><span class="dot" id="navDot"></span><span id="navSt">' + (B.running ? '' : t('SideEnded')) + '</span></div></div>';
    NAV.forEach(function (grp) {
      html += '<div class="grp">' + (grp.g ? '<div class="grp-h">' + t(grp.g) + '</div>' : '');
      grp.items.forEach(function (it) {
        var v1 = it[2] ? B.v1[it[2]] : null;
        html += '<a class="it" data-k="' + it[0] + '" href="' + (v1 ? esc(v1) : '#/' + it[0]) + '"' + (v1 ? ' title="' + esc(tx('NavV1Tip')) + '"' : '') + '>' +
          '<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" aria-hidden="true">' + ICO[it[0]] + '</svg>' +
          t(it[1]) + (v1 ? '<span class="v1">v1</span>' : '') + '</a>';
      });
      html += '</div>';
    });
    html += '<div class="foot"><label>' + t('NavLanguage') + '<select class="in" id="navLang"><option value="auto">' + B.auto + '</option>';
    B.langs.forEach(function (l) { html += '<option value="' + esc(l[0]) + '"' + (l[0] === B.chosen ? ' selected' : '') + '>' + l[1] + '</option>'; });
    html += '</select></label><a href="' + esc(B.v1.kf2) + '">' + t('NavKF2') + '</a></div>';
    nav.innerHTML = html;
    $('#navLang').onchange = function () {
      fetch(B.path + '/cde/lang?l=' + encodeURIComponent(this.value), { credentials: 'same-origin' }).then(function () { location.reload(); });
    };
  }

  function markNav(key) {
    $$('#nav a.it').forEach(function (a) { a.classList.toggle('on', a.getAttribute('data-k') === key); });
  }

  function navStatus() {
    var st = $('#navSt'), dot = $('#navDot');
    if (!st || !S) { return; }
    $('#navSrv').textContent = S.server || B.server || 'CD Evolved';
    dot.className = 'dot' + (S.running ? (S.state === 'wave' ? ' on' : ' warn') : '');
    if (!S.running) { st.innerHTML = t('SideEnded'); return; }
    var n = playersIn(S).length;
    if (S.state === 'wave') { st.innerHTML = S.boss ? t('SideBoss', n, S.maxPlayers) : t('SideStatus', S.wave, S.waves, n, S.maxPlayers); }
    else if (S.state === 'trader') { st.innerHTML = t('SideTrader', n, S.maxPlayers); }
    else if (S.state === 'ended') { st.innerHTML = t('SideEnded'); }
    else { st.innerHTML = t('SideLobby', n, S.maxPlayers); }
  }
  function playersIn(s) { return (s.players || []).filter(function (p) { return !p.spec; }); }

  /* ---------------------------------------------------------------- status polling */

  function poll() {
    clearTimeout(pollTimer);
    if (document.hidden) { return; }
    get('status').then(function (s) {
      S = s;
      setOffline(false);
      navStatus();
      if (cur && cur.page.status) { cur.page.status(s); }
    }).catch(function (e) {
      if (e && e.login) { showLogin(); return; }
      setOffline(true);
    }).then(function () {
      pollTimer = setTimeout(poll, (cur && cur.page.status) ? 3000 : 8000);
    });
  }
  function setOffline(v) {
    offline = v;
    var l = $('#live');
    if (l) { l.className = 'live' + (v ? ' off' : ''); l.innerHTML = '<span class="dot' + (v ? '' : ' on') + '"></span>' + t(v ? 'Offline' : 'Live'); }
  }
  document.addEventListener('visibilitychange', function () { if (!document.hidden) { poll(); } });

  /* ---------------------------------------------------------------- routing */

  var PAGES = {};

  function route() {
    var key = (location.hash.replace(/^#\/?/, '').split('?')[0]) || 'dashboard';
    if (!PAGES[key]) { key = 'dashboard'; }
    if (cur && cur.page.dirty && cur.page.dirty() && cur.key !== key) {
      if (!window.confirm(tx('LeaveWarn'))) { history.replaceState(null, '', '#/' + cur.key); return; }
    }
    if (cur && cur.page.leave) { cur.page.leave(); }
    var main = $('#main');
    main.innerHTML = '';
    $('#app').classList.remove('open');
    cur = { key: key, page: PAGES[key]() };
    markNav(key === 'profiles' ? 'profiles' : key);
    cur.page.render(main);
    main.focus({ preventScroll: true });
    window.scrollTo(0, 0);
    poll();
  }
  window.addEventListener('hashchange', route);
  window.addEventListener('beforeunload', function (e) {
    if (cur && cur.page.dirty && cur.page.dirty()) { e.preventDefault(); e.returnValue = ''; }
  });

  function head(titleKey, subHtml, actsHtml) {
    return '<div class="ph"><div><button class="btn sm menu-btn" type="button" id="menuBtn" aria-label="menu">&#9776;</button><h1>' + t(titleKey) + '</h1>' +
      (subHtml ? '<p class="sub">' + subHtml + '</p>' : '') + '</div><div class="acts">' + (actsHtml || '') + '</div></div>';
  }
  document.addEventListener('click', function (e) {
    if (e.target.closest('#menuBtn')) { $('#app').classList.toggle('open'); }
  });
  function notRunning(main) { main.innerHTML += '<div class="banner">' + t('NotRunning') + '</div>'; }
  function liveHtml() { return '<span class="live" id="live"><span class="dot on"></span>' + t('Live') + '</span>'; }

  function sw(on, attrs) {
    return '<button class="sw" type="button" role="switch" aria-checked="' + (on ? 'true' : 'false') + '" ' + (attrs || '') + '></button>';
  }
  function tierBadge(tier) { return tier ? '<span class="tier ' + esc(tier) + '">' + esc(tier) + '</span>' : '<span class="tier X">-</span>'; }
  function featState(f) {
    if (f.staged != null && f.staged !== f.on) { return '<span class="chip out">' + t(f.staged ? 'StagedOn' : 'StagedOff') + '</span>'; }
    return '<span class="chip' + (f.on ? ' pos' : '') + '">' + t(f.on ? 'On' : 'Off') + '</span>';
  }
  function featTarget(f) { return f.staged != null ? f.staged : f.on; }
  function toggleFeature(f) {
    return post('action', { a: 'feature', f: f.f, on: featTarget(f) ? '0' : '1' }).then(notes).then(poll).catch(fail);
  }

  /* ================================================================ dashboard */

  PAGES.dashboard = function () {
    var main, actsKey = '';
    return {
      render: function (m) {
        main = m;
        m.innerHTML = head('NavDashboard', '<span id="dSub">&nbsp;</span>', liveHtml()) +
          '<div id="dWarn"></div><div class="tiles" id="dTiles"></div><div class="cols"><div class="col">' +
          '<section class="card"><div class="hd"><h2>' + t('CardPlayers') + ' <span class="n" id="dPn"></span></h2><a class="lnk" href="' + esc(B.v1.chat) + '">' + t('SeeAll') + '</a></div><div id="dPlayers"></div></section>' +
          '<section class="card"><div class="hd"><h2>' + t('CardActions') + '</h2></div><div id="dActs" class="acts-list"></div></section></div>' +
          '<div class="col"><section class="card"><div class="hd"><h2>' + t('CardFeatures') + '</h2><a class="lnk" href="#/features">' + t('SeeAll') + '</a></div><div id="dFeat" class="mini"></div></section>' +
          '<section class="card"><div class="hd"><h2>' + t('CardChanges') + '</h2><a class="lnk" href="#/health">' + t('SeeAll') + '</a></div><div id="dHist" class="hist"></div></section></div></div>';
        if (S) { this.status(S); }
        m.addEventListener('click', click);
        m.addEventListener('change', function () { });
      },
      status: function (s) {
        if (!main) { return; }
        if (!s.running) { main.innerHTML = head('NavDashboard'); notRunning(main); return; }
        $('#dSub', main).textContent = s.map + ' \u30fb ' + dec(s.difficulty) + ' / ' + dec(s.length);
        warnings(s);
        tiles(s);
        players(s);
        actions(s);
        features(s);
        history(s);
      }
    };

    function warnings(s) {
      var el = $('#dWarn', main);
      if (!s.checks.length) { el.innerHTML = ''; return; }
      el.innerHTML = '<div class="warns"><div class="hd"><span>' + t('ChecksHead', s.checks.length) + '</span><a class="btn sm" href="#/settings">' + t('FixInSettings') + '</a></div><ul>' +
        s.checks.map(function (c) { return '<li' + (c.error ? ' class="err"' : '') + '>' + c.html + '</li>'; }).join('') + '</ul></div>';
    }

    function tiles(s) {
      var html = '', pin = playersIn(s), alive = pin.filter(function (p) { return p.alive; }).length, spec = s.players.length - pin.length;
      // wave
      var wv = s.boss ? t('TileBoss') : (s.wave + ' <span class="muted" style="font-size:16px">/ ' + s.waves + '</span>'), sub = '', prog = '';
      if (s.state === 'wave' && s.zedsTotal > 0) {
        sub = t('TileZeds', s.zedsLeft, s.zedsTotal);
        prog = '<div class="prog"><i style="width:' + Math.round(100 * (s.zedsTotal - s.zedsLeft) / s.zedsTotal) + '%"></i></div>';
      } else if (s.state === 'trader') {
        sub = t('TileTraderLeft', clock(s.traderLeft)) + (s.paused ? ' <span class="chip out">' + t('TilePaused') + '</span>' : '');
      } else {
        sub = t('State' + (s.state === 'lobby' ? 'Lobby' : s.state === 'ended' ? 'Ended' : 'Wave'));
      }
      html += '<div class="tile"><span class="lb">' + t('TileWave') + '</span><span class="vl">' + wv + '</span><span class="sb">' + sub + '</span>' + prog + '</div>';
      // players
      html += '<a class="tile" href="' + esc(B.v1.chat) + '"><span class="lb">' + t('TilePlayers') + '</span><span class="vl">' + pin.length + ' <span class="muted" style="font-size:16px">/ ' + s.maxPlayers + '</span></span><span class="sb">' + t('TilePlayersSub', alive, spec) + '</span></a>';
      // cycle
      var v = s.values || {}, val = function (k) { return v[k] ? esc(v[k].cur) : '-'; };
      html += '<a class="tile" href="#/cycles"><span class="lb">' + t('TileCycle') + '</span><span class="vl">' + tierBadge(s.cycle.tier) + '<span class="nm">' + esc(s.cycle.name) + '</span></span><span class="sb mono">MM ' + val('MaxMonsters') + ' \u00b7 WSF ' + val('WaveSizeFakes') + ' \u00b7 CS ' + val('CohortSize') + ' \u00b7 SP ' + val('SpawnPoll') + '</span></a>';
      // server
      var p = s.perf || [], p0 = p[0];
      if (p0) {
        var mx = 0, pts = p.slice(0, 30).reverse().map(function (x) { mx = Math.max(mx, x.frameAvgMs); return x.frameAvgMs; });
        mx = Math.max(mx, 1);
        var path = pts.map(function (y, i) { return (i ? 'L' : 'M') + (pts.length > 1 ? (i * 100 / (pts.length - 1)).toFixed(1) : 0) + ' ' + (26 - 24 * y / mx).toFixed(1); }).join(' ');
        html += '<a class="tile" href="#/health"><span class="lb">' + t('TileServer') + '</span><span class="vl" style="font-size:22px">' + t('TileTick', p0.tickRate != null ? p0.tickRate : '-') + '</span>' +
          '<svg class="spark" viewBox="0 0 100 28" preserveAspectRatio="none" aria-hidden="true"><path d="' + path + '" fill="none" stroke="#F5A623" stroke-width="1.5" vector-effect="non-scaling-stroke"/></svg>' +
          '<span class="sb">' + t('TileServerSub', p0.frameMaxMs, p0.pingMs != null ? p0.pingMs : '-') + '</span></a>';
      } else {
        html += '<a class="tile" href="#/health"><span class="lb">' + t('TileServer') + '</span><span class="vl" style="font-size:18px">-</span><span class="sb">' + t('NoPerf') + '</span></a>';
      }
      $('#dTiles', main).innerHTML = html;
    }

    function players(s) {
      $('#dPn', main).textContent = playersIn(s).length + ' / ' + s.maxPlayers;
      if (!s.players.length) { $('#dPlayers', main).innerHTML = '<div class="empty">' + t('NoPlayers') + '</div>'; return; }
      var rows = s.players.slice(0, 6).map(function (p) {
        var st = p.spec ? '<span class="muted">' + t('StSpec') + '</span>' : (s.state === 'wave' ? (p.alive ? '<span class="pos">' + t('StAlive', p.hp) + '</span>' : '<span class="neg">' + t('StDead') + '</span>') : '<span class="muted">-</span>');
        return '<tr><td>' + esc(p.name) + '</td><td>' + (p.perk ? esc(p.perk) + ' <span class="muted">Lv ' + p.level + '</span>' : '<span class="muted">-</span>') + '</td><td>' + st +
          '</td><td class="num">' + p.kills + '</td><td class="num">' + p.dosh + '</td><td class="num">' + p.ping + '</td></tr>';
      }).join('');
      $('#dPlayers', main).innerHTML = '<div class="tbl-w"><table class="tbl"><thead><tr><th>' + t('ColName') + '</th><th>' + t('ColPerk') + '</th><th>' + t('ColState') + '</th><th class="num">' + t('ColKills') +
        '</th><th class="num">' + t('ColDosh') + '</th><th class="num">' + t('ColPing') + '</th></tr></thead><tbody>' + rows + '</tbody></table></div>';
    }

    function actions(s) {
      var key = s.state + '|' + s.paused + '|' + s.profiles.join(',');
      if (key === actsKey) { return; }
      actsKey = key;
      var tr = s.state === 'trader';
      var html = '<div class="act"><span class="k">' + t('ActTrader') + '</span><span class="row">' +
        (tr ? '<button class="btn sm" type="button" data-act="' + (s.paused ? 'resume' : 'pause') + '">' + t(s.paused ? 'ActResume' : 'ActPause') + '</button><button class="btn sm" type="button" data-act="skip">' + t('ActSkip') + '</button>'
          : '<span class="muted" style="font-size:12px">' + t('ActTraderOnly') + '</span>') + '</span></div>';
      html += '<div class="act"><span class="k">' + t('ActRandom') + '</span><span class="row"><select class="in" id="dTier" style="height:28px"><option>S</option><option selected>A</option><option>B</option><option>C</option><option>D</option></select>' +
        '<button class="btn sm" type="button" data-act="tier">' + t('ActPick') + '</button></span></div>';
      html += '<div class="act"><span class="k">' + t('ActProfile') + '</span><span class="row">' + (s.profiles.length
        ? '<select class="in" id="dProf" style="height:28px">' + s.profiles.map(function (n, i) { return '<option value="' + i + '">' + esc(n) + '</option>'; }).join('') + '</select><button class="btn sm" type="button" data-act="profile">' + t('ActApply') + '</button>'
        : '<span class="muted" style="font-size:12px">' + t('NoProfiles') + '</span>') + '</span></div>';
      $('#dActs', main).innerHTML = html;
    }

    function features(s) {
      $('#dFeat', main).innerHTML = s.features.slice(0, 5).map(function (f, i) {
        return '<div class="frow"><div class="nm"><b>' + f.name + '</b></div><div class="rt">' + (f.staged != null && f.staged !== f.on ? featState(f) : '') + sw(featTarget(f), 'data-feat="' + i + '" aria-label="' + esc(dec(f.name)) + '"') + '</div></div>';
      }).join('');
    }

    function history(s) {
      if (!s.history.length) { $('#dHist', main).innerHTML = '<div class="empty">' + t('NoChanges') + '</div>'; return; }
      $('#dHist', main).innerHTML = s.history.slice(0, 3).map(function (x, i) {
        return '<div class="h"><div class="t"><div><b class="mono">' + esc(x.setting) + '</b> <span class="muted">' + esc(x.before) + ' \u2192</span> ' + esc(x.after) + '</div><div class="m">' + esc(x.when) + ' \u30fb ' + esc(x.who) + '</div></div>' +
          (i === 0 ? '<button class="btn sm" type="button" data-undo="' + x.n + '">' + t('Undo') + '</button>' : '') + '</div>';
      }).join('');
    }

    function click(e) {
      var b = e.target.closest('[data-act],[data-feat],[data-undo]');
      if (!b || !S) { return; }
      if (b.hasAttribute('data-feat')) { toggleFeature(S.features[+b.getAttribute('data-feat')]); return; }
      if (b.hasAttribute('data-undo')) {
        var x = S.history[0];
        ask(t('UndoConfirm', x.setting, x.before), t('Undo')).then(function (ok) {
          if (ok) { post('action', { a: 'restore', n: x.n }).then(notes).then(poll).catch(fail); }
        });
        return;
      }
      var a = b.getAttribute('data-act'), data = { a: a };
      if (a === 'tier') { data.tier = $('#dTier', main).value; }
      if (a === 'profile') {
        data.profile = $('#dProf', main).value;
        ask(t('ProfApplyConfirm', S.profiles[+data.profile]), t('ActApply')).then(function (ok) {
          if (ok) { actsKey = ''; post('action', data).then(notes).then(poll).catch(fail); }
        });
        return;
      }
      actsKey = '';
      post('action', data).then(notes).then(poll).catch(fail);
    }
  };

  /* ================================================================ game settings */

  var CATS = [
    ['CatSpawn', 'maxmonsters spawncycle cohortsize spawnpoll spawnmod wavesizefakes ztspawnmode ztspawnslowdown zedsteleportcloser disablespawners fakesmode excludedvolumes volumeweights'],
    ['CatHealth', 'trashhpfakes scrakehpfakes fleshpoundhpfakes quarterpoundhpfakes bosshpfakes'],
    ['CatZeds', 'zedspeed zeddamage zedreplace specialwave albinoalphas albinocrawlers albinogorefasts disablerobots fleshpoundragespawns headshotonly nozedtime'],
    ['CatBoss', 'boss bosscount bossdifficulty disableboss disablebossminions'],
    ['CatPlayers', 'tradertime autopause enablereadysystem startingweapontier startwithfullammo startwithfullarmor startwithfullgrenade countheadshotsperpellet sharestats rejoinrestore rejoinholdminutes allowedperks'],
    ['CatAdaptive', 'difficultymode startdifficulty difficultyseed cyclesource progressiveendless loopwaves']
  ].map(function (c) { return { key: c[0], opts: c[1].split(' ') }; });
  var HIDDEN_OPTS = ['disabledfeatures'];   // the Features screen sets it

  function catOf(opt) {
    opt = opt.toLowerCase();
    for (var i = 0; i < CATS.length; i++) { var k = CATS[i].opts.indexOf(opt); if (k >= 0) { return { c: i, o: k }; } }
    return { c: CATS.length, o: 0 };
  }

  PAGES.profiles = function () { var p = PAGES.settings(); p.focusProfiles = true; return p; };

  PAGES.settings = function () {
    var main, D = null, pend = {}, cat = -1, query = '', onlyChanged = false, self;
    function val(s) { return pend[s.i] != null ? pend[s.i] : s.next; }
    function isBool(s) { return s.list && s.choices.length === 2 && s.choices.indexOf('true') >= 0 && s.choices.indexOf('false') >= 0; }
    function shown() { return D.settings.filter(function (s) { return HIDDEN_OPTS.indexOf(s.opt.toLowerCase()) < 0; }); }

    self = {
      dirty: function () { return Object.keys(pend).length > 0; },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavSettings', t('SetSub')) + '<div class="empty">' + t('Loading') + '</div>';
        load();
      },
      leave: function () { $$('.pend').forEach(function (e) { e.remove(); }); }
    };
    return self;

    function load() {
      return get('settings').then(function (d) {
        if (!d.running) { main.innerHTML = head('NavSettings'); notRunning(main); return; }
        D = d;
        pend = {};
        D.settings.forEach(function (s) { var c = catOf(s.opt); s.cat = c.c; s.ord = c.o; s.text = (dec(s.label) + ' ' + s.opt + ' ' + dec(s.help)).toLowerCase(); });
        draw();
        if (self.focusProfiles) { var pc = $('#sProf', main); if (pc) { pc.scrollIntoView({ block: 'start' }); } }
      }).catch(fail);
    }

    function draw() {
      var list = shown(), counts = {};
      list.forEach(function (s) { counts[s.cat] = (counts[s.cat] || 0) + 1; });
      var tabs = '<button type="button" data-cat="-1" class="' + (cat < 0 ? 'on' : '') + '">' + t('CatAll') + '<span class="n">' + list.length + '</span></button>';
      CATS.concat([{ key: 'CatOther' }]).forEach(function (c, i) {
        if (counts[i]) { tabs += '<button type="button" data-cat="' + i + '" class="' + (cat === i ? 'on' : '') + '">' + t(c.key) + '<span class="n">' + counts[i] + '</span></button>'; }
      });
      main.innerHTML = head('NavSettings', t('SetSub'), '<button class="btn" type="button" id="sAllDef">' + t('AllDefault') + '</button>') +
        '<div class="toolbar"><input class="in" type="search" id="sFind" placeholder="' + esc(tx('SetSearch')) + '" value="' + esc(query) + '">' +
        '<label class="chk"><input type="checkbox" id="sOnly"' + (onlyChanged ? ' checked' : '') + '> ' + t('SetChangedOnly') + '</label></div>' +
        '<div class="tabs" id="sTabs">' + tabs + '</div><div class="cols"><div class="col" id="sList"></div><div class="col">' + side() + '</div></div>';
      list_();
      bar();
      $('#sFind', main).oninput = function () { query = this.value.toLowerCase(); list_(); };
      $('#sOnly', main).onchange = function () { onlyChanged = this.checked; list_(); };
      $('#sTabs', main).onclick = function (e) { var b = e.target.closest('[data-cat]'); if (b) { cat = +b.getAttribute('data-cat'); $$('#sTabs button', main).forEach(function (x) { x.classList.toggle('on', x === b); }); list_(); } };
      $('#sAllDef', main).onclick = allDefault;
      main.oninput = edit;
      main.onchange = edit;
      main.onclick = click;
    }

    function list_() {
      var list = shown().filter(function (s) {
        if (cat >= 0 && s.cat !== cat) { return false; }
        if (query && s.text.indexOf(query) < 0) { return false; }
        if (onlyChanged && !(s.def !== '' && !same(val(s), s.def)) && pend[s.i] == null && same(s.cur, s.next)) { return false; }
        return true;
      });
      var html = '';
      CATS.concat([{ key: 'CatOther' }]).forEach(function (c, ci) {
        var rows = list.filter(function (s) { return s.cat === ci; }).sort(function (a, b) { return a.ord - b.ord || a.i - b.i; });
        if (rows.length) { html += '<section class="card"><div class="hd"><h2>' + t(c.key) + '</h2></div><div>' + rows.map(row).join('') + '</div></section>'; }
      });
      $('#sList', main).innerHTML = html || '<div class="empty">' + t('NoMatch') + '</div>';
    }

    // a value as people read it: the names of the perks
    function shownVal(s, v) { return s.perks ? v.toLowerCase().split(',').map(function (p) { return tx('Perk_' + p); }).join(', ') : v; }

    function chips(s) {
      var v = val(s), out = '';
      if (pend[s.i] != null) { out += '<span class="chip acc">' + t('ChipChanged', shownVal(s, s.next), shownVal(s, v)) + '</span>'; }
      else if (!same(s.next, s.cur)) { out += '<span class="chip out">' + t('ChipStaged', shownVal(s, s.cur), shownVal(s, s.next)) + '</span>'; }
      if (s.perks && !same(s.next, s.match)) { out += '<span class="chip out">' + t('PerkNextMap') + '</span>'; }
      if (s.def !== '' && !same(v, s.def)) { out += '<span class="chip">' + t('ChipNonDefault') + '</span>'; }
      return out;
    }

    // perks: a check box for each; the last one cannot be turned off
    function perkBoxes(s, v) {
      var on = v.toLowerCase().split(',');
      return '<div class="perks" role="group" aria-label="' + esc(s.opt) + '">' + s.perks.split(',').map(function (p) {
        var is = on.indexOf(p) >= 0, last = is && on.length === 1;
        return '<label class="chk"' + (last ? ' title="' + esc(tx('PerkLast')) + '"' : '') + '><input type="checkbox" data-perk="' + p + '" data-pi="' + s.i + '"' + (is ? ' checked' : '') + (last ? ' disabled' : '') + '> ' + t('Perk_' + p) + '</label>';
      }).join('') + '</div>';
    }

    function control(s) {
      var v = val(s), id = 'in' + s.i;
      if (!s.w) { return '<div class="row"><span class="mono">' + esc(s.cur) + '</span><span class="chip">' + t('IniOnly') + '</span></div>'; }
      var html;
      if (s.perks) {
        html = perkBoxes(s, v);
      } else if (isBool(s)) {
        html = '<div class="row">' + sw(same(v, 'true'), 'data-bool="' + s.i + '" aria-label="' + esc(s.opt) + '"') + '<span class="mono muted">' + esc(v) + '</span></div>';
      } else if (s.list && s.choices.length <= 3) {
        html = '<div class="seg" role="group" aria-label="' + esc(s.opt) + '">' + s.choices.map(function (c) { return '<button type="button" data-seg="' + s.i + '" data-v="' + esc(c) + '" class="' + (same(c, v) ? 'on' : '') + '">' + esc(c) + '</button>'; }).join('') + '</div>';
      } else if (s.list) {
        var has = s.choices.some(function (c) { return same(c, v); });
        html = '<select class="in mono" id="' + id + '" data-i="' + s.i + '">' + (has ? '' : '<option selected>' + esc(v) + '</option>') +
          s.choices.map(function (c) { return '<option' + (same(c, v) ? ' selected' : '') + '>' + esc(c) + '</option>'; }).join('') + '</select>';
      } else {
        html = '<input class="in mono' + (pend[s.i] != null ? ' changed' : '') + '" type="text" id="' + id + '" data-i="' + s.i + '" value="' + esc(v) + '"' + (s.choices.length ? ' list="dl' + s.i + '"' : '') + ' aria-label="' + esc(s.opt) + '">' +
          (s.choices.length ? '<datalist id="dl' + s.i + '">' + s.choices.map(function (c) { return '<option value="' + esc(c) + '">'; }).join('') + '</datalist>' : '');
      }
      if (s.opt.toLowerCase() === 'spawncycle') { html += '<a class="def" href="#/cycles" style="text-decoration:none">' + t('NavCycles') + ' \u2192</a>'; }
      if (s.dyn) { html += '<button class="btn sm" type="button" data-tbl="' + s.i + '">' + t('TableBtn') + '</button><div id="tbl' + s.i + '"></div>'; }
      if (s.def !== '' && !same(v, s.def)) {
        html += '<button class="def" type="button" data-def="' + s.i + '">' + t('DefaultBtn', shownVal(s, s.def)) + '</button>';
      }
      return html;
    }

    function row(s) {
      return '<div class="srow" id="row' + s.i + '"><div><div class="nm"><b>' + s.label + '</b><span class="key">' + esc(s.opt) + '</span></div>' +
        (s.help ? '<div class="hp">' + s.help + '</div>' : (s.hint ? '<div class="hp mono">' + esc(s.hint) + '</div>' : '')) +
        '<div class="chips" id="ch' + s.i + '">' + chips(s) + '</div></div><div class="ctl" id="ct' + s.i + '">' + control(s) + '</div></div>';
    }

    function byI(i) { return D.settings.filter(function (s) { return s.i === +i; })[0]; }

    function setVal(s, v, redraw) {
      if (same(v, s.next)) { delete pend[s.i]; } else { pend[s.i] = v; }
      $('#ch' + s.i, main).innerHTML = chips(s);
      if (redraw) {
        $('#ct' + s.i, main).innerHTML = control(s);
      } else {
        var inp = $('#in' + s.i, main);
        if (inp) { inp.classList.toggle('changed', pend[s.i] != null); }
        var d = $('[data-def="' + s.i + '"]', main), wants = s.def !== '' && !same(val(s), s.def);
        if (!!d !== wants) { var ae = document.activeElement; $('#ct' + s.i, main).innerHTML = control(s); if (ae && ae.id) { var n = $('#' + ae.id, main); if (n) { n.focus(); n.setSelectionRange && n.setSelectionRange(n.value.length, n.value.length); } } }
      }
      bar();
    }

    function edit(e) {
      var el = e.target;
      if (el.hasAttribute('data-i')) { setVal(byI(el.getAttribute('data-i')), el.value.trim(), false); return; }
      if (el.hasAttribute('data-perk')) {
        if (e.type !== 'change') { return; }
        var ps = byI(el.getAttribute('data-pi')), key = el.getAttribute('data-perk'), on = val(ps).toLowerCase().split(',');
        setVal(ps, ps.perks.split(',').filter(function (p) { return p === key ? el.checked : on.indexOf(p) >= 0; }).join(','), true);
        var again = $('[data-perk="' + key + '"]', main);
        if (again) { again.focus(); }
        return;
      }
      var w = el.closest('[data-wp]');
      if (w) { tableToValue(byI(w.getAttribute('data-wp'))); }
    }

    function click(e) {
      var b = e.target.closest('[data-bool],[data-seg],[data-def],[data-tbl],[data-copy],[data-code],[data-pa],[data-pd],[data-ps]');
      if (!b) { return; }
      var s;
      if (b.hasAttribute('data-bool')) { s = byI(b.getAttribute('data-bool')); setVal(s, same(val(s), 'true') ? 'false' : 'true', true); }
      else if (b.hasAttribute('data-seg')) { s = byI(b.getAttribute('data-seg')); setVal(s, b.getAttribute('data-v'), true); }
      else if (b.hasAttribute('data-def')) { s = byI(b.getAttribute('data-def')); setVal(s, s.def, true); }
      else if (b.hasAttribute('data-tbl')) { s = byI(b.getAttribute('data-tbl')); tableEditor(s); }
      else if (b.hasAttribute('data-copy')) { copy(D.code, b); }
      else if (b.hasAttribute('data-code')) {
        var code = $('#sCode', main).value.trim();
        if (code) { post('settings', { op: 'loadcode', code: code }).then(notes).then(load).catch(fail); }
      }
      else if (b.hasAttribute('data-pa')) {
        var pa = D.profiles[+b.getAttribute('data-pa')];
        ask(t('ProfApplyConfirm', pa.name), t('ActApply')).then(function (ok) { if (ok) { post('settings', { op: 'applyprofile', profile: b.getAttribute('data-pa') }).then(notes).then(load).catch(fail); } });
      }
      else if (b.hasAttribute('data-pd')) {
        var pd = D.profiles[+b.getAttribute('data-pd')];
        ask(t('ProfDeleteConfirm', pd.name), t('ProfDelete'), true).then(function (ok) { if (ok) { post('settings', { op: 'deleteprofile', profile: b.getAttribute('data-pd') }).then(notes).then(load).catch(fail); } });
      }
      else if (b.hasAttribute('data-ps')) {
        post('settings', { op: 'saveprofile', pname: $('#sPName', main).value.trim(), pdesc: $('#sPDesc', main).value.trim() }).then(notes).then(load).catch(fail);
      }
    }

    function side() {
      var html = '<section class="card"><div class="hd"><h2>' + t('CodeHead') + '</h2><button class="btn sm" type="button" data-copy="1">' + t('Copy') + '</button></div><p class="muted" style="margin:0;font-size:13px">' + t('CodeHelp') + '</p>' +
        '<div class="code">' + esc(D.code) + '</div><div class="row"><input class="in mono grow" id="sCode" placeholder="' + esc(tx('CodeLoadPh')) + '"><button class="btn" type="button" data-code="1">' + t('CodeLoad') + '</button></div></section>';
      html += '<section class="card" id="sProf"><div class="hd"><h2>' + t('NavProfiles') + ' <span class="n">' + D.profiles.length + '</span></h2></div>';
      if (!D.profilesOn) { return html + '<div class="empty">' + t('ProfOff') + '</div></section>'; }
      html += D.profiles.length ? '<div class="plist">' + D.profiles.map(function (p, i) {
        return '<div class="prof"><div class="t"><b>' + esc(p.name) + '</b><span>' + esc(p.desc) + '</span></div><button class="btn sm" type="button" data-pa="' + i + '">' + t('ActApply') +
          '</button><button class="btn sm ghost" type="button" data-pd="' + i + '" aria-label="' + esc(tx('ProfDelete')) + '">&times;</button></div>';
      }).join('') + '</div>' : '<div class="empty">' + t('NoProfiles') + '</div>';
      html += '<div class="fld">' + t('ProfSave') + '<div class="row"><input class="in mono" id="sPName" placeholder="' + esc(tx('ProfName')) + '" style="width:140px"><input class="in grow" id="sPDesc" placeholder="' + esc(tx('ProfDesc')) + '"><button class="btn" type="button" data-ps="1">' + t('Save') + '</button></div></div></section>';
      return html;
    }

    function bar() {
      var keys = Object.keys(pend), el = $('.pend');
      if (!keys.length) { if (el) { el.remove(); } return; }
      if (!el) {
        el = h('div', { 'class': 'pend' }, '<div><div class="t"><b id="pN"></b><span id="pL"></span></div><button class="btn" type="button" id="pUndo">' + t('Undo') + '</button><button class="btn pri" type="button" id="pApply">' + t('ApplyBtn') + '</button></div>');
        document.body.appendChild(el);
        $('#pUndo').onclick = function () { pend = {}; list_(); bar(); };
        $('#pApply').onclick = apply;
      }
      $('#pN').innerHTML = t('PendingCount', keys.length);
      $('#pL').innerHTML = (D.wave ? t('PendingWave') + ' ' : '') + esc(keys.map(function (i) { return byI(i).opt; }).join(', '));
    }

    function apply() {
      var data = { op: 'apply' };
      Object.keys(pend).forEach(function (i) { var s = byI(i); data['o' + i] = s.next; data['v' + i] = pend[i]; });
      $('#pApply').disabled = true;
      post('settings', data).then(notes).then(function () { $$('.pend').forEach(function (e) { e.remove(); }); return load(); }).catch(function (e) { $('#pApply') && ($('#pApply').disabled = false); fail(e); });
    }

    function allDefault() {
      var n = 0;
      shown().forEach(function (s) { if (s.w && s.def !== '' && !same(val(s), s.def)) { pend[s.i] = s.def; if (same(s.def, s.next)) { delete pend[s.i]; } n++; } });
      list_();
      bar();
      toast(t('AllDefaultDone', n));
    }

    /* #7: the value of a dynamic setting per wave (rows) and player count (columns): "table;a,b/c,d" */
    function tableEditor(s) {
      var box = $('#tbl' + s.i, main);
      if (box.innerHTML) { box.innerHTML = ''; return; }
      var v = val(s), rows = [], W = D.waves, P = 6;
      if (v.toLowerCase().indexOf('table;') === 0) { rows = v.substr(6).split('/').map(function (r) { return r.split(','); }); }
      function cell(w, p) { var r = rows[Math.min(w, rows.length - 1)]; if (!r) { return isNaN(parseFloat(v)) ? '' : parseFloat(v); } return r[Math.min(p, r.length - 1)]; }
      var html = '<p class="muted" style="margin:4px 0;font-size:12px">' + t('TableHelp') + '</p><table class="wp" data-wp="' + s.i + '"><tr><th></th>';
      for (var p = 0; p < P; p++) { html += '<th>' + (p + 1) + 'P</th>'; }
      html += '</tr>';
      for (var w = 0; w < W; w++) {
        html += '<tr><th>W' + (w + 1) + '</th>';
        for (p = 0; p < P; p++) { html += '<td><input type="text" value="' + esc(cell(w, p)) + '"></td>'; }
        html += '</tr>';
      }
      box.innerHTML = html + '</table>';
    }
    function tableToValue(s) {
      var out = [];
      $$('table.wp[data-wp="' + s.i + '"] tr', main).forEach(function (r, ri) {
        if (!ri) { return; }
        var c = $$('input', r).map(function (x) { return x.value.trim(); });
        while (c.length > 1 && c[c.length - 1] === c[c.length - 2]) { c.pop(); }
        out.push(c.join(','));
      });
      while (out.length > 1 && out[out.length - 1] === out[out.length - 2]) { out.pop(); }
      var v = 'table;' + out.join('/'), inp = $('#in' + s.i, main);
      if (inp) { inp.value = v; }
      setVal(s, v, false);
    }
  };

  function copy(text, btn) {
    var done = function () { var o = btn.innerHTML; btn.innerHTML = t('Copied'); setTimeout(function () { btn.innerHTML = o; }, 1500); };
    if (navigator.clipboard && window.isSecureContext) { navigator.clipboard.writeText(text).then(done, fallback); } else { fallback(); }
    function fallback() { var a = h('textarea'); a.value = text; document.body.appendChild(a); a.select(); try { document.execCommand('copy'); done(); } catch (e) { } a.remove(); }
  }

  /* ================================================================ spawn cycles */

  PAGES.cycles = function () {
    var main, D = null, tier = '', query = '', playable = true, sort = 'score', sel = null, timer = null;
    try { playable = localStorage.getItem('cdeV2Play') !== '0'; } catch (e) { }
    return {
      render: function (m) {
        main = m;
        m.innerHTML = head('NavCycles', t('CycSub')) + '<div class="empty" id="cLoad">' + t('Loading') + '</div>';
        load();
      },
      leave: function () { clearTimeout(timer); }
    };

    function load() {
      return get('cycles').then(function (d) {
        if (!d.running) { main.innerHTML = head('NavCycles'); notRunning(main); return; }
        D = d;
        if (d.scored < d.total) {
          main.innerHTML = head('NavCycles', t('CycSub')) + '<div class="card"><div>' + t('Scoring', d.scored, d.total) + '</div><div class="prog"><i style="width:' + Math.round(100 * d.scored / Math.max(1, d.total)) + '%"></i></div></div>';
          timer = setTimeout(load, 250);
          return;
        }
        if (!sel) { sel = d.next; }
        draw();
      }).catch(fail);
    }

    function draw() {
      var counts = { S: 0, A: 0, B: 0, C: 0, D: 0 };
      D.cycles.forEach(function (c) { if (counts[c.tier] != null) { counts[c.tier]++; } });
      var tabs = '<button type="button" data-tier="" class="' + (!tier ? 'on' : '') + '">' + t('CatAll') + '<span class="n">' + D.cycles.length + '</span></button>' +
        ['S', 'A', 'B', 'C', 'D'].map(function (k) { return '<button type="button" data-tier="' + k + '" class="' + (tier === k ? 'on' : '') + '">' + k + '<span class="n">' + counts[k] + '</span></button>'; }).join('');
      main.innerHTML = head('NavCycles', t('CycSub')) +
        '<div class="toolbar"><input class="in" type="search" id="cFind" placeholder="' + esc(tx('CycSearch')) + '" value="' + esc(query) + '">' +
        '<label class="chk"><input type="checkbox" id="cPlay"' + (playable ? ' checked' : '') + '> ' + t('CycPlayable', dec(D.length)) + '</label>' +
        '<select class="in" id="cSort"><option value="score">' + tx('SortScore') + '</option><option value="played">' + tx('SortPlayed') + '</option><option value="new">' + tx('SortNew') + '</option><option value="name">' + tx('SortName') + '</option></select>' +
        '<span class="muted" id="cCount"></span></div><div class="tabs" id="cTabs">' + tabs + '</div>' +
        '<div class="cols"><section class="card"><div class="tbl-w"><table class="tbl"><thead><tr><th>' + t('ColTier') + '</th><th>' + t('ColCycle') + '</th><th>' + t('ColScore') + '</th><th class="num">' + t('ColLarge') +
        '</th><th>' + t('StatLengths') + '</th><th>' + t('ColRoom') + '</th><th></th></tr></thead><tbody id="cRows"></tbody></table></div></section><div class="col cdet" id="cDet"></div></div>';
      $('#cSort', main).value = sort;
      rows();
      detail();
      $('#cFind', main).oninput = function () { query = this.value.toLowerCase(); rows(); };
      $('#cPlay', main).onchange = function () { playable = this.checked; try { localStorage.setItem('cdeV2Play', playable ? '1' : '0'); } catch (e) { } rows(); };
      $('#cSort', main).onchange = function () { sort = this.value; rows(); };
      $('#cTabs', main).onclick = function (e) { var b = e.target.closest('[data-tier]'); if (b) { tier = b.getAttribute('data-tier'); $$('#cTabs button', main).forEach(function (x) { x.classList.toggle('on', x === b); }); rows(); } };
      main.onclick = click;
    }

    function playableAt(c) { return c.len.indexOf('SML'.charAt(D.lengthIndex)) >= 0; }

    function rows() {
      var max = 1;
      D.cycles.forEach(function (c) { max = Math.max(max, parseFloat(c.score) || 0); });
      var list = D.cycles.filter(function (c) {
        return (!tier || c.tier === tier) && (!playable || playableAt(c)) && (!query || (c.n + ' ' + c.author).toLowerCase().indexOf(query) >= 0);
      });
      list.sort(function (a, b) {
        if (sort === 'played') { return (b.played || 0) - (a.played || 0) || (parseFloat(b.score) || 0) - (parseFloat(a.score) || 0); }
        if (sort === 'new') { return String(b.date).localeCompare(String(a.date)); }
        if (sort === 'name') { return a.n.localeCompare(b.n); }
        return (parseFloat(b.score) || -1) - (parseFloat(a.score) || -1);
      });
      $('#cCount', main).innerHTML = t('CycCount', list.length);
      $('#cRows', main).innerHTML = list.map(function (c) {
        var room = c.played ? t('RoomRec', c.played, c.win != null ? c.win : '-') : '<span class="muted">' + t('RoomNone') + '</span>';
        return '<tr class="click' + (c.n === sel ? ' sel' : '') + '" data-c="' + esc(c.n) + '"><td>' + tierBadge(c.tier) + '</td><td><div class="cname">' + esc(c.n) + '</div><div class="csub">' + esc(c.author) + (c.date ? ' \u00b7 ' + esc(c.date) : '') + '</div></td>' +
          '<td style="min-width:140px"><div class="bar"><div class="tr"><i style="width:' + Math.round(100 * (parseFloat(c.score) || 0) / max) + '%"></i></div><span class="v">' + (c.score || '-') + '</span></div></td>' +
          '<td class="num">' + (c.large != null ? esc(c.large) + '%' : '-') + '</td><td>' + lens(c.len) + '</td><td style="font-size:12px">' + room + '</td><td>' + useBtn(c) + '</td></tr>';
      }).join('') || '<tr><td colspan="7"><div class="empty">' + t('NoMatch') + '</div></td></tr>';
    }

    function lens(l) { return '<span class="lens">' + ['S', 'M', 'L'].map(function (k) { return '<span class="' + (l.indexOf(k) >= 0 ? 'y' : '') + '">' + k + '</span>'; }).join('') + '</span>'; }

    function useBtn(c, big) {
      if (same(c.n, D.next)) { return same(c.n, D.current) ? '<span class="chip pos">' + t('InUse') + '</span>' : '<span class="chip out">' + t('NextWave') + '</span>'; }
      if (!playableAt(c)) { return ''; }
      return '<button class="btn ' + (big ? 'pri' : 'sm') + '" type="button" data-use="' + esc(c.n) + '">' + t(big ? 'UseThis' : 'Use') + '</button>';
    }

    function detail() {
      var c = D.cycles.filter(function (x) { return x.n === sel; })[0], el = $('#cDet', main);
      if (!c) { el.innerHTML = '<section class="card"><div class="empty">' + t('CycPick') + '</div></section>'; return; }
      var st = function (k, v) { return '<div class="stat"><div class="k">' + t(k) + '</div><div class="v">' + v + '</div></div>'; };
      el.innerHTML = '<section class="card"><div class="hd"><h2 class="row">' + tierBadge(c.tier) + '<span class="cname" style="font-size:15px">' + esc(c.n) + '</span></h2></div>' +
        '<div class="csub">' + esc(c.author) + (c.date ? ' \u00b7 ' + esc(c.date) : '') + '</div>' +
        '<div class="stats2">' + st('ColScore', c.score || '-') + st('StatZeds', c.zeds != null ? c.zeds : '-') + st('StatLarge', c.large != null ? esc(c.large) + '%' : '-') +
        st('StatFinalLarge', c.finalLarge != null ? esc(c.finalLarge) + '%' : '-') + st('StatPeak', c.peak != null ? c.peak : '-') + st('StatLengths', lens(c.len)) + '</div>' +
        '<h2 style="font-size:14px;margin-top:4px">' + t('ColRoom') + '</h2><div class="stats2">' +
        st('ColRoom', c.played ? t('RoomRec', c.played, c.win != null ? c.win : '-') : t('RoomNone')) + st('StatDeaths', c.deaths || '-') +
        st('StatRating', c.rating ? t('RatingLine', c.rating, c.ratings) : '-') + '</div><div>' + useBtn(c, true) + '</div></section>';
    }

    function click(e) {
      var u = e.target.closest('[data-use]');
      if (u) {
        e.stopPropagation();
        post('cycles', { cycle: u.getAttribute('data-use') }).then(notes).then(load).catch(fail);
        return;
      }
      var r = e.target.closest('[data-c]');
      if (r) { sel = r.getAttribute('data-c'); $$('#cRows tr', main).forEach(function (x) { x.classList.toggle('sel', x === r); }); detail(); }
    }
  };

  /* ================================================================ features */

  PAGES.features = function () {
    var main;
    return {
      render: function (m) {
        main = m;
        m.innerHTML = head('NavFeatures', t('FeatSub')) + '<section class="card"><div id="fList"></div></section>';
        if (S) { this.status(S); }
        m.onclick = function (e) {
          var b = e.target.closest('[data-feat]');
          if (b && S) { toggleFeature(S.features[+b.getAttribute('data-feat')]); }
        };
      },
      status: function (s) {
        if (!main) { return; }
        if (!s.running) { $('#fList', main).innerHTML = '<div class="empty">' + t('NotRunning') + '</div>'; return; }
        $('#fList', main).innerHTML = s.features.map(function (f, i) {
          return '<div class="frow"><div><div class="nm"><b>' + f.name + '</b><span class="mono muted" style="font-size:12px">' + esc(f.f) + '</span></div><div class="ds">' + f.desc + '</div>' +
            (f.kind === 0 ? '<div class="ds" style="font-size:12px">' + t('FeatRoomNote') + '</div>' : '') + '</div><div class="rt">' + featState(f) + sw(featTarget(f), 'data-feat="' + i + '" aria-label="' + esc(dec(f.name)) + '"') + '</div></div>';
        }).join('');
      }
    };
  };

  /* ================================================================ families and templates (CD_Templates, #61, #74) */

  // history rows that are no setting of the settings page: they are changed on their own page
  var NO_RESTORE = ['Schedule', 'ServerFamily', 'PublishedTemplates', 'DefaultTemplate', 'CustomMixes'];
  var FAMILIES = [['classic', 'Classic'], ['labs', 'Labs'], ['training', 'Training']];

  PAGES.templates = function () {
    var main, D = null, F = null, saved = '';
    // F: family, pub [ids], def {family: id}, mixes [ids, the first is the default]
    function snap() { return JSON.stringify([F.family, F.pub.slice().sort(), F.def[F.family] || '', F.mixes]); }
    function find(id) { return D.templates.filter(function (x) { return x.id === id; })[0]; }
    function name(id) { var x = find(id); return x ? x.name : id; }
    function mixName(m) { return m.split('+').map(name).join(' + '); }
    function famName(id) { var x = FAMILIES.filter(function (f) { return f[0] === id; })[0]; return x ? x[1] : id; }
    function isPub(id) { return F.pub.indexOf(id) >= 0; }
    function setPub(id, on) {
      F.pub = F.pub.filter(function (x) { return x !== id; });
      if (on) { F.pub.push(id); }
      else if (F.def[F.family] === id) { F.def[F.family] = ''; }
    }
    function shown() {
      // the hidden self test only where it is already published
      return D.templates.filter(function (x) { return x.family === F.family || (x.family === 'any' && F.family !== 'classic' && D.published.indexOf(x.id) >= 0); });
    }

    function famCards() {
      return '<div class="fams" role="radiogroup" aria-label="' + esc(tx('TplFamily')) + '">' + FAMILIES.map(function (f) {
        return '<button class="fam" type="button" role="radio" aria-checked="' + (F.family === f[0] ? 'true' : 'false') + '" data-fam="' + f[0] + '"><b>' + f[1] + '</b><span>' + t('TplFam_' + f[0]) + '</span></button>';
      }).join('') + '</div>';
    }
    function warnings() {
      var w = [], def = F.def[F.family] || '';
      if (!D.family) { w.push(t('TplBad_family', D.rawFamily)); }
      if (F.family === 'classic') { return w; }
      if (D.sched) { w.push(t('TplSched', name(D.sched))); }
      if (!shown().some(function (x) { return x.ready && isPub(x.id); })) { w.push(t('TplNonePub')); }
      else if (!def) { w.push(t('TplNoDef')); }
      if (F.family === 'labs' && isPub('custom') && !F.mixes.length) { w.push(t('TplNoMix')); }
      if (F.family === 'labs' && !isPub('custom') && F.mixes.length) { w.push(t('TplMixHidden')); }
      return w;
    }
    function list() {
      if (F.family === 'classic') { return ''; }
      return '<section class="card"><div class="hd"><h2>' + t('TplList', famName(F.family)) + '</h2></div><p class="muted" style="margin:0">' + t('TplListHelp') + '</p><div>' + shown().map(function (x) {
        var d = F.def[F.family] === x.id;
        return '<div class="frow"><div><div class="nm"><b>' + esc(x.name) + '</b><span class="mono muted" style="font-size:12px">' + esc(x.id) + ' v' + x.rules + '</span>' +
          (x.ready ? '<span class="chip' + (x.ranked ? ' pos' : '') + '">' + t(x.ranked ? 'TplRanked' : 'TplUnranked') + '</span>' : '<span class="chip">' + t('TplPlanned') + '</span>') + '</div>' +
          (x.hidden ? '' : '<div class="ds">' + t('TplDesc_' + x.id) + '</div>') + '</div><div class="rt">' +
          (x.ready ? '<label class="chk"><input type="radio" name="tdef" data-def="' + esc(x.id) + '"' + (d ? ' checked' : '') + '> ' + t('TplDefault') + '</label>' + sw(isPub(x.id), 'data-pub="' + esc(x.id) + '" aria-label="' + esc(tx('TplPublish', x.name)) + '"') : '') + '</div></div>';
      }).join('') + '<div class="frow"><div class="ds">' + t('TplNoDefault') + '</div><div class="rt"><label class="chk"><input type="radio" name="tdef" data-def=""' + (F.def[F.family] ? '' : ' checked') + '> ' + t('TplDefault') + '</label></div></div></div></section>';
    }
    function mixes() {
      if (F.family !== 'labs') { return ''; }
      var ok = D.pairs.filter(function (p) { return !p.why; }).map(function (p) { return p.mix; });
      var odd = F.mixes.concat(D.mixes).filter(function (m, i, a) { return ok.indexOf(m) < 0 && a.indexOf(m) === i; });
      return '<section class="card"><div class="hd"><h2>' + t('TplMixes') + '</h2></div><p class="muted" style="margin:0">' + t('TplMixHelp') + '</p><div>' + ok.concat(odd).map(function (m) {
        var on = F.mixes.indexOf(m) >= 0;
        return '<div class="frow"><div><div class="nm"><b>' + esc(mixName(m)) + '</b><span class="mono muted" style="font-size:12px">' + esc(m) + '</span></div>' +
          (odd.indexOf(m) >= 0 ? '<div class="neg">' + t('TplBad_mix', m) + '</div>' : '') + '</div><div class="rt">' +
          (on ? '<label class="chk"><input type="radio" name="tmix" data-first="' + esc(m) + '"' + (F.mixes[0] === m ? ' checked' : '') + '> ' + t('TplDefault') + '</label>' : '') +
          sw(on, 'data-mix="' + esc(m) + '" aria-label="' + esc(tx('TplPublish', mixName(m))) + '"') + '</div></div>';
      }).join('') + '</div><details class="tplno"><summary>' + t('TplMixNo') + '</summary><ul>' + D.pairs.filter(function (p) { return p.why; }).map(function (p) {
        return '<li><b>' + esc(mixName(p.mix)) + '</b> &ndash; ' + t('TplWhy_' + p.why) + '</li>';
      }).join('') + '<li><b>Boss Rush</b> &ndash; ' + t('TplWhy_boss') + '</li></ul></details></section>';
    }
    function now() {
      var n = D.now, s = famName(n.family) + (n.template ? ' / ' + name(n.template) + (n.mix ? ' (' + mixName(n.mix) + ')' : '') : '');
      return '<p style="margin:0">' + t('TplNow', s) + '</p>' + (n.unused ? '<p class="neg" style="margin:0">' + t('TplUnused') + '</p>' : '');
    }
    function draw() {
      var w = warnings();
      main.innerHTML = head('NavTemplates', t('TplSub')) + '<div class="col"><section class="card"><div class="hd"><h2>' + t('TplFamily') + '</h2></div>' + now() + famCards() +
        (w.length ? '<ul class="tplwarn">' + w.map(function (x) { return '<li>' + x + '</li>'; }).join('') + '</ul>' : '') + '</section>' + list() + mixes() + '</div>';
      bar();
    }
    /* draws again and keeps the keyboard where it was, and an open list open */
    function redraw(sel) {
      var o = $('.tplno', main), was = o && o.open, e;
      draw();
      if (was && $('.tplno', main)) { $('.tplno', main).open = true; }
      e = sel && $(sel, main);
      if (e) { e.focus({ preventScroll: true }); }
    }
    function bar() {
      var el = $('.pend');
      if (snap() === saved) { if (el) { el.remove(); } return; }
      if (el) { return; }
      el = h('div', { 'class': 'pend' }, '<div><div class="t"><b>' + t('TplSaveNote') + '</b></div><button class="btn" type="button" id="tUndo">' + t('Undo') + '</button><button class="btn pri" type="button" id="tSave">' + t('Save') + '</button></div>');
      document.body.appendChild(el);
      $('#tUndo').onclick = function () { el.remove(); start(); draw(); };
      $('#tSave').onclick = save;
    }
    function save() {
      var btn = $('#tSave');
      btn.disabled = true;
      post('templates', { family: F.family, pub: F.pub.join(','), def: F.def[F.family] || '', mix: F.mixes.join(',') }, true).then(notes).then(function (r) {
        if ((r.notes || []).some(function (n) { return n.warn; })) { btn.disabled = false; return; }
        toast(t('Saved'));
        $$('.pend').forEach(function (e) { e.remove(); });
        return load();
      }).catch(function (e) { btn.disabled = false; fail(e); });
    }
    function start() {
      F = { family: D.family || 'classic', pub: D.published.slice(), def: {}, mixes: D.mixes.slice() };
      F.def[F.family] = F.family !== 'classic' && D.def && find(D.def) && (find(D.def).family === F.family || find(D.def).family === 'any') ? D.def : '';
      saved = D.family ? snap() : '';   // a misspelt ServerFamily can be saved right away
    }
    function load() {
      return get('templates').then(function (d) {
        if (!d.running) { main.innerHTML = head('NavTemplates'); notRunning(main); return; }
        D = d;
        start();
        draw();
      });
    }
    return {
      dirty: function () { return D && snap() !== saved; },
      leave: function () { $$('.pend').forEach(function (e) { e.remove(); }); },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavTemplates', t('TplSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.onclick = function (e) {
          var b = e.target.closest('button'), a, i;
          if (!b || !D) { return; }
          if ((a = b.getAttribute('data-fam'))) { F.family = a; redraw('[data-fam="' + a + '"]'); }
          else if ((a = b.getAttribute('data-pub'))) { setPub(a, !isPub(a)); redraw('[data-pub="' + a + '"]'); }
          else if ((a = b.getAttribute('data-mix'))) {
            i = F.mixes.indexOf(a);
            if (i >= 0) { F.mixes.splice(i, 1); } else { F.mixes.push(a); }
            redraw('[data-mix="' + a + '"]');
          }
        };
        m.onchange = function (e) {
          var a = e.target.getAttribute('data-def'), x = e.target.getAttribute('data-first');
          if (a != null) { F.def[F.family] = a; if (a) { setPub(a, true); } redraw('[data-def="' + a + '"]'); }
          else if (x != null) { F.mixes = [x].concat(F.mixes.filter(function (y) { return y !== x; })); redraw('[data-first="' + x + '"]'); }
        };
        load().catch(fail);
      }
    };
  };

  /* ================================================================ weekly schedule (CD_Schedule, #76) */

  var DAY_IDS = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

  PAGES.schedule = function () {
    var main, D = null, R = [], on = false, saved = '';
    function snap() { return JSON.stringify([on, R]); }
    function read(line) {
      var f = line.split('|'), d = (f[0] || '').toLowerCase().replace(/ /g, '').split(',');
      return { days: DAY_IDS.map(function (x) { return d.indexOf('all') >= 0 || d.indexOf(x) >= 0; }), from: time(f[1]), to: time(f[2]), profile: f[3] || '', template: (f[4] || '').toLowerCase() };
    }
    function time(s) { s = String(s || ''); if (s === '24:00') { s = '00:00'; } return /^\d:/.test(s) ? '0' + s : s; }
    function write(r) {
      var d = DAY_IDS.filter(function (x, i) { return r.days[i]; });
      return (d.length === 7 ? 'all' : d.join(',')) + '|' + r.from + '|' + r.to + '|' + r.profile + '|' + r.template;
    }
    function when(x) { return tx('SchDay' + x.day) + ' ' + x.time; }
    function what(x) { return [x.profile, x.template].filter(Boolean).join(' + '); }
    function state() {
      var s = D.state, html = '<p style="margin:0">' + t('SchClock', when(s)) + '</p>';
      if (!s.on) { return html + '<p class="muted" style="margin:0">' + t('SchOff') + '</p>'; }
      html += '<p style="margin:0">' + (s.now ? t('SchNow', what(s.now)) + (s.now.loaded ? '' : ' <span class="chip out">' + t('SchWaiting') + '</span>') : t('SchNowNone')) + '</p>';
      if (s.next) { html += '<p class="muted" style="margin:0">' + (s.next.rule ? t('SchNext', when(s.next), what(s.next)) : t('SchNextNone', when(s.next))) + '</p>'; }
      return html;
    }
    function options(list, v) {
      var l = list.slice();
      if (v && l.map(function (x) { return x.toLowerCase(); }).indexOf(v.toLowerCase()) < 0) { l.push(v); }
      return '<option value="">-</option>' + l.map(function (x) { return '<option value="' + esc(x) + '"' + (x.toLowerCase() === v.toLowerCase() ? ' selected' : '') + '>' + esc(x) + '</option>'; }).join('');
    }
    function rules() {
      $('#sN', main).textContent = R.length + ' / ' + D.max;
      $('#sAdd', main).disabled = R.length >= D.max;
      $('#sList', main).innerHTML = R.length ? R.map(function (r, i) {
        var bad = D.rules[i] && D.rules[i].bad && D.rules[i].rule === write(r) ? D.rules[i].bad : '';
        return '<div class="sec"><div class="row"><b>' + (i + 1) + '</b>' + DAY_IDS.map(function (d, k) {
          return '<label class="chk"><input type="checkbox" data-r="' + i + '" data-d="' + k + '"' + (r.days[k] ? ' checked' : '') + '> ' + t('SchDay' + k) + '</label>';
        }).join('') + '<span style="flex:1"></span>' +
          '<button class="btn sm ghost" type="button" data-up="' + i + '" title="' + esc(tx('WelUp')) + '"' + (i ? '' : ' disabled') + '>&uarr;</button>' +
          '<button class="btn sm ghost" type="button" data-down="' + i + '" title="' + esc(tx('WelDown')) + '"' + (i < R.length - 1 ? '' : ' disabled') + '>&darr;</button>' +
          '<button class="btn sm danger" type="button" data-del="' + i + '">' + t('WelDelete') + '</button></div>' +
          '<div class="row"><label class="fld">' + t('SchFrom') + '<input class="in" type="time" data-r="' + i + '" data-f="from" value="' + esc(r.from) + '"></label>' +
          '<label class="fld">' + t('SchTo') + '<input class="in" type="time" data-r="' + i + '" data-f="to" value="' + esc(r.to) + '"></label>' +
          '<label class="fld">' + t('SchProfile') + '<select class="in" data-r="' + i + '" data-f="profile">' + options(D.profiles, r.profile) + '</select></label>' +
          (D.templates.length || r.template ? '<label class="fld">' + t('SchTemplate') + '<select class="in" data-r="' + i + '" data-f="template">' + options(D.templates, r.template) + '</select></label>' : '') + '</div>' +
          (bad ? '<div class="neg">' + t('SchWhy_' + bad) + '</div>' : '') + '</div>';
      }).join('') : '<div class="empty">' + t('SchNoRules') + '</div>';
    }
    function draw() {
      main.innerHTML = head('NavSchedule', t('SchSub')) + '<div class="col"><section class="card"><div class="hd"><h2>' + t('SchUse') + '</h2>' + sw(on, 'id="sOn" aria-label="' + esc(tx('SchUse')) + '"') + '</div><div class="col" style="gap:6px">' + state() + '</div></section>' +
        '<section class="card"><div class="hd"><h2>' + t('SchRules') + ' <span class="n" id="sN"></span></h2><button class="btn sm" type="button" id="sAdd">' + t('SchAdd') + '</button></div><p class="muted" style="margin:0">' + t('SchHelp') + '</p>' +
        (D.profiles.length ? '' : '<p class="neg" style="margin:0">' + t('NoProfiles') + '</p>') + '<div class="col" id="sList" style="gap:10px"></div></section></div>';
      rules();
      bar();
    }
    function bar() {
      var el = $('.pend');
      if (snap() === saved) { if (el) { el.remove(); } return; }
      if (el) { return; }
      el = h('div', { 'class': 'pend' }, '<div><div class="t"><b>' + t('SchSaveNote') + '</b></div><button class="btn" type="button" id="sUndo">' + t('Undo') + '</button><button class="btn pri" type="button" id="sSave">' + t('Save') + '</button></div>');
      document.body.appendChild(el);
      $('#sUndo').onclick = function () { var o = JSON.parse(saved); on = o[0]; R = o[1]; el.remove(); draw(); };
      $('#sSave').onclick = save;
    }
    function save() {
      var btn = $('#sSave'), d = { on: on ? '1' : '0', n: R.length };
      R.forEach(function (r, i) { d['r' + i] = write(r); });
      btn.disabled = true;
      post('schedule', d, true).then(notes).then(function (r) {
        if ((r.notes || []).some(function (n) { return n.warn; })) { btn.disabled = false; return; }
        toast(t('Saved'));
        $$('.pend').forEach(function (e) { e.remove(); });
        return load();
      }).catch(function (e) { btn.disabled = false; fail(e); });
    }
    function load() {
      return get('schedule').then(function (d) {
        if (!d.running) { main.innerHTML = head('NavSchedule'); notRunning(main); return; }
        D = d;
        on = d.state.on;
        R = d.rules.map(function (x) { return read(x.rule); });
        saved = snap();
        draw();
      });
    }
    return {
      dirty: function () { return D && snap() !== saved; },
      leave: function () { $$('.pend').forEach(function (e) { e.remove(); }); },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavSchedule', t('SchSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.onclick = function (e) {
          var b = e.target.closest('button'), a, x;
          if (!b || !D) { return; }
          if (b.id === 'sOn') { on = !on; b.setAttribute('aria-checked', on ? 'true' : 'false'); }
          else if (b.id === 'sAdd') { R.push({ days: [0, 0, 0, 0, 0, 1, 1].map(Boolean), from: '20:00', to: '23:00', profile: D.profiles[0] || '', template: '' }); rules(); }
          else if ((a = b.getAttribute('data-del')) != null) { R.splice(+a, 1); rules(); }
          else if ((a = b.getAttribute('data-up')) != null) { x = R.splice(+a, 1)[0]; R.splice(+a - 1, 0, x); rules(); }
          else if ((a = b.getAttribute('data-down')) != null) { x = R.splice(+a, 1)[0]; R.splice(+a + 1, 0, x); rules(); }
          else { return; }
          bar();
        };
        m.onchange = function (e) {
          var r = R[+e.target.getAttribute('data-r')];
          if (!D || e.target.getAttribute('data-r') == null || !r) { return; }
          if (e.target.hasAttribute('data-d')) { r.days[+e.target.getAttribute('data-d')] = e.target.checked; }
          else { r[e.target.getAttribute('data-f')] = e.target.value; }
          bar();
        };
        load().catch(fail);
      }
    };
  };

  /* ================================================================ status and history */

  PAGES.health = function () {
    var main;
    return {
      render: function (m) {
        main = m;
        m.innerHTML = head('NavHealth', t('HealthSub'), liveHtml()) + '<div class="col"><section class="card"><div class="hd"><h2>' + t('PerfHead') + '</h2></div><div id="hPerf"></div></section>' +
          '<section class="card"><div class="hd"><h2>' + t('ChecksTitle') + '</h2></div><div id="hChecks"></div></section>' +
          '<section class="card"><div class="hd"><h2>' + t('HistHead') + '</h2></div><div id="hHist"></div></section></div>';
        if (S) { this.status(S); }
        m.onclick = function (e) {
          var b = e.target.closest('[data-restore]');
          if (!b || !S) { return; }
          var x = S.history.filter(function (y) { return String(y.n) === b.getAttribute('data-restore'); })[0];
          if (!x) { return; }
          ask(t('UndoConfirm', x.setting, x.before), t('Restore')).then(function (ok) {
            if (ok) { post('action', { a: 'restore', n: x.n }).then(notes).then(poll).catch(fail); }
          });
        };
      },
      status: function (s) {
        if (!main) { return; }
        if (!s.running) { main.innerHTML = head('NavHealth'); notRunning(main); return; }
        var p = s.perf || [];
        $('#hPerf', main).innerHTML = p.length ? '<div class="tbl-w"><table class="tbl"><thead><tr><th>' + t('ColTime') + '</th><th class="num">' + t('ColFrame') + '</th><th class="num">' + t('ColFrameMax') + '</th><th class="num">' + t('ColTick') +
          '</th><th class="num">' + t('ColZeds') + '</th><th class="num">' + t('ColActors') + '</th><th class="num">' + t('ColPlayersN') + '</th><th class="num">' + t('ColPing') + '</th></tr></thead><tbody>' +
          p.map(function (x) {
            return '<tr><td class="mono">' + clock(x.t) + '</td><td class="num">' + x.frameAvgMs + '</td><td class="num">' + x.frameMaxMs + '</td><td class="num">' + (x.tickRate != null ? x.tickRate : '-') + '</td><td class="num">' + x.zeds +
              '</td><td class="num">' + x.actors + '</td><td class="num">' + x.players + '</td><td class="num">' + (x.pingMs != null ? x.pingMs : '-') + '</td></tr>';
          }).join('') + '</tbody></table></div>' : '<div class="empty">' + t('NoPerf') + '</div>';
        $('#hChecks', main).innerHTML = s.checks.length ? '<ul style="margin:0;padding-left:18px">' + s.checks.map(function (c) { return '<li' + (c.error ? ' class="neg"' : '') + '>' + c.html + '</li>'; }).join('') + '</ul>' : '<div class="muted">' + t('ChecksOk') + '</div>';
        $('#hHist', main).innerHTML = s.history.length ? '<div class="tbl-w"><table class="tbl"><thead><tr><th class="num">#</th><th>' + t('ColWhen') + '</th><th>' + t('ColWho') + '</th><th>' + t('ColSetting') + '</th><th>' + t('ColBefore') + '</th><th>' + t('ColAfter') + '</th><th></th></tr></thead><tbody>' +
          s.history.map(function (x) {
            return '<tr><td class="num">' + x.n + '</td><td class="mono">' + esc(x.when) + '</td><td>' + esc(x.who) + '</td><td class="mono">' + esc(x.setting) + '</td><td class="mono">' + esc(x.before) + '</td><td class="mono">' + esc(x.after) +
              '</td><td>' + (NO_RESTORE.indexOf(x.setting) >= 0 ? '' : '<button class="btn sm" type="button" data-restore="' + x.n + '">' + t('Restore') + '</button>') + '</td></tr>';
          }).join('') + '</tbody></table></div>' : '<div class="empty">' + t('NoChanges') + '</div>';
      }
    };
  };

  /* ================================================================ welcome screen */

  var WEB_TO_WELCOME = { INT: 'en', JPN: 'ja', CHN: 'zh-CN', CHT: 'zh-TW', KOR: 'ko', RUS: 'ru', PTB: 'pt-BR', THA: 'th' };

  PAGES.welcome = function () {
    var main, W = null, saved = '', tab = 'all';
    function snap() { return JSON.stringify(W); }
    function loc(lang) {
      var e = W.local.filter(function (x) { return x.lang === lang; })[0];
      if (!e) { e = { lang: lang, title: '', text: '' }; W.local.push(e); }
      return e;
    }
    function hasLocal(lang) { return W.local.some(function (x) { return x.lang === lang && (x.title || x.text); }); }
    function langName(code) { var l = W.langs.filter(function (x) { return x[0] === code; })[0]; return l ? l[1] : code; }
    function hidden(b) { return W.hide.indexOf(',' + b + ',') >= 0; }
    function setHidden(b, on) { var a = W.hide.split(',').filter(function (x) { return x && x !== b; }); if (on) { a.push(b); } W.hide = ',' + a.join(',') + ','; }

    return {
      dirty: function () { return W && snap() !== saved; },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavWelcome', t('WelSub')) + '<div class="empty">' + t('Loading') + '</div>';
        load();
      },
      leave: function () { $$('.pend').forEach(function (e) { e.remove(); }); }
    };

    function load() {
      return get('welcome').then(function (d) {
        if (!d.running) { main.innerHTML = head('NavWelcome'); notRunning(main); return; }
        W = d;
        if (W.hide.charAt(0) !== ',') { W.hide = ',' + W.hide + ','; }
        saved = snap();
        draw();
      }).catch(fail);
    }

    function draw() {
      main.innerHTML = head('NavWelcome', t('WelSub'), '<span class="row"><span style="font-size:13px">' + t('WelShow') + '</span>' + sw(!W.disable, 'id="wShow" aria-label="' + esc(tx('WelShow')) + '"') + '</span>') +
        '<div class="cols"><div class="col">' +
        '<section class="card"><div class="hd"><h2>' + t('WelTexts') + '</h2></div><div class="wl-tabs" id="wTabs"></div><div id="wText"></div><p class="muted" style="margin:0;font-size:12px">' + t('WelTextsHelp') + '</p></section>' +
        '<section class="card"><div class="hd"><h2>' + t('WelSections') + ' <span class="n" id="wSecN"></span></h2><button class="btn sm" type="button" id="wAddSec">' + t('WelAddSection') + '</button></div><div class="col" id="wSecs" style="gap:10px"></div></section>' +
        '<section class="card"><div class="hd"><h2>' + t('WelLinks') + ' <span class="n" id="wLinkN"></span></h2><button class="btn sm" type="button" id="wAddLink">' + t('WelAddLink') + '</button></div><div class="col" id="wLinks" style="gap:8px"></div></section>' +
        '<section class="card"><div class="hd"><h2>' + t('WelBlocks') + '</h2></div><div class="row" style="gap:16px">' +
        blk('overview', 'WelBlkOverview') + blk('newcomer', 'WelBlkNewcomer') + blk('quick', 'WelBlkQuick') + '</div>' +
        '<label class="fld">' + t('WelImages') + '<textarea class="in mono" id="wImg" rows="3">' + esc(W.images.join('\n')) + '</textarea></label>' +
        '<div class="row" style="gap:16px"><label class="fld">' + t('WelOrder') + '<select class="in" id="wOrder"><option value="next">' + tx('WelOrderNext') + '</option><option value="random">' + tx('WelOrderRandom') + '</option></select></label>' +
        '<label class="fld">' + t('WelPopup') + '<select class="in" id="wPopup"><option value="cd">' + tx('WelPopupCD') + '</option><option value="kf2">' + tx('WelPopupKF2') + '</option><option value="off">' + tx('WelPopupOff') + '</option></select></label></div></section>' +
        '</div><div class="wp-prev" id="wPrev"></div></div>';
      $('#wOrder', main).value = W.order;
      $('#wPopup', main).value = W.popup;
      tabs();
      texts();
      sections();
      links();
      preview();
      bar();
      main.oninput = input;
      main.onchange = input;
      main.onclick = click;
      if (window.ResizeObserver) { new ResizeObserver(fit).observe($('#wPrev', main)); }
    }

    function blk(b, k) { return '<label class="chk"><input type="checkbox" data-blk="' + b + '"' + (hidden(b) ? '' : ' checked') + '> ' + t(k) + '</label>'; }

    function tabs() {
      $('#wTabs', main).innerHTML = '<button type="button" data-tab="all" class="' + (tab === 'all' ? 'on' : '') + '">' + t('WelAllLangs') + '</button>' +
        W.langs.map(function (l) { return '<button type="button" data-tab="' + esc(l[0]) + '" class="' + (tab === l[0] ? 'on' : '') + '">' + esc(l[1]) + (hasLocal(l[0]) ? '<i></i>' : '') + '</button>'; }).join('');
    }

    function texts() {
      var o = tab === 'all' ? { title: W.title, text: W.text } : loc(tab);
      $('#wText', main).innerHTML = '<label class="fld">' + t('WelTitle') + '<input class="in" id="wTitle" value="' + esc(o.title) + '"></label>' +
        '<label class="fld">' + t('WelMsg') + '<textarea class="in" id="wMsg" rows="3">' + esc(o.text) + '</textarea></label>';
    }

    function sections() {
      $('#wSecN', main).textContent = W.sections.length + ' / 12';
      $('#wAddSec', main).disabled = W.sections.length >= 12;
      $('#wSecs', main).innerHTML = W.sections.length ? W.sections.map(function (s, i) {
        return '<div class="sec"><div class="row"><select class="in" data-sl="' + i + '" style="width:auto"><option value="all">' + tx('WelAllLangs') + '</option>' +
          W.langs.map(function (l) { return '<option value="' + esc(l[0]) + '"' + (s.lang === l[0] ? ' selected' : '') + '>' + esc(tx('WelOnly', l[1])) + '</option>'; }).join('') + '</select>' +
          '<input class="in" data-sh="' + i + '" placeholder="' + esc(tx('WelSecHead')) + '" value="' + esc(s.head) + '">' +
          '<button class="btn sm ghost" type="button" data-up="' + i + '" title="' + esc(tx('WelUp')) + '"' + (i ? '' : ' disabled') + '>&uarr;</button>' +
          '<button class="btn sm ghost" type="button" data-down="' + i + '" title="' + esc(tx('WelDown')) + '"' + (i < W.sections.length - 1 ? '' : ' disabled') + '>&darr;</button>' +
          '<button class="btn sm danger" type="button" data-sdel="' + i + '">' + t('WelDelete') + '</button></div>' +
          '<textarea class="in" data-st="' + i + '" rows="2" placeholder="' + esc(tx('WelSecText')) + '">' + esc(s.text) + '</textarea></div>';
      }).join('') : '<div class="empty">' + t('WelNoSections') + '</div>';
    }

    function links() {
      $('#wLinkN', main).textContent = W.links.length + ' / 6';
      $('#wAddLink', main).disabled = W.links.length >= 6;
      $('#wLinks', main).innerHTML = W.links.length ? W.links.map(function (l, i) {
        return '<div class="lnkrow"><input class="in" data-ln="' + i + '" placeholder="' + esc(tx('WelLinkName')) + '" value="' + esc(l.name) + '"><input class="in mono" data-lu="' + i + '" placeholder="https://" value="' + esc(l.url) + '">' +
          '<button class="btn sm danger" type="button" data-ldel="' + i + '">' + t('WelDelete') + '</button></div>';
      }).join('') : '<div class="empty" style="text-align:left">' + t('WelNoLinks') + '</div>';
    }

    function input(e) {
      var el = e.target, a;
      if (el.id === 'wTitle' || el.id === 'wMsg') {
        var o = tab === 'all' ? W : loc(tab);
        o[el.id === 'wTitle' ? 'title' : 'text'] = el.value;
        if (tab !== 'all') { var had = $('[data-tab="' + tab + '"] i', main); if (!!had !== hasLocal(tab)) { tabs(); } }
      }
      else if ((a = el.getAttribute('data-sl')) != null) { W.sections[+a].lang = el.value; }
      else if ((a = el.getAttribute('data-sh')) != null) { W.sections[+a].head = el.value; }
      else if ((a = el.getAttribute('data-st')) != null) { W.sections[+a].text = el.value; }
      else if ((a = el.getAttribute('data-ln')) != null) { W.links[+a].name = el.value; }
      else if ((a = el.getAttribute('data-lu')) != null) { W.links[+a].url = el.value; }
      else if ((a = el.getAttribute('data-blk')) != null) { setHidden(a, !el.checked); }
      else if (el.id === 'wImg') { W.images = el.value.split('\n').map(function (x) { return x.trim(); }).filter(Boolean); }
      else if (el.id === 'wOrder') { W.order = el.value; }
      else if (el.id === 'wPopup') { W.popup = el.value; }
      else { return; }
      preview();
      bar();
    }

    function click(e) {
      var b = e.target.closest('button');
      if (!b) { return; }
      var a;
      if (b.id === 'wShow') { W.disable = !W.disable; b.setAttribute('aria-checked', W.disable ? 'false' : 'true'); }
      else if ((a = b.getAttribute('data-tab')) != null) { tab = a; tabs(); texts(); }
      else if (b.id === 'wAddSec') { W.sections.push({ lang: tab === 'all' ? 'all' : tab, head: '', text: '' }); sections(); }
      else if ((a = b.getAttribute('data-sdel')) != null) { W.sections.splice(+a, 1); sections(); }
      else if ((a = b.getAttribute('data-up')) != null) { a = +a; W.sections.splice(a - 1, 0, W.sections.splice(a, 1)[0]); sections(); }
      else if ((a = b.getAttribute('data-down')) != null) { a = +a; W.sections.splice(a + 1, 0, W.sections.splice(a, 1)[0]); sections(); }
      else if (b.id === 'wAddLink') { W.links.push({ name: '', url: '' }); links(); }
      else if ((a = b.getAttribute('data-ldel')) != null) { W.links.splice(+a, 1); links(); }
      else { return; }
      preview();
      bar();
    }

    /* the screen as the game draws it (xUI_Welcome), with its own texts in that language */
    function preview() {
      var lang = tab !== 'all' ? tab : (WEB_TO_WELCOME[B.lang] || 'en'), U = W.ui[lang] || W.ui.en || {}, P = W.preview;
      function u(k) { return U[k] != null ? U[k] : esc(k); }
      var lo = W.local.filter(function (x) { return x.lang === lang; })[0] || {};
      var title = lo.title || W.title || P.server, msg = lo.text || W.text || P.motd;
      var v = P.values || {}, vv = function (k) { return v[k] ? esc(v[k].cur) : '-'; };
      var diffs = [u('Diff0'), u('Diff1'), u('Diff2'), u('Diff3')], lens = [u('Len0'), u('Len1'), u('Len2')];
      var showOv = !hidden('overview'), showNew = !hidden('newcomer'), showQuick = !hidden('quick');
      var r = function (k, val) { return '<div class="r"><span>' + u(k) + '</span><span>' + val + '</span></div>'; };
      var left = '';
      if (showOv) {
        left += '<div class="h">' + u('OverviewHead') + '</div>' + r('RowCycle', esc(P.cycle)) + r('RowTier', P.tier ? 'Tier ' + esc(P.tier) + ' ' + esc(P.score) : '-') +
          r('RowMM', vv('MaxMonsters')) + r('RowWSF', vv('WaveSizeFakes')) + r('RowSpawn', vv('CohortSize') + ' / ' + vv('SpawnPoll')) +
          r('RowMatch', (diffs[P.difficulty] || '-') + ' / ' + (lens[P.length] || '-')) + r('RowPlayers', P.players + ' / ' + P.maxPlayers);
      }
      if (msg) { left += '<div class="h">' + u('MotdHead') + '</div><div class="tx">' + esc(msg) + '</div>'; }
      W.sections.forEach(function (s) {
        if ((s.lang === 'all' || s.lang === lang) && (s.head || s.text)) { left += '<div class="h">' + esc(s.head) + '</div><div class="tx">' + esc(s.text) + '</div>'; }
      });
      var right = '';
      if (showNew) {
        right = '<div class="np"><div class="nh">' + u('NewHead') + '</div><div class="nt">' + u('NewText') + '</div>' +
          '<div class="gb' + (P.guide ? '' : ' dis') + '">' + u('BtnGuide') + '</div><div class="gb2"><span>' + u('BtnCommands') + '</span><span>' + u('BtnMenu') + '</span></div>' +
          '<div class="gn"><span>' + (P.guide ? u('WebNote') : u('NoGuide')) + '</span>' + (P.guide ? '<span>' + u('BtnCopyURL') + '</span>' : '') + '</div>';
        if (showQuick) {
          right += '<div class="h">' + u('QuickHead') + '</div>' + ['Quick1', 'Quick2', 'Quick3', 'Quick4'].map(function (k) {
            var q = dec(u(k)), p = q.indexOf('|');
            return '<div class="q"><span>' + esc(q.slice(0, p)) + '</span><span>' + esc(q.slice(p + 1)) + '</span></div>';
          }).join('');
        }
        right += '</div>';
      }
      var img = W.images[0];
      var hero = (!img || img === 'banner')
        ? '<div class="wave" aria-hidden="true">' + [30, 50, 42, 70, 55, 85, 64, 92, 48, 76].map(function (x) { return '<span style="height:' + x + '%"></span>'; }).join('') + '</div>'
        : (img === 'none' ? '' : '<div class="img">' + esc(img) + '</div>');
      var linkBtns = W.links.filter(function (l) { return l.url; });
      $('#wPrev', main).innerHTML = '<div class="row" style="justify-content:space-between"><h2 style="margin:0;font-size:15px">' + t('WelPreview', langName(lang)) + '</h2>' +
        (W.disable ? '<span class="chip">' + t('WelDisabledNote') + '</span>' : '') + '</div>' +
        '<div class="wg-fit"><div class="wg"><div class="top"><span class="brand">CD EVOLVED</span><span class="lb">' + W.langs.map(function (l) { return '<span class="' + (l[0] === lang ? 'on' : '') + '">' + esc(l[1]) + '</span>'; }).join('') + '</span></div>' +
        '<div class="hero">' + hero + '<div class="ttl"><div>' + esc(title) + '</div><div>' + u('Tagline') + '</div></div></div>' +
        '<div class="body' + (showNew ? '' : ' full') + '"><div class="lc">' + left + '</div>' + right + '</div>' +
        '<div class="bot"><span class="cb"><i></i>' + u('DontShow') + '</span>' +
        (linkBtns.length ? '<span class="links">' + linkBtns.map(function (l) { return '<span>' + esc(l.name || l.url) + '</span>'; }).join('') + '</span>' : '<span class="mid">' + u('Reopen') + '</span>') +
        '<span class="play">' + u('BtnPlay') + '</span></div></div></div><p class="muted" style="margin:0;font-size:12px">' + t('WelPreviewNote') + '</p>';
      fit();
    }

    /* the preview is laid out at 640px like the game panel and scaled down to its column */
    function fit() {
      var box = $('.wg-fit', main), wg = box && $('.wg', box);
      if (!wg) { return; }
      var s = Math.min(1, box.clientWidth / 640);
      wg.style.transform = 'scale(' + s + ')';
      box.style.height = Math.ceil(wg.offsetHeight * s) + 'px';
    }

    function bar() {
      var el = $('.pend');
      if (snap() === saved) { if (el) { el.remove(); } return; }
      if (!el) {
        el = h('div', { 'class': 'pend' }, '<div><div class="t"><b>' + t('WelSaveNote') + '</b></div><button class="btn" type="button" id="wUndo">' + t('Undo') + '</button><button class="btn pri" type="button" id="wSave">' + t('Save') + '</button></div>');
        document.body.appendChild(el);
        $('#wUndo').onclick = function () { W = JSON.parse(saved); el.remove(); draw(); };
        $('#wSave').onclick = save;
      }
    }

    /* KF2 reads 4096 bytes of a form: the screen goes in parts */
    function save() {
      var btn = $('#wSave'), steps = [];
      btn.disabled = true;
      steps.push({ op: 'base', disable: W.disable ? '1' : '0', ovw: hidden('overview') ? '0' : '1', 'new': hidden('newcomer') ? '0' : '1', quick: hidden('quick') ? '0' : '1',
        popup: W.popup, title: W.title, text: W.text, img: W.images.join('\n'), order: W.order });
      W.langs.forEach(function (l) { var e = W.local.filter(function (x) { return x.lang === l[0]; })[0] || {}; steps.push({ op: 'local', lang: l[0], title: e.title || '', text: e.text || '' }); });
      var secs = W.sections.filter(function (s) { return s.head || s.text; });
      steps.push({ op: 'sections', n: secs.length });
      secs.forEach(function (s, k) { steps.push({ op: 'section', k: k, lang: s.lang, head: s.head, text: s.text }); });
      var ln = { op: 'links' };
      W.links.forEach(function (l, i) { ln['n' + i] = l.name; ln['u' + i] = l.url; });
      steps.push(ln);
      var warned = false;
      steps.reduce(function (p, d) {
        return p.then(function () { return post('welcome', d, true).then(function (r) { if ((r.notes || []).some(function (n) { return n.warn; })) { warned = true; } notes(r); }); });
      }, Promise.resolve()).then(function () {
        if (!warned) { toast(t('Saved')); }
        $$('.pend').forEach(function (e) { e.remove(); });
        return load();
      }).catch(function (e) { if (btn) { btn.disabled = false; } fail(e); });
    }
  };

  /* ---------------------------------------------------------------- start */

  function showLogin() {
    clearTimeout(pollTimer);
    var path = B ? B.path : location.pathname.replace(/\/cde\/v2\/.*$/, '');
    $('#main').innerHTML = '<div class="banner"><p>' + (B ? t('LoginAgain') : 'Your WebAdmin login has ended.') + '</p><a class="btn pri" href="' + esc(path) + '/">' + (B ? t('LoginLink') : 'Log in again') + '</a></div>';
  }

  get('boot').then(function (b) {
    B = b;
    var wl = WEB_TO_WELCOME[b.lang];
    document.documentElement.lang = wl || (b.lang === 'PTB' ? 'pt-BR' : b.lang === 'THA' ? 'th' : 'en');
    renderNav();
    route();
  }).catch(function (e) {
    if (e && e.login) { showLogin(); return; }
    $('#main').innerHTML = '<div class="banner">CD Evolved WebAdmin v2: the server did not answer (' + esc(e && e.message || e) + ').</div>';
  });
})();
