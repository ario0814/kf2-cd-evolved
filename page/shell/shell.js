/* The CD Evolved frame (index.html): a fixed top menu and one frame per tool.
   A tool's frame is made the first time it is opened and kept afterwards, so
   switching tools neither reloads them nor loses what was entered. */
(function () {
  'use strict';
  const TOOLS = {
    tierlist: { page: 'tierlist.html', title: 'Tier list' },
    analyzer: { page: 'analyzer.html', title: 'アナライザー' },
    editor: { page: 'editor.html', title: 'サイクルエディター' },
    stats: { page: 'stats.html', title: '戦績' }
  };
  const DEFAULT = 'tierlist';
  const views = document.getElementById('shell-views');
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
      f.title = TOOLS[tool].title;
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
    document.title = 'CD Evolved - ' + TOOLS[tool].title;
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

  fromHash();
}());
