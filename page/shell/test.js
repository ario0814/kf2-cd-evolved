/* Tests for the shared page language (shell/i18n.js) and the dictionaries of the
   Tier list, analyzer and cycle editor:  node shell/test.js */
'use strict';
const assert = require('assert');
const fs = require('fs');
const path = require('path');

const PAGE = path.join(__dirname, '..');
const I = require('./i18n.js');
const T = require('../tierlist/scoring');
const M = require('../editor/model');
const DICTS = {
  shell: { en: {}, ja: {} },
  analyzer: require('../analyzer-i18n.js'),
  tierlist: require('../tierlist/i18n.js'),
  editor: require('../editor/i18n.js'),
};
// the frame's own text lives in shell/i18n.js
I.CODES.forEach((l) => {
  DICTS.shell[l] = Object.fromEntries(Object.entries(I.DICT[l]).filter(([k]) => k.startsWith('shell.')));
});
Object.values(DICTS).forEach((d) => I.add(d));

let failed = 0;
function it(name, fn) {
  try { fn(); console.log('  ok   ' + name); } catch (e) { failed++; console.log('  FAIL ' + name + '\n       ' + e.message); }
}
const read = (rel) => fs.readFileSync(path.join(PAGE, rel), 'utf8');
const vars = (s) => (String(s).match(/\{\w+\}/g) || []).sort().join(' ');

it('the languages are the six of the stats page, English first', () => {
  assert.deepStrictEqual(I.CODES, ['en', 'ja', 'zh-CN', 'zh-TW', 'ko', 'ru']);
  const root = {};
  new Function('self', read('stats/i18n.js'))(root);
  assert.deepStrictEqual(root.CDStatsI18n.LANGS.map((x) => x[0]), I.CODES);
  assert.deepStrictEqual(root.CDStatsI18n.LANGS.map((x) => x[1]), I.LANGS.map((x) => x[1]));
});

it('Brazilian Portuguese and Thai are offered as extra languages', () => {
  assert.deepStrictEqual(I.ALL_CODES, [...I.CODES, 'pt-BR', 'th']);
  I.EXTRA.forEach(([l]) => assert.ok(I.DICT[l]['shell.guide'], l + ' shell.guide'));
});

Object.entries(DICTS).forEach(([name, d]) => {
  it(`${name}: every language has every key, and the same {placeholders}`, () => {
    const keys = Object.keys(d.en);
    assert.ok(keys.length > 0);
    I.CODES.forEach((l) => {
      assert.ok(d[l], `${l} missing`);
      assert.deepStrictEqual(keys.filter((k) => !(k in d[l])), [], `${l} is missing keys`);
      assert.deepStrictEqual(Object.keys(d[l]).filter((k) => !(k in d.en)), [], `${l} has keys English lacks`);
      keys.forEach((k) => assert.strictEqual(vars(d[l][k]), vars(d.en[k]), `${l} ${k}: placeholders differ`));
      keys.forEach((k) => assert.ok(String(d[l][k]).length > 0 || k === 'ed.zedsN', `${l} ${k} is empty`));
    });
  });
});

it('every key the pages use exists', () => {
  const used = new Set();
  const add = (re, text) => { let m; while ((m = re.exec(text))) used.add(m[1]); };
  ['index.html', 'analyzer.html', 'tierlist.html', 'editor.html'].forEach((f) =>
    add(/data-i18n(?:-html|-title|-placeholder|-aria)?="([^"]+)"/g, read(f)));
  ['tierlist/app.js', 'editor/editor.js'].forEach((f) => add(/\bt\('([\w-]+\.[\w.-]+)'/g, read(f)));
  add(/azText\('([\w.]+)'\)/g, read('dom.js'));
  add(/msg\('([\w.]+)'/g, read('editor/model.js'));
  add(/key: '(ed\.[\w.]+)'/g, read('editor/editor.js'));
  const missing = [...used].filter((k) => !I.has(k));
  assert.deepStrictEqual(missing, []);
  assert.ok(used.size > 150, 'found the keys in use (' + used.size + ')');
});

it('the scoring labels have text for every metric, tier and tag', () => {
  const want = [
    ...Object.keys(T.CONFIG.metrics).flatMap((k) => ['m.' + k, 'mw.' + k]),
    ...T.CONFIG.tiers.map((x) => 'tier.' + x.id),
    ...T.CONFIG.tags.map((x) => 'tag.' + x.id),
  ];
  assert.deepStrictEqual(want.filter((k) => !I.has(k)), []);
});

it('the Japanese text is the text the pages had (scoring labels)', () => {
  const ja = DICTS.tierlist.ja;
  Object.entries(T.CONFIG.metrics).forEach(([k, d]) => {
    assert.strictEqual(ja['m.' + k], d.label);
    assert.strictEqual(ja['mw.' + k], d.why);
  });
  T.CONFIG.tiers.forEach((x) => assert.strictEqual(ja['tier.' + x.id], x.label));
});

it('the editor model\'s English messages match the dictionary', () => {
  Object.entries(M.MESSAGES).forEach(([k, v]) => assert.strictEqual(DICTS.editor.en[k], v, k));
  Object.keys(DICTS.editor.en).filter((k) => k.startsWith('md.')).forEach((k) => assert.ok(k in M.MESSAGES, k));
});

it('t() fills placeholders, falls back to English, then to the key', () => {
  I.setLang('ja');
  assert.strictEqual(I.lang, 'ja');
  assert.strictEqual(I.t('tl.count', { n: 5 }), '5 件');
  I.setLang('xx');
  assert.strictEqual(I.lang, 'en');
  assert.strictEqual(I.t('tl.count', { n: 5 }), '5 cycles');
  assert.strictEqual(I.t('no.such.key'), 'no.such.key');
  let seen = null;
  I.onChange((l) => { seen = l; });
  I.setLang('ko');
  assert.strictEqual(seen, 'ko');
  I.setLang('en');
});

if (failed) { console.log(failed + ' failed'); process.exit(1); }
console.log('all passed');
