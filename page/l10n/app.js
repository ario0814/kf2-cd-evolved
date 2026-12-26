/* CD Evolved translation review page: the table, the filters, the edits (kept in
   localStorage per language until saved or discarded) and Save, which downloads
   the edits and review marks for tools/loc-review.js import. The rules (states,
   placeholders) are in l10n/model.js. */
(function () {
  'use strict';
  const I = window.CDI18n;
  const M = window.CDLocModel;
  const X = window.CDLocReviewText;
  const D = window.CDLocReviewData;
  const t = (k, v) => I.t(k, v);
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  const PAGE = 150;
  const STORE = 'cde.l10n.';
  const HTML_LANG = { CHN: 'zh-CN', CHT: 'zh-TW', DEU: 'de', ESN: 'es', FRA: 'fr', ITA: 'it', JPN: 'ja', KOR: 'ko', POL: 'pl', PTB: 'pt-BR', RUS: 'ru' };
  const st = { lang: '', pkg: '', sec: '', q: '', state: 'todo', shown: PAGE };
  let S = null;
  let list = [];

  const store = {
    get(k) { try { return localStorage.getItem(STORE + k); } catch (e) { return null; } },
    set(k, v) { try { if (v === null) localStorage.removeItem(STORE + k); else localStorage.setItem(STORE + k, v); } catch (e) { /* storage off */ } }
  };

  // the page language switch of a page opened on its own (hidden inside the frame)
  const uiSel = $('ui-lang');
  I.LANGS.forEach(([c, label]) => { const o = document.createElement('option'); o.value = c; o.textContent = label; uiSel.appendChild(o); });
  uiSel.value = I.lang;
  uiSel.addEventListener('change', () => I.setLang(uiSel.value));

  let toastTimer = 0;
  function toast(msg, ms) {
    const el = $('toast');
    el.textContent = msg;
    el.hidden = false;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => { el.hidden = true; }, ms || 1600);
  }

  if (!D || !D.rows || !D.languages || !D.languages.length) {
    $('nodata').hidden = false;
    $('table').hidden = true;
    I.apply(document);
    I.onChange(() => { uiSel.value = I.lang; });
    return;
  }

  // --- edits ------------------------------------------------------------------
  function loadEdits(lang) {
    try { return JSON.parse(store.get('edits.' + lang) || '{}') || {}; } catch (e) { return {}; }
  }
  let saveTimer = 0;
  function saveEdits() {
    clearTimeout(saveTimer);
    saveTimer = setTimeout(() => {
      store.set('edits.' + S.lang, Object.keys(S.edits).length ? JSON.stringify(S.edits) : null);
    }, 250);
  }

  function pickLang() {
    const saved = store.get('lang');
    if (saved && D.languages.includes(saved)) return saved;
    const pref = X.PREFERRED[I.lang];
    return pref && D.languages.includes(pref) ? pref : D.languages[0];
  }

  function openLang(lang) {
    st.lang = lang;
    st.shown = PAGE;
    store.set('lang', lang);
    S = M.session(D, lang, loadEdits(lang));
    render();
  }

  // --- selects ----------------------------------------------------------------
  function fillSelects() {
    $('tl').innerHTML = D.languages.map((l) => '<option value="' + esc(l) + '">' + esc(l + (X.NAMES[l] ? ' - ' + X.NAMES[l] : '')) + '</option>').join('');
    $('tl').value = st.lang;
    $('pkg').innerHTML = '<option value="">' + esc(t('lr.pkgAll')) + '</option>' +
      M.packagesOf(D).map((p) => '<option value="' + esc(p) + '">' + esc(p) + '</option>').join('');
    $('pkg').value = st.pkg;
    $('sec').innerHTML = '<option value="">' + esc(t('lr.secAll')) + '</option>' +
      M.sectionsOf(D, st.pkg).map((s) => '<option value="' + esc(s) + '">' + esc(s) + '</option>').join('');
    if (st.sec && !M.sectionsOf(D, st.pkg).includes(st.sec)) st.sec = '';
    $('sec').value = st.sec;
  }

  // --- rows -------------------------------------------------------------------
  /** The text with its markers (%s, <local>..</local>, \n, |) boxed; bad ones (not in the other text) in red. */
  function marked(text, bad) {
    const re = new RegExp(M.TOKEN_RE.source, 'g');
    const left = (bad || []).slice();
    let out = '';
    let last = 0;
    let m;
    const s = String(text);
    while ((m = re.exec(s))) {
      out += esc(s.slice(last, m.index));
      const i = left.indexOf(m[0]);
      if (i >= 0) left.splice(i, 1);
      out += '<span class="ph' + (i >= 0 ? ' bad' : '') + '">' + esc(m[0]) + '</span>';
      last = m.index + m[0].length;
    }
    return out + esc(s.slice(last));
  }

  function rowHtml(r) {
    const text = S.text(r);
    const c = S.check(r);
    return '<tr data-n="' + r.n + '">' +
      '<td class="c-key"><span class="k-id">' + esc(r.id) + '</span><span class="k-pkg">' + esc(r.pkg) + '</span></td>' +
      '<td class="c-int"><div class="int-text">' + marked(r.int, text === null ? [] : c.tokens.missing) + '</div></td>' +
      '<td class="c-tr"><textarea class="tr-input" rows="2" spellcheck="true" lang="' + (HTML_LANG[S.lang] || '') + '" aria-label="' + esc(t('lr.col.tr') + ' ' + r.id) + '">' +
      esc(text === null ? '' : text) + '</textarea><div class="tr-info"></div></td>' +
      '<td class="c-state"></td></tr>';
  }

  /** Redraw what depends on the text and state of one row (not the textarea, to keep the cursor). */
  function updateRow(tr, r) {
    const s = S.state(r);
    const text = S.text(r);
    const c = S.check(r);
    tr.className = 'st-' + s + (S.changed(r) ? ' changed' : '');
    tr.querySelector('.int-text').innerHTML = marked(r.int, text === null ? [] : c.tokens.missing);

    let info = '';
    if (text !== null) {
      const toks = M.tokens(text);
      if (toks.length) {
        const extra = c.tokens.extra.slice();
        info += '<div class="tr-ph"><span>' + esc(t('lr.ph')) + ':</span>' + toks.map((x) => {
          const i = extra.indexOf(x);
          if (i >= 0) extra.splice(i, 1);
          return '<span class="ph' + (i >= 0 ? ' bad' : '') + '">' + esc(x) + '</span>';
        }).join('') + '</div>';
      }
      const warn = [];
      if (c.tokens.missing.length) warn.push(t('lr.ph.missing', { list: c.tokens.missing.join(' ') }));
      if (c.tokens.extra.length) warn.push(t('lr.ph.extra', { list: c.tokens.extra.join(' ') }));
      c.problems.forEach((p) => warn.push(t('lr.pb.' + p)));
      if (c.refused && S.textChanged(r)) warn.push(t('lr.refused'));
      if (warn.length) info += '<div class="tr-warn">' + warn.map((w) => '<div>' + esc(w) + '</div>').join('') + '</div>';
      if (text === r.int) info += '<span class="same-note">' + esc(t('lr.same')) + '</span>';
    }
    tr.querySelector('.tr-info').innerHTML = info;

    let box = '<span class="st" title="' + esc(t('lr.tip.' + s)) + '">' + esc(t('lr.state.' + s)) + '</span>';
    if (S.changed(r)) box += '<span class="edited-mark">' + esc(t('lr.state.edited')) + '</span>';
    box += '<div class="row-btns">';
    if (s === 'reviewed') box += '<button class="btn" type="button" data-act="unmark">' + esc(t('lr.unmark')) + '</button>';
    else if (text !== null) box += '<button class="btn" type="button" data-act="mark">' + esc(t('lr.mark')) + '</button>';
    if (S.changed(r)) box += '<button class="btn" type="button" data-act="revert">' + esc(t('lr.revert')) + '</button>';
    box += '</div>';
    tr.querySelector('.c-state').innerHTML = box;
  }

  const rowOf = (tr) => S.rows[Number(tr.dataset.n)];

  // --- counts -----------------------------------------------------------------
  function renderCounts() {
    const scope = S.filter({ q: st.q, pkg: st.pkg, section: st.sec });
    const c = S.counts(scope);
    $('states').innerHTML = M.FILTERS.map((f) =>
      '<button class="chip st-chip-' + f + (st.state === f ? ' selected' : '') + '" type="button" data-state="' + f + '"' +
      (f === 'all' || f === 'edited' ? '' : ' title="' + esc(t('lr.tip.' + (f === 'todo' ? 'draft' : f))) + '"') + '>' +
      esc(t('lr.state.' + f)) + '<span class="n">' + c[f] + '</span></button>').join('');
    $('count').textContent = t('lr.count', { n: list.length, total: S.rows.length });
    const all = S.counts();
    const present = all.total - all.missing;
    const pct = present ? Math.floor(1000 * all.reviewed / present) / 10 : 0;
    $('progress').textContent = st.lang + ': ' + t('lr.progress', { reviewed: all.reviewed, total: present, pct });
    const save = $('save');
    save.textContent = t('lr.save', { n: all.edited });
    save.disabled = all.edited === 0;
    $('discard').disabled = all.edited === 0;
  }

  function render() {
    fillSelects();
    list = S.filter({ state: st.state, q: st.q, pkg: st.pkg, section: st.sec });
    const shown = list.slice(0, st.shown);
    const body = $('rows');
    body.innerHTML = shown.map(rowHtml).join('');
    body.querySelectorAll('tr').forEach((tr) => updateRow(tr, rowOf(tr)));
    $('none').hidden = list.length > 0;
    const rest = list.length - shown.length;
    $('more').hidden = rest <= 0;
    $('more').textContent = t('lr.more', { n: Math.min(rest, PAGE) });
    renderCounts();
    document.title = 'CD Evolved - ' + t('shell.l10n');
  }

  // --- events -----------------------------------------------------------------
  const body = $('rows');
  body.addEventListener('input', (ev) => {
    const ta = ev.target.closest('textarea');
    if (!ta) return;
    const tr = ta.closest('tr');
    const r = rowOf(tr);
    S.setText(r, ta.value);
    updateRow(tr, r);
    renderCounts();
    saveEdits();
  });

  function act(tr, what) {
    const r = rowOf(tr);
    if (what === 'mark') S.mark(r);
    else if (what === 'unmark') S.unmark(r);
    else if (what === 'revert') {
      S.revert(r);
      const v = S.text(r);
      tr.querySelector('textarea').value = v === null ? '' : v;
    }
    updateRow(tr, r);
    renderCounts();
    saveEdits();
  }

  body.addEventListener('click', (ev) => {
    const b = ev.target.closest('button[data-act]');
    if (b) act(b.closest('tr'), b.dataset.act);
  });

  body.addEventListener('keydown', (ev) => {
    if (ev.key !== 'Enter' || !(ev.ctrlKey || ev.metaKey)) return;
    const ta = ev.target.closest('textarea');
    if (!ta) return;
    ev.preventDefault();
    const tr = ta.closest('tr');
    if (S.state(rowOf(tr)) !== 'reviewed') act(tr, 'mark');
    const next = tr.nextElementSibling && tr.nextElementSibling.querySelector('textarea');
    if (next) next.focus();
  });

  $('states').addEventListener('click', (ev) => {
    const b = ev.target.closest('[data-state]');
    if (!b) return;
    st.state = b.dataset.state;
    st.shown = PAGE;
    render();
  });
  $('tl').addEventListener('change', () => openLang($('tl').value));
  $('pkg').addEventListener('change', () => { st.pkg = $('pkg').value; st.sec = ''; st.shown = PAGE; render(); });
  $('sec').addEventListener('change', () => { st.sec = $('sec').value; st.shown = PAGE; render(); });
  let qTimer = 0;
  $('q').addEventListener('input', () => {
    clearTimeout(qTimer);
    qTimer = setTimeout(() => { st.q = $('q').value; st.shown = PAGE; render(); }, 200);
  });
  $('more').addEventListener('click', () => { st.shown += PAGE; render(); });

  $('save').addEventListener('click', () => {
    const out = S.toJSON();
    if (!out.items.length) { toast(t('lr.nothing')); return; }
    const d = new Date();
    const pad = (n) => String(n).padStart(2, '0');
    const file = 'review-' + S.lang + '-' + d.getFullYear() + pad(d.getMonth() + 1) + pad(d.getDate()) + '-' + pad(d.getHours()) + pad(d.getMinutes()) + '.json';
    const blob = new Blob([JSON.stringify(out, null, 2) + '\n'], { type: 'application/json' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = file;
    document.body.appendChild(a);
    a.click();
    setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 1000);
    toast(t('lr.saved', { file }), 6000);
  });

  $('discard').addEventListener('click', () => {
    const n = Object.keys(S.edits).length;
    if (!n || !window.confirm(t('lr.discardAsk', { n, lang: S.lang }))) return;
    Object.keys(S.edits).forEach((k) => delete S.edits[k]);
    store.set('edits.' + S.lang, null);
    render();
  });

  I.onChange((lang) => { uiSel.value = lang; render(); });

  I.apply(document);
  openLang(pickLang());
}());
