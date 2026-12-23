/* CD Evolved Commands page: the list, the filters, copy on click and the
   #cmd-<name> links (any name or alias of a command works). */
(function () {
  'use strict';
  const I = window.CDI18n;
  const D = window.CDCommandData;
  const X = window.CDCommandsText;
  const t = (k, v) => I.t(k, v);
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  const state = { q: '', cat: 'all', who: 'all' };
  const WHO = ['everyone', 'settings', 'admin'];

  // every entry of the page: the commands, then one entry per setting
  const entries = [];
  D.commands.forEach((c) => entries.push(Object.assign({ kind: 'cmd' }, c)));
  D.settings.forEach((s) => entries.push(Object.assign({ kind: 'setting' }, s)));
  const byName = {};
  entries.forEach((e) => e.names.forEach((n) => { byName[n.replace(/^!/, '').toLowerCase()] = e; }));

  function who(e) {
    if (e.kind === 'setting') return e.write ? 'settings' : 'everyone';
    if (X.WHO[e.id]) return X.WHO[e.id];
    return e.auth > 0 ? 'admin' : 'everyone';
  }

  function settingText(option) {
    const cur = (D.settingText[I.lang] || {})[option] || {};
    const en = D.settingText.en[option] || {};
    return { name: cur.name || en.name || option, help: cur.help || en.help || '' };
  }

  function syntax(e) {
    return e.names[0] + e.params.map((p) => ' <' + p + '>').join('');
  }

  /** A good value for the write example of a setting. */
  function exampleValue(s) {
    if (X.SETTING_EXAMPLES[s.option]) return X.SETTING_EXAMPLES[s.option];
    const eg = /e\.g\.\s*(\S+)/.exec(s.values);
    if (eg) return eg[1];
    const first = s.values.split('|').map((x) => x.trim()).find((x) => x && !x.startsWith('<') && x !== 'none' && x !== 'ini');
    return first || '';
  }

  function textOf(e) {
    if (e.kind === 'setting') {
      const st = settingText(e.option);
      return [e.names.join(' '), e.option, st.name, st.help, e.values].join(' ');
    }
    return [e.names.join(' '), e.params.join(' '), t('c.' + e.id + '.s'), t('c.' + e.id + '.d'), e.desc].join(' ');
  }

  const code = (s, cls) => '<code class="copy' + (cls ? ' ' + cls : '') + '" tabindex="0" role="button" title="' + esc(t('cmd.copy')) + '">' + esc(s) + '</code>';
  const badge = (w) => '<span class="who who-' + w + '">' + esc(t('cmd.who.' + w)) + '</span>';

  function card(e) {
    const anchor = 'cmd-' + e.id;
    const aliases = e.names.slice(1);
    const head = '<header class="cmd-card-head">' +
      '<a class="cmd-anchor" href="#' + anchor + '" title="' + esc(t('cmd.link')) + '">#</a>' +
      code(e.names[0], 'cmd-name') +
      (aliases.length ? '<span class="cmd-aliases"><span class="muted">' + esc(t('cmd.aliases')) + '</span> ' + aliases.map((a) => code(a)).join(' ') + '</span>' : '') +
      '<span class="cmd-badges">' + badge(who(e)) + '</span></header>';
    if (e.kind === 'setting') {
      const st = settingText(e.option);
      const ex = exampleValue(e);
      return '<article class="cmd-card is-setting" id="' + anchor + '">' + head +
        '<h3 class="cmd-sum">' + esc(st.name) + ' <span class="muted mono">' + esc(e.option) + '</span>' +
        (e.dynamic ? ' <span class="dyn-tag">' + esc(t('cmd.dynTag')) + '</span>' : '') + '</h3>' +
        (st.help ? '<p class="cmd-detail">' + esc(st.help) + '</p>' : '') +
        '<dl class="cmd-forms">' +
        (e.read ? '<dt>' + esc(t('cmd.read')) + '</dt><dd>' + code(e.names[e.names.length - 1]) + ' <span class="who-mini">' + esc(t('cmd.who.everyone')) + '</span></dd>' : '') +
        (e.write ? '<dt>' + esc(t('cmd.write')) + '</dt><dd>' + code(e.names[e.names.length - 1] + (ex ? ' ' + ex : '')) + ' <span class="who-mini">' + esc(t('cmd.who.settings')) + '</span></dd>' : '') +
        (e.values ? '<dt>' + esc(t('cmd.values')) + '</dt><dd class="mono values">' + esc(e.values) + '</dd>' : '') +
        '</dl>' +
        '</article>';
    }
    const ex = X.EXAMPLES[e.id] || [];
    return '<article class="cmd-card" id="' + anchor + '">' + head +
      '<h3 class="cmd-sum">' + esc(t('c.' + e.id + '.s')) + '</h3>' +
      '<dl class="cmd-forms"><dt>' + esc(t('cmd.syntax')) + '</dt><dd>' + code(syntax(e)) + '</dd>' +
      (ex.length ? '<dt>' + esc(t('cmd.example')) + '</dt><dd>' + ex.map((x) => code(x)).join(' ') + '</dd>' : '') +
      '</dl>' +
      '<p class="cmd-detail">' + esc(t('c.' + e.id + '.d')) + '</p>' +
      '</article>';
  }

  function matches(e) {
    if (state.cat !== 'all' && e.cat !== state.cat) return false;
    if (state.who !== 'all' && who(e) !== state.who) return false;
    if (!state.q) return true;
    const hay = textOf(e).toLowerCase();
    return state.q.split(/\s+/).every((w) => hay.includes(w));
  }

  function renderChips() {
    const cats = ['all'].concat(D.categories);
    $('cats').innerHTML = cats.map((c) => {
      const n = c === 'all' ? entries.length : entries.filter((e) => e.cat === c).length;
      return '<button class="chip' + (state.cat === c ? ' selected' : '') + '" data-cat="' + c + '">' +
        esc(c === 'all' ? t('cmd.all') : t('cmd.cat.' + c)) + '<span class="n">' + n + '</span></button>';
    }).join('');
    $('whos').innerHTML = ['all'].concat(WHO).map((w) =>
      '<button class="chip' + (state.who === w ? ' selected' : '') + '" data-who="' + w + '">' +
      esc(w === 'all' ? t('cmd.all') : t('cmd.who.' + w)) + '</button>').join('');
  }

  function render() {
    renderChips();
    $('auth-admin').textContent = t('cmd.auth.admin', { n: D.adminLevel });
    const shown = entries.filter(matches);
    let html = '';
    D.categories.forEach((c) => {
      const inCat = shown.filter((e) => e.cat === c);
      if (!inCat.length) return;
      html += '<section class="cmd-group"><h2>' + esc(t('cmd.cat.' + c)) + '</h2>';
      if (c === 'settings') {
        html += '<p class="hint">' + esc(t('cmd.staged')) + ' ' + esc(t('cmd.dynamic', { tag: t('cmd.dynTag') })) + '</p>';
        D.settingGroups.forEach((g) => {
          const inGroup = inCat.filter((e) => e.group === g);
          if (!inGroup.length) return;
          html += '<h3 class="cmd-sub">' + esc(t('cmd.grp.' + g)) + '</h3><div class="cmd-grid">' + inGroup.map(card).join('') + '</div>';
        });
      } else {
        html += '<div class="cmd-grid">' + inCat.map(card).join('') + '</div>';
      }
      html += '</section>';
    });
    $('list').innerHTML = html;
    $('none').hidden = shown.length > 0;
    $('count').textContent = t('cmd.count', { n: shown.length });
    highlightHash(false);
  }

  // copy on click ------------------------------------------------------------
  let toastTimer = 0;
  function toast(msg) {
    const el = $('toast');
    el.textContent = msg;
    el.hidden = false;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => { el.hidden = true; }, 1300);
  }
  function copy(text) {
    const done = () => toast(t('cmd.copied') + ': ' + text);
    if (navigator.clipboard && window.isSecureContext) {
      navigator.clipboard.writeText(text).then(done, () => fallback(text, done));
    } else fallback(text, done);
  }
  function fallback(text, done) {
    const ta = document.createElement('textarea');
    ta.value = text;
    ta.style.position = 'fixed';
    ta.style.opacity = '0';
    document.body.appendChild(ta);
    ta.select();
    try { document.execCommand('copy'); done(); } catch (e) { /* no clipboard */ }
    ta.remove();
  }
  document.addEventListener('click', (ev) => {
    const c = ev.target.closest('code.copy');
    if (c) { copy(c.textContent); return; }
    const cat = ev.target.closest('[data-cat]');
    if (cat) { state.cat = cat.dataset.cat; render(); return; }
    const w = ev.target.closest('[data-who]');
    if (w) { state.who = w.dataset.who; render(); }
  });
  document.addEventListener('keydown', (ev) => {
    if ((ev.key === 'Enter' || ev.key === ' ') && ev.target.matches && ev.target.matches('code.copy')) {
      ev.preventDefault();
      copy(ev.target.textContent);
    }
  });

  // search -------------------------------------------------------------------
  $('q').addEventListener('input', () => { state.q = $('q').value.trim().toLowerCase(); render(); });

  // #cmd-<name>: any name or alias; shows it even when the filters hid it ----
  function highlightHash(scroll) {
    const m = /^#cmd-!?([\w-]+)$/i.exec(location.hash);
    if (!m) return;
    const e = byName[m[1].toLowerCase()];
    if (!e) return;
    let el = document.getElementById('cmd-' + e.id);
    if (!el && scroll) {
      state.q = ''; state.cat = 'all'; state.who = 'all';
      $('q').value = '';
      render();
      el = document.getElementById('cmd-' + e.id);
    }
    if (!el) return;
    document.querySelectorAll('.cmd-card.target').forEach((x) => x.classList.remove('target'));
    el.classList.add('target');
    if (scroll) el.scrollIntoView({ block: 'center' });
  }
  window.addEventListener('hashchange', () => highlightHash(true));

  // the language switch of a page opened on its own (hidden inside the frame)
  const sel = $('lang');
  I.ALL_LANGS.forEach(([c, label]) => { const o = document.createElement('option'); o.value = c; o.textContent = label; sel.appendChild(o); });
  sel.value = I.lang;
  sel.addEventListener('change', () => I.setLang(sel.value));

  I.onChange((lang) => { sel.value = lang; document.title = 'CD Evolved - ' + t('cmd.title'); render(); });
  I.apply(document);
  document.title = 'CD Evolved - ' + t('cmd.title');
  render();
  highlightHash(true);
}());
