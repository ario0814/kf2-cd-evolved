#!/usr/bin/env node
/* Tests for page/editor/model.js:  node page/editor/test.js */
'use strict';

const fs = require('fs');
const path = require('path');
const assert = require('assert');
const M = require('./model');
const T = require('../tierlist/scoring');

const ROOT = path.resolve(__dirname, '..', '..');
const UC_DIR = path.join(ROOT, 'CDEvolvedCycles', 'Classes');
const TIERLIST = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'tierlist', 'data', 'tierlist.json'), 'utf8'));

let passed = 0;
function test(name, fn) {
  try {
    fn();
    passed++;
  } catch (e) {
    console.error(`FAIL ${name}\n  ${e.message}`);
    process.exitCode = 1;
  }
}

test('groups are read like the game', () => {
  assert.deepStrictEqual(
    (({ n, code, special, raged }) => ({ n, code, special, raged }))(M.readGroup('3GF*')),
    { n: 3, code: 'GF', special: true, raged: false });
  assert.strictEqual(M.readGroup('2CC').code, 'CY');
  assert.strictEqual(M.readGroup('1MFP!').code, 'QP');
  assert.ok(M.readGroup('2XX').error);
  assert.ok(M.readGroup('GF').error);
  assert.ok(M.readGroup('1SC!').warning);
  assert.ok(M.readGroup('1SI*').warning);
});

test('wave text survives a read/write round trip', () => {
  const def = '2CY_1AL*,1SC_1FP!,3ST*';
  assert.strictEqual(M.waveText(M.readWave(def)), def);
  assert.strictEqual(M.cleanDef(' 2CY_ ,, 1AL '), '2CY,1AL');
  assert.deepStrictEqual(M.checkWave(def), []);
  assert.strictEqual(M.checkWave('').filter((p) => p.level === 'error').length, 1);
  assert.strictEqual(M.checkWave('2CY,1QQ').filter((p) => p.level === 'error').length, 1);
});

// Every cycle the game has: read the .uc, score it, compare with the tier list.
const ucFiles = fs.readdirSync(UC_DIR).filter((f) => f.endsWith('.uc') && !/^CD_SpawnCycle_Preset/.test(f));
test(`all ${ucFiles.length} .uc cycles import and score like the tier list`, () => {
  let checked = 0;
  for (const f of ucFiles) {
    const c = M.fromUc(fs.readFileSync(path.join(UC_DIR, f), 'utf8'));
    const ref = TIERLIST.cycles[c.name];
    assert.ok(ref, `${f}: ${c.name} is not in tierlist.json`);
    const r = M.score(c.name, c.waves, T.CONFIG.baseline);
    assert.ok(!r.error, `${c.name}: ${r.error}`);
    assert.strictEqual(r.score, ref.score, `${c.name}: score ${r.score} / tier list ${ref.score}`);
    assert.strictEqual(r.autoTier, ref.tier, `${c.name}: tier`);
    checked++;
  }
  assert.ok(checked > 70);
});

test('.uc export reads back the same cycle (Long and Short only)', () => {
  for (const f of ['bl_v2.uc', 'doom_v2_short.uc']) {
    const c = M.fromUc(fs.readFileSync(path.join(UC_DIR, f), 'utf8'));
    const back = M.fromUc(M.toUc(c, c.waves));
    assert.strictEqual(back.name, c.name);
    assert.strictEqual(back.author, c.author);
    assert.strictEqual(back.date, c.date);
    assert.deepStrictEqual(back.waves, c.waves.map(M.cleanDef), f);
  }
  assert.strictEqual(M.safeClassName('my cycle-v1'), 'my_cycle_v1');
  assert.strictEqual(M.safeClassName('1st'), 'c_1st');
});

test('ini export has the waves of one game length and reads back', () => {
  const c = M.fromUc(fs.readFileSync(path.join(UC_DIR, 'bl_v2.uc'), 'utf8'));
  for (const len of ['long', 'medium', 'short']) {
    const ini = M.toIni(c.waves, len);
    const back = M.fromIni(ini);
    assert.strictEqual(back.waves.length, M.LENGTH_WAVES[len], len);
    assert.deepStrictEqual(back.waves, T.defsForLength(c.waves.map(M.cleanDef), len));
    assert.ok(ini.startsWith('[CDEvolved.CD_Survival]\nSpawnCycle=ini\n'));
  }
  const s = M.fromUc(fs.readFileSync(path.join(UC_DIR, 'doom_v2_short.uc'), 'utf8'));
  assert.strictEqual(M.toIni(s.waves, 'long'), null);
  assert.strictEqual(M.fromIni(M.toIni(s.waves, 'short')).waves.length, 4);
});

test('custom cycle export has every game length by name', () => {
  const waves = Array.from({ length: 10 }, (_, i) => `${i + 1}CY_1GF`);
  const out = M.toCustom({ name: 'My Cycle', author: 'me "x"', date: '2026-12-16' }, waves);
  assert.ok(out.startsWith('[CDEvolved.CD_CustomCycles]\nCycleInfos=(Cycle="my_cycle",Author="me x",Date="2026-12-16")\n'));
  assert.strictEqual((out.match(/Length="short"/g) || []).length, 4);
  assert.strictEqual((out.match(/Length="normal"/g) || []).length, 7);
  assert.strictEqual((out.match(/Length="long"/g) || []).length, 10);
});

test('pasted text is recognised as JSON, .uc or ini', () => {
  const c = { name: 'x', author: 'a', date: '2026-12-15', waves: M.blankWaves(4).map(() => '1CY') };
  assert.deepStrictEqual(M.fromText(M.toJson(c, c.waves)).waves, c.waves);
  assert.deepStrictEqual(M.fromText(M.toUc(c, c.waves)).waves, c.waves);
  assert.deepStrictEqual(M.fromText('SpawnCycleDefs=1CY\nSpawnCycleDefs=2SL').waves, ['1CY', '2SL']);
  assert.deepStrictEqual(M.fromText('1CY\n2SL').waves, ['1CY', '2SL']);
});

test('wave numbers follow the scoring model', () => {
  const n = M.waveNumbers('1SC_1CY', 0, 10, T.CONFIG.baseline);
  assert.strictEqual(n.size, T.waveSize(0, 2, 3, 12));
  assert.strictEqual(n.cat.Large, Math.ceil(n.size / 2));
  assert.strictEqual(n.peakLarge, 16);
  assert.ok(M.waveNumbers('1QQ', 0, 10, T.CONFIG.baseline).error);
  assert.ok(M.score('x', ['1CY'], T.CONFIG.baseline).error);
});

console.log(`${passed} passed`);
