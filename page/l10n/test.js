/* Tests for the translation review (ROADMAP #30):  node l10n/test.js
   - the model of l10n.html: hash, states and staleness, placeholders, the edits and the saved file
   - the page's text in all six languages, and the Translations tab of the frame
   - tools/loc-review.js import on a temporary copy of Localization/JPN/CDEvolved.jpn
     (encoding, line endings, insertion, review records, refusals), then export, and the
     review summary of tools/Check-Localization.ps1 on that copy (when pwsh is installed) */
'use strict';
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const cp = require('child_process');

const PAGE = path.join(__dirname, '..');
const ROOT = path.join(PAGE, '..');
const M = require('./model.js');
const X = require('./i18n.js');
const I = require('../shell/i18n.js');
const R = require(path.join(ROOT, 'tools', 'loc-review.js'));
I.add(X.dict);

let failed = 0;
function it(name, fn) {
  try { fn(); console.log('  ok   ' + name); } catch (e) { failed++; console.log('  FAIL ' + name + '\n       ' + (e && e.stack || e).toString().split('\n').slice(0, 3).join('\n       ')); }
}
const read = (rel) => fs.readFileSync(path.join(PAGE, rel), 'utf8');
const vars = (s) => (String(s).match(/\{\w+\}/g) || []).sort().join(' ');

// --- model ---------------------------------------------------------------------
it('hash: FNV-1a of INT + U+0001 + text, 8 hex digits (the same values as Check-Localization.ps1)', () => {
  assert.strictEqual(M.hash('Retry wave %s', 'ウェーブ %s をやり直す'), '3023590b');
  assert.strictEqual(M.hash('', ''), '040c5b8c');
  assert.strictEqual(M.hash('a"b', '日本語😀'), 'bf6fc931');
  assert.notStrictEqual(M.hash('ab', 'c'), M.hash('a', 'bc'), 'the separator keeps INT and text apart');
});

it('states: missing, draft (no record), reviewed (hash matches), stale (either text changed)', () => {
  const h = M.hash('Hello %s', 'Hallo %s');
  assert.strictEqual(M.stateOf('Hello %s', null, h), 'missing');
  assert.strictEqual(M.stateOf('Hello %s', 'Hallo %s', null), 'draft');
  assert.strictEqual(M.stateOf('Hello %s', 'Hallo %s', h), 'reviewed');
  assert.strictEqual(M.stateOf('Hello %s', 'Hallo! %s', h), 'stale', 'translation changed');
  assert.strictEqual(M.stateOf('Hi %s', 'Hallo %s', h), 'stale', 'English changed');
});

it('placeholders: %x, <local>, <TAGS>, \\n and | are compared as multisets', () => {
  assert.deepStrictEqual(M.tokens('a %s <local>A.B</local> b\\n %d|x <LINEBREAK> <name>'), ['%s', '<local>A.B</local>', '\\n', '%d', '|', '<LINEBREAK>']);
  assert.ok(M.compareTokens('%s and %d', '%d と %s').ok, 'order may change');
  const c = M.compareTokens('%s %s <LINEBREAK>', '%s %d');
  assert.deepStrictEqual(c.missing.sort(), ['%s', '<LINEBREAK>'].sort());
  assert.deepStrictEqual(c.extra, ['%d']);
  assert.strictEqual(M.percent('%s %d %s'), '%d %s %s');
  assert.ok(!M.compareTokens('Team %', 'チーム').extra.length && M.tokens('100%.').length === 0, 'a bare % is text');
});

it('check: problems that would break the file, and what import refuses', () => {
  assert.deepStrictEqual(M.problems('ok \\"quoted\\"'), []);
  assert.deepStrictEqual(M.problems('bad "quote"'), ['quote']);
  assert.deepStrictEqual(M.problems('two\nlines'), ['newline']);
  assert.deepStrictEqual(M.problems('  '), ['empty']);
  assert.strictEqual(M.check('Wave %n', 'ウェーブ %n').refused, false);
  assert.strictEqual(M.check('Wave %n', 'ウェーブ').refused, true, '% placeholders differ: Check-Localization error');
  const soft = M.check('a|b', 'a b');
  assert.strictEqual(soft.refused, false, 'other markers only warn');
  assert.strictEqual(soft.ok, false);
});

const DATA = {
  version: 1,
  languages: ['JPN', 'KOR'],
  packages: ['PkgA', 'PkgB'],
  rows: [
    { p: 0, s: 'SecA', k: 'One', i: 'One %s', t: { JPN: ['一 %s', M.hash('One %s', '一 %s')], KOR: ['하나 %s', 0] } },
    { p: 0, s: 'SecA', k: 'Two', i: 'Two', t: { JPN: ['二', M.hash('Two (old)', '二')], KOR: [null, 0] } },
    { p: 0, s: 'SecB', k: 'Arr[0]', i: 'Zero', t: { JPN: ['零', 0], KOR: ['영', 0] } },
    { p: 1, s: 'SecC', k: 'Arr[1]', i: 'Same', t: { JPN: ['Same', 0], KOR: ['같음', 0] } }
  ]
};

it('session: states from data.js, counts and filters', () => {
  const S = M.session(DATA, 'JPN', {});
  const st = S.rows.map((r) => S.state(r));
  assert.deepStrictEqual(st, ['reviewed', 'stale', 'draft', 'draft']);
  const c = S.counts();
  assert.deepStrictEqual([c.total, c.reviewed, c.stale, c.draft, c.todo, c.missing, c.edited], [4, 1, 1, 2, 3, 0, 0]);
  assert.deepStrictEqual(S.filter({ state: 'todo' }).map((r) => r.id), ['SecA.Two', 'SecB.Arr[0]', 'SecC.Arr[1]']);
  assert.deepStrictEqual(S.filter({ pkg: 'PkgB' }).map((r) => r.id), ['SecC.Arr[1]']);
  assert.deepStrictEqual(S.filter({ section: 'SecA', state: 'all' }).length, 2);
  assert.deepStrictEqual(S.filter({ q: '零' }).map((r) => r.id), ['SecB.Arr[0]']);
  assert.deepStrictEqual(S.filter({ q: 'secb.arr' }).map((r) => r.id), ['SecB.Arr[0]']);
  const K = M.session(DATA, 'KOR', {});
  assert.strictEqual(K.state(K.rows[1]), 'missing');
  assert.strictEqual(K.counts().missing, 1);
});

it('session: editing, marking, unmarking, reverting and the saved file', () => {
  const S = M.session(DATA, 'JPN', {});
  const [one, two, arr0] = S.rows;
  // editing a reviewed text makes it stale until it is marked again
  S.setText(one, '一つ %s');
  assert.strictEqual(S.state(one), 'stale');
  assert.ok(S.changed(one));
  S.mark(one);
  assert.strictEqual(S.state(one), 'reviewed');
  S.setText(one, '一つ目 %s');
  assert.strictEqual(S.state(one), 'stale', 'editing takes back the unsaved mark');
  S.setText(one, '一 %s');
  assert.strictEqual(S.state(one), 'reviewed', 'back to the reviewed text');
  assert.ok(!S.changed(one), 'no edit left');
  // stale -> reviewed
  S.mark(two);
  assert.strictEqual(S.state(two), 'reviewed');
  // reviewed -> draft
  S.unmark(one);
  assert.strictEqual(S.state(one), 'draft');
  // a new text for a draft, marked
  S.setText(arr0, 'ゼロ');
  S.mark(arr0);
  const out = S.toJSON();
  assert.strictEqual(out.format, 'cde-loc-review');
  assert.strictEqual(out.language, 'JPN');
  assert.deepStrictEqual(out.items, [
    { package: 'PkgA', id: 'SecA.One', int: 'One %s', review: 'draft' },
    { package: 'PkgA', id: 'SecA.Two', int: 'Two', review: 'reviewed' },
    { package: 'PkgA', id: 'SecB.Arr[0]', int: 'Zero', text: 'ゼロ', review: 'reviewed' }
  ]);
  assert.strictEqual(S.counts().edited, 3);
  S.revert(arr0);
  assert.strictEqual(S.text(arr0), '零');
  assert.strictEqual(S.state(arr0), 'draft');
  // a missing text cannot be marked; typing one makes it a draft
  const K = M.session(DATA, 'KOR', {});
  assert.strictEqual(K.mark(K.rows[1]), false);
  K.setText(K.rows[1], '둘');
  assert.strictEqual(K.state(K.rows[1]), 'draft');
  K.setText(K.rows[1], '');
  assert.ok(!K.changed(K.rows[1]));
});

it('session: saved edits come back, and edits the files already have are dropped', () => {
  const S = M.session(DATA, 'JPN', {});
  S.setText(S.rows[2], 'ゼロ');
  S.mark(S.rows[2]);
  const again = M.session(DATA, 'JPN', JSON.parse(JSON.stringify(S.edits)));
  assert.strictEqual(again.text(again.rows[2]), 'ゼロ');
  assert.strictEqual(again.state(again.rows[2]), 'reviewed');
  // after import + export the file has the text and the record: nothing is left to save
  const after = JSON.parse(JSON.stringify(DATA));
  after.rows[2].t.JPN = ['ゼロ', M.hash('Zero', 'ゼロ')];
  const later = M.session(after, 'JPN', S.edits);
  assert.deepStrictEqual(later.edits, {});
  assert.strictEqual(M.session(DATA, 'JPN', { 'PkgA|No.Such': { text: 'x' }, 'PkgA|SecA.One': 'junk' }).counts().edited, 0);
});

// --- page text and the frame ---------------------------------------------------
it('page text: every language has every key, and the same {placeholders}', () => {
  const d = X.dict;
  const keys = Object.keys(d.en);
  I.CODES.forEach((l) => {
    assert.ok(d[l], l + ' missing');
    assert.deepStrictEqual(keys.filter((k) => !(k in d[l])), [], l + ' is missing keys');
    assert.deepStrictEqual(Object.keys(d[l]).filter((k) => !(k in d.en)), [], l + ' has keys English lacks');
    keys.forEach((k) => {
      assert.strictEqual(vars(d[l][k]), vars(d.en[k]), `${l} ${k}: placeholders differ`);
      assert.ok(String(d[l][k]).length > 0, `${l} ${k} is empty`);
    });
  });
});

it('every key l10n.html and l10n/app.js use exists', () => {
  const used = new Set();
  let m;
  const re1 = /data-i18n(?:-html|-title|-placeholder|-aria)?="([^"]+)"/g;
  while ((m = re1.exec(read('l10n.html')))) used.add(m[1]);
  const re2 = /\bt\('([\w-]+\.[\w.-]*[\w-])'\s*[,)]/g;
  while ((m = re2.exec(read('l10n/app.js')))) used.add(m[1]);
  M.FILTERS.forEach((f) => used.add('lr.state.' + f));
  ['draft', 'stale', 'reviewed', 'missing'].forEach((s) => used.add('lr.tip.' + s));
  ['empty', 'newline', 'quote'].forEach((p) => used.add('lr.pb.' + p));
  assert.deepStrictEqual([...used].filter((k) => !I.has(k)), []);
  assert.ok(used.size > 30, 'found the keys in use (' + used.size + ')');
});

it('the frame has a Translations tab after Guide, in all six languages', () => {
  I.CODES.forEach((l) => assert.ok(I.DICT[l]['shell.l10n'], l + ' shell.l10n'));
  assert.strictEqual(I.DICT.en['shell.l10n'], 'Translations');
  const js = read('shell/shell.js');
  assert.ok(/l10n: \{ page: 'l10n\.html', after: 'guide' \}/.test(js), 'shell.js TOOLS');
  assert.ok(/'l10n\.html': 'l10n'/.test(read('shell/embed.js')), 'embed.js');
  // the tab shell.js adds lands right after Guide
  const tabs = [...read('index.html').matchAll(/data-tool="(\w+)"/g)].map((x) => x[1]);
  const at = tabs.indexOf('guide');
  assert.ok(at >= 0);
  if (!tabs.includes('l10n')) tabs.splice(at + 1, 0, 'l10n');
  assert.strictEqual(tabs[tabs.indexOf('guide') + 1], 'l10n');
  X.dict && Object.keys(X.NAMES).forEach((l) => assert.ok(X.NAMES[l]));
});

it('l10n/data.js loads and is made from the Localization files', () => {
  const D = require('./data.js');
  assert.ok(D.rows.length > 1000, 'rows: ' + D.rows.length);
  assert.ok(D.languages.includes('JPN') && !D.languages.includes('INT'));
  D.rows.forEach((r) => {
    assert.ok(typeof r.s === 'string' && typeof r.k === 'string' && typeof r.i === 'string');
    D.languages.forEach((l) => assert.ok(Array.isArray(r.t[l]) && r.t[l].length === 2, r.s + '.' + r.k + ' ' + l));
  });
  // stale? (warn only, so editing a translation does not break npm test)
  if (R.dataJs(R.exportData(ROOT)) !== fs.readFileSync(path.join(__dirname, 'data.js'), 'utf8').replace(/\r\n/g, '\n')) {
    console.log('  WARN l10n/data.js is older than Localization/: run node tools/loc-review.js export');
  }
});

// --- tools/loc-review.js on a temporary copy -----------------------------------
function tempRoot() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'cde-l10n-'));
  ['INT', 'JPN'].forEach((l) => fs.mkdirSync(path.join(dir, 'Localization', l), { recursive: true }));
  fs.copyFileSync(path.join(ROOT, 'Localization', 'INT', 'CDEvolved.INT'), path.join(dir, 'Localization', 'INT', 'CDEvolved.INT'));
  fs.copyFileSync(path.join(ROOT, 'Localization', 'JPN', 'CDEvolved.jpn'), path.join(dir, 'Localization', 'JPN', 'CDEvolved.jpn'));
  fs.writeFileSync(path.join(dir, 'Localization', 'review-status.json'), R.statusText({ languages: {} }));
  return dir;
}

it('import: writes only the given keys, keeps UTF-16LE BOM and line endings, records reviews', () => {
  const dir = tempRoot();
  try {
    const jpn = path.join(dir, 'Localization', 'JPN', 'CDEvolved.jpn');
    const intUnits = R.intUnits(R.parseLines(R.splitLines(R.readLoc(path.join(dir, 'Localization', 'INT', 'CDEvolved.INT')).text)));
    const linesOf = () => R.splitLines(R.readLoc(jpn).text);
    const valueOf = (u) => { const v = R.findValue(R.parseLines(linesOf()), u); return v && v.value; };

    // the units to change: one with %s, an indexed array entry, a repeated key's entry
    const single = intUnits.find((u) => u.kind === 'single' && /%s/.test(u.int) && valueOf(u));
    const indexed = intUnits.find((u) => u.kind === 'indexed' && u.n === 1);
    const repeated = intUnits.find((u) => u.kind === 'repeated' && u.n === 2);
    assert.ok(single && indexed && repeated, 'found the test keys');
    assert.strictEqual(indexed.id, indexed.section + '.' + indexed.key + '[1]');

    // two keys taken out of the copy: one with a previous key in its section, one first in its section
    const pos = (u) => intUnits.indexOf(u);
    const first = intUnits.find((u, i) => i > 0 && u.kind === 'single' && u !== single && intUnits[i - 1].section !== u.section && intUnits[i + 1] && intUnits[i + 1].section === u.section && valueOf(u));
    const middle = intUnits.find((u, i) => i > 0 && u.kind === 'single' && intUnits[i - 1].section === u.section && intUnits[i - 1].kind === 'single' &&
      u !== single && u !== first && intUnits[i - 1] !== first && valueOf(u) && valueOf(intUnits[i - 1]));
    const bad = intUnits.find((u) => u.kind === 'single' && ![single, first, middle].includes(u) && valueOf(u));
    assert.ok(middle && first && bad, 'found keys to remove');
    let lines = linesOf();
    const parsed = R.parseLines(lines);
    const drop = [R.findValue(parsed, middle).line, R.findValue(parsed, first).line].sort((a, b) => b - a);
    drop.forEach((i) => lines.splice(i, 1));
    R.writeLoc(jpn, 'utf16le', R.joinLines(lines));
    const before = fs.readFileSync(jpn);

    // nothing given: nothing written
    let res = R.importReview(dir, { format: 'cde-loc-review', version: 1, language: 'JPN', items: [] });
    assert.deepStrictEqual(res.written, []);
    assert.ok(before.equals(fs.readFileSync(jpn)), 'byte for byte the same');

    const items = [
      { package: 'CDEvolved', id: single.id, int: single.int, text: 'テスト %s です', review: 'reviewed' },
      { package: 'CDEvolved', id: indexed.id, int: indexed.int, text: '配列 1' },
      { package: 'CDEvolved', id: repeated.id, int: repeated.int, text: '繰り返し 2', review: 'reviewed' },
      { package: 'CDEvolved', id: middle.id, int: middle.int, text: '挿入（前のキーの後）' },
      { package: 'CDEvolved', id: first.id, int: first.int, text: '挿入（セクションの最後）' },
      { package: 'CDEvolved', id: 'No_Such.Key', text: 'x' },
      { package: 'CDEvolved', id: bad.id, int: bad.int, text: 'bad "quote"' }
    ];
    res = R.importReview(dir, { format: 'cde-loc-review', version: 1, language: 'jpn', items });
    assert.deepStrictEqual(res.skipped.map((s) => s.item.id).sort(), ['No_Such.Key', bad.id].sort());

    const after = linesOf();
    const buf = fs.readFileSync(jpn);
    assert.ok(buf[0] === 0xff && buf[1] === 0xfe, 'UTF-16LE BOM kept');
    assert.strictEqual(after.length, lines.length + 2, 'two lines inserted');
    assert.strictEqual(valueOf(single), 'テスト %s です');
    assert.strictEqual(valueOf(indexed), '配列 1');
    assert.strictEqual(valueOf(repeated), '繰り返し 2');
    assert.strictEqual(valueOf(middle), '挿入（前のキーの後）');
    assert.strictEqual(valueOf(first), '挿入（セクションの最後）');
    assert.strictEqual(valueOf(bad), R.findValue(R.parseLines(lines), bad).value, 'refused text not written');

    // where the new lines went, and their line endings
    const ap = R.parseLines(after);
    const midLine = R.findValue(ap, middle).line;
    assert.strictEqual(R.findValue(ap, intUnits[pos(middle) - 1]).line, midLine - 1, 'after the previous key');
    assert.strictEqual(after[midLine].eol, after[midLine - 1].eol, 'same line ending as the neighbour');
    const firstLine = R.findValue(ap, first).line;
    const sec = ap.sections.find((s) => s.lower === first.section.toLowerCase());
    const next = ap.sections[ap.sections.indexOf(sec) + 1];
    for (let i = firstLine + 1; i < (next ? next.header : after.length); i++) assert.strictEqual(after[i].body.trim(), '', 'at the section end');
    assert.strictEqual(after[firstLine].eol, after[firstLine - 1].eol);

    // every other line is untouched, byte for byte
    const changed = new Set([single, indexed, repeated].map((u) => R.findValue(ap, u).line));
    const rest = after.filter((l, i) => i !== midLine && i !== firstLine);
    assert.strictEqual(rest.length, lines.length);
    rest.forEach((l, i) => {
      const ai = after.indexOf(l);
      if (changed.has(ai)) { assert.strictEqual(l.eol, lines[i].eol); return; }
      assert.strictEqual(l.body + l.eol, lines[i].body + lines[i].eol, 'line ' + i);
    });

    // the review records
    const status = R.loadStatus(dir);
    const recs = status.languages.JPN.CDEvolved;
    assert.deepStrictEqual(Object.keys(recs).sort(), [single.id, repeated.id].sort());
    assert.deepStrictEqual(recs[single.id], { state: 'reviewed', hash: M.hash(single.int, 'テスト %s です') });

    // export from the copy: reviewed, and stale once the English changes
    let data = R.exportData(dir);
    const rowOf = (d, u) => d.rows.find((r) => r.s + '.' + r.k === u.id);
    assert.strictEqual(M.stateOf(single.int, ...rowOf(data, single).t.JPN), 'reviewed');
    assert.strictEqual(M.stateOf(indexed.int, ...rowOf(data, indexed).t.JPN), 'draft');
    const intFile = path.join(dir, 'Localization', 'INT', 'CDEvolved.INT');
    const intText = R.readLoc(intFile);
    R.writeLoc(intFile, intText.encoding, intText.text.replace('"' + repeated.int + '"', '"' + repeated.int + ' (changed)"'));
    data = R.exportData(dir);
    assert.strictEqual(M.stateOf(repeated.int + ' (changed)', ...rowOf(data, repeated).t.JPN), 'stale');

    // the same review summary from tools/Check-Localization.ps1 (same hash in PowerShell)
    const ps = cp.spawnSync('pwsh', ['-NoProfile', '-File', path.join(ROOT, 'tools', 'Check-Localization.ps1'),
      '-Root', dir, '-Language', 'JPN', '-JsonPath', path.join(dir, 'report.json')], { encoding: 'utf8', timeout: 120000 });
    if (ps.error) console.log('  SKIP Check-Localization.ps1 cross-check (pwsh not found)');
    else {
      const rep = JSON.parse(fs.readFileSync(path.join(dir, 'report.json'), 'utf8').replace(/^﻿/, ''));
      const row = rep.Review.find((r) => r.Language === 'JPN' && r.Package === 'CDEvolved');
      assert.ok(row, 'Review row in the JSON report');
      assert.strictEqual(row.Reviewed, 1, 'one reviewed');
      assert.strictEqual(row.Stale, 1, 'one stale');
      assert.strictEqual(row.Texts, row.Reviewed + row.Draft);
    }

    // marking draft removes the record; the English changed since the export: not marked
    res = R.importReview(dir, { format: 'cde-loc-review', version: 1, language: 'JPN', items: [
      { package: 'CDEvolved', id: single.id, int: single.int, review: 'draft' },
      { package: 'CDEvolved', id: indexed.id, int: 'old English', review: 'reviewed' }
    ] });
    assert.ok(res.warnings.some((w) => w.includes(indexed.id)));
    assert.deepStrictEqual(Object.keys(R.loadStatus(dir).languages.JPN.CDEvolved), [repeated.id]);

    // INT is never changed
    const intBytes = fs.readFileSync(intFile);
    assert.throws(() => R.importReview(dir, { format: 'cde-loc-review', version: 1, language: 'INT', items: [{ package: 'CDEvolved', id: single.id, text: 'x' }] }), /INT/);
    assert.throws(() => R.importReview(dir, { language: 'JPN', items: [] }), /format/);
    assert.ok(intBytes.equals(fs.readFileSync(intFile)));
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

it('import: a key of a section the file lacks goes into a new section at the end', () => {
  const dir = tempRoot();
  try {
    const jpn = path.join(dir, 'Localization', 'JPN', 'CDEvolved.jpn');
    const units = R.intUnits(R.parseLines(R.splitLines(R.readLoc(path.join(dir, 'Localization', 'INT', 'CDEvolved.INT')).text)));
    const u = units.find((x) => x.kind === 'single');
    // a file with only another section, without a final line ending
    R.writeLoc(jpn, 'utf16le', '[Other]\r\nA="b"');
    R.importReview(dir, { format: 'cde-loc-review', version: 1, language: 'JPN', items: [{ package: 'CDEvolved', id: u.id, int: u.int, text: '新しい' }] });
    assert.strictEqual(R.readLoc(jpn).text, '[Other]\r\nA="b"\r\n\r\n[' + u.section + ']\r\n' + u.rawKey + '="新しい"');
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

console.log(failed ? `\n${failed} failed` : '\nall passed');
process.exit(failed ? 1 : 0);
