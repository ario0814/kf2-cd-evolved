// Tests for the tier list scoring and the .uc reader.  Run: node page/tierlist/test.js
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const T = require('./scoring');
const B = require('./build');

const HERE = __dirname;
const cycles = JSON.parse(fs.readFileSync(path.join(HERE, 'data', 'cycles.json'), 'utf8')).cycles;
const published = JSON.parse(fs.readFileSync(path.join(HERE, 'data', 'tierlist.json'), 'utf8'));
const overrides = JSON.parse(fs.readFileSync(path.join(HERE, 'overrides.json'), 'utf8'));
const wiki = JSON.parse(fs.readFileSync(path.join(HERE, 'wiki.json'), 'utf8'));

const wave = (def) => Array(10).fill(def);

test('zed codes resolve like CD_ZedNameUtils', () => {
  const key = (c) => (T.resolveZedCode(c) || {}).key;
  assert.equal(key('CC'), 'CY');
  assert.equal(key('CY'), 'CY');
  assert.equal(key('CS'), 'SL');
  assert.equal(key('MFP'), 'QP');
  assert.equal(key('MF'), 'QP');
  assert.equal(key('F'), 'FP');
  assert.equal(key('G'), 'GF');
  assert.equal(key('H'), 'HU');
  assert.equal(key('TRAPPER'), 'DE');
  assert.equal(key('scrake'), 'SC');
  assert.equal(T.resolveZedCode('S'), null); // ambiguous: needs 2 letters
});

test('groups: albino, EDAR specials, rage', () => {
  assert.deepEqual(T.parseGroup('3GF*'), { n: 3, key: 'GF', cat: 'Trash', albino: true, raged: false });
  assert.deepEqual(T.parseGroup('2ST*'), { n: 2, key: 'EDAR', cat: 'Medium', albino: false, raged: false });
  assert.equal(T.parseGroup('1FP!').raged, true);
  assert.equal(T.parseGroup('1MFP!').raged, true);
  assert.equal(T.parseGroup('1SC!').raged, false); // scrakes have no raged class
  assert.throws(() => T.parseGroup('XX'));
});

test('empty pieces are dropped like SplitString(..., true)', () => {
  const sq = T.parseSquads(',_1CY,,2CR_');
  assert.equal(sq.length, 2);
  assert.equal(sq[1][0].key, 'CR');
});

test('wave size matches the game (truncated)', () => {
  assert.equal(T.waveSize(2, 2, 3, 12), 313);
  assert.equal(T.waveSize(0, 2, 3, 6), 191); // 25 * 1.7 * 4.5 = 191.25
  assert.equal(T.waveSize(0, 0, 3, 1), 42); // 25 * 1.7 * 1.0 = 42.5
});

test('game length picks the same waves as the game and does not mutate', () => {
  const defs = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  assert.deepEqual(T.defsForLength(defs, 'medium'), ['0', '1', '3', '5', '6', '8', '9']);
  assert.deepEqual(T.defsForLength(defs, 'short'), ['0', '3', '6', '9']);
  assert.equal(defs.length, 10);
  assert.equal(T.defsForLength(['a', 'b', 'c', 'd'], 'long'), null);
});

test('wave expansion repeats squads and cuts the last group', () => {
  const w = T.analyzeWave(T.parseSquads('3GF*_2FP!,1CY_10CR'), 313, 32, 6);
  assert.deepEqual(w.counts, { GF: 60, FP: 40, CY: 20, CR: 193 });
  assert.equal(w.albino, 60);
  assert.equal(w.raged, 40);
});

test('peak density = most Large in a window of MM spawns, burst = window of CS', () => {
  // FP FP CY x10 | FP FP CY x10 ...
  const sq = T.parseSquads('2FP,10CY');
  assert.equal(T.analyzeWave(sq, 24, 12, 2).peakLarge, 2);
  assert.equal(T.analyzeWave(sq, 24, 13, 2).peakLarge, 3);
  assert.equal(T.analyzeWave(sq, 24, 13, 2).burstLarge, 2);
  assert.equal(T.maxWindowSum(Uint8Array.from([1, 0, 1, 1, 0]), 5, 2), 2);
  assert.equal(T.maxWindowSum(Uint8Array.from([1, 1]), 2, 10), 2);
});

test('more Large means a higher score', () => {
  const light = T.evaluate('light', wave('4CY,4CR,2SL_1BL,1SC'), T.CONFIG.baseline);
  const heavy = T.evaluate('heavy', wave('4CY,4CR,2SL_1BL,1SC_2FP'), T.CONFIG.baseline);
  assert.ok(heavy.score > light.score + 10, `${heavy.score} vs ${light.score}`);
  assert.ok(heavy.tags.includes('fp_heavy'));
});

test('weights add up to 1 and tiers are ordered', () => {
  const sum = Object.values(T.CONFIG.metrics).reduce((a, m) => a + m.weight, 0);
  assert.ok(Math.abs(sum - 1) < 1e-9, String(sum));
  assert.equal(T.tierFor(80), 'S');
  assert.equal(T.tierFor(79.9), 'A');
  assert.equal(T.tierFor(60), 'A');
  assert.equal(T.tierFor(50), 'B');
  assert.equal(T.tierFor(34.9), 'D');
  assert.equal(T.tierFor(-20), 'D');
});

test('overrides change tier and tags but keep the automatic tier', () => {
  const defs = wave('4CY,4CR,2SL_1BL,1SC');
  const r = T.evaluate('x', defs, T.CONFIG.baseline, { tier: 'S', addTags: ['husk'], removeTags: ['qp'], note: 'test' });
  assert.equal(r.tier, 'S');
  assert.equal(r.overridden, true);
  assert.notEqual(r.autoTier, 'S');
  assert.ok(r.tags.includes('husk'));
});

test('short-only cycles are scored on Short; long cycles follow the condition', () => {
  const short = T.analyzeCycle(['4CY', '4CY', '4CY', '1SC_4CY'], { gameLength: 'long' });
  assert.equal(short.cond.gameLength, 'short');
  assert.equal(short.waveCount, 4);
  assert.equal(T.analyzeCycle(wave('4CY'), { gameLength: 'medium' }).waveCount, 7);
});

test('.uc reader joins $-concatenated literals and skips comments', () => {
  const body = B.functionBody(`function GetLongSpawnCycleDefs( out array<string> sink )
  {
    // sink[i++] = "9FP";
    sink[i++] = "4CC," $
      "2SL_1BL";
    sink[i++] =
      "1MFP!";
  }`.replace(/\/\/[^\n]*/g, ''), 'GetLongSpawnCycleDefs');
  assert.deepEqual(B.sinkAssignments(body), ['4CC,2SL_1BL', '1MFP!']);
  assert.equal(B.canonicalWave('4CC,,2CS_1MFP!_'), '4CY,2SL_1QP!');
});

test('every game cycle is present and scores', () => {
  const ucDir = path.join(HERE, '..', '..', 'CDEvolvedCycles', 'Classes');
  const classes = fs.readdirSync(ucDir).filter((f) => f.endsWith('.uc')).map((f) => path.basename(f, '.uc'))
    .filter((n) => !n.startsWith('CD_SpawnCycle_Preset'));
  assert.deepEqual(Object.keys(cycles).sort(), classes.sort());
  for (const n of classes) {
    const r = published.cycles[n];
    assert.ok(r, `${n} missing from tierlist.json`);
    assert.ok('SABCD'.includes(r.tier) && r.tier.length === 1, `${n}: ${r.tier}`);
    assert.ok(Number.isFinite(r.score));
  }
});

test('published tierlist.json is up to date (re-run build.js if this fails)', () => {
  const fresh = T.evaluateAll(cycles, T.CONFIG.baseline, overrides);
  for (const r of fresh) {
    const p = published.cycles[r.name];
    assert.equal(p.score, r.score, r.name);
    assert.equal(p.tier, r.tier, r.name);
    assert.deepEqual(p.tags, r.tags, r.name);
  }
});

test('published ini matches tierlist.json (re-run build.js if this fails)', () => {
  const file = fs.readFileSync(path.join(HERE, 'data', B.INI_NAME), 'utf8');
  // git may check the file out with LF or CRLF; compare the lines
  assert.equal(file.replace(/\r\n/g, '\n'), B.iniText(published).replace(/\r\n/g, '\n'));
  const rows = file.split(/\r?\n/).filter((l) => l.startsWith('Cycles=('));
  assert.equal(rows.length, Object.keys(published.cycles).length);
  for (const row of rows) {
    const name = row.match(/Cycle="([^"]+)"/)[1];
    const p = published.cycles[name];
    assert.ok(row.includes(`,Tier=${p.tier},`), name);
    assert.ok(row.includes(`,Rank=${p.rank || 0},`), name);
    assert.equal(Number(row.match(/Score=([-\d.]+)/)[1]), p.score, name);
    const tags = row.match(/Tags=\(([^)]*)\)/);
    assert.deepEqual(tags ? tags[1].split(',') : [], p.tags, name);
    // parentheses balance, so the struct import does not swallow the next line
    assert.equal((row.match(/\(/g) || []).length, (row.match(/\)/g) || []).length, name);
  }
});

test('sanity: basic_light is easier than nam_pro_v5, which is easier than ts_mig_v3', () => {
  const s = (n) => published.cycles[n].score;
  assert.ok(s('basic_light') < s('nam_pro_v5'));
  assert.ok(s('nam_pro_v5') < s('ts_mig_v3'));
});

test('final-wave Large % and QP agree with the wiki (validates parsing and wave sizes)', () => {
  for (const [name, w] of Object.entries(wiki.cycles)) {
    if (!cycles[name]) continue; // challenge_v1, ts_mig_v3_plus are not in the game
    const m = T.analyzeCycle(cycles[name].defs, T.CONFIG.baseline);
    assert.ok(Math.abs(m.finalLargePct - w.finalLargePct) <= 1.5, `${name}: ${m.finalLargePct.toFixed(1)} vs ${w.finalLargePct}`);
    assert.equal(m.qpCount > 0, w.qp !== 'none', `${name}: QP`);
  }
});

test('no catalog cycle is more than one tier away from the wiki class', () => {
  const order = T.CONFIG.tiers.map((t) => t.id);
  for (const [name, w] of Object.entries(wiki.cycles)) {
    const p = published.cycles[name];
    if (!p || !p.inCatalog) continue;
    const gap = Math.min(...wiki.expectedTiers[w.class].map((t) => Math.abs(order.indexOf(t) - order.indexOf(p.tier))));
    assert.ok(gap <= 1, `${name}: ${p.tier} vs wiki ${w.class}`);
  }
});

test('KF2 difficulty marks: every preset, four difficulties, ordered and sane (vanilla.js)', () => {
  const file = path.join(__dirname, 'data', 'vanilla.json');
  if (!fs.existsSync(file)) return; // not dumped yet: the page hides the marks
  const v = JSON.parse(fs.readFileSync(file, 'utf8'));
  assert.equal(v.scoringVersion, T.CONFIG.version, 'scored with another scoring version: run tools/Dump-VanillaCycles.ps1 again');
  const key = (c) => [c.gameLength, c.difficulty, c.wsf, c.mm, c.cs].join('/');
  for (const p of T.CONFIG.presets) {
    const rows = v.conds[key(T.normalizeCond(p.cond))];
    assert.ok(rows && rows.length === 4, `${p.id}: four difficulties`);
    rows.forEach((r, d) => {
      assert.equal(r.difficulty, d);
      assert.ok(r.n >= 10, `${p.id} ${r.id}: at least 10 samples`);
      assert.ok(r.min <= r.p10 && r.p10 <= r.mean && r.mean <= r.p90 && r.p90 <= r.max, `${p.id} ${r.id}: spread in order`);
      assert.equal(r.tier, T.tierFor(r.mean));
    });
    // harder difficulties spawn more Large, never fewer, by more than the noise
    assert.ok(rows[3].mean > rows[0].mean, `${p.id}: HoE above Normal`);
  }
});
