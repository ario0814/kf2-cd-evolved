/* CD Evolved stats - data model.
   Reads the match JSON files the server writes (KFGame/Stats/CDEvolved_Match-*.json,
   CD_DetailStats.WriteJSON) and derives what the pages show. No DOM here, so the
   node tests can load it. */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.CDStatsModel = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const AXES = ['clear', 'large', 'support', 'survival'];
  const WAVES_BY_LENGTH = [4, 7, 10];

  /* "2026/12/16 - 00:50:35" (CD_DetailStats.TimeStamp) -> Date */
  function parseTime(s) {
    const m = /^(\d{4})\/(\d{1,2})\/(\d{1,2})\D+(\d{1,2}):(\d{2}):(\d{2})/.exec(s || '');
    if (!m) return null;
    return new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5], +m[6]);
  }

  /* "cde1/sc=rd_sam/mm=40/wsf=12" -> {sc: "rd_sam", mm: "40", wsf: "12"} */
  function parseSettings(code) {
    const out = {};
    let last = '';
    String(code || '').split('/').slice(1).forEach(part => {
      const i = part.indexOf('=');
      if (i > 0) { last = part.slice(0, i); out[last] = part.slice(i + 1); }
      else if (i < 0 && part && /^table;/i.test(out[last] || '')) out[last] += '/' + part; // the next row of a table
    });
    return out;
  }

  const num = v => (typeof v === 'number' && isFinite(v) ? v : 0);
  const ratio = (a, b) => (b > 0 ? a / b : null);

  function perkOf(p) {
    if (p.contribution && p.contribution.perk) return p.contribution.perk;
    const w = (p.contribWaves || []).find(x => x.perk);
    return w ? w.perk : '';
  }

  /* A setting as a number: "table;1,2,3/4,5,6" gives the wave's row and the players' column (the last ones
     repeat), as the server reads it. Other formulas stay text. */
  function settingValue(v, wave) {
    if (v === undefined || v === '') return null;
    if (/^table;/i.test(v)) {
      const rows = v.slice(6).split('/').filter(Boolean);
      const at = (a, n) => a[Math.min(Math.max(num(n) - 1, 0), a.length - 1)];
      if (rows.length) return num(Number(at(at(rows, wave && wave.wave).split(','), wave && wave.players)));
    }
    const n = Number(v);
    return isNaN(n) ? v : n;
  }

  /* MaxMonsters in a wave; 0 leaves it to KF2, whose number the wave has */
  function mmOf(settings, wave) {
    const v = settingValue(settings.mm, wave);
    return (v === 0 || typeof v === 'string') && wave && num(wave.maxMonsters) > 0 ? wave.maxMonsters : v;
  }

  /* "cond" was a reason while development versions had record conditions: such a match counts now */
  function withoutCond(r) {
    if (!r || !Array.isArray(r.reasons) || !r.reasons.includes('cond')) return r;
    const reasons = r.reasons.filter(x => x !== 'cond');
    return Object.assign({}, r, { reasons, eligible: !reasons.length });
  }

  /* The lowest HP fakes of the large zeds when below the usual 6 (they die sooner), null otherwise */
  function lowHPF(settings, wave) {
    const low = Math.min(...['schpf', 'fphpf', 'qphpf'].map(k => { const v = settingValue(settings[k], wave); return typeof v === 'number' ? v : 6; }));
    return low < 6 ? low : null;
  }

  /* Files before version 3 gave the reason "cheat" to every victory without a boss (DisableBoss, on by default):
     nobody can tell those from real cheats, so they say "unsure". They stay off the ranking. */
  function rankingOf(raw, settings) {
    const r = withoutCond(raw.ranking && typeof raw.ranking === 'object' ? raw.ranking : null);
    if (!r || !Array.isArray(r.reasons) || !r.reasons.includes('cheat')) return r;
    if (num(raw.version) >= 3 || !raw.victory || settings.db === 'false' || raw.templateId === 'bossrush') return r;
    return Object.assign({}, r, { reasons: r.reasons.map(x => (x === 'cheat' ? 'unsure' : x)) });
  }

  /* A player who left and came back has an entry for each stay in the file: one player here, the numbers
     added up. a is the earlier stay. The name, perk and contribution are those of the stay at the end. */
  function joinStays(a, b) {
    const main = a.here === true && b.here !== true ? a : b, other = main === a ? b : a;
    const o = Object.assign({}, main);
    ['kills', 'deaths', 'damageDealt', 'damageTaken', 'healsGiven', 'largeKills', 'shotsFired', 'shotsHit', 'headshots'].forEach(k => { o[k] = a[k] + b[k]; });
    o.accuracy = ratio(o.shotsHit, o.shotsFired);
    o.headshotRate = ratio(o.headshots, o.shotsHit);
    o.here = a.here === true || b.here === true ? true : (a.here === null || b.here === null ? null : false);
    o.stays = a.stays + b.stays;
    o.perk = main.perk || other.perk;
    // lists of things with a name: the same name once, its counts added (averages and rates stay the later stay's)
    const byName = (key, counts) => {
      const m = new Map();
      a[key].concat(b[key]).forEach(x => {
        const k = counts.key(x), have = m.get(k);
        if (!have) { m.set(k, Object.assign({}, x)); return; }
        counts.add.forEach(f => { if (typeof x[f] === 'number') have[f] = (Number(have[f]) || 0) + x[f]; });
      });
      return Array.from(m.values());
    };
    o.weapons = byName('weapons', { key: x => x.weapon, add: ['damage', 'headshots', 'kills', 'largeKills', 'heldSeconds', 'ammoUsed', 'hits'] });
    o.taken = byName('taken', { key: x => x.source + '|' + x.kind, add: ['hits', 'health', 'armor'] });
    o.largeZeds = byName('largeZeds', { key: x => x.zed, add: ['kills', 'killedUnraged', 'raged'] });
    ['waves', 'deathList', 'series', 'deathPositions', 'hitPositions', 'contribWaves'].forEach(k => { o[k] = a[k].concat(b[k]); });
    o.badges = a.badges.concat(b.badges.filter(x => !a.badges.includes(x)));
    if (a.dosh && b.dosh) {
      o.dosh = Object.assign({}, main.dosh, { periods: (a.dosh.periods || []).concat(b.dosh.periods || []) });
      Object.keys(o.dosh).forEach(k => { if (typeof a.dosh[k] === 'number' && typeof b.dosh[k] === 'number') o.dosh[k] = a.dosh[k] + b.dosh[k]; });
    } else o.dosh = a.dosh || b.dosh;
    return o;
  }

  /* One match file -> the shape the pages use. Older files (before the series and
     positions were recorded) simply have empty arrays. */
  function normalize(raw, id) {
    if (!raw || typeof raw !== 'object' || !Array.isArray(raw.players)) {
      throw new Error('not a CD Evolved match file');
    }
    const settings = parseSettings(raw.settingsCode);
    // the server counts loops from 1 (older files have none); the pages count from 0
    const loop0 = v => Math.max(0, (Number(v) || 1) - 1);
    const teamWaves = (raw.teamWaves || []).map((w, i) => Object.assign({}, w, { index: i, loop: loop0(w.loop) }));
    const time = parseTime(raw.time);
    const stays = raw.players.map(p => {
      const known = p.totals && typeof p.totals === 'object';
      // A player who had left has no totals in a file of before 0.12.1 (they are read from the player in the
      // server): what the waves closed while the player was there add up to
      const t = known ? p.totals : ['kills', 'deaths', 'damageDealt', 'damageTaken', 'healsGiven', 'largeKills'].reduce((o, k) => {
        o[k] = (p.waves || []).reduce((s, w) => s + num(w[k]), 0); return o;
      }, {});
      const c = p.contribution || null;
      return {
        // in the server when the match ended: true, false, or null when a line of the match list cannot tell
        here: p.here !== undefined ? p.here : !!known && !p.left,
        stays: 1,
        name: p.name || '?',
        steamId: String(p.steamId || p.name || ''),
        perk: perkOf(p),
        kills: num(t.kills),
        deaths: num(t.deaths),
        damageDealt: num(t.damageDealt),
        damageTaken: num(t.damageTaken),
        healsGiven: num(t.healsGiven),
        largeKills: num(t.largeKills),
        shotsFired: num(t.shotsFired),
        shotsHit: num(t.shotsHit),
        headshots: num(t.headshots),
        accuracy: ratio(num(t.shotsHit), num(t.shotsFired)),
        headshotRate: ratio(num(t.headshots), num(t.shotsHit)),
        weapons: p.weapons || [],
        taken: p.damageTaken || [],
        largeZeds: p.largeZeds || [],
        waves: p.waves || [],
        deathList: p.deaths || [],
        series: (p.series || []).map(x => Object.assign({}, x, { loop: loop0(x.loop) })),
        deathPositions: p.deathPositions || [],
        hitPositions: p.hitPositions || [],
        contribution: c,
        total: c && typeof c.total === 'number' ? c.total : null,
        badges: p.badges || [],
        contribWaves: p.contribWaves || [],
        dosh: p.dosh || null
      };
    });
    // one player for every Steam ID, those in the server at the end first
    const players = [];
    stays.forEach(p => {
      const i = p.steamId ? players.findIndex(q => q.steamId === p.steamId) : -1;
      if (i < 0) players.push(p); else players[i] = joinStays(players[i], p);
    });
    players.sort((a, b) => (b.here === true) - (a.here === true));
    const duration = teamWaves.reduce((s, w) => s + num(w.duration), 0);
    return {
      _raw: raw,
      id: id || [raw.time, raw.map, raw.cycle].join('|'),
      time, timeText: raw.time || '',
      replayFile: typeof raw.replay === 'string' ? raw.replay : '',
      mod: raw.mod || '',
      map: raw.map || '',
      cycle: raw.cycle || settings.sc || '',
      difficulty: num(raw.difficulty),
      gameLength: num(raw.gameLength),
      totalWaves: WAVES_BY_LENGTH[num(raw.gameLength)] || null,
      waveReached: num(raw.waveReached),
      victory: !!raw.victory,
      settingsCode: raw.settingsCode || '',
      settings,
      // as they were in the last wave
      maxMonsters: mmOf(settings, teamWaves[teamWaves.length - 1]),
      hpf: lowHPF(settings, teamWaves[teamWaves.length - 1]),
      wsf: settingValue(settings.wsf, teamWaves[teamWaves.length - 1]),
      teamWaves, players, duration,
      // the players in the server when the match ended; teamSure: false when there may have been more
      teamSize: players.filter(p => p.here === true).length,
      teamSure: !players.some(p => p.here === null),
      dynamic: raw.dynamicDifficulty && Array.isArray(raw.dynamicDifficulty.waves) ? raw.dynamicDifficulty : null,
      // the server's ranking verdict (#60) and the match's family and template (#61); older files have none (Classic)
      ranking: rankingOf(raw, settings),
      family: typeof raw.family === 'string' && raw.family ? raw.family : 'classic',
      templateId: typeof raw.templateId === 'string' ? raw.templateId : '',
      rulesetVersion: typeof raw.rulesetVersion === 'number' ? raw.rulesetVersion : null,
      mix: typeof raw.mix === 'string' ? raw.mix : '',
      // #75: the challenge score of the match's own settings; older files have none
      challenge: raw.challenge && typeof raw.challenge.score === 'number' ? { score: raw.challenge.score, tier: String(raw.challenge.tier || '') } : null,
      shape: shapeOf(raw.mapShape),
      hasSeries: players.some(p => p.series.length > 0),
      hasPositions: players.some(p => p.hitPositions.length > 0 || p.deathPositions.length > 0)
    };
  }

  /* The map's floor cells and traders for the heatmap background (#26), or null */
  function shapeOf(s) {
    if (!s || typeof s !== 'object') return null;
    const pts = a => (Array.isArray(a) ? a : []).filter(v => Array.isArray(v) && v.length >= 2 && isFinite(v[0]) && isFinite(v[1])).map(v => [Number(v[0]), Number(v[1])]);
    const points = pts(s.points), traders = pts(s.traders);
    if (!points.length) return null;
    return { cell: Number(s.cell) > 0 ? Number(s.cell) : 250, points, traders };
  }

  /* A line of the server's list of all matches (CD_MatchLog) -> the same shape as a match file, with
     lite: true. It has the players' totals but no waves, weapons or timelines. */
  function fromSummary(row) {
    const f = String(row || '').split('|').map(s => s.replace(/%u([0-9a-f]{4})/gi, (x, c) => String.fromCharCode(parseInt(c, 16)))
      .replace(/%22/g, '"').replace(/%5C/g, '\\').replace(/%25/g, '%'));
    if (f.length < 19 || !f[1]) throw new Error('not a match line');
    const board = f[14].split('/');
    // field 12: the players in the server at the end, who come first ("5+" in a line of before 0.12.1: at least 5)
    const size = parseInt(f[12], 10) || 0, sure = !/\+$/.test(f[12]);
    const players = f.slice(19).filter(Boolean).map((s, n) => {
      const p = s.split(',');
      const v = i => Number(p[i]) || 0;
      return {
        here: n < size ? true : (sure ? false : null),
        steamId: p[0], name: p.slice(11).join(','),
        contribWaves: p[1] ? [{ perk: 'KFPerk_' + p[1] }] : [],
        totals: { kills: v(2), deaths: v(3), damageDealt: v(4), damageTaken: v(5), healsGiven: v(6), largeKills: v(7), shotsFired: v(8), shotsHit: v(9), headshots: v(10) }
      };
    });
    const m = normalize({
      time: f[1], map: f[2], cycle: f[3], victory: f[4] === 'W', waveReached: Number(f[5]) || 0, gameLength: Number(f[7]) || 0,
      difficulty: Number(f[8]) || 0, players,
      ranking: { reasons: f[15] ? f[15].split(',') : [], board: f[14] || null, eligible: !f[15] },
      family: board[0] || 'classic', templateId: board[1] || null,
      challenge: Number(f[16]) >= 0 && f[16] !== '' ? { score: Number(f[16]), tier: f[17] } : null
    });
    m.lite = true;
    m.maxMonsters = f[9] === '' ? null : Number(f[9]);
    m.wsf = f[10] === '' ? null : Number(f[10]);
    m.hpf = f[18] === '' ? null : Number(f[18]);
    m.duration = Number(f[11]) || 0;
    return m;
  }

  /* The name of the file the server wrote for a match (CD_DetailStats.WriteJSON) */
  const fileOf = m => 'CDEvolved_Match-' + String(m.timeText || '').replace(' - ', '-').replace(/[\/:]/g, '').replace(/ /g, '-') + '.json';

  /* Same match loaded twice (from two folders) counts once; its details take the place of its line */
  function addMatches(list, incoming) {
    const seen = new Map(list.map((m, i) => [m.id, i]));
    let added = 0;
    incoming.forEach(m => {
      if (!seen.has(m.id)) { seen.set(m.id, list.length); list.push(m); added++; }
      else if (list[seen.get(m.id)].lite && !m.lite) list[seen.get(m.id)] = m;
    });
    list.sort((a, b) => (b.time ? b.time.getTime() : 0) - (a.time ? a.time.getTime() : 0));
    return added;
  }

  function mostCommon(values) {
    const n = new Map();
    values.filter(Boolean).forEach(v => n.set(v, (n.get(v) || 0) + 1));
    let best = '', bestN = 0;
    n.forEach((c, v) => { if (c > bestN) { best = v; bestN = c; } });
    return best;
  }

  const mean = a => (a.length ? a.reduce((s, v) => s + v, 0) / a.length : null);

  /* Everyone who appears in the matches, by Steam ID, newest name kept */
  function aggregatePlayers(matches) {
    const by = new Map();
    matches.forEach(m => m.players.forEach(p => {
      let a = by.get(p.steamId);
      if (!a) {
        a = { steamId: p.steamId, name: p.name, entries: [] };
        by.set(p.steamId, a);
      }
      a.entries.push({ match: m, p });
    }));
    const out = [];
    by.forEach(a => {
      a.entries.sort((x, y) => (y.match.time ? y.match.time.getTime() : 0) - (x.match.time ? x.match.time.getTime() : 0));
      a.name = a.entries[0].p.name;
      const ps = a.entries.map(e => e.p);
      const sum = k => ps.reduce((s, p) => s + p[k], 0);
      a.matches = a.entries.length;
      a.wins = a.entries.filter(e => e.match.victory).length;
      a.lastPlayed = a.entries[0].match.time;
      a.mainPerk = mostCommon(ps.map(p => p.perk));
      a.kills = sum('kills');
      a.deaths = sum('deaths');
      a.largeKills = sum('largeKills');
      a.damageDealt = sum('damageDealt');
      a.damageTaken = sum('damageTaken');
      a.healsGiven = sum('healsGiven');
      a.accuracy = ratio(sum('shotsHit'), sum('shotsFired'));
      a.headshotRate = ratio(sum('headshots'), sum('shotsHit'));
      a.avgTotal = mean(ps.map(p => p.total).filter(v => v !== null));
      a.avgAxes = {};
      AXES.forEach(ax => {
        a.avgAxes[ax] = mean(ps.map(p => p.contribution && p.contribution[ax]).filter(v => typeof v === 'number'));
      });
      a.badgeCounts = {};
      ps.forEach(p => p.badges.forEach(b => { a.badgeCounts[b] = (a.badgeCounts[b] || 0) + 1; }));
      a.perkCounts = {};
      ps.forEach(p => { if (p.perk) a.perkCounts[p.perk] = (a.perkCounts[p.perk] || 0) + 1; });
      out.push(a);
    });
    out.sort((x, y) => y.matches - x.matches || x.name.localeCompare(y.name));
    return out;
  }

  /* ---------- boards: leaderboard, Weekly CD, measured cycles ---------- */

  /* The server's /api/boards (CD_StatsWeb.SendBoards) -> the shape the pages use */
  function normalizeBoards(raw) {
    if (!raw || typeof raw !== 'object' || !Array.isArray(raw.runs)) throw new Error('not boards');
    const runs = raw.runs.map(r => ({
      when: parseRecordTime(r.when), whenText: String(r.when || ''), map: String(r.map || ''), cycle: String(r.cycle || ''),
      mm: num(r.mm), hpf: typeof r.hpf === 'number' && r.hpf >= 0 ? r.hpf : null, wsf: num(r.wsf), diff: typeof r.diff === 'number' ? r.diff : -1, len: num(r.len), cs: num(r.cs),
      players: num(r.players), retries: typeof r.retries === 'number' ? r.retries : -1,
      deaths: typeof r.deaths === 'number' ? r.deaths : -1,
      waveTime: typeof r.waveTime === 'number' && r.waveTime > 0 ? r.waveTime : null,
      score: typeof r.score === 'number' && r.score >= 0 ? r.score : null,
      tier: String(r.tier || ''), weekly: num(r.weekly), team: String(r.team || ''),
      // ranking rule 2 (#60): the server's verdict and settings key; older servers and records have neither
      ranked: typeof r.ranked === 'boolean' ? r.ranked : null, rule: num(r.rule), off: String(r.off || ''), key: String(r.key || ''),
      // #61: '' for Classic, 'labs/<template>/<ruleset>' for a Labs board
      board: String(r.board || '')
    }));
    return {
      source: 'server', week: num(raw.week) || null, weekFrom: raw.weekFrom || '', weekTo: raw.weekTo || '',
      weekly: raw.weekly && raw.weekly.cycle ? { cycle: String(raw.weekly.cycle), mm: num(raw.weekly.mm), wsf: num(raw.weekly.wsf), len: num(raw.weekly.len) } : null,
      runs, cycles: cyclesOf(raw.cycles, raw.wipes)
    };
  }

  /* "2026-12-16 21:03" or "2026/12/16 - 21:03:00" (the recorder's time) -> Date */
  function parseRecordTime(s) {
    const m = /^(\d{4})[-\/.](\d{1,2})[-\/.](\d{1,2})\D+(\d{1,2}):(\d{2})(?::(\d{2}))?/.exec(String(s || ''));
    return m ? new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5], +(m[6] || 0)) : null;
  }

  /* Cycle stats and wipes -> one row per cycle and length, with its most wiped wave */
  function cyclesOf(cycles, wipes) {
    const by = new Map();
    const key = (c, l) => String(c).toLowerCase() + '|' + l;
    (cycles || []).forEach(c => {
      if (!c || !c.cycle) return;
      by.set(key(c.cycle, num(c.len)), {
        cycle: String(c.cycle), len: num(c.len), matches: num(c.matches), wins: num(c.wins), deaths: num(c.deaths),
        playerMatches: num(c.playerMatches), ratingSum: num(c.ratingSum), ratingCount: num(c.ratingCount), wipes: []
      });
    });
    (wipes || []).forEach(w => {
      if (!w || !w.cycle) return;
      const k = key(w.cycle, num(w.len));
      if (!by.has(k)) by.set(k, { cycle: String(w.cycle), len: num(w.len), matches: 0, wins: 0, deaths: 0, playerMatches: 0, ratingSum: 0, ratingCount: 0, wipes: [] });
      by.get(k).wipes.push({ wave: num(w.wave), wipes: num(w.wipes) });
    });
    return Array.from(by.values()).map(c => {
      c.wipes.sort((a, b) => b.wipes - a.wipes || b.wave - a.wave);
      c.winRate = ratio(c.wins, c.matches);
      c.deathsPerPlayer = ratio(c.deaths, c.playerMatches);
      c.rating = ratio(c.ratingSum, c.ratingCount);
      c.weakWave = c.wipes.length ? c.wipes[0] : null;
      return c;
    }).sort((a, b) => b.matches - a.matches || a.cycle.localeCompare(b.cycle));
  }

  /* Without a server: the same boards from the loaded match files (no scores, no Weekly) */
  function boardsFromMatches(matches) {
    const runs = matches.filter(m => m.victory).map(m => ({
      when: m.time, whenText: m.timeText, map: m.map, cycle: m.cycle, mm: num(Number(m.maxMonsters)), hpf: m.hpf, wsf: num(Number(m.wsf)),
      diff: m.difficulty, len: m.gameLength, cs: num(settingValue(m.settings.cs, m.teamWaves[m.teamWaves.length - 1])), players: m.teamSize,
      retries: m.teamWaves.filter(w => (w.attempt || 1) > 1).length, deaths: m.players.reduce((s, p) => s + p.deaths, 0),
      waveTime: m.duration > 0 ? m.duration : null, score: m.challenge ? m.challenge.score : null, tier: m.challenge ? m.challenge.tier : '', weekly: 0, team: m.players.filter(p => p.here !== false).map(p => p.name).join(', '),
      ranked: m.ranking && typeof m.ranking.eligible === 'boolean' ? m.ranking.eligible : null,
      rule: m.ranking ? num(m.ranking.rule) : 0, off: m.ranking && Array.isArray(m.ranking.reasons) ? m.ranking.reasons.join(',') : '', key: '',
      board: m.ranking && typeof m.ranking.board === 'string' ? m.ranking.board : ''
    }));
    const cycles = new Map(), wipes = new Map();
    matches.forEach(m => {
      if (!m.cycle) return;
      const k = m.cycle.toLowerCase() + '|' + m.gameLength;
      const c = cycles.get(k) || { cycle: m.cycle, len: m.gameLength, matches: 0, wins: 0, deaths: 0, playerMatches: 0 };
      c.matches++; if (m.victory) c.wins++;
      c.deaths += m.players.reduce((s, p) => s + p.deaths, 0);
      c.playerMatches += m.players.length;
      cycles.set(k, c);
      m.teamWaves.forEach(w => {
        if (w.result !== 'wiped') return;
        const wk = k + '|' + w.wave;
        const x = wipes.get(wk) || { cycle: m.cycle, len: m.gameLength, wave: w.wave, wipes: 0 };
        x.wipes++;
        wipes.set(wk, x);
      });
    });
    return { source: 'matches', week: null, weekFrom: '', weekTo: '', weekly: null, runs,
      cycles: cyclesOf(Array.from(cycles.values()), Array.from(wipes.values())) };
  }

  const isRanked = r => (typeof r.ranked === 'boolean' ? r.ranked : r.retries === 0);
  // rule 2 runs (#60) are compared only with each other, with all the settings that change the challenge
  // each Labs board (#61) is apart from Classic and from the other templates and rules versions
  const settingsKey = r => [r.cycle.toLowerCase(), r.mm, r.wsf, r.diff, r.len].join('|') + (r.rule >= 2 ? '|2|' + r.cs + '|' + (r.key || '') : '')
    + (r.board ? '|b|' + r.board : '');

  // the official names (docs/ARCHITECTURE.md 2); the same in every language
  const TEMPLATE_NAMES = { roguelite: 'Roguelite', chaos: 'Chaos', bossrush: 'Boss Rush', hardcore: 'Hardcore', hardcore_x: 'Extreme Hardcore',
    casual: 'Casual', director: 'Director', custom: 'Custom Labs', free: 'Free Practice', wave: 'Wave Practice', cert: 'Perk Certification', selftest: 'Selftest' };
  /* 'labs/roguelite/1' -> 'Labs · Roguelite v1'; '' for Classic */
  function boardLabel(board) {
    const p = String(board || '').split('/');
    if (!board || p.length < 2) return '';
    const fam = p[0].charAt(0).toUpperCase() + p[0].slice(1);
    return fam + ' · ' + (TEMPLATE_NAMES[p[1]] || p[1]) + (p[2] ? ' v' + p[2] : '');
  }

  /* Hardest clears: ranked runs with a score on one board ('' = Classic), highest first */
  function hardest(runs, board) {
    return runs.filter(r => isRanked(r) && r.score !== null && (r.board || '') === (board || '')).sort((a, b) => b.score - a.score || (a.waveTime || 1e9) - (b.waveTime || 1e9));
  }

  /* Fastest clears per settings (cycle, MM, WSF, difficulty, length): groups, the most played first */
  function fastestGroups(runs) {
    const by = new Map();
    runs.filter(r => isRanked(r) && r.waveTime !== null).forEach(r => {
      const k = settingsKey(r);
      if (!by.has(k)) by.set(k, { key: k, cycle: r.cycle, mm: r.mm, wsf: r.wsf, diff: r.diff, len: r.len, board: r.board || '', runs: [] });
      by.get(k).runs.push(r);
    });
    const out = Array.from(by.values());
    out.forEach(g => g.runs.sort((a, b) => a.waveTime - b.waveTime || (a.when ? a.when.getTime() : 0) - (b.when ? b.when.getTime() : 0)));
    return out.sort((a, b) => b.runs.length - a.runs.length || a.cycle.localeCompare(b.cycle));
  }

  /* Clears that are not on the official ranking, newest first */
  function offRanking(runs) {
    return runs.filter(r => !isRanked(r)).sort((a, b) => (b.when ? b.when.getTime() : 0) - (a.when ? a.when.getTime() : 0));
  }

  /* Weekly runs: {week: [runs by time]}, newest week first */
  function weeklyRuns(runs) {
    const by = new Map();
    runs.filter(r => r.weekly > 0 && isRanked(r) && r.waveTime !== null).forEach(r => {
      if (!by.has(r.weekly)) by.set(r.weekly, []);
      by.get(r.weekly).push(r);
    });
    return Array.from(by.entries()).sort((a, b) => b[0] - a[0])
      .map(([week, list]) => ({ week, runs: list.sort((a, b) => a.waveTime - b.waveTime) }));
  }

  /* ---------- ghost: two matches with the same conditions, wave by wave (#75) ---------- */

  const ghostKey = m => [m.map.toLowerCase(), m.cycle.toLowerCase(), m.difficulty, m.gameLength, m.teamSize, m.family, m.templateId,
    m.rulesetVersion || 0, m.mix, m.settingsCode, m.ranking ? num(m.ranking.rule) : 0].join('|');

  /* The other matches to compare with: the same conditions (best first), and the same map and cycle under others (newest first) */
  function ghostsFor(matches, m) {
    const key = ghostKey(m);
    const others = matches.filter(x => x !== m && x.id !== m.id && x.teamWaves.length);
    const at = x => (x.time ? x.time.getTime() : 0);
    const same = others.filter(x => ghostKey(x) === key)
      .sort((a, b) => (b.victory - a.victory) || (a.victory ? a.duration - b.duration : b.waveReached - a.waveReached) || at(b) - at(a));
    const near = others.filter(x => ghostKey(x) !== key && x.map.toLowerCase() === m.map.toLowerCase() && x.cycle.toLowerCase() === m.cycle.toLowerCase())
      .sort((a, b) => at(b) - at(a)).slice(0, 10);
    return { same, near };
  }

  /* The last attempt of each wave, in order */
  function lastAttempts(m) {
    const by = new Map();
    m.teamWaves.forEach(w => by.set(w.loop + '|' + w.wave, w));
    return by;
  }

  /* One row per wave of the match. Wave time only: trader time is not in it. The sums stop at the first wave
     one of the two has not cleared, so a difference is never made from different waves. */
  function ghostRows(m, g) {
    const A = lastAttempts(m), B = lastAttempts(g);
    let ta = 0, tb = 0, la = 0, lb = 0, open = true;
    return Array.from(A.entries()).map(([k, a]) => {
      const b = B.get(k) || null;
      open = open && !!b && a.result === 'cleared' && b.result === 'cleared';
      const row = { wave: a, ghost: b, time: num(a.duration), ghostTime: b ? num(b.duration) : null, diff: null, total: null, large: null, ghostLarge: null };
      if (open) {
        ta += num(a.duration); tb += num(b.duration); la += num(a.largeKills); lb += num(b.largeKills);
        Object.assign(row, { diff: num(a.duration) - num(b.duration), total: ta - tb, large: la, ghostLarge: lb });
      }
      return row;
    });
  }

  /* ---------- map mastery: the hardest Tier cleared on each map (#75) ---------- */

  const TIERS = ['D', 'C', 'B', 'A', 'S'];

  /* runs: a board's runs; matches: the loaded ones, for the maps played without a clear. Classic and ranked clears only.
     who: all | solo | team */
  function mastery(runs, matches, who) {
    const fits = n => who === 'solo' ? n === 1 : who === 'team' ? n > 1 : true;
    const by = new Map();
    const row = map => {
      const k = map.toLowerCase();
      if (!by.has(k)) by.set(k, { map, clears: 0, cells: { D: 0, C: 0, B: 0, A: 0, S: 0 }, unknown: 0, rank: '', next: '' });
      return by.get(k);
    };
    (matches || []).forEach(m => { if (m.map && m.family === 'classic' && fits(m.teamSize)) row(m.map); });
    runs.forEach(r => {
      if (!r.map || r.board || !isRanked(r) || !fits(r.players)) return;
      const x = row(r.map);
      x.clears++;
      if (TIERS.includes(r.tier)) x.cells[r.tier]++; else x.unknown++;
    });
    const rows = Array.from(by.values());
    rows.forEach(x => {
      x.rank = TIERS.filter(v => x.cells[v] > 0).pop() || '';
      x.next = x.rank === 'S' ? '' : TIERS[TIERS.indexOf(x.rank) + 1];
    });
    const lvl = x => TIERS.indexOf(x.rank);
    rows.sort((a, b) => lvl(b) - lvl(a) || b.clears - a.clears || a.map.localeCompare(b.map));
    // a map whose clears have no Tier is not judged, so it is no candidate
    const next = rows.filter(x => x.next && !(x.rank === '' && x.unknown > 0)).sort((a, b) => lvl(a) - lvl(b) || b.clears - a.clears || a.map.localeCompare(b.map)).slice(0, 5);
    return { rows, next, ranked: rows.filter(x => x.rank).length };
  }

  /* The dates of week number n (weeks start on Monday; CD_Leaderboard.WeekIndex) */
  function weekDates(n) {
    const day = d => new Date(Date.UTC(1970, 0, 1) + d * 86400000).toISOString().slice(0, 10);
    return { from: day(n * 7 - 3), to: day(n * 7 + 3) };
  }

  /* Wave attempts that have a timeline, for the selector */
  function seriesWaves(match) {
    const seen = new Map();
    match.players.forEach(p => p.series.forEach(s => {
      if (!seen.has(s.teamWave)) seen.set(s.teamWave, { teamWave: s.teamWave, wave: s.wave, loop: s.loop || 0, attempt: s.attempt || 1 });
    }));
    return Array.from(seen.values()).sort((a, b) => a.teamWave - b.teamWave);
  }

  /* One timeline per player for one wave attempt */
  function seriesFor(match, teamWave) {
    return match.players.map(p => {
      const s = p.series.find(x => x.teamWave === teamWave);
      return s ? { player: p, step: s.step || 10, damage: s.damage || [], health: s.health || [] } : null;
    }).filter(Boolean);
  }

  /* Hits and deaths as [x, y] (top view), for one player or everyone */
  function positions(match, steamId) {
    const hits = [], deaths = [];
    match.players.forEach(p => {
      if (steamId && p.steamId !== steamId) return;
      p.hitPositions.forEach(v => { if (Array.isArray(v) && v.length >= 2) hits.push([v[0], v[1], p]); });
      p.deathPositions.forEach(v => { if (Array.isArray(v) && v.length >= 2) deaths.push([v[0], v[1], p]); });
    });
    return { hits, deaths };
  }

  /* Count hits per square cell; the cell size follows the spread of the points */
  function binPositions(points, cellsAcross) {
    if (!points.length) return null;
    let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
    points.forEach(([x, y]) => {
      minX = Math.min(minX, x); maxX = Math.max(maxX, x);
      minY = Math.min(minY, y); maxY = Math.max(maxY, y);
    });
    const span = Math.max(maxX - minX, maxY - minY, 200);
    const cell = span / (cellsAcross || 24);
    const cells = new Map();
    points.forEach(([x, y]) => {
      const cx = Math.floor((x - minX) / cell), cy = Math.floor((y - minY) / cell);
      const k = cx + ',' + cy;
      cells.set(k, (cells.get(k) || 0) + 1);
    });
    let max = 0;
    const list = [];
    cells.forEach((n, k) => {
      const [cx, cy] = k.split(',').map(Number);
      list.push({ cx, cy, n });
      max = Math.max(max, n);
    });
    return { minX, minY, cell, cells: list, max };
  }

  /* Damage taken grouped by source (rows) for one player */
  function takenBySource(p) {
    const by = new Map();
    p.taken.forEach(t => {
      const r = by.get(t.source) || { source: t.source, hits: 0, health: 0, armor: 0, kinds: [] };
      r.hits += num(t.hits); r.health += num(t.health); r.armor += num(t.armor);
      r.kinds.push(t);
      by.set(t.source, r);
    });
    return Array.from(by.values()).sort((a, b) => (b.health + b.armor) - (a.health + a.armor));
  }

  function weaponName(def) {
    return String(def || '').replace(/^KFWeapDef_/, '').replace(/_/g, ' ');
  }

  function mapName(m) {
    return String(m || '').replace(/^KF-/i, '');
  }

  return {
    AXES, parseTime, parseSettings, normalize, fromSummary, fileOf, addMatches, aggregatePlayers,
    seriesWaves, seriesFor, positions, binPositions, takenBySource, weaponName, mapName, mean,
    normalizeBoards, boardsFromMatches, hardest, offRanking, fastestGroups, weeklyRuns, weekDates, parseRecordTime, boardLabel,
    ghostsFor, ghostRows, mastery, TIERS
  };
});
