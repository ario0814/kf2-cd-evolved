/* Tests for the Commands page and the guide:  node commands/test.js
   - data.js is what build.js makes from the mod source now (not stale)
   - every command and setting has its text in every language
   - the examples, the guide's lists and its <code>!command</code> links name real commands
   - every data-i18n key of commands.html and guide.html exists
   - CD_GuideWebFiles.uc (tools/Make-GuideWeb.ps1) decodes to the standalone pages */
'use strict';
const assert = require('assert');
const fs = require('fs');
const path = require('path');

const PAGE = path.join(__dirname, '..');
const ROOT = path.join(PAGE, '..');
const I = require('../shell/i18n.js');
const B = require('./build.js');
const D = require('./data.js');
const C = require('./i18n.js');
const G = require('../guide/i18n.js');
I.add(C.dict);
I.add(G.dict);

let failed = 0;
function it(name, fn) {
  try { fn(); console.log('  ok   ' + name); } catch (e) { failed++; console.log('  FAIL ' + name + '\n       ' + e.message); }
}
const read = (rel) => fs.readFileSync(path.join(PAGE, rel), 'utf8');
const vars = (s) => (String(s).match(/\{\w+\}/g) || []).sort().join(' ');
const LANGS = I.CODES;

it('data.js is up to date with the mod source (node page/commands/build.js)', () => {
  assert.strictEqual(read('commands/data.js').replace(/\r\n/g, '\n'), B.generate(), 'data.js is stale: run node page/commands/build.js');
});

it('CD_CommandCatalog.uc is up to date with the source (node page/commands/build.js)', () => {
  assert.ok(fs.existsSync(B.UC_OUT), 'CD_CommandCatalog.uc missing');
  assert.ok(fs.readFileSync(B.UC_OUT, 'utf8') === B.generateCatalog(), 'CD_CommandCatalog.uc is stale: run node page/commands/build.js');
});

it('the source gave the commands, the settings and their categories', () => {
  assert.ok(D.commands.length >= 45, 'commands: ' + D.commands.length);
  assert.ok(D.settings.length >= 40, 'settings: ' + D.settings.length);
  assert.strictEqual(D.adminLevel, 4);
  ['info', 'server', 'client', 'fun'].forEach((c) => assert.ok(D.commands.some((x) => x.cat === c), 'no command in ' + c));
  assert.ok(D.commands.find((x) => x.id === 'cdst').auth === D.adminLevel, '!cdst is admin only');
  assert.ok(D.commands.find((x) => x.id === 'cdr').auth === 0, '!cdr is for everyone');
  assert.deepStrictEqual(D.commands.find((x) => x.id === 'cdsca').params, ['cycle name', 'waveX', 'wsfX']);
  const mm = D.settings.find((s) => s.option === 'MaxMonsters');
  assert.ok(mm && mm.dynamic && mm.names.includes('!cdmm') && mm.group === 'spawn');
  D.settings.forEach((s) => assert.ok(D.settingGroups.includes(s.group), s.option + ' group ' + s.group));
});

it('every command has a summary and details in every language', () => {
  LANGS.forEach((l) => {
    const t = C.CMD[l];
    assert.ok(t, l + ' missing');
    const missing = D.commands.filter((c) => !t[c.id] || !t[c.id][0] || !t[c.id][1]).map((c) => c.id);
    assert.deepStrictEqual(missing, [], l + ' lacks text for');
    const extra = Object.keys(t).filter((id) => !D.commands.some((c) => c.id === id));
    assert.deepStrictEqual(extra, [], l + ' has text for commands that no longer exist');
  });
});

it('every setting has a name and help in every language', () => {
  LANGS.forEach((l) => {
    const t = D.settingText[l] || {};
    const missing = D.settings.filter((s) => !t[s.option] || !t[s.option].name || !t[s.option].help).map((s) => s.option);
    assert.deepStrictEqual(missing, [], l + ' (Localization/<LANG>/CDEvolved*.<ext>)');
  });
});

[['commands page', C.UI], ['guide', G.dict]].forEach(([name, d]) => {
  it(`${name}: every language has every key, and the same {placeholders}`, () => {
    const keys = Object.keys(d.en);
    LANGS.forEach((l) => {
      assert.ok(d[l], l + ' missing');
      assert.deepStrictEqual(keys.filter((k) => !(k in d[l])), [], l + ' is missing keys');
      assert.deepStrictEqual(Object.keys(d[l]).filter((k) => !(k in d.en)), [], l + ' has keys English lacks');
      keys.forEach((k) => {
        assert.strictEqual(vars(d[l][k]), vars(d.en[k]), `${l} ${k}: placeholders differ`);
        assert.ok(String(d[l][k]).length > 0, `${l} ${k} is empty`);
      });
    });
  });
});

const allNames = new Set();
[...D.commands, ...D.settings].forEach((e) => e.names.forEach((n) => allNames.add(n.toLowerCase())));

it('the examples and who-overrides name real commands', () => {
  Object.entries(C.EXAMPLES).forEach(([id, list]) => {
    const c = D.commands.find((x) => x.id === id);
    assert.ok(c, 'example for unknown command ' + id);
    list.forEach((ex) => assert.ok(c.names.includes(ex.split(' ')[0]), id + ': ' + ex));
  });
  Object.keys(C.WHO).forEach((id) => assert.ok(D.commands.some((x) => x.id === id), 'WHO ' + id));
  Object.keys(C.SETTING_EXAMPLES).forEach((o) => assert.ok(D.settings.some((s) => s.option === o), 'SETTING_EXAMPLES ' + o));
});

it('the guide is in every language, every key with the same markup', () => {
  const keys = Object.keys(G.dict.en);
  const tags = (s) => (String(s).match(/<[^>]+>/g) || []).sort().join('');
  LANGS.forEach((l) => {
    assert.ok(G.dict[l], l + ' missing');
    assert.deepStrictEqual(keys.filter((k) => !(k in G.dict[l])), [], l + ' is missing keys');
    keys.forEach((k) => assert.strictEqual(tags(G.dict[l][k]), tags(G.dict.en[k]), `${l} ${k}: markup differs`));
  });
});

it('the guide links and lists only real commands and settings', () => {
  LANGS.forEach((l) => Object.entries(G.dict[l]).forEach(([k, v]) => {
    const re = /<code(?![^>]*plain)[^>]*>(![\w]+)/g;
    let m;
    while ((m = re.exec(v))) assert.ok(allNames.has(m[1].toLowerCase()), `${l} ${k}: ${m[1]}`);
  }));
  const byId = (id) => [...D.commands, ...D.settings].some((e) => e.names.some((n) => n.slice(1).toLowerCase() === id));
  [...G.USEFUL, ...G.MENUS].forEach((id) => assert.ok(byId(id), 'unknown command ' + id));
  G.SETTINGS.forEach(([o, parts]) => {
    assert.ok(D.settings.some((s) => s.option === o), 'unknown setting ' + o);
    parts.forEach((p) => assert.ok(I.has('g.set.' + o + '.' + p), 'g.set.' + o + '.' + p));
  });
});

it('every key the two pages use exists', () => {
  const used = new Set();
  ['commands.html', 'guide.html', 'index.html'].forEach((f) => {
    const re = /data-i18n(?:-html|-title|-placeholder|-aria)?="([^"]+)"/g;
    let m;
    while ((m = re.exec(read(f)))) used.add(m[1]);
  });
  ['commands/app.js', 'guide/guide.js'].forEach((f) => {
    const re = /\bt\('([\w-]+\.[\w.-]*[\w-])'\s*[,)]/g;
    let m;
    while ((m = re.exec(read(f)))) used.add(m[1]);
  });
  assert.deepStrictEqual([...used].filter((k) => !I.has(k)), []);
  assert.ok(used.size > 60, 'found the keys in use (' + used.size + ')');
});

it('the frame lists Commands and Guide after the cycle editor', () => {
  const tabs = [...read('index.html').matchAll(/data-tool="(\w+)"/g)].map((m) => m[1]);
  assert.deepStrictEqual(tabs, ['stats', 'tierlist', 'analyzer', 'editor', 'commands', 'guide']);
  const js = read('shell/shell.js');
  assert.ok(/commands: \{ page: 'commands\.html' \}/.test(js) && /guide: \{ page: 'guide\.html' \}/.test(js));
  assert.ok(/'commands\.html': 'commands'/.test(read('shell/embed.js')));
});

it('?lang= picks the language of a page opened on its own', () => {
  const load = (search) => {
    const store = {};
    const win = {
      location: { search }, document: null,
      localStorage: { getItem: (k) => store[k] || null, setItem: (k, v) => { store[k] = v; } },
      addEventListener() {}
    };
    const mod = { exports: {} };
    // the browser build of shell/i18n.js, with a fake window
    new Function('self', 'module', fs.readFileSync(path.join(PAGE, 'shell/i18n.js'), 'utf8').replace("typeof module === 'object' && module.exports", 'false'))(win, mod);
    return { lang: win.CDI18n.lang, saved: store['cde.lang'] };
  };
  assert.deepStrictEqual(load('?lang=ja'), { lang: 'ja', saved: 'ja' });
  assert.strictEqual(load('?lang=KOR').lang, 'ko');
  assert.strictEqual(load('?x=1&lang=zh-tw').lang, 'zh-TW');
  assert.strictEqual(load('?lang=zh').lang, 'zh-CN');
  assert.strictEqual(load('?lang=ru-RU').lang, 'ru');
  assert.strictEqual(load('?lang=DEU').lang, 'de');
  assert.strictEqual(load('?lang=es-MX').lang, 'es');
  assert.strictEqual(load('?lang=xx').lang, 'en');
  assert.strictEqual(load('').lang, 'en');
});

// --- the files the server serves (tools/Make-GuideWeb.ps1) ------------------
function decodeUc(text) {
  const files = {};
  let version = '';
  const vm = /Version="([^"]*)"/.exec(text);
  if (vm) version = vm[1];
  const re = /PartFile\((\d+)\)="([^"]*)"\r?\n\tPartText\(\1\)="([^"]*)"/g;
  let m;
  while ((m = re.exec(text))) {
    const t = m[3].replace(/%u([0-9A-F]{4})/g, (_, h) => String.fromCharCode(parseInt(h, 16)));
    files[m[2]] = (files[m[2]] || '') + t;
  }
  return { version, files };
}
function ascii(text, kind) {
  let s = '';
  for (const ch of text) {
    for (let i = 0; i < ch.length; i++) {
      const n = ch.charCodeAt(i);
      if (n < 128) s += ch[i];
      else if (kind === 'js') s += '\\u' + n.toString(16).padStart(4, '0');
      else if (kind === 'css') s += '\\' + n.toString(16) + ' ';
      else s += '&#' + n + ';';
    }
  }
  return s;
}

const UC = path.join(ROOT, 'CDEvolved', 'Classes', 'CD_GuideWebFiles.uc');
it('CD_GuideWebFiles.uc decodes to the two standalone pages and their files', () => {
  assert.ok(fs.existsSync(UC), 'CD_GuideWebFiles.uc missing: run tools/Make-GuideWeb.ps1');
  const { version, files } = decodeUc(fs.readFileSync(UC, 'utf8'));
  assert.ok(/^[0-9a-f]{8}$/.test(version), 'version ' + version);
  ['index.html', 'commands.html'].forEach((p) => {
    const h = files[p];
    assert.ok(h, p + ' missing');
    assert.ok(/<html lang="en" data-standalone>/.test(h), p + ' is not marked standalone');
    assert.ok(!/shell\/(embed\.js|shell\.css)/.test(h), p + ' still loads the frame');
    assert.ok(!/href="guide\.html/.test(h), p + ' links to guide.html');
    [...h.matchAll(/(?:src|href)="([a-z]+\/[^"?]+)\?v=([0-9a-f]+)"/g)].forEach((m) => {
      assert.ok(files[m[1]], p + ' loads ' + m[1] + ', which is not packed');
      assert.strictEqual(m[2], version);
    });
    assert.ok(/<script src="shell\/i18n\.js\?v=/.test(h), p + ' does not load shell/i18n.js');
  });
  assert.ok(/<title>CD Evolved - Guide<\/title>/.test(files['index.html']));
  assert.ok(/href="index\.html"/.test(files['commands.html']), 'commands.html links back to the guide');
  // the JavaScript files still parse
  Object.keys(files).filter((f) => f.endsWith('.js')).forEach((f) => { new Function(files[f]); });
  // stale?  (the build runs the script; warn only, so editing the pages does not break npm test)
  const stale = Object.keys(files).filter((f) => !f.endsWith('.html')).filter((f) => {
    const src = fs.readFileSync(path.join(PAGE, f), 'utf8').replace(/^﻿/, '').replace(/\r\n/g, '\n');
    return ascii(src, path.extname(f).slice(1)) !== files[f];
  });
  if (stale.length) console.log('  WARN CD_GuideWebFiles.uc is older than ' + stale.join(', ') + ': run tools/Make-GuideWeb.ps1 (Build-CD.ps1 does)');
});

console.log(failed ? `\n${failed} failed` : '\nall passed');
process.exit(failed ? 1 : 0);
