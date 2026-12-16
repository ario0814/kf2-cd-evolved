#!/usr/bin/env node
/**
 * Makes the tier list's KF2 difficulty marks from a sample dump of the game's own spawning.
 *
 *   node page/tierlist/vanilla.js <path to Launch.log>
 *
 * tools/Dump-VanillaCycles.ps1 starts the game with ?CDVanillaDump=<samples> and runs this.
 * The game writes, per difficulty (0 Normal .. 3 Hell on Earth), that many random Long games
 * of SpawnCycle=unmodded as CD wave definitions (CD_Survival.VanillaDumpTick, lines
 * CDVANILLA|difficulty|sample|wave|part). Each sample is scored like a cycle, at every preset
 * condition of the page; data/vanilla.json keeps the average, spread and Tier per difficulty.
 * Run node page/tierlist/build.js afterwards to put it into the page.
 */
'use strict';

const fs = require('fs');
const path = require('path');
const T = require('./scoring');

const OUT = path.join(__dirname, 'data', 'vanilla.json');
const DIFFS = ['normal', 'hard', 'suicidal', 'hoe'];
const condKey = (c) => [c.gameLength, c.difficulty, c.wsf, c.mm, c.cs].join('/');
const r1 = (x) => Math.round(x * 10) / 10;

function readLog(file) {
  const raw = fs.readFileSync(file);
  const text = raw[0] === 0xff && raw[1] === 0xfe ? raw.slice(2).toString('utf16le') : raw.toString('utf8');
  const parts = new Map(); // "d|s" -> [wave 1..10] -> text
  let done = null;
  for (const line of text.split(/\r?\n/)) {
    const i = line.indexOf('CDVANILLA');
    if (i < 0) continue;
    const f = line.slice(i).trim().split('|');
    if (f[0] === 'CDVANILLA_DONE') { done = parseInt(f[1], 10); continue; }
    if (f[0] !== 'CDVANILLA' || f.length < 5) continue;
    const key = `${f[1]}|${f[2]}`;
    const w = parseInt(f[3], 10);
    if (!parts.has(key)) parts.set(key, []);
    const waves = parts.get(key);
    waves[w - 1] = (waves[w - 1] || '') + f.slice(4).join('|');
  }
  return { parts, done };
}

function stats(values) {
  const v = values.slice().sort((a, b) => a - b);
  const q = (p) => v[Math.min(v.length - 1, Math.max(0, Math.round(p * (v.length - 1))))];
  const mean = v.reduce((a, b) => a + b, 0) / v.length;
  return { mean: r1(mean), min: r1(v[0]), p10: r1(q(0.1)), p90: r1(q(0.9)), max: r1(v[v.length - 1]) };
}

function main() {
  const file = process.argv[2];
  if (!file) {
    console.error('usage: node vanilla.js <Launch.log>');
    process.exit(2);
  }
  const { parts, done } = readLog(file);
  if (!done) {
    console.error('No CDVANILLA_DONE line in the log: the game did not finish the dump.');
    process.exit(1);
  }

  const samples = DIFFS.map(() => []);
  const errors = [];
  for (const [key, waves] of parts) {
    const [d, s] = key.split('|').map((x) => parseInt(x, 10));
    if (waves.length !== 10 || waves.some((w) => !w)) { errors.push(`difficulty ${d} sample ${s}: ${waves.filter(Boolean).length} waves`); continue; }
    samples[d].push({ s, defs: waves });
  }

  const conds = {};
  for (const p of T.CONFIG.presets) {
    const cond = T.normalizeCond(p.cond);
    conds[condKey(cond)] = DIFFS.map((id, d) => {
      const scored = [];
      for (const { s, defs } of samples[d]) {
        try { scored.push(T.evaluate(`kf2_${id}`, defs, cond)); } catch (e) { errors.push(`difficulty ${d} sample ${s}: ${e.message}`); }
      }
      if (!scored.length) return null;
      const st = stats(scored.map((r) => r.score));
      const avg = (k) => r1(scored.reduce((a, r) => a + r.metrics[k], 0) / scored.length);
      return Object.assign({ difficulty: d, id, n: scored.length, tier: T.tierFor(st.mean) }, st, {
        largePct: avg('largePct'), finalLargePct: avg('finalLargePct'), fpPct: avg('fpPct'), scPct: avg('scPct'),
        mediumPct: avg('mediumPct'), albinoPct: avg('albinoPct'), peakLarge: avg('peakLarge'),
      });
    });
  }

  if (errors.length) {
    console.error(errors.slice(0, 20).join('\n'));
    console.error(`${errors.length} problem(s); vanilla.json not written.`);
    process.exit(1);
  }
  const out = {
    source: 'KF2 SpawnCycle=unmodded: the game\'s own squad lists for Long and each difficulty, picked at random as KFAISpawnManager does (CD_SpawnCycleAnalyzer.GetVanillaCycleSized), sized for the baseline (HoE, WSF 12) and scored like a cycle',
    samples: done,
    scoringVersion: T.CONFIG.version,
    conds,
  };
  fs.writeFileSync(OUT, JSON.stringify(out, null, 2) + '\n');
  const base = conds[condKey(T.normalizeCond(T.CONFIG.baseline))];
  for (const r of base) console.log(`${r.id.padEnd(9)} ${String(r.mean).padStart(6)}  (${r.p10} - ${r.p90}, min ${r.min}, max ${r.max})  Tier ${r.tier}  Large ${r.largePct}%  final ${r.finalLargePct}%  n=${r.n}`);
  console.log(`Wrote ${path.relative(process.cwd(), OUT)}`);
}

main();
