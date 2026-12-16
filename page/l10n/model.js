/* CD Evolved translation review - the model behind l10n.html, also used by
   tools/loc-review.js (export / import). No DOM here, so node can test it
   (node l10n/test.js).

   One review unit is one text: "Section.Key", or "Section.Key[n]" for an entry
   of a localized array (n is the index written in the file, Key[n]=, or the
   position of a repeated Key= line).

   States of a translation:
     missing   the language file has no text for it (the game shows English)
     draft     nobody has reviewed it (the AI drafts start here)
     reviewed  a reviewer marked it, and neither the English nor the
               translation changed since
     stale     marked reviewed once, but the English or the translation
               changed since; counts as draft

   Localization/review-status.json keeps only the reviewed units, each with
   hash(INT text, translated text) taken when it was marked. A unit without a
   record is draft, so new keys and new languages need no entry. The hash is
   FNV-1a (32 bit) over the UTF-16 code units of INT + U+0001 + translation;
   tools/Check-Localization.ps1 computes the same. */
(function (root, factory) {
  const api = factory();
  if (typeof module === 'object' && module.exports) module.exports = api;
  else root.CDLocModel = api;
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  /** 8 hex digits: FNV-1a over INT + U+0001 + the translation. */
  function hash(intText, text) {
    const s = String(intText) + '\u0001' + String(text);
    let h = 0x811c9dc5;
    for (let i = 0; i < s.length; i++) {
      h ^= s.charCodeAt(i);
      h = Math.imul(h, 0x01000193) >>> 0;
    }
    return ('0000000' + h.toString(16)).slice(-8);
  }

  /** State of a text against its review record hash (or null). */
  function stateOf(intText, text, recordHash) {
    if (text === null || text === undefined) return 'missing';
    if (!recordHash) return 'draft';
    return recordHash === hash(intText, text) ? 'reviewed' : 'stale';
  }

  // --- placeholders ---------------------------------------------------------
  // %s %d %n ..., <local>Section.Key</local>, <LINEBREAK>, \n, and the | that
  // splits "!cmd|help" pairs: the parts the game fills in or splits on.
  const TOKEN_RE = /%[0-9]*[a-zA-Z]|<local>[^<]*<\/local>|<[A-Z][A-Z_]*>|\\n|\|/g;
  const PERCENT_RE = /%[0-9]*[a-zA-Z]/g;

  const tokens = (s) => String(s === null || s === undefined ? '' : s).match(TOKEN_RE) || [];
  /** The % placeholders, sorted: what tools/Check-Localization.ps1 compares (an error there). */
  const percent = (s) => (String(s || '').match(PERCENT_RE) || []).sort().join(' ');

  /** The tokens of text that INT has but text lacks, and the other way round. */
  function compareTokens(intText, text) {
    const count = (list) => list.reduce((m, x) => { m.set(x, (m.get(x) || 0) + 1); return m; }, new Map());
    const a = count(tokens(intText));
    const b = count(tokens(text));
    const missing = [];
    const extra = [];
    a.forEach((n, x) => { for (let i = (b.get(x) || 0); i < n; i++) missing.push(x); });
    b.forEach((n, x) => { for (let i = (a.get(x) || 0); i < n; i++) extra.push(x); });
    return { ok: !missing.length && !extra.length, missing, extra };
  }

  /** What would break the file or the check: empty text, a line break, a " not written as \". */
  function problems(text) {
    const s = String(text === null || text === undefined ? '' : text);
    const out = [];
    if (s.trim() === '') out.push('empty');
    if (/[\r\n]/.test(s)) out.push('newline');
    if (/(^|[^\\])"/.test(s)) out.push('quote');
    return out;
  }

  /** Everything the page shows under a translation, and whether import would refuse it. */
  function check(intText, text) {
    if (text === null || text === undefined) return { ok: true, tokens: { ok: true, missing: [], extra: [] }, problems: [], refused: false };
    const t = compareTokens(intText, text);
    const p = problems(text);
    const refused = p.length > 0 || percent(intText) !== percent(text);
    return { ok: t.ok && !p.length, tokens: t, problems: p, refused };
  }

  // --- a review session of one language -------------------------------------
  const FILTERS = ['todo', 'draft', 'stale', 'reviewed', 'missing', 'edited', 'all'];

  /** The rows of data.js (tools/loc-review.js export) for one language. */
  function rowsOf(data, lang) {
    return data.rows.map((r, n) => {
      const tr = (r.t || {})[lang];
      return {
        n, pkg: data.packages[r.p], section: r.s, key: r.k, id: r.s + '.' + r.k, int: r.i,
        orig: tr && typeof tr[0] === 'string' ? tr[0] : null,
        rec: (tr && tr[1]) || null
      };
    });
  }
  const rowKey = (row) => row.pkg + '|' + row.id;

  /**
   * edits: { "<package>|<id>": { text?: string, mark?: 'reviewed' | 'draft', markHash?: string } }
   * (what the page keeps in localStorage). Edits for keys that no longer exist are dropped.
   */
  function session(data, lang, edits) {
    const rows = rowsOf(data, lang);
    const byKey = new Map(rows.map((r) => [rowKey(r), r]));
    const ed = {};
    Object.keys(edits || {}).forEach((k) => {
      const e = edits[k];
      if (!byKey.has(k) || !e || typeof e !== 'object') return;
      const c = {};
      if (typeof e.text === 'string') c.text = e.text;
      if (e.mark === 'reviewed' && typeof e.markHash === 'string') { c.mark = 'reviewed'; c.markHash = e.markHash; }
      if (e.mark === 'draft') c.mark = 'draft';
      // what the files already say is no edit (after an import and a new export)
      const row = byKey.get(k);
      if (c.text === row.orig) delete c.text;
      if (c.mark === 'reviewed' && c.markHash === row.rec) { delete c.mark; delete c.markHash; }
      if (c.mark === 'draft' && !row.rec) delete c.mark;
      if (Object.keys(c).length) ed[k] = c;
    });

    const edit = (row) => ed[rowKey(row)];
    function tidy(row) {
      const k = rowKey(row);
      if (ed[k] && !Object.keys(ed[k]).length) delete ed[k];
    }
    function text(row) {
      const e = edit(row);
      return e && 'text' in e ? e.text : row.orig;
    }
    function record(row) {
      const e = edit(row);
      if (e && e.mark === 'reviewed') return e.markHash;
      if (e && e.mark === 'draft') return null;
      return row.rec;
    }
    const state = (row) => stateOf(row.int, text(row), record(row));
    const changed = (row) => !!edit(row);
    const textChanged = (row) => { const e = edit(row); return !!e && 'text' in e; };

    /** Edit the translation. Editing takes back an unsaved review mark: mark it again when done. */
    function setText(row, value) {
      const k = rowKey(row);
      const e = ed[k] || (ed[k] = {});
      const v = String(value);
      if (v === row.orig || (row.orig === null && v === '')) delete e.text;
      else e.text = v;
      if (e.mark === 'reviewed') { delete e.mark; delete e.markHash; }
      tidy(row);
    }

    /** Mark the current text reviewed. false when there is no text. */
    function mark(row) {
      const t = text(row);
      if (t === null || t === undefined) return false;
      const k = rowKey(row);
      const e = ed[k] || (ed[k] = {});
      const h = hash(row.int, t);
      if (row.rec === h) { delete e.mark; delete e.markHash; } else { e.mark = 'reviewed'; e.markHash = h; }
      tidy(row);
      return true;
    }

    /** Take a review back: the key is draft again. */
    function unmark(row) {
      const k = rowKey(row);
      const e = ed[k] || (ed[k] = {});
      delete e.markHash;
      if (row.rec) e.mark = 'draft'; else delete e.mark;
      tidy(row);
    }

    /** Forget every unsaved change of the row. */
    function revert(row) { delete ed[rowKey(row)]; }

    function counts(list) {
      const c = { total: 0, todo: 0, draft: 0, stale: 0, reviewed: 0, missing: 0, edited: 0, all: 0 };
      (list || rows).forEach((r) => {
        const s = state(r);
        c.total++; c.all++; c[s]++;
        if (s === 'draft' || s === 'stale') c.todo++;
        if (changed(r)) c.edited++;
      });
      return c;
    }

    function matchState(r, f) {
      if (!f || f === 'all') return true;
      if (f === 'edited') return changed(r);
      const s = state(r);
      if (f === 'todo') return s === 'draft' || s === 'stale';
      return s === f;
    }

    /** opts: { state, q, pkg, section } (empty = any). */
    function filter(opts) {
      const o = opts || {};
      const q = String(o.q || '').trim().toLowerCase();
      return rows.filter((r) => {
        if (o.pkg && r.pkg !== o.pkg) return false;
        if (o.section && r.section !== o.section) return false;
        if (!matchState(r, o.state)) return false;
        if (q) {
          const t = text(r);
          const hay = (r.id + '\n' + r.int + '\n' + (t || '')).toLowerCase();
          if (hay.indexOf(q) < 0) return false;
        }
        return true;
      });
    }

    /** The file the page saves: the edits and review marks of this language. */
    function toJSON() {
      const items = [];
      rows.forEach((r) => {
        const e = edit(r);
        if (!e) return;
        const item = { package: r.pkg, id: r.id, int: r.int };
        if ('text' in e) item.text = e.text;
        if (e.mark === 'draft') item.review = 'draft';
        else if (e.mark === 'reviewed' && state(r) === 'reviewed') item.review = 'reviewed';
        if ('text' in item || 'review' in item) items.push(item);
      });
      return { format: 'cde-loc-review', version: 1, language: lang, items };
    }

    return {
      lang, rows, edits: ed, byKey, text, record, state, changed, textChanged,
      setText, mark, unmark, revert, counts, filter, toJSON,
      check: (row) => check(row.int, text(row))
    };
  }

  const packagesOf = (data) => data.packages.slice();
  function sectionsOf(data, pkg) {
    const seen = new Set();
    const out = [];
    data.rows.forEach((r) => {
      if (pkg && data.packages[r.p] !== pkg) return;
      if (!seen.has(r.s)) { seen.add(r.s); out.push(r.s); }
    });
    return out;
  }

  return {
    hash, stateOf, tokens, percent, compareTokens, problems, check, TOKEN_RE,
    FILTERS, rowsOf, rowKey, session, packagesOf, sectionsOf
  };
});
