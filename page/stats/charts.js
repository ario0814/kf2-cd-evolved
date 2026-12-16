/* CD Evolved stats - charts drawn as SVG, no library.
   Marks follow the data-viz rules used across the pages: 2px lines, thin bars,
   recessive grid, a legend plus direct labels for up to 4 lines, a hover layer
   on every chart and a table view for each one. Player colours are the validated
   dark categorical slots (see stats.css --s1..--s6). */
(function (root) {
  'use strict';
  const NS = 'http://www.w3.org/2000/svg';

  function svgEl(tag, attrs, parent) {
    const e = document.createElementNS(NS, tag);
    Object.keys(attrs || {}).forEach(k => e.setAttribute(k, attrs[k]));
    if (parent) parent.appendChild(e);
    return e;
  }

  function h(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = text;
    return e;
  }

  /* One floating tooltip for the whole page */
  let tip = null;
  function showTip(x, y, rows) {
    if (!tip) {
      tip = h('div', 'viz-tip');
      tip.setAttribute('role', 'status');
      document.body.appendChild(tip);
    }
    tip.innerHTML = '';
    rows.forEach(r => {
      const line = h('div', 'viz-tip-row' + (r.head ? ' head' : ''));
      if (r.color) {
        const sw = h('span', 'sw');
        sw.style.background = r.color;
        line.appendChild(sw);
      }
      line.appendChild(h('span', 'k', r.label));
      if (r.value !== undefined) line.appendChild(h('span', 'v', r.value));
      tip.appendChild(line);
    });
    tip.style.display = 'block';
    const w = tip.offsetWidth, ht = tip.offsetHeight;
    let left = x + 14, top = y + 14;
    if (left + w > window.innerWidth - 8) left = x - w - 14;
    if (top + ht > window.innerHeight - 8) top = y - ht - 14;
    tip.style.left = left + 'px';
    tip.style.top = top + 'px';
  }
  function hideTip() { if (tip) tip.style.display = 'none'; }

  function niceMax(v) {
    if (!(v > 0)) return 1;
    const p = Math.pow(10, Math.floor(Math.log10(v)));
    const n = v / p;
    const step = n <= 1 ? 1 : n <= 2 ? 2 : n <= 2.5 ? 2.5 : n <= 5 ? 5 : 10;
    return step * p;
  }

  const fmtInt = n => (n === null || n === undefined ? '—' : Math.round(n).toLocaleString());

  /* A legend row of swatches above a chart */
  function legend(items) {
    const box = h('div', 'viz-legend');
    items.forEach(it => {
      const li = h('span', 'item');
      const sw = h('span', 'sw' + (it.shape ? ' ' + it.shape : ''));
      sw.style.background = it.shape ? 'none' : it.color;
      if (it.shape) sw.style.color = it.color;
      if (it.shape === 'cross') sw.textContent = '×';
      if (it.shape === 'diamond') sw.textContent = '◆';
      li.appendChild(sw);
      li.appendChild(h('span', null, it.label));
      box.appendChild(li);
    });
    return box;
  }

  /* Chart / table switch under a chart title */
  function framed(title, buildChart, buildTable, labels) {
    const wrap = h('section', 'viz');
    const head = h('div', 'viz-head');
    head.appendChild(h('h3', null, title));
    const sw = h('div', 'viz-switch');
    const bChart = h('button', 'btn small selected', labels.chart);
    const bTable = h('button', 'btn small', labels.table);
    sw.appendChild(bChart);
    sw.appendChild(bTable);
    head.appendChild(sw);
    wrap.appendChild(head);
    const body = h('div', 'viz-body');
    wrap.appendChild(body);
    let mode = 'chart';
    function draw() {
      body.innerHTML = '';
      if (mode === 'chart') buildChart(body); else body.appendChild(buildTable());
      bChart.classList.toggle('selected', mode === 'chart');
      bTable.classList.toggle('selected', mode === 'table');
    }
    bChart.onclick = () => { mode = 'chart'; draw(); };
    bTable.onclick = () => { mode = 'table'; draw(); };
    draw();
    return wrap;
  }

  function simpleTable(headers, rows, numericFrom) {
    const wrap = h('div', 'table-wrap');
    const tb = h('table');
    const tr = h('tr');
    headers.forEach((x, i) => { const th = h('th', i >= numericFrom ? 'num' : null, x); tr.appendChild(th); });
    const thead = h('thead'); thead.appendChild(tr); tb.appendChild(thead);
    const body = h('tbody');
    rows.forEach(r => {
      const row = h('tr');
      r.forEach((c, i) => row.appendChild(h('td', i >= numericFrom ? 'num' : null, c)));
      body.appendChild(row);
    });
    tb.appendChild(body);
    wrap.appendChild(tb);
    return wrap;
  }

  /* Redraw on width change */
  function responsive(el, draw) {
    let last = 0;
    const run = () => {
      const w = el.clientWidth;
      if (w && Math.abs(w - last) > 4) { last = w; draw(w); }
    };
    if (typeof ResizeObserver !== 'undefined') new ResizeObserver(run).observe(el);
    requestAnimationFrame(run);
  }

  /* Lines over time. opts: {series:[{name,color,values}], step, xLabel, yMax, yFmt, refY, height} */
  function lineChart(el, opts) {
    const series = opts.series.filter(s => s.values.length);
    if (series.length > 1) el.appendChild(legend(series.map(s => ({ label: s.name, color: s.color }))));
    const box = h('div', 'viz-plot');
    el.appendChild(box);
    const labelEnds = series.length <= 4;
    const yFmt = opts.yFmt || fmtInt;
    responsive(box, width => {
      box.innerHTML = '';
      const H = opts.height || 220;
      const m = { l: 56, r: labelEnds ? 96 : 16, t: 10, b: 34 };
      const n = Math.max(...series.map(s => s.values.length));
      const step = opts.step || 1;
      const xMax = Math.max(1, (n - 1) * step);
      const yMax = opts.yMax || niceMax(Math.max(...series.map(s => Math.max(...s.values, 0)), 1));
      const X = v => m.l + (v / xMax) * (width - m.l - m.r);
      const Y = v => m.t + (1 - v / yMax) * (H - m.t - m.b);
      const svg = svgEl('svg', { width, height: H, class: 'viz-svg', role: 'img' }, box);
      for (let i = 0; i <= 4; i++) {
        const v = yMax * i / 4;
        svgEl('line', { x1: m.l, x2: width - m.r, y1: Y(v), y2: Y(v), class: 'grid' }, svg);
        svgEl('text', { x: m.l - 6, y: Y(v) + 4, class: 'axis', 'text-anchor': 'end' }, svg).textContent = yFmt(v);
      }
      const tickStep = Math.max(step, Math.ceil(niceMax(xMax / 7) / step) * step);
      for (let v = 0; v <= xMax; v += tickStep) {
        svgEl('text', { x: X(v), y: H - m.b + 16, class: 'axis', 'text-anchor': 'middle' }, svg).textContent = opts.xTick ? opts.xTick(v) : v;
      }
      svgEl('text', { x: (m.l + width - m.r) / 2, y: H - 4, class: 'axis', 'text-anchor': 'middle' }, svg).textContent = opts.xLabel || '';
      if (opts.refY !== undefined) {
        svgEl('line', { x1: m.l, x2: width - m.r, y1: Y(opts.refY), y2: Y(opts.refY), class: 'ref' }, svg);
      }
      series.forEach(s => {
        const d = s.values.map((v, i) => (i ? 'L' : 'M') + X(i * step).toFixed(1) + ',' + Y(v).toFixed(1)).join('');
        svgEl('path', { d, class: 'line', stroke: s.color }, svg);
        if (opts.markers) {
          s.values.forEach((v, i) => svgEl('circle', { cx: X(i * step), cy: Y(v), r: 4, class: 'dot', fill: s.color }, svg));
        }
      });
      if (labelEnds) {
        const ends = series.map(s => ({ s, y: Y(s.values[s.values.length - 1]), x: X((s.values.length - 1) * step) }))
          .sort((a, b) => a.y - b.y);
        for (let i = 1; i < ends.length; i++) if (ends[i].y - ends[i - 1].y < 14) ends[i].y = ends[i - 1].y + 14;
        ends.forEach(e => {
          svgEl('text', { x: e.x + 8, y: e.y + 4, class: 'end-label' }, svg).textContent = e.s.name;
        });
      }
      const cross = svgEl('line', { y1: m.t, y2: H - m.b, class: 'cross', visibility: 'hidden' }, svg);
      const dots = series.map(s => svgEl('circle', { r: 4, fill: s.color, class: 'hover-dot', visibility: 'hidden' }, svg));
      const hit = svgEl('rect', { x: m.l, y: m.t, width: width - m.l - m.r, height: H - m.t - m.b, class: 'hit' }, svg);
      hit.addEventListener('mousemove', ev => {
        const r = svg.getBoundingClientRect();
        const xv = ((ev.clientX - r.left - m.l) / (width - m.l - m.r)) * xMax;
        const i = Math.max(0, Math.min(n - 1, Math.round(xv / step)));
        cross.setAttribute('x1', X(i * step)); cross.setAttribute('x2', X(i * step));
        cross.setAttribute('visibility', 'visible');
        const rows = [{ label: (opts.xHead ? opts.xHead(i * step) : i * step), head: true }];
        series.forEach((s, k) => {
          const v = s.values[i];
          if (v === undefined) { dots[k].setAttribute('visibility', 'hidden'); return; }
          dots[k].setAttribute('cx', X(i * step)); dots[k].setAttribute('cy', Y(v));
          dots[k].setAttribute('visibility', 'visible');
          rows.push({ label: s.name, value: yFmt(v), color: s.color, v });
        });
        showTip(ev.clientX, ev.clientY, [rows[0]].concat(rows.slice(1).sort((a, b) => b.v - a.v)));
      });
      hit.addEventListener('mouseleave', () => {
        hideTip();
        cross.setAttribute('visibility', 'hidden');
        dots.forEach(d => d.setAttribute('visibility', 'hidden'));
      });
      if (opts.onPick) {
        hit.style.cursor = 'pointer';
        hit.addEventListener('click', ev => {
          const r = svg.getBoundingClientRect();
          const xv = ((ev.clientX - r.left - m.l) / (width - m.l - m.r)) * xMax;
          opts.onPick(Math.max(0, Math.min(n - 1, Math.round(xv / step))));
        });
      }
    });
  }

  /* Horizontal bars, one group per axis, one bar per player, with a reference line.
     opts: {groups:[{label, bars:[{name,color,value}]}], ref, refLabel, fmt} */
  function barGroups(el, opts) {
    const all = [];
    opts.groups.forEach(g => g.bars.forEach(b => { if (typeof b.value === 'number') all.push(b.value); }));
    const max = Math.max(niceMax(Math.max(...all, opts.ref || 0) * 1.05), 0.1);
    const fmt = opts.fmt || (v => v.toFixed(2));
    const players = opts.groups[0] ? opts.groups[0].bars : [];
    if (players.length > 1) el.appendChild(legend(players.map(b => ({ label: b.name, color: b.color }))));
    const grid = h('div', 'bar-groups');
    opts.groups.forEach(g => {
      const row = h('div', 'bar-group');
      row.appendChild(h('div', 'bar-group-label', g.label));
      const lanes = h('div', 'bar-lanes');
      g.bars.forEach(b => {
        const lane = h('div', 'bar-lane');
        const track = h('div', 'bar-track');
        if (opts.ref !== undefined) {
          const ref = h('div', 'bar-ref');
          ref.style.left = (opts.ref / max * 100) + '%';
          track.appendChild(ref);
        }
        if (typeof b.value === 'number') {
          const bar = h('div', 'bar-fill');
          bar.style.width = Math.max(0.5, b.value / max * 100) + '%';
          bar.style.background = b.color;
          track.appendChild(bar);
        }
        lane.appendChild(track);
        lane.appendChild(h('span', 'bar-value', typeof b.value === 'number' ? fmt(b.value) : '—'));
        lane.addEventListener('mousemove', ev => showTip(ev.clientX, ev.clientY, [
          { label: g.label, head: true },
          { label: b.name, value: typeof b.value === 'number' ? fmt(b.value) : '—', color: b.color }
        ]));
        lane.addEventListener('mouseleave', hideTip);
        lanes.appendChild(lane);
      });
      row.appendChild(lanes);
      grid.appendChild(row);
    });
    if (opts.ref !== undefined && opts.refLabel) {
      const note = h('div', 'bar-ref-note');
      const mark = h('span', 'bar-ref-mark');
      note.appendChild(mark);
      note.appendChild(h('span', null, opts.refLabel + ' = ' + fmt(opts.ref)));
      grid.appendChild(note);
    }
    el.appendChild(grid);
  }

  /* Sequential ramp for the dark surface: near-surface blue for "few", light blue for "many" */
  const RAMP = ['#0f4a96', '#1b64be', '#257de0', '#519ced', '#9dc8f7'];
  function rampColor(n, max) {
    const i = Math.min(RAMP.length - 1, Math.floor(Math.sqrt(n / max) * RAMP.length));
    return RAMP[Math.max(0, i)];
  }

  /* Top-view density of hits plus death markers, over the map's floor when it is known.
     opts: {bins (from binPositions of hits+deaths+shape), hits, deaths, shape, labels} */
  function heatmap(el, opts) {
    const L = opts.labels;
    const keys = [{ label: L.deaths, color: 'var(--death)', shape: 'cross' }];
    if (opts.shape) keys.push({ label: L.floor, color: 'var(--floor)' }, { label: L.trader, color: 'var(--trader)', shape: 'diamond' });
    el.appendChild(legend(keys));
    const scale = h('div', 'heat-scale');
    scale.appendChild(h('span', 'muted', L.hits + ':'));
    scale.appendChild(h('span', 'muted', L.few));
    RAMP.forEach(c => { const s = h('span', 'heat-step'); s.style.background = c; scale.appendChild(s); });
    scale.appendChild(h('span', 'muted', L.many));
    el.appendChild(scale);
    const box = h('div', 'viz-plot heat-box');
    el.appendChild(box);
    const B = opts.bins;
    responsive(box, width => {
      box.innerHTML = '';
      const size = Math.min(width, 640);
      const across = Math.max(...B.cells.map(c => c.cx), ...B.cells.map(c => c.cy), 1) + 1;
      const px = size / across;
      const svg = svgEl('svg', { width: size, height: size, class: 'viz-svg heat', role: 'img' }, box);
      svgEl('rect', { x: 0, y: 0, width: size, height: size, class: 'heat-bg' }, svg);
      const S = opts.shape;
      if (S) {
        // the floor: one square per cell of the map that holds a navigation point
        const fw = S.cell / B.cell * px;
        S.points.forEach(([x, y]) => {
          svgEl('rect', { x: ((x - S.cell / 2 - B.minX) / B.cell * px).toFixed(1), y: ((y - S.cell / 2 - B.minY) / B.cell * px).toFixed(1),
            width: fw.toFixed(1), height: fw.toFixed(1), class: 'floor' }, svg);
        });
      }
      const hitCells = new Map();
      opts.hits.forEach(([x, y]) => {
        const k = Math.floor((x - B.minX) / B.cell) + ',' + Math.floor((y - B.minY) / B.cell);
        hitCells.set(k, (hitCells.get(k) || 0) + 1);
      });
      let max = 0;
      hitCells.forEach(n => { max = Math.max(max, n); });
      hitCells.forEach((n, k) => {
        const [cx, cy] = k.split(',').map(Number);
        const r = svgEl('rect', { x: cx * px + 1, y: cy * px + 1, width: Math.max(1, px - 2), height: Math.max(1, px - 2), fill: rampColor(n, max), class: 'cell' }, svg);
        r.addEventListener('mousemove', ev => showTip(ev.clientX, ev.clientY, [{ label: L.cell(n) }]));
        r.addEventListener('mouseleave', hideTip);
      });
      if (S) {
        S.traders.forEach(([x, y]) => {
          const cx = (x - B.minX) / B.cell * px, cy = (y - B.minY) / B.cell * px;
          const g = svgEl('g', { class: 'trader', transform: `translate(${cx.toFixed(1)},${cy.toFixed(1)})` }, svg);
          svgEl('path', { d: 'M0,-7L7,0L0,7L-7,0Z', class: 'trader-mark' }, g);
          g.addEventListener('mousemove', ev => showTip(ev.clientX, ev.clientY, [{ label: L.trader }]));
          g.addEventListener('mouseleave', hideTip);
        });
      }
      opts.deaths.forEach(([x, y, p]) => {
        const cx = (x - B.minX) / B.cell * px, cy = (y - B.minY) / B.cell * px;
        const g = svgEl('g', { class: 'death', transform: `translate(${cx.toFixed(1)},${cy.toFixed(1)})` }, svg);
        svgEl('circle', { r: 9, class: 'death-hit' }, g);
        svgEl('path', { d: 'M-5,-5L5,5M5,-5L-5,5', class: 'death-ring' }, g);
        svgEl('path', { d: 'M-5,-5L5,5M5,-5L-5,5', class: 'death-x' }, g);
        g.addEventListener('mousemove', ev => showTip(ev.clientX, ev.clientY, [{ label: L.death(p.name) }]));
        g.addEventListener('mouseleave', hideTip);
      });
    });
  }

  root.CDStatsCharts = { lineChart, barGroups, heatmap, framed, simpleTable, legend, showTip, hideTip, fmtInt, h };
})(typeof self !== 'undefined' ? self : this);
