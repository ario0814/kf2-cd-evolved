// The CD Chat page of the WebAdmin (xVoteWebApp.handleChat; ROADMAP #33).
// window.CDE_CHAT holds the log lines [time, kind, id, name, map, text], oldest
// first, the Steam IDs that are online, muted and banned, the flag words, the
// page texts (HTML in the visitor's language) and the address the actions post to.
// Kinds: S chat, M chat of a muted player, J joined, Q left, A admin action,
// R report (!cdreport: id and name are the reporter's, the text is
// "<id>\t<name>\t<reason>" of the reported player).
(function () {
  'use strict';
  var D = window.CDE_CHAT;
  if (!D) return;
  var T = D.t;
  function $(id) { return document.getElementById(id); }
  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return '&#' + c.charCodeAt(0) + ';'; }); }
  function fmt(html, v) { return html.split('%s').join(esc(v)); }
  function plain(html) { var e = document.createElement('textarea'); e.innerHTML = html; return e.value; }

  // ---- flag words: the same rules as CD_ChatLog.IsFlagged ----
  var NOT_WORD = /[^0-9a-z\u0080-\uffff]+/g;
  function squash(s) { return String(s).toLowerCase().replace(NOT_WORD, ''); }
  function words(s) { return String(s).toLowerCase().replace(NOT_WORD, ' ').trim(); }
  var rules = (D.words || []).map(function (w) {
    w = String(w).toLowerCase();
    return w.charAt(0) === '=' ? { whole: true, w: words(w.slice(1)), raw: w.slice(1).trim() } : { whole: false, w: squash(w), raw: w.trim() };
  }).filter(function (r) { return r.w; });
  function isFlagged(text) {
    if (!rules.length || !text) return false;
    var low = ' ' + words(text) + ' ', sq = squash(text);
    return rules.some(function (r) { return r.whole ? low.indexOf(' ' + r.w + ' ') >= 0 : sq.indexOf(r.w) >= 0; });
  }
  // the text with the words of the list that appear as written marked
  function marked(text) {
    var low = String(text).toLowerCase(), spans = [];
    rules.forEach(function (r) {
      if (!r.raw) return;
      for (var p = low.indexOf(r.raw); p >= 0; p = low.indexOf(r.raw, p + 1)) spans.push([p, p + r.raw.length]);
    });
    if (!spans.length) return esc(text);
    spans.sort(function (a, b) { return a[0] - b[0]; });
    var out = '', at = 0;
    spans.forEach(function (s) {
      if (s[1] <= at) return;
      var from = Math.max(s[0], at);
      out += esc(text.slice(at, from)) + '<mark>' + esc(text.slice(from, s[1])) + '</mark>';
      at = s[1];
    });
    return out + esc(text.slice(at));
  }

  // ---- data ----
  var lines = (D.lines || []).map(function (a, i) {
    var chat = a[1] === 'S' || a[1] === 'M', l = { i: i, t: a[0], k: a[1], id: a[2], name: a[3], map: a[4], text: a[5], chat: chat, f: chat && isFlagged(a[5]) };
    if (a[1] === 'R') {
      var r = String(a[5]).split('\t');
      l.target = r[0] || ''; l.targetName = r[1] || ''; l.text = r.slice(2).join('\t');
    }
    return l;
  });
  var online = D.online || [], muted = D.muted || [], banned = D.banned || [];
  var players = {};
  function player(id) {
    return players[id] || (players[id] = { id: id, name: '', names: [], lines: 0, flagged: 0, reported: 0, last: '' });
  }
  lines.forEach(function (l) {
    if (!l.id) return;
    var p = player(l.id);
    if (l.name) {
      p.name = l.name;
      if (p.names.indexOf(l.name) < 0) p.names.push(l.name);
    }
    if (l.chat) { p.lines++; if (l.f) p.flagged++; }
    if (l.k !== 'A' && l.t > p.last) p.last = l.t;
    if (l.k === 'R' && l.target) {
      var q = player(l.target);
      q.reported++;
      if (l.targetName && !q.name) q.name = l.targetName;
      if (l.targetName && q.names.indexOf(l.targetName) < 0) q.names.push(l.targetName);
    }
  });
  muted.concat(banned, online).forEach(function (id) { if (id) player(id); });

  function steam64(id) {
    try { return /^0x[0-9a-f]+$/i.test(id) ? BigInt(id).toString() : ''; } catch (e) { return ''; }
  }
  function steamLink(id) {
    var n = steam64(id);
    return n ? '<a href="https://steamcommunity.com/profiles/' + n + '" target="_blank" rel="noopener" title="' + T.steam + '">' + n + '</a>'
      : '<span class="muted">' + esc(id) + '</span>';
  }

  // ---- actions (post the hidden form) ----
  function act(action, p, confirmHtml) {
    if (confirmHtml && !confirm(plain(fmt(confirmHtml, p.name || p.id)))) return;
    var f = $('cdeCAct');
    f.elements.action.value = action;
    f.elements.id.value = p.id;
    f.elements.name.value = p.name || '';
    f.submit();
  }

  // ---- players ----
  function renderPlayers() {
    var list = Object.keys(players).map(function (id) { return players[id]; });
    list.sort(function (a, b) {
      return (b.reported + b.flagged - a.reported - a.flagged) || ((online.indexOf(b.id) >= 0) - (online.indexOf(a.id) >= 0)) || (b.last > a.last ? 1 : b.last < a.last ? -1 : 0);
    });
    var box = $('cdeChatPlayers');
    if (!list.length) { box.innerHTML = '<p class="cde-p">' + T.none + '</p>'; return; }
    var h = '<table class="cde-t"><thead><tr><th>' + T.colPlayer + '</th><th>Steam</th><th class="num">' + T.colLines + '</th><th class="num">' + T.colFlagged +
      '</th><th>' + T.colLast + '</th><th>' + T.colStatus + '</th><th></th></tr></thead><tbody>';
    list.forEach(function (p) {
      var on = online.indexOf(p.id) >= 0, mu = muted.indexOf(p.id) >= 0, ba = banned.indexOf(p.id) >= 0;
      var others = p.names.filter(function (n) { return n !== p.name; });
      h += '<tr' + (p.flagged || p.reported ? ' class="flag"' : '') + ' data-id="' + esc(p.id) + '"><td class="key">' + (esc(p.name) || '<span class="muted">?</span>') +
        (others.length ? '<span class="help"> (' + others.map(esc).join(', ') + ')</span>' : '') + '</td><td class="mono">' + steamLink(p.id) +
        '</td><td class="num">' + p.lines + '</td><td class="num">' + (p.flagged ? '<span class="chip bad">' + p.flagged + '</span>' : '0') +
        '</td><td class="mono">' + esc(p.last) + '</td><td>' +
        (on ? '<span class="chip on">' + T.online + '</span>' : '') + (mu ? '<span class="chip bad">' + T.mutedTag + '</span>' : '') +
        (ba ? '<span class="chip bad">' + T.bannedTag + '</span>' : '') +
        (p.reported ? '<span class="chip bad">' + T.reportedTag + ' ' + p.reported + '</span>' : '') + '</td><td class="acts2">' +
        '<button type="button" class="cde-btn sec small" data-a="lines">' + T.btnLines + '</button>' +
        '<button type="button" class="cde-btn sec small" data-a="' + (mu ? 'unmute' : 'mute') + '">' + (mu ? T.btnUnmute : T.btnMute) + '</button>' +
        (on ? '<button type="button" class="cde-btn sec small" data-a="kick">' + T.btnKick + '</button>' : '') +
        '<button type="button" class="cde-btn ' + (ba ? 'sec' : 'danger') + ' small" data-a="' + (ba ? 'unban' : 'ban') + '">' + (ba ? T.btnUnban : T.btnBan) + '</button>' +
        '</td></tr>';
    });
    box.innerHTML = h + '</tbody></table>';
  }
  $('cdeChatPlayers').addEventListener('click', function (e) {
    var b = e.target.closest('button[data-a]');
    if (!b) return;
    var p = players[b.closest('tr').getAttribute('data-id')], a = b.getAttribute('data-a');
    if (a === 'lines') { state.who = p.id; state.ctx = -1; renderLines(); $('cdeChatHead').scrollIntoView(); return; }
    act(a, p, a === 'ban' ? T.confirmBan : a === 'kick' ? T.confirmKick : '');
  });

  // ---- lines ----
  var state = { q: '', kind: 'all', who: '', ctx: -1 };
  function lineText(l) {
    switch (l.k) {
      case 'S': return marked(l.text);
      case 'M': return marked(l.text) + ' <span class="chip bad" title="' + T.hiddenTip + '">' + T.mutedTag + '</span>';
      case 'J': return '<span class="muted">' + T.joined + '</span>';
      case 'Q': return '<span class="muted">' + T.left + '</span>';
      case 'R': return '<span class="chip bad">' + T.reportTag + '</span> ' +
        T.reportOf.split('%s').join(l.target ? '<a href="#" data-who="' + esc(l.target) + '">' + esc(l.targetName || l.target) + '</a>' : esc(l.targetName)) +
        (l.text ? ' &mdash; ' + esc(l.text) : '');
      case 'A': {
        var sp = l.text.indexOf(' '), what = sp < 0 ? l.text : l.text.slice(0, sp), who = sp < 0 ? '' : l.text.slice(sp + 1);
        var key = { mute: 'evMute', unmute: 'evUnmute', automute: 'evAutomute', kick: 'evKick', ban: 'evBan', unban: 'evUnban' }[what];
        return '<span class="staged">' + (key ? fmt(T[key], who) : esc(l.text)) + '</span>';
      }
    }
    return esc(l.text);
  }
  function shown() {
    if (state.ctx >= 0) return lines.slice(Math.max(0, state.ctx - 15), state.ctx + 16);
    var q = state.q.toLowerCase();
    return lines.filter(function (l) {
      if (state.kind === 'chat' && !l.chat) return false;
      if (state.kind === 'flag' && !l.f) return false;
      if (state.kind === 'report' && l.k !== 'R') return false;
      if (state.who && l.id !== state.who && l.target !== state.who) return false;
      if (q && (l.text + ' ' + l.name + ' ' + l.id + ' ' + steam64(l.id) + ' ' + l.map + ' ' + (l.targetName || '') + ' ' + (l.target || '')).toLowerCase().indexOf(q) < 0) return false;
      return true;
    });
  }
  var current = [];
  function renderLines() {
    current = shown().slice().reverse();
    var who = state.who && players[state.who];
    $('cdeCWho').style.display = who && state.ctx < 0 ? '' : 'none';
    if (who) $('cdeCWhoName').textContent = who.name || who.id;
    $('cdeCCtx').style.display = state.ctx >= 0 ? '' : 'none';
    if (state.ctx >= 0) $('cdeCCtxText').innerHTML = fmt(T.contextOf, lines[state.ctx].t);
    $('cdeCCount').textContent = current.length + ' / ' + lines.length;
    var tb = $('cdeChat').tBodies[0];
    if (!current.length) { tb.innerHTML = '<tr><td colspan="5" class="muted">' + T.none + '</td></tr>'; return; }
    tb.innerHTML = current.map(function (l) {
      var cls = (l.f || l.k === 'R' ? 'flag' : '') + (l.i === state.ctx ? ' cur' : '') + (l.chat ? '' : ' ev');
      return '<tr class="' + cls + '" data-i="' + l.i + '"><td class="mono">' + esc(l.t) + '</td><td class="key">' + esc(l.map) +
        '</td><td class="key">' + (l.id ? '<a href="#" data-who="' + esc(l.id) + '" title="' + esc(steam64(l.id) || l.id) + '">' + esc(l.name || l.id) + '</a>' : esc(l.name)) +
        '</td><td>' + lineText(l) + '</td><td class="acts2">' + (state.ctx < 0 ? '<button type="button" class="cde-btn sec small" data-ctx="' + l.i + '">' + T.btnContext + '</button>' : '') + '</td></tr>';
    }).join('');
  }
  $('cdeChat').addEventListener('click', function (e) {
    var a = e.target.closest('[data-who]'), c = e.target.closest('[data-ctx]');
    if (a) { e.preventDefault(); state.who = a.getAttribute('data-who'); state.ctx = -1; renderLines(); }
    else if (c) { state.ctx = +c.getAttribute('data-ctx'); renderLines(); }
  });
  $('cdeCFind').addEventListener('input', function () { state.q = this.value; state.ctx = -1; renderLines(); });
  $('cdeCKind').addEventListener('change', function () { state.kind = this.value; state.ctx = -1; renderLines(); });
  $('cdeCWhoClear').addEventListener('click', function () { state.who = ''; renderLines(); });
  $('cdeCBack').addEventListener('click', function () { state.ctx = -1; renderLines(); });
  $('cdeCCsv').addEventListener('click', function () {
    var kinds = { S: 'chat', M: 'chat (muted)', J: 'joined', Q: 'left', A: 'admin', R: 'report' };
    var rows = [['time', 'map', 'name', 'steam64', 'kind', 'flagged', 'text']].concat(current.map(function (l) {
      return [l.t, l.map, l.name, steam64(l.id) || l.id, kinds[l.k] || l.k, l.f ? 'yes' : '',
        l.k === 'R' ? (l.targetName || '') + ' (' + (steam64(l.target) || l.target || '') + '): ' + l.text : l.text];
    }));
    var csv = rows.map(function (r) { return r.map(function (v) { return '"' + String(v).split('"').join('""') + '"'; }).join(','); }).join('\r\n');
    var a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob(['\ufeff' + csv], { type: 'text/csv' }));
    a.download = 'cd-chat.csv';
    document.body.appendChild(a); a.click(); a.remove();
  });

  renderPlayers();
  renderLines();
})();
