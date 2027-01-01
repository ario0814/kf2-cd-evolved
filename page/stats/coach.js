/* CD Evolved stats - Personal Coach (ROADMAP #69).
   Fixed rules over one player's recent matches with one perk: up to three things
   to work on, each with the numbers behind it, a practice for the Training mode
   (!cdtrain) and what to look at next time. No AI and nothing sent anywhere: the
   same matches always give the same advice. What has too few matches is listed
   as "not judged", never guessed. No DOM here, so the node tests can load it. */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.CDStatsCoach = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const RECENT = 20;      // matches looked at
  const NEED = 5;         // matches needed for a rule
  const NEWEST = 5;       // the newest matches, compared with the player's own older ones
  const LOW = 0.85;       // contribution index below this: 1.00 is what the perk usually does
  const DROP = 0.9;       // accuracy and headshots: below 90% of the player's own older matches
  const AMMO_DROP = 0.85;

  // a hit is not aimed the same way with these: no accuracy or headshot advice
  const NO_AIM = ['KFPerk_Berserker', 'KFPerk_Firebug', 'KFPerk_Demolitionist'];
  const HEADSHOT = ['KFPerk_Commando', 'KFPerk_Sharpshooter', 'KFPerk_Gunslinger', 'KFPerk_SWAT'];

  // damage sources as the match files name them -> the code !cdtrain takes
  const CODES = {
    cyst: 'cy', clot: 'cy', slasher: 'cs', alphaclot: 'al', alpha: 'al', gorefast: 'gf', gorefiend: 'gf', crawler: 'cr',
    stalker: 'st', bloat: 'bl', husk: 'hu', siren: 'si', scrake: 'sc', fleshpound: 'fp', minifleshpound: 'qp',
    quarterpound: 'qp', trapper: 'tr', boomer: 'bo', blaster: 'ba'
  };
  const LARGE = ['sc', 'fp', 'qp'];

  const mean = a => (a.length ? a.reduce((s, v) => s + v, 0) / a.length : null);
  const sum = (a, f) => a.reduce((s, x) => s + (Number(f(x)) || 0), 0);
  const isNum = v => typeof v === 'number' && isFinite(v);

  function codeOf(source) {
    return CODES[String(source || '').toLowerCase().replace(/[^a-z]/g, '')] || '';
  }

  /* Real Classic play only: practice, cheats and other families change what the numbers mean */
  function counts(m) {
    if (m.lite) return false;   // only its totals are known
    if (m.family && m.family !== 'classic') return false;
    const r = (m.ranking && Array.isArray(m.ranking.reasons)) ? m.ranking.reasons : [];
    return !r.some(x => /practice|cheat/i.test(x));
  }

  /* entries: [{match, p}] newest first (CDStatsModel.aggregatePlayers) */
  function perksOf(entries) {
    const n = new Map();
    entries.filter(e => counts(e.match) && e.p.perk).forEach(e => n.set(e.p.perk, (n.get(e.p.perk) || 0) + 1));
    return Array.from(n, ([perk, count]) => ({ perk, count })).sort((a, b) => b.count - a.count);
  }

  function coach(entries, wanted) {
    const perks = perksOf(entries);
    const perk = perks.some(x => x.perk === wanted) ? wanted : (perks.length ? perks[0].perk : '');
    const set = entries.filter(e => perk && e.p.perk === perk && counts(e.match)).slice(0, RECENT);
    const out = { perk, perks, set, need: NEED, items: [], missing: [] };
    const missing = (key, have, need) => out.missing.push({ key, have, need });
    const add = (key, score, practice, vars) => out.items.push({ key, score, practice, vars });

    // large zeds: only the matches that had some to kill
    const withLarge = set.filter(e => e.p.contribution && isNum(e.p.contribution.large) && sum(e.match.teamWaves, w => w.largeKills) > 0);
    if (withLarge.length < NEED) missing('Large', withLarge.length, NEED);
    else {
      const v = mean(withLarge.map(e => e.p.contribution.large));
      const z = withLarge.reduce((a, e) => a.concat(e.p.largeZeds), []);
      const kills = sum(z, x => x.kills);
      if (v < LOW) add('Large', 1 - v, 'sc+fp 2 15', { n: withLarge.length, v, calm: kills > 0 ? sum(z, x => x.killedUnraged) / kills : null });
    }

    // staying alive, and what hurts the most
    const alive = set.filter(e => e.p.contribution && isNum(e.p.contribution.survival));
    const hurt = new Map();
    let hurtAll = 0;
    const withHurt = set.filter(e => e.p.taken.length);
    withHurt.forEach(e => e.p.taken.forEach(x => {
      const d = (Number(x.health) || 0) + (Number(x.armor) || 0), c = codeOf(x.source);
      hurtAll += d;
      if (c) { const r = hurt.get(c) || { code: c, source: x.source, d: 0 }; r.d += d; hurt.set(c, r); }
    }));
    const top = Array.from(hurt.values()).sort((a, b) => b.d - a.d)[0];
    const share = top && hurtAll > 0 ? top.d / hurtAll : 0;
    const against = top ? top.code + (LARGE.includes(top.code) ? ' 1 10' : ' 3 15') : 'cr+gf+cy 8 10';
    let low = false;
    if (alive.length < NEED) missing('Survival', alive.length, NEED);
    else {
      const v = mean(alive.map(e => e.p.contribution.survival));
      low = v < LOW;
      if (low) add('Survival', 1 - v, against, { n: alive.length, v, deaths: sum(alive, e => e.p.deaths) / alive.length, source: top ? top.source : '', share });
    }
    if (withHurt.length < NEED) missing('Source', withHurt.length, NEED);
    else if (!low && share >= 0.35) add('Source', share / 2, against, { n: withHurt.length, source: top.source, share });

    // against the player's own older matches of the same difficulty
    const diff = set.length ? set[0].match.difficulty : 0;
    const same = set.filter(e => e.match.difficulty === diff);
    const own = (key, list, part, whole, drop, practice) => {
      const ok = list.filter(e => whole(e) > 0);
      if (ok.length < NEWEST + NEED) { missing(key, ok.length, NEWEST + NEED); return; }
      const a = ok.slice(0, NEWEST), b = ok.slice(NEWEST);
      const now = sum(a, part) / sum(a, whole), before = sum(b, part) / sum(b, whole);
      if (now < before * drop) add(key, 1 - now / before, practice, { n: a.length, m: b.length, now, before });
    };
    if (perk && !NO_AIM.includes(perk)) own('Accuracy', same, e => e.p.shotsHit, e => e.p.shotsFired, DROP, 'cy+gf+cr 8 15');
    if (HEADSHOT.includes(perk)) {
      own('Headshots', same, e => e.p.headshots, e => e.p.shotsHit, DROP,
        perk === 'KFPerk_Sharpshooter' || perk === 'KFPerk_Gunslinger' ? 'sc 1 20' : 'gf 6 15');
    }
    // damage per round of the weapon used the most lately
    const used = new Map();
    same.slice(0, NEWEST).forEach(e => e.p.weapons.forEach(w => { if (w.ammoUsed > 0) used.set(w.weapon, (used.get(w.weapon) || 0) + (Number(w.damage) || 0)); }));
    const gun = Array.from(used).sort((a, b) => b[1] - a[1])[0];
    if (perk && perk !== 'KFPerk_Berserker') {
      const rec = e => (gun && e.p.weapons.find(w => w.weapon === gun[0])) || {};
      const before = out.items.length;
      own('Ammo', same, e => rec(e).damage, e => rec(e).ammoUsed, AMMO_DROP, 'sc+fp 2 15');
      if (out.items.length > before) out.items[before].vars.weapon = gun[0];
    }

    // the wave the player falls in the most, in matches of the same length
    const len = set.length ? set[0].match.gameLength : 0;
    const sameLen = set.filter(e => e.match.gameLength === len && e.match.totalWaves);
    if (sameLen.length < NEED) missing('Wave', sameLen.length, NEED);
    else {
      const at = new Map();
      let all = 0;
      sameLen.forEach(e => e.p.waves.forEach(w => {
        const d = Number(w.deaths) || 0;
        if (!d) return;
        all += d;
        if (w.wave <= e.match.totalWaves) at.set(w.wave, (at.get(w.wave) || 0) + d);
      }));
      const worst = Array.from(at).sort((a, b) => b[1] - a[1] || a[0] - b[0])[0];
      if (worst && worst[1] >= 3 && worst[1] / all >= 0.4) add('Wave', worst[1] / all / 2, 'wave ' + worst[0], { n: sameLen.length, wave: worst[0], deaths: worst[1], all });
    }

    out.items.sort((a, b) => b.score - a.score);
    out.items = out.items.slice(0, 3);
    return out;
  }

  /* The wipes of these matches that can be played again in Training (#70), newest first */
  function scenes(entries, max) {
    const out = [];
    entries.forEach(e => e.match.teamWaves.slice().reverse().forEach(w => {
      if (w.wipe && w.wipe.scene && w.wipe.scene.id) out.push({ match: e.match, wave: w, scene: w.wipe.scene });
    }));
    return out.slice(0, max || 3);
  }

  return { coach, scenes, codeOf, counts, NEED, RECENT };
});
