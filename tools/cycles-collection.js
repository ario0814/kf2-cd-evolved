#!/usr/bin/env node
/*
 * The cycle collection in cycles/: every spawn cycle we know of, kept as data.
 *
 *   cycles/<name>.txt          the waves, one "SpawnCycleDefs=" line each (10 = Long, 7 = Normal,
 *                              4 = Short), the format of SpawnCycler and Combined Edition
 *   cycles/<name>.<len>.txt    another length of the same cycle (normal, short) when it has one
 *   cycles/catalog.json        per cycle: author, date, the places it was found (with commit),
 *                              whether the mod carries it (CDEvolvedCycles), notes
 *
 * Commands
 *   node tools/cycles-collection.js check
 *       every file parses (known zed codes, 10/7/4 waves), files and catalog match, and the
 *       cycles the mod carries are the same as in the collection
 *   node tools/cycles-collection.js export-mod
 *       adds the cycles of CDEvolvedCycles/Classes that the collection does not have yet
 *   node tools/cycles-collection.js import <dir> --source <name> --url <url> [--commit <sha>]
 *                                        [--dates <file: "name yyyy-mm-dd" per line>]
 *       adds the .txt (and .uc) cycles of <dir> that the collection does not have; an existing
 *       name with other waves is reported, not replaced
 *
 * The author of a cycle is what the cycle itself says (GetAuthor of a .uc), else empty: the
 * prefix of many names is the author's tag, but that is a guess and is not written in.
 */
'use strict';
const fs = require('fs');
const path = require('path');
const B = require('../page/tierlist/build.js');

const ROOT = path.resolve(__dirname, '..');
const DIR = path.join(ROOT, 'cycles');
const CATALOG = path.join(DIR, 'catalog.json');
const UC_DIR = path.join(ROOT, 'CDEvolvedCycles', 'Classes');
const NOT_CYCLES = new Set(['CD_SpawnCycle_Preset', 'CD_SpawnCycle_PresetBase']);
const LEN_BY_COUNT = { 10: 'long', 7: 'normal', 4: 'short' };
const FUNCS = { long: 'GetLongSpawnCycleDefs', normal: 'GetNormalSpawnCycleDefs', short: 'GetShortSpawnCycleDefs' };

function fail(msg) { console.error('cycles-collection: ' + msg); process.exit(1); }

function readCatalog() {
  if (!fs.existsSync(CATALOG)) return { cycles: {} };
  return JSON.parse(fs.readFileSync(CATALOG, 'utf8'));
}
function writeCatalog(cat) {
  const sorted = {};
  Object.keys(cat.cycles).sort().forEach((k) => { sorted[k] = cat.cycles[k]; });
  cat.cycles = sorted;
  fs.writeFileSync(CATALOG, JSON.stringify(cat, null, 2) + '\n');
}

/* Zed codes CD does not have (the Omega zeds of SpawnCycler, for example) are allowed in a
   cycle whose catalog entry lists them in unknownZeds: such a wave is kept as written. */
const unknownSeen = new Set();   // the unknown codes met by the last parseTxt

/** The zed codes of a wave that CD does not know */
function unknownCodes(w) {
  const out = [];
  for (const g of w.split(/[,_]/)) {
    const m = /^\d+([A-Za-z]+)[*!]*$/.exec(g);
    if (!m) continue;
    try { B.canonicalWave('1' + m[1]); } catch (e) { if (/unknown zed/.test(e.message)) out.push(m[1].toUpperCase()); }
  }
  return out;
}

/** The waves of a "SpawnCycleDefs=" text, canonical; throws on a bad group. */
function parseTxt(text, label, unknownOk) {
  const waves = text.split(/\r?\n/).filter((l) => /^\s*SpawnCycleDefs\s*=/.test(l))
    .map((l) => l.slice(l.indexOf('=') + 1).trim());
  if (!LEN_BY_COUNT[waves.length]) throw new Error(`${label}: ${waves.length} waves (10, 7 or 4 expected)`);
  unknownSeen.clear();
  return waves.map((w, i) => {
    if (!w) throw new Error(`${label}: wave ${i + 1} is empty`);
    const unknown = unknownCodes(w);
    if (unknown.length) {
      if (!unknownOk) throw new Error(`${label} wave ${i + 1}: unknown zed "${unknown[0]}"`);
      unknown.forEach((z) => unknownSeen.add(z));
      return w;
    }
    try { return B.canonicalWave(w); } catch (e) { throw new Error(`${label} wave ${i + 1}: ${e.message}`); }
  });
}

/** Two waves are the same if each squad has the same zeds (SpawnCycler merges 2AL_1GF_1AL to 3AL_1GF). */
function sameWave(a, b) {
  if (a === b) return true;
  const sq = (w) => w.split(',').map((s) => {
    const n = {};
    s.split('_').forEach((g) => { const m = /^(\d+)(.+)$/.exec(g); if (m) n[m[2]] = (n[m[2]] || 0) + +m[1]; });
    return Object.keys(n).sort().map((k) => n[k] + k).join('_');
  });
  const x = sq(a), y = sq(b);
  return x.length === y.length && x.every((s, i) => s === y[i]);
}
function sameWaves(a, b) { return !!a && !!b && a.length === b.length && a.every((w, i) => sameWave(w, b[i])); }
function txtOf(waves) { return waves.map((w) => 'SpawnCycleDefs=' + w).join('\n') + '\n'; }

function stripComments(src) { return src.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/[^\n]*/g, ''); }
function returned(src, fn) {
  const body = B.functionBody(src, fn);
  const m = body && /return\s+"([^"]*)"/.exec(body);
  return m ? m[1] : '';
}
/** {lengths: {long: [...], normal: [...], short: [...]}, author, date} of a .uc cycle */
function readUc(file) {
  const src = stripComments(fs.readFileSync(file, 'latin1'));
  const lengths = {};
  for (const [len, fn] of Object.entries(FUNCS)) {
    const defs = B.sinkAssignments(B.functionBody(src, fn) || '');
    if (defs.length === 0) continue;
    const label = `${path.basename(file)} ${len}`;
    if (LEN_BY_COUNT[defs.length] !== len) throw new Error(`${label}: ${defs.length} waves`);
    lengths[len] = defs.map((d, i) => {
      try { return B.canonicalWave(d); } catch (e) { throw new Error(`${label} wave ${i + 1}: ${e.message}`); }
    });
  }
  return { lengths, author: returned(src, 'GetAuthor'), date: returned(src, 'GetDate') };
}

/** name -> {len: waves} of the collection's files */
function readCollection(cat) {
  const out = {};
  for (const f of fs.readdirSync(DIR)) {
    const m = /^(.+?)(?:\.(normal|short|long))?\.txt$/.exec(f);
    if (!m) continue;
    const allowed = ((cat.cycles[m[1]] || {}).unknownZeds || []);
    const waves = parseTxt(fs.readFileSync(path.join(DIR, f), 'utf8'), f, allowed.length > 0);
    const extra = [...unknownSeen].filter((z) => !allowed.includes(z));
    if (extra.length) throw new Error(`${f}: zed codes CD does not know and the catalog does not list: ${extra.join(', ')}`);
    const len = LEN_BY_COUNT[waves.length];
    if (m[2] && m[2] !== len) throw new Error(`${f}: named ${m[2]} but has ${waves.length} waves`);
    out[m[1]] = out[m[1]] || {};
    if (out[m[1]][len]) throw new Error(`${m[1]}: two files with ${len} waves`);
    out[m[1]][len] = waves;
  }
  return out;
}
function modCycles() {
  const out = {};
  for (const f of fs.readdirSync(UC_DIR)) {
    const name = path.basename(f, '.uc');
    if (!f.endsWith('.uc') || NOT_CYCLES.has(name)) continue;
    out[name] = readUc(path.join(UC_DIR, f));
  }
  return out;
}
/** The main file is the longest length the cycle has; other lengths get a suffix. */
function writeCycle(name, lengths) {
  const order = ['long', 'normal', 'short'].filter((l) => lengths[l]);
  order.forEach((len, i) => {
    fs.writeFileSync(path.join(DIR, i === 0 ? `${name}.txt` : `${name}.${len}.txt`), txtOf(lengths[len]));
  });
  return order;
}
function addSource(entry, src) {
  entry.sources = entry.sources || [];
  if (!entry.sources.some((s) => s.url === src.url)) entry.sources.push(src);
}

function check() {
  const cat = readCatalog();
  const files = readCollection(cat);
  const mod = modCycles();
  const errors = [];
  for (const n of Object.keys(files)) if (!cat.cycles[n]) errors.push(`${n}: no entry in catalog.json`);
  for (const [n, e] of Object.entries(cat.cycles)) {
    if (!files[n]) { errors.push(`${n}: in catalog.json but has no file`); continue; }
    const lens = Object.keys(files[n]).sort().join(',');
    if ((e.lengths || []).slice().sort().join(',') !== lens) errors.push(`${n}: catalog lengths ${e.lengths} but files ${lens}`);
    if (!e.sources || !e.sources.length) errors.push(`${n}: no source`);
    if (!!e.inMod !== !!mod[n]) errors.push(`${n}: inMod is ${!!e.inMod} but the mod ${mod[n] ? 'has' : 'does not have'} it`);
  }
  for (const [n, c] of Object.entries(mod)) {
    if (!files[n]) { errors.push(`${n}: the mod has it, the collection does not (export-mod)`); continue; }
    for (const [len, w] of Object.entries(c.lengths)) {
      if (JSON.stringify(files[n][len]) !== JSON.stringify(w)) errors.push(`${n} ${len}: the mod and the collection differ`);
    }
  }
  if (errors.length) fail(errors.length + ' problem(s):\n  ' + errors.join('\n  '));
  console.log(`cycle collection: ${Object.keys(files).length} cycles, ${Object.keys(mod).length} in the mod, all OK`);
}

function exportMod() {
  const cat = readCatalog();
  const files = readCollection(cat);
  let n = 0;
  for (const [name, c] of Object.entries(modCycles())) {
    const e = cat.cycles[name] || (cat.cycles[name] = {});
    e.inMod = true;
    if (!files[name]) { e.lengths = writeCycle(name, c.lengths); n++; }
    else e.lengths = Object.keys(files[name]);
    if (!e.author && c.author) e.author = c.author;
    if (!e.date && c.date) e.date = c.date;
    addSource(e, { name: 'Combined Edition', url: 'https://github.com/Asapi1020/CD-Combined-Edition', commit: '0071bcb' });
  }
  writeCatalog(cat);
  console.log(`export-mod: ${n} cycle(s) written`);
}

function arg(name) { const i = process.argv.indexOf(name); return i > 0 ? process.argv[i + 1] : undefined; }

function importDir(dir) {
  const source = arg('--source'), url = arg('--url'), commit = arg('--commit'), datesFile = arg('--dates');
  if (!dir || !source || !url) fail('import <dir> --source <name> --url <url> [--commit <sha>] [--dates <file>]');
  const dates = {};
  if (datesFile) fs.readFileSync(datesFile, 'utf8').split(/\r?\n/).forEach((l) => { const p = l.trim().split(/\s+/); if (p[1]) dates[p[0]] = p[1]; });
  const cat = readCatalog();
  const files = readCollection(cat);
  const src = { name: source, url };
  if (commit) src.commit = commit;
  let added = 0;
  const different = [];
  for (const f of fs.readdirSync(dir).sort()) {
    let name, lengths, author = '', date = '', unknown = [];
    if (f.endsWith('.txt')) {
      name = path.basename(f, '.txt');
      const waves = parseTxt(fs.readFileSync(path.join(dir, f), 'utf8'), f, true);
      unknown = [...unknownSeen].sort();
      lengths = { [LEN_BY_COUNT[waves.length]]: waves };
    } else if (f.endsWith('.uc')) {
      name = path.basename(f, '.uc').replace(/^CD_SpawnCycle_Preset_/, '');
      const c = readUc(path.join(dir, f));
      lengths = c.lengths; author = c.author; date = c.date;
    } else continue;
    if (files[name] && cat.cycles[name]) {
      const exact = Object.entries(lengths).every(([l, w]) => JSON.stringify(files[name][l]) === JSON.stringify(w));
      const same = exact || Object.entries(lengths).every(([l, w]) => sameWaves(files[name][l], w));
      if (same) addSource(cat.cycles[name], exact ? src : Object.assign({ copy: 'the same squads, with repeated groups merged' }, src));
      else { different.push(name); console.log(`  ${name}: already in the collection with other waves, not replaced`); }
      continue;
    }
    const e = cat.cycles[name] = { author, date: date || dates[name] || '', inMod: false };
    if (unknown.length) e.unknownZeds = unknown;
    if (!date && dates[name]) e.dateNote = 'the date it was added to the source';
    e.lengths = writeCycle(name, lengths);
    addSource(e, src);
    files[name] = lengths;
    added++;
    console.log(`  + ${name} (${e.lengths.join(', ')})`);
  }
  writeCatalog(cat);
  console.log(`import: ${added} cycle(s) added from ${source}` + (different.length ? `; ${different.length} differ from the collection: ${different.join(', ')}` : ''));
}

const cmd = process.argv[2];
try {
  if (cmd === 'check') check();
  else if (cmd === 'export-mod') exportMod();
  else if (cmd === 'import') importDir(process.argv[3]);
  else fail('commands: check | export-mod | import <dir> --source <name> --url <url> [--commit <sha>] [--dates <file>]');
} catch (e) { fail(e.message); }
