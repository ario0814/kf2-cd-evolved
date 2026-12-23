/* Shared by the tool pages (analyzer, tier list, cycle editor, stats, commands, guide, translations).
   Inside the CD Evolved frame (index.html) a page shows only its own sub menu,
   and links to the other tools switch the frame's tool instead of loading a page.
   Opened on its own, a page moves into the frame (index.html#<tool>), so the
   top menu is always the same. A page with data-standalone on <html> (the stats
   page a game server serves) stays on its own. */
(function () {
  'use strict';
  const TOOLS = { 'analyzer.html': 'analyzer', 'tierlist.html': 'tierlist', 'editor.html': 'editor', 'stats.html': 'stats', 'commands.html': 'commands', 'guide.html': 'guide', 'l10n.html': 'l10n', 'index.html': '' };
  const here = location.pathname.split('/').pop() || 'index.html';
  const tool = TOOLS[here];
  const root = document.documentElement;
  let embedded = false;
  try { embedded = window.parent !== window; } catch (e) { embedded = true; }

  if (!embedded) {
    if (tool && !root.hasAttribute('data-standalone') && !/[?&]standalone\b/.test(location.search)) {
      // keep ?lang= (the game's welcome screen links with it): the frame reads it
      const lang = /[?&]lang=([\w-]+)/i.exec(location.search);
      location.replace('index.html' + (lang ? '?lang=' + lang[1] : '') + '#' + tool + (location.hash ? ':' + location.hash.slice(1) : ''));
    }
    return;
  }
  root.classList.add('embedded');

  const post = msg => { try { window.parent.postMessage(Object.assign({ cde: true }, msg), '*'); } catch (e) { /* no parent */ } };

  // links to another tool page switch the frame's tool
  document.addEventListener('click', ev => {
    const a = ev.target.closest && ev.target.closest('a[href]');
    if (!a || ev.defaultPrevented || ev.button !== 0 || ev.ctrlKey || ev.metaKey || ev.shiftKey) return;
    const href = a.getAttribute('href');
    const m = /^(?:\.\/)?([a-z]+\.html)(?:#(.*))?$/.exec(href);
    if (!m || !(m[1] in TOOLS) || m[1] === here) return;
    ev.preventDefault();
    post({ open: TOOLS[m[1]] || 'stats', hash: m[2] || '' });
  });

  // the frame keeps the address bar in step (index.html#stats:/match/...)
  const report = () => post({ tool, hash: location.hash.slice(1) });
  window.addEventListener('hashchange', report);
  window.addEventListener('load', report);
}());
