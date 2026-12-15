#!/usr/bin/env node
/**
 * Compares the in-game scores (CD_CycleScorer, written to the game log with
 * ?CDScoreDump=1) with scoring.js, cycle by cycle.
 *
 *   node page/tierlist/compare-game.js <path to Launch.log>
 *
 * tools/Check-CycleScores.ps1 starts the game and runs this. Exit code 1 when
 * a score differs by more than 0.1, a tier or a tag differs, or a cycle is
 * missing on either side.
 */
'use strict';

const fs = require('fs');
const path = require('path');
const T = require('./scoring');

const CONDS = {
  standard: T.CONFIG.baseline,
  high: Object.assign({}, T.CONFIG.baseline, { mm: 48, cs: 8 }),
};

function readLog(file) {
  const raw = fs.readFileSync(file);
  // The game writes its log as UTF-8/ANSI; tolerate UTF-16 too.
  const text = raw[0] === 0xff && raw[1] === 0xfe ? raw.slice(2).toString('utf16le') : raw.toString('utf8');
  const rows = [];
  let done = null;
  const errors = [];
  const mods = [];
  for (const line of text.split(/\r?\n/)) {
    const i = line.indexOf('CDSCORE');
    if (i < 0) continue;
    const f = line.slice(i).trim().split('|');
    if (f[0] === 'CDSCORE') {
      rows.push({
        cond: f[1], name: f[2], score: parseFloat(f[3]), tier: f[4],
        tags: f[5] ? f[5].split(',') : [], largePct: parseFloat(f[6]),
        finalLargePct: parseFloat(f[7]), peakLarge: parseInt(f[8], 10), totalZeds: parseInt(f[9], 10),
      });
    } else if (f[0] === 'CDSCORE_MOD') {
      mods.push({ players: parseInt(f[1], 10), mod: parseFloat(f[2]) });
    } else if (f[0] === 'CDSCORE_DONE') {
      done = { presets: parseInt(f[1], 10), bad: parseInt(f[2], 10) };
    } else if (f[0] === 'CDSCORE_ERROR') {
      errors.push(`${f[1]}: ${f.slice(2).join('|')}`);
    }
  }
  return { rows, done, errors, mods };
}

function main() {
  const logFile = process.argv[2];
  if (!logFile) {
    console.error('usage: node compare-game.js <Launch.log>');
    process.exit(2);
  }
  const { rows, done, errors, mods } = readLog(logFile);
  if (!done) {
    console.error('No CDSCORE_DONE line in the log: the game did not finish the dump.');
    process.exit(1);
  }
  const cycles = JSON.parse(fs.readFileSync(path.join(__dirname, 'data', 'cycles.json'), 'utf8'));
  const defsOf = (name) => {
    const c = cycles.cycles ? cycles.cycles[name] : cycles[name];
    return c ? c.defs || c : null;
  };

  const problems = [];
  let compared = 0;
  let maxDiff = 0;
  for (const e of errors) problems.push(`game could not score ${e}`);
  // The game's own wave size multiplier (logged with 4 decimals) vs scoring.js
  for (const m of mods) {
    const js = T.waveSizeMulti(m.players);
    if (Math.abs(js - m.mod) > 0.00006) problems.push(`wave size multiplier for ${m.players}: game ${m.mod} / js ${js}`);
  }
  for (const r of rows) {
    const defs = defsOf(r.name);
    if (!defs) {
      problems.push(`${r.cond} ${r.name}: not in cycles.json`);
      continue;
    }
    const js = T.evaluate(r.name, defs, CONDS[r.cond]);
    const m = js.metrics;
    compared++;
    const d = Math.abs(js.score - r.score);
    maxDiff = Math.max(maxDiff, d);
    const issues = [];
    if (d > 0.1 + 1e-9) issues.push(`score game ${r.score} / js ${js.score}`);
    if (js.autoTier !== r.tier) issues.push(`tier game ${r.tier} / js ${js.autoTier}`);
    const jsTags = js.tags.filter((t) => t !== 'run').sort().join(',');
    const gameTags = r.tags.slice().sort().join(',');
    if (jsTags !== gameTags) issues.push(`tags game [${gameTags}] / js [${jsTags}]`);
    if (m.totalZeds !== r.totalZeds) issues.push(`zeds game ${r.totalZeds} / js ${m.totalZeds}`);
    if (m.peakLarge !== r.peakLarge) issues.push(`peak game ${r.peakLarge} / js ${m.peakLarge}`);
    if (Math.abs(m.largePct - r.largePct) > 0.01) issues.push(`large% game ${r.largePct} / js ${m.largePct.toFixed(4)}`);
    if (issues.length) problems.push(`${r.cond} ${r.name}: ${issues.join('; ')}`);
  }

  // Every catalog cycle must be there, for both conditions.
  for (const cond of Object.keys(CONDS)) {
    const seen = new Set(rows.filter((r) => r.cond === cond).map((r) => r.name));
    const list = cycles.cycles || cycles;
    for (const name of Object.keys(list)) {
      const inCatalog = list[name].inCatalog !== false;
      if (inCatalog && !seen.has(name)) problems.push(`${cond} ${name}: missing in the game log`);
    }
  }

  console.log(`Game presets: ${done.presets}, rows compared: ${compared}, largest score difference: ${maxDiff.toFixed(2)}`);
  if (problems.length) {
    console.log(`${problems.length} difference(s):`);
    for (const p of problems) console.log('  ' + p);
    process.exit(1);
  }
  console.log('In-game scores, tiers and tags match scoring.js.');
}

main();
