// Puzzles on a grid. Each borrows a mechanic people already play by the hundred million
// and dresses it in what the place is about.
(function () {
  const HX = window.HX, { h, img, sfx } = HX;
  const S = () => HX.S;
  // The biggest cell that fits `cols` across and `rows` down. The desk already stands when a game is built (core.js, `begin`), so the
  // body is exactly what is left; from it go its padding, the painted frame (HX.FRAME) and `beside`: what else stands in the scene.
  const fit = (ctx, cols, rows, beside, max) => Math.max(20, Math.min(max || 70, Math.floor((ctx.body.clientWidth - 58) / cols) - 3, Math.floor((ctx.body.clientHeight - 16 - HX.FRAME() - (beside || 0)) / rows) - 3));

  // ---------- Standing Stones: five champions, like Queens ----------
  HX.games.queens = function (ctx) {
    const L = HX.L.queens, n = L.n, st = L.lands.map((r) => r.map(() => 0));
    // Past five peoples stand those the fallen stone belongs to, and the drowned. A land of -1 is a pit: nobody's, and nobody stands there.
    const PEOPLE = ['Humans', 'Orcs', 'Skeletons', 'Demons', 'Beastfolk', 'Nameless', 'Drowned'].slice(0, n);
    const LAND = ['land-0', 'land-1', 'land-2', 'land-3', 'land-4', 'land-rune', 'g-water'], WHO = ['p-0', 'p-1', 'p-2', 'p-3', 'p-4', 'c-waiter', 'c-edric'];
    // The lowest notch has one fighter standing already; he is right, and he stays.
    const set = L.given == null ? -1 : L.given, field = L.lands.flat().filter((v) => v >= 0).length;
    const stand = () => { if (set >= 0) st[set][L.sol[set]] = 2; };
    const c = fit(ctx, n, n, n > 5 ? 66 : 38, 72), step = c + 2;
    const board = h('div.board.q', { style: { gridTemplateColumns: 'repeat(' + n + ',' + c + 'px)', '--c': c + 'px' } });
    const cells = [], at = (r, col) => (L.lands[r] || [])[col];
    L.lands.forEach((row, r) => row.forEach((land, col) => {
      // One painted ground per people, laid across the whole board so a land reads as one piece, with a dark seam where two lands meet.
      const seam = [[r - 1, col, '0 3px'], [r + 1, col, '0 -3px'], [r, col - 1, '3px 0'], [r, col + 1, '-3px 0']].filter(([y, x]) => at(y, x) !== land).map((e) => 'inset ' + e[2] + ' 0 #0a0807');
      if (land < 0) { const pit = h('div.cell.pit', { style: { width: c + 'px', height: c + 'px' } }); cells.push(pit); return board.append(pit); }
      const el = h('button.cell.land' + land, { style: { width: c + 'px', height: c + 'px', backgroundImage: 'url(' + HX.A(LAND[land]) + ')', backgroundSize: n * step + 'px', backgroundPosition: -col * step + 'px ' + -r * step + 'px', boxShadow: seam.join(','), zIndex: r + 1 }, on: { click: () => { if (r === set && col === L.sol[set]) return sfx('combat_block_2', 0.35); st[r][col] = st[r][col] ? 0 : 2; sfx(st[r][col] ? 'stamp_slam' : 'ui_unequip', 0.45); draw(); } } });
      cells.push(el); board.append(el);
    }));
    ctx.body.append(h('div.legend' + (n > 5 ? '.many' : ''), PEOPLE.map((p, i) => h('span', { style: { backgroundImage: 'linear-gradient(rgba(10,8,6,.3),rgba(10,8,6,.3)),url(' + HX.A(LAND[i]) + ')' } }, img(WHO[i]), p))), HX.frame(board, 'empty', 'glory-bronze'));
    function draw() {
      const q = []; st.forEach((row, r) => row.forEach((v, col) => { if (v === 2) q.push([r, col]); }));
      const bad = new Set(), shut = new Set(); let why = '';
      q.forEach((a, i) => q.forEach((b, j) => {
        if (i >= j) return;
        if (a[0] === b[0] || a[1] === b[1] || L.lands[a[0]][a[1]] === L.lands[b[0]][b[1]] || (Math.abs(a[0] - b[0]) <= 1 && Math.abs(a[1] - b[1]) <= 1)) { bad.add(a[0] * n + a[1]); bad.add(b[0] * n + b[1]);
          why = why || (a[0] === b[0] ? 'Two in one row. Take one off.' : a[1] === b[1] ? 'Two in one column. Take one off.' : L.lands[a[0]][a[1]] === L.lands[b[0]][b[1]] ? 'Two on one land. Take one off.' : 'Two side by side. Take one off.'); }
      }));
      // Where a fighter forbids another, the ground goes dark: the rule is seen, not read.
      q.forEach((a) => cells.forEach((_, i) => { const r = Math.floor(i / n), x = i % n; if (at(r, x) >= 0 && st[r][x] !== 2 && (r === a[0] || x === a[1] || at(r, x) === at(a[0], a[1]) || (Math.abs(r - a[0]) <= 1 && Math.abs(x - a[1]) <= 1))) shut.add(i); }));
      cells.forEach((el, i) => {
        const v = st[Math.floor(i / n)][i % n];
        if (el._v !== v) { el._v = v; el.replaceChildren(v === 2 ? img(WHO[L.lands[Math.floor(i / n)][i % n]], 'pawn') : ''); }
        el.classList.toggle('bad', bad.has(i)); el.classList.toggle('shut', shut.has(i));
      });
      if (bad.size && !draw.bad) sfx('combat_block_2', 0.4); draw.bad = bad.size;
      ctx.info('Standing: ' + q.length + ' of ' + n + '. ' + (why || (!q.length ? 'Tap a square: a fighter stands there.' : q.length < n && shut.size + q.length === field ? 'No room left. Take someone off and try another way.' : 'Nobody may stand on the dark squares.')));
      if (q.length === n && !bad.size) ctx.win({ text: 'They rose as one. The ground inside the ring shuddered and spat out what had been buried in it.' });
    }
    ctx.btn('Restart', 'smoke', () => { st.forEach((row) => row.fill(0)); stand(); draw(); }, { snd: 'ui_cancel', tool: true });
    ctx.hintBtn(() => {
      const r = L.sol.findIndex((col, row) => st[row][col] !== 2);
      if (r < 0) return; st[r] = st[r].map(() => 0); st[r][L.sol[r]] = 2; sfx('stamp_slam', 0.5); draw();
    });
    stand(); draw();
  };

  // ---------- Pine Trail: one stroke through every clearing, like Zip ----------
  HX.games.zip = function (ctx) {
    // L.logs: fallen trunks. The trail goes round them, and they are not among the clearings to walk.
    const L = HX.L.zip, n = L.n, sol = L.path.map(([r, c]) => r * n + c), logs = new Set((L.logs || []).map(([r, c]) => r * n + c)), all = sol.length;
    const mark = {}; L.marks.forEach((i, k) => { mark[sol[i]] = k + 1; });
    const c = fit(ctx, n, n, 0, 72), step = c + 3;
    let path = [sol[0]], down = false, word = '';
    const board = h('div.board.zp', { style: { gridTemplateColumns: 'repeat(' + n + ',' + c + 'px)' } });
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('width', n * step); svg.setAttribute('height', n * step);
    const line = document.createElementNS('http://www.w3.org/2000/svg', 'polyline');
    line.setAttribute('fill', 'none'); line.setAttribute('stroke', '#3a1606'); line.setAttribute('stroke-width', c * 0.3); line.setAttribute('stroke-linecap', 'round'); line.setAttribute('stroke-linejoin', 'round'); line.setAttribute('opacity', '.9');
    line.style.filter = 'drop-shadow(0 0 6px #FF7A1E)';
    // The trail is scorched earth with live embers running down the middle.
    const core = line.cloneNode(); core.setAttribute('stroke', '#FFC46B'); core.setAttribute('stroke-width', c * 0.09); core.setAttribute('stroke-dasharray', c * 0.16 + ' ' + c * 0.2); core.setAttribute('class', 'ember'); core.style.filter = 'none';
    svg.append(line, core);
    const cells = [];
    for (let i = 0; i < n * n; i++) { const el = h('div.cell' + (logs.has(i) ? '.log' : ''), { 'data-i': i, style: { width: c + 'px', height: c + 'px' } }, mark[i] ? h('span.mk' + (mark[i] === L.marks.length ? '.end' : ''), mark[i]) : null); cells.push(el); board.append(el); }
    board.append(svg);
    ctx.body.append(HX.frame(board, 'uncommon', 'mine-iron'));
    const adj = (a, b) => Math.abs(Math.floor(a / n) - Math.floor(b / n)) + Math.abs(a % n - b % n) === 1;
    function draw() {
      const last = path[path.length - 1];
      cells.forEach((el, i) => { const on = path.includes(i); el.classList.toggle('on', on); el.classList.toggle('head', i === last); el.classList.toggle('lit', on && !!mark[i]); });
      const pts = path.map((i) => ((i % n) * step + c / 2) + ',' + (Math.floor(i / n) * step + c / 2)).join(' '); line.setAttribute('points', pts); core.setAttribute('points', pts);
      ctx.info('Walked ' + path.length + ' of ' + all + '. ' + (word || 'Lanterns go in order. The trail must end on lantern #' + L.marks.length + '.'));
      if (path.length === all && mark[path[path.length - 1]] === L.marks.length) { down = false; ctx.win({ text: 'The trail is found. Tomorrow it will be somewhere else: the pines do not like being remembered.' }); }
    }
    function at(e) { const el = document.elementFromPoint(e.clientX, e.clientY); const cell = el && el.closest('.zp .cell'); return cell ? +cell.dataset.i : -1; }
    function refuse(i, w) { if (word === w) return; word = w; sfx('combat_block_2', 0.35); const el = cells[i]; el.classList.add('shake'); ctx.after(() => el.classList.remove('shake'), 340); draw(); }
    function touch(i) {
      if (i < 0 || logs.has(i)) return;
      const k = path.indexOf(i);
      if (k >= 0) { if (k < path.length - 1) { path = path.slice(0, k + 1); word = ''; sfx('swing_whoosh', 0.25); draw(); } return; }
      if (!adj(path[path.length - 1], i)) return;
      const next = path.filter((p) => mark[p]).length + 1;
      // The last lantern is the way out: it lets nobody in while a clearing is left. Before, the trail could run
      // through it, fill the whole board and win nothing, without a word (33 of the 44 full trails on this board).
      if (mark[i] && mark[i] !== next) return refuse(i, 'Too early: first comes lantern #' + next + '.');
      if (mark[i] === L.marks.length && path.length < all - 1) return refuse(i, 'This is the end of the trail. Walk every square first.');
      word = ''; path.push(i); sfx(mark[i] ? 'torch_ignite' : 'footstep_stone|footstep_stone|footstep_wood', mark[i] ? 0.5 : 0.35); draw();
    }
    // A quick finger skips cells between two reports: walk the line it drew, not only its ends.
    let was = null;
    function walk(e) {
      const pts = (e.getCoalescedEvents && e.getCoalescedEvents()) || [];
      (pts.length ? pts : [e]).forEach((p) => {
        const n = Math.max(1, Math.ceil(Math.hypot(p.clientX - was.clientX, p.clientY - was.clientY) / (c / 3)));
        for (let k = 1; k <= n; k++) touch(at({ clientX: was.clientX + (p.clientX - was.clientX) * k / n, clientY: was.clientY + (p.clientY - was.clientY) * k / n }));
        was = { clientX: p.clientX, clientY: p.clientY };
      });
    }
    board.addEventListener('pointerdown', (e) => { down = true; was = { clientX: e.clientX, clientY: e.clientY }; touch(at(e)); });
    board.addEventListener('pointermove', (e) => { if (down) walk(e); });
    const up = () => { down = false; }; addEventListener('pointerup', up); ctx.off.push(() => removeEventListener('pointerup', up));
    ctx.btn('Restart', 'smoke', () => { path = [sol[0]]; word = ''; draw(); }, { snd: 'ui_cancel', tool: true });
    ctx.hintBtn(() => { let k = 0; while (k < path.length && path[k] === sol[k]) k++; path = sol.slice(0, Math.min(sol.length - 1, k + 5)); word = ''; draw(); });
    draw();
  };

  // ---------- Root Burrow: pull the roots out in order, like Arrows ----------
  HX.games.arrows = function (ctx) {
    const L = HX.L.arrows, W = L.w, H = L.h, c = fit(ctx, W, H, 0, 62);
    const D = { U: [-1, 0], D: [1, 0], L: [0, -1], R: [0, 1] }, ANG = { R: 0, D: 90, L: 180, U: 270 };
    const alive = new Set(L.roots.map((_, i) => i)); const NOISE = L.lives || 3; let lives = NOISE;
    const occ = {}; L.roots.forEach((r, i) => r.cells.forEach(([y, x]) => { occ[y + ',' + x] = i; }));
    const field = h('div.arf', { style: { width: W * c + 'px', height: H * c + 'px' } });
    // Each root is one painted sprite: a torn end, a body that stretches, and a bone spike that shows where it will go.
    const groups = L.roots.map((r, i) => {
      const n = r.cells.length, ys = r.cells.map((p) => p[0]), xs = r.cells.map((p) => p[1]);
      const cx = (Math.min(...xs) + Math.max(...xs) + 1) / 2 * c, cy = (Math.min(...ys) + Math.max(...ys) + 1) / 2 * c;
      const g = h('button.root', { 'aria-label': 'Root', style: { width: n * c + 'px', height: c + 'px', left: cx - n * c / 2 + 'px', top: cy - c / 2 + 'px', '--a': ANG[r.d] + 'deg', '--c': c + 'px', '--d': -(i * 0.37 % 3) + 's' }, on: { click: () => pull(i, g) } }, h('i'));
      field.append(g); return g;
    });
    ctx.body.append(HX.frame(h('div.board.ar', field), 'common', 'dungeon-iron'));
    function free(i) {
      const r = L.roots[i], [dy, dx] = D[r.d]; let [y, x] = r.cells[r.cells.length - 1]; y += dy; x += dx;
      while (y >= 0 && y < H && x >= 0 && x < W) { const j = occ[y + ',' + x]; if (j != null && alive.has(j)) return false; y += dy; x += dx; }
      return true;
    }
    function draw() { ctx.info('Roots: ' + alive.size + '. Noise: ' + (NOISE - lives) + ' of ' + NOISE + '. Tap a root with a free way ahead.'); }
    function pull(i, g) {
      if (!alive.has(i) || ctx.over) return;
      if (!free(i)) {
        lives--; sfx('wood_splinter', 0.6); if (lives === 1) sfx('creature_growl', 0.3);
        g.classList.remove('no'); void g.offsetWidth; g.classList.add('no'); ctx.after(() => g.classList.remove('no'), 420); draw();
        if (!lives) ctx.lose({ title: 'The forest heard', art: 'spot-burrow', text: 'Roots grow towards footsteps, and yours were loud. You may stand. You may not leave.' });
        return;
      }
      alive.delete(i); sfx('veg_toss', 0.6); sfx('swing_whoosh', 0.35); g.classList.add('gone'); draw();
      if (!alive.size) ctx.win({ text: 'The burrow is empty. Something in the deep breathed out and moved closer.' });
    }
    ctx.hintBtn(() => { const i = [...alive].find(free); if (i == null) return; const g = groups[i]; g.classList.add('hint'); ctx.after(() => g.classList.remove('hint'), 1800); });
    draw();
  };

  // ---------- Drowned Yard: lay the slabs, like Block Blast ----------
  HX.games.blocks = function (ctx) {
    const P = HX.tune(ctx, 'blocks'), N = 8, GOAL = P.goal, c = fit(ctx, N, N, ctx.demo ? 78 : innerHeight <= 700 ? 98 : 124, 44);
    const SH = [[[1]], [[1, 1]], [[1], [1]], [[1, 1, 1]], [[1], [1], [1]], [[1, 1], [1, 1]], [[1, 0], [1, 1]], [[0, 1], [1, 1]], [[1, 1], [1, 0]], [[1, 1], [0, 1]], [[1, 1, 1], [0, 1, 0]], [[1, 1, 1, 1]], [[1], [1], [1], [1]], [[1, 0], [1, 0], [1, 1]], [[1, 1, 1], [1, 0, 0]], [[1, 1, 1], [1, 1, 1]]];
    const g = []; for (let r = 0; r < N; r++) g.push(Array(N).fill(0));
    // The yard is half paved already: rows that want one or two slabs to sink.
    [[7, [0, 1, 2, 3, 5, 6, 7]], [6, [0, 1, 2, 5, 6, 7]], [5, [0, 6, 7]], [4, [7]], [0, [0, 1, 2, 3, 4]], [1, [0, 1]]].forEach(([r, cs]) => cs.forEach((x) => { g[r][x] = 1; }));
    for (let r = 2; r < 6; r++) g[r][3] = g[r][3] || (r !== 3 ? 1 : 0);
    // Another yard every go: the same holes, moved along and turned over. By four the wide hole would tear in two at the edge.
    if (!ctx.demo) {
      const by = HX.pick([0, 1, 2, 3, 5, 6, 7]), was = g.map((r) => r.slice()), [fx, fy, turn] = [HX.rnd(2), HX.rnd(2), HX.rnd(2)];
      for (let r = 0; r < N; r++) for (let x = 0; x < N; x++) { const a = fy ? N - 1 - r : r, b = fx ? N - 1 - x : x; g[turn ? b : a][turn ? a : b] = was[r][(x - by + N) % N]; }
    }
    for (let k = 0; k < P.extra; k++) { const free = []; g.forEach((row, r) => row.forEach((v, x) => { if (!v) free.push([r, x]); })); const [r, x] = HX.pick(free); g[r][x] = 1; }
    const pile = P.small ? SH.slice(0, 10) : SH;
    let lines = 0, tray = [];
    const board = h('div.board.bl', { style: { gridTemplateColumns: 'repeat(' + N + ',' + c + 'px)' } }), cells = [];
    for (let i = 0; i < N * N; i++) { const el = h('div.cell', { style: { width: c + 'px', height: c + 'px' } }); cells.push(el); board.append(el); }
    const trayEl = h('div.tray');
    ctx.body.append(HX.frame(board, 'rare', 'dungeon-silver'), trayEl);
    const can = (sh, r0, c0) => sh.every((row, r) => row.every((v, x) => !v || (r0 + r >= 0 && r0 + r < N && c0 + x >= 0 && c0 + x < N && !g[r0 + r][c0 + x])));
    const anyFit = (sh) => { for (let r = 0; r < N; r++) for (let x = 0; x < N; x++) if (can(sh, r, x)) return true; return false; };
    function draw(hl, ok) {
      cells.forEach((el, i) => { const r = Math.floor(i / N), x = i % N; el.className = 'cell' + (g[r][x] ? ' f' : ''); });
      (hl || []).forEach(([r, x]) => { if (r >= 0 && r < N && x >= 0 && x < N) cells[r * N + x].classList.add(ok ? 'h' : 'hb'); });
      ctx.info('Rows on the bottom: ' + lines + ' of ' + GOAL + '. Drag a slab and fill a row.');
    }
    function deal() {
      tray = [0, 1, 2].map((k) => ({ sh: ctx.demo ? SH[ctx.demo.slabs[k]] : HX.pick(pile), used: false }));
      if (!tray.some((p) => anyFit(p.sh))) tray[0].sh = SH[0];
      trayEl.replaceChildren(...tray.map((p, k) => {
        const el = h('div.pc', { style: { gridTemplateColumns: 'repeat(' + p.sh[0].length + ',auto)' } }, p.sh.flat().map((v) => h('i' + (v ? '.f' : ''))));
        el.addEventListener('pointerdown', (e) => grab(e, p, el)); p.el = el; return el;
      }));
    }
    function grab(e, p, el) {
      if (p.used || ctx.over) return; e.preventDefault();
      const sh = p.sh, w = sh[0].length, hh = sh.length;
      const ghost = h('div.pc.drag', { style: { gridTemplateColumns: 'repeat(' + w + ',' + c + 'px)', gap: '3px' } }, sh.flat().map((v) => h('i' + (v ? '.f' : ''), { style: { width: c + 'px', height: c + 'px' } })));
      document.body.append(ghost); el.style.opacity = 0.25; sfx('ui_equip', 0.4);
      let target = null;
      const move = (ev) => {
        const gx = ev.clientX - (w * (c + 3)) / 2, gy = ev.clientY - hh * (c + 3) - 46;
        ghost.style.left = gx + 'px'; ghost.style.top = gy + 'px';
        const b = cells[0].getBoundingClientRect(), c0 = Math.round((gx - b.left) / (c + 3)), r0 = Math.round((gy - b.top) / (c + 3));
        const cellsHit = []; sh.forEach((row, r) => row.forEach((v, x) => { if (v) cellsHit.push([r0 + r, c0 + x]); }));
        const inside = r0 > -hh && r0 < N && c0 > -w && c0 < N, ok = can(sh, r0, c0);
        target = ok ? [r0, c0] : null; draw(inside ? cellsHit : [], ok);
      };
      const up = () => {
        removeEventListener('pointermove', move); removeEventListener('pointerup', up); removeEventListener('pointercancel', up);
        ghost.remove(); el.style.opacity = '';
        if (target) { sh.forEach((row, r) => row.forEach((v, x) => { if (v) g[target[0] + r][target[1] + x] = 1; })); p.used = true; el.classList.add('used'); sfx('stamp_slam', 0.5); sfx('veg_splat', 0.35); settle(); } else { sfx('ui_unequip', 0.3); draw(); }
      };
      addEventListener('pointermove', move); addEventListener('pointerup', up); addEventListener('pointercancel', up); move(e);
    }
    function settle() {
      const rows = [], cols = [];
      for (let r = 0; r < N; r++) if (g[r].every(Boolean)) rows.push(r);
      for (let x = 0; x < N; x++) if (g.every((row) => row[x])) cols.push(x);
      draw();
      const n = rows.length + cols.length;
      if (n) {
        sfx('rock_crumble', 0.5); sfx('debris_settle', 0.4);
        rows.forEach((r) => { for (let x = 0; x < N; x++) cells[r * N + x].classList.add('clr'); });
        cols.forEach((x) => { for (let r = 0; r < N; r++) cells[r * N + x].classList.add('clr'); });
        rows.forEach((r) => { g[r] = Array(N).fill(0); }); cols.forEach((x) => g.forEach((row) => { row[x] = 0; }));
        lines += n;
      }
      ctx.after(() => {
        draw();
        if (lines >= GOAL) return ctx.win({ text: 'The rows are down. Those under them lie still at last. That is rare here.' });
        if (tray.every((p) => p.used)) { deal(); sfx('shell_shuffle', 0.45); }
        if (!tray.some((p) => !p.used && anyFit(p.sh))) ctx.lose({ title: 'Nowhere to lay', art: 'spot-graves', text: 'The slabs ran out before the water did. The dead shifted and sat back up.' });
      }, n ? 420 : 0);
    }
    deal(); draw();
  };

  // ---------- Old Mill: grind bone into a die, like 2048 ----------
  HX.games.merge = function (ctx) {
    // JAM stands in the cell that is stuck: nothing slides through it.
    const P = HX.tune(ctx, 'merge'), N = 4, GOAL = P.goal, JAM = 99, c = fit(ctx, N, N, 42, 80);
    let g = Array(16).fill(0), moves = P.moves, top = Math.max(...P.stone);
    const empty = () => g.map((v, i) => (v ? -1 : i)).filter((i) => i >= 0);
    if (P.jam) g[HX.pick([5, 6, 9, 10])] = JAM;
    if (ctx.demo) g = ctx.demo.stone; else P.stone.forEach((v) => { g[HX.pick(empty())] = v; });
    const board = h('div.board.mg'), cells = [];
    for (let i = 0; i < 16; i++) { const el = h('div.cell'); cells.push(el); board.append(el); }
    board.style.setProperty('--c', c + 'px');
    const steps = h('div.steps');
    ctx.body.append(steps, HX.frame(board, 'common', 'fortune-iron'));
    function draw(fresh) {
      cells.forEach((el, i) => { el.className = 'cell' + (i === fresh ? ' new' : '') + (g[i] === JAM ? ' jam' : ''); el.replaceChildren(g[i] === JAM ? img('gate-seal-locked') : g[i] ? img('b-' + g[i]) : ''); });
      steps.replaceChildren(...Array.from({ length: GOAL }, (_, i) => i + 1).map((k) => img('b-' + k, (k <= top ? 'on' : '') + (k === GOAL ? ' goal' : ''))));
      ctx.info('Turns: ' + moves + '. Swipe: two of a kind fuse.');
    }
    function slide(dir) {
      if (ctx.over) return;
      let mg = false; const t0 = top, before = g.join(), idx = (r, k) => (dir === 'L' ? r * N + k : dir === 'R' ? r * N + N - 1 - k : dir === 'U' ? k * N + r : (N - 1 - k) * N + r);
      for (let r = 0; r < N; r++) {
        for (let from = 0; from < N; from++) {
          let to = from; while (to < N && g[idx(r, to)] !== JAM) to++;
          const line = []; for (let k = from; k < to; k++) if (g[idx(r, k)]) line.push(g[idx(r, k)]);
          for (let k = 0; k < line.length - 1; k++) if (line[k] === line[k + 1]) { line[k]++; line.splice(k + 1, 1); top = Math.max(top, line[k]); mg = true; }
          for (let k = from; k < to; k++) g[idx(r, k)] = line[k - from] || 0;
          from = to;
        }
      }
      if (g.join() === before) return;
      moves--; sfx(mg ? 'bone_crunch' : 'wheel_spin', mg ? 0.5 : 0.22, mg ? 1 : 0.7); if (top > t0) sfx('ui_upgrade_success', 0.5);
      const e = empty(), at = ctx.demo ? e[e.length - 1] : HX.pick(e); g[at] = ctx.demo || Math.random() < 0.9 ? 1 : 2; draw(at);
      if (top >= GOAL) return ctx.win({ art: 'b-' + GOAL, text: GOAL === 6 ? 'The bone is out. The brand is crooked: in the arena such a die gives itself away on the third throw. You have to live to the third.' : 'The bone is out. The miller has never seen one like it, and if he has, he will not say.' });
      const stuck = !empty().length && !g.some((v, i) => (i % N < N - 1 && v === g[i + 1]) || (i < 12 && v === g[i + N]));
      if (!moves || stuck) ctx.lose({ title: 'The stone stopped', art: 'spot-mill', text: 'Bones to crumbs, crumbs to dust. The mill has dust enough.' });
    }
    let p0 = null;
    board.addEventListener('pointerdown', (e) => { p0 = [e.clientX, e.clientY]; });
    const up = (e) => { if (!p0) return; const dx = e.clientX - p0[0], dy = e.clientY - p0[1]; p0 = null; if (Math.max(Math.abs(dx), Math.abs(dy)) < 22) return; slide(Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 'R' : 'L') : (dy > 0 ? 'D' : 'U')); };
    addEventListener('pointerup', up);
    const key = (e) => { const d = { ArrowLeft: 'L', ArrowRight: 'R', ArrowUp: 'U', ArrowDown: 'D' }[e.key]; if (d) { e.preventDefault(); slide(d); } };
    addEventListener('keydown', key);
    ctx.off.push(() => { removeEventListener('pointerup', up); removeEventListener('keydown', key); });
    if (!ctx.demo) HX._slide = slide;
    draw();
  };

  // ---------- Dry City: touch nothing that sits, like Minesweeper ----------
  HX.games.mines = function (ctx) {
    const W = 6, H = 7, M = 7, c = fit(ctx, W, H, 0, 58);
    let husk = null, open = new Set(), flag = new Set(), strikes = 0, flagMode = false;
    const board = h('div.board.mn', { style: { gridTemplateColumns: 'repeat(' + W + ',' + c + 'px)' } }), cells = [];
    const nb = (i) => { const r = Math.floor(i / W), x = i % W, out = []; for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) { if (!a && !b) continue; const y = r + a, z = x + b; if (y >= 0 && y < H && z >= 0 && z < W) out.push(y * W + z); } return out; };
    for (let i = 0; i < W * H; i++) { const el = h('button.cell', { style: { width: c + 'px', height: c + 'px' }, on: { click: () => tap(i) } }); cells.push(el); board.append(el); }
    ctx.body.append(HX.frame(board, 'empty', 'dungeon-bronze'));
    const safeTotal = W * H - M;
    const count = (i) => nb(i).filter((j) => husk.has(j)).length;
    function draw() {
      cells.forEach((el, i) => {
        const o = open.has(i); el.className = 'cell' + (o ? ' o' : '') + (flag.has(i) && !o ? ' flag' : '');
        if (!o) return el.replaceChildren();
        if (husk.has(i)) return el.replaceChildren(img('t-husk'));
        const n = count(i); el.classList.add('o' + Math.min(n, 5)); el.replaceChildren(n ? String(n) : '');
      });
      ctx.info('Searched ' + [...open].filter((i) => !husk || !husk.has(i)).length + ' of ' + safeTotal + '. Noise: ' + strikes + ' of 2. ' + (flagMode ? 'A tap marks where a husk sits.' : 'A number: how many husks are near.'));
    }
    const progress = () => [...open].filter((i) => !husk.has(i)).length / safeTotal;
    function tap(i) {
      if (ctx.over) return;
      if (!husk) { const ban = new Set([i, ...nb(i)]); husk = new Set(ctx.demo ? ctx.demo.husks : HX.shuffle([...Array(W * H).keys()].filter((j) => !ban.has(j))).slice(0, M)); }
      if (open.has(i)) return;
      if (flagMode) { flag.has(i) ? flag.delete(i) : flag.add(i); sfx('quill_scratch', 0.5); return draw(); }
      if (flag.has(i)) return;
      open.add(i);
      if (husk.has(i)) {
        strikes++; sfx('debris_settle', 0.7); sfx('teeth_clatter', 0.6); draw(); board.classList.add('shake'); ctx.after(() => board.classList.remove('shake'), 340);
        if (strikes >= 2) ctx.win({ mult: Math.max(0.1, 0.5 * progress()), title: 'Ran with half', art: 't-husk', text: 'The second crumbled louder than the first. Those who came back from here keep away from the well for a year.' });
        return;
      }
      sfx('footstep_wood|footstep_stone', 0.4);
      const q = [i]; while (q.length) { const j = q.pop(); if (count(j) === 0) nb(j).forEach((k) => { if (!open.has(k) && !husk.has(k)) { open.add(k); q.push(k); } }); }
      draw();
      if (progress() >= 1) ctx.win({ text: 'The house is clean. The dishes stayed on the table. You did not touch them. Right.' });
    }
    ctx.btn('Mark', 'smoke', (b) => { flagMode = !flagMode; b.classList.toggle('smoke', !flagMode); draw(); }, { snd: 'ui_toggle' });
    ctx.btn('Claim', 'gold', () => { if (!husk || progress() < 0.15) return HX.toast('You have found nothing yet.'); ctx.win({ mult: Math.max(0.1, 0.8 * progress()), title: 'Walked away', text: 'There are plenty of greedy ones here. They sit at the tables.' }); }, { snd: 'pouch_drop' });
    husk = null; cells.forEach((el) => el.replaceChildren()); ctx.info('Searched: 0 of ' + safeTotal + '. Noise: 0 of 2. Tap any floorboard: the first is quiet.');
  };

  // ---------- Horned Skull: dig by the number, like a dig-out event ----------
  HX.games.dig = function (ctx) {
    const N = 6, c = fit(ctx, N, N, 0, 60);
    const P = HX.tune(ctx, 'dig'), ART = { 3: 't-claw', 2: 't-bone', 1: 't-skull' }, wrong = P.lie ? 1 + HX.rnd(3) : 0;
    let strikes = P.strikes, found = 0, liar = -1;
    const part = {};
    if (ctx.demo) Object.assign(part, ctx.demo.part);
    else P.bones.map((len) => [len, ART[len]]).forEach(([len, art]) => {
      for (;;) {
        const hor = Math.random() < 0.5, r = HX.rnd(hor ? N : N - len + 1), x = HX.rnd(hor ? N - len + 1 : N), cs = [];
        for (let k = 0; k < len; k++) cs.push((r + (hor ? 0 : k)) * N + x + (hor ? k : 0));
        if (cs.some((i) => part[i])) continue;
        cs.forEach((i) => { part[i] = art; }); break;
      }
    });
    const total = Object.keys(part).length, open = new Set();
    const board = h('div.board.dg', { style: { gridTemplateColumns: 'repeat(' + N + ',' + c + 'px)' } }), cells = [];
    const dist = (i) => Math.min(...Object.keys(part).filter((j) => !open.has(+j)).map((j) => Math.max(Math.abs(Math.floor(i / N) - Math.floor(j / N)), Math.abs(i % N - j % N))));
    for (let i = 0; i < N * N; i++) { const el = h('button.cell', { style: { width: c + 'px', height: c + 'px' }, on: { click: () => hit(i) } }); cells.push(el); board.append(el); }
    ctx.body.append(HX.frame(board, 'common', 'mine-bronze'));
    const COL = ['', '#ff6a5a', '#f0b45c', '#d9cdb4', '#8fc0ff', '#6f8fb0'];
    function draw() {
      cells.forEach((el, i) => {
        if (!open.has(i)) return;
        el.classList.add('o');
        if (part[i]) { el.classList.add('hit'); el.replaceChildren(img(part[i])); } else { const d = found < total ? dist(i) + (i === liar ? 1 : 0) : 0; el.style.color = COL[Math.min(d, 5)]; el.textContent = d || ''; }
      });
      ctx.info('Strikes: ' + strikes + '. Found ' + found + ' of ' + total + '. The smaller the number, the closer the bone.');
    }
    function hit(i) {
      if (open.has(i) || ctx.over) return; open.add(i); strikes--;
      if (!part[i] && wrong && [...open].filter((j) => !part[j]).length === wrong) liar = i;
      if (part[i]) { found++; sfx('bone_crunch', 0.6); sfx('veg_bone', 0.5); } else sfx('pickaxe_hit|pickaxe_hit_2', 0.5, 0.9 + Math.random() * 0.25);
      draw();
      if (found === total) return ctx.win({ art: 't-claw', text: 'Every bone is here. The name on it has been scraped off with a claw. One just like it.' });
      if (!strikes) ctx.lose({ title: 'The ground kept it', art: 'spot-skull', text: 'So many pits, and all in the wrong place. The first of the brood lies where it lay.' });
    }
    draw();
  };

  // ---------- Lost Cart: sort the load, like a sort puzzle ----------
  HX.games.sort = function (ctx) {
    const L = HX.L.sort, ART = ['t-gold', 't-bone', 't-crystal', 't-boot', 't-bottle', 't-skull'];
    // seen: which pieces of a covered load have been on top once. A piece is its number in the load: kind = KIND[piece].
    const KIND = L.carts.flat(), seen = new Set(), many = L.carts.length > 5;
    let carts, sel = -1, moves = 0;
    const wrap = h('div.carts' + (many ? '.two' : ''), { style: many ? { '--h': Math.min(210, Math.floor((ctx.body.clientHeight - 40) / 2)) + 'px' } : {} });
    ctx.body.append(many ? '' : h('div.say', img('npc-mine-face'), h('div', h('b', 'Thorgul'), 'I do not ask who loads it. It is full. That is enough.')), wrap);
    const reset = () => { let k = 0; carts = L.carts.map((c) => c.map(() => k++)); sel = -1; moves = 0; draw(); };
    const done = () => carts.every((c) => !c.length || one(c));
    const one = (c) => c.length === L.cap && new Set(c.map((p) => KIND[p])).size === 1;
    function draw() {
      carts.forEach((c) => { if (c.length) seen.add(c[c.length - 1]); });
      wrap.replaceChildren(...carts.map((c, i) => h('div.cartcol' + (sel === i ? '.sel' : '') + (one(c) ? '.full' : ''), { on: { click: () => tap(i) } }, c.map((p) => (L.dark && !seen.has(p) ? img('mine-chest-closed', 'crate') : img(ART[KIND[p]]))))));
      ctx.info('Moves: ' + moves + '. ' + (sel < 0 ? 'Tap a cart to take its top piece.' : 'Now tap where to put it.'));
    }
    function tap(i) {
      if (ctx.over) return;
      if (sel < 0) { if (carts[i].length) { sel = i; sfx('ui_equip', 0.4); } return draw(); }
      if (sel === i) { sel = -1; sfx('ui_unequip', 0.3); return draw(); }
      const a = carts[sel], b = carts[i], v = KIND[a[a.length - 1]];
      if (b.length < L.cap && (!b.length || KIND[b[b.length - 1]] === v)) { b.push(a.pop()); moves++; sel = -1; sfx(['cart_coin_1', 'veg_bone', 'magic_spark', 'cloth_rustle', 'potion_use', 'veg_bone'][v], 0.5); if (one(b)) sfx('chest_close', 0.6); }
      else { sel = carts[i].length ? i : -1; sfx('ui_error', 0.3); }
      draw();
      if (done()) { S().tokens++; ctx.win({ art: 'mine-cart-side-full', text: 'Gold to Thorgul, bones to the mill, the blue to Rix. Both try not to think about the shift that still meets its quota.', loot: [{ img: 't-crystal', t: 'blue for Rix' }] }); }
    }
    ctx.btn('Restart', 'smoke', reset, { snd: 'ui_cancel', tool: true });
    reset();
  };
})();
