#!/usr/bin/env node
/**
 * Regenerates the cycle data and the tier list from the game's cycle classes.
 *
 *   node page/tierlist/build.js
 *
 * Reads   CDEvolvedCycles/Classes/*.uc        (every cycle class in the game)
 *         CDEvolved/Classes/CD_SpawnCycleCatalog.uc (which ones the catalog registers)
 *         page/tierlist/overrides.json        (manual tier/tag corrections)
 *         page/tierlist/wiki.json             (wiki classification, compared and reported only)
 *         page/tierlist/data/vanilla.json     KF2's own spawning per difficulty (vanilla.js), if present
 * Writes  page/tierlist/data/cycles.json      all cycles: author, date, catalog flag, wave defs
 *         page/tierlist/data/tierlist.json    for the game: name -> {score, tier, tags}
 *         page/tierlist/data/KFCDEvolved_CycleTier.ini  the same for UnrealScript (config class, see iniText)
 *         page/tierlist/data/bundle.js        cycles + overrides for the web page (works from file://)
 *         page/cycleDefs.js, page/spawnCycle.json  wave defs for the existing analyzer page
 *
 * Wave defs are written with canonical zed codes (CY, SL, AL, GF, ST, CR, BL,
 * SI, HU, SC, FP, QP, DE, DL, DR...) so the analyzer understands every cycle
 * (the .uc files also use CC, CS, MFP, ...). The .uc files stay the source of truth.
 */
'use strict';

const fs = require('fs');
const path = require('path');
const T = require('./scoring');

const ROOT = path.resolve(__dirname, '..', '..');
const UC_DIR = path.join(ROOT, 'CDEvolvedCycles', 'Classes');
const CATALOG = path.join(ROOT, 'CDEvolved', 'Classes', 'CD_SpawnCycleCatalog.uc');
const OUT_DIR = path.join(__dirname, 'data');
const OVERRIDES = path.join(__dirname, 'overrides.json');
const WIKI = path.join(__dirname, 'wiki.json');
const NOT_CYCLES = new Set(['CD_SpawnCycle_Preset', 'CD_SpawnCycle_PresetBase']);

function stripComments(src) {
  // Cycle strings never contain "//" or "/*", so a plain strip is safe.
  return src.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/[^\r\n]*/g, '');
}

/** Body of `function <name>(...) { ... }`, or null. */
function functionBody(src, name) {
  // `function string GetAuthor()` - allow a return type before the name
  const re = new RegExp(`function\\s+(?:\\w+\\s+)?${name}\\s*\\(`, 'i');
  const m = re.exec(src);
  if (!m) return null;
  const open = src.indexOf('{', m.index);
  if (open < 0) return null;
  let depth = 0;
  let inStr = false;
  for (let i = open; i < src.length; i++) {
    const ch = src[i];
    if (inStr) {
      if (ch === '"') inStr = false;
      continue;
    }
    if (ch === '"') inStr = true;
    else if (ch === '{') depth++;
    else if (ch === '}' && --depth === 0) return src.slice(open + 1, i);
  }
  return null;
}

/** `sink[i++] = "a" $ "b";` statements -> ["ab", ...] in order. */
function sinkAssignments(body) {
  const out = [];
  const re = /sink\s*\[[^\]]*\]\s*=\s*((?:"[^"]*"\s*\$?\s*)+);/g;
  let m;
  while ((m = re.exec(body))) {
    const parts = m[1].match(/"[^"]*"/g).map((s) => s.slice(1, -1));
    out.push(parts.join('').replace(/\s+/g, ''));
  }
  return out;
}

/** `define NAME "value"` macros from CDEvolvedCycles/*.uci (UTF-16 or UTF-8). */
function readMacros() {
  const macros = {};
  for (const f of fs.readdirSync(path.dirname(UC_DIR)).filter((x) => x.endsWith('.uci'))) {
    const buf = fs.readFileSync(path.join(path.dirname(UC_DIR), f));
    const text = buf[0] === 0xff && buf[1] === 0xfe ? buf.toString('utf16le') : buf.toString('utf8');
    for (const m of text.matchAll(/`define\s+(\w+)\s+"([^"]*)"/g)) macros[m[1]] = m[2];
  }
  return macros;
}
const MACROS = readMacros();

function returnedString(src, name) {
  const body = functionBody(src, name);
  if (!body) return '';
  let m = /return\s+"([^"]*)"/.exec(body);
  if (m) return m[1];
  m = /return\s+`(\w+)/.exec(body);
  return m && MACROS[m[1]] !== undefined ? MACROS[m[1]] : '';
}

/** Rewrite a wave def with canonical codes (validates every group too). */
function canonicalWave(def) {
  // Empty pieces are dropped, like the game's SplitString(..., true).
  return def.split(',').map((squad) => squad.split('_').filter((g) => g !== '').map((g) => {
    const m = /^(\d+)([A-Za-z]+)([*!]*)$/.exec(g);
    if (!m) throw new Error(`bad group "${g}"`);
    const z = T.resolveZedCode(m[2]);
    if (!z) throw new Error(`unknown zed "${m[2]}"`);
    return m[1] + z.key + m[3];
  }).join('_')).filter((sq) => sq !== '').join(',');
}

function readCycle(file) {
  const name = path.basename(file, '.uc');
  const src = stripComments(fs.readFileSync(file, 'latin1'));
  let defs = sinkAssignments(functionBody(src, 'GetLongSpawnCycleDefs') || '');
  if (defs.length === 0) defs = sinkAssignments(functionBody(src, 'GetShortSpawnCycleDefs') || '');
  if (defs.length !== 10 && defs.length !== 4) {
    throw new Error(`${name}: expected 10 (Long) or 4 (Short) waves, found ${defs.length}`);
  }
  defs.forEach((d, i) => { if (!d) throw new Error(`${name}: wave ${i + 1} is empty`); });
  return {
    name,
    author: returnedString(src, 'GetAuthor'),
    date: returnedString(src, 'GetDate'),
    defs: defs.map((d, i) => {
      try { return canonicalWave(d); } catch (e) { throw new Error(`${name} wave ${i + 1}: ${e.message}`); }
    }),
  };
}

function catalogNames() {
  const src = fs.readFileSync(CATALOG, 'latin1');
  return new Set([...src.matchAll(/class'CDEvolvedCycles\.([A-Za-z0-9_]+)'/g)].map((m) => m[1]));
}

/** Lines describing where the scores disagree with the wiki classification. */
function compareWithWiki(results, wiki) {
  const order = T.CONFIG.tiers.map((t) => t.id);
  const lines = [];
  for (const r of results) {
    const w = wiki.cycles[r.name];
    if (!w) continue;
    const ours = r.metrics.finalLargePct;
    if (Math.abs(ours - w.finalLargePct) > 1.5) lines.push(`${r.name}: final-wave Large ${ours.toFixed(1)}% vs wiki ${w.finalLargePct}%`);
    if ((r.metrics.qpCount > 0) !== (w.qp !== 'none')) lines.push(`${r.name}: QP ${r.metrics.qpCount} vs wiki ${w.qp}`);
    const want = wiki.expectedTiers[w.class];
    if (!want.includes(r.tier)) {
      const gap = Math.min(...want.map((t) => Math.abs(order.indexOf(t) - order.indexOf(r.tier))));
      lines.push(`${r.name}: tier ${r.tier} (${r.score.toFixed(1)}), wiki ${w.class} expects ${want.join('/')} - ${gap} tier${gap > 1 ? 's' : ''} off`);
    }
  }
  return lines.length ? lines : ['no differences'];
}

/**
 * The game data as a KF2 config ini, so UnrealScript can read it with a config
 * class instead of parsing JSON. Proposed class (not in the game yet):
 *
 *   class CD_CycleTierList extends Object config(CDEvolved_CycleTier);
 *   struct CycleTierInfo {
 *     var string Cycle; var float Score; var name Tier, AutoTier; var int Rank;
 *     var bool InCatalog, bShort; var array<name> Tags;
 *     var float LargePct, FinalLargePct; var int PeakLarge;
 *   };
 *   struct TierBound { var name Tier; var float Min; };
 *   var config int Version; var config string BaselineGameLength;
 *   var config int BaselineDifficulty, BaselineWSF, BaselineMM, BaselineCS;
 *   var config array<TierBound> TierBounds; var config array<name> TagIds;
 *   var config array<CycleTierInfo> Cycles;
 *
 * config(CDEvolved_CycleTier) reads KFCDEvolved_CycleTier.ini, hence the file name.
 * Same order as tierlist.json (hardest first). Rank is 0 for cycles outside the
 * catalog. A cycle with no tags has no Tags field. The text is ASCII only
 * (labels are Japanese and belong in Localization), so the encoding question
 * of KF2 ini files does not arise; lines end in CRLF like KF2's own ini files.
 * Pure function of the tierlist.json object, so the test can check the file.
 */
const INI_SECTION = 'CDEvolved.CD_CycleTierList';
const INI_NAME = 'KFCDEvolved_CycleTier.ini';
function iniText(game) {
  const b = game.baseline;
  const num = (x) => (Number.isInteger(x) ? x.toFixed(1) : String(x));
  const bool = (x) => (x ? 'True' : 'False');
  const lines = [
    `; Generated by page/tierlist/build.js from ${game.generatedFrom.split(' ')[0]} - do not edit.`,
    '; Regenerate: node page/tierlist/build.js   Method: docs/TIERLIST.md',
    `; Score and Tier are for the baseline below. Tiers: score >= Min, first match from the top; below the last bound is ${game.tiers[game.tiers.length - 1].id}.`,
    `[${INI_SECTION}]`,
    `Version=${game.version}`,
    `BaselineGameLength=${b.gameLength[0].toUpperCase()}${b.gameLength.slice(1)}`,
    `BaselineDifficulty=${b.difficulty}`,
    `BaselineWSF=${b.wsf}`,
    `BaselineMM=${b.mm}`,
    `BaselineCS=${b.cs}`,
  ];
  for (const t of game.tiers) if (t.min !== null) lines.push(`TierBounds=(Tier=${t.id},Min=${num(t.min)})`);
  for (const t of game.tags) lines.push(`TagIds=${t.id}`);
  for (const [name, c] of Object.entries(game.cycles)) {
    const fields = [
      `Cycle="${name}"`, `Score=${num(c.score)}`, `Tier=${c.tier}`, `AutoTier=${c.autoTier}`,
      `Rank=${c.rank || 0}`, `InCatalog=${bool(c.inCatalog)}`, `bShort=${bool(c.length === 'short')}`,
    ];
    if (c.tags.length) fields.push(`Tags=(${c.tags.join(',')})`);
    fields.push(`LargePct=${num(c.largePct)}`, `FinalLargePct=${num(c.finalLargePct)}`, `PeakLarge=${c.peakLarge}`);
    lines.push(`Cycles=(${fields.join(',')})`);
  }
  const text = lines.join('\r\n') + '\r\n';
  const bad = text.match(/[^\x09\x0a\x0d\x20-\x7e]/);
  if (bad) throw new Error(`${INI_NAME}: non-ASCII character "${bad[0]}"`);
  if (/[",()]/.test(Object.keys(game.cycles).join(''))) throw new Error(`${INI_NAME}: cycle name needs escaping`);
  return text;
}

function writeFile(file, text, { crlf = false } = {}) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, crlf ? text : text.replace(/\r?\n/g, '\n'), 'utf8');
  console.log(`  wrote ${path.relative(ROOT, file)}`);
}

function main() {
  const catalog = catalogNames();
  const files = fs.readdirSync(UC_DIR).filter((f) => f.endsWith('.uc') && !NOT_CYCLES.has(path.basename(f, '.uc'))).sort();
  const cycles = {};
  for (const f of files) {
    const c = readCycle(path.join(UC_DIR, f));
    cycles[c.name] = { author: c.author, date: c.date, inCatalog: catalog.has(c.name), length: c.defs.length === 4 ? 'short' : 'long', defs: c.defs };
  }
  const missing = [...catalog].filter((n) => !cycles[n]);
  if (missing.length) throw new Error(`catalog lists cycles with no class: ${missing.join(', ')}`);

  const overrides = JSON.parse(fs.readFileSync(OVERRIDES, 'utf8'));
  for (const n of Object.keys(overrides.cycles || {})) {
    if (!cycles[n]) throw new Error(`overrides.json: unknown cycle "${n}"`);
    const t = overrides.cycles[n].tier;
    if (t && !T.CONFIG.tiers.some((x) => x.id === t)) throw new Error(`overrides.json: bad tier "${t}" for ${n}`);
  }

  const results = T.evaluateAll(cycles, T.CONFIG.baseline, overrides);
  const wiki = JSON.parse(fs.readFileSync(WIKI, 'utf8'));
  const generatedFrom = 'CDEvolvedCycles/Classes/*.uc (node page/tierlist/build.js)';

  console.log(`CD Evolved tier list: ${files.length} cycle classes, ${catalog.size} in the catalog`);

  writeFile(path.join(OUT_DIR, 'cycles.json'), JSON.stringify({ generatedFrom, cycles }, null, 1) + '\n');

  const round = (x, d) => Math.round(x * 10 ** d) / 10 ** d;
  const game = {
    version: T.CONFIG.version,
    generatedFrom,
    baseline: T.CONFIG.baseline,
    tiers: T.CONFIG.tiers.map((t) => ({ id: t.id, min: Number.isFinite(t.min) ? t.min : null, label: t.label })),
    tags: T.CONFIG.tags.map((t) => ({ id: t.id, label: t.label })),
    cycles: {},
  };
  let catalogRank = 0;
  for (const r of results) {
    const inCatalog = cycles[r.name].inCatalog;
    game.cycles[r.name] = {
      score: r.score,
      tier: r.tier,
      autoTier: r.autoTier,
      rank: inCatalog ? ++catalogRank : null, // 1 = hardest among the catalog cycles
      tags: r.tags,
      inCatalog,
      length: cycles[r.name].length,
      largePct: round(r.metrics.largePct, 2),
      finalLargePct: round(r.metrics.finalLargePct, 2),
      peakLarge: r.metrics.peakLarge,
      wiki: wiki.cycles[r.name] ? wiki.cycles[r.name].class : null,
    };
  }
  writeFile(path.join(OUT_DIR, 'tierlist.json'), JSON.stringify(game, null, 1) + '\n');
  writeFile(path.join(OUT_DIR, INI_NAME), iniText(game), { crlf: true });

  // KF2's own spawning per difficulty, as reference marks (vanilla.js; null until it was dumped)
  const vanillaFile = path.join(OUT_DIR, 'vanilla.json');
  const vanilla = fs.existsSync(vanillaFile) ? JSON.parse(fs.readFileSync(vanillaFile, 'utf8')) : null;
  writeFile(path.join(OUT_DIR, 'bundle.js'),
    `// Generated by page/tierlist/build.js - do not edit.\nwindow.CD_TIER_DATA = ${JSON.stringify({ generatedFrom, cycles, overrides, wiki, vanilla })};\n`);

  // Existing analyzer page (index.html): same defs, canonical codes.
  const defsOnly = {};
  for (const n of Object.keys(cycles)) defsOnly[n] = cycles[n].defs;
  writeFile(path.join(ROOT, 'page', 'cycleDefs.js'),
    `// Generated by page/tierlist/build.js - do not edit.\nconst spawnCycleDefs = ${JSON.stringify(defsOnly, null, 2)};\n`);
  writeFile(path.join(ROOT, 'page', 'spawnCycle.json'), JSON.stringify(defsOnly, null, 2) + '\n');

  console.log('\nTop 5:');
  for (const r of results.slice(0, 5)) console.log(`  ${r.tier}  ${r.score.toFixed(1).padStart(6)}  ${r.name}`);
  console.log('Bottom 5:');
  for (const r of results.slice(-5)) console.log(`  ${r.tier}  ${r.score.toFixed(1).padStart(6)}  ${r.name}`);
  console.log('\nCompared with the wiki (' + wiki.source + '):');
  for (const line of compareWithWiki(results, wiki)) console.log('  ' + line);

  const byTier = {};
  for (const r of results) byTier[r.tier] = (byTier[r.tier] || 0) + 1;
  console.log('Tiers:', T.CONFIG.tiers.map((t) => `${t.id}=${byTier[t.id] || 0}`).join(' '));
}

if (require.main === module) {
  try {
    main();
  } catch (e) {
    console.error(`build failed: ${e.message}`);
    process.exit(1);
  }
}

module.exports = { iniText, INI_NAME, readCycle, sinkAssignments, functionBody, canonicalWave, compareWithWiki };
