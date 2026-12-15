/* CD Evolved tier list page. Data: window.CD_TIER_DATA (data/bundle.js),
   scoring: window.CDTier (scoring.js). Everything is computed in the browser,
   so any condition can be compared, not only the published baseline. */
(function () {
  'use strict';

  const T = window.CDTier;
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
  };

  const cache = new Map();
  const condKey = (c) => [c.gameLength, c.difficulty, c.wsf, c.mm, c.cs].join('/');
  function results(cond) {
    const key = condKey(cond);
    if (!cache.has(key)) cache.set(key, T.evaluateAll(DATA.cycles, cond, DATA.overrides));
    return cache.get(key);
  }
  const baselineByName = () => Object.fromEntries(results(C.baseline).map((r) => [r.name, r]));
  const isBaseline = () => condKey(T.normalizeCond(state.cond)) === condKey(T.normalizeCond(C.baseline));

  // ---- table columns (ranking view) -----------------------------------
  const COLUMNS = [
    { key: 'rank', label: '#', num: true, get: (r) => poolRank.get(r.name) },
    { key: 'name', label: 'サイクル', get: (r) => r.name, html: (r) => `<span class="name">${esc(r.name)}</span>${DATA.cycles[r.name].inCatalog ? '' : '<span class="notcat">未登録</span>'}` },
    { key: 'tier', label: 'Tier', get: (r) => 'SABCD'.indexOf(r.tier), html: tierBadge },
    { key: 'score', label: 'スコア', num: true, get: (r) => r.score, html: (r) => `${f1(r.score)}<span class="bar"><span style="width:${Math.max(0, Math.min(100, r.score))}%"></span></span>` },
    { key: 'delta', label: 'Δ基準', num: true, onlyOffBaseline: true, get: (r) => r.score - (baselineByName()[r.name] || r).score, html: (r) => { const d = r.score - baselineByName()[r.name].score; return `<span class="delta ${d > 0.05 ? 'up' : d < -0.05 ? 'down' : ''}">${d > 0 ? '+' : ''}${f1(d)}</span>`; } },
    { key: 'wiki', label: 'Wiki', get: (r) => { const w = wikiOf(r.name); return w ? WIKI.classes.indexOf(w.class) : 99; }, html: (r) => { const w = wikiOf(r.name); if (!w) return '<span class="muted">-</span>'; const off = !WIKI.expectedTiers[w.class].includes(r.tier); return `<span class="${off ? 'wiki-off' : 'muted'}" title="${off ? 'Wiki の分類と Tier が1段以上ずれている' : ''}">${esc(w.class)}</span>`; }, title: '日本 CD wiki の分類（最終Wave大型割合による）' },
    { key: 'largePct', label: 'Large%', num: true, get: (r) => r.metrics.largePct, fmt: f1, title: '全Zedに占める SC・FP・QP の割合' },
    { key: 'finalLargePct', label: '最終W Large%', num: true, get: (r) => r.metrics.finalLargePct, fmt: f1, title: '最終Waveの Large の割合' },
    { key: 'peakLarge', label: 'ピークLarge', num: true, get: (r) => r.metrics.peakLarge, html: (r) => `${r.metrics.peakLarge}<span class="muted"> /${r.metrics.cond.mm}</span>`, title: 'MM 体が湧き続け、湧いた順に倒すとしたときに同時に存在しうる Large の最大数' },
    { key: 'burstLarge', label: 'CS内Large', num: true, get: (r) => r.metrics.burstDensity, html: (r) => `${f1(r.metrics.burstDensity * r.metrics.cond.cs)}<span class="muted"> /${r.metrics.cond.cs}</span>`, title: '1回の湧き（CS 体）に含まれる Large の最大数（Wave平均）' },
    { key: 'fpPct', label: 'FP圧%', num: true, get: (r) => r.metrics.fpPct, fmt: f1, title: 'FP + 0.5×QP、レイジ湧きは +0.5' },
    { key: 'scPct', label: 'SC%', num: true, get: (r) => r.metrics.scPct, fmt: f1 },
    { key: 'earlyLargePct', label: '序盤Large%', num: true, get: (r) => r.metrics.earlyLargePct, fmt: f1, title: 'Long W1-3 / Medium W1-2 / Short W1 の Large の割合' },
    { key: 'mediumPct', label: 'Medium%', num: true, get: (r) => r.metrics.mediumPct, fmt: f1 },
    { key: 'albinoPct', label: 'Albino%', num: true, get: (r) => r.metrics.albinoPct, fmt: f1 },
    { key: 'avgSquad', label: '平均スクワッド', num: true, get: (r) => r.metrics.avgSquad, fmt: f2 },
    { key: 'qp', label: 'QP', num: true, get: (r) => r.metrics.qpCount, html: (r) => (r.metrics.qpCount ? String(r.metrics.qpCount) : '<span class="muted">-</span>') },
    { key: 'tags', label: 'タグ', get: (r) => r.tags.length, html: (r) => r.tags.map((t) => `<span class="tag">${esc(T.tagLabel(t))}</span>`).join('') },
  ];

  function tierBadge(r) {
    return `<span class="tier">${r.tier}</span>${r.overridden ? `<span class="ovr" title="自動判定: ${r.autoTier}">手動</span>` : ''}`;
  }
  const tierDef = (id) => C.tiers.find((t) => t.id === id);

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
      return `<button class="btn ${sel ? 'selected' : ''}" data-preset="${p.id}">${esc(p.label)}${base ? '（基準）' : ''}</button>`;
    }).join('');
    $('c-length').value = state.cond.gameLength;
    $('c-diff').value = String(state.cond.difficulty);
    $('c-wsf').value = state.cond.wsf;
    $('c-mm').value = state.cond.mm;
    $('c-cs').value = state.cond.cs;
    const b = C.baseline;
    $('cond-note').textContent = isBaseline()
      ? `公開しているスコアと Tier はこの基準条件（Long / HoE / WSF ${b.wsf} / MM ${b.mm} / CS ${b.cs}）で計算しています。Short 専用サイクルは Short で計算します。`
      : '基準条件と違う条件で再計算しています。Tier の境界は同じです。「Δ基準」列は基準条件のスコアとの差です。';

    const all = results(state.cond);
    const pool = all.filter((r) => !state.catalogOnly || DATA.cycles[r.name].inCatalog);
    $('tier-filter').innerHTML = C.tiers.map((t) => {
      const n = pool.filter((r) => r.tier === t.id).length;
      return `<button class="chip ${state.tiers.has(t.id) ? 'selected' : ''}" data-tier="${t.id}">${t.id} ${esc(t.label)}<span class="n">${n}</span></button>`;
    }).join('');
    $('tag-filter').innerHTML = C.tags.map((t) => {
      const n = pool.filter((r) => r.tags.includes(t.id)).length;
      return `<button class="chip ${state.tags.has(t.id) ? 'selected' : ''}" data-tag="${t.id}">${esc(t.label)}<span class="n">${n}</span></button>`;
    }).join('');

    for (const tab of document.querySelectorAll('.tab[data-view]')) {
      tab.classList.toggle('selected', tab.dataset.view === state.view);
    }
  }

  function renderTier(list) {
    $('view-tier').innerHTML = C.tiers.map((t) => {
      const items = list.filter((r) => r.tier === t.id);
      const chips = items.map((r) => `
        <button class="cycle-chip ${state.selected === r.name ? 'selected' : ''}" data-cycle="${esc(r.name)}">
          ${esc(r.name)}<span class="score">${f1(r.score)}</span>
          <span class="tagline">${r.tags.map((x) => esc(T.tagLabel(x))).join(' / ') || '&nbsp;'}</span>
        </button>`).join('');
      return `<div class="tier-row">
        <div class="head"><span class="tier big">${t.id}<span class="sub">${esc(t.label)}</span></span></div>
        <div class="items">${chips || '<span class="empty">該当なし</span>'}</div>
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
    const head = cols.map((c) => `<th data-sort="${c.key}" class="${c.key === col.key ? 'sorted' + (state.sortAsc ? ' asc' : '') : ''}" ${c.title ? `title="${esc(c.title)}"` : ''}>${c.label}</th>`).join('');
    const body = sorted.map((r) => `<tr data-cycle="${esc(r.name)}" class="${state.selected === r.name ? 'selected' : ''}">${cols.map((c) => {
      const v = c.html ? c.html(r) : c.fmt ? c.fmt(c.get(r)) : esc(c.get(r));
      return `<td class="${c.num ? 'num' : ''}">${v}</td>`;
    }).join('')}</tr>`).join('');
    $('view-rank').innerHTML = `<div class="table-wrap"><table><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table></div>`;
  }

  function renderDetail() {
    const el = $('detail');
    const r = state.selected && results(state.cond).find((x) => x.name === state.selected);
    if (!r || state.view === 'about') { el.hidden = true; return; }
    const info = DATA.cycles[r.name];
    const m = r.metrics;
    const parts = Object.entries(C.metrics).map(([k, d]) => `<tr>
        <td>${esc(d.label)}</td><td class="num">${f2(m[k])}</td>
        <td class="num">${f1(r.parts[k])}</td><td class="num">${d.weight.toFixed(2)}</td><td class="why">${esc(d.why)}</td></tr>`).join('');
    const waves = m.waves.map((w, i) => `<tr>
        <td class="num">${i + 1}</td><td class="num">${w.size}</td><td class="num">${w.large}</td>
        <td class="num">${f1(w.size ? (100 * w.large) / w.size : 0)}</td><td class="num">${w.sc}</td><td class="num">${w.fp}</td>
        <td class="num">${w.qp}</td><td class="num">${w.medium}</td><td class="num">${w.albino}</td>
        <td class="num">${w.peakLarge}</td><td class="num">${w.burstLarge}</td></tr>`).join('');
    const base = baselineByName()[r.name];
    el.innerHTML = `
      <div class="panel-head">サイクルの詳細<button class="btn close" data-close>閉じる ✕</button></div>
      <div class="panel-body">
        <div class="detail-top">
          <span class="tier big">${r.tier}<span class="sub">${esc(tierDef(r.tier).label)}</span></span>
          <div>
            <h2>${esc(r.name)}</h2>
            <div class="meta">${esc(info.author || '作者不明')} / ${esc(info.date || '-')} / ${info.length === 'short' ? 'Short 専用' : 'Long'}
              ${info.inCatalog ? '' : ' / ゲームのサイクル一覧に未登録'}</div>
            <div class="meta">スコア ${f1(r.score)}（${poolRank.get(r.name) || '-'}位 / ${poolRank.size}）${isBaseline() ? '' : ` / 基準条件では ${f1(base.score)}・${base.tier}`}
              ${r.overridden ? ` / 自動判定 ${r.autoTier} を手動で ${r.tier} に変更` : ''}</div>
            ${wikiOf(r.name) ? `<div class="meta">Wiki: ${esc(wikiOf(r.name).class)}（最終Wave大型 ${wikiOf(r.name).finalLargePct}%、こちらの計算では ${f1(base.metrics.finalLargePct)}%）</div>` : ''}
            ${r.note ? `<div class="meta">メモ: ${esc(r.note)}</div>` : ''}
            <div>${r.tags.map((t) => `<span class="tag">${esc(T.tagLabel(t))}</span>`).join('')}</div>
          </div>
        </div>
        <div>
            <h3>スコアの内訳</h3>
            <table><thead><tr><th>指標</th><th>値</th><th>点</th><th>重み</th><th>理由</th></tr></thead><tbody>${parts}</tbody></table>
        </div>
        <div>
            <h3>Wave別（${esc(m.cond.gameLength)} / WSF ${m.cond.wsf} / MM ${m.cond.mm} / CS ${m.cond.cs}）</h3>
            <table><thead><tr><th>W</th><th>Zed数</th><th>Large</th><th>Large%</th><th>SC</th><th>FP</th><th>QP</th><th>Medium</th><th>Albino</th><th>ピーク</th><th>CS内</th></tr></thead><tbody>${waves}</tbody></table>
        </div>
      </div>`;
    el.hidden = false;
  }

  function renderAbout() {
    const rows = Object.values(C.metrics).map((d) => `<tr><td>${esc(d.label)}</td><td class="num">${d.weight.toFixed(2)}</td><td class="num">${d.lo}</td><td class="num">${d.hi}</td><td>${esc(d.why)}</td></tr>`).join('');
    const tiers = C.tiers.map((t) => `<tr><td><span class="tier">${t.id}</span> ${esc(t.label)}</td><td class="num">${Number.isFinite(t.min) ? t.min + ' 以上' : 'それ未満'}</td></tr>`).join('');
    $('view-about').innerHTML = `
      <div class="panel-head">採点方法</div>
      <div class="panel-body">
        <p>各Waveのスクワッドを、Wave の Zed 数（KF2 の式。人数の代わりに WSF を使う）に達するまで順番に繰り返して、湧く順番どおりに並べます。割合はその数から計算します。
        ピーク密度は「マップが常に MM 体で埋まっていて、湧いた順に倒す」と仮定し、連続する MM 体の中に入る Large の最大数です。CS内Large は同じことを CS 体（1回の湧き）で数えたものです。</p>
        <p>スコア = 100 × Σ 重み × (値 − 下限) ÷ (上限 − 下限)。下限・上限はゲームに入っている全サイクル（基準条件）のおおよそ 5〜95 パーセンタイルです。値は丸めていないので 0 未満や 100 超えもあります。</p>
        <h3>指標と重み</h3>
        <table><thead><tr><th>指標</th><th>重み</th><th>下限</th><th>上限</th><th>理由</th></tr></thead><tbody>${rows}</tbody></table>
        <h3>Tier の境界</h3>
        <table><thead><tr><th>Tier</th><th>スコア</th></tr></thead><tbody>${tiers}</tbody></table>
        <h3>Wiki の分類との比較</h3>
        <p>日本 CD wiki の <a href="${esc(WIKI.source)}">Spawn Cycle</a>（${esc(WIKI.sourceUpdated)} 更新）は、最終Waveの大型割合（WSF 12）で RUN / 超難関 / 難関 / 中堅 / 初等 / 簡単 に分けています。
        こちらで計算した最終Waveの大型割合と QP の有無は、Wiki に載っている全サイクルで一致します（差は1.5ポイント以内）。
        Tier の境界は、Wiki の分類（RUN→S、超難関→S/A、難関→A/B、中堅→B/C、初等→C/D、簡単→D）からのずれが最も少なくなるように選びました。ずれているものはランキングの Wiki 列で目立たせています。</p>
        <p class="hint">詳しくは docs/TIERLIST.md。重みや境界は page/tierlist/scoring.js の CONFIG、手動の補正は page/tierlist/overrides.json にあります。</p>
      </div>`;
  }

  function render() {
    renderControls();
    updatePoolRank(results(state.cond));
    const list = visible(results(state.cond));
    $('count').textContent = `${list.length} 件`;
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

  const n = Object.keys(DATA.cycles).length;
  const inCat = Object.values(DATA.cycles).filter((c) => c.inCatalog).length;
  $('foot').textContent = `${n} サイクル（ゲームのサイクル一覧に登録済み ${inCat}）。データ: ${DATA.generatedFrom}。採点式 v${C.version}。`;

  render();
})();
