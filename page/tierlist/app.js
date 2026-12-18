/* CD Evolved tier list page. Data: window.CD_TIER_DATA (data/bundle.js),
   scoring: window.CDTier (scoring.js). Everything is computed in the browser,
   so any condition can be compared, not only the published baseline. */
(function () {
  'use strict';

  const T = window.CDTier;
  const I = window.CDI18n;
  const t = I.t;
  // the scoring CONFIG's own labels are Japanese; the page shows the dictionary's
  const metricLabel = (k, d) => (I.has('m.' + k) ? t('m.' + k) : d.label);
  const metricWhy = (k, d) => (I.has('mw.' + k) ? t('mw.' + k) : d.why);
  const tierLabel = (id) => (I.has('tier.' + id) ? t('tier.' + id) : (C.tiers.find((x) => x.id === id) || {}).label || '');
  const tagLabel = (id) => (I.has('tag.' + id) ? t('tag.' + id) : T.tagLabel(id));
  const DATA = window.CD_TIER_DATA;
  const C = T.CONFIG;
  const WIKI = DATA.wiki;
  const wikiOf = (name) => WIKI.cycles[name];
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s).replace(/[&<>"']/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]));
  const f1 = (x) => (Math.round(x * 10) / 10).toFixed(1);
  const f2 = (x) => (Math.round(x * 100) / 100).toFixed(2);

  const state = {
    view: 'tier',
    cond: Object.assign({}, C.baseline),
    tiers: new Set(),
    tags: new Set(),
    search: '',
    catalogOnly: true,
    sortKey: 'score',
    sortAsc: false,
    selected: null,
    marks: true,
  };

  const cache = new Map();
  const condKey = (c) => [c.gameLength, c.difficulty, c.wsf, c.mm, c.cs].join('/');
  function results(cond) {
    const key = condKey(cond);
    if (!cache.has(key)) cache.set(key, T.evaluateAll(DATA.cycles, cond, DATA.overrides));
    return cache.get(key);
  }
  // built once: the baseline never changes, and the delta column asks for this per row
  let baselineMap = null;
  const baselineByName = () => baselineMap || (baselineMap = Object.fromEntries(results(C.baseline).map((r) => [r.name, r])));
  const isBaseline = () => condKey(T.normalizeCond(state.cond)) === condKey(T.normalizeCond(C.baseline));

  // ---- table columns (ranking view) -----------------------------------
  const COLUMNS = [
    { key: 'rank', label: '#', num: true, get: (r) => poolRank.get(r.name) },
    { key: 'name', lk: 'tl.colCycle', get: (r) => r.name, html: (r) => `<span class="name">${esc(r.name)}</span>${DATA.cycles[r.name].inCatalog ? '' : `<span class="notcat">${esc(t('tl.notListed'))}</span>`}` },
    { key: 'tier', label: 'Tier', get: (r) => 'SABCD'.indexOf(r.tier), html: tierBadge },
    { key: 'score', lk: 'tl.colScore', num: true, get: (r) => r.score, html: (r) => `${f1(r.score)}<span class="bar"><span style="width:${Math.max(0, Math.min(100, r.score))}%"></span></span>` },
    { key: 'delta', lk: 'tl.colDelta', num: true, onlyOffBaseline: true, get: (r) => r.score - (baselineByName()[r.name] || r).score, html: (r) => { const d = r.score - baselineByName()[r.name].score; return `<span class="delta ${d > 0.05 ? 'up' : d < -0.05 ? 'down' : ''}">${d > 0 ? '+' : ''}${f1(d)}</span>`; } },
    { key: 'wiki', label: 'Wiki', get: (r) => { const w = wikiOf(r.name); return w ? WIKI.classes.indexOf(w.class) : 99; }, html: (r) => { const w = wikiOf(r.name); if (!w) return '<span class="muted">-</span>'; const off = !WIKI.expectedTiers[w.class].includes(r.tier); return `<span class="${off ? 'wiki-off' : 'muted'}" title="${off ? esc(t('tl.tWikiOff')) : ''}">${esc(w.class)}</span>`; }, tk: 'tl.tWiki' },
    { key: 'largePct', label: 'Large%', num: true, get: (r) => r.metrics.largePct, fmt: f1, tk: 'tl.tLarge' },
    { key: 'finalLargePct', lk: 'tl.colFinalLarge', num: true, get: (r) => r.metrics.finalLargePct, fmt: f1, tk: 'tl.tFinal' },
    { key: 'peakLarge', lk: 'tl.colPeak', num: true, get: (r) => r.metrics.peakLarge, html: (r) => `${r.metrics.peakLarge}<span class="muted"> /${r.metrics.cond.mm}</span>`, tk: 'tl.tPeak' },
    { key: 'burstLarge', lk: 'tl.colBurst', num: true, get: (r) => r.metrics.burstDensity, html: (r) => `${f1(r.metrics.burstDensity * r.metrics.cond.cs)}<span class="muted"> /${r.metrics.cond.cs}</span>`, tk: 'tl.tBurst' },
    { key: 'fpPct', lk: 'tl.colFP', num: true, get: (r) => r.metrics.fpPct, fmt: f1, tk: 'tl.tFP' },
    { key: 'scPct', label: 'SC%', num: true, get: (r) => r.metrics.scPct, fmt: f1 },
    { key: 'earlyLargePct', lk: 'tl.colEarly', num: true, get: (r) => r.metrics.earlyLargePct, fmt: f1, tk: 'tl.tEarly' },
    { key: 'mediumPct', label: 'Medium%', num: true, get: (r) => r.metrics.mediumPct, fmt: f1 },
    { key: 'albinoPct', label: 'Albino%', num: true, get: (r) => r.metrics.albinoPct, fmt: f1 },
    { key: 'avgSquad', lk: 'tl.colSquad', num: true, get: (r) => r.metrics.avgSquad, fmt: f2 },
    { key: 'qp', label: 'QP', num: true, get: (r) => r.metrics.qpCount, html: (r) => (r.metrics.qpCount ? String(r.metrics.qpCount) : '<span class="muted">-</span>') },
    { key: 'tags', lk: 'tl.colTags', get: (r) => r.tags.length, html: (r) => r.tags.map((x) => `<span class="tag">${esc(tagLabel(x))}</span>`).join('') },
  ];

  function tierBadge(r) {
    return `<span class="tier" data-t="${r.tier}">${r.tier}</span>${r.overridden ? `<span class="ovr" title="${esc(t('tl.autoTier', { t: r.autoTier }))}">${esc(t('tl.manual'))}</span>` : ''}`;
  }

  // ---- KF2's own difficulties as reference marks (data/vanilla.json, vanilla.js) ----
  // KF2 has no fixed cycle: it picks squads at random each wave, so each mark is the
  // average of many sampled games, with its spread. Known only at the preset conditions.
  const KF2_NAMES = ['Normal', 'Hard', 'Suicidal', 'Hell on Earth'];
  function kf2Marks() {
    const v = DATA.vanilla;
    if (!state.marks || !v) return [];
    const rows = v.conds[condKey(T.normalizeCond(state.cond))];
    return rows ? rows.filter(Boolean).slice().sort((a, b) => b.mean - a.mean) : [];
  }
  const kf2HasCond = () => !!(DATA.vanilla && DATA.vanilla.conds[condKey(T.normalizeCond(state.cond))]);
  const kf2Name = (m) => 'KF2 ' + KF2_NAMES[m.difficulty];
  const kf2Tip = (m) => t('tl.kf2Tip', { d: KF2_NAMES[m.difficulty], n: m.n, s: f1(m.mean), a: f1(m.p10), b: f1(m.p90), lo: f1(m.min), hi: f1(m.max) });
  function kf2Chip(m) {
    return `<span class="kf2-mark" title="${esc(kf2Tip(m))}">${esc(kf2Name(m))}<span class="score">≈ ${f1(m.mean)}</span>
      <span class="tagline">${esc(t('tl.kf2Range', { a: f1(m.p10), b: f1(m.p90) }))}</span></span>`;
  }

  // ---- filtering -------------------------------------------------------
  // Rank among the cycles that can be shown (the catalog, unless all are shown),
  // so the hardest selectable cycle is #1.
  let poolRank = new Map();
  function updatePoolRank(list) {
    poolRank = new Map(list.filter((r) => !state.catalogOnly || DATA.cycles[r.name].inCatalog).map((r, i) => [r.name, i + 1]));
  }

  function visible(list) {
    const q = state.search.trim().toLowerCase();
    return list.filter((r) =>
      (!state.catalogOnly || DATA.cycles[r.name].inCatalog) &&
      (state.tiers.size === 0 || state.tiers.has(r.tier)) &&
      [...state.tags].every((t) => r.tags.includes(t)) &&
      (!q || r.name.toLowerCase().includes(q)));
  }

  // ---- rendering -------------------------------------------------------
  function renderControls() {
    $('presets').innerHTML = C.presets.map((p) => {
      const sel = condKey(T.normalizeCond(p.cond)) === condKey(T.normalizeCond(state.cond));
      const base = condKey(T.normalizeCond(p.cond)) === condKey(T.normalizeCond(C.baseline));
      return `<button class="btn ${sel ? 'selected' : ''}" data-preset="${p.id}">${esc(p.label)}${base ? esc(t('tl.baseMark')) : ''}</button>`;
    }).join('');
    $('c-length').value = state.cond.gameLength;
    $('c-diff').value = String(state.cond.difficulty);
    $('c-wsf').value = state.cond.wsf;
    $('c-mm').value = state.cond.mm;
    $('c-cs').value = state.cond.cs;
    const b = C.baseline;
    $('cond-note').textContent = (isBaseline() ? t('tl.noteBase', { wsf: b.wsf, mm: b.mm, cs: b.cs }) : t('tl.noteOff'))
      + (DATA.vanilla && state.marks && !kf2HasCond() ? ' ' + t('tl.kf2Off') : '');

    const all = results(state.cond);
    const pool = all.filter((r) => !state.catalogOnly || DATA.cycles[r.name].inCatalog);
    $('tier-filter').innerHTML = C.tiers.map((x) => {
      const n = pool.filter((r) => r.tier === x.id).length;
      return `<button class="chip ${state.tiers.has(x.id) ? 'selected' : ''}" data-tier="${x.id}"><span class="swatch" data-t="${x.id}"></span>${x.id} ${esc(tierLabel(x.id))}<span class="n">${n}</span></button>`;
    }).join('');
    $('tag-filter').innerHTML = C.tags.map((x) => {
      const n = pool.filter((r) => r.tags.includes(x.id)).length;
      return `<button class="chip ${state.tags.has(x.id) ? 'selected' : ''}" data-tag="${x.id}">${esc(tagLabel(x.id))}<span class="n">${n}</span></button>`;
    }).join('');

    for (const tab of document.querySelectorAll('.tab[data-view]')) {
      tab.classList.toggle('selected', tab.dataset.view === state.view);
    }
  }

  function renderTier(list) {
    const marks = kf2Marks();
    $('view-tier').innerHTML = C.tiers.map((td) => {
      const items = list.filter((r) => r.tier === td.id);
      const rowMarks = marks.filter((m) => T.tierFor(m.mean) === td.id);
      const chip = (r) => `
        <button class="cycle-chip ${state.selected === r.name ? 'selected' : ''}" data-cycle="${esc(r.name)}">
          ${esc(r.name)}<span class="score">${f1(r.score)}</span>
          <span class="tagline">${r.tags.map((x) => esc(tagLabel(x))).join(' / ') || '&nbsp;'}</span>
        </button>`;
      // each mark goes before the first cycle with a lower score (the list is hardest first)
      let mi = 0;
      let chips = '';
      for (const r of items) {
        while (mi < rowMarks.length && rowMarks[mi].mean > r.score) chips += kf2Chip(rowMarks[mi++]);
        chips += chip(r);
      }
      while (mi < rowMarks.length) chips += kf2Chip(rowMarks[mi++]);
      return `<div class="tier-row" data-t="${td.id}">
        <div class="head"><span class="tier big" data-t="${td.id}">${td.id}<span class="sub">${esc(tierLabel(td.id))}</span></span></div>
        <div class="items">${chips || `<span class="empty">${esc(t('tl.none'))}</span>`}</div>
      </div>`;
    }).join('');
  }

  function renderRank(list) {
    const cols = COLUMNS.filter((c) => !c.onlyOffBaseline || !isBaseline());
    const col = cols.find((c) => c.key === state.sortKey) || cols.find((c) => c.key === 'score');
    const sorted = list.slice().sort((a, b) => {
      const x = col.get(a), y = col.get(b);
      const d = typeof x === 'string' ? x.localeCompare(y) : x - y;
      return (state.sortAsc ? d : -d) || a.score - b.score;
    });
    const head = cols.map((c) => `<th data-sort="${c.key}" class="${c.key === col.key ? 'sorted' + (state.sortAsc ? ' asc' : '') : ''}" ${c.tk ? `title="${esc(t(c.tk))}"` : ''}>${esc(c.lk ? t(c.lk) : c.label)}</th>`).join('');
    const rowOf = (r) => `<tr data-cycle="${esc(r.name)}" data-t="${r.tier}" class="${state.selected === r.name ? 'selected' : ''}">${cols.map((c) => {
      const v = c.html ? c.html(r) : c.fmt ? c.fmt(c.get(r)) : esc(c.get(r));
      return `<td class="${c.num ? 'num' : ''}">${v}</td>`;
    }).join('')}</tr>`;
    // KF2's own difficulties between the cycles, only when the order is by difficulty
    const byScore = ['score', 'rank', 'tier'].includes(col.key);
    const hardestFirst = col.key === 'score' ? !state.sortAsc : state.sortAsc;
    const marks = byScore ? kf2Marks().slice() : [];
    if (!hardestFirst) marks.reverse();
    const markRow = (m) => `<tr class="kf2-row" title="${esc(kf2Tip(m))}"><td colspan="${cols.length}"><span class="kf2-label">${esc(kf2Name(m))}</span> ${esc(t('tl.kf2Row', { s: f1(m.mean), a: f1(m.p10), b: f1(m.p90), t: T.tierFor(m.mean) }))}</td></tr>`;
    let mi = 0;
    let body = '';
    for (const r of sorted) {
      while (mi < marks.length && (hardestFirst ? marks[mi].mean > r.score : marks[mi].mean < r.score)) body += markRow(marks[mi++]);
      body += rowOf(r);
    }
    while (mi < marks.length) body += markRow(marks[mi++]);
    $('view-rank').innerHTML = `<div class="table-wrap"><table><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table></div>`;
  }

  function renderDetail() {
    const el = $('detail');
    const r = state.selected && results(state.cond).find((x) => x.name === state.selected);
    if (!r || state.view === 'about') { el.hidden = true; return; }
    const info = DATA.cycles[r.name];
    const m = r.metrics;
    const parts = Object.entries(C.metrics).map(([k, d]) => `<tr>
        <td>${esc(metricLabel(k, d))}</td><td class="num">${f2(m[k])}</td>
        <td class="num">${f1(r.parts[k])}</td><td class="num">${d.weight.toFixed(2)}</td><td class="why">${esc(metricWhy(k, d))}</td></tr>`).join('');
    const waves = m.waves.map((w, i) => `<tr>
        <td class="num">${i + 1}</td><td class="num">${w.size}</td><td class="num">${w.large}</td>
        <td class="num">${f1(w.size ? (100 * w.large) / w.size : 0)}</td><td class="num">${w.sc}</td><td class="num">${w.fp}</td>
        <td class="num">${w.qp}</td><td class="num">${w.medium}</td><td class="num">${w.albino}</td>
        <td class="num">${w.peakLarge}</td><td class="num">${w.burstLarge}</td></tr>`).join('');
    const base = baselineByName()[r.name];
    const w = wikiOf(r.name);
    const metaParts = [esc(info.author || t('tl.unknownAuthor')), esc(info.date || '-'), info.length === 'short' ? esc(t('tl.shortOnly')) : 'Long'];
    if (!info.inCatalog) metaParts.push(esc(t('tl.notInList')));
    const scoreLine = esc(t('tl.scoreRank', { s: f1(r.score), r: poolRank.get(r.name) || '-', n: poolRank.size }))
      + (isBaseline() ? '' : esc(t('tl.atBase', { s: f1(base.score), t: base.tier })))
      + (r.overridden ? esc(t('tl.overridden', { a: r.autoTier, t: r.tier })) : '');
    el.innerHTML = `
      <div class="panel-head">${esc(t('tl.detail'))}<button class="btn close" data-close>${esc(t('tl.close'))}</button></div>
      <div class="panel-body">
        <div class="detail-top">
          <span class="tier big" data-t="${r.tier}">${r.tier}<span class="sub">${esc(tierLabel(r.tier))}</span></span>
          <div>
            <h2>${esc(r.name)}</h2>
            <div class="meta">${metaParts.join(' / ')}</div>
            <div class="meta">${scoreLine}</div>
            ${w ? `<div class="meta">${esc(t('tl.wikiLine', { c: w.class, w: w.finalLargePct, m: f1(base.metrics.finalLargePct) }))}</div>` : ''}
            ${r.note ? `<div class="meta">${esc(t('tl.memo', { n: r.note }))}</div>` : ''}
            <div>${r.tags.map((x) => `<span class="tag">${esc(tagLabel(x))}</span>`).join('')}</div>
          </div>
        </div>
        <div>
            <h3>${esc(t('tl.breakdown'))}</h3>
            <table><thead><tr><th>${esc(t('tl.hMetric'))}</th><th>${esc(t('tl.hValue'))}</th><th>${esc(t('tl.hPoints'))}</th><th>${esc(t('tl.hWeight'))}</th><th>${esc(t('tl.hWhy'))}</th></tr></thead><tbody>${parts}</tbody></table>
        </div>
        <div>
            <h3>${esc(t('tl.byWave'))} (${esc(m.cond.gameLength)} / WSF ${m.cond.wsf} / MM ${m.cond.mm} / CS ${m.cond.cs})</h3>
            <table><thead><tr><th>W</th><th>${esc(t('tl.hZeds'))}</th><th>Large</th><th>Large%</th><th>SC</th><th>FP</th><th>QP</th><th>Medium</th><th>Albino</th><th>${esc(t('tl.hPeak'))}</th><th>${esc(t('tl.hCS'))}</th></tr></thead><tbody>${waves}</tbody></table>
        </div>
      </div>`;
    el.hidden = false;
  }

  function renderAbout() {
    const rows = Object.entries(C.metrics).map(([k, d]) => `<tr><td>${esc(metricLabel(k, d))}</td><td class="num">${d.weight.toFixed(2)}</td><td class="num">${d.lo}</td><td class="num">${d.hi}</td><td>${esc(metricWhy(k, d))}</td></tr>`).join('');
    const tiers = C.tiers.map((x) => `<tr><td><span class="tier" data-t="${x.id}">${x.id}</span> ${esc(tierLabel(x.id))}</td><td class="num">${esc(Number.isFinite(x.min) ? t('tl.atLeast', { n: x.min }) : t('tl.below'))}</td></tr>`).join('');
    $('view-about').innerHTML = `
      <div class="panel-head">${esc(t('tl.tabAbout'))}</div>
      <div class="panel-body">
        <p>${esc(t('tl.aboutP1'))}</p>
        <p>${esc(t('tl.aboutP2'))}</p>
        <h3>${esc(t('tl.hMetrics'))}</h3>
        <table><thead><tr><th>${esc(t('tl.hMetric'))}</th><th>${esc(t('tl.hWeight'))}</th><th>${esc(t('tl.hLo'))}</th><th>${esc(t('tl.hHi'))}</th><th>${esc(t('tl.hWhy'))}</th></tr></thead><tbody>${rows}</tbody></table>
        <h3>${esc(t('tl.hBounds'))}</h3>
        <table><thead><tr><th>${esc(t('tl.hTier'))}</th><th>${esc(t('tl.hScore'))}</th></tr></thead><tbody>${tiers}</tbody></table>
        <h3>${esc(t('tl.kf2Head'))}</h3>
        <p>${esc(t('tl.kf2About', { n: DATA.vanilla ? DATA.vanilla.samples : 0 }))}</p>
        ${DATA.vanilla ? `<table><thead><tr><th>${esc(t('tl.kf2Diff'))}</th><th>${esc(t('tl.hScore'))}</th><th>10–90%</th><th>Tier</th><th>Large%</th><th>${esc(t('tl.colFinalLarge'))}</th></tr></thead><tbody>${(DATA.vanilla.conds[condKey(T.normalizeCond(C.baseline))] || []).filter(Boolean).map((m) => `<tr><td>${esc(kf2Name(m))}</td><td class="num">${f1(m.mean)}</td><td class="num">${f1(m.p10)}–${f1(m.p90)}</td><td><span class="tier" data-t="${T.tierFor(m.mean)}">${T.tierFor(m.mean)}</span></td><td class="num">${f1(m.largePct)}</td><td class="num">${f1(m.finalLargePct)}</td></tr>`).join('')}</tbody></table>` : ''}
        <h3>${esc(t('tl.wikiHead'))}</h3>
        <p>${t('tl.wikiP', { src: esc(WIKI.source), upd: esc(WIKI.sourceUpdated) })}</p>
        <p class="hint">${esc(t('tl.aboutHint'))}</p>
      </div>`;
  }

  function render() {
    renderControls();
    updatePoolRank(results(state.cond));
    const list = visible(results(state.cond));
    $('count').textContent = t('tl.count', { n: list.length });
    $('view-tier').hidden = state.view !== 'tier';
    $('view-rank').hidden = state.view !== 'rank';
    $('view-about').hidden = state.view !== 'about';
    if (state.view === 'tier') renderTier(list);
    if (state.view === 'rank') renderRank(list);
    if (state.view === 'about') renderAbout();
    renderDetail();
  }

  // ---- events ----------------------------------------------------------
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-view],[data-preset],[data-tier],[data-tag],[data-sort],[data-cycle],[data-close]');
    if (!t) return;
    if (t.dataset.view) { e.preventDefault(); state.view = t.dataset.view; }
    else if (t.dataset.preset) state.cond = Object.assign({}, C.presets.find((p) => p.id === t.dataset.preset).cond);
    else if (t.dataset.tier) toggle(state.tiers, t.dataset.tier);
    else if (t.dataset.tag) toggle(state.tags, t.dataset.tag);
    else if (t.dataset.sort) {
      if (state.sortKey === t.dataset.sort) state.sortAsc = !state.sortAsc;
      else { state.sortKey = t.dataset.sort; state.sortAsc = ['rank', 'name', 'tier'].includes(t.dataset.sort); }
    } else if (t.dataset.cycle) {
      state.selected = state.selected === t.dataset.cycle ? null : t.dataset.cycle;
      render();
      return;
    } else if ('close' in t.dataset) state.selected = null;
    render();
  });

  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && state.selected) { state.selected = null; render(); }
  });

  function toggle(set, v) { if (set.has(v)) set.delete(v); else set.add(v); }

  function readCustom() {
    state.cond = T.normalizeCond({
      gameLength: $('c-length').value,
      difficulty: +$('c-diff').value,
      wsf: +$('c-wsf').value || 1,
      mm: +$('c-mm').value || 1,
      cs: +$('c-cs').value || 1,
    });
    render();
  }
  for (const id of ['c-length', 'c-diff', 'c-wsf', 'c-mm', 'c-cs']) $(id).addEventListener('change', readCustom);
  $('search').addEventListener('input', (e) => { state.search = e.target.value; render(); });
  $('catalog-only').addEventListener('change', (e) => { state.catalogOnly = e.target.checked; render(); });
  $('kf2-marks').addEventListener('change', (e) => { state.marks = e.target.checked; render(); });
  $('kf2-marks-wrap').hidden = !DATA.vanilla;

  const n = Object.keys(DATA.cycles).length;
  const inCat = Object.values(DATA.cycles).filter((c) => c.inCatalog).length;
  function renderStatic() {
    I.apply(document);
    document.title = 'CD Evolved - ' + t('tl.pageTitle');
    $('foot').textContent = t('tl.foot', { n, c: inCat, src: DATA.generatedFrom, v: C.version });
  }

  // a new language: the marked text, then everything drawn by render()
  I.onChange(() => { renderStatic(); render(); });

  renderStatic();
  render();
})();
