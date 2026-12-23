/* Made-up matches in the server's match JSON format, so the stats pages can be
   tried without a server. Not real play data: every name and number is invented
   (the mod field says "sample"). Made in the browser when "Show sample data" is
   pressed, the same matches every time (fixed seed).
   CDStatsSample.generate(count) returns an array of raw match objects. */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.CDStatsSample = factory();
}(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const PERKS = ['KFPerk_Commando', 'KFPerk_FieldMedic', 'KFPerk_Sharpshooter', 'KFPerk_Support', 'KFPerk_Berserker',
    'KFPerk_Demolitionist', 'KFPerk_Firebug', 'KFPerk_Gunslinger', 'KFPerk_SWAT', 'KFPerk_Survivalist'];

  // name, main perk, second perk, skill (1 = average), how often they play, how fast they improve
  const ROSTER = [
    ['Kestrel', 0, 8, 1.18, 9, 0.10], ['Mako', 1, 3, 1.05, 10, 0.05], ['Rook', 2, 7, 1.30, 7, 0.02],
    ['Sable', 3, 5, 0.98, 8, 0.12], ['Tamsin', 4, 6, 1.10, 6, 0.04], ['Vesper', 5, 3, 0.92, 5, 0.20],
    ['Orrin', 6, 4, 0.85, 4, 0.25], ['Juniper', 7, 2, 1.22, 5, 0.03], ['Halden', 8, 0, 0.95, 4, 0.08],
    ['Ines', 1, 9, 1.12, 6, 0.06], ['Calder', 2, 5, 0.88, 3, 0.18], ['Noor', 9, 1, 1.00, 3, 0.10],
    ['Pell', 3, 4, 0.80, 3, 0.30], ['Quill', 0, 2, 1.04, 4, 0.07], ['Wren', 4, 8, 1.15, 2, 0.05],
    ['Yarrow', 6, 9, 0.90, 2, 0.15]
  ].map((r, i) => ({ name: r[0], steamId: '765000000000000' + String(i + 1).padStart(2, '0'),
    main: PERKS[r[1]], alt: PERKS[r[2]], skill: r[3], weight: r[4], growth: r[5] }));

  const WEAPONS = {
    KFPerk_Commando: ['KFWeapDef_AR15', 'KFWeapDef_Bullpup', 'KFWeapDef_SCAR'],
    KFPerk_FieldMedic: ['KFWeapDef_MedicRifle', 'KFWeapDef_MedicSMG', 'KFWeapDef_HRG_Vampire'],
    KFPerk_Sharpshooter: ['KFWeapDef_Winchester1894', 'KFWeapDef_M14EBR', 'KFWeapDef_RailGun'],
    KFPerk_Support: ['KFWeapDef_MB500', 'KFWeapDef_AA12', 'KFWeapDef_M4'],
    KFPerk_Berserker: ['KFWeapDef_Katana', 'KFWeapDef_Eviscerator', 'KFWeapDef_Pulverizer'],
    KFPerk_Demolitionist: ['KFWeapDef_HX25', 'KFWeapDef_M79', 'KFWeapDef_RPG7'],
    KFPerk_Firebug: ['KFWeapDef_FlareGun', 'KFWeapDef_FlameThrower', 'KFWeapDef_MicrowaveGun'],
    KFPerk_Gunslinger: ['KFWeapDef_Deagle', 'KFWeapDef_DualDeagle', 'KFWeapDef_AF2011'],
    KFPerk_SWAT: ['KFWeapDef_MP5RAS', 'KFWeapDef_P90', 'KFWeapDef_Kriss'],
    KFPerk_Survivalist: ['KFWeapDef_FreezeThrower', 'KFWeapDef_Hemogoblin', 'KFWeapDef_MedicRifleGrenadeLauncher']
  };
  // how much of each axis a perk is good at (shapes the contribution indexes and the numbers)
  const STYLE = {
    KFPerk_Commando: { dmg: 1.0, large: 0.6, heal: 0.1, taken: 0.9 }, KFPerk_FieldMedic: { dmg: 0.55, large: 0.3, heal: 1.0, taken: 0.8 },
    KFPerk_Sharpshooter: { dmg: 1.1, large: 1.4, heal: 0.05, taken: 0.7 }, KFPerk_Support: { dmg: 1.0, large: 1.0, heal: 0.05, taken: 1.0 },
    KFPerk_Berserker: { dmg: 0.9, large: 0.9, heal: 0.05, taken: 1.6 }, KFPerk_Demolitionist: { dmg: 1.3, large: 1.2, heal: 0.05, taken: 0.9 },
    KFPerk_Firebug: { dmg: 1.2, large: 0.4, heal: 0.05, taken: 1.1 }, KFPerk_Gunslinger: { dmg: 1.0, large: 0.8, heal: 0.05, taken: 1.0 },
    KFPerk_SWAT: { dmg: 1.05, large: 0.5, heal: 0.05, taken: 0.9 }, KFPerk_Survivalist: { dmg: 0.85, large: 0.7, heal: 0.4, taken: 1.0 }
  };
  const MAPS = [
    { map: 'KF-BURNINGPARIS', centers: [[-1800, 900], [400, -600], [1500, 1400]] },
    { map: 'KF-NUKED', centers: [[-600, -1500], [1200, 200], [-1400, 1300]] },
    { map: 'KF-BIOTICSLAB', centers: [[0, 0], [-1600, -400], [900, 1700]] },
    { map: 'KF-OUTPOST', centers: [[-900, 600], [1300, -1100], [200, 1500]] },
    { map: 'KF-FARMHOUSE', centers: [[600, 600], [-1700, -900], [1600, -300]] },
    { map: 'KF-CATACOMBS', centers: [[-300, -1200], [-1500, 700], [1100, 900]] },
    { map: 'KF-HOSTILEGROUNDS', centers: [[1400, 1200], [-800, -300], [300, -1600]] },
    { map: 'KF-PRISON', centers: [[-1200, -1200], [900, 300], [-200, 1400]] }
  ];
  /* A made-up floor plan for the heatmap background (#26): rooms round the centres and
     corridors between them, as 250-unit cells like the server writes */
  function sampleShape(centers) {
    const cell = 250, seen = new Set(), points = [];
    const add = (x, y) => {
      const k = Math.floor(x / cell) + ',' + Math.floor(y / cell);
      if (seen.has(k)) return;
      seen.add(k);
      points.push([Math.floor(x / cell) * cell + cell / 2, Math.floor(y / cell) * cell + cell / 2]);
    };
    centers.forEach(([cx, cy], i) => {
      for (let x = -1300; x <= 1300; x += cell) for (let y = -1000; y <= 1000; y += cell) add(cx + x, cy + y);
      const [nx, ny] = centers[(i + 1) % centers.length];
      for (let t = 0; t <= 1; t += 0.04) {
        const x = cx + (nx - cx) * t, y = cy + (ny - cy) * t;
        add(x, y); add(x + cell, y);
      }
    });
    return { cell, points, traders: [[centers[0][0] + 600, centers[0][1] - 500], [centers[2][0] - 700, centers[2][1] + 400]] };
  }

  const CYCLES = ['ts_mig_v3', 'asp_v3', 'rd_sam', 'jhscc_v3', 'bl_v2', 'doom_v2', 'asl_v3', 'dtf_v1', 'grand_v1', 'basic_moderate'];
  const SOURCES = [['Gorefast', 'Melee'], ['Clot', 'Melee'], ['Crawler', 'Melee'], ['Siren', 'Scream'], ['Bloat', 'Bile'],
    ['Husk', 'Fire'], ['Scrake', 'Melee'], ['Fleshpound', 'Melee'], ['Stalker', 'Melee'], ['Quarter Pound', 'Melee'], ['E.D.A.R', 'Laser']];

  function generate(count) {
    let seed = 20261216;
    const rnd = () => ((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648);
    // a second stream for the numbers added later (#44-#51), so the first stream's matches stay the same
    let seed2 = 4451;
    const rnd2 = () => ((seed2 = (seed2 * 1103515245 + 12345) % 2147483648) / 2147483648);
    const int2 = (a, b) => a + Math.floor(rnd2() * (b - a + 1));
    const pick = a => a[Math.floor(rnd() * a.length)];
    const int = (a, b) => Math.floor(a + rnd() * (b - a + 1));
    const r2 = v => Math.round(v * 100) / 100;
    const r1 = v => Math.round(v * 10) / 10;
    const pad = n => String(n).padStart(2, '0');
    const spread = r => Math.round((rnd() + rnd() + rnd() - 1.5) * r);
    const n = count || 100;
    const totalWeight = ROSTER.reduce((a, p) => a + p.weight, 0);
    const start = new Date(2026, 8, 20).getTime();
    const end = new Date(2026, 11, 15).getTime();

    function choosePlayers() {
      const want = pick([2, 3, 4, 4, 5, 5, 6, 6, 6]);
      const out = [];
      while (out.length < want) {
        let x = rnd() * totalWeight;
        const p = ROSTER.find(q => (x -= q.weight) < 0) || ROSTER[0];
        if (!out.includes(p)) out.push(p);
      }
      return out;
    }

    function makeMatch(k) {
      const progress = k / Math.max(1, n - 1);              // 0 at the oldest match, 1 at the newest
      const m = pick(MAPS);
      const roster = choosePlayers();
      const used = new Set();
      const players = roster.map(p => {
        let perk = rnd() < 0.75 ? p.main : p.alt;
        if (used.has(perk)) perk = perk === p.main ? p.alt : p.main;
        used.add(perk);
        return { p, perk, skill: p.skill * (1 + p.growth * progress) * (0.85 + rnd() * 0.3) };
      });
      const gameLength = pick([0, 1, 1, 2, 2, 2]);
      const total = [4, 7, 10][gameLength];
      const difficulty = pick([1, 2, 2, 3, 3, 3]);
      const mm = pick([24, 32, 32, 40, 48, 48, 64]);
      const wsf = pick([6, 8, 8, 12, 12, 16]);
      const cycle = pick(CYCLES);
      const teamSkill = players.reduce((a, x) => a + x.skill, 0) / players.length;
      const hardness = 0.25 + difficulty * 0.08 + mm / 400 + wsf / 120 - (players.length - 4) * 0.03;
      const winChance = Math.max(0.12, Math.min(0.95, 0.5 + (teamSkill - 1) * 1.6 - (hardness - 0.6)));
      const victory = rnd() < winChance;
      const reached = victory ? total + 1 : int(Math.min(2, total), total);
      const retryWave = !victory || rnd() > 0.25 ? 0 : int(2, total);   // a wiped wave that was tried again
      const t = start + (end - start) * progress + int(0, 6) * 3600000;
      const d = new Date(t);
      d.setHours(19 + int(0, 4), int(0, 59), int(0, 59));
      const time = `${d.getFullYear()}/${pad(d.getMonth() + 1)}/${pad(d.getDate())} - ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;

      // the waves, with a retry when one was wiped and tried again
      const plan = [];
      for (let w = 1; w <= Math.min(reached, total + 1); w++) {
        if (w === retryWave) plan.push({ w, attempt: 1, wiped: true });
        plan.push({ w, attempt: w === retryWave ? 2 : 1, wiped: !victory && w === reached });
      }
      // why a wiped wave was lost (#36), made up like the rest
      const sampleWipe = (tw, ps) => {
        const end = tw.duration, sides = ['@DirFront', '@DirRight', '@DirBack', '@DirLeft'];
        const side = sides[int(0, 3)], events = [], factors = [];
        events.push({ t: Math.max(0, end - int(55, 70)), key: 'LargeBacklog', args: ['SC ' + int(1, 2) + ' / FP ' + int(1, 2)] });
        factors.push({ key: 'FactorLarge', args: [] });
        if (rnd() > 0.4) { events.push({ t: end - int(35, 50), key: 'DirPressure', args: [side, String(int(7, 14)), String(int(52, 78))] }); factors.push({ key: 'FactorDir', args: [side] }); }
        if (rnd() > 0.5) { events.push({ t: end - int(25, 34), key: 'KillRateDrop', args: [String(int(25, 45))] }); factors.push({ key: 'FactorKillRate', args: [] }); }
        ps.forEach((x, i) => events.push({ t: end - (ps.length - i) * int(3, 6), key: i === 0 && x.perk === 'KFPerk_FieldMedic' ? 'MedicDied' : 'PlayerDied', args: [x.p.name], killer: ['Scrake', 'Fleshpound', 'Husk', 'Gorefast'][int(0, 3)] }));
        events.sort((a, b) => a.t - b.t);
        // the moment kept for Training (#70): from the wave's own numbers, so the random stream stays the same
        const late = Math.min(30, Math.round(end / 2)), scene = { id: time.slice(5, 7) + time.slice(8, 10) + '-' + time.slice(13, 15) + time.slice(16, 18) + '-w' + tw.wave, before: late,
          players: ps.length, living: ps.length, zeds: { SC: 1 + tw.wave % 2, FP: 1, HU: 2, CR: 6, CY: 9 }, more: tw.wave * 2, later: 10 + tw.wave * 3 };
        return { window: 75, events, factors: factors.slice(0, 3), scene };
      };
      const teamWaves = plan.map(pw => {
        const boss = pw.w === total + 1;
        const duration = boss ? int(80, 170) : pw.wiped ? int(60, 200) : int(120, 260);
        const reachAt = boss ? null : r1(3 + rnd() * 12);
        const atMM = boss ? 0 : r1(duration * (0.5 + rnd() * 0.45));
        const waveTotal = boss ? 1 : Math.round((120 + pw.w * 30) * wsf / 12 * (0.9 + rnd() * 0.2));
        return {
          wave: pw.w, loop: 1, attempt: pw.attempt, boss, result: pw.wiped ? 'wiped' : 'cleared',
          players: players.length, playersAlive: pw.wiped ? 0 : players.length - (rnd() > 0.7 ? 1 : 0),
          maxMonsters: mm, waveTotal, spawned: pw.wiped ? Math.round(waveTotal * (0.3 + rnd() * 0.6)) : waveTotal,
          traderBefore: pw.w === 1 && pw.attempt === 1 ? 0 : int(40, 60), duration,
          mmReachedAt: reachAt, timeAtMM: atMM, timeAtMMPct: boss ? 0 : r1(atMM / duration * 100),
          allSpawnedAt: pw.wiped || boss ? null : Math.round(duration * (0.7 + rnd() * 0.2)),
          peakAlive: boss ? int(4, 14) : mm, avgAlive: r1(mm * (0.55 + rnd() * 0.35)),
          peakLargeAlive: int(1, 3 + difficulty), peakWaiting: int(0, 40),
          zedKills: 0, largeKills: 0, deaths: 0, damageDealt: 0, damageTaken: 0, healsGiven: 0, killsPerMinute: 0, damagePerSecond: 0
        };
      });

      const out = players.map((x, pi) => {
        const st = STYLE[x.perk];
        const weapons = WEAPONS[x.perk];
        let kills = 0, dealt = 0, taken = 0, heals = 0, large = 0, deaths = 0;
        const waves = [], series = [], hitPositions = [], deathPositions = [], contribWaves = [], deathList = [];
        teamWaves.forEach((tw, ti) => {
          const steps = Math.ceil(tw.duration / 10);
          const dmg = [], hp = [];
          let health = 100;
          const diesHere = tw.result === 'wiped' || (rnd() < 0.12 / x.skill * st.taken);
          const deathStep = diesHere ? int(Math.floor(steps / 2), steps - 1) : -1;
          for (let s = 0; s < steps; s++) {
            const alive = deathStep < 0 || s <= deathStep;
            dmg.push(alive ? Math.round((700 + rnd() * 2000) * x.skill * st.dmg * (tw.boss ? 1.6 : 1)) : 0);
            if (alive) health = Math.max(5, Math.min(100, health + int(-30, 28)));
            if (s === deathStep) health = 0;
            hp.push(alive ? health : 0);
          }
          const wd = dmg.reduce((a, b) => a + b, 0);
          const wk = tw.boss ? int(0, 3) : Math.round(wd / (230 + rnd() * 80));
          const wl = tw.boss ? (pi === 0 && tw.result === 'cleared' ? 1 : 0) : Math.round(rnd() * 3 * st.large * x.skill);
          const wt = Math.round(int(30, 220) * st.taken / x.skill + (diesHere ? 100 : 0));
          const wh = Math.round(int(250, 850) * st.heal * x.skill) + int(0, 40);
          const died = diesHere ? 1 : 0;
          kills += wk; dealt += wd; taken += wt; heals += wh; large += wl; deaths += died;
          tw.deaths += died;
          waves.push({ wave: tw.wave, damageDealt: wd, damageTaken: wt, kills: wk, largeKills: wl, healsGiven: wh, deaths: died });
          series.push({ teamWave: ti, wave: tw.wave, loop: 1, attempt: tw.attempt, step: 10, damage: dmg, health: hp });
          const c = pick(m.centers);
          for (let h = 0; h < int(3, 9); h++) {
            const cc = rnd() > 0.25 ? c : pick(m.centers);
            hitPositions.push([cc[0] + spread(700), cc[1] + spread(700), 120]);
          }
          if (died) {
            deathPositions.push([c[0] + spread(400), c[1] + spread(400), 120]);
            const s = pick(SOURCES);
            deathList.push({ wave: tw.wave, killer: `${s[0]} (${s[1]})` });
          }
          contribWaves.push({ teamWave: ti, wave: tw.wave, loop: 1, attempt: tw.attempt, perk: x.perk,
            alive: tw.duration - (died ? int(5, 60) : 0), zedPoints: r2(wd / 900), largePoints: r2(wl * 1.8),
            stuns: int(0, 12), largeStuns: int(0, 3), heal: wh, ztExtensions: x.perk === 'KFPerk_Commando' ? int(2, 9) : x.perk === 'KFPerk_Gunslinger' ? int(0, 4) : 0,
            supplies: x.perk === 'KFPerk_Support' ? int(1, 5) : 0, taken: wt, grabs: int(0, 3), deaths: died,
            index: { total: r2(0.5 + rnd2() * x.skill), clear: r2(0.4 + rnd2() * x.skill), large: r2(0.3 + rnd2() * 1.2), support: r2(0.3 + rnd2()), survival: r2(died ? 0.4 : 0.9 + rnd2() * 0.4) } });
        });
        const accBase = { KFPerk_Sharpshooter: 0.72, KFPerk_Gunslinger: 0.65, KFPerk_Firebug: 0.85, KFPerk_Berserker: 0.8 }[x.perk] || 0.55;
        const shotsFired = Math.round(kills * (2 + rnd() * 2));
        const shotsHit = Math.round(shotsFired * Math.min(0.95, accBase * (0.85 + (x.skill - 1) * 0.5 + rnd() * 0.15)));
        const hsBase = { KFPerk_Sharpshooter: 0.62, KFPerk_Gunslinger: 0.55, KFPerk_Firebug: 0.05, KFPerk_Demolitionist: 0.1 }[x.perk] || 0.35;
        const headshots = Math.round(shotsHit * Math.min(0.9, hsBase * (0.8 + rnd() * 0.4)));
        const idx = (strength) => r2(Math.max(0.3, (0.6 + 0.4 * strength) * x.skill * (0.8 + rnd() * 0.4)));
        const contribution = { perk: x.perk, vsTeam: players.length > 1, clear: idx(st.dmg), large: idx(st.large),
          support: idx(Math.max(st.heal, x.perk === 'KFPerk_Commando' || x.perk === 'KFPerk_Support' ? 0.8 : 0.4)),
          survival: r2(Math.max(0.3, (1.5 - deaths * 0.25) / st.taken * (0.8 + rnd() * 0.4))) };
        contribution.total = r2(contribution.clear * 0.4 + contribution.large * 0.2 + contribution.support * 0.2 + contribution.survival * 0.2);
        const takenList = [];
        const nSrc = int(3, 6);
        for (let i = 0; i < nSrc; i++) {
          const s = pick(SOURCES);
          takenList.push({ source: s[0], kind: s[1], hits: int(1, 25), health: int(10, 160), armor: int(0, 90) });
        }
        const badges = [];
        if (victory) badges.push('survivor');
        if (large > 12) badges.push('largehunter');
        if (x.perk === 'KFPerk_FieldMedic' && victory) badges.push('medic');
        if (x.perk === 'KFPerk_Commando' && victory) badges.push('ztmaster');
        if (x.perk === 'KFPerk_Sharpshooter' && victory && headshots > shotsHit * 0.55) badges.push('sharpshooter');
        if (victory && deaths === 0 && taken < 900) badges.push('ironwall');
        if (victory && difficulty === 3 && gameLength === 2) badges.push('hoe');
        return {
          name: x.p.name, steamId: x.p.steamId,
          totals: { kills, deaths, damageDealt: dealt, damageTaken: taken, healsGiven: heals, largeKills: large, shotsFired, shotsHit, headshots },
          weapons: weapons.map((w, i) => {
            const damage = Math.round(dealt * [0.6, 0.3, 0.1][i]), held = int2(60, 900) / (i + 1), ammo = Math.round(damage / int2(60, 400));
            return { weapon: w, damage, headshots: Math.round(headshots * [0.6, 0.3, 0.1][i]), kills: Math.round(kills * [0.6, 0.3, 0.1][i]), largeKills: Math.round(large * [0.5, 0.4, 0.1][i]),
              heldSeconds: Math.round(held), ammoUsed: ammo, hits: Math.round(ammo * (0.5 + rnd2() * 0.6)), dps: Math.round(damage / held),
              damagePerAmmo: ammo ? r2(damage / ammo) : null, largeKillSeconds: large ? r2(1.5 + rnd2() * 6) : null };
          }),
          dosh: (() => {
            const periods = teamWaves.map(tw => ({ wave: tw.wave, earned: int2(600, 2400), spent: int2(300, 2200), tossed: int2(0, 300), pickedUp: int2(0, 300), sold: int2(0, 600), lostOnDeath: 0, carried: int2(0, 1500) }));
            const sum = k => periods.reduce((s, q) => s + q[k], 0);
            return { earned: sum('earned'), spent: sum('spent'), tossed: sum('tossed'), pickedUp: sum('pickedUp'), sold: sum('sold'), lostOnDeath: sum('lostOnDeath'), periods };
          })(),
          damageTaken: takenList,
          largeZeds: [{ zed: 'Scrake', kills: Math.round(large * 0.5), killedUnraged: Math.round(large * 0.3), raged: int(0, 3), avgTimeToKill: r2(2 + rnd() * 5) },
            { zed: 'Fleshpound', kills: Math.round(large * 0.4), killedUnraged: Math.round(large * 0.2), raged: int(0, 2), avgTimeToKill: r2(1.5 + rnd() * 4) },
            { zed: 'Quarter Pound', kills: Math.round(large * 0.1), killedUnraged: Math.round(large * 0.05), raged: int(0, 1), avgTimeToKill: r2(1 + rnd() * 3) }],
          waves, deaths: deathList, series, deathPositions, hitPositions, contribution, badges, contribWaves
        };
      });
      // the team best gets MVP when the run is won
      if (victory) out.slice().sort((a, b) => b.contribution.total - a.contribution.total)[0].badges.push('mvp');
      teamWaves.forEach((tw, ti) => {
        out.forEach(p => {
          const w = p.waves[ti];
          tw.zedKills += w.kills; tw.largeKills += w.largeKills; tw.damageDealt += w.damageDealt;
          tw.damageTaken += w.damageTaken; tw.healsGiven += w.healsGiven;
        });
        tw.killsPerMinute = r1(tw.zedKills / (tw.duration / 60));
        tw.damagePerSecond = r1(tw.damageDealt / tw.duration);
        if (tw.result === 'wiped') tw.wipe = sampleWipe(tw, players);
        const shares = [int2(20, 45), int2(10, 30), int2(10, 35), int2(5, 25)], all = shares.reduce((a, b) => a + b, 0);
        tw.lanes = ['front', 'right', 'back', 'left'].map((side, k) => ({ side, nearPct: Math.round(100 * shares[k] / all), peak: int2(2, 14), kills: int2(5, 80), pressureSeconds: int2(0, 40) }));
      });
      return {
        version: 2, mod: 'CD Evolved 0.1.0 (sample)', time, map: m.map, cycle,
        difficulty, gameLength, waveReached: reached, victory,
        settingsCode: `cde1/sc=${cycle}/mm=${mm}/cs=8/sp=0.8/wsf=${wsf}`,
        mapShape: sampleShape(m.centers),
        teamWaves, players: out,
        // every sixth run played with dynamic difficulty (#39); made from the waves, so the
        // random stream (and every other sample) stays the same
        dynamicDifficulty: k % 6 === 5 ? sampleDynamic(teamWaves, mm, wsf, k % 12 === 11) : undefined
      };
    }

    function sampleDynamic(teamWaves, mm, wsf, progressive) {
      const steps = [[90, 15], [75, 10], [60, 5], [45, 0], [30, -5], [15, -10], [0, -15]];
      let load = 1, cleared = 0, peak = 1;
      const waves = teamWaves.map(tw => {
        const wiped = tw.result === 'wiped';
        const survival = wiped ? 0 : Math.max(0, 100 - 100 * tw.deaths / Math.max(1, tw.players));
        const zeds = Math.max(0, Math.min(100, 100 - (tw.timeAtMMPct || 0) * 1.5));
        const score = r1(0.5 * survival + 0.3 * zeds + 12);
        const before = load;
        let reason;
        if (tw.boss) reason = 'hold_boss';
        else if (progressive) {
          if (wiped) reason = 'hold_wipe';
          else { cleared++; load = [1, 1.1, 1.2, 1.3, 1.5, 1.7, 2, 2.3, 2.6, 3][Math.min(cleared, 9)]; reason = 'progressive'; }
        } else {
          if (!wiped) cleared++;
          let step = steps.find(x => score >= x[0])[1] / 100;
          if (wiped) step = Math.min(step, 0);
          load = Math.round(Math.min(3, Math.max(0.8, load * (1 + step))) * 100) / 100;
          reason = step > 0 ? 'up' : step < 0 ? 'down' : 'hold';
        }
        peak = Math.max(peak, load);
        const k = before;
        return {
          wave: tw.wave, loop: tw.loop, attempt: tw.attempt, result: tw.result, score, smoothed: score, confidence: 1,
          axes: { zeds: r1(zeds), survival: r1(survival), large: null, spawn: r1(60 + (tw.wave % 3) * 10), supply: null, support: null },
          loadBefore: before, loadAfter: load, step: Math.round(100 * (load / before - 1)), reason,
          mm: Math.round(mm * Math.pow(k, 0.7)), cs: Math.round(8 * Math.pow(k, 0.5)), wsf: Math.round(wsf * Math.pow(k, 1.1)),
          sp: Math.round(0.8 / Math.pow(k, 0.3) * 100) / 100
        };
      });
      return { mode: progressive ? 'progressive' : 'adaptive', source: 'existing', start: 'custom', seed: null, generator: 1,
        endless: false, settingsChanged: false, cleared, peakLoad: peak, waves };
    }

    const matches = [];
    for (let k = 0; k < n; k++) matches.push(makeMatch(k));
    return matches;
  }

  /* The server's /api/boards (CD_StatsWeb.SendBoards) for the sample matches: the cleared
     ones as recorded runs with a made-up challenge score, the latest week's runs as Weekly
     CD runs, and per-cycle stats with made-up ratings */
  function boards(raws) {
    let seed = 1217;
    const rnd = () => ((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648);
    const pts = m => /^(\d{4})\/(\d{2})\/(\d{2})/.exec(m.time);
    const dayOf = m => { const x = pts(m); return x ? Math.floor(Date.UTC(+x[1], +x[2] - 1, +x[3]) / 86400000) : 0; };
    const weekOf = m => Math.floor((dayOf(m) + 3) / 7);
    const setting = (m, k) => { const x = new RegExp('/' + k + '=([^/]*)').exec(m.settingsCode || ''); return x ? x[1] : ''; };
    const day = d => new Date(d * 86400000).toISOString().slice(0, 10);
    const latest = raws.reduce((w, m) => Math.max(w, weekOf(m)), 0);
    const weekly = { cycle: 'asp_v3', mm: 40, wsf: 12, len: 2 };
    const tierOf = v => (v >= 760 ? 'S' : v >= 620 ? 'A' : v >= 480 ? 'B' : v >= 340 ? 'C' : 'D');
    const runs = raws.filter(m => m.victory).map(m => {
      const week = weekOf(m);
      const isWeekly = week >= latest - 3 && rnd() < 0.45;
      const score = Math.round(260 + rnd() * 600 + m.difficulty * 40);
      const waves = m.teamWaves || [];
      const r = {
        when: m.time.replace(' - ', ' ').slice(0, 16).replace(/\//g, '-'), map: m.map, cycle: m.cycle,
        mm: Number(setting(m, 'mm')) || 0, wsf: Number(setting(m, 'wsf')) || 12, diff: m.difficulty, len: m.gameLength, cs: 8,
        players: m.players.length, retries: waves.filter(w => (w.attempt || 1) > 1).length,
        deaths: m.players.reduce((a, p) => a + ((p.totals && p.totals.deaths) || 0), 0),
        waveTime: Math.round(waves.reduce((a, w) => a + (w.duration || 0), 0)),
        score, tier: tierOf(score), weekly: isWeekly ? week : 0,
        team: m.players.map(p => p.name + ' (' + String((p.contribution && p.contribution.perk) || '').replace('KFPerk_', '') + ')').join(', ')
      };
      if (isWeekly) { r.cycle = weekly.cycle; r.mm = weekly.mm; r.wsf = weekly.wsf; r.len = weekly.len; }
      return r;
    });
    const cyc = new Map(), wipes = new Map();
    raws.forEach(m => {
      const k = m.cycle + '|' + m.gameLength;
      const c = cyc.get(k) || { cycle: m.cycle, len: m.gameLength, matches: 0, wins: 0, deaths: 0, playerMatches: 0, ratingSum: 0, ratingCount: 0 };
      c.matches++; if (m.victory) c.wins++;
      c.deaths += m.players.reduce((a, p) => a + ((p.totals && p.totals.deaths) || 0), 0);
      c.playerMatches += m.players.length;
      if (rnd() < 0.5) { c.ratingSum += 2 + Math.floor(rnd() * 4); c.ratingCount++; }
      cyc.set(k, c);
      (m.teamWaves || []).filter(w => w.result === 'wiped').forEach(w => {
        const wk = k + '|' + w.wave;
        const x = wipes.get(wk) || { cycle: m.cycle, len: m.gameLength, wave: w.wave, wipes: 0 };
        x.wipes++;
        wipes.set(wk, x);
      });
    });
    return { week: latest, weekFrom: day(latest * 7 - 3), weekTo: day(latest * 7 + 3), weekly, runs,
      cycles: Array.from(cyc.values()), wipes: Array.from(wipes.values()) };
  }

  /* A made-up replay (#38) for a sample match: the team holds near a spot on the map's
     floor, zeds come in from the far floor and close in, large zeds now and then. Its own
     random stream, seeded from the match, so the matches themselves stay the same. */
  function replay(raw) {
    let seed = 0;
    String(raw.time || '').split('').forEach(c => { seed = (seed * 31 + c.charCodeAt(0)) % 2147483647; });
    seed = seed || 7;
    const rnd = () => ((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648);
    const SC = 50;
    const q = v => Math.round(v / SC);
    const types = [['Clot', 'trash'], ['Gorefast', 'trash'], ['Crawler', 'trash'], ['Stalker', 'trash'], ['Bloat', 'medium'],
      ['Husk', 'medium'], ['Siren', 'medium'], ['Scrake', 'large'], ['Fleshpound', 'large'], ['Quarter Pound', 'large']];
    const pts = (raw.mapShape && raw.mapShape.points) || [[0, 0]];
    const players = (raw.players || []).map(p => ({ name: p.name, steamId: p.steamId }));
    const waves = (raw.teamWaves || []).map((tw, index) => {
      const dur = Math.max(20, Math.min(240, Math.round(tw.duration || 60)));
      const home = pts[Math.floor(rnd() * pts.length)];
      const wiped = tw.result === 'wiped';
      const ps = players.map((p, i) => ({ i, x: home[0] + (rnd() - 0.5) * 500, y: home[1] + (rnd() - 0.5) * 500, yaw: rnd() * 360, hp: 100, armor: 100, dead: -1 }));
      const order = ps.map((p, i) => i);
      if (wiped) order.forEach((i, k) => { ps[i].dead = Math.round(dur * (0.55 + 0.4 * (k + 1) / order.length)); });
      let nextId = 1;
      const zeds = [];
      const frames = [], events = [];
      let zt = -1;
      for (let t = 0; t <= dur; t++) {
        // new zeds from a far point of the floor
        const want = Math.min(32, 6 + t / 3);
        while (zeds.length < want && rnd() < 0.7) {
          const from = pts[Math.floor(rnd() * pts.length)];
          const r = rnd();
          const ty = r < 0.06 ? 7 + Math.floor(rnd() * 3) : r < 0.2 ? 4 + Math.floor(rnd() * 3) : Math.floor(rnd() * 4);
          zeds.push({ id: nextId++, type: ty, x: from[0], y: from[1], hp: 100, rage: false });
        }
        const alive = ps.filter(p => p.dead < 0 || p.dead > t);
        const cx = alive.length ? alive.reduce((a, p) => a + p.x, 0) / alive.length : home[0];
        const cy = alive.length ? alive.reduce((a, p) => a + p.y, 0) / alive.length : home[1];
        zeds.forEach(z => {
          const dx = cx - z.x, dy = cy - z.y, d = Math.hypot(dx, dy) || 1;
          const sp = (types[z.type][1] === 'large' ? 160 : 260) * (z.rage ? 2 : 1) * (0.7 + rnd() * 0.6);
          const step = Math.min(sp, Math.max(0, d - 120));
          z.x += dx / d * step + (rnd() - 0.5) * 60;
          z.y += dy / d * step + (rnd() - 0.5) * 60;
          if (types[z.type][1] === 'large') { z.hp = Math.max(0, z.hp - rnd() * 9); if (!z.rage && z.hp < 60 && rnd() < 0.2) z.rage = true; }
        });
        // the team kills what came close; a large zed dies when its health runs out
        for (let k = zeds.length - 1; k >= 0; k--) {
          const z = zeds[k], big = types[z.type][1] === 'large';
          const close = Math.hypot(cx - z.x, cy - z.y) < 450;
          if ((big && z.hp <= 0) || (!big && close && rnd() < (wiped && t > dur * 0.6 ? 0.25 : 0.55))) {
            if (big) events.push([t, 'large', z.type, z.id]);
            zeds.splice(k, 1);
          }
        }
        ps.forEach(p => {
          if (p.dead === t) events.push([t, 'death', p.i, ['Scrake', 'Fleshpound', 'Gorefast', 'Crawler'][Math.floor(rnd() * 4)]]);
          if (p.dead >= 0 && p.dead <= t) return;
          p.x += (rnd() - 0.5) * 90 + (home[0] - p.x) * 0.05;
          p.y += (rnd() - 0.5) * 90 + (home[1] - p.y) * 0.05;
          p.yaw = (p.yaw + (rnd() - 0.5) * 70 + 360) % 360;
          if (p.dead >= 0) { p.hp = Math.max(1, Math.round(100 * (p.dead - t) / (p.dead + 1))); p.armor = Math.max(0, p.armor - 4); }
          else p.hp = Math.max(30, Math.min(100, p.hp + Math.round((rnd() - 0.5) * 20)));
        });
        if (zt < 0 && rnd() < 0.04) { zt = t; events.push([t, 'zt']); }
        else if (zt >= 0 && t - zt >= 3 + Math.floor(rnd() * 4)) { zt = -1; events.push([t, 'zte']); }
        const P = [], Z = [], L = [];
        ps.forEach(p => { if (p.dead < 0 || p.dead > t) P.push(p.i, q(p.x), q(p.y), Math.round(p.yaw), p.hp, p.armor); });
        zeds.forEach(z => {
          if (types[z.type][1] === 'large') L.push(z.id, z.type, q(z.x), q(z.y), Math.round(z.hp), z.rage ? 1 : 0);
          else Z.push(z.id, z.type, q(z.x), q(z.y));
        });
        frames.push([t, P, Z, L]);
      }
      return { teamWave: index, result: tw.result, events, frames };
    });
    return { kind: 'cdevolved-replay', version: 1, time: raw.time, map: raw.map, cycle: raw.cycle, scale: SC, step: 1,
      types: types.map(([name, size]) => ({ name, size })), players, waves };
  }

  /* The same match an hour earlier and a little faster or slower in each wave, for the ghost comparison (#75) */
  function rematch(raw) {
    const c = JSON.parse(JSON.stringify(raw));
    const m = /^(\d{4})\/(\d+)\/(\d+)\D+(\d+):(\d+):(\d+)/.exec(raw.time);
    const d = new Date(+m[1], +m[2] - 1, +m[3], +m[4] - 1, +m[5], +m[6]);
    const p2 = v => String(v).padStart(2, '0');
    c.time = d.getFullYear() + '/' + p2(d.getMonth() + 1) + '/' + p2(d.getDate()) + ' - ' + p2(d.getHours()) + ':' + p2(d.getMinutes()) + ':' + p2(d.getSeconds());
    c.teamWaves.forEach((w, i) => { w.duration = Math.round(w.duration * (0.9 + ((i * 7) % 5) * 0.06) * 10) / 10; });
    return c;
  }

  return { generate, boards, replay, rematch, ROSTER };
}));
