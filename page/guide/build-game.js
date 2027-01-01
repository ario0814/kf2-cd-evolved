/* Makes CDEvolved/Classes/CD_GuideText.uc, the beginner's guide shown in the
   game (xUI_GuideMenu), from the same text as the web guide:
     - page/guide/i18n.js      the guide's text, the settings it explains and
                               the commands and menus it lists
     - page/commands/data.js   the commands' one-line summaries and the
                               settings' names in each language
   The web guide (page/guide.html) stays the full version; the game shows its
   sections that make sense inside the game (not "Play solo", not the links).

   node page/guide/build-game.js       (Build-CD.ps1 runs it before compiling) */
'use strict';
const fs = require('fs');
const path = require('path');

const ROOT = path.join(__dirname, '..', '..');
const OUT = path.join(ROOT, 'CDEvolved', 'Classes', 'CD_GuideText.uc');
const G = require('./i18n.js');
const D = require('../commands/data.js');

// page language -> Localization folder (the game falls back to INT)
const LANGS = [['en', 'INT'], ['ja', 'JPN'], ['zh-CN', 'CHN'], ['zh-TW', 'CHT'], ['ko', 'KOR'], ['ru', 'RUS'], ['pt-BR', 'PTB'],
  ['fr', 'FRA'], ['it', 'ITA'], ['de', 'DEU'], ['es', 'ESN'], ['pl', 'POL']];
// the sections of the game's guide, in order
const SECTIONS = ['what', 'start', 'keys', 'useful', 'settings', 'tier', 'stats', 'rules'];
const HI = '#{F5A623}';   // CDTheme.Accent
const MUTED = '#{96A0AD}'; // CDTheme.TextMuted
const DEF = '#{DEF}';
const BR = '<LINEBREAK>';

const t = (lang, key) => {
  const v = (G.dict[lang] && G.dict[lang][key]) || G.dict.en[key];
  if (v === undefined) throw new Error('no text for ' + key);
  return v;
};

/** The web text's little HTML as the text field's markup: <code> and <b> in the
    accent colour, links as their text, entities as characters. */
function plain(html) {
  return html
    .replace(/<(code|b|kbd)[^>]*>/g, HI).replace(/<\/(code|b|kbd)>/g, DEF)
    .replace(/<br\s*\/?>/g, BR)
    .replace(/<[^>]+>/g, '')
    .replace(/&nbsp;/g, ' ').replace(/&lt;/g, '<').replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&amp;/g, '&')
    .replace(/\s+/g, ' ').trim();
}

const byId = {};
D.commands.forEach((c) => { byId[c.id] = c; });
(D.settings || []).forEach((s) => { byId[s.id] = s; });
function commandLine(lang, id) {
  const c = byId[id];
  if (!c) throw new Error('the guide lists an unknown command: ' + id);
  // a setting has no summary: its short name and what it is called, as on the web page
  if (c.option) return HI + settingChat(c.option) + DEF + '  ' + settingName(lang, c.option);
  const CMD = require('../commands/i18n.js').CMD;
  const pair = (CMD[lang] && CMD[lang][id]) || CMD.en[id] || [c.desc || ''];
  return HI + c.names[0] + DEF + '  ' + pair[0];
}

function settingName(lang, option) {
  const st = D.settingText[lang] && D.settingText[lang][option];
  const en = D.settingText.en[option];
  return (st && st.name) || (en && en.name) || option;
}

function settingChat(option) {
  const s = (D.settings || []).find((x) => x.option === option);
  if (!s) return '';
  return s.names.slice().sort((a, b) => a.length - b.length)[0];
}

function section(lang, id) {
  const p = (k) => plain(t(lang, k));
  const out = [];
  switch (id) {
    case 'what':
      out.push(p('g.lead'), '', p('g.what.p1'), '', p('g.what.p2'));
      return [p('g.what.h'), out];
    case 'start':
      for (let i = 1; i <= 6; i++) {
        if (i > 1) out.push('');
        out.push(HI + i + '. ' + p('g.s' + i + '.t') + DEF, p('g.s' + i + '.d'));
      }
      return [p('g.flow.h'), out];
    case 'keys':
      out.push(HI + p('g.keys.keys') + DEF);
      [['T', 'g.key.t'], ['Y', 'g.key.y'], ['F1', 'g.key.f1'], ['Tab', 'g.key.tab'], ['Esc', 'g.key.esc'], ['F3 / ~', 'g.key.console']]
        .forEach(([k, key]) => out.push(HI + k + DEF + '  ' + p(key)));
      out.push('', HI + p('g.keys.menus') + DEF);
      G.MENUS.forEach((m) => out.push(commandLine(lang, m)));
      return [p('g.keys.h'), out];
    case 'useful':
      G.USEFUL.forEach((m) => out.push(commandLine(lang, m)));
      return [p('g.useful.h'), out];
    case 'settings':
      out.push(p('g.set.p'));
      G.SETTINGS.forEach(([option, parts]) => {
        const chat = settingChat(option);
        out.push('', HI + settingName(lang, option) + DEF + (chat ? '  ' + MUTED + chat + DEF : ''));
        out.push(p('g.set.' + option + '.what'));
        if (parts.includes('up')) out.push(MUTED + p('g.higher') + DEF + '  ' + p('g.set.' + option + '.up'));
        if (parts.includes('down')) out.push(MUTED + p('g.lower') + DEF + '  ' + p('g.set.' + option + '.down'));
        if (parts.includes('note')) out.push(p('g.set.' + option + '.note'));
        if (option === 'MaxMonsters') {
          out.push('', HI + p('g.mm.h') + DEF, p('g.mm.p'), MUTED + p('g.mm.players') + '  1 / 2 / 3 / 4 / 5 / 6' + DEF);
          D.mmGuide.forEach((v, i) => out.push(p('g.mm.' + i) + '  ' + HI + v.join(' / ') + DEF));
        }
      });
      return [p('g.set.h'), out];
    case 'tier':
      out.push(p('g.tier.p'), '', HI + 'S  A  B  C  D' + DEF + '  ' + MUTED + p('g.tier.scale') + DEF);
      return [p('g.tier.h'), out];
    case 'stats':
      out.push(p('g.stats.p'));
      return [p('g.stats.h'), out];
    case 'rules':
      for (let i = 1; i <= 5; i++) out.push(HI + '- ' + DEF + p('g.rules.' + i));
      return [p('g.rules.h'), out];
  }
  throw new Error('unknown section ' + id);
}

// ASCII for UnrealScript defaultproperties: a safe character as is, any other
// UTF-16 code unit as %uXXXX (CD_ChatText.Decode)
function ucEscape(s) {
  let o = '';
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    o += /[A-Za-z0-9 .:!?'_\-+*@]/.test(c) ? c : '%u' + c.charCodeAt(0).toString(16).toUpperCase().padStart(4, '0');
  }
  return o;
}

function generate() {
  const lines = [
    '// Generated by page/guide/build-game.js from page/guide/i18n.js and',
    '// page/commands/data.js.  Do not edit: change those and build again',
    '// (Build-CD.ps1 runs the script).',
    '//',
    '// The beginner\'s guide in the game (xUI_GuideMenu).  K: "<section>.h" its title,',
    '// "<section>.b" its text in the KFGUI_TextField markup (#{RRGGBB}, <LINEBREAK>);',
    '// "title", "cmds".  T is ASCII: %uXXXX is a UTF-16 code unit (CD_ChatText.Decode).',
    '// An empty K continues the text before.  Languages: ' + LANGS.map((l) => l[1]).join(', '),
    '',
    'class CD_GuideText extends Object',
    '\tabstract;',
    '',
    'struct GuideEntry',
    '{',
    '\tvar string L;\t// language (folder name under Localization)',
    '\tvar string K;\t// key',
    '\tvar string T;\t// text',
    '};',
    '',
    'var array<GuideEntry> Entries;',
    'var array<string> Sections;\t// the section ids, in order',
    '',
    'defaultproperties',
    '{'
  ];
  SECTIONS.forEach((s, i) => lines.push('\tSections(' + i + ')="' + s + '"'));
  let n = 0;
  const MAX = 900;
  const push = (folder, key, text) => {
    const esc = ucEscape(text);
    for (let i = 0; i < esc.length || i === 0; ) {
      let end = Math.min(esc.length, i + MAX);
      const cut = esc.lastIndexOf('%u', end);
      if (end < esc.length && cut > end - 6 && cut >= i) end = cut;
      lines.push('\tEntries(' + n++ + ')=(L="' + folder + '",K="' + (i === 0 ? key : '') + '",T="' + esc.slice(i, end) + '")');
      i = end;
      if (end >= esc.length) break;
    }
  };
  LANGS.forEach(([lang, folder]) => {
    push(folder, 'title', plain(t(lang, 'g.title')));
    push(folder, 'cmds', plain(t(lang, 'g.useful.all')));
    SECTIONS.forEach((s) => {
      const [h, body] = section(lang, s);
      push(folder, s + '.h', h);
      push(folder, s + '.b', body.join(BR));
    });
  });
  lines.push('}');
  return lines.join('\r\n') + '\r\n';
}

module.exports = { generate, OUT };

if (require.main === module) {
  const text = generate();
  const old = fs.existsSync(OUT) ? fs.readFileSync(OUT, 'utf8') : '';
  if (old === text) console.log('CDEvolved/Classes/CD_GuideText.uc is up to date');
  else { fs.writeFileSync(OUT, text, 'utf8'); console.log('wrote CDEvolved/Classes/CD_GuideText.uc'); }
}
