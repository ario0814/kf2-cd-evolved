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
 * Writes  page/tierlist/data/cycles.json      all cycles: author, date, catalog flag, wave defs
 *         page/tierlist/data/tierlist.json    for the game: name -> {score, tier, tags}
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

function writeFile(file, text) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, text.replace(/\r?\n/g, '\n'), 'utf8');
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

  writeFile(path.join(OUT_DIR, 'bundle.js'),
    `// Generated by page/tierlist/build.js - do not edit.\nwindow.CD_TIER_DATA = ${JSON.stringify({ generatedFrom, cycles, overrides, wiki })};\n`);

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

module.exports = { readCycle, sinkAssignments, functionBody, canonicalWave, compareWithWiki };
