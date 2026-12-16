/* CD Evolved guide: fills the lists made from the command data, links every
   <code>!command</code> to the Commands page, and switches the language. */
(function () {
  'use strict';
  const I = window.CDI18n;
  const D = window.CDCommandData;
  const G = window.CDGuideText;
  const t = (k, v) => I.t(k, v);
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  // every command and setting by any of its names, without the !
  const byName = {};
  D.commands.forEach((c) => c.names.forEach((n) => { byName[n.slice(1).toLowerCase()] = { kind: 'cmd', e: c }; }));
  D.settings.forEach((s) => s.names.forEach((n) => { byName[n.slice(1).toLowerCase()] = { kind: 'setting', e: s }; }));
  // a command by its main name, a setting by its short name (!cdmm, not !cdmaxmonsters)
  const shortName = (e) => (e.option ? e.names.slice().sort((a, b) => a.length - b.length)[0] : e.names[0]);
  const href = (e) => 'commands.html#cmd-' + e.id;

  function settingText(option) {
    const cur = (D.settingText[I.lang] || {})[option] || {};
    const en = D.settingText.en[option] || {};
    return { name: cur.name || en.name || option, help: cur.help || en.help || '' };
  }
  const summary = (hit) => (hit.kind === 'cmd' ? t('c.' + hit.e.id + '.s') : settingText(hit.e.option).name);

  /** <code>!cdr</code> and <code>!cdmm 48</code> in the text become links to the command. */
  function linkify(root) {
    root.querySelectorAll('[data-i18n-html] code:not(.plain)').forEach((c) => {
      if (c.closest('a')) return;
      const m = /^!(\w+)/.exec(c.textContent.trim());
      const hit = m && byName[m[1].toLowerCase()];
      if (!hit) return;
      const a = document.createElement('a');
      a.className = 'cmd-link';
      a.href = href(hit.e);
      a.title = summary(hit);
      c.replaceWith(a);
      a.appendChild(c);
    });
  }

  function renderMenus() {
    $('menus').innerHTML = G.MENUS.map((id) => byName[id]).filter(Boolean).map((hit) =>
      '<li><a class="cmd-link" href="' + href(hit.e) + '"><code>' + esc(shortName(hit.e)) + '</code></a><span>' + esc(summary(hit)) + '</span></li>').join('');
  }

  function renderUseful() {
    $('useful-list').innerHTML = G.USEFUL.map((id) => byName[id]).filter(Boolean).map((hit) => {
      const isSet = hit.kind === 'setting';
      return '<a class="useful-item' + (isSet ? ' is-setting' : '') + '" href="' + href(hit.e) + '">' +
        '<code>' + esc(shortName(hit.e)) + '</code>' +
        '<span class="useful-sum">' + esc(summary(hit)) + '</span>' +
        (isSet ? '<span class="useful-tag">' + esc(t('cmd.cat.settings')) + '</span>' : '') + '</a>';
    }).join('');
  }

  function renderSettings() {
    $('setcards').innerHTML = G.SETTINGS.map(([option, parts]) => {
      const s = D.settings.find((x) => x.option === option);
      const st = settingText(option);
      const row = (k, cls, label) => '<div class="set-row ' + cls + '"><span class="set-dir">' + esc(label) + '</span><span>' + esc(t('g.set.' + option + '.' + k)) + '</span></div>';
      return '<article class="setcard">' +
        '<header><h3>' + esc(st.name) + '</h3>' +
        (s ? '<a class="cmd-link" href="' + href(s) + '"><code>' + esc(shortName(s)) + '</code></a>' : '') + '</header>' +
        '<p class="set-what">' + esc(t('g.set.' + option + '.what')) + '</p>' +
        (parts.includes('up') ? row('up', 'up', '▲ ' + t('g.higher')) : '') +
        (parts.includes('down') ? row('down', 'down', '▼ ' + t('g.lower')) : '') +
        (parts.includes('note') ? '<p class="set-note">' + esc(t('g.set.' + option + '.note')) + '</p>' : '') +
        '</article>';
    }).join('');
  }

  function render() {
    renderMenus();
    renderUseful();
    renderSettings();
    linkify(document);
    document.title = 'CD Evolved - ' + t('shell.guide');
  }

  // the language switch of a page opened on its own (hidden inside the frame)
  const sel = $('lang');
  I.LANGS.forEach(([c, label]) => { const o = document.createElement('option'); o.value = c; o.textContent = label; sel.appendChild(o); });
  sel.value = I.lang;
  sel.addEventListener('change', () => I.setLang(sel.value));
  I.onChange((lang) => { sel.value = lang; render(); });

  I.apply(document);
  render();
}());
