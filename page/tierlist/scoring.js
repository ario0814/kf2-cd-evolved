/**
 * CD Evolved - spawn cycle difficulty scoring (ROADMAP #25, design 1/3/4).
 *
 * Works both in Node (require) and in the browser (window.CDTier).
 * Everything that decides a score lives in CONFIG below: the baseline
 * condition, the metric weights, the normalisation anchors, the tier
 * boundaries and the tag thresholds. docs/TIERLIST.md explains the reasons.
 *
 * Model in one paragraph:
 *   For every wave, the squad list is repeated in order until the wave size
 *   (KF2 formula, WSF instead of player count) is reached, the last group cut
 *   short - the same thing CD's spawn manager and the existing analyzer do.
 *   That gives the exact spawn order. Ratios (Large %, Medium %, Albino %...)
 *   come from the counts. "Peak density" assumes the map is kept full (MM
 *   zeds alive) and zeds die in the order they spawned, so the zeds alive at
 *   any moment are a window of MM consecutive spawns; the largest number of
 *   Large in any such window is the most Large that can be alive at once.
 *   "Burst" is the same with a window of CS (one cohort spawns at once).
 */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory();
  } else {
    root.CDTier = factory();
  }
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  // ---------------------------------------------------------------------
  // CONFIG - the one place to tune the scoring
  // ---------------------------------------------------------------------
  const CONFIG = {
    version: 1,

    // Baseline condition every published score/tier is computed with.
    // 6-player HoE Long as commonly played on CD servers: WSF 12 (wave size of
    // 12 players), MaxMonsters 32, CohortSize 6. Short-only cycles use Short.
    baseline: { gameLength: 'long', difficulty: 3, wsf: 12, mm: 32, cs: 6 },

    // Alternative conditions offered on the web page.
    presets: [
      { id: 'light', label: 'Light (WSF6 / MM24 / CS4)', cond: { gameLength: 'long', difficulty: 3, wsf: 6, mm: 24, cs: 4 } },
      { id: 'standard', label: 'Standard (WSF12 / MM32 / CS6)', cond: { gameLength: 'long', difficulty: 3, wsf: 12, mm: 32, cs: 6 } },
      { id: 'high', label: 'High (WSF12 / MM48 / CS8)', cond: { gameLength: 'long', difficulty: 3, wsf: 12, mm: 48, cs: 8 } },
      { id: 'max', label: 'Max (WSF32 / MM64 / CS12)', cond: { gameLength: 'long', difficulty: 3, wsf: 32, mm: 64, cs: 12 } },
    ],

    // Score = 100 * sum(weight * (value - lo) / (hi - lo)).
    // lo/hi are fixed anchors (roughly the 5th/95th percentile of the 79
    // game cycles at the baseline, rounded), so adding a cycle never moves the
    // others and a score of ~0 / ~100 means "as light / as heavy as the
    // lightest / heaviest cycles we ship". Values are not clamped.
    // Most metrics are ratios and do not depend on WSF; the two density
    // metrics are divided by the baseline MM / CS, so they grow with MM / CS.
    metrics: {
      largePct:      { weight: 0.14, lo: 2.0,  hi: 22.0,  label: 'Large率', why: '全Zedに占める SC・FP・QP の割合。時間・弾薬・事故の主な原因になる。' },
      finalLargePct: { weight: 0.14, lo: 5.0,  hi: 30.0, label: '最終Wave Large率', why: '最終Waveの Large の割合。Wiki の分類が最初に見る指標で、終盤の山の高さを表す。' },
      peakDensity:   { weight: 0.16, lo: 0.10, hi: 0.50, label: 'ピークLarge', why: '同時に存在しうる Large の最大数（MM 体の窓）÷ 基準MM(32)。最悪のWaveとWave平均の中間をとる。MM を上げると増える。' },
      fpPct:         { weight: 0.11, lo: 0.5,  hi: 10.0, label: 'FP圧', why: 'FP + 0.5×QP の割合。レイジ湧きは +0.5。レイジ対応に専任が要る。' },
      scPct:         { weight: 0.05, lo: 1.5,  hi: 15.0, label: 'SC率', why: 'Large率に上乗せする SC の割合。倒すのに時間がかかり、誤射で事故になりやすい。' },
      earlyLargePct: { weight: 0.10, lo: 0.0,  hi: 11.0, label: '序盤Large率', why: '序盤（全Waveの約3割）の Large の割合。装備がそろう前の負担。' },
      mediumPct:     { weight: 0.10, lo: 8.0,  hi: 18.0, label: 'Medium率', why: 'Husk・Siren・Bloat・EDAR の割合。遠距離攻撃と叫びで陣形が崩れる。' },
      albinoPct:     { weight: 0.08, lo: 0.0,  hi: 20.0, label: 'Albino率', why: 'Rioter・Gorefiend・Elite Crawler の割合。硬く速い雑魚。' },
      avgSquad:      { weight: 0.06, lo: 1.5,  hi: 6.0,  label: '平均スクワッド', why: 'スクワッドが大きいほど、まとまって押し寄せる。' },
      burstDensity:  { weight: 0.06, lo: 0.30, hi: 0.90, label: 'CS内Large', why: '1回の湧き（CS 体）に入る Large の最大数のWave平均 ÷ 基準CS(6)。大型が同時に来る度合い。' },
    },
    peakBlend: 0.5, // peakDensity = blend * worst wave + (1 - blend) * wave average
    fpWeights: { FP: 1.0, QP: 0.5, ragedExtra: 0.5 },

    // Tier from score (S = hardest). Lower bound inclusive. Round numbers
    // chosen at the baseline so that the 79 cycles spread 11/20/16/18/14 and
    // the fewest cycles fall outside the wiki classification (wiki.json):
    // 7 cycles one tier off, none further (aio_v2, a gimmick, aside).
    tiers: [
      { id: 'S', min: 80, label: '極' },
      { id: 'A', min: 60, label: 'エリート' },
      { id: 'B', min: 50, label: '上級' },
      { id: 'C', min: 35, label: '中級' },
      { id: 'D', min: -Infinity, label: '初心者' },
    ],

    // Tags. ids are stable (for the game side / localisation keys); labels
    // are for the web page. Thresholds sit near the 80th percentile of the
    // baseline metrics, so a tag marks roughly the top fifth for that trait.
    tags: [
      { id: 'husk',        label: 'Husk多め',   test: (m) => m.huskPct >= 5.5 },
      { id: 'siren',       label: 'Siren多め',  test: (m) => m.sirenPct >= 6.0 },
      { id: 'bloat',       label: 'Bloat多め',  test: (m) => m.bloatPct >= 5.5 },
      { id: 'edar',        label: 'EDARあり',   test: (m) => m.edarPct > 0 },
      { id: 'fp_heavy',    label: 'FP重',       test: (m) => m.fpPct >= 8.0 },
      { id: 'sc_heavy',    label: 'SC重',       test: (m) => m.scPct >= 11.0 },
      { id: 'qp',          label: 'QPあり',     test: (m) => m.qpCount > 0 },
      { id: 'raged',       label: 'レイジ湧き', test: (m) => m.ragedCount > 0 },
      { id: 'albino',      label: 'Albino多め', test: (m) => m.albinoPct >= 16.0 },
      { id: 'early_large', label: '序盤から大型', test: (m) => m.earlyLargePct >= 8.0 },
      { id: 'big_squads',  label: '大型スクワッド', test: (m) => m.avgSquad >= 5.5 },
      { id: 'short',       label: 'Short',      test: (m, c) => c.shortOnly },
      // Set by hand in overrides.json (play style, not countable):
      { id: 'run',         label: 'ラン前提',   test: () => false },
    ],
  };

  // ---------------------------------------------------------------------
  // Zed codes - mirrors CDEvolved/Classes/CD_ZedNameUtils.uc (ZedInfoArray):
  // exact names, or a prefix of `range` at least `min` characters long.
  // Checked in the same order as the game.
  // ---------------------------------------------------------------------
  const ZED_TABLE = [
    { key: 'CY', names: ['CLOTC', 'CC'], range: 'CYST', min: 2, cat: 'Trash' },
    { key: 'HC', names: ['CLOTH', 'HC', 'CH'], cat: 'Trash' },
    { key: 'SL', names: ['CLOTS', 'CS'], range: 'SLASHER', min: 2, cat: 'Trash' },
    { key: 'BL', names: [], range: 'BLOAT', min: 1, cat: 'Medium' },
    { key: 'SI', names: [], range: 'SIREN', min: 2, cat: 'Medium' },
    { key: 'SC', names: [], range: 'SCRAKE', min: 2, cat: 'Large' },
    { key: 'AL', names: ['CLOTA', 'CA'], range: 'ALPHA', min: 2, cat: 'Trash', special: 'albino' },
    { key: 'GF', names: ['G', 'GF'], range: 'GOREFAST', min: 1, cat: 'Trash', special: 'albino' },
    { key: 'ST', names: [], range: 'STALKER', min: 2, cat: 'Trash', special: 'edar' },
    { key: 'CR', names: [], range: 'CRAWLER', min: 2, cat: 'Trash', special: 'albino' },
    { key: 'HU', names: [], range: 'HUSK', min: 1, cat: 'Medium', special: 'edar' },
    { key: 'FP', names: ['FP'], range: 'FLESHPOUND', min: 1, cat: 'Large', ragable: true },
    { key: 'QP', names: ['MF', 'MFP', 'QP'], range: 'MINIFLESHPOUND', min: 2, cat: 'Large', ragable: true },
    { key: 'DE', names: ['TR', 'TRAPPER', 'DE'], range: 'DAREMP', min: 4, cat: 'Medium' },
    { key: 'DR', names: ['BO', 'BOOMER', 'DR'], range: 'DARROCKET', min: 4, cat: 'Medium' },
    { key: 'DL', names: ['BA', 'BLASTER', 'DL'], range: 'DARLASER', min: 4, cat: 'Medium' },
    { key: 'AS', names: ['AS', 'POO'], range: 'ABOMINATIONSPAWN', min: 2, cat: 'Trash' },
  ];
  const EDAR_KEYS = new Set(['DE', 'DR', 'DL', 'EDAR']);

  const codeCache = new Map();
  function resolveZedCode(code) {
    const up = code.toUpperCase();
    if (codeCache.has(up)) return codeCache.get(up);
    let hit = null;
    for (const z of ZED_TABLE) {
      if (z.names.includes(up) || (z.range && up.length >= z.min && z.range.startsWith(up))) {
        hit = z;
        break;
      }
    }
    codeCache.set(up, hit);
    return hit;
  }

  /**
   * "3GF*" -> { n: 3, key: 'GF', cat: 'Trash', albino: true, raged: false }
   * ST* / HU* are EDARs in CD (random type), counted as key 'EDAR', Medium.
   */
  function parseGroup(group) {
    const m = /^(\d+)([A-Za-z]+)([*!]*)$/.exec(group.trim());
    if (!m) throw new Error(`Cannot parse spawn group "${group}"`);
    const z = resolveZedCode(m[2]);
    if (!z) throw new Error(`Unknown zed code "${m[2]}" in "${group}"`);
    const isSpecial = m[3].includes('*');
    const raged = m[3].includes('!') && !!z.ragable;
    let key = z.key;
    let cat = z.cat;
    let albino = false;
    if (isSpecial && z.special === 'albino') albino = true;
    if (isSpecial && z.special === 'edar') { key = 'EDAR'; cat = 'Medium'; }
    return { n: parseInt(m[1], 10), key, cat, albino, raged };
  }

  function parseSquads(waveDef) {
    // Empty pieces are dropped, like the game's SplitString(..., true).
    return waveDef.split(',')
      .map((sq) => sq.split('_').filter((g) => g.trim() !== '').map(parseGroup))
      .filter((sq) => sq.length > 0);
  }

  // ---------------------------------------------------------------------
  // Wave sizes and game length (same as the game and page/utils.js)
  // ---------------------------------------------------------------------
  const LENGTH_IDX = { short: 0, medium: 1, long: 2 };
  const BASE_NUM = [
    [25, 32, 35, 42],
    [25, 28, 32, 32, 35, 40, 42],
    [25, 28, 32, 32, 35, 35, 35, 40, 42, 42],
  ];
  const WS_MULTI = [1.0, 2.0, 2.75, 3.5, 4.0, 4.5];
  const DIFF_MOD = [0.85, 1.0, 1.3, 1.7];

  /**
   * Wave size multiplier for a player count / WSF, as the game computes it
   * (KFGameDifficultyInfo.GetNumPlayersModifier): above 6 it is
   * Lerp(4.5, 10, (wsf - 6) / 26), in 32-bit floats. (The old analyzers used
   * 4.5 + (wsf - 6) * 0.211718, which is slightly too large.)
   */
  function waveSizeMulti(wsf) {
    const f = Math.fround;
    if (wsf <= 6) return WS_MULTI[Math.max(1, wsf) - 1];
    const alpha = f((wsf - 6) / 26);
    return f(4.5 + f(alpha * 5.5));
  }

  /** Zeds in a wave: int(MaxAI * players mod * difficulty mod) in 32-bit floats, like the game. */
  function waveSize(waveIdx, lengthIdx, difficulty, wsf) {
    const f = Math.fround;
    return Math.floor(f(f(BASE_NUM[lengthIdx][waveIdx] * waveSizeMulti(wsf)) * f(DIFF_MOD[difficulty])));
  }

  /** Long (10) defs -> the waves the game uses for a game length. Never mutates. */
  function defsForLength(defs, gameLength) {
    if (gameLength === 'long') return defs.length === 10 ? defs.slice() : null;
    if (gameLength === 'medium') {
      if (defs.length === 7) return defs.slice();
      return defs.length === 10 ? [0, 1, 3, 5, 6, 8, 9].map((i) => defs[i]) : null;
    }
    if (defs.length === 4) return defs.slice();
    if (defs.length === 7) return [0, 2, 4, 6].map((i) => defs[i]);
    return defs.length === 10 ? [0, 3, 6, 9].map((i) => defs[i]) : null;
  }

  const EARLY_WAVES = { 4: 1, 7: 2, 10: 3 };

  // ---------------------------------------------------------------------
  // Analysis
  // ---------------------------------------------------------------------
  function maxWindowSum(flags, len, win) {
    if (len === 0) return 0;
    const w = Math.max(1, Math.min(win, len));
    let sum = 0;
    for (let i = 0; i < w; i++) sum += flags[i];
    let best = sum;
    for (let i = w; i < len; i++) {
      sum += flags[i] - flags[i - w];
      if (sum > best) best = sum;
    }
    return best;
  }

  /** Expand one wave in spawn order and count it. */
  function analyzeWave(squads, size, mm, cs) {
    const counts = {};
    const cat = { Trash: 0, Medium: 0, Large: 0 };
    let albino = 0, raged = 0, spawned = 0;
    const large = new Uint8Array(size);
    if (squads.length === 0 || size <= 0) {
      return { size: 0, counts, cat, albino, raged, peakLarge: 0, burstLarge: 0 };
    }
    outer: while (true) {
      for (const squad of squads) {
        for (const g of squad) {
          const n = Math.min(g.n, size - spawned);
          if (n <= 0) continue;
          counts[g.key] = (counts[g.key] || 0) + n;
          cat[g.cat] += n;
          if (g.albino) albino += n;
          if (g.raged) raged += n;
          if (g.cat === 'Large') large.fill(1, spawned, spawned + n);
          spawned += n;
          if (spawned >= size) break outer;
        }
      }
    }
    return {
      size, counts, cat, albino, raged,
      peakLarge: maxWindowSum(large, size, mm),
      burstLarge: maxWindowSum(large, size, cs),
    };
  }

  function normalizeCond(cond) {
    const c = Object.assign({}, CONFIG.baseline, cond || {});
    c.wsf = Math.max(1, Math.round(+c.wsf));
    c.mm = Math.max(1, Math.round(+c.mm));
    c.cs = Math.max(1, Math.round(+c.cs));
    c.difficulty = Math.min(3, Math.max(0, Math.round(+c.difficulty)));
    if (!(c.gameLength in LENGTH_IDX)) c.gameLength = 'long';
    return c;
  }

  /**
   * Raw metrics of one cycle under a condition.
   * @param {string[]} defs wave definitions (10 for Long cycles, 4 for Short-only)
   */
  function analyzeCycle(defs, cond) {
    const c = normalizeCond(cond);
    const shortOnly = defs.length === 4;
    const gameLength = shortOnly ? 'short' : c.gameLength;
    const waveDefs = defsForLength(defs, gameLength);
    if (!waveDefs) throw new Error(`Cycle has ${defs.length} waves; cannot play ${gameLength}`);
    const lengthIdx = LENGTH_IDX[gameLength];

    const totals = { counts: {}, cat: { Trash: 0, Medium: 0, Large: 0 }, albino: 0, raged: 0, size: 0 };
    const waves = [];
    let squadCount = 0, squadZeds = 0;
    const early = EARLY_WAVES[waveDefs.length];
    let earlyLarge = 0, earlySize = 0;

    waveDefs.forEach((def, i) => {
      const squads = parseSquads(def);
      for (const sq of squads) {
        squadCount++;
        for (const g of sq) squadZeds += g.n;
      }
      const w = analyzeWave(squads, waveSize(i, lengthIdx, c.difficulty, c.wsf), c.mm, c.cs);
      waves.push({
        size: w.size,
        large: w.cat.Large,
        medium: w.cat.Medium,
        sc: w.counts.SC || 0,
        fp: w.counts.FP || 0,
        qp: w.counts.QP || 0,
        albino: w.albino,
        peakLarge: w.peakLarge,
        burstLarge: w.burstLarge,
      });
      totals.size += w.size;
      totals.albino += w.albino;
      totals.raged += w.raged;
      for (const k in w.cat) totals.cat[k] += w.cat[k];
      for (const k in w.counts) totals.counts[k] = (totals.counts[k] || 0) + w.counts[k];
      if (i < early) { earlyLarge += w.cat.Large; earlySize += w.size; }
    });

    const T = totals.size || 1;
    const pct = (x) => (100 * x) / T;
    const k = (key) => totals.counts[key] || 0;
    const fw = CONFIG.fpWeights;
    const peaks = waves.map((w) => w.peakLarge);
    const bursts = waves.map((w) => w.burstLarge);
    const peakMax = Math.max(...peaks);
    const peakAvg = peaks.reduce((a, b) => a + b, 0) / peaks.length;
    const burstMax = Math.max(...bursts);
    const burstAvg = bursts.reduce((a, b) => a + b, 0) / bursts.length;
    // Divide by the baseline MM / CS, not the current ones: the score should
    // rise when more Large can be alive at once (higher MM), so conditions can
    // be compared. At the baseline this is the share of MM / CS.
    const mmRef = CONFIG.baseline.mm;
    const csRef = CONFIG.baseline.cs;

    return {
      cond: Object.assign({}, c, { gameLength }),
      shortOnly,
      waveCount: waveDefs.length,
      totalZeds: totals.size,
      counts: totals.counts,
      waves,
      large: totals.cat.Large,
      sc: k('SC'),
      fp: k('FP'),
      qpCount: k('QP'),
      ragedCount: totals.raged,
      largePct: pct(totals.cat.Large),
      largePctMaxWave: Math.max(...waves.map((w) => (w.size ? (100 * w.large) / w.size : 0))),
      finalLargePct: waves[waves.length - 1].size ? (100 * waves[waves.length - 1].large) / waves[waves.length - 1].size : 0,
      scPct: pct(k('SC')),
      fpPct: pct(fw.FP * k('FP') + fw.QP * k('QP') + fw.ragedExtra * totals.raged),
      mediumPct: pct(totals.cat.Medium),
      albinoPct: pct(totals.albino),
      huskPct: pct(k('HU')),
      sirenPct: pct(k('SI')),
      bloatPct: pct(k('BL')),
      edarPct: pct(k('DE') + k('DR') + k('DL') + k('EDAR')),
      earlyLarge,
      earlyLargePct: earlySize ? (100 * earlyLarge) / earlySize : 0,
      avgSquad: squadCount ? squadZeds / squadCount : 0,
      peakLarge: peakMax,
      peakLargeAvg: peakAvg,
      peakDensity: (CONFIG.peakBlend * peakMax + (1 - CONFIG.peakBlend) * peakAvg) / mmRef,
      burstLarge: burstMax,
      // The worst cohort is a full CS of Large in most cycles, so only the
      // wave average separates them.
      burstDensity: burstAvg / csRef,
    };
  }

  /** Weighted score; also returns each metric's contribution (points). */
  function scoreMetrics(m) {
    let score = 0;
    const parts = {};
    for (const [name, def] of Object.entries(CONFIG.metrics)) {
      const p = (100 * def.weight * (m[name] - def.lo)) / (def.hi - def.lo);
      parts[name] = p;
      score += p;
    }
    return { score, parts };
  }

  function tierFor(score) {
    return CONFIG.tiers.find((t) => score >= t.min).id;
  }

  function tagsFor(m, ctx) {
    return CONFIG.tags.filter((t) => t.test(m, ctx)).map((t) => t.id);
  }

  /**
   * Score, tier and tags for one cycle. `override` comes from overrides.json:
   * { tier?, addTags?, removeTags?, note? }. The automatic tier is kept as
   * autoTier so overrides stay visible.
   */
  function evaluate(name, defs, cond, override) {
    const metrics = analyzeCycle(defs, cond);
    const { score: raw, parts } = scoreMetrics(metrics);
    const score = Math.round(raw * 10) / 10; // tier from the score people see
    const autoTier = tierFor(score);
    let tags = tagsFor(metrics, { shortOnly: metrics.shortOnly });
    const o = override || {};
    if (o.removeTags) tags = tags.filter((t) => !o.removeTags.includes(t));
    if (o.addTags) for (const t of o.addTags) if (!tags.includes(t)) tags.push(t);
    return {
      name,
      score,
      autoTier,
      tier: o.tier || autoTier,
      overridden: !!o.tier,
      note: o.note || '',
      tags,
      parts,
      metrics,
    };
  }

  /** Evaluate all cycles and add rank (1 = hardest). */
  function evaluateAll(cycles, cond, overrides) {
    const ov = (overrides && overrides.cycles) || {};
    const list = Object.keys(cycles).map((name) => evaluate(name, cycles[name].defs || cycles[name], cond, ov[name]));
    list.sort((a, b) => b.score - a.score || a.name.localeCompare(b.name));
    list.forEach((r, i) => { r.rank = i + 1; });
    return list;
  }

  function tagLabel(id) {
    const t = CONFIG.tags.find((x) => x.id === id);
    return t ? t.label : id;
  }

  return {
    CONFIG,
    resolveZedCode,
    parseGroup,
    parseSquads,
    waveSizeMulti,
    waveSize,
    defsForLength,
    maxWindowSum,
    analyzeWave,
    analyzeCycle,
    scoreMetrics,
    tierFor,
    tagsFor,
    tagLabel,
    evaluate,
    evaluateAll,
    normalizeCond,
  };
});
