/* node tools/fleet/test.js: the fleet page's logic (fleet.js) without a browser */
'use strict';
const assert = require('assert');
const F = require('./fleet.js');
let n = 0;
function it(name, fn) { fn(); n++; console.log('  ok   ' + name); }

const status = x => Object.assign({ running: true, map: 'KF-A', state: 'PlayingWave', wave: 2, waveMax: 5, trader: false, players: [{ name: 'a' }], spectators: 0,
  mod: 'CD Evolved 0.9.0', settings: { SpawnCycle: 'x', MaxMonsters: '32' }, checks: [], perf: [{ tickRate: 30, players: 1 }] }, x);
const srv = (name, st, x) => Object.assign({ name, error: '', status: st, hist: [], age: 1 }, x);

it('states', () => {
  assert.strictEqual(F.stateOf(srv('a', status())), 'online');
  assert.strictEqual(F.stateOf(srv('a', status({ players: [] }))), 'empty');
  assert.strictEqual(F.stateOf(srv('a', { running: false })), 'loading');
  assert.strictEqual(F.stateOf(srv('a', null)), 'waiting');
  assert.strictEqual(F.stateOf(srv('a', status(), { error: 'offline' })), 'offline', 'old data does not hide an outage');
});
it('match text and time spans', () => {
  assert.strictEqual(F.matchOf(status()), 'Wave 2 / 4');
  assert.strictEqual(F.matchOf(status({ wave: 5 })), 'Boss wave');
  assert.strictEqual(F.matchOf(status({ trader: true })), 'Trader time (Wave 2 / 4)');
  assert.strictEqual(F.matchOf(status({ state: 'PendingMatch' })), 'Lobby');
  assert.deepStrictEqual([F.span(5), F.span(600), F.span(7260), F.span(259200)], ['5 s', '10 min', '2 h 1 min', '3 d']);
});
it('schedule text', () => {
  assert.strictEqual(F.scheduleOf({ on: false }), 'off');
  assert.strictEqual(F.scheduleOf({ on: true, now: { profile: 'hard', template: 'chaos' }, next: { day: 6, time: '23:00', profile: '', template: '' } }), 'hard + chaos · next: Sun 23:00 no rule');
});
it('alerts: outage, tick rate, settings, crashes, versions', () => {
  const a = F.alerts([srv('A', status({ perf: [{ tickRate: 12, players: 2 }, { tickRate: 14, players: 2 }, { tickRate: 5, players: 0 }], checks: [{ level: 'error' }, { level: 'warning' }] }), { watchdog: { lines: [], crashes: 2 } }),
    srv('B', status(), { error: 'token', age: 200 }), srv('C', status({ mod: 'CD Evolved 1.0.0' }))]);
  assert.deepStrictEqual(a, ['A: low tick rate (13)', 'A: 1 setting(s) cannot work', 'A: 2 crash report(s) in the last 7 days',
    'B: the token is missing or wrong (StatusToken) (last seen 3 min ago)', 'the servers run different versions: CD Evolved 0.9.0 / CD Evolved 1.0.0']);
  assert.deepStrictEqual(F.alerts([srv('A', status())]), []);
  assert.deepStrictEqual(F.alerts([srv('A', status({ players: [], perf: [{ tickRate: 5, players: 0 }] }))]), [], 'an empty server rests at 5 ticks');
});
it('setting differences: only servers that answer, only rows that differ', () => {
  const d = F.differences([srv('A', status()), srv('B', status({ settings: { SpawnCycle: 'x', MaxMonsters: '48', New: '1' } })), srv('C', status({ settings: { SpawnCycle: 'z' } }), { error: 'offline' })]);
  assert.deepStrictEqual(d, { servers: ['A', 'B'], rows: [{ key: 'MaxMonsters', values: ['32', '48'] }, { key: 'New', values: ['-', '1'] }] });
});
it('languages: every one has every text, and the browser language picks one', () => {
  const keys = Object.keys(F.TEXT.en), ph = s => (s.match(/\{\w+\}/g) || []).sort().join();
  Object.keys(F.TEXT).forEach(l => {
    assert.deepStrictEqual(Object.keys(F.TEXT[l]).sort(), keys.slice().sort(), l);
    keys.forEach(k => assert.strictEqual(ph(F.TEXT[l][k]), ph(F.TEXT.en[k]), l + ' ' + k));
    assert.strictEqual(F.TEXT[l].days.split(',').length, 7);
  });
  assert.deepStrictEqual(['ja-JP', 'zh-Hant-TW', 'zh-CN', 'pt-BR', 'ru'].map(F.pickLang), ['ja', 'zh-TW', 'zh-CN', 'pt-BR', 'ru']);
});
console.log('all passed (' + n + ')');
