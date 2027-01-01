/* WebAdmin v2 of CD Evolved (docs/WEBADMIN-V2-SPEC.md).
 *
 * A single-page app served by CD_AdminV2 at <WebAdmin>/cde/v2/.  Data comes from
 * its JSON API (api/<name>); every change goes through the server's own code
 * (the chat commands), as on the v1 pages.  The texts are the [CD_AdminV2] keys of
 * the localization files, sent by api/boot in the admin's language (HTML), with
 * some of the v1 pages ("1.<key>", function o) and of the game's own records window.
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

  /* resolves to true or false; with fieldHtml there is a text field, and it resolves to its text or false */
  function ask(html, okHtml, danger, fieldHtml) {
    return new Promise(function (done) {
      var bg = h('div', { 'class': 'dlg-bg' });
      var d = h('div', { 'class': 'dlg', role: 'dialog', 'aria-modal': 'true' },
        '<p>' + html + '</p>' + (fieldHtml ? '<label class="fld">' + fieldHtml + '<input class="in" maxlength="200"></label>' : '') + '<div class="row"><button class="btn" type="button" data-a="0">' + t('Cancel') +
        '</button><button class="btn ' + (danger ? 'danger' : 'pri') + '" type="button" data-a="1">' + okHtml + '</button></div>');
      bg.appendChild(d);
      function close(v) { bg.remove(); document.removeEventListener('keydown', key); done(v && fieldHtml ? $('input', d).value.trim() : v); }
      function key(e) { if (e.key === 'Escape') { close(false); } else if (e.key === 'Enter' && e.target.tagName === 'INPUT') { close(true); } }
      bg.onclick = function (e) { var b = e.target.closest('[data-a]'); if (b) { close(b.getAttribute('data-a') === '1'); } else if (e.target === bg) { close(false); } };
      document.addEventListener('keydown', key);
      document.body.appendChild(bg);
      $(fieldHtml ? 'input' : '[data-a="1"]', d).focus();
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
    health: '<path d="M1 8h3l2-4 3 8 2-4h4"/>',
    change: '<path d="M3 5h9l-2-2M13 11H4l2 2"/>',
    maplist: '<path d="M2 4h2M2 8h2M2 12h2M6 4h8M6 8h8M6 12h8"/>',
    kf2: '<circle cx="8" cy="8" r="2"/><path d="M8 1.5v3M8 11.5v3M1.5 8h3M11.5 8h3M3.5 3.5l2 2M10.5 10.5l2 2M12.5 3.5l-2 2M5.5 10.5l-2 2"/>',
    access: '<rect x="3" y="7" width="10" height="7" rx="1"/><path d="M5 7V5a3 3 0 016 0v2"/>',
    admins: '<path d="M8 1.5l5 2v4c0 3.5-2 5.5-5 7-3-1.5-5-3.5-5-7v-4z"/>',
    console: '<rect x="1.5" y="2.5" width="13" height="11" rx="1"/><path d="M4 6l2 2-2 2M8 10h4"/>'
  };
  var NAV = [
    { items: [['dashboard', 'NavDashboard']] },
    { g: 'NavGroupMatch', items: [['change', 'NavChange'], ['settings', 'NavSettings'], ['cycles', 'NavCycles'], ['profiles', 'NavProfiles'], ['templates', 'NavTemplates'], ['schedule', 'NavSchedule'], ['mapvote', 'NavMapVote']] },
    { g: 'NavGroupPlayers', items: [['players', 'NavPlayers'], ['chat', 'NavChat']] },
    { g: 'NavGroupRecords', items: [['records', 'NavRecords'], ['ranking', 'NavRanking']] },
    { g: 'NavGroupServer', items: [['features', 'NavFeatures'], ['welcome', 'NavWelcome'], ['services', 'NavServices'], ['health', 'NavHealth']] },
    { g: 'NavGroupKF2', items: [['kf2', 'NavKf2Set'], ['maplist', 'NavMapList'], ['access', 'NavAccess'], ['admins', 'NavAdmins'], ['console', 'NavConsole']] }
  ];
  /* what an administrator needs the right to (B.can, one of them) for a screen; the names are CD_AdminV2Server.PagesOf's,
     and the server asks for the same rights itself */
  var NEEDS = {
    dashboard: ['info'], features: ['info'], health: ['info'], settings: ['cdset'], profiles: ['cdset'], templates: ['cdset'], schedule: ['cdset'], cycles: ['cycles'], mapvote: ['mapvote'],
    players: ['players'], chat: ['chat'], records: ['records'], ranking: ['ranking'], welcome: ['cdwelcome'], services: ['translate', 'discord', 'sharing'],
    change: ['change'], maplist: ['maplist'], kf2: ['general', 'gametypes', 'mutators', 'welcome', 'actors', 'webadmin'], access: ['passwords', 'bans', 'session', 'ip'], admins: ['admins'], console: ['console']
  };
  function mayOpen(key) { return !NEEDS[key] || NEEDS[key].some(can); }
  function navTitle(key) {
    var k = 'NavDashboard';
    NAV.forEach(function (g) { g.items.forEach(function (it) { if (it[0] === key) { k = it[1]; } }); });
    return k;
  }
  function firstPage() {
    var k = '';
    NAV.forEach(function (g) { g.items.forEach(function (it) { if (!k && mayOpen(it[0])) { k = it[0]; } }); });
    return k || 'dashboard';
  }
  /* links to a screen this administrator may not open go away: a tile stays without its link, a word stays as text */
  function hideLinks(root) {
    $$('a[href^="#/"]', root).forEach(function (a) {
      if (mayOpen(a.getAttribute('href').slice(2).split('?')[0])) { return; }
      if (a.classList.contains('tile')) { a.removeAttribute('href'); }
      else if (/\b(lnk|btn|def)\b/.test(a.className)) { a.remove(); }
      else { a.replaceWith(a.textContent); }
    });
  }

  /* the reports this browser has not seen yet, beside "chat" in the menu; seen once the page shows them */
  var seenReport = '';
  try { seenReport = localStorage.getItem('cdeV2Seen') || ''; } catch (e) { }
  function navReports() {
    var el = $('#navReports'), n = ((S && S.reports) || []).filter(function (x) { return x > seenReport; }).length;
    if (!el) { return; }
    el.textContent = n;
    el.title = tx('ChUnread', n);
    el.classList.toggle('hidden', !n);
  }
  function sawReport(time) {
    if (time <= seenReport) { return; }
    seenReport = time;
    try { localStorage.setItem('cdeV2Seen', time); } catch (e) { }
    navReports();
  }

  function renderNav() {
    var nav = $('#nav'), html = '<div class="brand"><div class="tag">CD EVOLVED</div><div class="srv" id="navSrv">' + esc(B.server || 'CD Evolved') +
      '</div><div class="st"><span class="dot" id="navDot"></span><span id="navSt">' + (B.running ? '' : t('SideEnded')) + '</span></div></div>';
    NAV.forEach(function (grp) {
      if (!grp.items.some(function (it) { return mayOpen(it[0]); })) { return; }
      html += '<div class="grp">' + (grp.g ? '<div class="grp-h">' + t(grp.g) + '</div>' : '');
      grp.items.forEach(function (it) {
        if (!mayOpen(it[0])) { return; }
        html += '<a class="it" data-k="' + it[0] + '" href="#/' + it[0] + '">' +
          '<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" aria-hidden="true">' + ICO[it[0]] + '</svg>' +
          t(it[1]) + (it[0] === 'chat' ? '<span class="cnt hidden" id="navReports"></span>' : '') + '</a>';
      });
      html += '</div>';
    });
    html += '<div class="foot"><label>' + t('NavLanguage') + '<select class="in" id="navLang"><option value="auto">' + B.auto + '</option>';
    B.langs.forEach(function (l) { html += '<option value="' + esc(l[0]) + '"' + (l[0] === B.chosen ? ' selected' : '') + '>' + l[1] + '</option>'; });
    html += '</select></label><div class="row"><a href="' + esc(B.path) + '/logout">' + t('NavLogout') + '</a>' + (can('old') ? '<button type="button" id="navOld">' + t('NavOld') + '</button>' : '') + '</div></div>';
    nav.innerHTML = html;
    if ($('#navOld')) {
      $('#navOld').onclick = function () {
        ask(t('OldAsk'), t('NavOld')).then(function (ok) {
          if (!ok) { return; }
          // CD_AdminV2.UsesOldScreens reads it: from now on the login opens the old screens in this browser
          document.cookie = 'cdeui=old; path=' + (B.path || '/') + '; max-age=31536000; SameSite=Lax';
          location.href = B.old;
        });
      };
    }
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
    navReports();
    dot.className = 'dot' + (S.running ? (S.state === 'wave' ? ' on' : ' warn') : '');
    if (!S.running) { st.innerHTML = t('SideEnded'); return; }
    if (S.denied) { dot.className = 'dot'; st.textContent = S.map; return; }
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
      if (cur && cur.page.status && cur.open) { cur.page.status(s); }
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
    if (key === 'dashboard' && !mayOpen(key)) { key = firstPage(); }
    if (cur && cur.page.dirty && cur.page.dirty() && cur.key !== key) {
      if (!window.confirm(tx('LeaveWarn'))) { history.replaceState(null, '', '#/' + cur.key); return; }
    }
    if (cur && cur.page.leave) { cur.page.leave(); }
    var main = $('#main');
    main.innerHTML = '';
    $('#app').classList.remove('open');
    if (mayOpen(key)) {
      cur = { key: key, page: PAGES[key](), open: true };
      markNav(key);
      cur.page.render(main);
    } else {
      cur = { key: key, page: {}, open: false };
      markNav(key);
      noRight(main, navTitle(key));
    }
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
  function featSwitch(f, i) { return can('setnow') ? sw(featTarget(f), 'data-feat="' + i + '" aria-label="' + esc(dec(f.name)) + '"') : ''; }
  function featTarget(f) { return f.staged != null ? f.staged : f.on; }
  function toggleFeature(f) {
    return post('action', { a: 'feature', f: f.f, on: featTarget(f) ? '0' : '1' }).then(notes).then(poll).catch(fail);
  }

  /* what was changed in the game for now, beside the server's standard (CD_RoomStandard) */
  function standardHtml(s) {
    var d = s && s.standard;
    if (!d || !d.changes.length) { return ''; }
    return '<div class="warns std"><div class="hd"><span>' + t('StdHead', d.changes.length) + '</span>' + (can('setnow') ? '<span class="row"><button class="btn sm" type="button" data-std="back">' + t('StdBack') +
      '</button><button class="btn sm" type="button" data-std="save">' + t('StdSave') + '</button></span>' : '') + '</div><p>' + t(d.on ? 'StdSub' : 'StdSubOff') + '</p><ul>' +
      d.changes.map(function (c) { return '<li><b class="mono">' + esc(c.key) + '</b> <span class="mono">' + esc(c.now) + '</span> <span class="muted">' + t('StdWas', c.std) + '</span></li>'; }).join('') + '</ul></div>';
  }
  document.addEventListener('click', function (e) {
    var b = e.target.closest('[data-std]');
    if (!b) { return; }
    var save = b.getAttribute('data-std') === 'save';
    ask(t(save ? 'StdSaveConfirm' : 'StdBackConfirm'), t(save ? 'StdSave' : 'StdBack')).then(function (ok) {
      if (!ok) { return; }
      post('action', { a: save ? 'stdsave' : 'stdback' }).then(notes).then(poll).then(function () { if (cur && cur.page.reload) { cur.page.reload(); } }).catch(fail);
    });
  });

  /* ================================================================ dashboard */

  PAGES.dashboard = function () {
    var main, actsKey = '';
    return {
      render: function (m) {
        main = m;
        m.innerHTML = head('NavDashboard', '<span id="dSub">&nbsp;</span>', liveHtml()) +
          '<div id="dStd"></div><div id="dWarn"></div><div class="tiles" id="dTiles"></div><div class="cols"><div class="col">' +
          '<section class="card"><div class="hd"><h2>' + t('CardPlayers') + ' <span class="n" id="dPn"></span></h2><a class="lnk" href="#/players">' + t('SeeAll') + '</a></div><div id="dPlayers"></div></section>' +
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
        $('#dStd', main).innerHTML = standardHtml(s);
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
      html += '<a class="tile" href="#/players"><span class="lb">' + t('TilePlayers') + '</span><span class="vl">' + pin.length + ' <span class="muted" style="font-size:16px">/ ' + s.maxPlayers + '</span></span><span class="sb">' + t('TilePlayersSub', alive, spec) + '</span></a>';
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
      if (can('tier')) { html += '<div class="act"><span class="k">' + t('ActRandom') + '</span><span class="row"><select class="in" id="dTier" style="height:28px"><option>S</option><option selected>A</option><option>B</option><option>C</option><option>D</option></select>' +
        '<button class="btn sm" type="button" data-act="tier">' + t('ActPick') + '</button></span></div>'; }
      if (can('setnow')) { html += '<div class="act"><span class="k">' + t('ActProfile') + '</span><span class="row">' + (s.profiles.length
        ? '<select class="in" id="dProf" style="height:28px">' + s.profiles.map(function (n, i) { return '<option value="' + i + '">' + esc(n) + '</option>'; }).join('') + '</select><button class="btn sm" type="button" data-act="profile">' + t('ActApply') + '</button>'
        : '<span class="muted" style="font-size:12px">' + t('NoProfiles') + '</span>') + '</span></div>'; }
      $('#dActs', main).innerHTML = html;
    }

    function features(s) {
      $('#dFeat', main).innerHTML = s.features.slice(0, 5).map(function (f, i) {
        return '<div class="frow"><div class="nm"><b>' + f.name + '</b></div><div class="rt">' + (!can('setnow') || f.staged != null && f.staged !== f.on ? featState(f) : '') + featSwitch(f, i) + '</div></div>';
      }).join('');
    }

    function history(s) {
      if (!s.history.length) { $('#dHist', main).innerHTML = '<div class="empty">' + t('NoChanges') + '</div>'; return; }
      $('#dHist', main).innerHTML = s.history.slice(0, 3).map(function (x, i) {
        return '<div class="h"><div class="t"><div><b class="mono">' + esc(x.setting) + '</b> <span class="muted">' + esc(x.before) + ' \u2192</span> ' + esc(x.after) + '</div><div class="m">' + esc(x.when) + ' \u30fb ' + esc(x.who) + '</div></div>' +
          (i === 0 && canRestore(x.setting) ? '<button class="btn sm" type="button" data-undo="' + x.n + '">' + t('Undo') + '</button>' : '') + '</div>';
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
    ['CatPlayers', 'tradertime autopause enablereadysystem startingweapontier startwithfullammo startwithfullarmor startwithfullgrenade countheadshotsperpellet sharestats matchendresults standardwhenempty rejoinrestore rejoinholdminutes allowedperks'],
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
      status: function (s) { var el = main && $('#sStd', main); if (el) { el.innerHTML = standardHtml(s); } },
      reload: function () { load(); },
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
      main.innerHTML = head('NavSettings', t('SetSub'), '<button class="btn" type="button" id="sAllDef">' + t('AllDefault') + '</button>') + '<div id="sStd">' + standardHtml(S) + '</div>' +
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
      if (s.std != null && !same(s.next, s.std)) { out += '<span class="chip out">' + t('StdWas', shownVal(s, s.std)) + '</span>'; }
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
        '<div class="cols"><section class="card"><div class="tbl-w"><table class="tbl cyc"><thead><tr><th>' + t('ColTier') + '</th><th>' + t('ColCycle') + '</th><th>' + t('ColScore') + '</th><th class="num">' + t('ColLarge') +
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
            (f.kind === 0 ? '<div class="ds" style="font-size:12px">' + t('FeatRoomNote') + '</div>' : '') + '</div><div class="rt">' + featState(f) + featSwitch(f, i) + '</div></div>';
        }).join('');
      }
    };
  };

  /* ================================================================ families and templates (CD_Templates, #61, #74) */

  // history rows that are no setting of the settings page: they are changed on their own page
  var NO_RESTORE = ['Schedule', 'ServerFamily', 'PublishedTemplates', 'DefaultTemplate', 'CustomMixes', 'EnabledFeatures', 'ChatTranslation', 'MaxUpgrade', 'DisableCDRecordOnline',
    'DisableCustomPostGameMenu', 'DisableCustomStarts', 'RequireLv25', 'AntiOvercap', 'PerkRestrictions', 'SkillRestrictions', 'WeaponRestrictions'];
  function canRestore(setting) { return can('setnow') && NO_RESTORE.indexOf(setting) < 0 && setting.indexOf('Standard.') !== 0; }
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
              '</td><td>' + (!canRestore(x.setting) ? '' : '<button class="btn sm" type="button" data-restore="' + x.n + '">' + t('Restore') + '</button>') + '</td></tr>';
          }).join('') + '</tbody></table></div>' : '<div class="empty">' + t('NoChanges') + '</div>';
      }
    };
  };

  /* ================================================================ welcome screen */

  var WEB_TO_WELCOME = { INT: 'en', JPN: 'ja', CHN: 'zh-CN', CHT: 'zh-TW', KOR: 'ko', RUS: 'ru', PTB: 'pt-BR', FRA: 'fr', ITA: 'it', DEU: 'de', ESN: 'es', POL: 'pl' };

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
        blk('difficulty', 'WelBlkDifficulty') + blk('overview', 'WelBlkOverview') + blk('newcomer', 'WelBlkNewcomer') + blk('quick', 'WelBlkQuick') + '</div>' +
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
      var left = '', showDiff = !hidden('difficulty') && P.mm > 0;
      if (showDiff) {
        var lv = -1;
        P.mmFrom.forEach(function (x, i) { if (P.mm >= x) { lv = i; } });
        left += '<div class="h">' + u('DiffHead') + '</div><div class="r"><span>' + u(P.mmPlayers === 1 ? 'DiffGuide1' : 'DiffGuide').replace('%n', P.mmPlayers) + '</span><span>' + u('DiffNow').replace('%m', P.mm) + '</span></div>' +
          '<div class="lv">' + P.mmFrom.map(function (x, i) { return '<span class="' + (i === lv ? 'on' : '') + '">' + u('DiffLv' + i) + ' ' + x + '</span>'; }).join('') + '</div>' +
          '<div>' + u('DiffHow').replace('%c', '!cdmm ' + P.mmFrom[lv === 2 ? 1 : 2]) + '</div>' + (P.back ? '<div class="dn">' + u('DiffBack') + '</div>' : '') + '<div class="dn">' + u('DiffNote') + '</div>';
      }
      if (showOv) {
        left += '<div class="h">' + u('OverviewHead') + '</div>' + r('RowCycle', esc(P.cycle)) + r('RowTier', P.tier ? 'Tier ' + esc(P.tier) + ' ' + esc(P.score) : '-') +
          (showDiff ? '' : r('RowMM', vv('MaxMonsters'))) + r('RowWSF', vv('WaveSizeFakes')) + r('RowSpawn', vv('CohortSize') + ' / ' + vv('SpawnPoll')) +
          r('RowMatch', (diffs[P.difficulty] || '-') + ' / ' + (lens[P.length] || '-')) + r('RowPlayers', P.players + ' / ' + P.maxPlayers);
      }
      if (msg) { left += '<div class="h">' + u('MotdHead') + '</div><div class="tx">' + esc(msg) + '</div>'; }
      W.sections.forEach(function (s) {
        if ((s.lang === 'all' || s.lang === lang) && (s.head || s.text)) { left += '<div class="h">' + esc(s.head) + '</div><div class="tx">' + esc(s.text) + '</div>'; }
      });
      var right = '';
      if (showNew) {
        right = '<div class="np"><div class="nh">' + u('NewHead') + '</div><div class="nt">' + u('NewText') + '</div>' +
          '<div class="gb' + (P.guide ? '' : ' dis') + '">' + u('BtnGuide') + '</div><div class="gb2"><span>' + u('BtnCommands') + '</span><span>' + u('BtnMenu') + '</span><span>' + u('BtnRecords') + '</span></div>' +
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
        (linkBtns.length ? '<span class="links">' + linkBtns.map(function (l) { return '<span>' + esc(l.name || l.url) + '</span>'; }).join('') + '</span>' : '<span class="mid">' + (showNew && showQuick ? '' : u('Reopen')) + '</span>') +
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
      steps.push({ op: 'base', disable: W.disable ? '1' : '0', ovw: hidden('overview') ? '0' : '1', 'new': hidden('newcomer') ? '0' : '1', quick: hidden('quick') ? '0' : '1', diff: hidden('difficulty') ? '0' : '1',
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

  /* ================================================================ shared by the lists of matches, runs, players and chat */

  /* a text of the v1 pages or of the game ([xVoteWebApp]): its values are %s, %n... */
  function o(k, values) {
    var s = B.t['1.' + k];
    if (s == null) { return esc(k); }
    Object.keys(values || {}).forEach(function (p) { s = s.split(p).join(esc(values[p])); });
    return s;
  }
  function ox(k, values) { return dec(o(k, values)); }
  function names(k) { return ox(k).split(','); }
  function diffName(d) { return d >= 0 && names('DifficultyNames')[d] || '-'; }
  function lenName(l) { return names('LengthNames')[l] || '-'; }

  /* the reasons a run is off the ranking (CD_Leaderboard.OffReasons), "" when it is ranked */
  function offText(off) {
    return String(off || '').split(',').filter(function (x) { return x && x !== 'cond'; }).map(function (x) { return t('L.Off_' + x); }).join(', ');
  }

  /* the Steam profile number: from "0x0110..." (chat log), or from the short number of the records */
  function steam64(id) {
    try {
      if (/^0x[0-9a-f]+$/i.test(id)) { return BigInt(id).toString(); }
      if (/^-?\d+$/.test(id) && +id !== 0) { return (BigInt('76561197960265728') + BigInt((+id) >>> 0)).toString(); }
    } catch (e) { }
    return '';
  }
  function steamLink(id, text) {
    var n = steam64(id), label = text == null ? n : text;
    return n ? '<a href="https://steamcommunity.com/profiles/' + n + '" target="_blank" rel="noopener noreferrer" title="' + n + '">' + esc(label) + '</a>' : esc(text == null ? id : text);
  }

  function csv(name, rows) {
    var text = rows.map(function (r) {
      return r.map(function (v) {
        v = String(v == null ? '' : v);
        if (/^[=+\-@]/.test(v) && !/^-?[\d.]+$/.test(v)) { v = "'" + v; }   // a name is no formula of the spreadsheet
        return '"' + v.split('"').join('""') + '"';
      }).join(',');
    }).join('\r\n');
    var a = h('a', { download: name });
    a.href = URL.createObjectURL(new Blob(['\ufeff' + text], { type: 'text/csv' }));
    document.body.appendChild(a);
    a.click();
    a.remove();
  }

  /* "2026/12/16 - 00:50:35" */
  function when(s) {
    var m = /^(\d+)\/(\d+)\/(\d+) - (\d+):(\d+):(\d+)/.exec(s);
    return m ? new Date(+m[1], m[2] - 1, +m[3], +m[4], +m[5], +m[6]).getTime() : 0;
  }
  function options(list, v) {
    return list.map(function (x) { return '<option value="' + esc(x[0]) + '"' + (String(x[0]) === String(v) ? ' selected' : '') + '>' + x[1] + '</option>'; }).join('');
  }
  function distinct(rows, k) {
    var seen = {};
    rows.forEach(function (r) { seen[r[k]] = true; });
    return Object.keys(seen).sort();
  }

  /* ================================================================ matches and cleared runs */

  PAGES.records = function () {
    var main, view = 'matches', F = { q: '', map: '', cycle: '', days: 0, res: '' }, open = -1, busy = false, gone = false;
    var D = { matches: null, clears: null }, info = null;

    function match(f) {   // the fields of a line of CD_MatchLog, as its Line() gives them
      // n: the players in the server when the match ended, who come first in the team ("5+" in a line of
      // before 0.12.1: at least 5, it cannot tell for the others). The rest left before the end.
      var n = parseInt(f[12], 10) || 0, sure = !/\+$/.test(f[12] || '');
      return {
        time: f[1], map: f[2], cycle: f[3], res: f[4], wave: +f[5], max: +f[6], len: +f[7], diff: +f[8], mm: f[9], wsf: f[10], secs: +f[11], n: n, nText: f[12] || '0', deaths: +f[13], board: f[14], off: f[15] || '',
        score: +f[16] >= 0 && f[16] !== '' ? f[16] : '', tier: f[17] || '', hpf: f[18] || '',
        team: f.slice(19).filter(Boolean).map(function (p, i) {
          var c = p.split(',');
          return { id: c[0], perk: c[1], kills: +c[2], deaths: +c[3], dmg: +c[4], taken: +c[5], heal: +c[6], large: +c[7], shots: +c[8], hits: +c[9], heads: +c[10], name: c.slice(11).join(','), gone: sure && i >= n && f[4] !== 'A' };   // "everyone left" says it for all
        })
      };
    }
    function clear(line) {   // CD_Survival.CDRecord: time|map|cycle|MM|settings|"ID : Perk : Name"|...|#extra
      var f = line.split('|');
      return {
        time: f[0], map: f[1], cycle: f[2], mm: f[3], opts: (f[4] || '').split('?').filter(Boolean),
        team: f.slice(5).filter(function (x) { return x && x.charAt(0) !== '#'; }).map(function (x) { var p = x.split(' : '); return { id: p[0], perk: p[1] || '', name: p.slice(2).join(' : ') || p[0] }; })
      };
    }
    function load(more) {
      var v = view, from = more && D[v] ? D[v].rows.length : 0;
      busy = true;
      return get('records?view=' + v + '&from=' + from).then(function (d) {
        busy = false;
        if (gone) { return; }
        if (!d.running) { main.innerHTML = head('NavRecords'); notRunning(main); return; }
        info = d;
        var rows = d.rows.map(v === 'matches' ? match : clear);
        D[v] = { total: d.total, read: from + d.rows.length, rows: (from ? D[v].rows : []).concat(rows) };
        draw();
      }).catch(function (e) { busy = false; fail(e); });
    }
    function loadAll() {
      var d = D[view];
      if (d && d.rows.length < d.total && !gone) { var n = d.rows.length; return load(true).then(function () { return D[view].rows.length > n ? loadAll() : null; }); }
      return Promise.resolve();
    }
    function shown() {
      var since = F.days ? Date.now() - F.days * 864e5 : 0, q = F.q.toLowerCase();
      return D[view].rows.filter(function (r) {
        return (!F.map || r.map === F.map) && (!F.cycle || r.cycle === F.cycle) && (!since || when(r.time) >= since) && (view === 'clears' || !F.res || r.res === F.res) &&
          (!q || (r.map + ' ' + r.cycle + ' ' + r.time + ' ' + r.team.map(function (p) { return p.name + ' ' + p.id + ' ' + steam64(p.id); }).join(' ')).toLowerCase().indexOf(q) >= 0);
      });
    }
    function res(r) { return '<span class="chip' + (r.res === 'W' ? ' pos' : r.res === 'L' ? ' bad' : '') + '">' + t(r.res === 'W' ? 'K.WonText' : r.res === 'L' ? 'K.LostText' : 'K.LeftText') + '</span>'; }
    function set(r) { return '<span class="mono">MM ' + esc(r.mm) + ' \u00b7 WSF ' + esc(r.wsf) + (r.hpf !== '' ? ' \u00b7 HPF ' + esc(r.hpf) : '') + '</span><div class="csub">' + esc(diffName(r.diff)) + ' / ' + esc(lenName(r.len)) + '</div>'; }
    function chips(team) { return team.map(function (p) { return '<span class="chip nm">' + steamLink(p.id, p.name) + (p.perk ? ' <span class="muted">' + esc(p.perk) + '</span>' : '') + '</span>'; }).join(' '); }
    function pct(a, b) { return b ? Math.round(100 * a / b) + '%' : '-'; }
    // "6 at the clear (11 took part in all, some left early)"; a player who left and came back counts once
    function people(r) {
      var s = r.res === 'A' ? '' : t(r.res === 'W' ? 'K.AtClearText' : 'K.AtEndText', r.nText);
      return r.team.length > r.n || r.res === 'A' ? s + (s ? ' (' : '') + t('K.JoinedText', r.team.length) + (s ? ')' : '') : s;
    }
    function teamChips(r) {
      var gone = r.team.filter(function (p) { return p.gone; });
      return chips(r.team.filter(function (p) { return !p.gone; })) + (gone.length ? ' <span class="chip out" title="' + esc(gone.map(function (p) { return p.name; }).join(', ')) + '">' +
        t('K.LeftEarlyText') + ' ' + gone.length + '</span>' : '');
    }
    function detail(r) {
      var why = offText(r.off);
      return '<tr class="det"><td colspan="8"><div class="col" style="gap:8px"><div class="row">' + (r.score !== '' ? tierBadge(r.tier) + '<span>' + t('ColScore') + ' ' + esc(r.score) + '</span>' : '') +
        '<span>' + people(r) + '</span>' +
        '<span class="muted">' + t('K.ColTime') + ' ' + clock(r.secs) + '</span>' + (r.board ? '<span class="chip">' + esc(r.board) + '</span>' : '') + (why ? '<span class="chip out">' + t('L.NotRankedText') + ' ' + why + '</span>' : '') + '</div>' +
        '<table class="tbl"><thead><tr><th>' + t('ColName') + '</th><th>' + t('ColPerk') + '</th><th class="num">' + t('ColKills') + '</th><th class="num">' + t('RecLarge') + '</th><th class="num">' + t('ColDeaths') + '</th><th class="num">' + t('RecDamage') +
        '</th><th class="num">' + t('RecTaken') + '</th><th class="num">' + t('RecHeal') + '</th><th class="num">' + t('RecAcc') + '</th><th class="num">' + t('RecHead') + '</th></tr></thead><tbody>' +
        r.team.map(function (p) {
          return '<tr><td>' + steamLink(p.id, p.name) + (p.gone ? ' <span class="chip out">' + t('K.LeftEarlyText') + '</span>' : '') + '</td><td>' + esc(p.perk) + '</td><td class="num">' + p.kills + '</td><td class="num">' + p.large + '</td><td class="num">' + p.deaths + '</td><td class="num">' + p.dmg +
            '</td><td class="num">' + p.taken + '</td><td class="num">' + p.heal + '</td><td class="num">' + pct(p.hits, p.shots) + '</td><td class="num">' + pct(p.heads, p.hits) + '</td></tr>';
        }).join('') + '</tbody></table></div></td></tr>';
    }
    function rows() {
      var list = shown(), d = D[view], html;
      $('#rCount', main).innerHTML = t('RecCount', list.length, d.total);
      $('#rMore', main).classList.toggle('hidden', d.rows.length >= d.total);
      if (view === 'matches') {
        html = '<thead><tr><th>' + t('K.ColDate') + '</th><th>' + t('K.ColResult') + '</th><th class="num">' + t('TileWave') + '</th><th>' + t('K.ColMap') + '</th><th>' + t('ColCycle') + '</th><th>' + t('K.ColSettings') + '</th><th class="num">' + t('ColDeaths') +
          '</th><th>' + t('K.ColTeam') + '</th></tr></thead><tbody>' + list.map(function (r) {
            var i = d.rows.indexOf(r);
            return '<tr class="click' + (i === open ? ' sel' : '') + '" data-i="' + i + '"><td class="mono nw">' + esc(r.time) + '</td><td>' + res(r) + '</td><td class="num nw">' + r.wave + ' / ' + r.max + '</td><td class="nw">' + esc(r.map) + '</td><td class="cname">' + esc(r.cycle) +
              '</td><td class="nw">' + set(r) + '</td><td class="num">' + r.deaths + '</td><td>' + teamChips(r) + '</td></tr>' + (i === open ? detail(r) : '');
          }).join('');
      } else {
        html = '<thead><tr><th>' + t('K.ColDate') + '</th><th>' + t('K.ColMap') + '</th><th>' + t('ColCycle') + '</th><th class="num">MM</th><th>' + o('ColOther') + '</th><th>' + t('K.ColTeam') + '</th></tr></thead><tbody>' + list.map(function (r) {
          return '<tr><td class="mono nw">' + esc(r.time) + '</td><td class="nw">' + esc(r.map) + '</td><td class="cname">' + esc(r.cycle) + '</td><td class="num">' + esc(r.mm) + '</td><td><div class="chips">' +
            (r.opts.map(function (x) { return '<span class="chip mono">' + esc(x) + '</span>'; }).join(' ') || '<span class="muted">' + o('DefaultSettingsText') + '</span>') + '</div></td><td>' + chips(r.team) + '</td></tr>';
        }).join('');
      }
      $('#rTbl', main).innerHTML = html + (list.length ? '' : '<tr><td colspan="8"><div class="empty">' + (d.total ? t('RecNoMatch') : t('K.NoneText')) + '</div></td></tr>') + '</tbody>';
    }
    function marks() {
      return info.marks.map(function (m) {
        return '<div class="frow"><div><div class="nm"><b>' + t('R.Kind_' + m.kind) + '</b></div><div class="ds">' + (m.from ? t('R.FromText') + ' ' + esc(m.from) + ' (' + esc(m.by) + ')' : t('R.AllText')) + '</div></div><div class="rt">' + (m.kind === 'ranking' && !can('newranking') ? '' :
          (m.from ? '<button class="btn sm" type="button" data-back="' + esc(m.kind) + '">' + t('RecBack') + '</button>' : '') + '<button class="btn sm" type="button" data-again="' + esc(m.kind) + '">' + t('RecAgain') + '</button>') + '</div></div>';
      }).join('');
    }
    function draw() {
      var d = D[view];
      main.innerHTML = head('NavRecords', t('RecSub'), can('statspage') ? '<a class="btn" href="' + esc(B.stats) + '" target="_blank" rel="noopener">' + t('RecStats') + '</a>' : '') +
        '<div class="tabs" id="rTabs"><button type="button" data-v="matches" class="' + (view === 'matches' ? 'on' : '') + '">' + t('K.ViewNames[0]') + '</button><button type="button" data-v="clears" class="' + (view === 'clears' ? 'on' : '') + '">' + t('RecClears') + '</button></div>' +
        '<div class="toolbar"><input class="in" type="search" id="rFind" placeholder="' + esc(ox('FilterRecordsPlaceholder')) + '" value="' + esc(F.q) + '">' +
        '<select class="in" data-f="map" aria-label="' + esc(tx('K.ColMap')) + '">' + options([['', t('RecAnyMap')]].concat(distinct(d.rows, 'map').map(function (x) { return [x, esc(x)]; })), F.map) + '</select>' +
        '<select class="in" data-f="cycle" aria-label="' + esc(tx('ColCycle')) + '">' + options([['', t('RecAnyCycle')]].concat(distinct(d.rows, 'cycle').map(function (x) { return [x, esc(x)]; })), F.cycle) + '</select>' +
        '<select class="in" data-f="days" aria-label="' + esc(tx('RecAnyTime')) + '">' + options([[0, t('RecAnyTime')], [7, t('RecDays', 7)], [30, t('RecDays', 30)], [90, t('RecDays', 90)]], F.days) + '</select>' +
        (view === 'matches' ? '<select class="in" data-f="res" aria-label="' + esc(tx('K.ColResult')) + '">' + options([['', t('RecAnyResult')], ['W', t('K.WonText')], ['L', t('K.LostText')], ['A', t('K.LeftText')]], F.res) + '</select>' : '') +
        '<span class="muted" id="rCount"></span><button class="btn sm" type="button" id="rCsv">' + o('ExportCsvText') + '</button></div>' +
        '<section class="card"><div class="tbl-w"><table class="tbl rec" id="rTbl"></table></div><div class="row" id="rMore"><button class="btn sm" type="button" data-more="1">' + t('RecMore') + '</button><button class="btn sm ghost" type="button" data-more="all">' + t('RecMoreAll') + '</button></div></section>' +
        '<div class="cols" style="margin-top:16px"><section class="card"><div class="hd"><h2>' + t('RecResetHead') + '</h2></div><p class="muted" style="margin:0">' + t('R.Head') + '</p><div>' + marks() + '</div></section>' +
        (info.matchEnd && can('cdset') ? '<section class="card"><div class="hd"><h2>' + t('MerHead') + '</h2></div><p class="muted" style="margin:0">' + t('MerHelp') + '</p><select class="in" id="rEnd">' +
          options(['victory', 'defeat', 'both', 'off'].map(function (x) { return [x, t('Mer_' + x)]; }), info.matchEnd.v) + '</select></section>' : '') + '</div>';
      rows();
      $('#rFind', main).oninput = function () { F.q = this.value; open = -1; rows(); };
    }
    function save() {
      var list = shown(), head_;
      if (view === 'matches') {
        head_ = ['time', 'result', 'wave', 'last wave', 'map', 'cycle', 'MM', 'WSF', 'HP fakes', 'difficulty', 'length', 'wave seconds', 'deaths', 'score', 'tier', 'off the ranking', 'players at the end', 'players in all', 'team'];
        csv('cd-matches.csv', [head_].concat(list.map(function (r) {
          return [r.time, { W: 'won', L: 'lost', A: 'left' }[r.res] || r.res, r.wave, r.max, r.map, r.cycle, r.mm, r.wsf, r.hpf, diffName(r.diff), lenName(r.len), r.secs, r.deaths, r.score, r.tier, r.off, r.nText, r.team.length,
            r.team.map(function (p) { return p.name + ' (' + p.perk + ') ' + steam64(p.id) + (p.gone ? ' [left early]' : ''); }).join('; ')];
        })));
      } else {
        csv('cd-records.csv', [['time', 'map', 'cycle', 'MM', 'settings', 'team']].concat(list.map(function (r) {
          return [r.time, r.map, r.cycle, r.mm, r.opts.join('?'), r.team.map(function (p) { return p.name + ' (' + p.perk + ') ' + steam64(p.id); }).join('; ')];
        })));
      }
    }
    return {
      leave: function () { gone = true; },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavRecords', t('RecSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.onclick = function (e) {
          var b = e.target.closest('button'), r, k, again;
          if (!info || busy || e.target.closest('a')) { return; }
          if (!b) {
            r = e.target.closest('tr[data-i]');
            if (r) { open = open === +r.getAttribute('data-i') ? -1 : +r.getAttribute('data-i'); rows(); }
            return;
          }
          if (b.hasAttribute('data-v')) {
            view = b.getAttribute('data-v'); open = -1; F.map = F.cycle = '';
            if (D[view]) { draw(); } else { load(); }
          } else if (b.id === 'rCsv') { loadAll().then(function () { if (!gone) { save(); } }); }
          else if (b.hasAttribute('data-more')) { b.disabled = true; if (b.getAttribute('data-more') === 'all') { loadAll(); } else { load(true); } }
          else if (b.hasAttribute('data-again') || b.hasAttribute('data-back')) {
            again = b.hasAttribute('data-again');
            k = b.getAttribute(again ? 'data-again' : 'data-back');
            ask('<b>' + t('R.Kind_' + k) + '</b><br>' + t(again ? 'RecAgainAsk' : 'RecBackAsk'), t(again ? 'RecAgain' : 'RecBack')).then(function (ok) {
              if (ok) { post('records', { op: again ? 'again' : 'back', kind: k }).then(notes).then(function () { D = { matches: null, clears: null }; return load(); }).catch(fail); }
            });
          }
        };
        m.onchange = function (e) {
          var k = e.target.getAttribute('data-f'), data;
          if (k) { F[k] = k === 'days' ? +e.target.value : e.target.value; open = -1; rows(); }
          else if (e.target.id === 'rEnd') {
            data = { op: 'apply' };
            data['o' + info.matchEnd.i] = info.matchEnd.v;
            data['v' + info.matchEnd.i] = e.target.value;
            info.matchEnd.v = e.target.value;
            post('settings', data).then(notes).catch(fail);
          }
        };
        load();
      }
    };
  };

  /* ================================================================ ranking */

  PAGES.ranking = function () {
    var main, R = [], now = null, tab = 'hard', board = null, group = null, q = '', gone = false, timer = null;

    function load() {
      return get('ranking?from=' + R.length).then(function (d) {
        if (gone) { return; }
        if (!d.running) { main.innerHTML = head('NavRanking'); notRunning(main); return; }
        if (d.off) { main.innerHTML = head('NavRanking') + '<div class="banner">' + t('K.OffText') + '</div>'; return; }
        if (d.from !== R.length) { return; }
        if (!d.ready) { R = []; timer = setTimeout(load, 500); return; }   // the server is still reading its records
        R = R.concat(d.rows);
        now = d.now;
        if (R.length < d.total && d.rows.length) { return load(); }
        draw();
      });
    }
    // runs that are ranked against each other (CD_Leaderboard.SameSettings)
    function key(r) { return JSON.stringify([!!r.rule2, r.cycle.toLowerCase(), r.mm, r.wsf, r.diff, r.len, r.board].concat(r.rule2 ? [r.cs, r.key] : [])); }
    function nowKey() { return key({ rule2: true, cycle: now.cycle, mm: now.mm, wsf: now.wsf, diff: now.diff, len: now.len, board: now.board, cs: now.cs, key: now.key }); }
    function byTime(a, b) { return a.time - b.time || a.rec - b.rec; }
    function byScore(a, b) { return b.score - a.score || a.time - b.time || a.rec - b.rec; }
    function boards() { var l = distinct(R.filter(function (r) { return r.ranked; }), 'board'); if (l.indexOf('') < 0) { l.unshift(''); } return l; }
    function groups() {
      var g = {}, list = [], labels = {};
      R.forEach(function (r) {
        var k;
        if (!r.ranked || r.time < 0) { return; }
        k = key(r);
        if (!g[k]) { g[k] = { k: k, r: r, n: 0, last: 0 }; list.push(g[k]); }
        g[k].n++;
        g[k].last = Math.max(g[k].last, r.rec);
      });
      list.sort(function (a, b) { return b.last - a.last; });
      list.forEach(function (x) {
        var r = x.r, l = r.cycle + ' / MM ' + r.mm + (r.hpf >= 0 ? ' HPF ' + r.hpf : '') + ' / WSF ' + r.wsf + ' / ' + diffName(r.diff) + ' / ' + lenName(r.len) + (r.board ? ' / ' + r.board : '') + (r.rule2 ? '' : ' ' + tx('L.OldRuleMark'));
        labels[l] = (labels[l] || 0) + 1;
        x.label = l + (labels[l] > 1 ? ' #' + labels[l] : '') + ' (' + x.n + ')';
      });
      return list;
    }
    function table(list) {
      var off = tab === 'off', time = '<th class="num">' + o('ColWaveTime') + '</th>', score = '<th class="num">' + t('ColScore') + '</th><th>' + t('ColTier') + '</th>';
      if (q) { list = list.filter(function (x) { return (x.r.cycle + ' ' + x.r.map + ' ' + x.r.team).toLowerCase().indexOf(q.toLowerCase()) >= 0; }); }
      if (!list.length) { return '<div class="empty">' + (q ? t('RecNoMatch') : tab === 'off' ? t('K.NoneText') : o('NoRankedText')) + '</div>'; }
      return '<div class="tbl-w"><table class="tbl rank"><thead><tr>' + (off ? '' : '<th class="num">' + o('ColRank') + '</th>') + (tab === 'fast' ? time + score : score + time) + '<th>' + t('ColCycle') + '</th><th class="num">MM</th><th class="num">WSF</th><th>' + o('ColDifficulty') +
        '</th><th class="num">' + t('ColDeaths') + '</th><th>' + t('K.ColTeam') + '</th><th>' + t('K.ColMap') + '</th><th>' + t('K.ColDate') + '</th>' + (off ? '<th>' + t('K.ColWhy') + '</th>' : '') + '</tr></thead><tbody>' +
        list.slice(0, 200).map(function (x) {
          var r = x.r, tm = '<td class="num mono">' + esc(r.clock) + '</td>', sc = '<td class="num">' + (r.scoreText || '-') + '</td><td>' + tierBadge(r.tier) + '</td>';
          return '<tr' + (!off && x.n <= 3 ? ' class="top' + x.n + '"' : '') + '>' + (off ? '' : '<td class="num pl">' + x.n + '</td>') + (tab === 'fast' ? tm + sc : sc + tm) + '<td class="cname">' + esc(r.cycle) + '</td><td class="num"' + (r.mmby ? ' title="' + esc(r.mmby) + '"' : '') + '>' + r.mm +
            '<div class="csub">' + r.players + 'P' + (r.hpf >= 0 ? ' HPF ' + r.hpf : '') + '</div></td><td class="num">' + r.wsf + '</td><td class="nw">' + esc(diffName(r.diff)) + '<div class="csub">' + esc(lenName(r.len)) + '</div></td><td class="num">' + (r.deaths >= 0 ? r.deaths : '-') +
            '</td><td>' + r.team.split('), ').map(function (p, i, a) { return '<span class="chip nm">' + esc(p + (i < a.length - 1 ? ')' : '')) + '</span>'; }).join(' ') + '</td><td class="nw">' + esc(r.map) + '</td><td class="mono">' + esc(r.when) + '</td>' +
            (off ? '<td>' + (offText(r.off) || (r.retries < 0 ? t('L.Off_unsure') : t(r.retries > 0 ? 'L.Off_retry' : 'L.Off_mode'))) + '</td>' : '') + '</tr>';
        }).join('') + '</tbody></table></div>';
    }
    function list() {
      var l = R.filter(function (r) { return tab === 'off' ? !r.ranked : r.ranked && (tab === 'hard' ? r.score >= 0 && r.board === board : r.time >= 0 && key(r) === group); });
      l.sort(tab === 'off' ? function (a, b) { return b.rec - a.rec; } : tab === 'hard' ? byScore : byTime);
      $('#kList', main).innerHTML = table(l.map(function (r, i) { return { r: r, n: i + 1 }; }));
    }
    function draw() {
      var bs = boards(), gs = groups(), off = R.filter(function (r) { return !r.ranked; }).length, cur_ = nowKey();
      if (board == null || bs.indexOf(board) < 0) { board = bs.indexOf(now.board) >= 0 ? now.board : ''; }
      if (!gs.some(function (g) { return g.k === group; })) { group = gs.some(function (g) { return g.k === cur_; }) ? cur_ : (gs[0] || {}).k; }
      main.innerHTML = head('NavRanking', t('RankSub')) + '<div class="tabs"><button type="button" data-t="hard" class="' + (tab === 'hard' ? 'on' : '') + '">' + o('HardHeading') + '</button><button type="button" data-t="fast" class="' + (tab === 'fast' ? 'on' : '') + '">' + o('FastHeading') +
        '</button><button type="button" data-t="off" class="' + (tab === 'off' ? 'on' : '') + '">' + t('K.ViewNames[4]') + '<span class="n">' + off + '</span></button></div><div class="toolbar"><input class="in" type="search" id="kFind" placeholder="' + esc(ox('FilterRecordsPlaceholder')) + '" value="' + esc(q) + '">' +
        (tab === 'hard' && bs.length > 1 ? '<select class="in" id="kBoard" aria-label="' + esc(tx('RankBoard')) + '">' + options(bs.map(function (b) { return [b, b ? esc(b) : 'Classic']; }), board) + '</select>' : '') +
        (tab === 'fast' && gs.length ? '<select class="in" id="kGroup" style="max-width:100%" aria-label="' + esc(ox('SettingsGroupLabel')) + '">' + options(gs.map(function (g) { return [g.k, esc(g.label) + (g.k === cur_ ? ' ' + t('RankNow') : '')]; }), group) + '</select>' : '') +
        '</div><section class="card"><div id="kList"></div><details class="tplno"><summary>' + t('RankHow') + '</summary><p>' + o('LeaderboardIntro') + '</p><p>' + t('L.RetryNote') + '</p></details></section>';
      list();
      $('#kFind', main).oninput = function () { q = this.value; list(); };
    }
    return {
      leave: function () { gone = true; clearTimeout(timer); },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavRanking', t('RankSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.onclick = function (e) { var b = e.target.closest('[data-t]'); if (b && now) { tab = b.getAttribute('data-t'); draw(); } };
        m.onchange = function (e) {
          if (e.target.id === 'kBoard') { board = e.target.value; list(); }
          if (e.target.id === 'kGroup') { group = e.target.value; list(); }
        };
        load().catch(fail);
      }
    };
  };

  /* ================================================================ the chat log, for the players and chat pages */

  /* flag words: the same rules as CD_ChatLog.IsFlagged */
  function flagger(words) {
    var NOT = /[^0-9a-z\u0080-\uffff]+/g;
    function squash(s) { return String(s).toLowerCase().replace(NOT, ''); }
    function spaced(s) { return String(s).toLowerCase().replace(NOT, ' ').trim(); }
    var rules = (words || []).map(function (w) {
      w = String(w).toLowerCase();
      return w.charAt(0) === '=' ? { whole: true, w: spaced(w.slice(1)), raw: w.slice(1).trim() } : { whole: false, w: squash(w), raw: w.trim() };
    }).filter(function (r) { return r.w; });
    return {
      hit: function (text) {
        if (!rules.length || !text) { return false; }
        var low = ' ' + spaced(text) + ' ', sq = squash(text);
        return rules.some(function (r) { return r.whole ? low.indexOf(' ' + r.w + ' ') >= 0 : sq.indexOf(r.w) >= 0; });
      },
      // the text, with the words that appear as written marked
      mark: function (text) {
        var low = String(text).toLowerCase(), spans = [], out = '', at = 0;
        rules.forEach(function (r) { for (var p = r.raw ? low.indexOf(r.raw) : -1; p >= 0; p = low.indexOf(r.raw, p + 1)) { spans.push([p, p + r.raw.length]); } });
        spans.sort(function (a, b) { return a[0] - b[0]; }).forEach(function (s) {
          if (s[1] <= at) { return; }
          var from = Math.max(s[0], at);
          out += esc(text.slice(at, from)) + '<mark>' + esc(text.slice(from, s[1])) + '</mark>';
          at = s[1];
        });
        return out + esc(text.slice(at));
      }
    };
  }
  function chatLine(a, fl) {
    var chat = a[1] === 'S' || a[1] === 'M', l = { time: a[0], k: a[1], id: a[2], name: a[3], map: a[4], text: a[5], chat: chat, f: chat && fl.hit(a[5]) }, r;
    if (l.k === 'R') { r = String(a[5]).split('\t'); l.target = r[0] || ''; l.targetName = r[1] || ''; l.text = r.slice(2).join('\t'); }
    return l;
  }
  /* everyone the log knows: name, other names, lines, flagged lines, reports, last seen */
  function chatPeople(lines) {
    var P = {};
    function one(id) { return P[id] || (P[id] = { id: id, name: '', names: [], lines: 0, flagged: 0, reported: 0, last: '' }); }
    lines.forEach(function (l) {
      var p, r;
      if (l.id) {
        p = one(l.id);
        if (l.name) { p.name = l.name; if (p.names.indexOf(l.name) < 0) { p.names.push(l.name); } }
        if (l.chat) { p.lines++; if (l.f) { p.flagged++; } }
        if (l.k !== 'A' && l.time > p.last) { p.last = l.time; }
      }
      if (l.k === 'R' && l.target) {
        r = one(l.target);
        r.reported++;
        if (l.targetName) { r.name = r.name || l.targetName; if (r.names.indexOf(l.targetName) < 0) { r.names.push(l.targetName); } }
      }
    });
    return P;
  }
  /* mute, unmute, kick, ban, unban: asks first where it matters. Resolves to whether it was done */
  function playerAct(op, p) {
    var who = p.name || p.id, first = op === 'kick' ? ask(o('ChatConfirmKick', { '%s': who }), o('ChatBtnKick'), true, t('PlWhy')) : op === 'ban' ? ask(o('ChatConfirmBan', { '%s': who }), o('ChatBtnBan'), true) : Promise.resolve(true);
    return first.then(function (ok) {
      if (ok === false) { return false; }
      return post('players', { op: op, id: p.id, name: p.name || '', why: typeof ok === 'string' ? ok : '' }, true).then(notes).then(function () { return true; });
    }).catch(function (e) { fail(e); return false; });
  }
  function actButtons(p, on, muted, banned) {
    function b(op, k, danger) { return !can(op === 'unmute' ? 'mute' : op) ? '' : '<button class="btn sm' + (danger ? ' danger' : '') + '" type="button" data-op="' + op + '" data-id="' + esc(p.id) + '">' + o(k) + '</button>'; }
    /* what KF2's players page has beside these; its names come from the dictionary (dict) */
    function more() {
      var l = on ? [['mutevoice', 'Mute Voice'], ['unmutevoice', 'Unmute Voice'], ['sessionban', 'Session Ban'], ['banip', 'Ban IP']].filter(function (x) { return can(x[0]); }) : [];
      return !l.length ? '' : '<select class="in" style="height:28px;width:auto" data-more-op data-id="' + esc(p.id) + '" data-name="' + esc(p.name) + '" aria-label="' + esc(tx('PlMore')) + '"><option value="">' + t('PlMore') + '</option>' +
        l.map(function (x) { return '<option value="' + x[0] + '">' + k_(x[1]) + '</option>'; }).join('') + '</select>';
    }
    function k_(s) { return esc(kx(s)); }
    return !p.id ? '' : b(muted ? 'unmute' : 'mute', muted ? 'ChatBtnUnmute' : 'ChatBtnMute') + (on ? b('kick', 'ChatBtnKick', true) : '') + b(banned ? 'unban' : 'ban', banned ? 'ChatBtnUnban' : 'ChatBtnBan', !banned) + more();
  }
  /* the "more" list of a player is open: a redraw would close it */
  function picking() { var e = document.activeElement; return !!e && !!e.hasAttribute && e.hasAttribute('data-more-op'); }
  document.addEventListener('change', function (e) {
    var s = e.target, op = s.value, q;
    if (!s.hasAttribute || !s.hasAttribute('data-more-op') || !op) { return; }
    s.value = '';
    s.blur();
    q = op === 'sessionban' ? 'PlAskSession' : op === 'banip' ? 'PlAskIp' : '';
    (q ? ask(t(q, s.getAttribute('data-name')), k(op === 'banip' ? 'Ban IP' : 'Session Ban'), true) : Promise.resolve(true)).then(function (ok) {
      if (!ok) { return; }
      return post('players', { op: op, id: s.getAttribute('data-id'), name: s.getAttribute('data-name') }, true).then(knotes).then(function () { if (cur && cur.page.status) { cur.page.status(S || {}); } });
    }).catch(fail);
  });

  /* ================================================================ players */

  PAGES.players = function () {
    var main, D = null, P = {}, tab = 'all', q = '', gone = false, shownKey = '';

    function log() {
      if (!can('chat')) { P = {}; return Promise.resolve(); }   // the names of who left come from the chat log
      return get('chat').then(function (d) {
        var fl = flagger(d.words);
        P = d.running ? chatPeople(d.lines.map(function (a) { return chatLine(a, fl); })) : {};
      });
    }
    function load() {
      return get('players').then(function (d) {
        if (gone) { return; }
        if (!d.running) { main.innerHTML = head('NavPlayers'); notRunning(main); D = null; return; }
        D = d;
        if (!$('#lNow', main)) { frame(); }
        fill();
      });
    }
    function person(id) {
      var p = P[id] || { id: id, name: '', names: [], lines: 0, flagged: 0, reported: 0, last: '' }, on = D.players.concat(D.held, D.queue).filter(function (x) { return x.id === id; })[0];
      if (on) { p.name = on.name; }
      return p;
    }
    function marks(p) { return (p.reported ? '<span class="chip bad">' + o('ChatReportedTag') + ' ' + p.reported + '</span> ' : '') + (p.flagged ? '<span class="chip bad">' + o('ChatColFlagged') + ' ' + p.flagged + '</span>' : ''); }
    function frame() {
      main.innerHTML = head('NavPlayers', t('PlSub'), liveHtml()) + '<div class="col"><section class="card"><div class="hd"><h2>' + t('PlNow') + ' <span class="n" id="lN"></span></h2></div><div id="lNow"></div></section><div id="lWait" class="col"></div>' +
        '<section class="card"><div class="hd"><h2>' + t('PlRecent') + '</h2></div><div class="toolbar" style="margin:0"><input class="in" type="search" id="lFind" placeholder="' + esc(tx('PlFind')) + '" value="' + esc(q) + '"><div class="seg" id="lTabs">' +
        [['all', t('CatAll')], ['muted', o('ChatMutedTag')], ['banned', o('ChatBannedTag')]].map(function (x) { return '<button type="button" data-tab="' + x[0] + '" class="' + (tab === x[0] ? 'on' : '') + '">' + x[1] + '</button>'; }).join('') + '</div></div><div id="lOld"></div></section></div>';
      $('#lFind', main).oninput = function () { q = this.value.toLowerCase(); old(); };
    }
    function fill() {
      var now = D.players, key = JSON.stringify([D, tab, q]);
      if (key === shownKey && $('#lNow', main).innerHTML) { return; }
      shownKey = key;
      $('#lN', main).textContent = now.filter(function (p) { return !p.spec; }).length + ' / ' + D.max;
      $('#lNow', main).innerHTML = !now.length ? '<div class="empty">' + t('NoPlayers') + '</div>' : '<div class="tbl-w"><table class="tbl"><thead><tr><th>' + t('ColName') + '</th><th>' + t('ColPerk') + '</th><th>' + t('ColState') + '</th><th class="num">' + t('ColKills') + '</th><th class="num">' + t('ColDeaths') +
        '</th><th class="num">' + t('ColDosh') + '</th><th class="num">' + t('ColPing') + '</th><th class="num">' + t('PlSince') + '</th><th>Steam ID</th><th>IP</th><th></th></tr></thead><tbody>' + now.map(function (p) {
          var st = p.spec ? t('StSpec') : p.alive ? '<span class="pos">' + t('StAlive', p.hp) + '</span>' : t('StDead');
          return '<tr><td><b>' + esc(p.name) + '</b> ' + (p.muted ? '<span class="chip bad">' + o('ChatMutedTag') + '</span> ' : '') + marks(person(p.id)) + '</td><td>' + (p.perk ? esc(p.perk) + ' <span class="muted">Lv ' + p.level + '</span>' : '<span class="muted">-</span>') + '</td><td class="nw">' + (D.state === 'PlayingWave' || p.spec ? st : '<span class="muted">-</span>') +
            '</td><td class="num">' + p.kills + '</td><td class="num">' + p.deaths + '</td><td class="num">' + p.dosh + '</td><td class="num">' + p.ping + '</td><td class="num">' + t('PlMin', p.mins) + '</td><td class="mono">' + steamLink(p.id) + '</td><td class="mono">' + esc(p.ip) +
            '</td><td><div class="acts1 two">' + actButtons(p, true, p.muted, D.banned.indexOf(p.id) >= 0) + '</div></td></tr>';
        }).join('') + '</tbody></table></div>';
      var w = '';
      if (D.held.length) {
        w += '<section class="card"><div class="hd"><h2>' + t('PlHeld') + ' <span class="n">' + D.held.length + '</span></h2>' + (can('release') ? '<button class="btn sm" type="button" data-op="release">' + t('PlRelease') + '</button>' : '') + '</div><p class="muted" style="margin:0">' + t('PlHeldHelp') + '</p><div class="chips">' +
          D.held.map(function (x) { return '<span class="chip">' + esc(x.name) + ' <span class="muted">' + (x.arriving ? t('PlArriving') : t('PlLeft', x.left)) + '</span></span>'; }).join(' ') + '</div></section>';
      }
      if (D.queue.length) {
        w += '<section class="card"><div class="hd"><h2>' + t('PlQueue') + ' <span class="n">' + D.queue.length + '</span></h2></div><div class="chips">' + D.queue.map(function (x, i) { return '<span class="chip">' + (i + 1) + '. ' + esc(x.name) + ' <span class="muted">' + t('PlMin', x.mins) + '</span></span>'; }).join(' ') + '</div></section>';
      }
      $('#lWait', main).innerHTML = w;
      $('#lWait', main).classList.toggle('hidden', !w);
      old();
    }
    function old() {
      var on = {}, ids = {}, list;
      D.players.forEach(function (p) { on[p.id] = true; });
      Object.keys(P).concat(D.muted, D.banned).forEach(function (id) { if (id) { ids[id] = true; } });
      list = Object.keys(ids).filter(function (id) { return tab === 'muted' ? D.muted.indexOf(id) >= 0 : tab === 'banned' ? D.banned.indexOf(id) >= 0 : !on[id]; }).map(person)
        .filter(function (p) { return !q || (p.names.join(' ') + ' ' + p.name + ' ' + p.id + ' ' + steam64(p.id)).toLowerCase().indexOf(q) >= 0; });
      list.sort(function (a, b) { return b.last > a.last ? 1 : b.last < a.last ? -1 : 0; });
      $('#lOld', main).innerHTML = !list.length ? '<div class="empty">' + o('ChatNoLines') + '</div>' : '<div class="tbl-w"><table class="tbl"><thead><tr><th>' + t('ColName') + '</th><th>Steam ID</th><th>' + o('ChatColLastSeen') + '</th><th class="num">' + o('ChatColLines') + '</th><th></th></tr></thead><tbody>' + list.slice(0, 100).map(function (p) {
        var mu = D.muted.indexOf(p.id) >= 0, ba = D.banned.indexOf(p.id) >= 0, more = p.names.filter(function (n) { return n !== p.name; });
        return '<tr><td><b>' + (esc(p.name) || '?') + '</b> ' + (mu ? '<span class="chip bad">' + o('ChatMutedTag') + '</span> ' : '') + (ba ? '<span class="chip bad">' + o('ChatBannedTag') + '</span> ' : '') + marks(p) + (more.length ? '<div class="csub">' + more.map(esc).join(', ') + '</div>' : '') +
          '</td><td class="mono">' + steamLink(p.id) + '</td><td class="mono">' + (esc(p.last) || '-') + '</td><td class="num">' + (p.lines ? '<a href="#/chat?who=' + esc(p.id) + '">' + p.lines + '</a>' : '0') + '</td><td><div class="acts1">' + actButtons(p, !!on[p.id], mu, ba) + '</div></td></tr>';
      }).join('') + '</tbody></table></div>';
    }
    return {
      leave: function () { gone = true; },
      status: function () { if (D && !$('.dlg-bg') && !picking()) { load().catch(function () { }); } },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavPlayers', t('PlSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.onclick = function (e) {
          var b = e.target.closest('button');
          if (!b || !D) { return; }
          if (b.hasAttribute('data-tab')) { tab = b.getAttribute('data-tab'); $$('#lTabs button', main).forEach(function (x) { x.classList.toggle('on', x === b); }); old(); return; }
          if (b.getAttribute('data-op') === 'release') { post('players', { op: 'release' }).then(notes).then(load).catch(fail); return; }
          if (b.hasAttribute('data-op')) { playerAct(b.getAttribute('data-op'), person(b.getAttribute('data-id'))).then(function (done) { if (done) { return log().then(load); } }).catch(fail); }
        };
        dict().then(log).then(load).catch(fail);
      }
    };
  };

  /* ================================================================ chat */

  PAGES.chat = function () {
    var main, D = null, L = [], P = {}, fl = flagger([]), tab = 'all', q = '', who = '', days = 0, ctx = -1, max = 200, gone = false, waiting = 0, dirty = {}, busy = false;

    function load() {
      if (busy) { return Promise.resolve(); }
      busy = true;
      return get('chat' + (D ? '?ep=' + encodeURIComponent(D.ep) + '&n=' + D.n : '')).then(function (d) {
        var fresh;
        busy = false;
        if (gone) { return; }
        if (!d.running) { main.innerHTML = head('NavChat'); notRunning(main); D = null; return; }
        if (d.all) { fl = flagger(d.words); L = []; }
        fresh = d.lines.map(function (a) { return chatLine(a, fl); });
        L = L.concat(fresh).slice(-d.limit);
        if (ctx >= 0 && fresh.length) { ctx = d.all ? -1 : ctx; }
        P = chatPeople(L);
        if (!D || !$('#hRows', main)) { D = d; frame(d); return; }
        if (!d.all) { d.words = D.words; d.rules = D.rules; d.automute = D.automute; }
        var same_ = JSON.stringify([D.online, D.muted, D.banned]) === JSON.stringify([d.online, d.muted, d.banned]);
        D = d;
        if (!fresh.length && same_) { return; }
        // reading further down: the new lines wait for a click
        if (fresh.length && !d.all && window.scrollY > 260) { waiting += fresh.length; news(); return; }
        fill();
      }).catch(function (e) { busy = false; throw e; });
    }
    function news() {
      var el = $('#hNew', main);
      el.classList.toggle('hidden', !waiting);
      el.innerHTML = t('ChNew', waiting);
    }
    function frame(d) {
      main.innerHTML = head('NavChat', t('ChSub'), liveHtml()) + (d.off ? '<div class="banner" style="margin-bottom:16px">' + o('ChatDisabled') + '</div>' : '') + '<div class="tabs" id="hTabs"></div>' +
        '<div class="toolbar"><input class="in" type="search" id="hFind" placeholder="' + esc(ox('ChatFindPlaceholder')) + '" value="' + esc(q) + '"><select class="in" id="hDays" aria-label="' + esc(tx('RecAnyTime')) + '">' + options([[0, t('RecAnyTime')], [7, t('RecDays', 7)], [30, t('RecDays', 30)]], days) + '</select><span class="muted" id="hCount"></span><button class="btn sm" type="button" id="hCsv">' + o('ExportCsvText') + '</button><button class="btn sm pri hidden" type="button" id="hNew"></button></div>' +
        '<form class="toolbar" id="hSay"><input class="in" style="flex:1;max-width:560px" id="hText" maxlength="400" autocomplete="off" placeholder="' + esc(tx('ChSay')) + '" aria-label="' + esc(tx('ChSay')) + '"><button class="btn" type="submit">' + t('ChSend') + '</button></form>' +
        '<div id="hWho"></div><section class="card"><div class="tbl-w"><table class="tbl chat"><thead><tr><th>' + t('K.ColDate') + '</th><th>' + t('K.ColMap') + '</th><th>' + t('ColName') + '</th><th>' + o('ChatColMessage') + '</th><th></th></tr></thead><tbody id="hRows"></tbody></table></div><button class="btn sm hidden" type="button" id="hMore">' + t('RecMore') + '</button></section>' +
        '<div class="cols" style="margin-top:16px"><section class="card"><div class="hd"><h2>' + o('ChatWordsHead') + '</h2></div><p class="muted" style="margin:0">' + o('ChatWordsHelp') + '</p><textarea class="in" rows="7" id="hWords">' + esc(d.words.join('\n')) + '</textarea>' +
        '<label class="fld">' + o('ChatAutoMute') + '<input class="in" type="number" min="0" max="99" id="hAuto" style="width:90px" value="' + d.automute + '"></label><div class="row"><button class="btn pri" type="button" data-save="words">' + t('Save') + '</button></div></section>' +
        '<section class="card"><div class="hd"><h2>' + o('ChatRulesHead') + '</h2></div><p class="muted" style="margin:0">' + o('ChatRulesHelp') + '</p><textarea class="in" rows="7" id="hRules">' + esc(d.rules.join('\n')) + '</textarea><div class="row"><button class="btn pri" type="button" data-save="rules">' + t('Save') + '</button></div></section></div>';
      $('#hFind', main).oninput = function () { q = this.value.toLowerCase(); ctx = -1; max = 200; fill(); };
      $('#hDays', main).onchange = function () { days = +this.value; ctx = -1; max = 200; fill(); };
      $('#hSay', main).onsubmit = function (e) {
        var i = $('#hText', main), s = i.value.trim();
        e.preventDefault();
        if (!s) { return; }
        post('chat', { op: 'say', text: s }, true).then(notes).then(function () { i.value = ''; return load(); }).catch(fail);
      };
      $('#hWords', main).oninput = $('#hAuto', main).oninput = function () { dirty.words = true; };
      $('#hRules', main).oninput = function () { dirty.rules = true; };
      fill();
    }
    function in_(l, k) { return k === 'chat' ? l.chat : k === 'flag' ? l.f : k === 'report' ? l.k === 'R' : true; }
    function shown() {
      if (ctx >= 0) { return L.slice(Math.max(0, ctx - 15), ctx + 16); }
      var since = days ? Date.now() - days * 864e5 : 0;
      return L.filter(function (l) {
        return in_(l, tab) && (!since || when(l.time) >= since) && (!who || l.id === who || l.target === who) &&
          (!q || (l.text + ' ' + l.name + ' ' + l.id + ' ' + steam64(l.id) + ' ' + l.map + ' ' + (l.targetName || '')).toLowerCase().indexOf(q) >= 0);
      });
    }
    function text(l) {
      var sp, what, by, ev;
      switch (l.k) {
        case 'S': return fl.mark(l.text);
        case 'M': return fl.mark(l.text) + ' <span class="chip bad" title="' + esc(ox('ChatHiddenTip')) + '">' + o('ChatMutedTag') + '</span>';
        case 'J': return '<span class="muted">' + o('ChatJoined') + '</span>';
        case 'Q': return '<span class="muted">' + o('ChatLeft') + '</span>';
        case 'R': return '<span class="chip bad">' + o('ChatReportTag') + '</span> ' + o('ChatReportOf').split('%s').join(name_(l.target, l.targetName)) + (l.text ? ' \u2014 ' + esc(l.text) : '');
        case 'A':
          sp = l.text.indexOf(' ');
          what = sp < 0 ? l.text : l.text.slice(0, sp);
          by = sp < 0 ? '' : l.text.slice(sp + 1);
          ev = { mute: 'ChatEvMute', unmute: 'ChatEvUnmute', automute: 'ChatEvAutomute', kick: 'ChatEvKick', ban: 'ChatEvBan', unban: 'ChatEvUnban' }[what];
          return '<span class="acc">' + (ev ? o(ev, { '%s': by }) : esc(l.text)) + '</span>';
      }
      return esc(l.text);
    }
    function name_(id, n) { return id ? '<button class="lnkb" type="button" data-who="' + esc(id) + '">' + esc(n || id) + '</button>' : esc(n); }
    function fill() {
      if (tab === 'report' && ctx < 0) { L.forEach(function (l) { if (l.k === 'R') { sawReport(l.time); } }); }
      var list = shown().slice().reverse(), p, unread = L.filter(function (l) { return l.k === 'R' && l.time > seenReport; }).length;
      waiting = 0;
      news();
      $('#hTabs', main).innerHTML = [['all', 'ChatShowAll'], ['chat', 'ChatShowChat'], ['flag', 'ChatShowFlagged'], ['report', 'ChatShowReports']].map(function (x) {
        return '<button type="button" data-tab="' + x[0] + '" class="' + (tab === x[0] && ctx < 0 ? 'on' : '') + '">' + o(x[1]) + '<span class="n">' + L.filter(function (l) { return in_(l, x[0]); }).length + '</span>' + (x[0] === 'report' && unread ? ' <span class="chip acc">' + t('ChUnread', unread) + '</span>' : '') + '</button>';
      }).join('');
      $('#hCount', main).textContent = list.length + ' / ' + L.length;
      if (ctx >= 0) {
        $('#hWho', main).innerHTML = '<div class="whobar">' + o('ChatContextOf', { '%s': L[ctx].time }) + ' <button class="btn sm" type="button" data-ctx="-1">' + o('ChatBack') + '</button></div>';
      } else if (who) {
        p = P[who] || { id: who, name: '' };
        $('#hWho', main).innerHTML = '<div class="whobar"><b>' + esc(p.name || who) + '</b> <span class="mono">' + steamLink(who) + '</span><span class="acts1">' + actButtons(p, D.online.indexOf(who) >= 0, D.muted.indexOf(who) >= 0, D.banned.indexOf(who) >= 0) +
          '</span><button class="btn sm ghost" type="button" data-who="">' + o('ChatClear') + '</button></div>';
      } else { $('#hWho', main).innerHTML = ''; }
      $('#hMore', main).classList.toggle('hidden', list.length <= max);
      $('#hRows', main).innerHTML = list.slice(0, max).map(function (l) {
        var i = L.indexOf(l);
        return '<tr class="' + (l.f || l.k === 'R' ? 'flag' : '') + (i === ctx ? ' sel' : '') + '"><td class="mono">' + esc(l.time) + '</td><td>' + esc(l.map) + '</td><td>' + name_(l.id, l.name) + '</td><td class="msg">' + text(l) + '</td><td>' +
          (ctx < 0 ? '<button class="btn sm ghost" type="button" data-ctx="' + i + '">' + o('ChatBtnContext') + '</button>' : '') + '</td></tr>';
      }).join('') || '<tr><td colspan="5"><div class="empty">' + o('ChatNoLines') + '</div></td></tr>';
    }
    /* a list goes out in parts: a form is at most 4096 bytes */
    function saveList(op, btn) {
      var lines = $(op === 'words' ? '#hWords' : '#hRules', main).value.split('\n'), parts = [[]], size = 0;
      lines.forEach(function (s) {
        var n = 3;
        s = s.trim();
        if (!s) { return; }
        n += encodeURIComponent(s.replace(/[~]|[^\x00-\x7f]/g, '~0000')).length;
        if (size + n > 3000 && size) { parts.push([]); size = 0; }
        parts[parts.length - 1].push(s);
        size += n;
      });
      btn.disabled = true;
      parts.reduce(function (p, part, i) {
        return p.then(function () {
          return post('chat', { op: op, first: i ? '' : '1', last: i === parts.length - 1 ? '1' : '', automute: $('#hAuto', main).value || '0', lines: part.join('\n') }, true).then(notes);
        });
      }, Promise.resolve()).then(function () {
        btn.disabled = false;
        dirty[op] = false;
        if (op === 'words') { D.words = lines.map(function (s) { return s.trim(); }).filter(Boolean); fl = flagger(D.words); L.forEach(function (l) { l.f = l.chat && fl.hit(l.text); }); fill(); }
      }).catch(function (e) { btn.disabled = false; fail(e); });
    }
    function save() {
      var kinds = { S: 'chat', M: 'chat (muted)', J: 'joined', Q: 'left', A: 'admin', R: 'report' };
      csv('cd-chat.csv', [['time', 'map', 'name', 'steam64', 'kind', 'flagged', 'text']].concat(shown().slice().reverse().map(function (l) {
        return [l.time, l.map, l.name, steam64(l.id) || l.id, kinds[l.k] || l.k, l.f ? 'yes' : '', l.k === 'R' ? (l.targetName || '') + ' (' + (steam64(l.target) || l.target || '') + '): ' + l.text : l.text];
      })));
    }
    return {
      dirty: function () { return !!(dirty.words || dirty.rules); },
      leave: function () { gone = true; },
      status: function () { if (D && !picking()) { load().catch(function () { }); } },
      render: function (m) {
        var w = /[?&]who=([^&]+)/.exec(location.hash);
        main = m;
        who = w ? decodeURIComponent(w[1]) : '';
        m.innerHTML = head('NavChat', t('ChSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.onclick = function (e) {
          var b = e.target.closest('button');
          if (!b || !D) { return; }
          if (b.hasAttribute('data-tab')) {
            tab = b.getAttribute('data-tab'); ctx = -1; max = 200;
            fill();
          } else if (b.hasAttribute('data-who')) { who = b.getAttribute('data-who'); ctx = -1; max = 200; fill(); }
          else if (b.hasAttribute('data-ctx')) { ctx = +b.getAttribute('data-ctx'); fill(); }
          else if (b.hasAttribute('data-op')) { playerAct(b.getAttribute('data-op'), P[b.getAttribute('data-id')] || { id: b.getAttribute('data-id') }).then(function (done) { if (done) { return load(); } }).catch(fail); }
          else if (b.hasAttribute('data-save')) { saveList(b.getAttribute('data-save'), b); }
          else if (b.id === 'hCsv') { save(); }
          else if (b.id === 'hMore') { max += 300; fill(); }
          else if (b.id === 'hNew') { ctx = -1; fill(); window.scrollTo(0, 0); }
        };
        dict().then(load).catch(fail);
      }
    };
  };

  /* ================================================================ map vote */

  PAGES.mapvote = function () {
    var main, D = null, dirty = false;

    function load() {
      return get('mapvote').then(function (d) {
        if (!d.running || d.off) { main.innerHTML = head('NavMapVote'); notRunning(main); return; }
        D = d;
        dirty = false;
        draw();
      });
    }
    function field(id, label, help, value, unit, attrs) {
      return '<label class="fld"><b>' + label + '</b><span class="row"><input class="in" type="number" id="' + id + '" value="' + esc(value) + '" style="width:100px" ' + attrs + '> ' + unit + '</span><span>' + help + '</span></label>';
    }
    function classes(l) { return l.map(function (x) { return '<span class="chip mono' + (x[1] ? '' : ' bad') + '"' + (x[1] ? '' : ' title="' + esc(ox('NotFoundHelp')) + '"') + '>' + esc(x[0]) + (x[1] ? '' : ' - ' + o('NotFoundText')) + '</span>'; }).join(' ') || '<span class="muted">-</span>'; }
    function draw() {
      main.innerHTML = head('NavMapVote', o('MenuMapVoteDesc')) + '<div class="col"><section class="card"><div class="hd"><h2>' + o('VoteSettingsHeading') + '</h2></div><div class="stats2 vote">' +
        field('vTime', t('MvTime'), o('VoteTimeHelp'), D.time, t('MvSec'), 'min="5" max="600"') + field('vMid', o('MidGamePctLabel'), t('MvMidHelp'), Math.round(D.mid * 100), '%', 'min="1" max="100"') +
        field('vWin', o('MapWinPctLabel'), o('MapWinPctHelp'), Math.round(D.win * 100), '%', 'min="1" max="100"') + field('vDelay', t('MvDelay'), o('SwitchDelayHelp'), D.delay, t('MvSec'), 'min="1" max="60" step="0.5"') +
        '</div><div class="row"><button class="btn pri" type="button" id="vSave">' + t('Save') + '</button></div></section>' +
        '<section class="card"><div class="hd"><h2>' + o('ModesHeading') + ' <span class="n">' + D.modes.length + '</span></h2><button class="btn sm" type="button" data-edit="-1">' + o('AddModeText') + '</button></div><p class="muted" style="margin:0">' + o('ModesHelp') + '</p>' +
        D.modes.map(function (x, i) {
          return '<div class="sec"><div class="row"><b>' + esc(x.name) + '</b><span class="muted">' + esc(x.short) + '</span>' + (x.shown ? '' : '<span class="chip out">' + t('MvHidden') + '</span>') + '<span class="grow"></span><button class="btn sm" type="button" data-edit="' + i + '">' + o('EditText') + '</button><button class="btn sm danger" type="button" data-del="' + i + '">' + o('DeleteText') + '</button></div>' +
            '<dl class="kv"><dt>' + o('ColClass') + '</dt><dd>' + classes(x.cls) + '</dd><dt>' + o('ColMutators') + '</dt><dd>' + classes(x.mut) + '</dd><dt>' + o('ColOptions') + '</dt><dd>' + (x.opts.split('?').filter(Boolean).map(function (y) { return '<span class="chip mono">' + esc(y) + '</span>'; }).join(' ') || '<span class="muted">-</span>') +
            '</dd><dt>' + o('ColServerName') + '</dt><dd>' + (esc(x.server) || '<span class="muted">-</span>') + '</dd></dl></div>';
        }).join('') + '</section></div>';
      $('.vote', main).oninput = function () { dirty = true; };
    }
    function edit(i) {
      var x = i >= 0 ? D.modes[i] : { name: 'CD Long', short: 'CD Long', clsText: 'CDEvolved.CD_Survival', mutText: '', opts: 'Difficulty=3?GameLength=2', server: '' }, was;
      var rows = [['name', 'ColName', 'GameNameHelp', x.name], ['short', 'ColShort', 'ShortNameHelp', x.short], ['cls', 'ColClass', 'GameClassHelp', x.clsText], ['mut', 'ColMutators', 'MutatorsHelp', x.mutText], ['opts', 'ColOptions', 'OptionsHelp', x.opts], ['server', 'ColServerName', 'ServerNameHelp', x.server]];
      var bg = h('div', { 'class': 'dlg-bg' }, '<form class="dlg wide" role="dialog" aria-modal="true"><h2 style="margin:0;font-size:18px">' + o(i >= 0 ? 'EditModeHeading' : 'NewModeHeading') + '</h2>' + rows.map(function (r) {
        return '<label class="fld"><b>' + (r[0] === 'name' ? t('ColName') : o(r[1])) + '</b><input class="in" name="' + r[0] + '" value="' + esc(r[3]) + '"' + (r[0] === 'name' || r[0] === 'cls' ? ' required' : '') + '><span>' + o(r[2]) + '</span></label>';
      }).join('') + '<div class="row"><button class="btn" type="button" data-a="0">' + t('Cancel') + '</button><button class="btn pri" type="submit">' + t('Save') + '</button></div></form>');
      var f = $('form', bg);
      function data() { var d = { op: 'mode', line: i }; rows.forEach(function (r) { d[r[0]] = f.elements[r[0]].value.trim(); }); return d; }
      function close() { bg.remove(); document.removeEventListener('keydown', key); }
      function key(e) { if (e.key === 'Escape') { close(); } }
      was = JSON.stringify(data());
      bg.onclick = function (e) { if (e.target.closest('[data-a]') || (e.target === bg && JSON.stringify(data()) === was)) { close(); } };
      f.onsubmit = function (e) {
        e.preventDefault();
        $('[type="submit"]', f).disabled = true;
        post('mapvote', data(), true).then(notes).then(function (r) {
          if ((r.notes || []).some(function (n) { return n.warn; })) { $('[type="submit"]', f).disabled = false; return; }
          close();
          return load();
        }).catch(function (e2) { $('[type="submit"]', f).disabled = false; fail(e2); });
      };
      document.addEventListener('keydown', key);
      document.body.appendChild(bg);
      f.elements.name.focus();
    }
    return {
      dirty: function () { return dirty; },
      leave: function () { $$('.dlg-bg').forEach(function (e) { e.remove(); }); },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavMapVote', o('MenuMapVoteDesc')) + '<div class="empty">' + t('Loading') + '</div>';
        m.onclick = function (e) {
          var b = e.target.closest('button'), i;
          if (!b || !D) { return; }
          if (b.id === 'vSave') {
            post('mapvote', { op: 'vote', time: $('#vTime', main).value, mid: (+$('#vMid', main).value / 100).toFixed(2), win: (+$('#vWin', main).value / 100).toFixed(2), delay: $('#vDelay', main).value }).then(notes).then(load).catch(fail);
          } else if (b.hasAttribute('data-edit')) { edit(+b.getAttribute('data-edit')); }
          else if (b.hasAttribute('data-del')) {
            i = +b.getAttribute('data-del');
            ask('<b>' + esc(D.modes[i].name) + '</b><br>' + o('DeleteConfirm'), o('DeleteText'), true).then(function (ok) { if (ok) { post('mapvote', { op: 'delete', line: i }).then(notes).then(load).catch(fail); } });
          }
        };
        load().catch(fail);
      }
    };
  };

  /* ================================================================ translation and notices */

  PAGES.services = function () {
    var main, D = null, dirty = false, url = '';

    function load() {
      return get('services').then(function (d) {
        if (!d.running) { main.innerHTML = head('NavServices'); notRunning(main); return; }
        D = d;
        dirty = false;
        draw();
      });
    }
    function state(on, html) { return '<span class="chip' + (on ? ' pos' : '') + '">' + html + '</span>'; }
    function draw() {
      var tr = D.tr, di = D.discord, page = location.origin + D.statsPath + '/', html = '';
      if (tr) {
        html += '<section class="card"><div class="hd"><h2>' + o('TrHead') + '</h2>' + (tr.on && !tr.active ? '<span class="chip out">' + o('TrNoKeyText', { '%s': tr.service }) + '</span>' : state(tr.on, tr.on ? o('TrOnText', { '%s': tr.service }) : o('TrOffText'))) + '</div><p class="muted" style="margin:0">' + o('TrHelp') + '</p>' +
          '<label class="chk"><input type="checkbox" id="xOn"' + (tr.on ? ' checked' : '') + '> ' + o('TrEnable') + '</label><label class="fld">' + o('TrProvider') + '<select class="in" id="xProv">' + options([['mymemory', 'MyMemory'], ['google', 'Google Cloud Translation'], ['azure', 'Azure Translator']], tr.provider) + '</select></label>' +
          '<label class="fld">' + o('TrKeyLabel') + '<input class="in" type="password" id="xKey" autocomplete="new-password" placeholder="' + (tr.key ? esc(ox('TrKeySet')) : '') + '"></label><label class="fld">' + o('TrRegionLabel') + '<input class="in" id="xRegion" value="' + esc(tr.region) + '" placeholder="japaneast"></label>' +
          '<label class="fld">' + o('TrEmailLabel') + '<input class="in" type="email" id="xMail" value="' + esc(tr.email) + '"></label><div class="row"><button class="btn pri" type="button" data-do="translate">' + t('Save') + '</button>' + (tr.key ? '<button class="btn" type="button" data-do="clearkey">' + o('TrClearKey') + '</button>' : '') + '</div></section>';
      }
      html += '<div class="col">';
      if (di) {
        html += '<section class="card"><div class="hd"><h2>' + o('DiscordHeading') + '</h2>' + state(di.on, t(di.on ? 'On' : 'Off')) + '</div><p class="muted" style="margin:0">' + o('DiscordHelp') + '</p>' + (di.on ? '<p class="mono" style="margin:0;overflow-wrap:anywhere">' + esc(di.url) + '</p>' : '') +
          '<label class="fld">' + o('DiscordUrlLabel') + '<input class="in" type="url" id="xHook" autocomplete="off" placeholder="' + (di.on ? esc(ox('TrKeySet')) : 'https://discord.com/api/webhooks/...') + '"></label><label class="chk"><input type="checkbox" id="xRanked"' + (di.ranked ? ' checked' : '') + '> ' + o('DiscordRankedOnlyText') + '</label>' +
          '<div class="row"><button class="btn pri" type="button" data-do="discord">' + t('Save') + '</button>' + (di.on ? '<button class="btn" type="button" data-do="discordtest">' + o('DiscordTestText') + '</button><button class="btn" type="button" data-do="discordoff">' + o('DiscordOffButton') + '</button>' : '') + '</div></section>';
      }
      if (D.statsPath) { html += '<section class="card"><div class="hd"><h2>' + o('PublicStatsLabel') + '</h2>' + sw(D.publicStats, 'data-do="stats" aria-label="' + esc(ox('PublicStatsLabel')) + '"') + '</div><p style="margin:0">' + (D.publicStats ? o('PublicStatsOn').split('%s').join('<a href="' + esc(page) + '" target="_blank" rel="noopener">' + esc(page) + '</a>') : o('PublicStatsOff')) + '</p></section>' +
        '<section class="card"><div class="hd"><h2>' + t('SvApi') + '</h2>' + state(D.token, t(D.token ? 'On' : 'Off')) + '</div><p class="muted" style="margin:0">' + t('SvApiHelp') + '</p>' +
        (url ? '<div class="code" id="xUrl">' + esc(url) + '</div><p style="margin:0">' + t('SvTokenOnce') + '</p>' : '') + '<div class="row">' + (url ? '<button class="btn" type="button" data-do="copy">' + t('Copy') + '</button>' : '') + '<button class="btn" type="button" data-do="token">' + t(D.token ? 'SvRemake' : 'SvMake') + '</button>' +
        (D.token ? '<button class="btn" type="button" data-do="tokenoff">' + o('DiscordOffButton') + '</button>' : '') + '</div></section>'; }
      html += '</div>';
      main.innerHTML = head('NavServices', t('SvSub')) + '<div class="cols even">' + html + '</div>';
    }
    function send(d) { return post('services', d).then(notes).then(load).catch(fail); }
    function token() {
      var a = new Uint8Array(16), s = '';
      crypto.getRandomValues(a);
      a.forEach(function (x) { s += ('0' + x.toString(16)).slice(-2); });
      url = location.origin + D.statsPath + '/api/status?token=' + s;
      return send({ op: 'token', token: s });
    }
    return {
      dirty: function () { return dirty; },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavServices', t('SvSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.oninput = function () { dirty = true; };
        m.onclick = function (e) {
          var b = e.target.closest('[data-do]'), k;
          if (!b || !D) { return; }
          k = b.getAttribute('data-do');
          if (k === 'translate') { send({ op: k, tren: $('#xOn', main).checked ? '1' : '', trprov: $('#xProv', main).value, trkey: $('#xKey', main).value, trregion: $('#xRegion', main).value, tremail: $('#xMail', main).value }); }
          else if (k === 'discord') { if (D.discord.on || $('#xHook', main).value) { send({ op: k, webhook: $('#xHook', main).value.trim(), rankedonly: $('#xRanked', main).checked ? '1' : '' }); } else { $('#xHook', main).focus(); } }
          else if (k === 'stats') { send({ op: k, on: D.publicStats ? '0' : '1' }); }
          else if (k === 'copy') { copy(url, b); }
          else if (k === 'token') { if (D.token) { ask(t('SvRemakeAsk'), t('SvRemake')).then(function (ok) { if (ok) { token(); } }); } else { token(); } }
          else if (k === 'tokenoff') { url = ''; send({ op: 'token', token: '' }); }
          else { send({ op: k }); }
        };
        load().catch(fail);
      }
    };
  };

  /* ================================================================ KF2's own pages (CD_AdminV2Server) */

  /* KF2 has these texts in English only: the server sends them so, and the dictionary of KF2's
     pages (cde/i18n.js, [WebAdminText]) puts them into the admin's language */
  var dictLoad = null;
  function dict() {
    if (!dictLoad) {
      dictLoad = new Promise(function (done) {
        var s = h('script');
        s.src = B.path + '/cde/i18n.js?l=' + encodeURIComponent(B.lang) + '&v=' + encodeURIComponent(B.dict || '');
        s.onload = s.onerror = function () { done(); };
        document.head.appendChild(s);
      });
    }
    return dictLoad;
  }
  function kx(s) {
    var x = window.cdeI18n && window.cdeI18n.text ? window.cdeI18n.text(s) : null;
    return x != null ? x : (/^\?INT\?/.test(s) ? '' : s);
  }
  function k(s) { return esc(kx(s)); }
  /* the notes of these pages: "Added IP policy: DENY,1.2.3.*" has its translation up to the colon */
  function knotes(r) {
    (r && r.notes || []).forEach(function (n) {
      var s = dec(n.html), x = kx(s), p = s.indexOf(': ');
      if (x === s && p > 0) { x = kx(s.slice(0, p + 1)); x = x === s.slice(0, p + 1) ? s : x + ' ' + s.slice(p + 2); }
      if (x !== s) { n.html = esc(x); }
    });
    return notes(r);
  }
  function warned(r) { return (r && r.notes || []).some(function (n) { return n.warn; }); }
  function noRight(main, key) { main.innerHTML = head(key) + '<div class="banner">' + t('KNoRight') + '</div>'; }
  function can(what) { return !B.can || B.can[what]; }

  /* a page of these: loads the dictionary and its data, and shows "no right" when the server says so */
  function kpage(key, api, draw, main) {
    return Promise.all([get(api), dict()]).then(function (r) {
      if (r[0].denied) { noRight(main, key); return; }
      draw(r[0]);
    });
  }
  function tabsHtml(list, on) {
    return '<div class="tabs">' + list.map(function (x) { return '<button type="button" data-tab="' + x[0] + '"' + (x[0] === on ? ' class="on"' : '') + '>' + x[1] + '</button>'; }).join('') + '</div>';
  }
  function pendBar(id) {
    return '<div class="pend hidden" id="' + id + '"><div><div class="t"><b></b><span></span></div><button class="btn" type="button" data-pend="0">' + t('Undo') + '</button><button class="btn pri" type="button" data-pend="1">' + t('Save') + '</button></div></div>';
  }
  /* a list too long for one form goes in parts */
  function postList(api, data, lines) {
    var parts = [], one = [], size = 0;
    lines.forEach(function (l) {
      var n = encodeURIComponent(l).length + 6;
      if (size + n > 2500 && one.length) { parts.push(one); one = []; size = 0; }
      one.push(l);
      size += n;
    });
    parts.push(one);
    return parts.reduce(function (p, part, i) {
      return p.then(function () {
        var d = {};
        Object.keys(data).forEach(function (x) { d[x] = data[x]; });
        d.list = part.join('\n');
        if (i === 0) { d.first = '1'; }
        if (i === parts.length - 1) { d.last = '1'; }
        return post(api, d, true);
      });
    }, Promise.resolve());
  }
  function download(name, text, type) {
    var a = h('a', { download: name });
    a.href = URL.createObjectURL(new Blob([text], { type: type }));
    document.body.appendChild(a);
    a.click();
    a.remove();
  }
  function linesOf(s) { return s.split(/\r?\n/).map(function (x) { return x.trim(); }).filter(Boolean); }

  /* ================================================================ changing the map and the game */

  PAGES.change = function () {
    var main, D, map = '', game = '', find = '', going = 0;

    function optList(s) { return s.split('?').filter(Boolean).map(function (x) { var p = x.indexOf('='); return p < 0 ? [x, null] : [x.slice(0, p), x.slice(p + 1)]; }); }
    function optText(l) { return l.map(function (x) { return x[1] == null ? x[0] : x[0] + '=' + x[1]; }).join('?'); }
    function optOf(l, k1) { var r = ''; l.forEach(function (x) { if (same(x[0], k1)) { r = x[1]; } }); return r; }
    function prefixes() {
      var g = D.games.filter(function (x) { return same(x.c, game); })[0];
      return (g ? g.p : 'KF').toUpperCase().split('|');
    }
    function maps() {
      var pre = prefixes(), f = find.toLowerCase();
      return D.maps.filter(function (m) { return pre.indexOf(m.split('-')[0].toUpperCase()) >= 0 && m.toLowerCase().indexOf(f) >= 0; });
    }
    function drawMaps() {
      var l = maps(), own = find.trim();
      $('#cMaps', main).innerHTML = l.map(function (m) { return '<button type="button" class="pick' + (same(m, map) ? ' on' : '') + '" data-map="' + esc(m) + '">' + esc(m) + '</button>'; }).join('') +
        (own && !/[\s?\/]/.test(own) && !l.some(function (m) { return same(m, own); }) ? '<button type="button" class="pick' + (same(own, map) ? ' on' : '') + '" data-map="' + esc(own) + '">' + t('KcUse', own) + '</button>' : '') +
        (l.length || own ? '' : '<span class="muted">' + t('NoMatch') + '</span>');
      $('#cGo', main).disabled = !map;
      $('#cSel', main).textContent = map || '-';
    }
    function draw(d) {
      D = d;
      map = d.map;
      game = d.game;
      var l = optList(d.opts), diff = optOf(l, 'Difficulty'), len = optOf(l, 'GameLength');
      var rest = l.filter(function (x) { return !same(x[0], 'Difficulty') && !same(x[0], 'GameLength'); });
      var games = [[d.cd, 'CD Evolved']];
      if (!same(d.game, d.cd) && !d.games.some(function (g) { return same(g.c, d.game); })) { games.push([d.game, esc(d.game)]); }
      d.games.forEach(function (g) { games.push([g.c, k(g.n)]); });
      var muts = d.muts.slice();
      d.now.forEach(function (c) { if (!muts.some(function (m) { return same(m.c, c); })) { muts.push({ c: c, n: c, d: '', g: '' }); } });
      var keep = [['', t('KcKeep')]];
      main.innerHTML = head('NavChange', t('KcSub')) + '<div class="cols even"><section class="card"><div class="hd"><h2>' + k('Map') + '</h2><b class="mono" id="cSel"></b></div>' +
        '<label class="fld">' + t('KcGame') + '<select class="in" id="cGame">' + options(games, games.filter(function (g) { return same(g[0], game); })[0][0]) + '</select></label><div class="tplwarn hidden" id="cWarn" style="padding-left:14px">' + t('KcNotCD') + '</div>' +
        '<input class="in" type="search" id="cFind" placeholder="' + esc(tx('KcFind')) + '" aria-label="' + esc(tx('KcFind')) + '"><div class="picks" id="cMaps"></div></section>' +
        '<div class="col"><section class="card"><div class="hd"><h2>' + t('NavGroupMatch') + '</h2></div><div class="cols even" style="gap:12px"><label class="fld">' + k('Game Difficulty') + '<select class="in" id="cDiff">' +
        options(keep.concat(names('DifficultyNames').map(function (n, i) { return [i, esc(n)]; })), diff === '' ? '' : Math.round(+diff)) + '</select></label><label class="fld">' + k('Game Length') + '<select class="in" id="cLen">' +
        options(keep.concat(names('LengthNames').slice(0, 3).map(function (n, i) { return [i, esc(n)]; })), len) + '</select></label></div>' +
        '<label class="fld"><b>' + t('KcOpts') + '</b><input class="in mono" id="cOpts" value="' + esc(optText(rest)) + '" placeholder="Template=roguelite"><span>' + t('KcOptsHelp', d.deny.join(', ')) + '</span></label></section>' +
        (muts.length ? '<section class="card"><div class="hd"><h2>' + k('Mutators') + '</h2></div><div class="checks">' + muts.map(function (m) {
          return '<label class="chk" title="' + esc(m.d) + '"><input type="checkbox" data-mut="' + esc(m.c) + '" data-g="' + esc(m.g) + '"' + (d.now.some(function (c) { return same(c, m.c); }) ? ' checked' : '') + '> <span>' + esc(m.n) + (m.n !== m.c ? ' <span class="csub mono">' + esc(m.c) + '</span>' : '') + '</span></label>';
        }).join('') + '</div></section>' : '') +
        '<div class="row"><button class="btn pri" type="button" id="cGo">' + t('KcGo') + '</button></div></div></div>';
      drawMaps();
    }
    function go() {
      var muts = $$('[data-mut]', main).filter(function (c) { return c.checked; }).map(function (c) { return c.getAttribute('data-mut'); });
      var l = optList($('#cOpts', main).value), df = $('#cDiff', main).value, ln = $('#cLen', main).value;
      if (df !== '') { l.unshift(['Difficulty', df]); }
      if (ln !== '') { l.unshift(['GameLength', ln]); }
      ask(t('KcAsk', map), t('KcGo'), true).then(function (ok) {
        if (!ok) { return; }
        post('change', { map: map, game: game, muts: muts.join(','), opts: '?' + optText(l) }, true).then(function (r) {
          if (warned(r)) { knotes(r); return; }
          going = Date.now();
          main.innerHTML = head('NavChange') + '<div class="banner"><p><b>' + t('KcWait', map) + '</b></p><p class="muted" style="margin:0">' + t('KcWaitHelp') + '</p></div>';
        }).catch(fail);
      });
    }
    return {
      status: function (s) {
        if (going && Date.now() - going > 10000 && (!s.running || same(s.map, map))) { going = 0; location.hash = '#/dashboard'; }
      },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavChange', t('KcSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.oninput = function (e) { if (e.target.id === 'cFind') { find = e.target.value.trim(); drawMaps(); } };
        m.onchange = function (e) {
          var c = e.target;
          if (c.id === 'cGame') {
            game = c.value;
            $('#cWarn', main).classList.toggle('hidden', same(game, D.cd));
            if (prefixes().indexOf(map.split('-')[0].toUpperCase()) < 0) { map = ''; }
            drawMaps();
          } else if (c.checked && c.getAttribute('data-g')) {   // one mutator of a group at a time
            $$('[data-mut]', main).forEach(function (x) { if (x !== c && x.getAttribute('data-g') === c.getAttribute('data-g')) { x.checked = false; } });
          }
        };
        m.onclick = function (e) {
          var b = e.target.closest('button');
          if (!b || !D) { return; }
          if (b.hasAttribute('data-map')) { map = b.getAttribute('data-map'); drawMaps(); }
          else if (b.id === 'cGo') { go(); }
        };
        kpage('NavChange', 'change', draw, m).catch(fail);
      }
    };
  };

  /* ================================================================ console */

  PAGES.console = function () {
    var main, past = [], at = 0;

    function run(cmd) {
      var out = $('#kOut', main), el = h('div', { 'class': 'kcmd' }, '<div class="acc">&gt; ' + esc(cmd) + '</div>'), body = h('pre', null, '&hellip;');
      el.appendChild(body);
      out.appendChild(el);
      past.push(cmd);
      at = past.length;
      out.classList.remove('hidden');
      post('console', { cmd: cmd }, true).then(function (r) {
        if (!r.notes) { throw new Error('no answer'); }
        body.innerHTML = r.out ? (r.denied ? k(r.out) : esc(r.out)) : '<span class="muted">' + t('KoNone') + '</span>';
        body.classList.toggle('neg', !!r.denied);
        out.scrollTop = out.scrollHeight;
      }).catch(function (e) { body.innerHTML = '<span class="neg">' + t('Failed') + '</span>'; fail(e); });
    }
    return {
      render: function (m) {
        main = m;
        if (!can('console')) { noRight(m, 'NavConsole'); return; }
        dict().then(function () {
          m.innerHTML = head('NavConsole', t('KoSub')) + '<section class="card"><div class="kout hidden" id="kOut"></div><form class="row" id="kForm"><input class="in mono grow" id="kCmd" autocomplete="off" spellcheck="false" aria-label="' + esc(tx('NavConsole')) + '"><button class="btn pri" type="submit">' + t('KoRun') + '</button></form><p class="muted" style="margin:0">' +
            k('Note: not all console commands will return information. This does not mean that they were not executed.') + '</p></section>';
          var f = $('#kCmd', m);
          $('#kForm', m).onsubmit = function (e) { e.preventDefault(); if (f.value.trim()) { run(f.value.trim()); f.value = ''; } };
          f.onkeydown = function (e) {
            if (e.key !== 'ArrowUp' && e.key !== 'ArrowDown') { return; }
            e.preventDefault();
            at = Math.min(past.length, Math.max(0, at + (e.key === 'ArrowUp' ? -1 : 1)));
            f.value = past[at] || '';
          };
          f.focus();
        });
      }
    };
  };

  /* ================================================================ passwords, bans, IP rules */

  PAGES.access = function () {
    var main, D, tab = '', find = '', was = null, busy = false, gone = false;

    function tabs() {
      return [['passwords', k('Passwords')], ['bans', k('Banned IDs') + (D.total ? '<span class="n">' + D.total + '</span>' : '')], ['session', k('Session Bans') + (D.session && D.session.length ? '<span class="n">' + D.session.length + '</span>' : '')], ['ip', k('IP Masks')]].filter(function (x) { return can(x[0]); });
    }
    function load(keep) {
      return kpage('NavAccess', 'access', function (d) {
        var old = D && D.bans ? D.bans.length : 0;
        D = d;
        if (!tab) { tab = (tabs()[0] || [''])[0]; }
        if (keep && old > (d.bans || []).length && d.total > d.bans.length) { return more(old).then(draw); }
        draw();
      }, main);
    }
    /* the bans come a part at a time */
    function more(upTo) {
      if (!D.bans || D.bans.length >= Math.min(upTo, D.total)) { return Promise.resolve(); }
      return get('access?from=' + D.bans.length).then(function (d) {
        if (!d.bans || !d.bans.length) { return; }
        D.bans = D.bans.concat(d.bans);
        D.total = d.total;
        return more(upTo);
      });
    }
    function pwCard(kind, title, help, on) {
      return '<section class="card"><form data-pw="' + kind + '" style="display:contents"><div class="hd"><h2>' + title + '</h2>' + (on === null ? '' : '<span class="chip' + (on ? ' pos' : '') + '">' + t(on ? 'KpSet' : 'KpNone') + '</span>') + '</div><p class="muted" style="margin:0">' + help + '</p>' +
        '<label class="fld">' + t('KpNew') + '<input class="in" type="password" name="a" autocomplete="new-password" required></label><label class="fld">' + t('KpAgain') + '<input class="in" type="password" name="b" autocomplete="new-password" required></label>' +
        '<div class="row"><button class="btn pri" type="submit">' + t('Save') + '</button>' + (kind === 'gamepw' && on ? '<button class="btn danger" type="button" data-do="nopw">' + t('KpRemove') + '</button>' : '') + '</div></form></section>';
    }
    function person(x) {
      return '<b>' + (esc(x.name) || '<span class="muted">-</span>') + '</b><div class="csub mono">' + (x.steam ? '<a href="https://steamcommunity.com/profiles/' + esc(x.steam) + '" target="_blank" rel="noopener noreferrer">' + esc(x.steam) + '</a>' : esc(x.id)) + '</div>';
    }
    function bans() {
      var f = find.toLowerCase(), l = D.bans.filter(function (x) { return !f || (x.name + ' ' + x.steam + ' ' + x.id).toLowerCase().indexOf(f) >= 0; });
      return (l.length ? '<div class="tbl-w"><table class="tbl"><tbody>' + l.map(function (x) {
        return '<tr><td>' + person(x) + '</td><td style="text-align:right"><button class="btn sm" type="button" data-unban="' + esc(x.id) + '">' + o('ChatBtnUnban') + '</button></td></tr>';
      }).join('') + '</tbody></table></div>' : '<div class="empty">' + (D.bans.length ? t('NoMatch') : k('No bans')) + '</div>') +
        (D.bans.length < D.total ? '<div class="row"><button class="btn" type="button" data-do="more">' + t('RecMore') + '</button><button class="btn" type="button" data-do="all">' + t('RecMoreAll') + '</button><span class="muted">' + t('RecCount', D.bans.length, D.total) + '</span></div>' : '');
    }
    function draw() {
      var html = '';
      if (tab === 'passwords' && D.pw) {
        html = '<div class="cols even">' + pwCard('gamepw', k('Game Password'), t('KpGameHelp'), D.pw.game) + pwCard('adminpw', k('Administration Password'), t('KpAdminHelp'), D.pw.admin) + '</div>';
      } else if (tab === 'bans' && D.bans) {
        html = '<div class="cols"><section class="card"><div class="hd"><h2>' + k('Banned IDs') + ' <span class="n">' + D.total + '</span></h2><button class="btn sm" type="button" data-do="export"' + (D.total ? '' : ' disabled') + '>' + k('Export') + '</button></div>' +
          (D.total ? '<input class="in" type="search" id="bFind" value="' + esc(find) + '" placeholder="' + esc(tx('PlFind')) + '" aria-label="' + esc(tx('PlFind')) + '">' : '') + '<div id="bList">' + bans() + '</div></section>' +
          '<div class="col"><section class="card"><div class="hd"><h2>' + k('Add a new ban') + '</h2></div><label class="fld"><textarea class="in mono" id="bIds" rows="4" spellcheck="false" placeholder="76561190000000000" aria-label="Steam ID"></textarea><span>' + t('KbAddHelp') + '</span></label><div class="row"><button class="btn pri" type="button" data-do="ban">' + k('Add ban') + '</button></div></section>' +
          '<section class="card"><div class="hd"><h2>' + k('Import Bans') + '</h2></div><p class="muted" style="margin:0">' + t('KbImportHelp') + '</p><label class="fld">' + t('KbFile') + '<input class="in file" type="file" id="bFile" accept=".json,.txt,.csv,application/json,text/plain"></label>' +
          '<label class="fld">' + t('KbUrl') + '<span class="row"><input class="in grow" type="url" id="bUrl" placeholder="https://"><button class="btn" type="button" data-do="import"' + (busy ? ' disabled' : '') + '>' + (busy ? k('Downloading') : k('Import')) + '</button></span></label></section></div></div>';
      } else if (tab === 'session') {
        html = '<section class="card"><div class="hd"><h2>' + k('Session Bans') + '</h2></div><p class="muted" style="margin:0">' + t('KsesHelp') + '</p>' + (!D.session ? '<div class="empty">' + k('Session bans are not available with the current access control.') + '</div>' :
          D.session.length ? '<div class="tbl-w"><table class="tbl"><tbody>' + D.session.map(function (x) {
            return '<tr><td>' + person(x) + '</td><td style="text-align:right"><span class="acts1">' + (can('bans') ? '<button class="btn sm" type="button" data-perm="' + esc(x.id) + '">' + k('Make this ban permanent') + '</button>' : '') + '<button class="btn sm" type="button" data-unses="' + esc(x.id) + '">' + o('ChatBtnUnban') + '</button></span></td></tr>';
          }).join('') + '</tbody></table></div>' : '<div class="empty">' + k('No session bans.') + '</div>') + '</section>';
      } else if (tab === 'ip' && D.ip) {
        var w = was != null ? was.split(',') : ['DENY', ''];
        html = '<div class="cols"><section class="card"><div class="hd"><h2>' + k('IP Masks') + ' <span class="n">' + D.ip.length + '</span></h2></div>' + (D.ip.length ? '<div class="tbl-w"><table class="tbl"><tbody>' + D.ip.map(function (x) {
          var p = x.split(/[,;]/), yes = same(p[0], 'ACCEPT');
          return '<tr><td><span class="chip ' + (yes ? 'pos' : 'bad') + '">' + k(yes ? 'Accept' : 'Deny') + '</span></td><td class="mono">' + esc(p[1]) + '</td><td style="text-align:right"><span class="acts1"><button class="btn sm" type="button" data-ipedit="' + esc(x) + '">' + o('EditText') + '</button><button class="btn sm danger" type="button" data-ipdel="' + esc(x) + '">' + o('DeleteText') + '</button></span></td></tr>';
        }).join('') + '</tbody></table></div>' : '<div class="empty">' + t('KiNone') + '</div>') + '</section>' +
          '<section class="card"><form id="iForm" style="display:contents"><div class="hd"><h2>' + (was != null ? esc(w[1]) : k('Add a new policy')) + '</h2></div><label class="fld">' + k('Policy') + '<select class="in" name="policy">' + options([['DENY', k('Deny')], ['ACCEPT', k('Accept')]], w[0].toUpperCase()) + '</select></label>' +
          '<label class="fld">' + k('IP Mask') + '<input class="in mono" name="mask" required value="' + esc(w[1]) + '" placeholder="203.0.113.*"></label><p class="muted" style="margin:0">' + t('KiHelp') + '</p><div class="row"><button class="btn pri" type="submit">' + (was != null ? t('Save') : k('Add policy')) + '</button>' + (was != null ? '<button class="btn" type="button" data-do="noedit">' + t('Cancel') + '</button>' : '') + '</div></form></section></div>';
      }
      main.innerHTML = head('NavAccess', t('KbSub')) + tabsHtml(tabs(), tab) + html;
    }
    function send(d) { return post('access', d, true).then(knotes).then(function () { return load(true); }).catch(fail); }
    /* ids in parts; resolves to how many were new */
    function addIds(ids, quiet) {
      var sum = 0, p = Promise.resolve();
      function part(l) { p = p.then(function () { return post('access', { op: 'ban', ids: l.join(','), quiet: quiet ? '1' : '' }, true); }).then(function (r) { sum += r.added || 0; knotes(r); }); }
      for (var i = 0; i < ids.length; i += 60) { part(ids.slice(i, i + 60)); }
      return p.then(function () { return sum; });
    }
    function idsIn(text) {
      var seen = {}, l = [];
      function add(x) { x = String(x).trim(); if (x && !seen[x.toLowerCase()]) { seen[x.toLowerCase()] = true; l.push(x); } }
      try {   // KF2's own export: one of the two ids is enough
        JSON.parse(text).bans.forEach(function (b) { if (b.uniqueNetId || b.steamId64) { add(b.uniqueNetId || b.steamId64); } });
      } catch (e) { l = []; seen = {}; }
      if (!l.length) { (text.match(/0x[0-9a-f]{16}\b|\b7656\d{13}\b/gi) || []).forEach(add); }
      return l;
    }
    function waitImport() {
      setTimeout(function () {
        if (gone) { return; }
        post('access', { op: 'importing' }).then(function (r) {
          knotes(r);
          if (r.busy) { waitImport(); return; }
          busy = false;
          return load(true);
        }).catch(function (e) { busy = false; fail(e); });
      }, 1200);
    }
    return {
      leave: function () { gone = true; },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavAccess', t('KbSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.oninput = function (e) { if (e.target.id === 'bFind') { find = e.target.value.trim(); $('#bList', main).innerHTML = bans(); } };
        m.onchange = function (e) {
          var f = e.target.id === 'bFile' && e.target.files[0];
          if (!f) { return; }
          f.text().then(function (s) {
            var l = idsIn(s);
            if (!l.length) { toast(k('Downloaded file did not contain ban information.'), true); return; }
            return ask(t('KbFileAsk', l.length), k('Import')).then(function (ok) {
              if (!ok) { return; }
              return addIds(l, true).then(function (n) { toast(k('Added ' + n + ' new ban(s).')); return load(true); });
            });
          }).catch(fail);
          e.target.value = '';
        };
        m.onsubmit = function (e) {
          var f = e.target, d;
          e.preventDefault();
          if (f.hasAttribute('data-pw')) {
            if (f.elements.a.value !== f.elements.b.value) { toast(k('Passwords do not match.'), true); return; }
            send({ op: f.getAttribute('data-pw'), pw: f.elements.a.value });
          } else if (f.id === 'iForm') {
            d = { op: 'ip', policy: f.elements.policy.value, mask: f.elements.mask.value.trim(), was: was || '' };
            post('access', d, true).then(knotes).then(function (r) { if (!warned(r)) { was = null; return load(true); } }).catch(fail);
          }
        };
        m.onclick = function (e) {
          var b = e.target.closest('button'), a, l;
          if (!b || !D) { return; }
          if (b.hasAttribute('data-tab')) { tab = b.getAttribute('data-tab'); was = null; draw(); return; }
          if ((a = b.getAttribute('data-unban'))) {
            l = D.bans.filter(function (x) { return x.id === a; })[0] || {};
            ask(t('KbUnbanAsk', l.name || l.steam || a), o('ChatBtnUnban')).then(function (ok) { if (ok) { send({ op: 'unban', id: a }); } });
          } else if ((a = b.getAttribute('data-unses'))) { send({ op: 'unsession', id: a }); }
          else if ((a = b.getAttribute('data-perm'))) { send({ op: 'ban', ids: a }); }
          else if ((a = b.getAttribute('data-ipedit'))) { was = a; draw(); }
          else if ((a = b.getAttribute('data-ipdel'))) { ask('<span class="mono">' + esc(a) + '</span><br>' + t('KiDelAsk'), o('DeleteText'), true).then(function (ok) { if (ok) { was = null; send({ op: 'ipdel', was: a }); } }); }
          else if ((a = b.getAttribute('data-do'))) {
            if (a === 'nopw') { ask(t('KpRemoveAsk'), t('KpRemove'), true).then(function (ok) { if (ok) { send({ op: 'gamepw', pw: '' }); } }); }
            else if (a === 'noedit') { was = null; draw(); }
            else if (a === 'more') { more(D.bans.length + 100).then(draw).catch(fail); }
            else if (a === 'all') { more(D.total).then(draw).catch(fail); }
            else if (a === 'ban') {
              l = linesOf($('#bIds', main).value.replace(/[,;]/g, '\n')).map(function (x) { return (x.match(/7656\d{13}|0x[0-9a-f]+/i) || [x.replace(/\s/g, '')])[0]; });
              if (l.length) { addIds(l).then(function () { return load(true); }).catch(fail); }
            } else if (a === 'export') {
              more(D.total).then(function () {
                download('server-bans.json', JSON.stringify({ serverName: D.server, timestamp: new Date().toISOString(), bans: D.bans.map(function (x) { return { uniqueNetId: x.id, steamId64: x.steam || '', steamName: x.name || '' }; }) }, null, 1), 'application/json');
                draw();
              }).catch(fail);
            } else if (a === 'import' && $('#bUrl', main).value.trim()) {
              l = $('#bUrl', main).value.trim();
              busy = true;
              draw();
              post('access', { op: 'import', url: l }, true).then(function (r) { knotes(r); if (r.busy) { waitImport(); } else { busy = false; draw(); } }).catch(function (e2) { busy = false; draw(); fail(e2); });
            }
          }
        };
        load().catch(fail);
      }
    };
  };

  /* ================================================================ KF2's settings */

  PAGES.kf2 = function () {
    var main, D, kind = '', cls = '', first = {}, live = true;
    var KINDS = [['general', 'General'], ['gametypes', 'Gametypes'], ['mutators', 'Mutators'], ['welcome', 'Welcome Screen'], ['actors', 'Server Actors'], ['webadmin', 'WebAdmin Settings']];

    function shown() { return KINDS.filter(function (x) { return can(x[0]); }); }
    function api() { return kind === 'welcome' ? 'kf2welcome' : kind === 'actors' ? 'actors' : 'kf2set?kind=' + kind + '&c=' + encodeURIComponent(cls); }
    function load() {
      $('#kBody', main).innerHTML = '<div class="empty">' + t('Loading') + '</div>';
      $('#kPend', main).classList.add('hidden');
      first = {};
      var asked = kind + cls;
      return Promise.all([get(api()), dict()]).then(function (r) {
        if (asked !== kind + cls) { return; }   // another tab by now
        if (r[0].denied) { $('#kBody', main).innerHTML = '<div class="banner">' + t('KNoRight') + '</div>'; return; }
        D = r[0];
        $('#kBody', main).innerHTML = kind === 'welcome' ? welcome() : kind === 'actors' ? actors() : settings();
        first = values();
        mark();
      });
    }

    function num(v) { return /^-?\d*\.\d+$/.test(v) ? String(+(+v).toFixed(4)) : v; }   // KF2 writes 0.6000
    function control(s) {
      var id = ' data-s="' + esc(s.k) + '"', l;
      if (s.type === 'sel') {
        l = s.o.map(function (x) { return [num(x[0]), k(x[1] === x[0] ? num(x[1]) : x[1])]; });
        if (!l.some(function (x) { return x[0] === num(s.v); })) { l.unshift([num(s.v), esc(num(s.v))]); }
        return '<select class="in"' + id + '>' + options(l, num(s.v)) + '</select>';
      }
      if (s.type === 'num') {
        return '<input class="in" type="number"' + id + ' value="' + esc(num(s.v)) + '" step="' + (s.int ? 1 : 'any') + '"' + (s.max != null ? ' min="' + s.min + '" max="' + s.max + '"' : '') + '>' + (s.max != null && s.max < 9999 ? '<span class="csub">' + s.min + ' - ' + s.max + '</span>' : '');
      }
      if (s.type === 'area') { return '<textarea class="in mono" rows="4" spellcheck="false"' + id + '>' + esc(s.v) + '</textarea>'; }
      return '<input class="in"' + id + ' value="' + esc(s.v) + '"' + (s.len > 0 ? ' maxlength="' + s.len + '"' : '') + '>';
    }
    function settings() {
      var html = '', list;
      if (D.list) {
        list = D.list.map(function (x) { return [x.c, esc(kx(x.n)) + (x.n === x.c ? '' : ' - ' + esc(x.c))]; });
        if (kind === 'gametypes' && !D.list.some(function (x) { return same(x.c, D.game); })) { list.unshift([D.game, 'CD Evolved - ' + esc(D.game)]); }
        if (kind === 'mutators') { list.unshift(['', list.length ? '-' : t('KsNoMut')]); }
        html += '<div class="toolbar"><select class="in" id="kCls" aria-label="' + k(kind === 'mutators' ? 'Mutators' : 'Gametypes') + '">' + options(list, cls || (kind === 'gametypes' ? D.game : '')) + '</select></div>';
        if (kind === 'gametypes') { html += '<p class="muted" style="margin:0 0 14px">' + t('KsCd') + '</p>'; }
      }
      if (D.own) { return html + '<div class="banner"><p style="margin:0">' + t('KsOwn', tx('NavOld')) + '</p></div>'; }
      if (!D.groups) { return html + (kind === 'mutators' ? '' : '<div class="empty">' + k('Unable to load settings.') + '</div>'); }
      if (D.live) { html += '<label class="chk" style="margin-bottom:14px"><input type="checkbox" id="kLive"' + (live ? ' checked' : '') + '> ' + t('KsLive') + '</label>'; }
      return html + '<div class="col">' + D.groups.map(function (g) {
        return '<section class="card" style="gap:0"><div class="hd"><h2>' + k(g.n) + '</h2></div>' + g.s.map(function (s) {
          var tip = kx(s.tip);
          return '<div class="srow"><div><div class="nm"><b>' + k(s.n || s.k) + '</b><span class="key">' + esc(s.k) + '</span></div>' + (tip ? '<div class="hp">' + esc(tip.replace('Red Orchestra 2', 'Killing Floor 2')) + '</div>' : '') + '</div><div class="ctl">' + control(s) + '</div></div>';
        }).join('') + '</section>';
      }).join('') + '</div>';
    }
    function welcome() {
      function color(key) { return '<label class="fld">' + t('KwColor') + '<input class="in" type="color" data-s="' + key + '" value="' + esc(D[key]) + '"></label>'; }
      function text(key, label, rows) { return '<label class="fld grow">' + label + (rows ? '<textarea class="in" rows="' + rows + '" data-s="' + key + '">' + esc(D[key]) + '</textarea>' : '<input class="in" data-s="' + key + '" value="' + esc(D[key]) + '">') + '</label>'; }
      return '<p class="muted" style="margin:0 0 14px">' + t('KwSub') + ' <a href="#/welcome">' + t('NavWelcome') + '</a></p><section class="card">' + text('banner', k('Banner image') + ' (URL)') +
        '<div class="row" style="align-items:flex-start;flex-wrap:nowrap">' + text('motto', k('Clan motto'), 2) + color('mottoColor') + '</div><div class="row" style="align-items:flex-start;flex-wrap:nowrap">' + text('motd', k('Message of the day'), 5) + color('motdColor') + '</div>' +
        '<div class="row" style="align-items:flex-start;flex-wrap:nowrap">' + text('link', k('Web link') + ' (URL)') + color('linkColor') + '</div></section>';
    }
    function actors() {
      return '<section class="card"><p class="muted" style="margin:0">' + t('KaSub', D.web) + '</p><label class="fld"><b>' + k('Server Actors') + '</b><textarea class="in mono" rows="10" spellcheck="false" data-s="list" placeholder="Package.Class">' + esc(D.list.join('\n')) + '</textarea></label></section>';
    }
    function values() { var v = {}; $$('[data-s]', main).forEach(function (e) { v[e.getAttribute('data-s')] = e.value; }); return v; }
    function changed() { var v = values(); return Object.keys(v).filter(function (x) { return v[x] !== first[x]; }); }
    function mark() {
      var l = changed(), p = $('#kPend', main);
      $$('[data-s]', main).forEach(function (e) { e.classList.toggle('changed', l.indexOf(e.getAttribute('data-s')) >= 0); });
      p.classList.toggle('hidden', !l.length);
      if (l.length) { $('b', p).innerHTML = t('PendingCount', l.length); $('span', p).innerHTML = kind === 'actors' ? '' : esc(l.join(', ')); }
    }
    function save() {
      var v = values(), l = changed(), bad = $$('[data-s]', main).filter(function (e) { return !e.checkValidity(); })[0], d, p;
      if (bad) { bad.reportValidity(); return; }
      if (kind === 'actors') { p = postList('actors', {}, linesOf(v.list)); }
      else if (kind === 'welcome') { p = post('kf2welcome', v, true); }
      else {
        d = { kind: kind, c: cls, live: live ? '1' : '' };
        l.forEach(function (x) { d['s.' + x] = v[x]; });
        p = post('kf2set', d, true);
      }
      return p.then(knotes).then(function (r) { if (!warned(r)) { return load(); } }).catch(fail);
    }
    function open(k1, c) {
      if (changed().length && !window.confirm(tx('LeaveWarn'))) { return false; }
      kind = k1;
      cls = c;
      $$('.tabs button', main).forEach(function (b) { b.classList.toggle('on', b.getAttribute('data-tab') === kind); });
      load().catch(fail);
      return true;
    }
    return {
      dirty: function () { return changed().length > 0; },
      render: function (m) {
        main = m;
        dict().then(function () {
          var l = shown(), ask1 = (location.hash.split('?')[1] || '');
          if (!l.length) { noRight(m, 'NavKf2Set'); return; }
          kind = l.some(function (x) { return x[0] === ask1; }) ? ask1 : l[0][0];
          m.innerHTML = head('NavKf2Set', t('KsSub', tx('NavSettings'))) + tabsHtml(l.map(function (x) { return [x[0], k(x[1])]; }), kind) + '<div id="kBody"></div>' + pendBar('kPend');
          m.oninput = function () { mark(); };
          m.onchange = function (e) {
            if (e.target.id === 'kCls' && !open(kind, e.target.value)) { e.target.value = cls || D.game; }
            else if (e.target.id === 'kLive') { live = e.target.checked; }
          };
          m.onclick = function (e) {
            var b = e.target.closest('button');
            if (!b) { return; }
            if (b.hasAttribute('data-tab')) { open(b.getAttribute('data-tab'), ''); }
            else if (b.getAttribute('data-pend') === '1') { save(); }
            else if (b.getAttribute('data-pend') === '0') { $$('[data-s]', main).forEach(function (x) { x.value = first[x.getAttribute('data-s')]; }); mark(); }
          };
          return load();
        }).catch(fail);
      }
    };
  };

  /* ================================================================ KF2's map lists */

  PAGES.maplist = function () {
    var main, D, at = 0, now = [], find = '', pre = '';

    function load() {
      return kpage('NavMapList', 'maplist', function (d) {
        D = d;
        at = Math.min(at, d.lists.length - 1);
        if (at < 0 && d.lists.length) { at = 0; }
        now = (d.lists[at] || []).slice();
        draw();
      }, main);
    }
    function was() { return at >= 0 ? D.lists[at] || [] : []; }
    function dirty() { return !!D && now.join('\n') !== was().join('\n'); }
    function free() {
      var f = find.toLowerCase();
      return D.maps.filter(function (m) { return (!pre || pre.split('|').indexOf(m.split('-')[0].toUpperCase()) >= 0) && m.toLowerCase().indexOf(f) >= 0 && !now.some(function (n) { return same(n.split('?')[0], m); }); });
    }
    function drawFree() {
      var l = free(), own = find.trim(), all = l.some(function (m) { return same(m, own); }) || now.some(function (n) { return same(n.split('?')[0], own); });
      $('#mFree', main).innerHTML = l.map(function (m) { return '<button type="button" class="pick" data-add="' + esc(m) + '">+ ' + esc(m) + '</button>'; }).join('') + (own && !all && !/[\s\/]/.test(own) ? '<button type="button" class="pick" data-add="' + esc(own) + '">+ ' + esc(own) + '</button>' : '') || '<span class="muted">' + t('KmAll') + '</span>';
    }
    function drawNow() {
      $('#mNow', main).innerHTML = now.map(function (m, i) {
        return '<div class="h"><span class="muted">' + (i + 1) + '</span><span class="t mono">' + esc(m) + '</span><span class="acts1"><button class="btn sm" type="button" data-up="' + i + '" aria-label="' + esc(tx('WelUp')) + '" title="' + esc(tx('WelUp')) + '"' + (i ? '' : ' disabled') + '>&uarr;</button><button class="btn sm" type="button" data-down="' + i + '" aria-label="' + esc(tx('WelDown')) + '" title="' + esc(tx('WelDown')) + '"' + (i < now.length - 1 ? '' : ' disabled') + '>&darr;</button><button class="btn sm danger" type="button" data-out="' + i + '" aria-label="' + esc(ox('DeleteText')) + '" title="' + esc(ox('DeleteText')) + '">&times;</button></span></div>';
      }).join('') || '<div class="empty">' + t('KmEmpty') + '</div>';
      $('#mN', main).textContent = now.length;
      var p = $('#mPend', main);
      p.classList.toggle('hidden', !dirty());
      $('b', p).innerHTML = t('KmSaveNote');
      drawFree();
    }
    function draw() {
      var games = [['', t('RecAnyMap')]], seen = {};
      D.games.forEach(function (g) { var p = g.p.toUpperCase(); if (p && !seen[p]) { seen[p] = true; games.push([p, esc(p.split('|').join(', ')) + '-']); } });
      main.innerHTML = head('NavMapList', t('KmSub')) + '<div class="tabs">' + D.lists.map(function (l, i) { return '<button type="button" data-list="' + i + '"' + (i === at ? ' class="on"' : '') + '>' + k('Map list #' + (i + 1)) + (i === D.active ? ' <span class="chip pos">' + t('KmInUse') + '</span>' : '') + '</button>'; }).join('') +
        '<button type="button" data-list="-1"' + (at < 0 ? ' class="on"' : '') + '>+ ' + t('KmNew') + '</button></div>' +
        '<div class="cols even"><section class="card"><div class="hd"><h2>' + (at < 0 ? t('KmNew') : k('Map list #' + (at + 1))) + ' <span class="n" id="mN"></span></h2><span class="row">' + (at >= 0 && at !== D.active ? '<button class="btn sm" type="button" data-do="use">' + t('KmUse') + '</button>' : '') + (at >= 0 && D.lists.length > 1 ? '<button class="btn sm danger" type="button" data-do="delete">' + o('DeleteText') + '</button>' : '') + '</span></div><div class="hist" id="mNow"></div></section>' +
        '<section class="card"><div class="hd"><h2>' + k('Available Maps') + '</h2><button class="btn sm" type="button" data-do="addall">' + t('KmAddAll') + '</button></div><div class="row"><input class="in grow" type="search" id="mFind" value="' + esc(find) + '" placeholder="' + esc(tx('KcFind')) + '" aria-label="' + esc(tx('KcFind')) + '"><select class="in" id="mPre" aria-label="' + k('Gametypes') + '">' + options(games, pre) + '</select></div><div class="picks" id="mFree"></div></section></div>' + pendBar('mPend');
      drawNow();
    }
    function swap(i, j) { var x = now[i]; now[i] = now[j]; now[j] = x; drawNow(); }
    return {
      dirty: dirty,
      render: function (m) {
        main = m;
        m.innerHTML = head('NavMapList', t('KmSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.oninput = function (e) { if (e.target.id === 'mFind') { find = e.target.value.trim(); drawFree(); } };
        m.onchange = function (e) { if (e.target.id === 'mPre') { pre = e.target.value; drawFree(); } };
        m.onclick = function (e) {
          var b = e.target.closest('button'), a;
          if (!b || !D) { return; }
          if (b.hasAttribute('data-list')) {
            if (dirty() && !window.confirm(tx('LeaveWarn'))) { return; }
            at = +b.getAttribute('data-list');
            now = was().slice();
            draw();
          } else if (b.hasAttribute('data-add')) { now.push(b.getAttribute('data-add')); drawNow(); }
          else if (b.hasAttribute('data-out')) { now.splice(+b.getAttribute('data-out'), 1); drawNow(); }
          else if (b.hasAttribute('data-up')) { a = +b.getAttribute('data-up'); swap(a, a - 1); }
          else if (b.hasAttribute('data-down')) { a = +b.getAttribute('data-down'); swap(a, a + 1); }
          else if (b.getAttribute('data-pend') === '0') { now = was().slice(); drawNow(); }
          else if (b.getAttribute('data-pend') === '1') {
            if (!now.length) { toast(t('KmEmpty'), true); return; }
            a = at < 0 ? D.lists.length : at;
            postList('maplist', { op: 'save', i: at }, now).then(knotes).then(function (r) { if (!warned(r)) { at = a; return load(); } }).catch(fail);
          } else if (b.getAttribute('data-do') === 'addall') { now = now.concat(free()); drawNow(); }
          else if (b.getAttribute('data-do') === 'use') { post('maplist', { op: 'use', i: at }).then(knotes).then(load).catch(fail); }
          else if (b.getAttribute('data-do') === 'delete') {
            ask('<b>' + k('Map list #' + (at + 1)) + '</b><br>' + k('delete this map cycle?'), o('DeleteText'), true).then(function (ok) { if (ok) { post('maplist', { op: 'delete', i: at }).then(knotes).then(function () { at = 0; return load(); }).catch(fail); } });
          }
        };
        load().catch(fail);
      }
    };
  };

  /* ================================================================ administrators */

  PAGES.admins = function () {
    var main, D;

    function load() {
      return kpage('NavAdmins', 'admins', function (d) { D = d; draw(); }, main);
    }
    function pages() {
      return [['/cde/*', 'CD Evolved']].concat(D.pages.filter(function (p) { return p[0].indexOf('/cde/') !== 0; }));
    }
    function draw() {
      if (!D.multi) {
        main.innerHTML = head('NavAdmins', t('KdSub')) + '<section class="card"><p style="margin:0">' + t('KdNotMulti') + '</p>' + (D.next ? '<p style="margin:0"><b>' + t(D.have ? 'KdWait' : 'KdDefault') + '</b></p>' : '') +
          (D.may && !(D.next && D.have) ? '<p class="muted" style="margin:0">' + t('KdHow') + '</p><form id="aStart" style="display:contents">' + nameField('Admin') + pwFields(true) + '<div class="row"><button class="btn pri" type="submit">' + t('KdStart') + '</button></div></form>' : '') + '</section>';
        return;
      }
      main.innerHTML = head('NavAdmins', t('KdSub'), '<button class="btn pri" type="button" data-do="new">+ ' + t('KdNew') + '</button>') + '<section class="card"><div class="tbl-w"><table class="tbl"><tbody>' + D.admins.map(function (a, i) {
        return '<tr><td><b>' + esc(a.id) + '</b>' + (same(a.id, D.me) ? ' <span class="chip acc">' + t('KdMe') + '</span>' : '') + (a.name ? '<div class="csub">' + esc(a.name) + '</div>' : '') + '</td><td><span class="chip' + (a.on ? ' pos' : ' bad') + '">' + k(a.on ? 'Enabled' : 'Disabled') + '</span></td><td>' + (a.only ? t('KdOnlyN', a.allow.length) : a.deny.length ? t('KdAllN', a.deny.length) : t('KdFull')) + '</td><td style="text-align:right"><span class="acts1"><button class="btn sm" type="button" data-edit="' + i + '">' + o('EditText') + '</button>' +
          (a.del && D.admins.length > 1 ? '<button class="btn sm danger" type="button" data-del="' + i + '">' + o('DeleteText') + '</button>' : '') + '</span></td></tr>';
      }).join('') + '</tbody></table></div>' + (D.admins.some(function (a) { return a.del; }) ? '' : '<p class="muted" style="margin:0">' + t('KdNoDelete') + '</p>') + '</section>';
    }
    function dialog(html, done) {
      var bg = h('div', { 'class': 'dlg-bg' }, '<form class="dlg wide" role="dialog" aria-modal="true">' + html + '<div class="row"><button class="btn" type="button" data-a="0">' + t('Cancel') + '</button><button class="btn pri" type="submit">' + t('Save') + '</button></div></form>'), f = $('form', bg);
      function close() { bg.remove(); document.removeEventListener('keydown', key); }
      function key(e) { if (e.key === 'Escape') { close(); } }
      bg.onclick = function (e) { if (e.target.closest('[data-a]')) { close(); } };
      f.onsubmit = function (e) {
        e.preventDefault();
        var d = done(f);
        if (!d) { return; }
        post('admins', d, true).then(knotes).then(function (r) { if (!warned(r)) { close(); return load(); } }).catch(fail);
      };
      document.addEventListener('keydown', key);
      document.body.appendChild(bg);
      return f;
    }
    function pwFields(need) {
      return '<div class="cols even" style="gap:12px"><label class="fld">' + t(need ? 'KpNew' : 'KdPw') + '<input class="in" type="password" name="a" autocomplete="new-password"' + (need ? ' required' : '') + '></label><label class="fld">' + t('KpAgain') + '<input class="in" type="password" name="b" autocomplete="new-password"' + (need ? ' required' : '') + '></label></div>';
    }
    function samePw(f) {
      if (f.elements.a.value === f.elements.b.value) { return true; }
      toast(k('Passwords do not match.'), true);
      return false;
    }
    function nameField(v) {
      return '<label class="fld"><b>' + k('Username') + '</b><input class="in" name="id" maxlength="32" pattern="[A-Za-z0-9_\\-]+" autocomplete="off" value="' + v + '" required><span>' + t('KdNameHelp') + '</span></label>';
    }
    function create() {
      dialog('<h2 style="margin:0;font-size:18px">' + t('KdNew') + '</h2>' + nameField('') + pwFields(true), function (f) {
        return samePw(f) && { op: 'create', id: f.elements.id.value.trim(), pw: f.elements.a.value };
      }).elements.id.focus();
    }
    function edit(a) {
      var f = dialog('<h2 style="margin:0;font-size:18px">' + esc(a.id) + '</h2><label class="fld"><b>' + t('KdShown') + '</b><input class="in" name="name" value="' + esc(a.name) + '"></label><label class="chk"><input type="checkbox" name="on"' + (a.on ? ' checked' : '') + '> ' + t('KdOn') + '</label>' + pwFields(false) +
        '<label class="chk"><input type="radio" name="only" value=""' + (a.only ? '' : ' checked') + '> ' + t('KdAll') + '</label><label class="chk"><input type="radio" name="only" value="1"' + (a.only ? ' checked' : '') + '> ' + t('KdOnly') + '</label><div class="checks" id="aPages"></div>' +
        '<details><summary class="muted" style="cursor:pointer">' + t('KdRaw') + '</summary><div class="cols even" style="gap:12px;margin-top:8px"><label class="fld">' + k('Allow') + '<textarea class="in mono" name="allow" rows="5" spellcheck="false">' + esc(a.allow.join('\n')) + '</textarea></label><label class="fld">' + k('Deny') + '<textarea class="in mono" name="deny" rows="5" spellcheck="false">' + esc(a.deny.join('\n')) + '</textarea></label></div><p class="muted" style="font-size:12px;margin-top:8px">' + t('KdRawHelp') + '</p></details>', function (x) {
        return samePw(x) && { op: 'save', id: a.id, name: x.elements.name.value.trim(), on: x.elements.on.checked ? '1' : '', pw: x.elements.a.value, only: x.elements.only.value, allow: linesOf(x.elements.allow.value).join('\n'), deny: linesOf(x.elements.deny.value).join('\n') };
      });
      /* the ticks write into the list they stand for: "only these" into allow, "except" into deny */
      function list() { return f.elements[f.elements.only.value ? 'allow' : 'deny']; }
      function ticks() {
        var l = linesOf(list().value);
        $('#aPages', f).innerHTML = pages().map(function (p) { return '<label class="chk"><input type="checkbox" data-p="' + esc(p[0]) + '"' + (l.indexOf(p[0]) >= 0 ? ' checked' : '') + '> <span>' + k(p[1]) + ' <span class="csub mono">' + esc(p[0]) + '</span></span></label>'; }).join('');
      }
      f.onchange = function (e) {
        var p = e.target.getAttribute('data-p'), l;
        if (p) {
          l = linesOf(list().value).filter(function (x) { return x !== p; });
          if (e.target.checked) { l.push(p); }
          list().value = l.join('\n');
        } else if (e.target.name === 'only' || e.target.name === 'allow' || e.target.name === 'deny') { ticks(); }
      };
      ticks();
    }
    return {
      leave: function () { $$('.dlg-bg').forEach(function (e) { e.remove(); }); },
      render: function (m) {
        main = m;
        m.innerHTML = head('NavAdmins', t('KdSub')) + '<div class="empty">' + t('Loading') + '</div>';
        m.onclick = function (e) {
          var b = e.target.closest('button'), a;
          if (!b || !D) { return; }
          if (b.getAttribute('data-do') === 'new') { create(); }
          else if (b.hasAttribute('data-edit')) { edit(D.admins[+b.getAttribute('data-edit')]); }
          else if (b.hasAttribute('data-del')) {
            a = D.admins[+b.getAttribute('data-del')];
            ask(t('KdDelAsk', a.id), o('DeleteText'), true).then(function (ok) { if (ok) { post('admins', { op: 'delete', id: a.id }, true).then(knotes).then(load).catch(fail); } });
          }
        };
        m.onsubmit = function (e) {
          var f = e.target;
          if (f.id !== 'aStart') { return; }
          e.preventDefault();
          if (samePw(f)) { post('admins', { op: 'start', id: f.elements.id.value.trim(), pw: f.elements.a.value }, true).then(knotes).then(function (r) { if (!warned(r)) { return load(); } }).catch(fail); }
        };
        load().catch(fail);
      }
    };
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
    document.documentElement.lang = wl || 'en';
    if (B.can && Object.keys(NEEDS).some(function (x) { return !mayOpen(x); })) {
      new MutationObserver(function () { hideLinks($('#main')); }).observe($('#main'), { childList: true, subtree: true });
    }
    renderNav();
    route();
  }).catch(function (e) {
    if (e && e.login) { showLogin(); return; }
    $('#main').innerHTML = '<div class="banner">CD Evolved WebAdmin v2: the server did not answer (' + esc(e && e.message || e) + ').</div>';
  });
})();
