/* CD Evolved cycle editor page. Model: window.CDCycleModel (editor/model.js),
   scoring: window.CDTier (tierlist/scoring.js), existing cycles:
   window.CD_TIER_DATA (tierlist/data/bundle.js). Runs from file:// too. */
(function () {
  'use strict';

  const T = window.CDTier;
  const M = window.CDCycleModel;
  const DATA = window.CD_TIER_DATA;
  const C = T.CONFIG;
  const STORE = 'cdevolved.editor.v1';
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s).replace(/[&<>"']/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]));
  const f1 = (x) => (Math.round(x * 10) / 10).toFixed(1);

  const state = {
    meta: { name: 'my_cycle_v1', author: '', date: today() },
    waves: M.blankWaves(10).map(() => '4CY,2AL_1SL,1SC'),
    wave: 0,
    cond: 'standard',
    difficulty: 3, // KF2 difficulty: 0 Normal .. 3 Hell on Earth
    length: 'long', // game length a Long cycle is played at
    exportKind: 'ini',
  };

  // The game's own difficulties and lengths (names as the game shows them)
  const DIFFS = ['Normal', 'Hard', 'Suicidal', 'Hell on Earth'];
  const LENGTHS = [
    { id: 'long', label: 'Long（10 Wave）' },
    { id: 'medium', label: 'Medium（7 Wave）' },
    { id: 'short', label: 'Short（4 Wave）' },
  ];
  // Waves of a 10-wave cycle that the game plays at each length (same as scoring.js)
  const PLAYED = { long: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], medium: [0, 1, 3, 5, 6, 8, 9], short: [0, 3, 6, 9] };

  function today() {
    return new Date().toISOString().slice(0, 10);
  }

  // ---- persistence ---------------------------------------------------
  function save() {
    try {
      localStorage.setItem(STORE, JSON.stringify({ meta: state.meta, waves: state.waves, cond: state.cond, difficulty: state.difficulty, length: state.length, exportKind: state.exportKind }));
    } catch (e) { /* private mode: no autosave */ }
  }
  function load() {
    try {
      const s = JSON.parse(localStorage.getItem(STORE) || 'null');
      if (s && Array.isArray(s.waves) && (s.waves.length === 10 || s.waves.length === 4)) {
        state.meta = Object.assign(state.meta, s.meta);
        state.waves = s.waves.map(String);
        if (s.cond) state.cond = s.cond;
        if (s.difficulty >= 0 && s.difficulty <= 3) state.difficulty = s.difficulty | 0;
        if (PLAYED[s.length]) state.length = s.length;
        if (s.exportKind) state.exportKind = s.exportKind;
      }
    } catch (e) { /* ignore a broken save */ }
  }

  const condOf = (id) => (C.presets.find((p) => p.id === id) || { cond: C.baseline }).cond;
  const isShort = () => state.waves.length === 4;
  const gameLength = () => (isShort() ? 'short' : state.length);
  const lengthLabel = () => LENGTHS.find((l) => l.id === gameLength()).label;
  const condNow = (difficulty) => Object.assign({}, condOf(state.cond),
    { difficulty: difficulty === undefined ? state.difficulty : difficulty, gameLength: gameLength() });
  /** Which wave of the selected game length wave i is: { idx, count }, or null when the game skips it. */
  function playedAs(i) {
    if (isShort()) return { idx: i, count: 4 };
    const list = PLAYED[state.length];
    const idx = list.indexOf(i);
    return idx < 0 ? null : { idx, count: list.length };
  }

  // ---- catalog scores at a condition (for "close to") -----------------
  const catalogCache = new Map();
  function catalogAt(cond) {
    const key = JSON.stringify(T.normalizeCond(cond));
    if (!catalogCache.has(key)) {
      const inCat = {};
      for (const [n, c] of Object.entries(DATA.cycles)) if (c.inCatalog !== false) inCat[n] = c;
      catalogCache.set(key, T.evaluateAll(inCat, cond, DATA.overrides));
    }
    return catalogCache.get(key);
  }

  // ---- edits -----------------------------------------------------------
  function setWave(i, def) {
    state.waves[i] = def;
    changed();
  }
  function squadsOf(i) {
    return M.readWave(state.waves[i]);
  }
  function writeSquads(squads) {
    setWave(state.wave, M.waveText(squads));
  }
  function changed(opts) {
    save();
    render(opts);
  }

  // ---- render ------------------------------------------------------------
  function render(opts) {
    const o = opts || {};
    renderMeta();
    renderTabs();
    renderSquads();
    if (!o.keepRaw) $('wave-raw').value = state.waves[state.wave];
    renderProblems();
    renderNumbers();
    renderScore();
    renderExport();
  }

  function renderMeta() {
    if (document.activeElement !== $('m-name')) $('m-name').value = state.meta.name;
    if (document.activeElement !== $('m-author')) $('m-author').value = state.meta.author;
    if (document.activeElement !== $('m-date')) $('m-date').value = state.meta.date;
    for (const b of document.querySelectorAll('[data-length]')) {
      b.classList.toggle('selected', +b.dataset.length === state.waves.length);
    }
  }

  function renderTabs() {
    const cond = condNow();
    $('wave-tabs').innerHTML = state.waves.map((def, i) => {
      const bad = M.checkWave(def).some((p) => p.level === 'error');
      const p = playedAs(i);
      const n = bad || !p ? null : M.waveNumbers(def, p.idx, p.count, cond);
      const sub = bad ? 'エラー' : !p ? '使われない' : `L ${f1(n.largePct)}%`;
      const title = p && p.count !== state.waves.length ? ` title="${esc(lengthLabel())} の Wave ${p.idx + 1}"` : '';
      return `<button class="wave-tab ${i === state.wave ? 'selected' : ''} ${bad ? 'bad' : ''} ${!p ? 'unused' : ''}" data-wave="${i}"${title}>Wave ${i + 1}<span class="sub">${sub}</span></button>`;
    }).join('');
    $('wave-title').textContent = `Wave ${state.wave + 1}` + (isShort() ? '（Short）' : '');
  }

  function zedOptions(code) {
    const known = M.ZEDS.some((z) => z.code === code);
    const opts = M.ZEDS.map((z) => `<option value="${z.code}" ${z.code === code ? 'selected' : ''}>${z.code} ${esc(z.name)}</option>`);
    if (!known) opts.unshift(`<option value="${esc(code)}" selected>${esc(code)}</option>`);
    return opts.join('');
  }

  function renderSquads() {
    const squads = squadsOf(state.wave);
    $('squads').innerHTML = squads.map((sq, s) => {
      const total = sq.reduce((a, g) => a + (g.error ? 0 : g.n), 0);
      const hasLarge = sq.some((g) => !g.error && M.ZED_BY_KEY[g.code] && M.ZED_BY_KEY[g.code].cat === 'Large');
      const groups = sq.map((g, k) => {
        if (g.error) {
          return `<span class="group bad" title="${esc(g.error)}"><span class="raw-bad">${esc(g.text)}</span>`
            + `<button class="flag" data-act="gdel" data-s="${s}" data-g="${k}" title="削除">×</button></span>`;
        }
        const z = M.ZED_BY_KEY[g.code] || {};
        const spTitle = z.special === 'albino' ? `* = ${z.specialName}` : z.special === 'edar' ? '* = EDAR（種類はランダム）' : '';
        return `<span class="group ${z.cat === 'Large' ? 'large' : ''} ${g.warning ? 'bad' : ''}" ${g.warning ? `title="${esc(g.warning)}"` : ''}>`
          + `<input type="number" min="1" max="99" value="${g.n}" data-act="gn" data-s="${s}" data-g="${k}" aria-label="数">`
          + `<select data-act="gz" data-s="${s}" data-g="${k}" aria-label="Zed">${zedOptions(g.code)}</select>`
          + `<button class="flag ${g.special ? 'on' : ''}" data-act="gsp" data-s="${s}" data-g="${k}" ${z.special || g.special ? '' : 'disabled'} title="${esc(spTitle)}">*</button>`
          + `<button class="flag ${g.raged ? 'on' : ''}" data-act="grg" data-s="${s}" data-g="${k}" ${z.ragable || g.raged ? '' : 'disabled'} title="レイジ状態で湧く">!</button>`
          + `<button class="flag" data-act="gdel" data-s="${s}" data-g="${k}" title="このグループを削除">×</button></span>`;
      }).join('');
      return `<div class="squad ${hasLarge ? 'has-large' : ''}">
        <span class="idx">${s + 1}</span>
        <span class="groups">${groups}<button class="icon add-group" data-act="gadd" data-s="${s}" title="グループを追加">＋</button></span>
        <span class="acts">
          <span class="total" title="このスクワッドの体数">${total}体</span>
          <button class="icon" data-act="sup" data-s="${s}" title="上へ">↑</button>
          <button class="icon" data-act="sdown" data-s="${s}" title="下へ">↓</button>
          <button class="icon" data-act="sdup" data-s="${s}" title="複製">⧉</button>
          <button class="icon" data-act="sdel" data-s="${s}" title="スクワッドを削除">×</button>
        </span>
      </div>`;
    }).join('') || '<p class="empty">スクワッドがありません。「スクワッドを追加」か、下のテキスト欄に書いてください。</p>';
  }

  function renderProblems() {
    const ps = M.checkWave(state.waves[state.wave]);
    $('wave-problems').innerHTML = ps.map((p) => `<li class="${p.level}">${esc(p.text)}</li>`).join('');
  }

  function renderNumbers() {
    const cond = T.normalizeCond(condNow());
    $('wave-cond').textContent = `（${lengthLabel()} / ${DIFFS[cond.difficulty]} / WSF ${cond.wsf} / MM ${cond.mm} / CS ${cond.cs}）`;
    const p = playedAs(state.wave);
    if (!p) {
      $('wave-numbers').innerHTML = `<p class="muted">このWaveは ${esc(lengthLabel())} では使われません。ゲームは Long の Wave ${PLAYED[state.length].map((w) => w + 1).join('・')} を使います。</p>`;
      return;
    }
    const n = M.waveNumbers(state.waves[state.wave], p.idx, p.count, cond);
    if (n.error) {
      $('wave-numbers').innerHTML = `<p class="score-error">${esc(n.error)}</p>`;
      return;
    }
    const pct = (x) => (n.size ? (100 * x) / n.size : 0);
    const box = (k, v, s) => `<div class="num-box"><div class="k">${k}</div><div class="v">${v}</div><div class="s">${s || '&nbsp;'}</div></div>`;
    const zeds = Object.entries(n.counts).sort((a, b) => b[1] - a[1])
      .map(([k, v]) => `<span class="tag">${esc(k === 'EDAR' ? 'EDAR' : k)} ${v}</span>`).join('');
    $('wave-numbers').innerHTML = `
      <div class="numbers">
        ${box('Waveの体数', n.size, `スクワッド一巡 ${n.perPass}体 × ${n.passes.toFixed(2)}周`)}
        ${box('Large', `${n.cat.Large}（${f1(n.largePct)}%）`, 'SC・FP・QP')}
        ${box('同時に生きうる Large', n.peakLarge, `MM ${cond.mm} 体の中の最大`)}
        ${box('1回の湧きの Large', n.burstLarge, `CS ${cond.cs} 体の中の最大`)}
        ${box('Medium', `${n.cat.Medium}（${f1(pct(n.cat.Medium))}%）`, 'Bloat・Siren・Husk・EDAR')}
        ${box('Albino', `${n.albino}（${f1(pct(n.albino))}%）`, n.raged ? `レイジ湧き ${n.raged}` : '')}
      </div>
      <div class="stack" aria-hidden="true">
        <span class="Large" style="width:${pct(n.cat.Large)}%"></span>
        <span class="Medium" style="width:${pct(n.cat.Medium)}%"></span>
        <span class="Trash" style="width:${pct(n.cat.Trash)}%"></span>
      </div>
      <div class="legend"><span><i style="background:var(--text)"></i>Large</span><span><i style="background:var(--muted)"></i>Medium</span><span><i style="background:var(--disabled)"></i>Trash</span></div>
      <div class="zeds">${zeds}</div>`;
  }

  function renderScore() {
    $('cond-presets').innerHTML = C.presets.map((p) =>
      `<button class="btn small ${p.id === state.cond ? 'selected' : ''}" data-cond="${p.id}">${esc(p.label)}${p.id === 'standard' ? '（基準）' : ''}</button>`).join('');
    $('game-diff').innerHTML = DIFFS.map((d, i) =>
      `<button class="btn small ${i === state.difficulty ? 'selected' : ''}" data-diff="${i}">${esc(d)}</button>`).join('');
    $('game-len').innerHTML = LENGTHS.map((l) =>
      `<button class="btn small ${l.id === gameLength() ? 'selected' : ''}" data-len="${l.id}" ${isShort() && l.id !== 'short' ? 'disabled title="Short 専用のサイクルです"' : ''}>${esc(l.label)}</button>`).join('');
    $('cond-note').textContent = state.difficulty === 3 && gameLength() === 'long'
      ? 'Tier list と同じ基準（Long / Hell on Earth）です。'
      : 'Tier list の基準は Long / Hell on Earth です。ここでの Tier と順位は、ゲームのサイクルを同じ条件で採点し直して比べています。';
    renderDiffTable();
    const cond = condNow();
    const r = M.score(state.meta.name, state.waves, cond);
    if (r.error) {
      $('score').innerHTML = `<p class="score-error">採点できません: ${esc(r.error)}</p>`;
      return;
    }
    const tier = C.tiers.find((t) => t.id === r.autoTier);
    const list = catalogAt(cond);
    const rank = list.filter((x) => x.score > r.score).length + 1;
    const near = list.slice().sort((a, b) => Math.abs(a.score - r.score) - Math.abs(b.score - r.score)).slice(0, 3)
      .sort((a, b) => b.score - a.score);
    const parts = Object.entries(C.metrics).map(([k, def]) => {
      const p = r.parts[k];
      const w = Math.max(0, Math.min(100, (p / (100 * def.weight)) * 100));
      return `<tr title="${esc(def.why)}"><td>${esc(def.label)}</td><td class="num">${f1(r.metrics[k] * (k.endsWith('Density') ? 100 : 1))}${k.endsWith('Pct') || k.endsWith('Density') ? '%' : ''}</td>`
        + `<td><span class="bar"><span style="width:${w}%"></span></span></td><td class="num">${p >= 0 ? '+' : ''}${f1(p)}</td></tr>`;
    }).join('');
    $('score').innerHTML = `
      <div class="score-top">
        <span class="tier big">${r.autoTier}<span class="sub">${esc(tier ? tier.label : '')}</span></span>
        <div><div class="score-num">${f1(r.score)}</div>
        <div class="score-sub">ゲームの ${list.length} サイクル中 ${rank} 位相当</div></div>
      </div>
      <div>${r.tags.map((t) => `<span class="tag">${esc(T.tagLabel(t))}</span>`).join('') || '<span class="muted">タグなし</span>'}</div>
      <table class="parts"><tbody>${parts}</tbody></table>
      <div class="near"><div class="muted">近いサイクル</div>
        ${near.map((x) => `<div class="cycle-chip">${esc(x.name)}<span class="score">${f1(x.score)} ${x.autoTier}</span></div>`).join('')}
      </div>`;
  }

  /** Score, Tier and rank at each of the game's difficulties (same WSF / MM / CS / length). */
  function renderDiffTable() {
    const rows = DIFFS.map((d, i) => {
      const cond = condNow(i);
      const r = M.score(state.meta.name, state.waves, cond);
      if (r.error) return `<tr><td>${esc(d)}</td><td colspan="4" class="muted">採点できません</td></tr>`;
      const list = catalogAt(cond);
      const rank = list.filter((x) => x.score > r.score).length + 1;
      return `<tr class="${i === state.difficulty ? 'selected' : ''}" data-diff="${i}">`
        + `<td>${esc(d)}</td><td class="num">${r.metrics.totalZeds}</td><td class="num">${f1(r.score)}</td>`
        + `<td><span class="tier">${r.autoTier}</span></td><td class="num">${rank} / ${list.length}</td></tr>`;
    }).join('');
    $('diff-table').innerHTML = `<table class="diff-table"><thead><tr><th>難易度</th><th class="num">体数</th><th class="num">スコア</th><th>Tier</th><th class="num">順位</th></tr></thead><tbody>${rows}</tbody></table>`;
  }

  function exportText() {
    switch (state.exportKind) {
      case 'uc': return M.toUc(state.meta, state.waves);
      case 'json': return M.toJson(state.meta, state.waves);
      case 'custom': return M.toCustom(state.meta, state.waves);
      default: return M.toIni(state.waves, $('export-len').value);
    }
  }

  function renderExport() {
    for (const b of document.querySelectorAll('[data-export]')) b.classList.toggle('selected', b.dataset.export === state.exportKind);
    $('export-len-row').hidden = state.exportKind !== 'ini';
    for (const o of $('export-len').options) o.disabled = isShort() && o.value !== 'short';
    if (isShort()) $('export-len').value = 'short';
    const bad = state.waves.some((d) => M.checkWave(d).some((p) => p.level === 'error'));
    const text = exportText();
    $('export-text').value = text || '';
    const hints = {
      ini: 'KFCDEvolved.ini の [CDEvolved.CD_Survival] に貼り、試合の長さを選んだ行数に合わせてください（ゲームは行数とゲームの長さが一致しないと読み込みません）。既存の SpawnCycleDefs の行は消してから貼ってください。',
      uc: `CDEvolvedCycles/Classes/${M.safeClassName(state.meta.name)}.uc として保存し、CD_SpawnCycleCatalog の一覧に登録してビルドするとプリセットになります。`,
      json: 'このエディターの「貼り付け」でそのまま読み戻せます。',
      custom: 'サーバーの KFCDEvolved.ini に貼ると、再ビルドなしでこの名前のサイクルが追加されます（試合の長さはすべて含みます）。プレイヤーのサイクルメニューにも出ます。',
    };
    $('export-hint').textContent = (bad ? 'エラーのあるWaveがあります。書き出す前に直してください。 ' : '') + hints[state.exportKind];
  }

  // ---- import ----------------------------------------------------------
  function loadCycle(c, label) {
    const waves = c.waves.map(String);
    if (waves.length !== 10 && waves.length !== 4) {
      if (waves.length === 7) {
        // Medium only: put the 7 waves where Long plays them, blank the rest.
        const long = M.blankWaves(10);
        [0, 1, 3, 5, 6, 8, 9].forEach((w, i) => { long[w] = waves[i]; });
        state.waves = long;
        msg(`${label}: 7 Wave（Medium）なので Long の 1,2,4,6,7,9,10 に入れました。空いた Wave 3・5・8 を埋めてください。`, 'ok');
      } else {
        throw new Error(`Wave が ${waves.length} 個です（Long は10、Short は4、Medium は7）`);
      }
    } else {
      state.waves = waves;
      msg(`${label} を読み込みました（${waves.length} Wave）。`, 'ok');
    }
    state.meta = { name: c.name || state.meta.name, author: c.author || '', date: c.date || today() };
    state.wave = 0;
    changed();
  }

  function msg(text, kind) {
    $('import-msg').textContent = text;
    $('import-msg').className = 'msg ' + (kind || '');
  }

  function importText(text, label) {
    try {
      loadCycle(M.fromText(text), label);
    } catch (e) {
      msg(`読み込めません: ${e.message}`, 'error');
    }
  }

  // ---- events ------------------------------------------------------------
  function bind() {
    const names = Object.keys(DATA.cycles).sort();
    $('import-preset').innerHTML = names.map((n) => {
      const c = DATA.cycles[n];
      return `<option value="${esc(n)}">${esc(n)}${c.author ? ' - ' + esc(c.author) : ''}${c.inCatalog === false ? '（一覧外）' : ''}</option>`;
    }).join('');
    $('import-preset-go').onclick = () => {
      const n = $('import-preset').value;
      const c = DATA.cycles[n];
      loadCycle({ name: n, author: c.author, date: c.date, waves: c.defs }, n);
    };
    $('import-text-go').onclick = () => importText($('import-text').value, '貼り付け');
    $('import-file').onchange = (e) => {
      const f = e.target.files[0];
      if (!f) return;
      f.text().then((t) => importText(t, f.name));
      e.target.value = '';
    };

    for (const id of ['m-name', 'm-author', 'm-date']) {
      $(id).oninput = () => {
        state.meta[id.slice(2)] = $(id).value;
        save();
        renderScore();
        renderExport();
      };
    }
    for (const b of document.querySelectorAll('[data-length]')) {
      b.onclick = () => {
        const want = +b.dataset.length;
        if (want === state.waves.length) return;
        if (want === 4) {
          if (!confirm('Short 専用にすると Wave 1・4・7・10 だけが残ります。よろしいですか？')) return;
          state.waves = [0, 3, 6, 9].map((i) => state.waves[i]);
        } else {
          const long = M.blankWaves(10).map(() => '');
          [0, 3, 6, 9].forEach((w, i) => { long[w] = state.waves[i]; });
          state.waves = long;
          msg('Wave 1・4・7・10 に今の4 Wave を入れました。空の Wave を埋めてください。', 'ok');
        }
        state.wave = 0;
        changed();
      };
    }
    $('new-long').onclick = () => { if (confirm('今のサイクルを捨てて新しく作りますか？')) loadCycle({ name: 'my_cycle_v1', waves: M.blankWaves(10).map(() => '4CY') }, '新規（Long）'); };
    $('new-short').onclick = () => { if (confirm('今のサイクルを捨てて新しく作りますか？')) loadCycle({ name: 'my_cycle_short_v1', waves: M.blankWaves(4).map(() => '4CY') }, '新規（Short）'); };

    $('wave-tabs').onclick = (e) => {
      const b = e.target.closest('[data-wave]');
      if (!b) return;
      state.wave = +b.dataset.wave;
      render();
    };
    $('wave-copy-prev').onclick = () => {
      if (state.wave === 0) return;
      setWave(state.wave, state.waves[state.wave - 1]);
    };
    $('wave-clear').onclick = () => setWave(state.wave, '');
    $('squad-add').onclick = () => {
      const sq = squadsOf(state.wave);
      sq.push([M.readGroup('1CY')]);
      writeSquads(sq);
    };

    let rawTimer = 0;
    $('wave-raw').oninput = () => {
      clearTimeout(rawTimer);
      rawTimer = setTimeout(() => {
        state.waves[state.wave] = $('wave-raw').value.replace(/\s+/g, '');
        changed({ keepRaw: true });
      }, 250);
    };

    // squad and group controls
    $('squads').addEventListener('click', (e) => {
      const b = e.target.closest('[data-act]');
      if (!b || b.tagName === 'INPUT' || b.tagName === 'SELECT') return;
      const sq = squadsOf(state.wave);
      const s = +b.dataset.s;
      const k = +b.dataset.g;
      switch (b.dataset.act) {
        case 'gdel': sq[s].splice(k, 1); break;
        case 'gadd': sq[s].push(M.readGroup('1CY')); break;
        case 'gsp': sq[s][k].special = !sq[s][k].special; break;
        case 'grg': sq[s][k].raged = !sq[s][k].raged; break;
        case 'sup': if (s > 0) sq.splice(s - 1, 0, sq.splice(s, 1)[0]); break;
        case 'sdown': if (s < sq.length - 1) sq.splice(s + 1, 0, sq.splice(s, 1)[0]); break;
        case 'sdup': sq.splice(s + 1, 0, sq[s].map((g) => Object.assign({}, g))); break;
        case 'sdel': sq.splice(s, 1); break;
        default: return;
      }
      writeSquads(sq);
    });
    $('squads').addEventListener('change', (e) => {
      const el = e.target;
      const sq = squadsOf(state.wave);
      const g = sq[+el.dataset.s] && sq[+el.dataset.s][+el.dataset.g];
      if (!g) return;
      if (el.dataset.act === 'gn') g.n = Math.max(1, Math.min(99, parseInt(el.value, 10) || 1));
      else if (el.dataset.act === 'gz') {
        g.code = el.value;
        const z = M.ZED_BY_KEY[g.code] || {};
        if (!z.special) g.special = false;
        if (!z.ragable) g.raged = false;
      } else return;
      writeSquads(sq);
    });

    $('cond-presets').onclick = (e) => {
      const b = e.target.closest('[data-cond]');
      if (!b) return;
      state.cond = b.dataset.cond;
      changed();
    };
    // Game difficulty: the buttons and the rows of the per-difficulty table
    const pickDiff = (e) => {
      const b = e.target.closest('[data-diff]');
      if (!b) return;
      state.difficulty = +b.dataset.diff;
      changed();
    };
    $('game-diff').onclick = pickDiff;
    $('diff-table').onclick = pickDiff;
    $('game-len').onclick = (e) => {
      const b = e.target.closest('[data-len]');
      if (!b || b.disabled) return;
      state.length = b.dataset.len;
      changed();
    };

    for (const b of document.querySelectorAll('[data-export]')) {
      b.onclick = () => { state.exportKind = b.dataset.export; save(); renderExport(); };
    }
    $('export-len').onchange = renderExport;
    $('export-copy').onclick = () => {
      const t = $('export-text').value;
      if (!t) return;
      (navigator.clipboard ? navigator.clipboard.writeText(t) : Promise.reject()).then(
        () => { $('export-copy').textContent = 'コピーしました'; setTimeout(() => { $('export-copy').textContent = 'コピー'; }, 1500); },
        () => { $('export-text').select(); document.execCommand('copy'); });
    };
    $('export-save').onclick = () => {
      const t = $('export-text').value;
      if (!t) return;
      const base = M.safeClassName(state.meta.name);
      const file = state.exportKind === 'uc' ? `${base}.uc` : state.exportKind === 'json' ? `${base}.json` : state.exportKind === 'custom' ? `${base}_custom.ini` : `${base}_${$('export-len').value}.ini`;
      const a = document.createElement('a');
      a.href = URL.createObjectURL(new Blob([t], { type: 'text/plain' }));
      a.download = file;
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 1000);
    };
  }

  load();
  bind();
  render();
})();
