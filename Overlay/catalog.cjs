// Reuse the same generated data and translations as page/commands.html.
const fs = require('node:fs');
const data = require('../page/commands/data.js');
const text = require('../page/commands/i18n.js');
const cycles = Object.entries(require('../cycles/catalog.json').cycles)
  .filter(([, c]) => c.inMod).map(([name]) => name).sort();
const words = require('./texts.json');
// A language needs every text in texts.json, and the commands' texts from the page.
const languages = Object.keys(words.language);
for (const [key, entry] of Object.entries(words)) {
  if (Object.keys(entry).join() !== languages.join() || !Object.values(entry).every(v => v.trim())) throw Error('texts.json, language missing: ' + key);
  const slots = v => [...new Set(v.match(/\{\d\}/g))].sort().join();
  if (new Set(Object.values(entry).map(slots)).size > 1) throw Error('texts.json, {n} differs: ' + key);
}
for (const file of fs.readdirSync(__dirname).filter(f => /\.(cs|xaml)$/.test(f)))
  for (const [, key] of fs.readFileSync(__dirname + '/' + file, 'utf8').matchAll(/(?:\b(?:T|Bind)\(|\{l:T |\bIn\(\w+,)"?([\w.]+\w\.?)/g))
    if (key.includes('.') && !(key.endsWith('.') ? Object.keys(words).some(k => k.startsWith(key)) : words[key]))
      throw Error('Not in texts.json: ' + key + ' (' + file + ')');
// Ids; the names are in texts.json. The app's rules depend on "settings".
const groups = {info:'info', server:'control', client:'control', fun:'practice', settings:'settings'};
// Open to everyone, but the server refuses some of the arguments without admin rights.
const conditional = ['cdfeature','cdrules','cdhold','cdmuc','cdaoc','cdtemplate','cdschedule','cdrs'];
for (const id of conditional)
  if (!data.commands.some(c => c.id === id)) throw Error('Unknown conditional command: ' + id);
for (const c of data.commands)
  if (c.auth < data.adminLevel && /\ban admin\b|\(admin\)/i.test(c.desc) && !conditional.includes(c.id))
    throw Error('Admin-only arguments, add to conditional: ' + c.id);
// Words in the parameter list that stand for a value the player types.
const placeholders = ['int','float','string','player','name_of_spawn_cycle','waveX','wsfX','zeds','profile','template'];
const list = [...data.commands, ...data.settings].map(c => {
  const setting = c.option !== undefined;
  const names = setting ? [...c.names].sort((a,b) => a.length - b.length) : c.names;
  const hints = setting ? [c.values] : c.params;
  const choices = hints.map(h => {
    if (h === 'bool') return ['true','false'];
    if (h === '1-5') return ['1','2','3','4','5'];
    if (h === '1~4') return ['1','2','3','4'];
    if (/^\d+-\d+$/.test(h)) return [];
    // "wave" is a real word everywhere but in !cdpractice, where it is the wave number.
    return h.split('|').filter(v => /^[A-Za-z0-9_.+-]+$/.test(v) && !v.endsWith('...') &&
      !placeholders.includes(v) && !(v === 'wave' && c.id === 'cdpractice'));
  });
  if (['cdsc','cdscore','cdsca'].includes(c.id))
    choices[0] = [...(c.id === 'cdsc' ? ['tier:S','tier:A','tier:B','tier:C','tier:D','unmodded'] : []),'ini', ...cycles];
  const texts = {};
  for (const language of languages) {
    const own = data.settingText[language]?.[c.option];
    const [summary, help] = text.CMD[language]?.[c.id] ?? [own?.name, own?.help];
    if (!summary || !help) throw Error('Translation missing: ' + language + ' ' + c.id);
    texts[language] = {summary, help, hints};
  }
  if (c.group && !words['group.' + c.group]) throw Error('Unknown setting group: ' + c.group);
  const examples = setting ? [text.SETTING_EXAMPLES[c.option]] :
    (text.EXAMPLES[c.id] || []).map(x => x.split(' ').slice(1).join(' '));
  return { id:c.id, names, texts, choices,
    examples: examples.filter(v => v && !v.includes('<') && !choices[0]?.includes(v) && c.id !== 'cdreport'),
    category: c.id === 'cdpractice' ? 'practice' : groups[c.cat], group:c.group || '',
    admin:c.auth >= data.adminLevel, conditional:conditional.includes(c.id),
    share:c.view === 1 || c.view === 2 };
});
// Console commands; what they do is in texts.json.
const consoleNames = {
  cd: ['ImAdmin', 'AdminMenu', 'CheckAuthList', 'AddAuthorityInfo',
    'ShowPathNodesNum', 'CheckCustomStart', 'AddCustomStart', 'RemoveCustomStart', 'ClearCustomStart', 'SetExtraCommand'],
  kf2: ['AdminLogin', 'AdminLogout', 'Kick', 'KickBan', 'Admin',
    'Admin SetWave', 'Admin EndCurrentWave', 'Admin WinMatch', 'Admin SolePerksSystem']
};
for (const [category, names] of Object.entries(consoleNames))
  for (const name of names) {
    const word = part => words['console.' + name + '.' + part];
    const texts = Object.fromEntries(languages.map(l => [l,
      {summary:word('summary')[l], help:word('help')[l], hints:word('hint') ? [word('hint')[l]] : []}]));
    const hint = word('hint')?.[languages[0]] ?? '';
    list.push({id:name,names:[name],texts,category,group:'',
      choices:hint.includes('|')?[hint.split('|')]:[],examples:[],admin:true,console:true});
  }
if (new Set(list.flatMap(c => c.names.map(n => n.toLowerCase()))).size !== list.flatMap(c=>c.names).length)
  throw Error('Duplicate command');
fs.writeFileSync(process.argv[2], JSON.stringify(list));

// Use the web analyzer's supported-length mapping, scoring and overrides.
const scoring = require('../page/tierlist/scoring.js');
const source = require('../page/tierlist/data/cycles.json').cycles;
const overrides = require('../page/tierlist/overrides.json').cycles;
const rows = [];
for (const [name, {defs, inCatalog}] of Object.entries(source)) {
  for (const gameLength of ['long', 'medium', 'short']) {
    if (!scoring.defsForLength(defs, gameLength)) continue;
    const result = scoring.evaluate(name, defs, { ...scoring.CONFIG.baseline, gameLength }, overrides[name]);
    const {large, sc, fp, qpCount, waves} = result.metrics;
    if (large !== sc + fp + qpCount) throw Error('Unexpected large count: ' + name);
    rows.push({name, inCatalog, tier:result.tier, score:result.score, large, sc, fp, qp:qpCount, waves:waves.map(w=>w.large)});
  }
}
fs.writeFileSync(require('node:path').join(require('node:path').dirname(process.argv[2]),'cycles.json'), JSON.stringify(rows));
console.log('Cycles: %d variants',rows.length);
console.log('CD Overlay: %d commands, %d settings, %d console entries', data.commands.length, data.settings.length, list.length-data.commands.length-data.settings.length);
