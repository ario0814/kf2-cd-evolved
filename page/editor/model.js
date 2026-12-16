/**
 * CD Evolved cycle editor - everything that is not DOM: reading cycles from
 * .uc / ini / JSON, writing them back, checking wave definitions and
 * per-wave numbers. Scoring itself is page/tierlist/scoring.js (CDTier), the
 * same model the game uses (CDEvolved/Classes/CD_CycleScorer.uc).
 *
 * Works in Node (require, for page/editor/test.js) and in the browser
 * (window.CDCycleModel, after scoring.js).
 */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('../tierlist/scoring'));
  } else {
    root.CDCycleModel = factory(root.CDTier);
  }
})(typeof self !== 'undefined' ? self : this, function (T) {
  'use strict';

  // Messages. English here; the page passes its own translator (setTranslator)
  // with the md.* keys of editor/i18n.js.
  const MESSAGES = {
    'md.cantRead': 'Cannot read "{t}" (a count, a zed code, then * or !)',
    'md.unknownZed': '"{c}" is not a known zed code',
    'md.zero': 'The count of "{t}" is 0',
    'md.noStar': '* does nothing on {z}',
    'md.noBang': '! does nothing on {z} (only FP and QP)',
    'md.noSquads': 'No squads',
    'md.spaces': 'Spaces are removed when exporting',
    'md.noUcLines': 'No sink[...] = "..." lines in GetLongSpawnCycleDefs / GetShortSpawnCycleDefs',
    'md.noWaves': 'No wave lines',
    'md.noJsonWaves': 'No waves (an array of strings)',
  };
  const fill = (s, vars) => Object.keys(vars || {}).reduce((x, k) => x.split('{' + k + '}').join(vars[k]), s);
  let translate = null;
  const msg = (key, vars) => (translate ? translate(key, vars) : fill(MESSAGES[key], vars));
  /** fn(key, vars) -> text, or null for the built-in English. */
  function setTranslator(fn) { translate = fn || null; }

  const LENGTH_WAVES = { long: 10, medium: 7, short: 4 };
  const LENGTH_IDX = { short: 0, medium: 1, long: 2 };

  // Zeds offered in the editor, in the order of the game's spawn lists.
  // `code` is what gets written; resolveZedCode accepts more spellings.
  const ZEDS = [
    { code: 'CY', name: 'Cyst', cat: 'Trash' },
    { code: 'AL', name: 'Alpha Clot', cat: 'Trash', special: 'albino', specialName: 'Rioter' },
    { code: 'SL', name: 'Slasher', cat: 'Trash' },
    { code: 'GF', name: 'Gorefast', cat: 'Trash', special: 'albino', specialName: 'Gorefiend' },
    { code: 'CR', name: 'Crawler', cat: 'Trash', special: 'albino', specialName: 'Elite Crawler' },
    { code: 'ST', name: 'Stalker', cat: 'Trash', special: 'edar', specialName: 'EDAR (random)' },
    { code: 'BL', name: 'Bloat', cat: 'Medium' },
    { code: 'SI', name: 'Siren', cat: 'Medium' },
    { code: 'HU', name: 'Husk', cat: 'Medium', special: 'edar', specialName: 'EDAR (random)' },
    { code: 'DE', name: 'EDAR Trapper', cat: 'Medium' },
    { code: 'DR', name: 'EDAR Bomber', cat: 'Medium' },
    { code: 'DL', name: 'EDAR Blaster', cat: 'Medium' },
    { code: 'SC', name: 'Scrake', cat: 'Large' },
    { code: 'FP', name: 'Fleshpound', cat: 'Large', ragable: true },
    { code: 'QP', name: 'Quarter Pound', cat: 'Large', ragable: true },
    { code: 'HC', name: 'Clot (HC)', cat: 'Trash' },
    { code: 'AS', name: 'Abomination Spawn', cat: 'Trash' },
  ];
  const ZED_BY_KEY = Object.fromEntries(ZEDS.map((z) => [z.code, z]));

  // ------------------------------------------------------------------
  // Wave text <-> structure
  // ------------------------------------------------------------------

  /** "3GF*" -> { n: 3, code: 'GF', albino/edar: true, raged: false }, or { error }. */
  function readGroup(text) {
    const t = text.trim();
    const m = /^(\d+)([A-Za-z]+)([*!]*)$/.exec(t);
    if (!m) return { text: t, error: msg('md.cantRead', { t }) };
    const z = T.resolveZedCode(m[2]);
    if (!z) return { text: t, error: msg('md.unknownZed', { c: m[2] }) };
    const n = parseInt(m[1], 10);
    const g = { text: t, n, code: z.key, special: m[3].includes('*'), raged: m[3].includes('!') };
    if (n <= 0) g.error = msg('md.zero', { t });
    else if (g.special && !z.special) g.warning = msg('md.noStar', { z: z.key });
    else if (g.raged && !z.ragable) g.warning = msg('md.noBang', { z: z.key });
    return g;
  }

  function groupText(g) {
    return `${g.n}${g.code}${g.special ? '*' : ''}${g.raged ? '!' : ''}`;
  }

  /** Wave definition -> squads of groups. Empty pieces are skipped, like the game. */
  function readWave(def) {
    return String(def || '')
      .split(',')
      .map((sq) => sq.split('_').filter((g) => g.trim() !== '').map(readGroup))
      .filter((sq) => sq.length > 0);
  }

  function waveText(squads) {
    return squads
      .filter((sq) => sq.length > 0)
      .map((sq) => sq.map((g) => (g.error ? g.text : groupText(g))).join('_'))
      .join(',');
  }

  /** Problems in one wave: [{ level: 'error'|'warning', text }]. */
  function checkWave(def) {
    const out = [];
    const squads = readWave(def);
    if (squads.length === 0) out.push({ level: 'error', text: msg('md.noSquads') });
    for (const sq of squads) {
      for (const g of sq) {
        if (g.error) out.push({ level: 'error', text: g.error });
        else if (g.warning) out.push({ level: 'warning', text: g.warning });
      }
    }
    if (/\s/.test(String(def || '').trim())) out.push({ level: 'warning', text: msg('md.spaces') });
    return out;
  }

  function cleanDef(def) {
    return waveText(readWave(def));
  }

  // ------------------------------------------------------------------
  // Numbers for one wave (same model as scoring.js)
  // ------------------------------------------------------------------
  function waveNumbers(def, waveIdx, waveCount, cond) {
    const c = T.normalizeCond(cond);
    const lengthIdx = waveCount === 4 ? 0 : waveCount === 7 ? 1 : 2;
    const size = T.waveSize(waveIdx, lengthIdx, c.difficulty, c.wsf);
    let squads;
    try {
      squads = T.parseSquads(def);
    } catch (e) {
      return { error: e.message, size };
    }
    const w = T.analyzeWave(squads, size, c.mm, c.cs);
    const perPass = squads.reduce((a, sq) => a + sq.reduce((b, g) => b + g.n, 0), 0);
    return {
      size: w.size,
      perPass,
      passes: perPass ? w.size / perPass : 0,
      counts: w.counts,
      cat: w.cat,
      albino: w.albino,
      raged: w.raged,
      largePct: w.size ? (100 * w.cat.Large) / w.size : 0,
      peakLarge: w.peakLarge,
      burstLarge: w.burstLarge,
    };
  }

  /** Score with scoring.js, or { error } when a wave cannot be read. */
  function score(name, waves, cond) {
    try {
      return T.evaluate(name || 'new_cycle', waves.map(cleanDef), cond);
    } catch (e) {
      return { error: e.message };
    }
  }

  // ------------------------------------------------------------------
  // Import
  // ------------------------------------------------------------------
  function stripComments(src) {
    return src.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/[^\r\n]*/g, '');
  }

  function functionBody(src, name) {
    const re = new RegExp(`function\\s+(?:\\w+\\s+)?${name}\\s*\\(`, 'i');
    const m = re.exec(src);
    if (!m) return null;
    const open = src.indexOf('{', m.index);
    if (open < 0) return null;
    let depth = 0;
    let inStr = false;
    for (let i = open; i < src.length; i++) {
      const ch = src[i];
      if (inStr) {
        if (ch === '"') inStr = false;
        continue;
      }
      if (ch === '"') inStr = true;
      else if (ch === '{') depth++;
      else if (ch === '}' && --depth === 0) return src.slice(open + 1, i);
    }
    return null;
  }

  /** `sink[i++] = "a" $ "b";` -> ["ab", ...] in order (same as tierlist/build.js). */
  function sinkStrings(body) {
    if (!body) return [];
    const out = [];
    const re = /sink\s*\[[^\]]*\]\s*=\s*((?:"[^"]*"\s*\$?\s*)+);/g;
    let m;
    while ((m = re.exec(body))) {
      out.push(m[1].match(/"[^"]*"/g).map((s) => s.slice(1, -1)).join('').replace(/\s+/g, ''));
    }
    return out;
  }

  function returnString(body) {
    const m = body && /return\s+"([^"]*)"/.exec(body);
    return m ? m[1] : '';
  }

  /** A preset class (.uc text) -> { name, author, date, waves }. */
  function fromUc(text) {
    const src = stripComments(text);
    const cls = /class\s+(\w+)/i.exec(src);
    let waves = sinkStrings(functionBody(src, 'GetLongSpawnCycleDefs'));
    if (waves.length === 0) waves = sinkStrings(functionBody(src, 'GetShortSpawnCycleDefs'));
    if (waves.length === 0) throw new Error(msg('md.noUcLines'));
    return {
      name: cls ? cls[1].replace(/^CD_SpawnCycle_Preset_/, '') : '',
      author: returnString(functionBody(src, 'GetAuthor')),
      date: returnString(functionBody(src, 'GetDate')),
      waves,
    };
  }

  /** SpawnCycleDefs=... lines (KFCDEvolved.ini), or one wave per line. */
  function fromIni(text) {
    const lines = String(text).split(/\r?\n/).map((l) => l.trim()).filter((l) => l && !l.startsWith(';') && !l.startsWith('['));
    const keyed = lines.filter((l) => /^[+.]?SpawnCycleDefs\s*=/i.test(l));
    const waves = (keyed.length ? keyed.map((l) => l.replace(/^[+.]?SpawnCycleDefs\s*=\s*/i, '')) : lines)
      .map((l) => l.replace(/^"(.*)"$/, '$1'));
    if (waves.length === 0) throw new Error(msg('md.noWaves'));
    return { name: '', author: '', date: '', waves };
  }

  function fromJson(text) {
    const o = JSON.parse(text);
    const waves = Array.isArray(o) ? o : o.waves || o.defs;
    if (!Array.isArray(waves) || !waves.every((w) => typeof w === 'string')) throw new Error(msg('md.noJsonWaves'));
    return { name: o.name || '', author: o.author || '', date: o.date || '', waves };
  }

  /** Guess the format of pasted text. */
  function fromText(text) {
    const t = String(text).trim();
    if (t.startsWith('{') || t.startsWith('[')) return fromJson(t);
    if (/GetLongSpawnCycleDefs|GetShortSpawnCycleDefs|sink\s*\[/.test(t)) return fromUc(t);
    return fromIni(t);
  }

  // ------------------------------------------------------------------
  // Export
  // ------------------------------------------------------------------

  /** Waves the game plays at a length: Long cycles are cut like CD_SpawnCycle_PresetBase. */
  function wavesFor(waves, gameLength) {
    if (waves.length === 4) return gameLength === 'short' ? waves.slice() : null;
    return T.defsForLength(waves, gameLength);
  }

  /**
   * Lines for KFCDEvolved.ini, used with SpawnCycle=ini. The game needs as many
   * lines as the game length has waves, so this writes one length.
   */
  function toIni(waves, gameLength) {
    const list = wavesFor(waves.map(cleanDef), gameLength);
    if (!list) return null;
    return ['[CDEvolved.CD_Survival]', 'SpawnCycle=ini', ...list.map((w) => `SpawnCycleDefs=${w}`)].join('\n') + '\n';
  }

  /**
   * Lines for [CDEvolved.CD_CustomCycles] (#17): the cycle by name, for every
   * game length it has, so it can be picked like a built-in cycle.
   */
  function toCustom(meta, waves) {
    const name = safeClassName(meta.name).toLowerCase();
    const clean = (s) => String(s || '').replace(/["\\]/g, '');
    const lines = ['[CDEvolved.CD_CustomCycles]', `CycleInfos=(Cycle="${name}",Author="${clean(meta.author)}",Date="${clean(meta.date)}")`];
    for (const [len, key] of [['short', 'short'], ['normal', 'medium'], ['long', 'long']]) {
      const list = wavesFor(waves.map(cleanDef), key);
      if (!list) continue;
      list.forEach((w, i) => lines.push(`Waves=(Cycle="${name}",Length="${len}",Wave=${i + 1},Def="${w}")`));
    }
    return lines.join('\n') + '\n';
  }

  function safeClassName(name) {
    const s = String(name || '').trim().replace(/[^A-Za-z0-9_]/g, '_');
    if (!s) return 'my_cycle_v1';
    return /^[A-Za-z_]/.test(s) ? s : 'c_' + s;
  }

  function ucString(s) {
    return String(s || '').replace(/["\\]/g, '');
  }

  /** A preset class for CDEvolvedCycles (same layout as the existing .uc files). */
  function toUc(meta, waves) {
    const name = safeClassName(meta.name);
    const list = waves.map(cleanDef);
    const shortOnly = list.length === 4;
    const sink = (defs) => defs.map((d, i) => `\n\t// Wave ${String(i + 1).padStart(2, '0')}\n\tsink[i++] = "${d}";\n`).join('');
    const body = (defs) => `\tlocal int i;\n\n\ti = 0;\n\n\tsink.length = 0;\n\tsink.length = ${defs.length};\n${sink(defs)}`;
    const lines = [`class ${name}`, '\textends CD_SpawnCycle_PresetBase', '\timplements (CD_SpawnCycle_Preset);', ''];
    if (shortOnly) {
      lines.push('function GetShortSpawnCycleDefs( out array<string> sink )', '{', body(list) + '}', '');
      lines.push('function GetNormalSpawnCycleDefs( out array<string> sink )', '{', '\tsink.length = 0;', '}', '');
      lines.push('function GetLongSpawnCycleDefs( out array<string> sink )', '{', '\tsink.length = 0;', '}', '');
    } else {
      lines.push('function GetLongSpawnCycleDefs( out array<string> sink )', '{', body(list) + '}', '');
    }
    lines.push('function string GetDate()', '{', `\treturn "${ucString(meta.date)}";`, '}', '');
    lines.push('function string GetAuthor()', '{', `\treturn "${ucString(meta.author)}";`, '}', '');
    return lines.join('\r\n');
  }

  function toJson(meta, waves) {
    return JSON.stringify({ name: meta.name || '', author: meta.author || '', date: meta.date || '', waves: waves.map(cleanDef) }, null, 2) + '\n';
  }

  /** A new empty cycle of a length (10 = Long, 4 = Short only). */
  function blankWaves(count) {
    return Array.from({ length: count }, () => '');
  }

  return {
    ZEDS,
    ZED_BY_KEY,
    LENGTH_WAVES,
    LENGTH_IDX,
    readGroup,
    groupText,
    readWave,
    waveText,
    checkWave,
    cleanDef,
    waveNumbers,
    score,
    fromUc,
    fromIni,
    fromJson,
    fromText,
    wavesFor,
    toIni,
    toCustom,
    toUc,
    toJson,
    safeClassName,
    blankWaves,
    setTranslator,
    MESSAGES,
  };
});
