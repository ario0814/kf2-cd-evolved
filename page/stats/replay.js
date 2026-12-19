/* CD Evolved stats - the 2D replay (ROADMAP #38).
   Reads a CDEvolved_Replay-*.json file (written next to the match file, see
   CDEvolved/Classes/CD_Replay.uc) and plays a wave back from above: players with
   their facing and health, every zed by size, large zeds with their health and rage,
   deaths, large kills and ZED time on a time line under the map. */
(function (root) {
  'use strict';

  function isReplay(raw) { return !!raw && typeof raw === 'object' && raw.kind === 'cdevolved-replay'; }

  /* The key that pairs a replay with its match: the match file's time and map */
  function keyOf(time, map) { return String(time || '') + '|' + String(map || '').toLowerCase(); }

  const num = v => (isFinite(Number(v)) ? Number(v) : 0);

  /* Raw file -> {time, map, cycle, types, players, waves: [{teamWave, result, frames, events, end}]} */
  function parse(raw) {
    const scale = num(raw.scale) > 0 ? num(raw.scale) : 50;
    const types = (Array.isArray(raw.types) ? raw.types : []).map(x => ({
      name: String((x && x.name) || '?'), size: String((x && x.size) || 'trash')
    }));
    const players = (Array.isArray(raw.players) ? raw.players : []).map(p => ({
      name: String((p && p.name) || '?'), steamId: String((p && p.steamId) || '')
    }));
    const waves = (Array.isArray(raw.waves) ? raw.waves : []).map(w => {
      const frames = (Array.isArray(w.frames) ? w.frames : []).filter(Array.isArray).map(f => {
        const P = [], Z = [], L = [];
        const pa = Array.isArray(f[1]) ? f[1] : [], za = Array.isArray(f[2]) ? f[2] : [], la = Array.isArray(f[3]) ? f[3] : [];
        for (let i = 0; i + 5 < pa.length; i += 6) {
          P.push({ i: num(pa[i]), x: num(pa[i + 1]) * scale, y: num(pa[i + 2]) * scale, yaw: num(pa[i + 3]), hp: num(pa[i + 4]), armor: num(pa[i + 5]) });
        }
        for (let i = 0; i + 3 < za.length; i += 4) {
          Z.push({ id: num(za[i]), type: num(za[i + 1]), x: num(za[i + 2]) * scale, y: num(za[i + 3]) * scale });
        }
        for (let i = 0; i + 5 < la.length; i += 6) {
          L.push({ id: num(la[i]), type: num(la[i + 1]), x: num(la[i + 2]) * scale, y: num(la[i + 3]) * scale, hpPct: num(la[i + 4]), rage: num(la[i + 5]) > 0 });
        }
        return { t: num(f[0]), P, Z, L };
      }).sort((a, b) => a.t - b.t);
      const events = (Array.isArray(w.events) ? w.events : []).filter(Array.isArray)
        .map(e => ({ t: num(e[0]), kind: String(e[1] || ''), a: e[2], b: e[3] })).sort((a, b) => a.t - b.t);
      return { teamWave: Number.isInteger(w.teamWave) ? w.teamWave : -1, result: String(w.result || ''), frames, events,
        // the last death can come after the last frame (the wave ends at once)
        end: Math.max(frames.length ? frames[frames.length - 1].t : 0, events.length ? events[events.length - 1].t : 0) };
    }).filter(w => w.frames.length > 0);
    return { key: keyOf(raw.time, raw.map), time: String(raw.time || ''), map: String(raw.map || ''), cycle: String(raw.cycle || ''), types, players, waves };
  }

  /* ZED time as [start, end] pairs */
  function zedTimes(w) {
    const out = [];
    let open = null;
    w.events.forEach(e => {
      if (e.kind === 'zt') { if (open === null) open = e.t; }
      else if (e.kind === 'zte' && open !== null) { out.push([open, Math.max(e.t, open + 0.3)]); open = null; }
    });
    if (open !== null) out.push([open, w.end]);
    return out;
  }

  /* Where each player died: their last place before the death (for the x on the map) */
  function deathPlaces(w) {
    const out = [];
    w.events.filter(e => e.kind === 'death').forEach(e => {
      let at = null;
      for (let k = 0; k < w.frames.length && w.frames[k].t <= e.t + 0.01; k++) {
        const p = w.frames[k].P.find(x => x.i === num(e.a));
        if (p) at = p;
      }
      if (at) out.push({ t: e.t, i: num(e.a), x: at.x, y: at.y });
    });
    return out;
  }

  /* Where a large zed was last seen (for the flash when it is killed) */
  function largeKillPlaces(w) {
    const out = [];
    w.events.filter(e => e.kind === 'large').forEach(e => {
      let at = null;
      for (let k = 0; k < w.frames.length && w.frames[k].t <= e.t + 0.01; k++) {
        const z = w.frames[k].L.find(x => x.id === num(e.b));
        if (z) at = z;
      }
      if (at) out.push({ t: e.t, type: num(e.a), x: at.x, y: at.y });
    });
    return out;
  }

  /* The frame at time t, with players and zeds moved between the two nearest frames */
  function frameAt(w, t) {
    const F = w.frames;
    let lo = 0, hi = F.length - 1;
    if (t <= F[0].t) return F[0];
    if (t >= F[hi].t) return F[hi];
    while (hi - lo > 1) { const mid = (lo + hi) >> 1; if (F[mid].t <= t) lo = mid; else hi = mid; }
    const a = F[lo], b = F[hi];
    const f = (t - a.t) / Math.max(0.001, b.t - a.t);
    const mix = (list, nextList, key) => {
      const next = new Map(nextList.map(x => [x[key], x]));
      return list.map(x => {
        const y = next.get(x[key]);
        if (!y) return x;
        const o = Object.assign({}, x);
        o.x = x.x + (y.x - x.x) * f;
        o.y = x.y + (y.y - x.y) * f;
        if (key === 'i') {
          let d = ((y.yaw - x.yaw + 540) % 360) - 180;
          o.yaw = (x.yaw + d * f + 360) % 360;
        }
        return o;
      });
    };
    return { t, P: mix(a.P, b.P, 'i'), Z: mix(a.Z, b.Z, 'id'), L: mix(a.L, b.L, 'id') };
  }

  function mmss(s) {
    const v = Math.max(0, Math.floor(s || 0));
    return Math.floor(v / 60) + ':' + String(v % 60).padStart(2, '0');
  }

  /* Short label for a large zed: initials of its name (Scrake -> SC, Quarter Pound -> QP) */
  const SHORT = { fleshpound: 'FP', 'quarter pound': 'QP', 'mini fleshpound': 'QP', scrake: 'SC', 'king fleshpound': 'KFP' };
  function initials(name) {
    const known = SHORT[String(name).toLowerCase()];
    if (known) return known;
    const words = String(name).replace(/[^A-Za-z ]/g, ' ').split(/\s+/).filter(Boolean);
    if (words.length >= 2) return (words[0][0] + words[1][0]).toUpperCase();
    return String(name).slice(0, 2).toUpperCase();
  }

  const SIZE_STYLE = {
    trash: { r: 2.4, color: '#8d97a6' },
    medium: { r: 3.4, color: '#d9a03a' },
    robot: { r: 3.4, color: '#2fb6a0' },
    large: { r: 6, color: '#e5484d' },
    boss: { r: 8, color: '#b06ee0' }
  };

  /* The replay view.
     opts: {m (match), rp (parsed replay), wave (index in rp.waves), shape (match shape or null),
            colorOf(replayPlayerIndex), wipeLines(teamWave) -> [{t, text}],
            labels: {play, pause, speed, follow, whole, time, events, colTime, colEvent, death(p, k), largeKill(z), zedTime,
                     legend: {players, trash, medium, large, boss, robot, death, trader}, note},
            state: {speed, follow, t} (kept between redraws), h (element helper)} */
  function view(el, opts) {
    const h = opts.h, L = opts.labels, rp = opts.rp, w = rp.waves[opts.wave], st = opts.state;
    const types = rp.types;
    const typeOf = i => types[i] || { name: '?', size: 'trash' };
    const deaths = deathPlaces(w), kills = largeKillPlaces(w), zts = zedTimes(w);
    const wipe = (opts.wipeLines ? opts.wipeLines(w.teamWave) : []) || [];
    const nameOf = i => (rp.players[i] ? rp.players[i].name : '?');
    if (!(st.t >= 0 && st.t <= w.end)) st.t = 0;

    // controls
    const bar = h('div', 'rp-controls');
    const play = h('button', 'btn small rp-play', L.play);
    play.type = 'button';
    const speed = h('select', 'rp-speed');
    speed.setAttribute('aria-label', L.speed);
    [0.5, 1, 2, 4, 8].forEach(v => { const o = h('option', null, v + '×'); o.value = String(v); if (v === st.speed) o.selected = true; speed.appendChild(o); });
    const follow = h('select', 'rp-follow');
    follow.setAttribute('aria-label', L.follow);
    const all = h('option', null, L.whole); all.value = ''; follow.appendChild(all);
    rp.players.forEach((p, i) => {
      if (!w.frames.some(f => f.P.some(x => x.i === i))) return;
      const o = h('option', null, p.name); o.value = String(i); if (String(i) === st.follow) o.selected = true; follow.appendChild(o);
    });
    const clock = h('span', 'rp-clock', '');
    const speedBox = h('label', 'rp-field'); speedBox.appendChild(h('span', 'muted', L.speed)); speedBox.appendChild(speed);
    const followBox = h('label', 'rp-field'); followBox.appendChild(h('span', 'muted', L.follow)); followBox.appendChild(follow);
    [play, clock, speedBox, followBox].forEach(x => bar.appendChild(x));
    el.appendChild(bar);

    // the map
    const stage = h('div', 'rp-stage');
    const canvas = document.createElement('canvas');
    canvas.className = 'rp-canvas';
    canvas.setAttribute('role', 'img');
    canvas.setAttribute('aria-label', L.mapLabel);
    stage.appendChild(canvas);
    el.appendChild(stage);

    // the time line: seek bar and markers
    const line = h('div', 'rp-line');
    const track = h('div', 'rp-track');
    zts.forEach(([a, b]) => {
      const band = h('span', 'rp-zt');
      band.style.left = (a / Math.max(1, w.end) * 100) + '%';
      band.style.width = Math.max(0.3, (b - a) / Math.max(1, w.end) * 100) + '%';
      band.title = L.zedTime + ' ' + mmss(a);
      track.appendChild(band);
    });
    const marks = [];
    deaths.forEach(d => marks.push({ t: d.t, cls: 'rp-mark death', text: L.death(nameOf(d.i), (w.events.find(e => e.kind === 'death' && e.t === d.t && num(e.a) === d.i) || {}).b || '') }));
    kills.forEach(k => marks.push({ t: k.t, cls: 'rp-mark large', text: L.largeKill(typeOf(k.type).name) }));
    wipe.forEach(x => marks.push({ t: x.t, cls: 'rp-mark wipe', text: x.text }));
    marks.forEach(mk => {
      const b = h('button', mk.cls);
      b.type = 'button';
      b.style.left = (mk.t / Math.max(1, w.end) * 100) + '%';
      b.title = mmss(mk.t) + '  ' + mk.text;
      b.setAttribute('aria-label', b.title);
      b.onclick = () => seek(Math.max(0, mk.t - 2));
      track.appendChild(b);
    });
    line.appendChild(track);
    const range = document.createElement('input');
    range.type = 'range';
    range.className = 'rp-seek';
    range.min = '0';
    range.max = String(w.end);
    range.step = '0.1';
    range.value = String(st.t);
    range.setAttribute('aria-label', L.time);
    line.appendChild(range);
    el.appendChild(line);

    // legend
    const legend = h('div', 'rp-legend');
    const key = (cls, text) => { const s = h('span', 'rp-key'); s.appendChild(h('span', 'rp-dot ' + cls)); s.appendChild(document.createTextNode(text)); legend.appendChild(s); };
    key('player', L.legend.players);
    key('trash', L.legend.trash);
    key('medium', L.legend.medium);
    key('large', L.legend.large);
    if (types.some(x => x.size === 'boss')) key('boss', L.legend.boss);
    if (types.some(x => x.size === 'robot')) key('robot', L.legend.robot);
    key('death', L.legend.death);
    if (opts.shape && opts.shape.traders.length) key('trader', L.legend.trader);
    el.appendChild(legend);
    el.appendChild(h('p', 'note', L.note));

    // events as a table: a row moves the replay to that moment
    const rows = marks.concat(zts.map(([a]) => ({ t: a, text: L.zedTime }))).sort((a, b) => a.t - b.t);
    if (rows.length) {
      const wrap = h('div', 'table-wrap rp-events');
      const table = h('table');
      const thead = h('thead'); const trh = h('tr');
      trh.appendChild(h('th', 'num', L.colTime)); trh.appendChild(h('th', null, L.colEvent));
      thead.appendChild(trh); table.appendChild(thead);
      const tbody = h('tbody');
      rows.forEach(r => {
        const tr = h('tr');
        tr.tabIndex = 0;
        tr.appendChild(h('td', 'num', mmss(r.t)));
        tr.appendChild(h('td', null, r.text));
        const go = () => { seek(Math.max(0, r.t - 2)); stage.scrollIntoView({ block: 'nearest' }); };
        tr.onclick = go;
        tr.onkeydown = ev => { if (ev.key === 'Enter' || ev.key === ' ') { ev.preventDefault(); go(); } };
        tbody.appendChild(tr);
      });
      table.appendChild(tbody);
      wrap.appendChild(table);
      el.appendChild(h('div', 'rp-events-head', L.events));
      el.appendChild(wrap);
    }

    // where things are: the map's floor and everything that moved in this wave
    let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
    const take = (x, y) => { if (x < minX) minX = x; if (x > maxX) maxX = x; if (y < minY) minY = y; if (y > maxY) maxY = y; };
    w.frames.forEach(f => { f.P.forEach(p => take(p.x, p.y)); f.Z.forEach(z => take(z.x, z.y)); f.L.forEach(z => take(z.x, z.y)); });
    if (opts.shape) {
      // only the floor near this wave's action, so a big map does not shrink everything
      const pad = 3000;
      opts.shape.points.forEach(([x, y]) => { if (x > minX - pad && x < maxX + pad && y > minY - pad && y < maxY + pad) take(x, y); });
    }
    if (!isFinite(minX)) { minX = minY = -1000; maxX = maxY = 1000; }
    const PAD = 400;
    minX -= PAD; minY -= PAD; maxX += PAD; maxY += PAD;

    const css = getComputedStyle(document.body);
    const cv = (n, d) => (css.getPropertyValue(n) || '').trim() || d;
    const C = {
      bg: cv('--raised', '#1b2129'), floor: cv('--floor', 'rgba(160,172,190,0.16)'), text: cv('--text', '#e6e9ee'),
      muted: cv('--muted', '#8c96a4'), death: cv('--death', '#eb6263'), trader: cv('--trader', '#5fb3d9'), surface: cv('--surface', '#11161c')
    };

    let W = 0, H = 0, dpr = 1;
    function size() {
      const width = Math.max(260, Math.min(stage.clientWidth || 640, 960));
      const aspect = (maxY - minY) / Math.max(1, maxX - minX);
      W = width;
      H = Math.round(Math.max(260, Math.min(width * Math.min(Math.max(aspect, 0.55), 1), 620)));
      dpr = window.devicePixelRatio || 1;
      canvas.width = Math.round(W * dpr);
      canvas.height = Math.round(H * dpr);
      canvas.style.width = W + 'px';
      canvas.style.height = H + 'px';
    }

    function draw() {
      const ctx = canvas.getContext('2d');
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.fillStyle = C.bg;
      ctx.fillRect(0, 0, W, H);
      const f = frameAt(w, st.t);
      // the view: the whole action, or zoomed on one player
      let s = Math.min(W / (maxX - minX), H / (maxY - minY));
      let cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
      if (st.follow !== '') {
        const me = f.P.find(p => String(p.i) === st.follow);
        // about 35 m across around the player, closer if the whole view already is
        if (me) { s = Math.max(s * 2.5, Math.min(W, H) / 3500); cx = me.x; cy = me.y; }
      }
      const X = x => W / 2 + (x - cx) * s, Y = y => H / 2 + (y - cy) * s;
      if (opts.shape) {
        ctx.fillStyle = C.floor;
        const cs = opts.shape.cell * s;
        opts.shape.points.forEach(([x, y]) => { ctx.fillRect(X(x - opts.shape.cell / 2), Y(y - opts.shape.cell / 2), cs + 0.5, cs + 0.5); });
        ctx.fillStyle = C.trader;
        opts.shape.traders.forEach(([x, y]) => {
          const px = X(x), py = Y(y);
          ctx.beginPath(); ctx.moveTo(px, py - 7); ctx.lineTo(px + 7, py); ctx.lineTo(px, py + 7); ctx.lineTo(px - 7, py); ctx.closePath(); ctx.fill();
        });
      }
      // ZED time tints the map
      const inZT = zts.some(([a, b]) => st.t >= a && st.t <= b);
      if (inZT) {
        ctx.fillStyle = 'rgba(90, 150, 255, 0.10)';
        ctx.fillRect(0, 0, W, H);
        ctx.fillStyle = '#7fb2ff';
        ctx.font = '600 12px system-ui, sans-serif';
        ctx.textAlign = 'right';
        ctx.fillText(L.zedTime, W - 10, 18);
      }
      // small and medium zeds
      f.Z.forEach(z => {
        const sty = SIZE_STYLE[typeOf(z.type).size] || SIZE_STYLE.trash;
        ctx.fillStyle = sty.color;
        ctx.beginPath(); ctx.arc(X(z.x), Y(z.y), sty.r, 0, Math.PI * 2); ctx.fill();
      });
      // large zeds and bosses: size, health left as a ring, red halo when enraged
      ctx.textAlign = 'left';
      ctx.font = '600 10px system-ui, sans-serif';
      f.L.forEach(z => {
        const ty = typeOf(z.type), sty = SIZE_STYLE[ty.size] || SIZE_STYLE.large;
        const px = X(z.x), py = Y(z.y);
        if (z.rage) { ctx.fillStyle = 'rgba(229, 72, 77, 0.28)'; ctx.beginPath(); ctx.arc(px, py, sty.r + 7, 0, Math.PI * 2); ctx.fill(); }
        ctx.fillStyle = sty.color;
        ctx.beginPath(); ctx.arc(px, py, sty.r, 0, Math.PI * 2); ctx.fill();
        ctx.strokeStyle = C.surface; ctx.lineWidth = 2; ctx.stroke();
        ctx.strokeStyle = C.text; ctx.lineWidth = 2;
        ctx.beginPath(); ctx.arc(px, py, sty.r + 3, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0, Math.min(1, z.hpPct / 100))); ctx.stroke();
        ctx.fillStyle = C.text;
        ctx.fillText(initials(ty.name), px + sty.r + 5, py - sty.r - 1);
      });
      // a large zed killed: a ring for a moment where it fell
      kills.forEach(k => {
        const age = st.t - k.t;
        if (age < 0 || age > 1.5) return;
        ctx.strokeStyle = 'rgba(255, 200, 80,' + (1 - age / 1.5).toFixed(2) + ')';
        ctx.lineWidth = 2;
        ctx.beginPath(); ctx.arc(X(k.x), Y(k.y), 8 + age * 14, 0, Math.PI * 2); ctx.stroke();
      });
      // deaths so far this wave
      ctx.strokeStyle = C.death; ctx.lineWidth = 2.5;
      deaths.forEach(d => {
        if (d.t > st.t) return;
        const px = X(d.x), py = Y(d.y);
        ctx.beginPath(); ctx.moveTo(px - 6, py - 6); ctx.lineTo(px + 6, py + 6); ctx.moveTo(px + 6, py - 6); ctx.lineTo(px - 6, py + 6); ctx.stroke();
      });
      // players: colour, facing, health (inner ring) and armor (outer ring), name
      ctx.font = '600 11px system-ui, sans-serif';
      ctx.textAlign = 'center';
      f.P.forEach(p => {
        const px = X(p.x), py = Y(p.y), col = opts.colorOf(p.i);
        const a = p.yaw * Math.PI / 180;
        ctx.strokeStyle = col; ctx.lineWidth = 2;
        ctx.beginPath(); ctx.moveTo(px, py); ctx.lineTo(px + Math.cos(a) * 18, py + Math.sin(a) * 18); ctx.stroke();
        ctx.fillStyle = col;
        ctx.beginPath(); ctx.arc(px, py, 6.5, 0, Math.PI * 2); ctx.fill();
        ctx.strokeStyle = C.surface; ctx.lineWidth = 2; ctx.stroke();
        ctx.strokeStyle = '#3ecf6e'; ctx.lineWidth = 2;
        ctx.beginPath(); ctx.arc(px, py, 9.5, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0, Math.min(1, p.hp / 100))); ctx.stroke();
        if (p.armor > 0) {
          ctx.strokeStyle = '#5aa9ff'; ctx.lineWidth = 1.5;
          ctx.beginPath(); ctx.arc(px, py, 12.5, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0, Math.min(1, p.armor / 100))); ctx.stroke();
        }
        ctx.fillStyle = C.text;
        ctx.fillText(nameOf(p.i), px, py - 17);
      });
      clock.textContent = mmss(st.t) + ' / ' + mmss(w.end);
      if (document.activeElement !== range) range.value = String(st.t);
    }

    // playback
    let playing = false, last = 0;
    function tick(now) {
      if (!canvas.isConnected) { playing = false; return; }
      if (!playing) return;
      const dt = last ? Math.min(0.25, (now - last) / 1000) : 0;
      last = now;
      st.t = Math.min(w.end, st.t + dt * st.speed);
      draw();
      if (st.t >= w.end) { setPlaying(false); return; }
      requestAnimationFrame(tick);
    }
    function setPlaying(on) {
      playing = on;
      play.textContent = on ? L.pause : L.play;
      play.setAttribute('aria-pressed', on ? 'true' : 'false');
      if (on) {
        if (st.t >= w.end) st.t = 0;
        last = 0;
        requestAnimationFrame(tick);
      }
    }
    function seek(t) { st.t = Math.max(0, Math.min(w.end, t)); draw(); }
    play.onclick = () => setPlaying(!playing);
    speed.onchange = () => { st.speed = Number(speed.value) || 1; };
    follow.onchange = () => { st.follow = follow.value; draw(); };
    range.oninput = () => seek(Number(range.value));

    let lastW = 0;
    const fit = () => { const cw = stage.clientWidth; if (cw && Math.abs(cw - lastW) > 4) { lastW = cw; size(); draw(); } };
    if (typeof ResizeObserver !== 'undefined') new ResizeObserver(fit).observe(stage);
    requestAnimationFrame(() => { size(); draw(); lastW = stage.clientWidth; });
  }

  root.CDStatsReplay = { isReplay, keyOf, parse, view, zedTimes, deathPlaces, frameAt, initials };
})(typeof self !== 'undefined' ? self : this);
