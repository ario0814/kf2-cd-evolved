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

  /* Which MM is how hard, for 1 to 6 players (CD_MMGuide.uc) */
  function renderMM() {
    $('mm-guide').innerHTML = '<table class="mm-table"><thead><tr><th>' + esc(t('g.mm.players')) + '</th>' +
      D.mmGuide[0].map((v, i) => '<th>' + (i + 1) + '</th>').join('') + '</tr></thead><tbody>' +
      D.mmGuide.map((row, i) => '<tr><th>' + esc(t('g.mm.' + i)) + '</th>' + row.map((v) => '<td>' + v + '</td>').join('') + '</tr>').join('') +
      '</tbody></table>';
  }

  /* Play solo: the map, difficulty and length make a Steam link (steam://run with the game's
     own URL; Steam drops what follows a plain "?", so it is written %3F) and a console command. */
  const MAPS = ['KF-Airship', 'KF-AshwoodAsylum', 'KF-BarmwichTown', 'KF-Biolapse', 'KF-BioticsLab', 'KF-BlackForest',
    'KF-BurningParis', 'KF-CarillonHamlet', 'KF-CastleVolter', 'KF-Catacombs', 'KF-ContainmentStation', 'KF-Crash',
    'KF-Desolation', 'KF-DieSector', 'KF-Dystopia2029', 'KF-Elysium', 'KF-EvacuationPoint', 'KF-Farmhouse',
    'KF-HellmarkStation', 'KF-HostileGrounds', 'KF-InfernalRealm', 'KF-KrampusLair', 'KF-Lockdown', 'KF-MonsterBall',
    'KF-Moonbase', 'KF-Netherhold', 'KF-Nightmare', 'KF-Nuked', 'KF-Outpost', 'KF-PowerCore_Holdout', 'KF-Prison',
    'KF-Rig', 'KF-Sanitarium', 'KF-SantasWorkshop', 'KF-ShoppingSpree', 'KF-Spillway', 'KF-SteamFortress',
    'KF-Subduction', 'KF-TheDescent', 'KF-TragicKingdom', 'KF-VolterManor', 'KF-ZedLanding'];
  // comes with the mod; alone on it, the mod starts Free Practice by itself (CD_Survival.ResolveMatchContext)
  const PRACTICE = 'KF-CDTrainingCenter';
  const DIFFS = ['Normal', 'Hard', 'Suicidal', 'Hell on Earth'];
  const soloOptions = () => ({ map: $('solo-map').value, d: $('solo-diff').value, l: $('solo-len').value });
  function soloURL(o) {
    return 'steam://run/232090//' + o.map + '%3FGame=CDEvolved.CD_Survival%3FDifficulty=' + o.d + '%3FGameLength=' + o.l + '/';
  }
  function soloCommand(o) {
    return 'open ' + o.map + '?Game=CDEvolved.CD_Survival?Difficulty=' + o.d + '?GameLength=' + o.l;
  }
  function updateSolo() {
    const o = soloOptions();
    $('solo-url').textContent = soloURL(o);
    $('solo-cmd').textContent = soloCommand(o);
    $('solo-go').href = soloURL(o);
    $('solo-len').disabled = o.map === PRACTICE;   // no waves there
    $('prac-go').href = soloURL({ map: PRACTICE, d: o.d, l: o.l });
  }
  function fill(sel, items, keep) {
    sel.innerHTML = items.map(([v, label]) => '<option value="' + esc(v) + '">' + esc(label) + '</option>').join('');
    if (keep !== undefined) sel.value = keep;
  }
  function renderSolo() {
    const cur = $('solo-map').value ? soloOptions() : { map: 'KF-BioticsLab', d: '3', l: '2' };
    fill($('solo-map'), [[PRACTICE, t('g.prac.map')]].concat(MAPS.map((m) => [m, m.slice(3)])), cur.map);
    fill($('solo-diff'), DIFFS.map((n, i) => [String(i), n]), cur.d);
    fill($('solo-len'), [0, 1, 2].map((i) => [String(i), t('g.solo.len' + i)]), cur.l);
    updateSolo();
  }
  ['solo-map', 'solo-diff', 'solo-len'].forEach((id) => $(id).addEventListener('change', updateSolo));
  document.querySelectorAll('.solo-copy').forEach((b) => b.addEventListener('click', () => {
    const text = $(b.dataset.copy).textContent;
    const done = () => { b.textContent = t('g.solo.copied'); setTimeout(() => { b.textContent = t('g.solo.copy'); }, 1500); };
    if (navigator.clipboard && window.isSecureContext) navigator.clipboard.writeText(text).then(done, () => {});
    else {
      const r = document.createRange(); r.selectNodeContents($(b.dataset.copy));
      const s = window.getSelection(); s.removeAllRanges(); s.addRange(r);
      try { if (document.execCommand('copy')) done(); } catch (e) { /* the text stays selected for Ctrl+C */ }
    }
  }));

  function render() {
    renderSolo();
    renderMenus();
    renderUseful();
    renderSettings();
    renderMM();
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
