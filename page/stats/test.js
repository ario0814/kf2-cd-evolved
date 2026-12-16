/* Tests for the stats data model: node stats/test.js */
'use strict';
const assert = require('assert');
const M = require('./model.js');

let failed = 0;
function it(name, fn) {
  try { fn(); console.log('  ok   ' + name); } catch (e) { failed++; console.log('  FAIL ' + name + '\n       ' + e.message); }
}

/* A small match in the server's format (CD_DetailStats.WriteJSON, version 2) */
function match(over) {
  return Object.assign({
    version: 2, mod: 'CD Evolved test', time: '2026/12/16 - 00:50:35', map: 'KF-NUKED', cycle: 'rd_sam',
    difficulty: 3, gameLength: 0, waveReached: 2, victory: false,
    settingsCode: 'cde1/sc=rd_sam/mm=40/cs=8/wsf=12',
    teamWaves: [{ wave: 1, loop: 1, attempt: 1, boss: false, result: 'cleared', duration: 120 }, { wave: 2, attempt: 1, boss: false, result: 'wiped', duration: 60 }],
    players: [
      { name: 'Alpha', steamId: '1', totals: { kills: 100, deaths: 1, damageDealt: 5000, damageTaken: 200, healsGiven: 0, largeKills: 3, shotsFired: 200, shotsHit: 100, headshots: 50 },
        contribution: { perk: 'KFPerk_Commando', clear: 1.2, large: 0.8, support: 1, survival: 0.9, total: 1.05 }, badges: ['ztmaster'],
        series: [{ teamWave: 0, wave: 1, loop: 1, attempt: 1, step: 10, damage: [10, 20], health: [100, 90] }],
        hitPositions: [[0, 0, 0], [100, 100, 0], [100, 110, 0]], deathPositions: [[50, 50, 0]],
        damageTaken: [{ source: 'Clot', kind: 'Melee', hits: 2, health: 20, armor: 5 }, { source: 'Clot', kind: 'Grab', hits: 1, health: 10, armor: 0 }, { source: 'Husk', kind: 'Fire', hits: 1, health: 40, armor: 0 }] },
      { name: 'Bravo', steamId: '2', totals: { kills: 50, deaths: 0, damageDealt: 2500, damageTaken: 50, healsGiven: 400, largeKills: 0, shotsFired: 0, shotsHit: 0, headshots: 0 },
        contribWaves: [{ wave: 1, perk: 'KFPerk_FieldMedic' }] }
    ]
  }, over || {});
}

console.log('stats/model');

it('reads the timestamp the server writes', () => {
  const d = M.parseTime('2026/12/16 - 00:50:35');
  assert.deepStrictEqual([d.getFullYear(), d.getMonth(), d.getDate(), d.getHours(), d.getMinutes(), d.getSeconds()], [2026, 11, 16, 0, 50, 35]);
  assert.strictEqual(M.parseTime('nonsense'), null);
});

it('reads MM and WSF from the settings code', () => {
  assert.deepStrictEqual(M.parseSettings('cde1/sc=asp_v3/mm=48/wsf=6'), { sc: 'asp_v3', mm: '48', wsf: '6' });
  const m = M.normalize(match());
  assert.strictEqual(m.maxMonsters, 40);
  assert.strictEqual(m.wsf, 12);
  assert.strictEqual(m.totalWaves, 4);
});

it('normalizes players, and finds the perk in contribution or contribWaves', () => {
  const m = M.normalize(match());
  assert.strictEqual(m.players[0].perk, 'KFPerk_Commando');
  assert.strictEqual(m.players[1].perk, 'KFPerk_FieldMedic');
  assert.strictEqual(m.players[0].accuracy, 0.5);
  assert.strictEqual(m.players[0].headshotRate, 0.5);
  assert.strictEqual(m.players[1].accuracy, null, 'no shots means no accuracy, not 0%');
  assert.strictEqual(m.players[1].total, null);
  assert.strictEqual(m.duration, 180);
  assert.ok(m.hasSeries && m.hasPositions);
});

it('counts loops from 0 (the server writes them from 1)', () => {
  const m = M.normalize(match({ teamWaves: [{ wave: 1, loop: 2, attempt: 1, duration: 10 }] }));
  assert.strictEqual(m.teamWaves[0].loop, 1);
  assert.strictEqual(M.normalize(match()).players[0].series[0].loop, 0);
});

it('accepts an older file without timelines, positions or loops', () => {
  const raw = match();
  raw.players.forEach(p => { delete p.series; delete p.hitPositions; delete p.deathPositions; delete p.contribution; });
  const m = M.normalize(raw);
  assert.ok(!m.hasSeries && !m.hasPositions);
  assert.strictEqual(m.teamWaves[0].loop, 0);
  assert.deepStrictEqual(M.seriesWaves(m), []);
});

it('rejects something that is not a match file', () => {
  assert.throws(() => M.normalize({ hello: 1 }));
  assert.throws(() => M.normalize(null));
});

it('counts the same match once and sorts newest first', () => {
  const list = [];
  assert.strictEqual(M.addMatches(list, [M.normalize(match())]), 1);
  assert.strictEqual(M.addMatches(list, [M.normalize(match())]), 0);
  M.addMatches(list, [M.normalize(match({ time: '2026/12/17 - 10:00:00' }))]);
  assert.strictEqual(list.length, 2);
  assert.strictEqual(list[0].timeText, '2026/12/17 - 10:00:00');
});

it('adds up each player across matches by Steam ID', () => {
  const list = [];
  M.addMatches(list, [M.normalize(match()), M.normalize(match({ time: '2026/12/17 - 10:00:00', victory: true }))]);
  const a = M.aggregatePlayers(list).find(x => x.steamId === '1');
  assert.strictEqual(a.matches, 2);
  assert.strictEqual(a.wins, 1);
  assert.strictEqual(a.kills, 200);
  assert.strictEqual(a.mainPerk, 'KFPerk_Commando');
  assert.strictEqual(a.badgeCounts.ztmaster, 2);
  assert.ok(Math.abs(a.avgTotal - 1.05) < 1e-9);
  assert.ok(Math.abs(a.avgAxes.clear - 1.2) < 1e-9);
});

it('gives the timeline of one wave attempt per player', () => {
  const m = M.normalize(match());
  assert.deepStrictEqual(M.seriesWaves(m), [{ teamWave: 0, wave: 1, loop: 0, attempt: 1 }]);
  const s = M.seriesFor(m, 0);
  assert.strictEqual(s.length, 1);
  assert.deepStrictEqual(s[0].damage, [10, 20]);
});

it('bins positions into square cells', () => {
  const m = M.normalize(match());
  const pos = M.positions(m, '');
  assert.strictEqual(pos.hits.length, 3);
  assert.strictEqual(pos.deaths.length, 1);
  assert.strictEqual(M.positions(m, '2').hits.length, 0);
  const b = M.binPositions(pos.hits, 10);
  assert.strictEqual(b.cell, 20, 'span is at least 200 units, split in 10');
  assert.strictEqual(b.cells.reduce((s, c) => s + c.n, 0), 3);
  assert.strictEqual(b.max, 2, '(100,100) and (100,110) share a cell');
  assert.strictEqual(M.binPositions([], 10), null);
});

it('groups damage taken by source, biggest first', () => {
  const m = M.normalize(match());
  const r = M.takenBySource(m.players[0]);
  assert.deepStrictEqual(r.map(x => x.source), ['Husk', 'Clot']);
  assert.strictEqual(r[1].hits, 3);
  assert.strictEqual(r[1].health, 30);
});

it('shortens weapon and map names', () => {
  assert.strictEqual(M.weaponName('KFWeapDef_HRG_Vampire'), 'HRG Vampire');
  assert.strictEqual(M.mapName('KF-BurningParis'), 'BurningParis');
});

it('the sample data reads cleanly', () => {
  const S = require('./sample.js');
  const raws = S.generate(100);
  assert.deepStrictEqual(S.generate(100), raws, 'the same matches every time');
  const ms = raws.map(raw => M.normalize(raw));
  assert.strictEqual(ms.length, 100);
  assert.strictEqual(new Set(ms.map(m => m.id)).size, 100, 'every match has its own id');
  const players = M.aggregatePlayers(ms);
  assert.ok(players.length >= 12, 'enough players for the player pages');
  assert.ok(ms.some(m => m.victory) && ms.some(m => !m.victory));
  assert.ok(ms.some(m => m.teamWaves.some(w => w.attempt === 2)), 'some runs retried a wave');
  assert.ok(ms.every(m => m.hasSeries && m.hasPositions));
  assert.ok(ms.every(m => /sample/.test(m.mod)), 'sample matches say so in mod');
});

it('every language has every text key', () => {
  const root = {};
  const fn = new Function('self', require('fs').readFileSync(require('path').join(__dirname, 'i18n.js'), 'utf8'));
  fn(root);
  const T = root.CDStatsI18n.T;
  const keys = Object.keys(T.en);
  Object.keys(T).forEach(l => {
    const missing = keys.filter(k => !(k in T[l]));
    assert.deepStrictEqual(missing, [], l + ' is missing keys');
  });
  assert.deepStrictEqual(root.CDStatsI18n.LANGS.map(x => x[0]).sort(), Object.keys(T).sort());
});

if (failed) { console.log(failed + ' failed'); process.exit(1); }
console.log('all passed');
