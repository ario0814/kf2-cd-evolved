/* The CD Evolved frame (index.html): a fixed top menu and one frame per tool.
   A tool's frame is made the first time it is opened and kept afterwards, so
   switching tools neither reloads them nor loses what was entered. */
(function () {
  'use strict';
  const I = window.CDI18n;
  const TOOLS = {
    stats: { page: 'stats.html' },
    tierlist: { page: 'tierlist.html' },
    analyzer: { page: 'analyzer.html' },
    editor: { page: 'editor.html' },
    commands: { page: 'commands.html' },
    guide: { page: 'guide.html' }
    // A tool listed with after: (the tab it follows) is added to the menu here, not in index.html.
    // The translation review (#30, l10n.html) is hidden for now; to show its tab again, put back:
    //   l10n: { page: 'l10n.html', after: 'guide' }
  };
  const title = (tool) => I.t('shell.' + tool);
  const DEFAULT = 'stats';
  const views = document.getElementById('shell-views');
  const nav = document.getElementById('shell-tabs');
  Object.keys(TOOLS).forEach((tool) => {
    if (!TOOLS[tool].after || nav.querySelector('[data-tool="' + tool + '"]')) return;
    const a = document.createElement('a');
    a.className = 'tab';
    a.setAttribute('role', 'tab');
    a.href = '#' + tool;
    a.dataset.tool = tool;
    a.dataset.i18n = 'shell.' + tool;
    a.textContent = title(tool);
    const prev = nav.querySelector('[data-tool="' + TOOLS[tool].after + '"]');
    nav.insertBefore(a, prev ? prev.nextSibling : null);
  });
  const tabs = Array.from(document.querySelectorAll('#shell-tabs .tab'));
  const frames = {};
  let current = '';

  function parse(hash) {
    const h = (hash || '').replace(/^#/, '');
    const i = h.indexOf(':');
    const tool = i < 0 ? h : h.slice(0, i);
    return { tool: TOOLS[tool] ? tool : '', inner: i < 0 ? '' : h.slice(i + 1) };
  }

  function show(tool, inner) {
    if (!TOOLS[tool]) tool = DEFAULT;
    let f = frames[tool];
    if (!f) {
      f = document.createElement('iframe');
      f.className = 'shell-frame';
      f.title = title(tool);
      f.src = TOOLS[tool].page + (inner ? '#' + inner : '');
      views.appendChild(f);
      frames[tool] = f;
    } else if (inner !== undefined && inner !== null && inner !== '') {
      // a link into a place of an open tool: move only its hash (no reload)
      try { f.contentWindow.location.hash = inner; } catch (e) { f.src = TOOLS[tool].page + '#' + inner; }
    }
    Object.keys(frames).forEach(k => { frames[k].hidden = k !== tool; });
    tabs.forEach(t => {
      const on = t.dataset.tool === tool;
      t.classList.toggle('selected', on);
      t.setAttribute('aria-selected', on ? 'true' : 'false');
    });
    current = tool;
    document.title = 'CD Evolved - ' + title(tool);
    try { localStorage.setItem('cde.tool', tool); } catch (e) { /* storage off */ }
  }

  function fromHash() {
    const p = parse(location.hash);
    let tool = p.tool;
    if (!tool) { try { tool = localStorage.getItem('cde.tool') || ''; } catch (e) { tool = ''; } }
    show(tool, p.inner);
  }

  tabs.forEach(t => t.addEventListener('click', ev => {
    ev.preventDefault();
    const tool = t.dataset.tool;
    if (tool === current) return;
    history.pushState(null, '', '#' + tool);
    show(tool);
  }));

  window.addEventListener('popstate', fromHash);
  window.addEventListener('hashchange', fromHash);

  // messages from the tool pages (shell/embed.js)
  window.addEventListener('message', ev => {
    const d = ev.data;
    if (!d || d.cde !== true) return;
    if (d.open && TOOLS[d.open]) {
      history.pushState(null, '', '#' + d.open + (d.hash ? ':' + d.hash : ''));
      show(d.open, d.hash || '');
    } else if (d.tool && d.tool === current) {
      // keep the address bar in step with the place inside the tool
      const want = '#' + d.tool + (d.hash ? ':' + d.hash : '');
      if (location.hash !== want) history.replaceState(null, '', want);
    }
  });

  // the language: one switch for every tool, always at the top right
  const langSel = document.getElementById('shell-lang');
  I.ALL_LANGS.forEach(([code, label]) => {
    const o = document.createElement('option');
    o.value = code;
    o.textContent = label;
    langSel.appendChild(o);
  });
  langSel.value = I.lang;
  langSel.addEventListener('change', () => I.setLang(langSel.value));
  I.onChange((lang) => {
    langSel.value = lang;
    Object.keys(frames).forEach((k) => {
      frames[k].title = title(k);
      try { frames[k].contentWindow.postMessage({ cde: true, lang }, '*'); } catch (e) { /* not loaded yet */ }
    });
    if (current) document.title = 'CD Evolved - ' + title(current);
  });
  I.apply(document);

  fromHash();
}());
