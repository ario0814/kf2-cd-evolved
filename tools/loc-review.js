#!/usr/bin/env node
/* CD Evolved translation review (ROADMAP #30): the files between the
   Localization folder and the review page (page/l10n.html).

     node tools/loc-review.js export [--root <repo>] [--out <file>]
         Writes page/l10n/data.js: every INT text with each language's text and
         review record (Localization/review-status.json), for the page.

     node tools/loc-review.js import <review-XXX.json> [--root <repo>] [--dry-run]
         Applies the file the page saves: writes the changed translations into
         Localization/<LANG>/<Package>.<ext> (keeps the encoding - UTF-16LE with
         BOM - and the line ending of the neighbouring line; a key the file lacks
         goes after the previous key of its section, or at the section end) and
         records the review marks in review-status.json. Touches only the keys
         in the file, never INT. A text whose % placeholders differ from INT, or
         with a line break or a bare ", is refused. Then run export again.

   The review record and the states are explained in page/l10n/model.js. */
'use strict';
const fs = require('fs');
const path = require('path');
const M = require('../page/l10n/model.js');

const DEFAULT_ROOT = path.join(__dirname, '..');
const STATUS_FILE = 'review-status.json';
const STATUS_ABOUT = 'Translation review state (ROADMAP #30). Only reviewed keys are listed: hash = FNV-1a of INT text + U+0001 + translation when it was reviewed. A key without a record, or whose hash no longer matches (stale), is a draft. Written by tools/loc-review.js import; see page/l10n/model.js.';

// --- files -------------------------------------------------------------------
function readLoc(file) {
  const b = fs.readFileSync(file);
  if (b.length >= 2 && b[0] === 0xff && b[1] === 0xfe) return { encoding: 'utf16le', text: b.slice(2).toString('utf16le') };
  if (b.length >= 3 && b[0] === 0xef && b[1] === 0xbb && b[2] === 0xbf) return { encoding: 'utf8bom', text: b.slice(3).toString('utf8') };
  return { encoding: 'utf8', text: b.toString('utf8') };
}

function writeLoc(file, encoding, text) {
  let enc = encoding;
  // UE3 reads a file without BOM as ANSI: non-ASCII text must be UTF-16LE
  if (enc !== 'utf16le' && /[^\x00-\x7f]/.test(text)) enc = 'utf16le';
  let buf;
  if (enc === 'utf16le') buf = Buffer.concat([Buffer.from([0xff, 0xfe]), Buffer.from(text, 'utf16le')]);
  else if (enc === 'utf8bom') buf = Buffer.concat([Buffer.from([0xef, 0xbb, 0xbf]), Buffer.from(text, 'utf8')]);
  else buf = Buffer.from(text, 'utf8');
  fs.writeFileSync(file, buf);
  return enc;
}

/** Lines with their own ending ('\r\n', '\n' or '' for the last line without one). Joined back byte for byte. */
function splitLines(text) {
  const out = [];
  const re = /[^\n]*\n|[^\n]+$/g;
  let m;
  while ((m = re.exec(text))) {
    const s = m[0];
    if (s.endsWith('\r\n')) out.push({ body: s.slice(0, -2), eol: '\r\n' });
    else if (s.endsWith('\n')) out.push({ body: s.slice(0, -1), eol: '\n' });
    else out.push({ body: s, eol: '' });
  }
  return out;
}
const joinLines = (lines) => lines.map((l) => l.body + l.eol).join('');

/** The same reading as Parse-LocFile in tools/Check-Localization.ps1, with the line of each value. */
function parseLines(lines) {
  const sections = [];
  const values = [];
  let sec = null;
  lines.forEach((l, i) => {
    const line = l.body.trim();
    if (line === '' || line.startsWith(';')) return;
    const sm = /^\[(.+)\]$/.exec(line);
    if (sm) {
      sec = { name: sm[1].trim(), lower: sm[1].trim().toLowerCase(), header: i };
      sections.push(sec);
      return;
    }
    const km = /^([^=\s]+)\s*=([\s\S]*)$/.exec(line);
    if (!km) return;
    let value = km[2].trim();
    if (value.startsWith('"') && value.length >= 2 && value.endsWith('"')) value = value.slice(1, -1);
    let key = km[1];
    let index = null;
    const am = /^(.+)\[(\d+)\]$/.exec(key);
    if (am) { key = am[1]; index = parseInt(am[2], 10); }
    const section = sec ? sec.name : '';
    values.push({ line: i, section, rawKey: km[1], key, index, value, id: (section + '|' + key).toLowerCase(), sec });
  });
  return { sections, values };
}

/** The review units of an INT file, in file order: { section, key, k, id, int, rawKey, kind, n }. */
function intUnits(parsed) {
  const groups = new Map();
  parsed.values.forEach((v) => {
    if (!groups.has(v.id)) groups.set(v.id, []);
    groups.get(v.id).push(v);
  });
  const units = [];
  groups.forEach((list) => {
    const first = list[0];
    const indexed = list.some((v) => v.index !== null);
    const kind = indexed ? 'indexed' : list.length > 1 ? 'repeated' : 'single';
    list.forEach((v, ord) => {
      const n = kind === 'indexed' ? (v.index === null ? ord : v.index) : ord;
      const k = kind === 'single' ? first.key : first.key + '[' + n + ']';
      units.push({ section: first.section, key: first.key, k, id: first.section + '.' + k, gid: v.id, int: v.value, rawKey: v.rawKey, kind, n, order: v.line });
    });
  });
  units.sort((a, b) => a.order - b.order);
  return units;
}

/** The value of a unit in a parsed language file (or null), as Check-Localization pairs them. */
function findValue(parsed, unit) {
  const list = parsed.values.filter((v) => v.id === unit.gid);
  if (!list.length) return null;
  if (unit.kind === 'single') return list[0];
  if (unit.kind === 'indexed') return list.find((v) => v.index === unit.n) || null;
  return list[unit.n] || null;
}

function locDir(root) { return path.join(root, 'Localization'); }
function intFiles(root) {
  const dir = path.join(locDir(root), 'INT');
  return fs.readdirSync(dir).filter((f) => path.extname(f).toLowerCase() === '.int')
    .map((f) => ({ pkg: path.basename(f, path.extname(f)), file: path.join(dir, f) }))
    .sort((a, b) => a.pkg.localeCompare(b.pkg));
}
function languages(root) {
  return fs.readdirSync(locDir(root), { withFileTypes: true })
    .filter((d) => d.isDirectory() && d.name !== 'INT').map((d) => d.name).sort();
}
function langFile(root, lang, pkg) {
  const dir = path.join(locDir(root), lang);
  const f = fs.existsSync(dir) && fs.readdirSync(dir).find((x) => path.basename(x, path.extname(x)).toLowerCase() === pkg.toLowerCase());
  return f ? { file: path.join(dir, f), exists: true } : { file: path.join(dir, pkg + '.' + lang.toLowerCase()), exists: false };
}

// --- review-status.json ------------------------------------------------------
function loadStatus(root) {
  const file = path.join(locDir(root), STATUS_FILE);
  if (!fs.existsSync(file)) return { languages: {} };
  const j = JSON.parse(fs.readFileSync(file, 'utf8').replace(/^﻿/, ''));
  if (!j.languages || typeof j.languages !== 'object') j.languages = {};
  return j;
}
/** The record hash of a unit, or null (case-insensitive ids). */
function recordOf(status, lang, pkg, id) {
  const L = Object.keys(status.languages).find((x) => x.toLowerCase() === lang.toLowerCase());
  const P = L && Object.keys(status.languages[L]).find((x) => x.toLowerCase() === pkg.toLowerCase());
  if (!P) return null;
  const recs = status.languages[L][P];
  const k = Object.keys(recs).find((x) => x.toLowerCase() === id.toLowerCase());
  const r = k && recs[k];
  return r && r.state === 'reviewed' && typeof r.hash === 'string' ? r.hash : null;
}
function setRecord(status, lang, pkg, id, hashOrNull) {
  const L = status.languages;
  if (!L[lang]) L[lang] = {};
  if (!L[lang][pkg]) L[lang][pkg] = {};
  const recs = L[lang][pkg];
  Object.keys(recs).filter((x) => x.toLowerCase() === id.toLowerCase()).forEach((x) => delete recs[x]);
  if (hashOrNull) recs[id] = { state: 'reviewed', hash: hashOrNull };
  if (!Object.keys(recs).length) delete L[lang][pkg];
  if (!Object.keys(L[lang]).length) delete L[lang];
}
function statusText(status) {
  const q = JSON.stringify;
  const out = ['{', '  "_about": ' + q(STATUS_ABOUT) + ','];
  const langs = Object.keys(status.languages).sort();
  if (!langs.length) { out.push('  "languages": {}', '}'); return out.join('\n') + '\n'; }
  out.push('  "languages": {');
  langs.forEach((l, li) => {
    out.push('    ' + q(l) + ': {');
    const pkgs = Object.keys(status.languages[l]).sort();
    pkgs.forEach((p, pi) => {
      out.push('      ' + q(p) + ': {');
      const ids = Object.keys(status.languages[l][p]).sort();
      ids.forEach((id, ii) => {
        const r = status.languages[l][p][id];
        out.push('        ' + q(id) + ': { "state": ' + q(r.state) + ', "hash": ' + q(r.hash) + ' }' + (ii < ids.length - 1 ? ',' : ''));
      });
      out.push('      }' + (pi < pkgs.length - 1 ? ',' : ''));
    });
    out.push('    }' + (li < langs.length - 1 ? ',' : ''));
  });
  out.push('  }', '}');
  return out.join('\n') + '\n';
}
function saveStatus(root, status) {
  fs.writeFileSync(path.join(locDir(root), STATUS_FILE), statusText(status), 'utf8');
}

// --- export ------------------------------------------------------------------
function exportData(root) {
  const status = loadStatus(root);
  const langs = languages(root);
  const pkgs = intFiles(root);
  const rows = [];
  pkgs.forEach((p, pi) => {
    const units = intUnits(parseLines(splitLines(readLoc(p.file).text)));
    const parsedLangs = {};
    langs.forEach((l) => {
      const lf = langFile(root, l, p.pkg);
      parsedLangs[l] = lf.exists ? parseLines(splitLines(readLoc(lf.file).text)) : null;
    });
    units.forEach((u) => {
      const t = {};
      langs.forEach((l) => {
        const v = parsedLangs[l] ? findValue(parsedLangs[l], u) : null;
        t[l] = [v ? v.value : null, recordOf(status, l, p.pkg, u.id) || 0];
      });
      rows.push({ p: pi, s: u.section, k: u.k, i: u.int, t });
    });
  });
  return { version: 1, languages: langs, packages: pkgs.map((p) => p.pkg), rows };
}

function dataJs(data) {
  const q = JSON.stringify;
  const lines = [
    '/* Made by tools/loc-review.js export from Localization/ and Localization/review-status.json.',
    '   Do not edit: run  node tools/loc-review.js export  again after changing a translation. */',
    '(function (root) {',
    '  const data = {',
    '    version: ' + data.version + ',',
    '    languages: ' + q(data.languages) + ',',
    '    packages: ' + q(data.packages) + ',',
    '    rows: ['
  ];
  data.rows.forEach((r, i) => lines.push('      ' + q(r) + (i < data.rows.length - 1 ? ',' : '')));
  lines.push(
    '    ]',
    '  };',
    "  if (typeof module === 'object' && module.exports) module.exports = data;",
    '  else root.CDLocReviewData = data;',
    "})(typeof self !== 'undefined' ? self : this);",
    '');
  return lines.join('\n');
}

function writeExport(root, out) {
  const data = exportData(root);
  const file = out || path.join(root, 'page', 'l10n', 'data.js');
  fs.writeFileSync(file, dataJs(data), 'utf8');
  return { file, data };
}

// --- import ------------------------------------------------------------------
function eolNear(lines, i) {
  for (let j = i; j >= 0; j--) if (lines[j] && lines[j].eol) return lines[j].eol;
  for (let j = i + 1; j < lines.length; j++) if (lines[j].eol) return lines[j].eol;
  return '\r\n';
}
/** Put a new line after line i (-1 = at the top), with the ending of its neighbour. */
function insertAfter(lines, i, body) {
  const eol = eolNear(lines, i);
  if (i >= 0 && lines[i].eol === '') {
    // the last line had no ending: it gets one, the new last line keeps none
    lines[i].eol = eol;
    lines.splice(i + 1, 0, { body, eol: '' });
  } else lines.splice(i + 1, 0, { body, eol });
}

/** Write one unit's text into the lines. Returns '' or why it could not. */
function writeUnit(lines, units, unit, text) {
  const parsed = parseLines(lines);
  const cur = findValue(parsed, unit);
  if (cur) {
    if (cur.value === text) return '';
    const body = lines[cur.line].body;
    const eq = body.indexOf('=');
    const trail = /\s*$/.exec(body)[0];
    lines[cur.line].body = body.slice(0, eq + 1) + '"' + text + '"' + trail;
    return '';
  }
  if (unit.kind === 'repeated') {
    const have = parsed.values.filter((v) => v.id === unit.gid).length;
    if (have < unit.n) return 'entries [' + have + '..' + (unit.n - 1) + '] of this repeated key are missing: add them first';
  }
  const newBody = unit.rawKey + '="' + text + '"';
  const sec = parsed.sections.find((s) => s.lower === unit.section.toLowerCase());
  if (!sec) {
    // a new section at the end of the file
    let last = lines.length - 1;
    if (last >= 0 && lines[last].body.trim() !== '') { insertAfter(lines, last, ''); last++; }
    if (last < 0) { lines.push({ body: '[' + unit.section + ']', eol: '\r\n' }); lines.push({ body: newBody, eol: '\r\n' }); return ''; }
    insertAfter(lines, last, '[' + unit.section + ']');
    insertAfter(lines, last + 1, newBody);
    return '';
  }
  // after the previous key of the same section that the file has
  const pos = units.indexOf(unit);
  for (let j = pos - 1; j >= 0; j--) {
    const prev = units[j];
    if (prev.section.toLowerCase() !== unit.section.toLowerCase()) break;
    const pv = findValue(parsed, prev);
    if (pv && pv.sec === sec) {
      // after the last line of that key (an array may have more entries than INT)
      let at = pv.line;
      if (prev.gid !== unit.gid) parsed.values.forEach((v) => { if (v.id === prev.gid && v.sec === sec && v.line > at) at = v.line; });
      insertAfter(lines, at, newBody);
      return '';
    }
  }
  // or at the section end (its last line that is not blank)
  const next = parsed.sections[parsed.sections.indexOf(sec) + 1];
  let end = (next ? next.header : lines.length) - 1;
  while (end > sec.header && lines[end].body.trim() === '') end--;
  insertAfter(lines, end, newBody);
  return '';
}

/**
 * Apply a saved review file. Returns { language, written: [files], applied: [...], skipped: [...], warnings: [...] }.
 * Throws when the file is not a review file or names INT.
 */
function importReview(root, review, opts) {
  const o = opts || {};
  if (!review || review.format !== 'cde-loc-review' || !Array.isArray(review.items)) throw new Error('not a review file (format cde-loc-review)');
  const lang = String(review.language || '').toUpperCase();
  if (!lang || lang === 'INT') throw new Error('refusing to change INT: the English text is edited in Localization/INT by hand');
  const dirName = languages(root).find((l) => l.toUpperCase() === lang);
  if (!dirName) throw new Error('no folder Localization/' + lang);
  const status = loadStatus(root);
  const res = { language: dirName, written: [], applied: [], skipped: [], warnings: [] };
  const pkgs = intFiles(root);
  let statusChanged = false;

  const byPkg = new Map();
  review.items.forEach((it) => {
    const p = pkgs.find((x) => x.pkg.toLowerCase() === String(it && it.package || '').toLowerCase());
    if (!p) { res.skipped.push({ item: it, why: 'unknown package ' + (it && it.package) }); return; }
    if (!byPkg.has(p.pkg)) byPkg.set(p.pkg, { p, items: [] });
    byPkg.get(p.pkg).items.push(it);
  });

  byPkg.forEach(({ p, items }) => {
    const units = intUnits(parseLines(splitLines(readLoc(p.file).text)));
    const byId = new Map(units.map((u) => [u.id.toLowerCase(), u]));
    const lf = langFile(root, dirName, p.pkg);
    const loc = lf.exists ? readLoc(lf.file) : { encoding: 'utf16le', text: '' };
    const lines = splitLines(loc.text);
    let fileChanged = false;
    const work = [];
    items.forEach((it) => {
      const u = byId.get(String(it.id || '').toLowerCase());
      if (!u) res.skipped.push({ item: it, why: 'not in INT' });
      else work.push({ it, u });
    });
    work.sort((a, b) => a.u.order - b.u.order);

    work.forEach(({ it, u }) => {
      const where = p.pkg + ' ' + u.id;
      const intSame = typeof it.int !== 'string' || it.int === u.int;
      if (typeof it.text === 'string') {
        const c = M.check(u.int, it.text);
        if (c.refused) {
          const why = c.problems.length ? c.problems.join(', ') : 'placeholders ' + M.percent(it.text) + ' differ from INT ' + M.percent(u.int);
          res.skipped.push({ item: it, why });
          return;
        }
        if (!c.tokens.ok) res.warnings.push(where + ': markers differ from INT (missing ' + c.tokens.missing.join(' ') + '; extra ' + c.tokens.extra.join(' ') + ')');
        const before = joinLines(lines);
        const why = writeUnit(lines, units, u, it.text);
        if (why) { res.skipped.push({ item: it, why }); return; }
        if (joinLines(lines) !== before) { fileChanged = true; res.applied.push(where + ': text'); }
      }
      if (it.review === 'reviewed') {
        const cur = findValue(parseLines(lines), u);
        if (!cur) res.skipped.push({ item: it, why: 'no translation to mark reviewed' });
        else if (!intSame) res.warnings.push(where + ': the English changed since the export, not marked reviewed (review it again)');
        else {
          const h = M.hash(u.int, cur.value);
          if (recordOf(status, dirName, p.pkg, u.id) !== h) {
            setRecord(status, dirName, p.pkg, u.id, h);
            statusChanged = true;
            res.applied.push(where + ': reviewed');
          }
        }
      } else if (it.review === 'draft') {
        if (recordOf(status, dirName, p.pkg, u.id)) {
          setRecord(status, dirName, p.pkg, u.id, null);
          statusChanged = true;
          res.applied.push(where + ': draft');
        }
      }
    });

    if (fileChanged) {
      if (!o.dryRun) {
        fs.mkdirSync(path.dirname(lf.file), { recursive: true });
        const enc = writeLoc(lf.file, loc.encoding, joinLines(lines));
        if (enc !== loc.encoding && lf.exists) res.warnings.push(path.basename(lf.file) + ': saved as UTF-16LE with BOM (non-ASCII text)');
      }
      res.written.push(lf.file);
    }
  });
  if (statusChanged) {
    if (!o.dryRun) saveStatus(root, status);
    res.written.push(path.join(locDir(root), STATUS_FILE));
  }
  return res;
}

// --- command line ------------------------------------------------------------
function main(argv) {
  const args = argv.slice();
  const opt = (name) => { const i = args.indexOf(name); if (i < 0) return null; const v = args[i + 1]; args.splice(i, 2); return v; };
  const flag = (name) => { const i = args.indexOf(name); if (i < 0) return false; args.splice(i, 1); return true; };
  const root = path.resolve(opt('--root') || DEFAULT_ROOT);
  const out = opt('--out');
  const dryRun = flag('--dry-run');
  const cmd = args.shift();
  if (cmd === 'export') {
    const { file, data } = writeExport(root, out && path.resolve(out));
    const st = {};
    data.languages.forEach((l) => { st[l] = { reviewed: 0, stale: 0, draft: 0, missing: 0 }; });
    data.rows.forEach((r) => data.languages.forEach((l) => { st[l][M.stateOf(r.i, r.t[l][0], r.t[l][1])]++; }));
    console.log('Wrote ' + file + ': ' + data.rows.length + ' texts, ' + data.languages.join(' '));
    data.languages.forEach((l) => console.log('  ' + l + '  reviewed ' + st[l].reviewed + '  draft ' + st[l].draft + '  stale ' + st[l].stale + '  missing ' + st[l].missing));
    return 0;
  }
  if (cmd === 'import') {
    const file = args.shift();
    if (!file) { console.error('usage: node tools/loc-review.js import <review-XXX.json> [--dry-run]'); return 2; }
    let review;
    try { review = JSON.parse(fs.readFileSync(file, 'utf8').replace(/^﻿/, '')); } catch (e) { console.error('cannot read ' + file + ': ' + e.message); return 2; }
    let res;
    try { res = importReview(root, review, { dryRun }); } catch (e) { console.error(e.message); return 2; }
    console.log((dryRun ? '[dry run] ' : '') + res.language + ': ' + res.applied.length + ' change(s)');
    res.applied.forEach((a) => console.log('  ' + a));
    res.warnings.forEach((w) => console.log('  warning: ' + w));
    res.skipped.forEach((s) => console.log('  SKIPPED ' + (s.item && s.item.package) + ' ' + (s.item && s.item.id) + ': ' + s.why));
    res.written.forEach((f) => console.log((dryRun ? '  would write ' : '  wrote ') + path.relative(root, f)));
    if (!dryRun && res.written.length) console.log('Now run: node tools/loc-review.js export   (and tools/Check-Localization.ps1)');
    return res.skipped.length ? 1 : 0;
  }
  console.log('usage:\n  node tools/loc-review.js export [--root <repo>] [--out <file>]\n  node tools/loc-review.js import <review-XXX.json> [--root <repo>] [--dry-run]');
  return cmd ? 2 : 0;
}

module.exports = {
  readLoc, writeLoc, splitLines, joinLines, parseLines, intUnits, findValue, loadStatus, recordOf, setRecord,
  statusText, exportData, dataJs, writeExport, importReview, main
};
if (require.main === module) process.exitCode = main(process.argv.slice(2));
