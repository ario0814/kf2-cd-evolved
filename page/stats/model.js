/* CD Evolved stats - data model.
   Reads the match JSON files the server writes (KFGame/Stats/CDEvolved_Match-*.json,
   CD_DetailStats.WriteJSON) and derives what the pages show. No DOM here, so the
   node tests can load it. */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.CDStatsModel = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const PERKS = ['KFPerk_Berserker', 'KFPerk_Commando', 'KFPerk_Support', 'KFPerk_FieldMedic',
    'KFPerk_Demolitionist', 'KFPerk_Firebug', 'KFPerk_Gunslinger', 'KFPerk_Sharpshooter',
    'KFPerk_SWAT', 'KFPerk_Survivalist'];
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
    String(code || '').split('/').slice(1).forEach(part => {
      const i = part.indexOf('=');
      if (i > 0) out[part.slice(0, i)] = part.slice(i + 1);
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
    const players = raw.players.map(p => {
      const t = p.totals || {};
      const c = p.contribution || null;
      return {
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
        contribWaves: p.contribWaves || []
      };
    });
    const duration = teamWaves.reduce((s, w) => s + num(w.duration), 0);
    return {
      _raw: raw,
      id: id || [raw.time, raw.map, raw.cycle].join('|'),
      time, timeText: raw.time || '',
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
      maxMonsters: settings.mm ? Number(settings.mm) || settings.mm : null,
      wsf: settings.wsf ? Number(settings.wsf) || settings.wsf : null,
      teamWaves, players, duration,
      hasSeries: players.some(p => p.series.length > 0),
      hasPositions: players.some(p => p.hitPositions.length > 0 || p.deathPositions.length > 0)
    };
  }

  /* Same match loaded twice (from two folders) counts once */
  function addMatches(list, incoming) {
    const seen = new Set(list.map(m => m.id));
    let added = 0;
    incoming.forEach(m => { if (!seen.has(m.id)) { list.push(m); seen.add(m.id); added++; } });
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
    PERKS, AXES, parseTime, parseSettings, normalize, addMatches, aggregatePlayers,
    seriesWaves, seriesFor, positions, binPositions, takenBySource, weaponName, mapName, mean
  };
});
