/* Makes page/commands/data.js, the chat commands of CD Evolved, from the mod's
   source so the Commands page never drifts from the game:
     - CDEvolved/Classes/CD_ChatCommander.uc   SetupSimpleCommand / SetupParamCommand /
       SetupSenderCommand calls (names, parameter hints, English description,
       required authority level) under the // Info, // Server Interact,
       // Client Interact and // Omake comments
     - CDEvolved/Classes/CD_Survival.uc         the settings, in the order they are
       registered (new(self) class'CD_BasicSetting_*' / 'CD_DynamicSetting_*')
     - CDEvolved/Classes/CD_(Basic|Dynamic)Setting_*.uc  chat names and value hints
     - CDEvolved/Classes/xVoteWebApp.uc         the settings' categories (CategoryOf)
     - CDEvolved/Classes/CD_MMGuide.uc          which MM is how hard, for the guide
     - Localization/<LANG>/CDEvolved.<ext>      [CD_SettingHelp]  help of each setting
     - Localization/<LANG>/CDEvolvedWeb.<ext>   [CD_SettingName]  display names
   The text of the other commands is written by hand in page/commands/i18n.js.

   node page/commands/build.js         (from the repo root or from page/)
   npm run build:commands              (from page/)                         */
'use strict';
const fs = require('fs');
const path = require('path');

const ROOT = path.join(__dirname, '..', '..');
const CLASSES = path.join(ROOT, 'CDEvolved', 'Classes');
const LOC = path.join(ROOT, 'Localization');
const OUT = path.join(__dirname, 'data.js');
// the same list for the game's command bar and Commands page (CD_CommandCatalog.uc)
const UC_OUT = path.join(CLASSES, 'CD_CommandCatalog.uc');

// page language -> Localization folder and file extension
const LANGS = [
  ['en', 'INT', ['INT', 'int']], ['ja', 'JPN', ['jpn']], ['zh-CN', 'CHN', ['chn']],
  ['zh-TW', 'CHT', ['cht']], ['ko', 'KOR', ['kor']], ['ru', 'RUS', ['rus']],
  ['pt-BR', 'PTB', ['ptb']], ['fr', 'FRA', ['fra']], ['it', 'ITA', ['ita']], ['de', 'DEU', ['deu']], ['es', 'ESN', ['esn']], ['pl', 'POL', ['pol']]
];
const CATEGORY = { Info: 'info', 'Server Interact': 'server', 'Client Interact': 'client', Omake: 'fun' };
// CD_ChatCommander: who sees a command's line and reply
const VIEW = { VIEW_PUBLIC: 0, VIEW_LOOKUP: 1, VIEW_LOOKUP_BARE: 2, VIEW_SELF: 3 };
const SETTING_GROUPS = ['spawn', 'health', 'zeds', 'boss', 'players', 'other'];

const readText = (p) => {
  const b = fs.readFileSync(p);
  if (b[0] === 0xff && b[1] === 0xfe) return b.toString('utf16le').slice(1);
  if (b[0] === 0xef && b[1] === 0xbb && b[2] === 0xbf) return b.toString('utf8').slice(1);
  return b.toString('latin1');
};
const stripComments = (s) => s.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/[^\n]*/g, '');

/** Split the arguments of a call at top-level commas ("..." strings kept whole). */
function splitArgs(s) {
  const out = [];
  let cur = '';
  let q = false;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (q) {
      cur += c;
      if (c === '\\') { cur += s[++i]; continue; }
      if (c === '"') q = false;
    } else if (c === '"') { q = true; cur += c; }
    else if (c === ',') { out.push(cur.trim()); cur = ''; }
    else cur += c;
  }
  out.push(cur.trim());
  return out;
}
const unquote = (a) => (a && a[0] === '"' ? a.slice(1, -1).replace(/\\n/g, '\n').replace(/\\"/g, '"').replace(/\\\\/g, '\\') : '');
const hintsOf = (a) => unquote(a).split('\n').filter((x) => x !== '');

function level(a, adminLevel) {
  if (!a) return 0;
  if (a === 'AdminLevel') return adminLevel;
  const n = parseInt(a, 10);
  if (isNaN(n)) throw new Error('unknown authority level ' + a);
  return n;
}

/** The commands registered in CD_ChatCommander.SetupChatCommands, in order. */
function readCommands() {
  const src = readText(path.join(CLASSES, 'CD_ChatCommander.uc')).replace(/\r/g, '');
  const am = /const\s+AdminLevel\s*=\s*(\d+)\s*;/.exec(src);
  if (!am) throw new Error('AdminLevel not found in CD_ChatCommander.uc');
  const adminLevel = +am[1];
  const start = src.indexOf('function SetupChatCommands()');
  const end = src.indexOf('// CD settings', start);
  if (start < 0 || end < 0) throw new Error('SetupChatCommands not found');
  const body = src.slice(start, end);
  const cmds = [];
  const views = [];
  let cat = '';
  body.split('\n').forEach((line) => {
    const v = /^\s*SetViewCommands\("([^"]*)",\s*(VIEW_\w+)\);/.exec(line);
    if (v) {
      if (!(v[2] in VIEW)) throw new Error('unknown view kind ' + v[2]);
      views.push([v[1].split(/\s+/).filter(Boolean), VIEW[v[2]]]);
      return;
    }
    const c = /^\s*\/\/\s*(.+?)\s*$/.exec(line);
    if (c && CATEGORY[c[1]]) { cat = CATEGORY[c[1]]; return; }
    const m = /^\s*Setup(Simple|Param|Sender)Command\((.*)\);\s*(?:\/\/.*)?$/.exec(line);
    if (!m) return;
    if (!cat) throw new Error('command before a category comment: ' + line.trim());
    const a = splitArgs(m[2]);
    let names, hints, desc, lvl;
    if (m[1] === 'Simple') { names = [a[0], a[1]]; desc = a[2]; hints = []; lvl = a[4]; }
    else if (m[1] === 'Param') { names = [a[0], a[1]]; hints = hintsOf(a[2]); desc = a[3]; lvl = a[5]; }
    else { names = [a[0], a[1]]; desc = a[2]; hints = hintsOf(a[4]); lvl = a[5]; }
    // the second argument may hold several names separated by spaces ("!cdwelcome !cdwc")
    names = names.map(unquote).flatMap((n) => n.split(/\s+/)).filter((n) => n !== '');
    cmds.push({
      id: names[0].replace(/^!/, ''),
      names,
      cat,
      params: hints,
      desc: unquote(desc),
      auth: level(lvl, adminLevel),
      view: 0
    });
  });
  if (cmds.length < 40) throw new Error('found only ' + cmds.length + ' commands');
  views.forEach(([names, kind]) => names.forEach((n) => {
    const c = cmds.find((x) => x.names[0] === n);
    if (!c) throw new Error('SetViewCommands names an unknown command: ' + n);
    c.view = kind;
  }));
  return { adminLevel, cmds };
}

/** defaultproperties value of a setting class: "x", ("a","b") or a number. */
function prop(src, key) {
  const m = new RegExp('^\\s*' + key + '\\s*=\\s*(.+?)\\s*$', 'mi').exec(src);
  if (!m) return undefined;
  const v = m[1];
  if (v[0] === '(') return splitArgs(v.slice(1, v.lastIndexOf(')'))).map(unquote).filter((x) => x !== '');
  if (v[0] === '"') return unquote(v);
  return v;
}

/** The setting categories of the WebAdmin settings page (xVoteWebApp.CategoryOf). */
function readCategories() {
  const src = readText(path.join(CLASSES, 'xVoteWebApp.uc')).replace(/\r/g, '');
  const i = src.indexOf('function int CategoryOf(');
  const j = src.indexOf('\n}', i);
  if (i < 0 || j < 0) throw new Error('CategoryOf not found in xVoteWebApp.uc');
  const map = {};
  let pending = [];
  src.slice(i, j).split('\n').forEach((line) => {
    let m;
    const re = /case\s+"([^"]+)"\s*:/g;
    while ((m = re.exec(line))) pending.push(m[1]);
    const r = /return\s+(\d+)\s*;/.exec(line);
    if (r) { pending.forEach((k) => { map[k] = SETTING_GROUPS[+r[1]]; }); pending = []; }
  });
  return map;
}

/** The settings in the order CD_Survival registers them, with their chat commands. */
function readSettings() {
  const surv = stripComments(readText(path.join(CLASSES, 'CD_Survival.uc')));
  const classes = [];
  const re = /new\s*\(\s*self\s*\)\s*class'(CD_(?:Basic|Dynamic)Setting_\w+)'/g;
  let m;
  while ((m = re.exec(surv))) if (!classes.includes(m[1])) classes.push(m[1]);
  if (classes.length < 30) throw new Error('found only ' + classes.length + ' settings in CD_Survival.uc');
  const cats = readCategories();
  return classes.map((cls) => {
    const raw = readText(path.join(CLASSES, cls + '.uc'));
    const src = stripComments(raw);
    const dynamic = cls.startsWith('CD_DynamicSetting_');
    const option = prop(src, 'OptionName');
    const names = prop(src, 'ChatCommandNames');
    if (!option || !Array.isArray(names) || !names.length) throw new Error(cls + ': OptionName or ChatCommandNames missing');
    const noRead = /function\s+bool\s+GetChatReadCommand[\s\S]*?\{\s*return\s+false\s*;/i.test(src);
    const noWrite = /function\s+bool\s+GetChatWriteCommand[\s\S]*?\{\s*return\s+false\s*;/i.test(src);
    let values;
    if (dynamic) {
      const frag = prop(src, 'ChatWriteParamHintFragment') || '';
      values = 'ini|bilinear;<func>|table;<w1>/<w2>/...|' + frag;
    } else {
      const h = prop(src, 'ChatWriteParamHints');
      values = Array.isArray(h) ? h.join(' ') : (h || '');
    }
    return {
      id: names.slice().sort((a, b) => a.length - b.length)[0].replace(/^!/, ''),
      names,
      cat: 'settings',
      group: cats[option.toLowerCase()] || 'other',
      option,
      dynamic,
      values,
      read: !noRead,
      write: !noWrite
    };
  });
}

/** key="value" lines of one [section] of a KF2 localization file. */
function section(text, name) {
  const out = {};
  const lines = text.replace(/\r/g, '').split('\n');
  let inside = false;
  lines.forEach((line) => {
    const s = line.trim();
    if (s.startsWith('[')) { inside = s === '[' + name + ']'; return; }
    if (!inside || s === '' || s.startsWith(';')) return;
    const i = s.indexOf('=');
    if (i < 0) return;
    let v = s.slice(i + 1).trim();
    if (v.startsWith('"') && v.endsWith('"') && v.length >= 2) v = v.slice(1, -1);
    out[s.slice(0, i).trim()] = v.replace(/\\n/g, '\n').replace(/\\"/g, '"');
  });
  return out;
}

function locFile(folder, base, exts) {
  for (const e of exts) {
    const p = path.join(LOC, folder, base + '.' + e);
    if (fs.existsSync(p)) return p;
  }
  return null;
}

/** Help and display name of every setting in every page language. */
function readSettingText(settings) {
  const text = {};
  LANGS.forEach(([lang, folder, exts]) => {
    const helpFile = locFile(folder, 'CDEvolved', exts);
    const nameFile = locFile(folder, 'CDEvolvedWeb', exts);
    const help = helpFile ? section(readText(helpFile), 'CD_SettingHelp') : {};
    const names = nameFile ? section(readText(nameFile), 'CD_SettingName') : {};
    const t = {};
    settings.forEach((s) => {
      const e = {};
      if (names[s.option]) e.name = names[s.option];
      if (help[s.option]) e.help = help[s.option];
      if (e.name || e.help) t[s.option] = e;
    });
    text[lang] = t;
  });
  return text;
}

/** CD_MMGuide.uc: the MM each level starts at, for 1 to 6 players ([easy, standard, hard, expert]) */
function readMMGuide() {
  const s = stripComments(readText(path.join(CLASSES, 'CD_MMGuide.uc')));
  return ['Easy', 'Standard', 'Hard', 'Expert'].map((k) => {
    const v = [];
    for (const m of s.matchAll(new RegExp('^\\s*' + k + '\\((\\d)\\)=(\\d+)', 'gm'))) v[Number(m[1])] = Number(m[2]);
    if (v.length !== 6 || v.includes(undefined)) throw new Error('CD_MMGuide.uc: ' + k + ' needs six numbers');
    return v;
  });
}

function generate() {
  const { adminLevel, cmds } = readCommands();
  const settings = readSettings();
  const seen = new Set();
  [...cmds, ...settings].forEach((c) => c.names.forEach((n) => {
    const k = n.toLowerCase();
    // a setting's read and write commands share the names: one entry each here
    if (seen.has(k)) throw new Error('chat command name used twice: ' + n);
    seen.add(k);
  }));
  const data = {
    adminLevel,
    categories: ['info', 'server', 'client', 'fun', 'settings'],
    settingGroups: SETTING_GROUPS,
    commands: cmds,
    settings,
    settingText: readSettingText(settings),
    mmGuide: readMMGuide()
  };
  return '/* Generated by page/commands/build.js from the mod source: do not edit.\n' +
    '   Chat commands (CD_ChatCommander.uc), settings (CD_*Setting_*.uc) and the\n' +
    '   settings\' help and names (Localization/<LANG>/CDEvolved*.<ext>). */\n' +
    '(function (root) {\n' +
    '  var D = ' + JSON.stringify(data, null, 1).replace(/\n/g, '\n  ') + ';\n' +
    "  if (typeof module === 'object' && module.exports) module.exports = D;\n" +
    '  else root.CDCommandData = D;\n' +
    "})(typeof self !== 'undefined' ? self : this);\n";
}

/* ---- CD_CommandCatalog.uc: the list in the game (command bar, Commands page) ---- */

// ASCII for UnrealScript defaultproperties: a safe character as is, any other
// UTF-16 code unit as %uXXXX ("#" is the separator of the parameter hints).
function ucEscape(s) {
  let o = '';
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    o += /[A-Za-z0-9 .:!?'_\-+*@]/.test(c) ? c : '%u' + c.charCodeAt(0).toString(16).toUpperCase().padStart(4, '0');
  }
  return o;
}

function generateCatalog() {
  const { cmds } = readCommands();
  const settings = readSettings();
  const CMD = require('./i18n.js').CMD;
  const lines = [
    '// Generated by page/commands/build.js from the mod source (CD_ChatCommander.uc,',
    '// the setting classes) and page/commands/i18n.js.  Do not edit: change those and',
    '// run  node page/commands/build.js  (npm test in page/ checks that it is current).',
    '//',
    '// The chat commands for the command bar and the Commands page in the game',
    '// (xUI_CommandBar, xUI_CommandsMenu).  Text is ASCII: %uXXXX is a UTF-16 code',
    '// unit (CD_ChatText.Decode).  An empty K continues the text before.',
    '',
    'class CD_CommandCatalog extends Object',
    '\tabstract;',
    '',
    'struct CatalogEntry',
    '{',
    '\tvar string Id;       // the first name without "!"',
    '\tvar string Names;    // every name, space separated',
    '\tvar string Cat;      // info, server, client, fun or settings',
    '\tvar string Params;   // the parameter hints, "#" separated',
    '\tvar byte Auth;       // the authority level it needs (0: everyone)',
    '\tvar byte View;       // CD_ChatCommander.VIEW_*',
    '\tvar string Option;   // settings: the option ([CD_SettingHelp], [CD_SettingName])',
    '\tvar string Group;    // settings: spawn, health, zeds, boss, players or other',
    '\tvar bool bRead;      // settings: the name alone shows the value',
    '\tvar bool bWrite;     // settings: the name and a value changes it',
    '};',
    '',
    'struct CatalogText',
    '{',
    '\tvar string L;   // language (folder name under Localization)',
    '\tvar string K;   // S.<id> summary, D.<id> details',
    '\tvar string T;',
    '};',
    '',
    'var array<CatalogEntry> Entries;',
    'var array<CatalogText> Texts;',
    '',
    'defaultproperties',
    '{'
  ];
  let n = 0;
  const q = (s) => '"' + ucEscape(s) + '"';
  cmds.forEach((c) => {
    let e = 'Id=' + q(c.id) + ',Names=' + q(c.names.join(' ')) + ',Cat=' + q(c.cat);
    if (c.params.length) e += ',Params=' + q(c.params.join('#'));
    if (c.auth) e += ',Auth=' + c.auth;
    if (c.view) e += ',View=' + c.view;
    lines.push('\tEntries(' + n++ + ')=(' + e + ')');
  });
  settings.forEach((st) => {
    let e = 'Id=' + q(st.id) + ',Names=' + q(st.names.join(' ')) + ',Cat="settings"';
    if (st.write && st.values) e += ',Params=' + q(st.values);
    e += ',View=1,Option=' + q(st.option) + ',Group=' + q(st.group);
    if (st.read) e += ',bRead=true';
    if (st.write) e += ',bWrite=true';
    lines.push('\tEntries(' + n++ + ')=(' + e + ')');
  });
  let t = 0;
  const MAX = 900;
  LANGS.forEach(([lang, folder]) => {
    cmds.forEach((c) => {
      const pair = (CMD[lang] && CMD[lang][c.id]) || CMD.en[c.id];
      if (!pair) throw new Error('no text for ' + c.id + ' in page/commands/i18n.js');
      [['S.', pair[0]], ['D.', pair[1]]].forEach(([k, text]) => {
        const esc = ucEscape(text);
        for (let i = 0; i < esc.length || i === 0; ) {
          // never cut an escape in two
          let end = Math.min(esc.length, i + MAX);
          const cut = esc.lastIndexOf('%u', end);
          if (end < esc.length && cut > end - 6 && cut >= i) end = cut;
          lines.push('\tTexts(' + t++ + ')=(L="' + folder + '",K="' + (i === 0 ? k + c.id : '') + '",T="' + esc.slice(i, end) + '")');
          i = end;
          if (end >= esc.length) break;
        }
      });
    });
  });
  lines.push('}');
  return lines.join('\r\n') + '\r\n';
}

module.exports = { generate, generateCatalog, OUT, UC_OUT, LANGS };

if (require.main === module) {
  [[OUT, generate(), 'page/commands/data.js'], [UC_OUT, generateCatalog(), 'CDEvolved/Classes/CD_CommandCatalog.uc']].forEach(([file, text, name]) => {
    const old = fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '';
    if (old === text) console.log(name + ' is up to date');
    else { fs.writeFileSync(file, text, 'utf8'); console.log('wrote ' + name); }
  });
}
