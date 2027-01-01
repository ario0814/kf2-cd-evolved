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

it('reads the map shape for the heatmap background', () => {
  const m = M.normalize(match({ mapShape: { cell: 250, points: [[125, 125], [375, 125], 'x', [1]], traders: [[300, 200]] } }));
  assert.ok(m.shape);
  assert.strictEqual(m.shape.cell, 250);
  assert.deepStrictEqual(m.shape.points, [[125, 125], [375, 125]], 'malformed points are dropped');
  assert.deepStrictEqual(m.shape.traders, [[300, 200]]);
  assert.strictEqual(M.normalize(match()).shape, null, 'an older file has no shape');
  assert.strictEqual(M.normalize(match({ mapShape: { cell: 250, points: [], traders: [] } })).shape, null);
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
  assert.ok(ms.every(m => m.hasSeries && m.hasPositions && m.shape && m.shape.traders.length === 2));
  assert.ok(ms.every(m => /sample/.test(m.mod)), 'sample matches say so in mod');
});

it('reads the boards the server sends and ranks them', () => {
  const B = M.normalizeBoards({ week: 2920, weekFrom: '2025-12-15', weekTo: '2025-12-21', weekly: { cycle: 'asp_v3', mm: 40, wsf: 12, len: 2 },
    runs: [
      { when: '2026/12/16 - 21:03:00', map: 'KF-NUKED', cycle: 'asp_v3', mm: 40, wsf: 12, diff: 3, len: 2, cs: 8, players: 6, retries: 0, deaths: 1, waveTime: 1500, score: 640.5, tier: 'A', weekly: 2920, team: 'A, B' },
      { when: '2026/12/15 - 20:00:00', map: 'KF-NUKED', cycle: 'asp_v3', mm: 40, wsf: 12, diff: 3, len: 2, cs: 8, players: 6, retries: 0, deaths: 3, waveTime: 1400, score: 700, tier: 'A', weekly: 2920, team: 'C' },
      { when: '2026/12/14 - 20:00:00', map: 'KF-PRISON', cycle: 'rd_sam', mm: 32, wsf: 12, diff: 2, len: 2, cs: 6, players: 4, retries: 1, deaths: 0, waveTime: 900, score: 900, tier: 'S', weekly: 0, team: 'D' },
      { when: 'old', map: 'KF-PRISON', cycle: 'rd_sam', mm: 32, wsf: 12, diff: -1, len: 2, cs: 0, players: 2, retries: -1, deaths: -1, waveTime: -1, score: -1, tier: '', weekly: 0, team: '' }
    ],
    cycles: [{ cycle: 'asp_v3', len: 2, matches: 4, wins: 2, deaths: 10, playerMatches: 20, ratingSum: 8, ratingCount: 2 }],
    wipes: [{ cycle: 'asp_v3', len: 2, wave: 7, wipes: 2 }, { cycle: 'asp_v3', len: 2, wave: 9, wipes: 2 }, { cycle: 'rd_sam', len: 2, wave: 3, wipes: 1 }] });
  assert.strictEqual(B.runs[0].when.getDate(), 16);
  assert.strictEqual(B.runs[3].waveTime, null, 'unknown time');
  assert.strictEqual(B.runs[3].score, null, 'unknown score');
  const hard = M.hardest(B.runs);
  assert.deepStrictEqual(hard.map(r => r.score), [700, 640.5], 'a retried run and one without score are left out');
  const g = M.fastestGroups(B.runs);
  assert.strictEqual(g.length, 1);
  assert.deepStrictEqual(g[0].runs.map(r => r.waveTime), [1400, 1500]);
  const wk = M.weeklyRuns(B.runs);
  assert.strictEqual(wk[0].week, 2920);
  assert.strictEqual(wk[0].runs[0].team, 'C');
  assert.deepStrictEqual(M.weekDates(2920), { from: '2025-12-15', to: '2025-12-21' }, 'the same week dates as the server');
  const asp = B.cycles.find(c => c.cycle === 'asp_v3');
  assert.strictEqual(asp.winRate, 0.5);
  assert.strictEqual(asp.rating, 4);
  assert.deepStrictEqual(asp.weakWave, { wave: 9, wipes: 2 }, 'the later wave on a tie, as the server picks');
  assert.ok(B.cycles.find(c => c.cycle === 'rd_sam'), 'a cycle with only wipes still has a row');
  assert.throws(() => M.normalizeBoards({}));
});

it('ranks rule 2 runs with the server verdict and all the settings (#60)', () => {
  const run = (o) => Object.assign({ when: '2026/12/24 - 20:00:00', map: 'KF-NUKED', cycle: 'asp_v3', mm: 40, wsf: 12, diff: 3, len: 2, cs: 8,
    players: 6, retries: 0, deaths: 0, waveTime: 1500, score: 600, tier: 'A', weekly: 0, team: 'A', ranked: true, rule: 2, off: '', key: '?#' }, o);
  const B = M.normalizeBoards({ runs: [
    run({ waveTime: 1500 }),
    run({ waveTime: 1300, ranked: false, off: 'cheat' }),
    run({ waveTime: 1400, key: '?SpawnPoll=0.5?#' }),
    run({ waveTime: 1450, ranked: undefined, rule: undefined, key: undefined, off: undefined }),
    run({ waveTime: 1350, cs: 6 })
  ], cycles: [], wipes: [] });
  assert.strictEqual(B.runs[1].ranked, false);
  assert.strictEqual(B.runs[3].ranked, null, 'an older record has no verdict');
  assert.ok(!M.hardest(B.runs).some(r => r.off === 'cheat'), 'a run with a cheat is off the official ranking');
  const g = M.fastestGroups(B.runs);
  assert.strictEqual(g.length, 4, 'other SpawnPoll, other CohortSize and the older rule are separate boards');
  assert.ok(g.every(x => x.runs.length === 1));
});

it('keeps each Labs board apart from Classic (#61)', () => {
  const run = (o) => Object.assign({ when: '2026/12/24 - 20:00:00', map: 'KF-NUKED', cycle: 'asp_v3', mm: 40, wsf: 12, diff: 3, len: 2, cs: 8,
    players: 6, retries: 0, deaths: 0, waveTime: 1500, score: 600, tier: 'A', weekly: 0, team: 'A', ranked: true, rule: 2, off: '', key: '?#' }, o);
  const B = M.normalizeBoards({ runs: [
    run({}), run({ board: 'labs/roguelite/1', key: '?##labs/roguelite/1', score: 900 }), run({ board: 'labs/roguelite/2', key: '?##labs/roguelite/2' }),
    run({ board: 'training/free/1', ranked: false, off: 'training' })
  ], cycles: [], wipes: [] });
  assert.strictEqual(B.runs[1].board, 'labs/roguelite/1');
  assert.strictEqual(B.runs[0].board, '', 'a Classic run, also from an older server');
  assert.deepStrictEqual(M.hardest(B.runs).map(r => r.score), [600], 'the Classic hardest list has no Labs run');
  assert.deepStrictEqual(M.hardest(B.runs, 'labs/roguelite/1').map(r => r.score), [900]);
  const g = M.fastestGroups(B.runs);
  assert.strictEqual(g.length, 3, 'Classic, Roguelite v1 and Roguelite v2 are separate; Training is not ranked');
  assert.strictEqual(M.boardLabel('labs/hardcore_x/1'), 'Labs · Extreme Hardcore v1');
  assert.strictEqual(M.boardLabel(''), '');
  const S = require('./sample.js');
  const raw = S.generate(3).find(r => r.victory) || S.generate(20).find(r => r.victory);
  const lab = M.normalize(Object.assign({}, raw, { family: 'labs', templateId: 'roguelite', rulesetVersion: 1,
    ranking: { rule: 2, eligible: true, reasons: [], board: 'labs/roguelite/1' } }));
  assert.strictEqual(lab.family, 'labs');
  assert.strictEqual(M.normalize(raw).family, 'classic', 'a file without the keys is Classic');
  assert.strictEqual(M.boardsFromMatches([lab]).runs[0].board, 'labs/roguelite/1', 'the board comes from the match file');
});

it('ghost: only the same conditions are a fair comparison, and the sums stop where one did not clear', () => {
  const S = require('./sample.js');
  const raw = S.generate(20).find(r => r.victory);
  const a = M.normalize(raw), b = M.normalize(S.rematch(raw));
  const other = M.normalize(Object.assign(S.rematch(raw), { time: '2026/01/01 - 00:00:00', difficulty: raw.difficulty + 1 }));
  const labs = M.normalize(Object.assign(S.rematch(raw), { time: '2026/01/02 - 00:00:00', family: 'labs', templateId: 'chaos', rulesetVersion: 1 }));
  const G = M.ghostsFor([a, b, other, labs], a);
  assert.deepStrictEqual(G.same.map(x => x.id), [b.id]);
  assert.strictEqual(G.near.length, 2, 'another difficulty and another family are only a reference');
  const rows = M.ghostRows(a, b);
  const sum = rows.reduce((s, r) => s + r.diff, 0);
  assert.ok(Math.abs(rows[rows.length - 1].total - sum) < 1e-6);
  const lost = M.normalize(Object.assign(S.rematch(raw), { teamWaves: S.rematch(raw).teamWaves.map((w, i) => (i === 1 ? Object.assign({}, w, { result: 'wiped' }) : w)).slice(0, 2) }));
  const r2 = M.ghostRows(a, lost);
  assert.ok(r2[0].total !== null && r2.slice(1).every(r => r.total === null && r.diff === null));
});

it('map mastery: ranked Classic clears only, the hardest Tier is the rank', () => {
  const run = (map, tier, x) => Object.assign({ map, tier, players: 1, retries: 0, ranked: true, board: '' }, x);
  const runs = [run('KF-A', 'B'), run('KF-A', 'D', { players: 4 }), run('kf-a', 'S', { ranked: false }), run('KF-A', 'S', { board: 'labs/chaos/1' }), run('KF-B', ''), run('KF-C', 'S')];
  const R = M.mastery(runs, [{ map: 'KF-D', family: 'classic', players: [1] }, { map: 'KF-E', family: 'training', players: [1] }], 'all');
  const by = k => R.rows.find(r => r.map === k);
  assert.strictEqual(by('KF-A').rank, 'B');
  assert.strictEqual(by('KF-A').next, 'A');
  assert.strictEqual(by('KF-B').rank, '');
  assert.strictEqual(by('KF-B').unknown, 1);
  assert.strictEqual(by('KF-C').next, '');
  assert.strictEqual(by('KF-E'), undefined, 'Training never counts');
  assert.deepStrictEqual(R.next.map(r => r.map), ['KF-D', 'KF-A'], 'not judged and finished maps are no candidates');
  assert.strictEqual(M.mastery(runs, [], 'team').rows.find(r => r.map === 'KF-A').rank, 'D');
});

it('the challenge score in a match file gives the run its Tier', () => {
  const S = require('./sample.js');
  const raw = Object.assign({}, S.generate(20).find(r => r.victory), { challenge: { score: 61.1, tier: 'A' } });
  assert.strictEqual(M.boardsFromMatches([M.normalize(raw)]).runs[0].tier, 'A');
});

it('makes boards from match files and from the sample', () => {
  const S = require('./sample.js');
  const raws = S.generate(100);
  const ms = raws.map(raw => M.normalize(raw));
  const F = M.boardsFromMatches(ms);
  assert.strictEqual(F.runs.length, ms.filter(m => m.victory).length);
  assert.ok(F.runs.every(r => r.score === null));
  assert.ok(F.cycles.length > 0 && F.cycles.some(c => c.weakWave));
  const B = M.normalizeBoards(S.boards(raws));
  assert.strictEqual(B.runs.length, F.runs.length);
  assert.ok(M.hardest(B.runs).length > 10);
  assert.ok(M.weeklyRuns(B.runs).some(w => w.week === B.week), 'the sample has runs this week');
  assert.ok(B.cycles.some(c => c.rating !== null));
});

it('dynamic difficulty (#39) is kept, and only from files that have it', () => {
  const dyn = { mode: 'adaptive', source: 'generated', seed: 7, start: 'normal', cleared: 1, peakLoad: 1.1,
    waves: [{ wave: 1, loop: 1, attempt: 1, result: 'cleared', score: 80, axes: { zeds: 70, survival: 100, large: null }, loadBefore: 1, loadAfter: 1.1, step: 10, reason: 'up', mm: 24, cs: 4, wsf: 8, sp: 0.6, squads: '4CY' }] };
  assert.strictEqual(M.normalize(match({ dynamicDifficulty: dyn })).dynamic.mode, 'adaptive');
  assert.strictEqual(M.normalize(match({})).dynamic, null);
  assert.strictEqual(M.normalize(match({ dynamicDifficulty: { mode: 'x' } })).dynamic, null);
});

it('some sample matches have dynamic difficulty, with a load that stays in its limits', () => {
  const S = require('./sample.js');
  const ms = S.generate(60).map((r, i) => M.normalize(r, 's' + i));
  const dyn = ms.filter(m => m.dynamic);
  assert.ok(dyn.length >= 5 && dyn.length < ms.length);
  assert.ok(dyn.some(m => m.dynamic.mode === 'progressive') && dyn.some(m => m.dynamic.mode === 'adaptive'));
  dyn.forEach(m => m.dynamic.waves.forEach(w => assert.ok(w.loadAfter >= 0.8 && w.loadAfter <= 3, 'load ' + w.loadAfter)));
});

/* The 2D replay (#38): a file in the server's format (CD_Replay.Write) */
it('reads a replay file and moves things between its frames', () => {
  const root = {};
  new Function('self', require('fs').readFileSync(require('path').join(__dirname, 'replay.js'), 'utf8'))(root);
  const R = root.CDStatsReplay;
  const raw = {
    kind: 'cdevolved-replay', version: 1, time: '2026/12/19 - 00:33:08', map: 'KF-BIOTICSLAB', cycle: 'rd_sam', scale: 50, step: 1,
    types: [{ name: 'Clot', size: 'trash' }, { name: 'Scrake', size: 'large' }],
    players: [{ name: 'Ario', steamId: '1' }],
    waves: [{ teamWave: 0, result: 'wiped',
      events: [[3.5, 'zt'], [5, 'zte'], [6.2, 'large', 1, 2], [31.2, 'death', 0, 'Siren']],
      frames: [[0, [0, 0, 0, 350, 100, 50], [1, 0, 20, 0], [2, 1, 40, 0, 100, 0]],
               [1, [0, 10, 0, 10, 90, 50], [1, 0, 10, 0], [2, 1, 30, 0, 60, 1]]] }]
  };
  assert.ok(R.isReplay(raw) && !R.isReplay({ version: 2 }));
  const rp = R.parse(JSON.parse(JSON.stringify(raw)));
  assert.strictEqual(rp.key, R.keyOf('2026/12/19 - 00:33:08', 'kf-bioticslab'));
  const w = rp.waves[0];
  assert.strictEqual(w.end, 31.2, 'the wave runs to its last event');
  const f = R.frameAt(w, 0.5);
  assert.strictEqual(f.P[0].x, 250);         // halfway from 0 to 10 units of 50
  assert.strictEqual(f.P[0].yaw, 0);         // 350 -> 10 turns the short way
  assert.strictEqual(f.Z[0].x, 750);
  assert.ok(f.L[0].rage === false && f.L[0].hpPct === 100);
  assert.deepStrictEqual(R.zedTimes(w), [[3.5, 5]]);
  assert.deepStrictEqual(R.deathPlaces(w).map(d => [d.i, d.x]), [[0, 500]]);
  assert.strictEqual(R.initials('Quarter Pound'), 'QP');
  assert.strictEqual(R.initials('Fleshpound'), 'FP');
});

it('sample matches come with a replay of every wave', () => {
  const S = require('./sample.js');
  const root = {};
  new Function('self', require('fs').readFileSync(require('path').join(__dirname, 'replay.js'), 'utf8'))(root);
  const raw = S.generate(10)[3];
  const rp = root.CDStatsReplay.parse(S.replay(raw));
  assert.strictEqual(rp.waves.length, raw.teamWaves.length);
  assert.ok(rp.waves.every(w => w.frames.length > 10 && w.frames.every(f => f.P.length <= raw.players.length)));
  assert.deepStrictEqual(S.replay(raw), S.replay(raw), 'the same every time');
});

/* Personal Coach (#69) */
const K = require('./coach.js');
/* n matches of one player, newest first; f(i) gives what is different in match i */
function career(n, f) {
  return Array.from({ length: n }, (_, i) => {
    const o = f(i) || {};
    const raw = match(Object.assign({ gameLength: 0, victory: true, time: '2026/12/' + String(28 - i).padStart(2, '0') + ' - 10:00:00' }, o.match));
    raw.teamWaves = o.teamWaves || [{ wave: 1, result: 'cleared', largeKills: 4, duration: 60 }];
    const p = Object.assign({}, raw.players[0], { damageTaken: [], waves: [] }, o.player);
    p.contribution = Object.assign({ perk: 'KFPerk_Commando', clear: 1, large: 1, support: 1, survival: 1, total: 1 }, o.contribution);
    p.totals = Object.assign({}, raw.players[0].totals, o.totals);
    raw.players = [p];
    const m = M.normalize(raw, 'c' + i);
    return { match: m, p: m.players[0] };
  });
}
const keys = r => r.items.map(x => x.key);

it('coach: a steady player gets no advice, and few matches are not judged', () => {
  const r = K.coach(career(12, () => ({})));
  assert.deepStrictEqual([r.perk, r.set.length, keys(r)], ['KFPerk_Commando', 12, []]);
  const few = K.coach(career(3, () => ({ contribution: { large: 0.2, survival: 0.2 } })));
  assert.deepStrictEqual(keys(few), []);
  assert.deepStrictEqual(few.missing.find(x => x.key === 'Large'), { key: 'Large', have: 3, need: 5 });
  assert.strictEqual(K.coach([]).set.length, 0);
});

it('coach: large zeds count only in matches that had some', () => {
  assert.deepStrictEqual(keys(K.coach(career(6, () => ({ contribution: { large: 0.5 } })))), ['Large']);
  const none = K.coach(career(6, () => ({ contribution: { large: 0.1 }, teamWaves: [{ wave: 1, largeKills: 0, duration: 9 }] })));
  assert.deepStrictEqual(keys(none), []);
  assert.strictEqual(none.missing.find(x => x.key === 'Large').have, 0);
});

it('coach: the zed that hurts the most becomes the practice', () => {
  const taken = [{ source: 'Husk', kind: 'Fire', hits: 3, health: 80, armor: 10 }, { source: 'Crawler', kind: 'Melee', hits: 5, health: 20, armor: 0 }];
  const r = K.coach(career(6, () => ({ player: { damageTaken: taken } })));
  assert.deepStrictEqual(r.items.map(x => [x.key, x.practice]), [['Source', 'hu 3 15']]);
  // the same zed under Staying alive, not twice
  const low = K.coach(career(6, () => ({ player: { damageTaken: taken }, contribution: { survival: 0.4 } })));
  assert.deepStrictEqual(low.items.map(x => [x.key, x.practice]), [['Survival', 'hu 3 15']]);
  assert.deepStrictEqual(['MiniFleshpound', 'Quarter Pound', 'Alpha Clot', 'Falling'].map(K.codeOf), ['qp', 'qp', 'al', '']);
});

it('coach: accuracy is compared with the own older matches of the same difficulty', () => {
  const r = K.coach(career(12, i => ({ totals: { shotsFired: 100, shotsHit: i < 5 ? 40 : 60, headshots: i < 5 ? 20 : 30 } })));
  assert.deepStrictEqual(keys(r), ['Accuracy']);
  assert.deepStrictEqual([r.items[0].vars.now, r.items[0].vars.before, r.items[0].vars.m], [0.4, 0.6, 7]);
  // the older ones on another difficulty: nothing to compare with
  const other = K.coach(career(12, i => ({ match: { difficulty: i < 5 ? 3 : 1 }, totals: { shotsFired: 100, shotsHit: i < 5 ? 40 : 60 } })));
  assert.deepStrictEqual(keys(other), []);
  assert.ok(other.missing.some(x => x.key === 'Accuracy'));
  // no aim advice for perks that do not aim that way
  const fire = K.coach(career(12, i => ({ contribution: { perk: 'KFPerk_Firebug' }, totals: { shotsFired: 100, shotsHit: i < 5 ? 40 : 60 } })));
  assert.ok(!keys(fire).includes('Accuracy') && !fire.missing.some(x => x.key === 'Accuracy'));
});

it('coach: damage per round and the wave with the most deaths', () => {
  const gun = d => [{ weapon: 'KFWeapDef_SCAR', damage: d, ammoUsed: 100 }];
  const r = K.coach(career(12, i => ({ player: { weapons: gun(i < 5 ? 3000 : 6000) } })));
  assert.deepStrictEqual(r.items.map(x => [x.key, x.vars.weapon, x.vars.now, x.vars.before]), [['Ammo', 'KFWeapDef_SCAR', 30, 60]]);
  const w = K.coach(career(6, i => ({ player: { waves: [{ wave: i < 4 ? 3 : 2, deaths: 1 }, { wave: 5, deaths: 0 }] } })));
  assert.deepStrictEqual(w.items.map(x => [x.key, x.practice, x.vars.deaths, x.vars.all]), [['Wave', 'wave 3', 4, 6]]);
});

it('coach: at most three, the largest gap first; practice, Labs and Training are left out', () => {
  const bad = () => ({ contribution: { large: 0.3, survival: 0.6 }, player: { waves: [{ wave: 2, deaths: 1 }], weapons: [{ weapon: 'x', damage: 10, ammoUsed: 1 }] } });
  const r = K.coach(career(8, bad));
  assert.strictEqual(r.items.length, 3);
  assert.strictEqual(r.items[0].key, 'Large');
  for (let i = 1; i < 3; i++) assert.ok(r.items[i - 1].score >= r.items[i].score);
  const off = [{ family: 'training' }, { family: 'labs' }, { ranking: { reasons: ['practice'] } }, { ranking: { reasons: ['cheat'] } }];
  assert.strictEqual(K.coach(career(4, i => ({ match: Object.assign({ version: 3 }, off[i]) }))).set.length, 0);
  // an old victory without a boss, marked as a cheat by mistake, is a match like any other
  assert.strictEqual(K.coach(career(1, () => ({ match: { version: 2, ranking: { reasons: ['cheat'] } } }))).set.length, 1);
  assert.strictEqual(K.coach(career(1, () => ({ match: { ranking: { reasons: ['mode', 'setting'] } } }))).set.length, 1);
});

it('coach: every rule has its texts, and the sample has advice and wipes to play again', () => {
  const root = {};
  new Function('self', require('fs').readFileSync(require('path').join(__dirname, 'i18n.js'), 'utf8'))(root);
  const T = root.CDStatsI18n.T.en;
  ['Large', 'Survival', 'Source', 'Accuracy', 'Headshots', 'Ammo', 'Wave'].forEach(k => ['', 'Why', 'Next'].forEach(x => assert.ok(T['co' + k + x], 'co' + k + x)));
  const S = require('./sample.js');
  const people = M.aggregatePlayers(S.generate(60).map((r, i) => M.normalize(r, 's' + i)));
  const all = people.map(a => K.coach(a.entries));
  assert.ok(all.some(r => r.items.length > 0));
  // every value a text names is there
  all.forEach(r => r.items.forEach(it => ['Why', 'Next'].forEach(x => (T['co' + it.key + x].match(/\{(\w+)\}/g) || []).forEach(v => assert.ok(v.slice(1, -1) in it.vars, it.key + ' ' + v)))));
  const sc = people.reduce((a, x) => a.concat(K.scenes(x.entries, 3)), []);
  assert.ok(sc.length > 0 && sc.every(x => /^\d{4}-\d{4}-w\d+$/.test(x.scene.id)), sc.length && sc[0].scene.id);
});

it('a line of the match list becomes a match without details, and the details take its place', () => {
  const line = '1|2026/12/29 - 21:14:05|KF-HostileGrounds|rd_sam|W|5|5|0|3|40|9|812|2|3|labs/chaos/1|cond,retry|71.3|A||'
    + '76561190000000001,Gunslinger,310,1,150000,420,900,22,1000,400,300,A%u3042, B%25|76561190000000002,,0,0,0,0,0,0,0,0,0,Left';
  const m = M.fromSummary(line);
  assert.ok(m.lite);
  assert.deepStrictEqual([m.map, m.cycle, m.victory, m.gameLength, m.difficulty, m.waveReached, m.duration], ['KF-HostileGrounds', 'rd_sam', true, 0, 3, 5, 812]);
  assert.deepStrictEqual(m.players.map(p => p.name), ['Aあ, B%', 'Left']);
  assert.deepStrictEqual([m.players[0].kills, m.players[0].deaths, m.players[0].largeKills, m.players[0].accuracy, m.players[0].headshotRate], [310, 1, 22, 0.4, 0.75]);
  assert.strictEqual(m.players[0].perk, 'KFPerk_Gunslinger');
  // "cond" is no reason any more
  assert.deepStrictEqual([m.ranking.eligible, m.ranking.reasons, m.ranking.board, m.challenge.score, m.hpf], [false, ['retry'], 'labs/chaos/1', 71.3, null]);
  const only = M.fromSummary(line.replace('cond,retry|71.3|A||', 'cond|71.3|A|3|'));
  assert.deepStrictEqual([only.ranking.eligible, only.ranking.reasons, only.hpf, only.players.length], [true, [], 3, 2]);
  assert.strictEqual(M.fileOf(m), 'CDEvolved_Match-20261229-211405.json');
  assert.throws(() => M.fromSummary('nonsense'));

  // the same match with its details: one match, and the details win, whichever came first
  const full = M.normalize({ time: '2026/12/29 - 21:14:05', map: 'KF-HostileGrounds', cycle: 'rd_sam', victory: true, players: [], teamWaves: [] });
  assert.strictEqual(full.id, m.id);
  const a = [m]; assert.strictEqual(M.addMatches(a, [full]), 0); assert.ok(a.length === 1 && !a[0].lite);
  const b = [full]; M.addMatches(b, [m]); assert.ok(b.length === 1 && !b[0].lite);
  // no advice from totals alone
  assert.strictEqual(K.coach([{ match: m, player: m.players[0] }]).set.length, 0);
});

it('the team is who was in the server at the end; a player who left and came back is one player', () => {
  const t = (kills, shots) => ({ kills, deaths: 0, damageDealt: kills * 100, damageTaken: 0, healsGiven: 0, largeKills: 0, shotsFired: shots, shotsHit: shots / 2, headshots: 0 });
  const wave = (n, kills) => ({ wave: n, kills, damageDealt: kills * 100, damageTaken: 5, largeKills: 1, healsGiven: 0, deaths: 0 });
  // a file of before 0.12.1: only those still there have totals. B left and came back, C left for good.
  const old = M.normalize({ time: '2026/12/29 - 23:14:05', map: 'KF-X', cycle: 'c', victory: true, teamWaves: [], players: [
    { name: 'A', steamId: '1', totals: t(10, 100) },
    { name: 'B', steamId: '2', waves: [wave(1, 3)], weapons: [{ weapon: 'W', damage: 300, kills: 3 }] },
    { name: 'C', steamId: '3', waves: [wave(1, 4), wave(2, 2)] },
    { name: 'B2', steamId: '2', totals: t(7, 40), weapons: [{ weapon: 'W', damage: 700, kills: 7 }, { weapon: 'V', damage: 1, kills: 0 }] }
  ] });
  assert.deepStrictEqual([old.teamSize, old.teamSure, old.players.length], [2, true, 3]);
  assert.deepStrictEqual(old.players.map(p => [p.name, p.here, p.kills, p.stays]), [['A', true, 10, 1], ['B2', true, 10, 2], ['C', false, 6, 1]]);
  const b = old.players[1];
  assert.deepStrictEqual([b.damageDealt, b.shotsFired, b.accuracy, b.waves.length], [1000, 40, 0.5, 1]);
  assert.deepStrictEqual(b.weapons.map(w => [w.weapon, w.damage, w.kills]), [['W', 1000, 10], ['V', 1, 0]]);
  // since 0.12.1 a player who left keeps the totals and says so
  const now = M.normalize({ time: '2026/12/30 - 23:14:05', map: 'KF-X', cycle: 'c', victory: false, teamWaves: [], players: [
    { name: 'C', steamId: '3', left: true, totals: t(5, 10) }, { name: 'A', steamId: '1', totals: t(1, 2) }] });
  assert.deepStrictEqual([now.teamSize, now.players.map(p => p.name), now.players[1].kills], [1, ['A', 'C'], 5]);
  // a line of the match list: field 12 is the team at the end, who come first; "1+" when an old line cannot tell
  const line = n => '2|2026/12/29 - 21:14:05|KF-X|c|W|5|5|0|3|40|9|812|' + n + '|3||||||1,Gunslinger,3,0,0,0,0,0,0,0,0,A|2,,0,0,0,0,0,0,0,0,0,B';
  const sure = M.fromSummary(line('1')), unsure = M.fromSummary(line('1+'));
  assert.deepStrictEqual([sure.teamSize, sure.teamSure, sure.players.map(p => p.here)], [1, true, [true, false]]);
  assert.deepStrictEqual([unsure.teamSize, unsure.teamSure, unsure.players.map(p => p.here)], [1, false, [true, null]]);
});

it('settings from a table: the numbers of the last wave, for its players', () => {
  const raw = (code, waves) => ({ time: '2026/12/29 - 21:14:05', map: 'KF-X', cycle: 'c', victory: true, players: [], settingsCode: code,
    teamWaves: waves.map(w => ({ wave: w[0], players: w[1], result: 'cleared' })) });
  const at = (code, waves) => { const m = M.normalize(raw(code, waves)); return [m.maxMonsters, m.wsf]; };
  const T = 'cde1/mm=table;12,16,20,24,28,32/wsf=table;1,2,4,6,9,12';
  assert.deepStrictEqual(at(T, [[9, 6], [10, 5]]), [28, 9]);
  assert.deepStrictEqual(at(T, [[1, 9]]), [32, 12]);
  assert.deepStrictEqual(at('cde1/mm=table;10,20/30,40/wsf=6', [[1, 2]]), [20, 6]);
  assert.deepStrictEqual(at('cde1/mm=table;10,20/30,40/wsf=6', [[7, 1]]), [30, 6]);
  assert.deepStrictEqual(at('cde1/mm=ini', [[1, 1]]), ['ini', null]);
  const r = M.boardsFromMatches([M.normalize(raw(T + '/cs=table;2,3,4,5,6,6', [[10, 5]]))]).runs[0];
  assert.deepStrictEqual([r.mm, r.wsf, r.cs], [28, 9, 6]);
});

it('MM left to KF2 takes the number of the wave, and low health of large zeds is marked', () => {
  const at = code => M.normalize({ time: '2026/12/29 - 21:14:05', map: 'KF-X', cycle: 'c', victory: true, players: [], settingsCode: code,
    teamWaves: [{ wave: 10, players: 2, maxMonsters: 18, result: 'cleared' }] });
  assert.deepStrictEqual([at('cde1/mm=0').maxMonsters, at('cde1/mm=ini').maxMonsters, at('cde1/mm=24').maxMonsters], [18, 18, 24]);
  assert.deepStrictEqual([at('cde1/mm=24').hpf, at('cde1/fphpf=3/schpf=4').hpf, at('cde1/schpf=table;2,8').hpf, at('cde1/thpf=1').hpf], [null, 3, null, null]);
});

it('a cheat in an old victory without a boss is "unsure"; every other cheat stays one', () => {
  const why = x => M.normalize(Object.assign({ version: 2, time: '2026/12/29 - 21:14:05', map: 'KF-X', cycle: 'c', victory: true, players: [], teamWaves: [],
    settingsCode: 'cde1/mm=32', ranking: { rule: 2, eligible: false, reasons: ['cheat', 'setting'] } }, x)).ranking;
  assert.deepStrictEqual([why({}).reasons, why({}).eligible], [['unsure', 'setting'], false]);
  assert.deepStrictEqual(why({ victory: false }).reasons, ['cheat', 'setting']);
  assert.deepStrictEqual(why({ settingsCode: 'cde1/db=false/mm=32' }).reasons, ['cheat', 'setting']);
  assert.deepStrictEqual(why({ templateId: 'bossrush' }).reasons, ['cheat', 'setting']);
  assert.deepStrictEqual(why({ version: 3 }).reasons, ['cheat', 'setting']);
});

it('clears off the ranking are listed apart, newest first', () => {
  const run = (when, x) => Object.assign({ when, map: 'KF-X', cycle: 'c', mm: 8, wsf: 1, diff: 3, len: 0, players: 1, retries: 0, waveTime: 10, score: 5, ranked: true, rule: 2 }, x);
  const B = M.normalizeBoards({ runs: [run('2026/12/20 - 10:00:00', {}), run('2026/12/21 - 10:00:00', { ranked: false, off: 'retry' }), run('2026/12/22 - 10:00:00', { ranked: false, off: 'cheat' })] });
  assert.deepStrictEqual(M.offRanking(B.runs).map(r => r.off), ['cheat', 'retry']);
  assert.strictEqual(M.hardest(B.runs, '').length, 1);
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
