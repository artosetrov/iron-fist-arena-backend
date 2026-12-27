// The pictures of the rules: every step of every game is played by a bone hand on a small board, over and over.
// Built of the game's own pieces, so what is shown here is what lies on the table. Words of the steps are in rules.js.
// No scene shows the answer to a level that can be played: the boards here are their own.
(function () {
  const HX = window.HX, { h, img, ZONES } = HX;
  const W = 290, H = 176, Z = { h: 'head', c: 'chest', l: 'legs', x: 'hand' };

  // Plays fn(d) in the box until it is stopped. Coordinates are those of a 290 x 176 picture; a thing is placed by its middle.
  HX.show = function (box, fn, spot) {
    let dead = false; const timers = new Set();
    const root = h('div.how', { 'aria-hidden': 'true' }), fit = () => { root.style.transform = 'scale(' + (box.clientWidth - 20) / W + ')'; };
    box.replaceChildren(h('div.how-bg', { style: { backgroundImage: 'url(' + HX.A('bg-' + spot) + ')' } }), root); fit(); addEventListener('resize', fit);
    const wait = (ms) => new Promise((go) => { const t = setTimeout(() => { timers.delete(t); if (!dead) go(); }, ms); timers.add(t); });
    let hand, cap;
    const d = {
      root, wait,
      put(el, x, y, w, hh, z) { Object.assign(el.style, { position: 'absolute', left: x - w / 2 + 'px', top: y - (hh || w) / 2 + 'px', width: w + 'px', height: (hh || w) + 'px' }); if (z) el.style.zIndex = z; root.append(el); return el; },
      im: (n, x, y, w, hh, z) => d.put(img(n, 'im'), x, y, w, hh, z),
      to(el, x, y) { el.style.left = x - parseFloat(el.style.width) / 2 + 'px'; el.style.top = y - parseFloat(el.style.height) / 2 + 'px'; return wait(400); },
      async hand(x, y, ms) { hand.style.transitionDuration = (ms || 450) + 'ms'; hand.style.opacity = 1; hand.style.left = x - 13 + 'px'; hand.style.top = y - 2 + 'px'; await wait((ms || 450) + 40); },
      down() { hand.classList.add('dn'); return wait(150); },
      up() { hand.classList.remove('dn'); return wait(110); },
      async tap(x, y) { await d.hand(x, y); await d.down(); d.pop(img('guide-ring', 'im'), x, y, 38, 420); d.up(); },
      away() { hand.style.opacity = 0; },
      pop(el, x, y, s, ms) { el.classList.add('hit'); d.put(el, x, y, s, s, 28); if (ms) wait(ms).then(() => el.remove()); return el; },
      no: (x, y, s) => d.pop(img('fk-mark-cross', 'im'), x, y, s || 40),
      ok: (x, y, s) => d.pop(img('slot-seal-claimed', 'im'), x, y, s || 44),
      halo: (x, y, w, hh, good) => d.put(h('div.halo' + (good ? '.good' : '')), x, y, w, hh || w, 20),
      async say(t, ms) { cap.replaceChildren(h('span', t)); cap.classList.remove('in'); void cap.offsetWidth; cap.classList.add('in'); await wait(ms || 0); },
      txt: (t, x, y, w, cls) => d.put(h('div.tx' + (cls ? '.' + cls : ''), t), x, y, w || 60, 20, 22),
      btn: (t, x, y, cls, w) => d.put(h('div.pbtn' + (cls ? '.' + cls : ''), h('span', t)), x, y, w || 104, 36, 5),
      die: (z, g, x, y, s, cls, kit) => d.put(HX.die(z && Z[z], g, { cls, kit }), x, y, s || 44, 0, 6),
      // A board of the game's own cells, its middle at x, y.
      grid(cls, cols, rows, c, x, y, gap) {
        gap = gap == null ? 3 : gap; const w = cols * (c + gap) - gap + 10, hh = rows * (c + gap) - gap + 10;
        const el = h('div.board.' + cls, { style: { gridTemplateColumns: 'repeat(' + cols + ',' + c + 'px)', gap: gap + 'px', padding: '5px', margin: 0, '--c': c + 'px' } }), cells = [];
        for (let i = 0; i < cols * rows; i++) { const k = h('div.cell', { style: { width: c + 'px', height: c + 'px' } }); cells.push(k); el.append(k); }
        d.put(el, x, y, w, hh, 2);
        const at = (r, q) => [x - w / 2 + 5 + q * (c + gap) + c / 2, y - hh / 2 + 5 + r * (c + gap) + c / 2];
        return { el, cells, at, c, cell: (r, q) => cells[r * cols + q], tap: (r, q) => d.tap(...at(r, q)) };
      },
    };
    (async () => {
      while (!dead) {
        hand = h('div.bh', img('ic-hand')); cap = h('div.cap'); root.replaceChildren(hand, cap);
        hand.style.left = '232px'; hand.style.top = '120px'; hand.style.opacity = 0;
        await fn(d); await wait(1500);
      }
    })();
    return () => { dead = true; timers.forEach(clearTimeout); removeEventListener('resize', fit); };
  };

  // ---------- pieces several scenes share ----------
  const LANDS = [[0, 0, 0, 1], [0, 0, 2, 1], [3, 3, 2, 1], [3, 3, 2, 2]];
  function stones(d) {
    const b = d.grid('q', 4, 4, 31, 145, 76, 2), step = 33;
    b.cells.forEach((el, i) => {
      const r = i >> 2, q = i & 3, l = LANDS[r][q];
      const seam = [[r - 1, q, '0 3px'], [r + 1, q, '0 -3px'], [r, q - 1, '3px 0'], [r, q + 1, '-3px 0']].filter(([y, x]) => (LANDS[y] || [])[x] !== l).map((e) => 'inset ' + e[2] + ' 0 #0a0807');
      Object.assign(el.style, { backgroundImage: 'url(' + HX.A('land-' + l) + ')', backgroundSize: 4 * step + 'px', backgroundPosition: -q * step + 'px ' + -r * step + 'px', boxShadow: seam.join(','), zIndex: r + 1 });
    });
    b.pawn = (r, q) => b.cell(r, q).replaceChildren(img('p-' + LANDS[r][q], 'pawn'));
    b.mark = (r, q) => b.cell(r, q).replaceChildren(h('span.x'));
    b.bad = (r, q) => b.cell(r, q).classList.add('bad');
    return b;
  }
  function trail(d, marks) {
    const n = 4, c = 31, s = c + 3, b = d.grid('zp', n, n, c, 145, 75), ns = 'http://www.w3.org/2000/svg';
    const svg = document.createElementNS(ns, 'svg'), mk = (col, w, dash) => { const l = document.createElementNS(ns, 'polyline'); for (const [k, v] of Object.entries({ fill: 'none', stroke: col, 'stroke-width': w, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'stroke-dasharray': dash || 'none' })) l.setAttribute(k, v); svg.append(l); return l; };
    svg.setAttribute('width', n * s); svg.setAttribute('height', n * s); svg.style.cssText = 'left:5px;top:5px;right:auto;bottom:auto';
    const a = mk('#3a1606', 10), e = mk('#FFC46B', 3, '5 6'); e.setAttribute('class', 'ember'); b.el.append(svg);
    marks.forEach(([r, q], i) => b.cell(r, q).append(h('span.mk', String(i + 1))));
    b.set = (p) => { b.cells.forEach((el, i) => { const k = p.findIndex(([r, q]) => r * n + q === i); el.classList.toggle('on', k >= 0); el.classList.toggle('head', k === p.length - 1 && k >= 0); el.classList.toggle('lit', k >= 0 && !!el.querySelector('.mk')); }); const pts = p.map(([r, q]) => q * s + c / 2 + ',' + (r * s + c / 2)).join(' '); a.setAttribute('points', pts); e.setAttribute('points', pts); };
    b.walk = async (p, from) => { for (let i = from || 1; i <= p.length; i++) { await d.hand(...b.at(...p[i - 1]), i === (from || 1) ? 450 : 150); if (i === (from || 1)) await d.down(); b.set(p.slice(0, i)); } };
    return b;
  }
  const SNAKE = [[0, 0], [0, 1], [0, 2], [0, 3], [1, 3], [1, 2], [1, 1], [1, 0], [2, 0], [2, 1], [2, 2], [2, 3], [3, 3], [3, 2], [3, 1], [3, 0]];
  const LAMPS = [[0, 0], [1, 1], [3, 0]];
  // Roots: [column, row, length, direction in degrees, place of the middle].
  function burrow(d, list, lit) {
    const c = 34, el = h('div.board.ar', { style: { margin: 0, padding: 0, overflow: 'hidden' } }); d.put(el, 145, 82, 7 * c, 3.6 * c, 2);
    const roots = list.map(([x, y, n, a]) => { const g = h('div.root', { style: { width: n * c + 'px', height: c + 'px', left: x * c - n * c / 2 + 'px', top: y * c - c / 2 + 'px', '--a': a + 'deg', '--c': c + 'px', '--d': '0s' } }, h('i')); el.append(g); return g; });
    const lv = h('div.lives.candle'); d.put(lv, 145, 12, 90, 24, 5); lv.style.justifyContent = 'center';
    const lives = (n) => lv.replaceChildren(...[0, 1, 2].map((i) => h('i' + (i < n ? '' : '.off')))); lives(lit == null ? 3 : lit);
    return { roots, lives, at: (i) => [26 + list[i][0] * c, 21 + list[i][1] * c], go: (i) => roots[i].classList.add('gone'), no: (i) => { roots[i].classList.remove('no'); void roots[i].offsetWidth; roots[i].classList.add('no'); } };
  }
  const slab = (d, sh, x, y, c) => { const w = sh[0].length, k = sh.length, el = h('div.pc', { style: { gridTemplateColumns: 'repeat(' + w + ',' + c + 'px)', gap: '3px' } }, sh.flat().map((v) => h('i' + (v ? '.f' : ''), { style: { width: c + 'px', height: c + 'px' } }))); el.classList.add('mv'); return d.put(el, x, y, w * (c + 3) - 3, k * (c + 3) - 3, 8); };
  const yard = (d, filled) => { const b = d.grid('bl', 7, 4, 20, 145, 52); filled.forEach(([r, q]) => b.cell(r, q).classList.add('f')); return b; };
  const mill = (d, a) => { const b = d.grid('mg', 4, 3, 38, 145, 76); b.set = (v) => b.cells.forEach((el, i) => { if (el._v !== v[i]) { el._v = v[i]; el.replaceChildren(v[i] ? img('b-' + v[i]) : ''); el.classList.toggle('new', !!v[i]); } }); b.set(a); return b; };
  const swipe = async (d, x1, y1, x2, y2) => { await d.hand(x1, y1); await d.down(); await d.hand(x2, y2, 330); await d.up(); };
  const open = (b, r, q, v) => { const el = b.cell(r, q); el.classList.add('o'); if (typeof v === 'number') { el.classList.add('o' + v); el.textContent = v || ''; } else if (v) el.replaceChildren(img(v)); };
  const HOT = ['', '#ff6a5a', '#f0b45c', '#d9cdb4', '#8fc0ff'];
  const pit = (b, r, q, v) => { const el = b.cell(r, q); el.classList.add('o'); if (typeof v === 'number') { el.style.color = HOT[v]; el.textContent = v; } else { el.classList.add('hit'); el.replaceChildren(img(v)); } };
  const LOAD = { g: 't-gold', b: 't-bone', c: 't-crystal' };
  function carts(d, list) {
    const X = (i) => 44 + i * 67, Y = (k) => 98 - k * 21, st = list.map(() => []);
    list.forEach((s, i) => { d.im('mine-cart-side-empty', X(i), 122, 60, 46, 4); [...s].forEach((v, k) => st[i].push(Object.assign(d.im(LOAD[v], X(i), Y(k), 34, 27, 3), { className: 'im mv' }))); });
    return { X, tap: (i) => d.tap(X(i), 106), lift: (i) => d.to(st[i][st[i].length - 1], X(i), Y(st[i].length - 1) - 14), drop: (i) => d.to(st[i][st[i].length - 1], X(i), Y(st[i].length - 1)), move: (i, j) => { const e = st[i].pop(); st[j].push(e); return d.to(e, X(j), Y(st[j].length - 1)); } };
  }
  const plate = (d, x, y, w, hh, z) => { const p = d.put(h('div.plt.mv'), x, y, w, hh, z); return p; };
  const stud = (d, c, x, y, z) => d.put(h('b.rvt.st.mv.c' + c), x, y, 26, 26, z);
  const tray = (d, y) => { [0, 1, 2, 3, 4].forEach((i) => d.im('rune-socket-empty', 81 + i * 32, y || 130, 30, 30, 1)); return (i) => [81 + i * 32, y || 130]; };
  function wheel(d, a) {
    const s = 132, ang = a.slice(), R = [['fk-seal-gear', 1], ['fk-seal-dial', 0.68], ['fk-seal-frame', 0.42]].map(([art, k]) => d.put(h('div.rr', { style: { backgroundImage: 'url(' + HX.A(art) + ')' } }, h('i')), 145, 80, s * k, 0, 3));
    d.im('fk-seal-core', 145, 80, 24, 24, 4); d.im('fortune-pointer', 145, 16, 16, 36, 6);
    const draw = () => R.forEach((el, i) => { el.style.transform = 'rotate(' + ang[i] * 45 + 'deg)'; }); draw();
    return { spot: [[196, 104], [183, 90], [165, 87]], async turn(i) { await d.tap(...this.spot[i]); if (!i) { ang[0]++; ang[1]++; } else if (i === 1) { ang[1]++; ang[2]--; } else ang[2]++; draw(); await d.wait(500); } };
  }
  const talk = (d, i, face, t) => { const x = 50 + i * 95; d.im(face, x, 104, 52, 52, 4); return d.put(h('div.bub', t), x, 56, 92, 44, 5); };
  const meter = (d, y) => { const i = h('i'), m = h('div.meter', i, [27, 54, 82].map((l) => h('b', { style: { left: l + '%' } }))); d.put(m, 145, y, 230, 28, 5); m.go = (p, ms) => { i.style.transition = 'width ' + ms + 'ms linear'; void i.offsetWidth; i.style.width = p + '%'; return d.wait(ms); }; return m; };
  const clock = (d, y, p) => { const i = h('i'), m = h('div.timer', i); i.style.width = p + '%'; d.put(m, 145, y, 230, 28, 5); m.go = (v, ms) => { i.style.transition = 'width ' + (ms || 300) + 'ms linear'; void i.offsetWidth; i.style.width = v + '%'; return d.wait(ms || 300); }; return m; };
  const roll = async (d, dice, ends, ms) => { dice.forEach((e) => e.classList.add('roll')); for (let k = 0; k < (ms || 600) / 80; k++) { dice.forEach((e) => HX.face(e, ZONES[(k + dice.indexOf(e)) % 3], e._kit)); await d.wait(80); } dice.forEach((e, i) => { e.classList.remove('roll'); HX.face(e, Z[ends[i]], e._kit); }); };
  const cliff = (d) => d.im('spot-shore', 145, 50, 98, 98, 2);
  const zones = (d, y) => ['h', 'c', 'l'].map((z, i) => { const x = 93 + i * 52; d.im('fk-icon-iron', x, y, 42, 42, 3); d.im('dice-emblem-warrior-' + Z[z], x, y, 27, 27, 4); return [x, y]; });
  const dice = (d, s, y, size, step, cls) => [...s].map((z, i) => d.die(z === '.' ? null : z.toLowerCase(), z !== z.toLowerCase(), 145 + (i - (s.length - 1) / 2) * (step || size + 8), y, size, z === '.' ? 'empty' : cls && cls[i]));
  const setDie = (e, z) => { e.classList.remove('empty'); HX.face(e, Z[z]); };
  // The duel's table: their dice above, yours below. a against G on the left, A against g on the right.
  function duel(d) {
    const k = (e, kit) => { e._kit = kit; return e; };
    const D = { eg: k(d.die('h', true, 88, 28, 42, '', 'tank'), 'tank'), ea: k(d.die('c', false, 202, 28, 42, '', 'rogue'), 'rogue'), a: d.die('l', false, 88, 116, 42), g: d.die('h', true, 202, 116, 42) };
    D.face = (e, z) => HX.face(e, Z[z], e._kit);
    D.word = (x, cls, t) => d.put(h('div.vd.' + cls, h('span', t)), x, 72, 118, 30, 9);
    return D;
  }
  const coins = (d, x, y, t) => { const e = d.im('reward-art-gold-purse', x, y, 40, 40, 6); d.txt(t, x, y + 28, 70, 'gold'); return e; };

  // ---------- the scenes, step by step ----------
  const FIGHT = [
    async (d) => { const D = duel(d); D.face(D.ea, 'c'); d.halo(145, 28, 180, 54); await d.say('His dice are above', 1700); d.root.querySelector('.halo').remove(); d.halo(145, 116, 180, 54, 1); await d.say('Yours are below', 1500); },
    async (d) => { const D = duel(d); D.ea.style.opacity = D.g.style.opacity = 0.25; await d.say('You strike legs, he guards head', 1500); D.word(88, 'gold', 'Hit 200'); await d.wait(1500); d.root.querySelector('.vd').remove(); D.face(D.eg, 'l'); await d.say('The zones match', 900); D.word(88, 'iron', 'Blocked'); },
    async (d) => { const D = duel(d); D.eg.style.opacity = D.a.style.opacity = 0.25; await d.say('He strikes chest, you guard head', 1500); D.word(202, 'crimson', 'Hit 200'); await d.wait(1500); d.root.querySelector('.vd').remove(); D.face(D.g, 'c'); await d.say('The chest is guarded', 900); D.word(202, 'cobalt', 'You blocked'); },
    async (d) => { const D = duel(d); D.ea.style.opacity = D.g.style.opacity = 0.25; D.face(D.eg, 'c'); D.word(88, 'gold', 'Hit 200'); await d.say('Chest or legs', 1500); d.root.querySelector('.vd').remove(); D.face(D.a, 'h'); D.word(88, 'ember', 'Crit 400'); await d.say('The head hurts twice as much'); },
    async (d) => { const D = duel(d); D.face(D.eg, 'l'); const f = [d.im('focus-crystal', 138, 116, 14, 32, 5), d.im('focus-crystal', 154, 116, 14, 32, 5)]; D.word(88, 'iron', 'Blocked'); await d.say('You do not like it', 1000); await d.tap(88, 116); f[1].src = HX.A('focus-crystal-empty'); d.root.querySelector('.vd').remove(); await roll(d, [D.a], ['c']); D.word(88, 'gold', 'Hit 200'); await d.say('One Focus spent'); },
    async (d) => { d.btn('Auto', 88, 72, 'smoke'); d.btn('Fight', 202, 72); await d.say('"Fight": one exchange', 300); await d.tap(202, 74); await d.wait(900); await d.say('"Auto": he fights on his own', 200); await d.tap(88, 74); }];
  const lockSteps = (n, extra) => [
    async (d) => { const y = 72, D = dice(d, '.'.repeat(n), y, 44, 50), f = n > 4 ? 'hclx' : 'hcl'; await d.say('Every tap is a new face'); const x = 145 - (n - 1) * 25; for (const z of f) { await d.tap(x, y + 4); setDie(D[0], z); await d.wait(450); } },
    async (d) => { const D = dice(d, n > 4 ? 'hclxh' : 'hclh', 46, 40, 48); d.btn('Check', 145, 112, '', 128); await d.say('Every face is set', 600); await d.tap(190, 114); ['ok', 'no', 'mid', 'ok', 'no'].slice(0, n).forEach((c, i) => D[i].classList.add(c)); await d.say('The lock answers in colours'); },
    async (d) => { [['ok', 'in place', 'h'], ['mid', 'not here', 'l'], ['no', 'not at all', 'c']].forEach(([c, t, z], i) => { d.die(z, false, 58 + i * 87, 62, 52, c); d.txt(t, 58 + i * 87, 108, 86); }); for (const t of ['Green: keep it', 'Yellow: move it', 'Grey: drop it']) await d.say(t, 1500); }].concat(extra);

  HX.SHOW = {
    queens: [
      async (d) => { const b = stones(d); await d.say('A tap: a mark'); await b.tap(1, 1); b.mark(1, 1); await d.wait(900); await d.say('Another tap: a fighter'); await b.tap(1, 1); b.pawn(1, 1); await d.wait(900); await d.say('A third: empty'); await b.tap(1, 1); b.cell(1, 1).replaceChildren(); },
      async (d) => { const b = stones(d); b.pawn(2, 1); await d.say('The row is taken', 500); for (const q of [0, 2, 3]) { b.mark(2, q); await d.wait(220); } await d.wait(500); await d.say('The column is taken', 300); for (const r of [0, 1, 3]) { b.mark(r, 1); await d.wait(220); } },
      async (d) => { const b = stones(d); b.pawn(0, 1); await d.say('One land, one fighter', 700); for (const [r, q] of [[0, 0], [0, 2], [1, 0], [1, 1]]) { b.mark(r, q); await d.wait(260); } },
      async (d) => { const b = stones(d); b.pawn(1, 2); await d.say('One diagonally', 300); await b.tap(2, 1); b.pawn(2, 1); await d.wait(250); b.bad(1, 2); b.bad(2, 1); d.away(); await d.say('Corners touch: not allowed'); },
      async (d) => { const b = stones(d); await d.say('Everyone in place'); for (const [r, q] of [[0, 1], [1, 3], [2, 0], [3, 2]]) { b.pawn(r, q); await d.wait(420); } d.ok(246, 76); }],
    zip: [
      async (d) => { const b = trail(d, LAMPS); b.set([SNAKE[0]]); await d.say('Start at the first lantern'); await b.walk(SNAKE.slice(0, 6)); await d.up(); },
      async (d) => { const b = trail(d, LAMPS); await d.say('One, two, three', 500); for (const [r, q] of LAMPS) { d.halo(...b.at(r, q), 42); await d.wait(650); } },
      async (d) => { const b = trail(d, LAMPS); await d.say('Not one empty cell'); await b.walk(SNAKE); await d.up(); d.away(); d.ok(246, 76); },
      async (d) => { const b = trail(d, LAMPS), p = [[0, 0], [1, 0], [2, 0], [2, 1], [1, 1], [0, 1]]; b.set(p); await d.say('A wrong turn', 900); await b.tap(1, 0); b.set(p.slice(0, 2)); await d.say('The trail rolled back'); }],
    arrows: [
      async (d) => { const f = burrow(d, [[2.5, 1, 3, 0], [2.5, 2.6, 3, 180]]); await d.say('It leaves the way it points'); await d.tap(...f.at(0)); f.go(0); await d.wait(900); await d.tap(...f.at(1)); f.go(1); },
      async (d) => { const f = burrow(d, [[1.9, 1.8, 3, 0], [5.5, 1.8, 2, 90]]); await d.say('The way is blocked'); await d.tap(...f.at(0)); f.no(0); f.lives(2); await d.say('A noise: a candle is out', 1100); },
      async (d) => { const f = burrow(d, [[1.9, 1.8, 3, 0], [5.5, 1.8, 2, 90]]); await d.say('First the one in the way'); await d.tap(...f.at(1)); f.go(1); await d.wait(700); await d.say('Now the way is clear'); await d.tap(...f.at(0)); f.go(0); },
      async (d) => { const f = burrow(d, [[1.9, 1.8, 3, 0], [5.5, 1.8, 2, 90]]); for (let n = 2; n >= 0; n--) { await d.tap(...f.at(0)); f.no(0); f.lives(n); await d.say(['Third noise: the end', 'Second noise', 'First noise'][n], 500); } d.no(145, 82, 60); }],
    blocks: [
      async (d) => { const b = yard(d, [[3, 0], [3, 1], [3, 5], [3, 6], [2, 6]]), p = slab(d, [[1, 1]], 145, 126, 20); await d.say('Drag the slab onto the water'); await d.hand(145, 128); await d.down(); const [x, y] = b.at(2, 2); d.hand(x + 11, y + 2, 400); await d.to(p, x + 11.5, y); await d.up(); p.remove(); b.cell(2, 2).classList.add('f'); b.cell(2, 3).classList.add('f'); },
      async (d) => { const b = yard(d, [[3, 0], [3, 1], [3, 4], [3, 5], [3, 6], [2, 6]]), p = slab(d, [[1, 1]], 145, 126, 20); await d.say('The row needs two more'); await d.hand(145, 128); await d.down(); const [x, y] = b.at(3, 2); d.hand(x + 11, y + 2, 400); await d.to(p, x + 11.5, y); await d.up(); p.remove(); const row = [0, 1, 2, 3, 4, 5, 6].map((q) => b.cell(3, q)); row.forEach((e) => e.classList.add('f')); await d.wait(250); row.forEach((e) => e.classList.add('clr')); await d.say('The row has sunk', 440); row.forEach((e) => e.classList.remove('f', 'clr')); },
      async (d) => { const b = yard(d, [[1, 3], [2, 3], [3, 3], [3, 0], [3, 1]]), p = slab(d, [[1]], 145, 126, 20); await d.say('A column counts too'); await d.hand(145, 128); await d.down(); const [x, y] = b.at(0, 3); d.hand(x, y + 2, 400); await d.to(p, x, y); await d.up(); p.remove(); const col = [0, 1, 2, 3].map((r) => b.cell(r, 3)); col.forEach((e) => e.classList.add('f')); await d.wait(250); col.forEach((e) => e.classList.add('clr')); await d.wait(430); col.forEach((e) => e.classList.remove('f', 'clr')); },
      async (d) => { yard(d, [[3, 0], [3, 1], [3, 5], [3, 6], [2, 6]]); const P = [slab(d, [[1, 1, 1]], 62, 126, 13), slab(d, [[1, 0], [1, 1]], 145, 126, 13), slab(d, [[1]], 222, 126, 13)]; await d.say('Three slabs at a time', 1300); await d.say('They do not turn', 1100); for (const p of P) { p.style.opacity = 0.2; await d.wait(260); } await d.wait(200); P.forEach((p) => p.remove()); slab(d, [[1, 1], [1, 1]], 62, 126, 13); slab(d, [[1, 1]], 145, 126, 13); slab(d, [[1, 1, 1], [0, 1, 0]], 222, 126, 13); await d.say('All laid: three new ones'); }],
    merge: [
      async (d) => { const b = mill(d, [1, 0, 0, 0, 0, 2, 0, 0, 3, 0, 0, 0]); await d.say('Swipe any way'); await swipe(d, 95, 70, 200, 70); b.set([0, 0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 3]); await d.say('Everything slid right'); },
      async (d) => { const b = mill(d, [0, 0, 0, 0, 2, 0, 0, 2, 0, 0, 0, 0]); d.halo(...b.at(1, 0), 48); d.halo(...b.at(1, 3), 48); await d.say('Two alike', 800); d.root.querySelectorAll('.halo').forEach((e) => e.remove()); await swipe(d, 95, 70, 200, 70); b.set([0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0]); d.pop(img('fx-ring', 'im'), ...b.at(1, 3), 64, 500); await d.say('One now, a step higher'); },
      async (d) => { await d.say('Six steps'); for (let i = 1; i <= 6; i++) { const x = 52 + ((i - 1) % 3) * 93, y = i < 4 ? 38 : 106; d.pop(img('b-' + i, 'im'), x, y, 50); if (i % 3) d.txt('›', x + 46, y, 20, 'gold'); await d.wait(330); } d.halo(238, 106, 66, 62, 1); await d.say('This is the one you need'); },
      async (d) => { const b = mill(d, [0, 0, 0, 3, 0, 0, 0, 2, 0, 0, 0, 2]); await swipe(d, 145, 105, 145, 45); b.set([0, 0, 0, 3, 0, 0, 0, 3, 0, 0, 0, 0]); await d.wait(300); b.set([0, 0, 0, 3, 0, 0, 0, 3, 0, 1, 0, 0]); d.halo(...b.at(2, 1), 48); await d.say('Every move brings new dust', 1300); await d.say('Only 42 moves'); }],
    mines: [
      async (d) => { const b = d.grid('mn', 5, 3, 38, 145, 76); await d.say('A tap opens it'); await b.tap(1, 1); for (const [r, q, v] of [[1, 1, 0], [0, 0, 0], [0, 1, 0], [0, 2, 1], [1, 0, 0], [1, 2, 1], [2, 0, 0], [2, 1, 0], [2, 2, 1]]) open(b, r, q, v); await d.say('The empty ones open themselves'); },
      async (d) => { const b = d.grid('mn', 5, 3, 38, 145, 76); open(b, 1, 2, 2); d.halo(...b.at(1, 2), 128, 128); await d.say('"2": two sit close by', 1300); for (const [r, q] of [[0, 1], [2, 3]]) { b.cell(r, q).replaceChildren(img('t-husk')); await d.wait(400); } await d.say('Somewhere in these eight cells'); },
      async (d) => { const b = d.grid('mn', 5, 2, 38, 145, 48); open(b, 0, 1, 1); open(b, 1, 1, 1); d.btn('Mark', 145, 122, 'smoke'); await d.say('Press "Mark"', 100); await d.tap(186, 124); await d.wait(300); await d.say('Then tap the bad cell'); await b.tap(0, 2); b.cell(0, 2).classList.add('flag'); },
      async (d) => { const b = d.grid('mn', 5, 2, 38, 145, 48), lv = h('div.lives.skull'); d.put(lv, 145, 118, 70, 28, 5); lv.style.justifyContent = 'center'; const n = (k) => lv.replaceChildren(...[0, 1].map((i) => h('i' + (i < k ? '' : '.off')))); n(0); await d.say('You touched a husk'); await b.tap(0, 1); open(b, 0, 1, 't-husk'); n(1); await d.wait(800); await d.say('The second: you run with half'); await b.tap(1, 3); open(b, 1, 3, 't-husk'); n(2); },
      async (d) => { const b = d.grid('mn', 5, 2, 38, 145, 48); [[0, 0, 0], [0, 1, 1], [1, 0, 1], [1, 1, 2], [0, 2, 1]].forEach((x) => open(b, ...x)); d.btn('Leave', 145, 122, 'gold'); await d.say('Afraid to go on? Leave', 500); await d.tap(186, 124); d.away(); d.im('reward-art-gold-purse', 236, 112, 48, 48, 9).classList.add('hit'); }],
    dig: [
      async (d) => { const b = d.grid('dg', 5, 3, 38, 145, 76); await d.say('A tap: a strike of the pick'); await b.tap(1, 1); pit(b, 1, 1, 3); await d.wait(700); await b.tap(2, 3); pit(b, 2, 3, 1); },
      async (d) => { const b = d.grid('dg', 5, 3, 38, 145, 76); await d.say('Three steps: far'); await b.tap(0, 0); pit(b, 0, 0, 3); await d.wait(700); await d.say('Two: closer'); await b.tap(1, 1); pit(b, 1, 1, 2); await d.wait(700); await d.say('One: right beside'); await b.tap(1, 2); pit(b, 1, 2, 1); await d.wait(700); await b.tap(2, 3); pit(b, 2, 3, 't-skull'); await d.say('Found'); },
      async (d) => { const b = d.grid('dg', 5, 3, 38, 145, 76); for (const [r, n, a, t] of [[0, 3, 't-claw', 'The claw: three cells'], [1, 2, 't-bone', 'The bone: two'], [2, 1, 't-skull', 'The skull: one']]) { await d.say(t); for (let q = 0; q < n; q++) { pit(b, r, q + 1, a); await d.wait(240); } await d.wait(700); } },
      async (d) => { const b = d.grid('dg', 5, 3, 38, 145, 76); pit(b, 1, 1, 't-bone'); await d.say('A bone lies in a line', 900); for (const p of [[0, 1], [2, 1], [1, 0], [1, 2]]) d.halo(...b.at(...p), 46); await d.say('Strike the cells beside it', 700); await b.tap(1, 2); pit(b, 1, 2, 't-bone'); }],
    sort: [
      async (d) => { const c = carts(d, ['gb', 'cb', 'gg', '']); await d.say('A tap: the top piece is up'); await c.tap(0); await c.lift(0); await d.wait(400); await d.say('A second tap: it is down'); await c.tap(1); await c.move(0, 1); },
      async (d) => { const c = carts(d, ['gb', 'cb', 'gc', '']); await d.say('On the same kind: yes'); await c.tap(0); await c.lift(0); await c.tap(1); await c.move(0, 1); d.ok(c.X(1), 60, 34); await d.wait(700); await d.say('Into an empty one: yes'); await c.tap(2); await c.lift(2); await c.tap(3); await c.move(2, 3); d.ok(c.X(3), 60, 34); },
      async (d) => { const c = carts(d, ['gb', 'cc', 'bbbb', '']); await d.say('On another kind: no'); await c.tap(0); await c.lift(0); await c.tap(1); d.no(c.X(1), 44, 34); await d.wait(1000); await c.drop(0); await d.say('Full: only four places'); await c.tap(2); d.no(c.X(2), 66, 34); },
      async (d) => { const c = carts(d, ['ggg', 'bbbb', 'cccc', 'g']); await d.say('The last piece'); await c.tap(3); await c.lift(3); await c.tap(0); await c.move(3, 0); d.away(); await d.say('One kind in each'); [0, 1, 2].forEach((i) => d.ok(c.X(i), 118, 30)); }],
    rivets: [
      async (d) => { const t = tray(d); plate(d, 145, 58, 170, 74, 2); const S = [[0, 84, 40], [1, 206, 40], [2, 84, 76]].map(([c, x, y]) => stud(d, c, x, y, 4)); await d.say('A tap: it is in the tray'); await d.tap(84, 42); await d.to(S[0], ...t(0)); await d.tap(206, 42); await d.to(S[1], ...t(1)); },
      async (d) => { const t = tray(d); plate(d, 145, 58, 170, 74, 2); const S = [stud(d, 0, ...t(0), 4), stud(d, 0, ...t(1), 4), stud(d, 0, 145, 58, 4)]; await d.say('The third red one'); await d.tap(145, 60); await d.to(S[2], ...t(2)); d.away(); S.forEach((e) => e.classList.add('out')); await d.say('Three alike are gone'); },
      async (d) => { tray(d); plate(d, 112, 66, 130, 80, 2); const s = stud(d, 1, 150, 66, 3); const top = plate(d, 186, 58, 110, 66, 5); stud(d, 2, 210, 58, 6); top.style.opacity = 0.8; await d.say('This one is under a plate'); await d.tap(150, 68); s.classList.add('shake'); d.no(150, 66, 34); },
      async (d) => { const t = tray(d); plate(d, 112, 66, 130, 80, 2); stud(d, 1, 150, 66, 3); const top = plate(d, 186, 58, 110, 66, 5), s = stud(d, 2, 210, 58, 6); await d.say('The last rivet of the plate'); await d.tap(210, 60); d.to(s, ...t(0)); await d.wait(200); top.classList.add('gone'); await d.say('The plate fell, the next is bare', 700); d.halo(150, 66, 40, 40, 1); },
      async (d) => { const t = tray(d); plate(d, 145, 58, 170, 74, 2); [0, 1, 2, 1].forEach((c, i) => stud(d, c, ...t(i), 4)); const s = stud(d, 0, 145, 58, 4); await d.say('One place is left', 500); await d.tap(145, 60); await d.to(s, ...t(4)); d.no(145, 58, 54); await d.say('The tray is full: the end'); }],
    rings: [
      async (d) => { const w = wheel(d, [-1, -2, 1]); await d.say('The outer drags the middle', 200); await w.turn(0); await w.turn(0); },
      async (d) => { const w = wheel(d, [0, -2, 2]); await d.say('The middle turns the inner back', 200); await w.turn(1); await w.turn(1); },
      async (d) => { const w = wheel(d, [0, 0, -2]); await d.say('The inner goes alone', 200); await w.turn(2); await w.turn(2); },
      async (d) => { const w = wheel(d, [-1, -2, 0]); await d.say('The outer first'); await w.turn(0); await d.say('Then the middle'); await w.turn(1); await d.say('The inner last'); await w.turn(2); d.away(); d.ok(246, 80); await d.say('Three marks under the pointer'); }],
    liar: [
      async (d) => { d.put(h('div.bub.big', 'Exactly one lies'), 145, 20, 170, 28, 5); ['npc-sage-face', 'npc-merchant-face', 'npc-mine-face'].forEach((f, i) => d.im(f, 50 + i * 95, 96, 56, 56, 4)); d.halo(145, 20, 186, 40); await d.say('Read the condition first'); },
      async (d) => { const B = [talk(d, 0, 'npc-sage-face', 'The door is locked'), talk(d, 1, 'npc-merchant-face', 'The door is open'), talk(d, 2, 'npc-mine-face', 'The door is locked')]; d.put(h('div.bub.big', 'Exactly one lies'), 145, 18, 170, 28, 5); await d.say('Two say the same', 900); d.halo(50, 56, 98, 50, 1); d.halo(240, 56, 98, 50, 1); await d.wait(1200); await d.say('The third denies it', 200); d.halo(145, 56, 98, 50); B[1].style.color = '#ffb3a6'; },
      async (d) => { const b = d.im('spot-bell', 145, 40, 78, 70, 3); ['npc-sage-face', 'npc-merchant-face', 'npc-mine-face'].forEach((f, i) => d.im(f, 50 + i * 95, 110, 52, 52, 4)); await d.say('Tap the liar'); await d.tap(145, 112); d.away(); d.ok(145, 110); b.classList.add('ring'); await d.say('The bell rings: right'); },
      async (d) => { d.im('spot-bell', 145, 40, 78, 70, 3); ['npc-sage-face', 'npc-merchant-face', 'npc-mine-face'].forEach((f, i) => d.im(f, 50 + i * 95, 110, 52, 52, 4)); await d.tap(50, 112); d.no(50, 110); await d.say('A mistake: one is forgiven', 1200); await d.tap(240, 112); d.no(240, 110); await d.say('The second: the end'); }],
    faces: [
      async (d) => { d.put(h('div.bub.big', 'A beard, a patch on the eye'), 170, 42, 190, 40, 4); d.im('npc-smith-face', 44, 42, 60, 60, 5); await d.say('Who is looking, and for whom', 1300); d.im('ice-3', 145, 104, 70, 76, 4).classList.add('hit'); await d.say('The beard, the patch: both here'); },
      async (d) => { [5, 3, 9, 7].forEach((n, i) => d.im('ice-' + n, 44 + i * 67, 74, 62, 68, 3)); await d.say('Tap the one who fits'); await d.tap(111, 78); d.away(); d.ok(111, 74); await d.say('Found. Do it three times'); },
      async (d) => { [5, 3, 9, 7].forEach((n, i) => d.im('ice-' + n, 44 + i * 67, 92, 62, 68, 3)); const t = clock(d, 28, 90); await d.say('Not him'); await d.tap(178, 96); d.no(178, 92); d.pop(h('div.tx.bad', '−4'), 246, 52, 34); await t.go(70); await d.say('Minus four seconds'); },
      async (d) => { d.im('ic-glass', 145, 78, 54, 92, 3); const t = clock(d, 18, 100); await d.say('34 seconds for all three'); await t.go(0, 3200); await d.say('It got dark: the end'); }],
    sword: [
      async (d) => { d.im('spot-sword', 145, 76, 100, 138, 2); d.im('fx-ring', 145, 62, 50, 50, 3); const r = d.put(h('div.gr'), 145, 62, 130, 130, 4); await d.say('The ring closes', 200); for (let k = 0; k < 2; k++) { r.style.transition = 'none'; r.style.scale = 1; void r.offsetWidth; r.style.transition = 'scale 1.6s linear'; r.style.scale = 0.15; await d.wait(1700); } },
      async (d) => { const s = d.im('spot-sword', 112, 76, 100, 138, 2); d.im('fx-ring', 112, 62, 50, 50, 3); const r = d.put(h('div.gr'), 112, 62, 130, 130, 4); d.btn('Pull', 232, 74, '', 96); await d.hand(232, 78); r.style.transition = 'scale 1.3s linear'; void r.offsetWidth; r.style.scale = 0.385; await d.wait(1290); await d.down(); await d.say('They meet: press', 100); s.style.translate = '0 -10px'; d.ok(112, 62); await d.up(); },
      async (d) => { d.im('spot-sword', 112, 76, 100, 138, 2); d.im('fx-ring', 112, 62, 50, 50, 3); const r = d.put(h('div.gr'), 112, 62, 130, 130, 4); d.btn('Pull', 232, 74, '', 96); await d.hand(232, 78); r.style.transition = 'scale .5s linear'; void r.offsetWidth; r.style.scale = 0.75; await d.wait(500); await d.down(); await d.say('Too early: a miss'); d.no(112, 62); await d.up(); },
      async (d) => { d.im('spot-sword', 80, 76, 100, 138, 2); await d.say('Three pulls and no more', 500); for (let i = 0; i < 3; i++) { const x = 156 + i * 46; d.pop(img('t-stone', 'im'), x, 64, 42); d.txt(String(i + 1), x, 100, 30, 'gold'); await d.wait(550); } await d.say('A true pull pays more'); }],
    watch: [
      async (d) => { d.im('world-dragon', 100, 72, 140, 138, 2).style.filter = 'brightness(.42)'; const e = d.im('fx-boss-eyes', 100, 66, 90, 34, 3); e.classList.add('eyz'); d.btn('Bell', 230, 74, 'crimson', 104); await d.hand(230, 80); await d.say('Dark: wait', 1000); e.style.opacity = 1; await d.say('The eyes: strike', 260); await d.down(); d.ok(100, 66); await d.up(); e.style.opacity = 0; },
      async (d) => { d.im('world-dragon', 100, 72, 140, 138, 2).style.filter = 'brightness(.42)'; d.btn('Bell', 230, 74, 'crimson', 104); const c = d.put(h('div.crow.how-crow'), 100, 40, 58, 58, 6); await d.say('A crow: none of your business', 1500); c.remove(); const f = d.put(h('div.flash.on'), 145, 72, 290, 150, 7); await d.say('Lightning: neither', 1200); f.remove(); },
      async (d) => { d.im('world-dragon', 100, 72, 140, 138, 2).style.filter = 'brightness(.42)'; d.btn('Bell', 230, 74, 'crimson', 104); const c = d.put(h('div.crow.how-crow'), 100, 40, 58, 58, 6); await d.hand(230, 80, 300); await d.down(); await d.up(); d.no(100, 62); d.pop(h('div.tx.bad', '−1'), 230, 34, 34); await d.say('A false alarm: minus one', 700); c.remove(); },
      async (d) => { await d.say('The eyes will open six times', 300); for (let i = 0; i < 6; i++) { const x = 58 + (i % 3) * 87, y = i < 3 ? 40 : 100; const e = d.im('fx-boss-eyes', x, y, 72, 28, 3); e.classList.add('eyz'); e.style.opacity = 1; await d.wait(230); if (i < 4) d.ok(x, y, 32); await d.wait(120); } await d.say('Four are enough'); }],
    hold: [
      async (d) => { cliff(d); d.btn('Stand on the edge', 145, 118, '', 168); await d.say('Press and hold'); await d.hand(214, 120); await d.down(); const m = meter(d, 86); await m.go(45, 1700); await d.up(); d.away(); await d.say('Let go: you leave'); },
      async (d) => { const m = meter(d, 110), X = [88, 145, 204]; await d.say('The longer, the more'); for (let i = 0; i < 3; i++) { await m.go([27, 54, 82][i], 800); coins(d, X[i], 38, ['35%', '70%', '100%'][i]).classList.add('hit'); } await d.wait(300); await d.say('The share each notch pays'); },
      async (d) => { const a = cliff(d); d.btn('Stand on the edge', 145, 118, '', 168); const m = meter(d, 86); await d.hand(214, 120, 250); await d.down(); await m.go(50, 1300); a.classList.add('trem'); d.im('fx-crack-great', 145, 48, 110, 100, 4).classList.add('hit'); await d.say('Cracks: let go', 420); await d.up(); d.away(); a.classList.remove('trem'); d.ok(236, 48); },
      async (d) => { const a = cliff(d); d.btn('Stand on the edge', 145, 118, '', 168); const m = meter(d, 86); await d.hand(214, 120, 250); await d.down(); await m.go(50, 1000); a.classList.add('trem', 'mv'); d.im('fx-crack-great', 145, 48, 110, 100, 4).classList.add('hit'); await d.say('Held on too long', 900); d.away(); a.classList.remove('trem'); a.style.transform = 'translateY(60px) rotate(12deg)'; a.style.opacity = 0.2; d.no(145, 50, 56); await d.say('Found by the water'); }],
    tide: [
      async (d) => { d.put(h('div.sand'), 145, 74, 290, 148, 1); await d.say('A tap takes it'); const S = [['t-shell', 70, 50], ['t-ring', 150, 92], ['t-gold', 226, 46]]; const E = S.map(([a, x, y]) => d.im(a, x, y, 40, 40, 3)); for (let i = 0; i < 3; i++) { await d.tap(S[i][1], S[i][2]); E[i].remove(); } },
      async (d) => { d.put(h('div.sand'), 145, 74, 290, 148, 1); await d.say('It shines for just over a second'); for (const [a, x, y] of [['t-bottle', 80, 60], ['t-ring', 210, 50], ['t-shell', 145, 100]]) { const e = d.im(a, x, y, 40, 40, 3); e.classList.add('hit', 'mv'); await d.wait(800); e.style.opacity = 0; await d.wait(350); } },
      async (d) => { d.put(h('div.sand'), 145, 74, 290, 148, 1); d.im('t-crab', 145, 74, 56, 48, 3); await d.tap(145, 78); d.no(145, 74); d.pop(h('div.tx.bad', '−2'), 200, 46, 34); await d.say('A crab: minus two seconds'); },
      async (d) => { d.put(h('div.sand'), 145, 74, 290, 148, 1); const w = d.put(h('div.wave.how-wave'), 145, 74, 290, 148, 4); [0, 1, 2, 3, 4, 5].forEach((i) => d.im(['t-shell', 't-ring', 't-bottle', 't-gold', 't-bone', 't-boot'][i], 35 + i * 44, 26, 32, 32, 6)); await d.say('The water takes 16 seconds', 300); w.style.clipPath = 'inset(32% 0 0 0)'; await d.wait(2300); await d.say('You need at least six'); }],
    vision: [
      async (d) => { d.im('vision', 145, 74, 250, 140, 1); await d.say('Watch and remember', 500); for (const z of 'lhcl') { const e = d.die(z, false, 145, 74, 64); e.classList.add('hit'); await d.wait(750); e.remove(); await d.wait(180); } },
      async (d) => { const P = zones(d, 112), o = [2, 0, 1, 2]; await d.say('Repeat the order'); for (let i = 0; i < 4; i++) { await d.tap(...P[o[i]]); d.die('lhcl'[i], false, 70 + i * 50, 48, 42, 'ok'); await d.wait(150); } d.away(); },
      async (d) => { const P = zones(d, 112); d.die('l', false, 70, 48, 42, 'ok'); await d.say('The second blow was to the head', 600); await d.tap(...P[1]); d.die('c', false, 120, 48, 42, 'no'); d.no(120, 48, 34); await d.say('One mistake: the end'); },
      async (d) => { d.im('rush-ui-treasure-chest', 145, 44, 84, 84, 2); const D = dice(d, '....', 116, 40, 48); await d.say('The lock on the ship', 700); setDie(D[0], 'l'); D[0].classList.add('ok'); await d.wait(350); setDie(D[1], 'h'); D[1].classList.add('ok'); await d.say('Two blows are set already'); }],
    lantern: [
      async (d) => { d.im('spot-lantern', 92, 74, 96, 142, 2); d.btn('Light', 212, 112); const t = d.im('rush2-icon-torch', 212, 50, 60, 74, 3); await d.say('One press', 300); await d.tap(212, 114); d.away(); d.im('icon-flame', 226, 14, 34, 34, 4).classList.add('hit'); t.style.filter = 'brightness(1.3)'; await d.say('The torch burns'); }],
    rock: [
      async (d) => { d.im('bg-shallows', 145, 74, 290, 148, 0).style.objectFit = 'cover'; const r = d.im('spot-rock', 70, 78, 100, 100, 2); r.classList.add('mv'); await d.say('Here today', 1200); r.style.opacity = 0; await d.wait(450); d.to(r, 220, 78); await d.wait(100); r.style.opacity = 1; await d.say('There tomorrow'); },
      async (d) => { d.im('spot-rock', 92, 74, 120, 120, 2); d.btn('Note it', 214, 112, '', 118); d.im('rush-ui-treasure-chest', 214, 50, 62, 62, 3); await d.say('When the way to the chest opens', 300); await d.tap(214, 114); d.ok(214, 50, 36); }],
    bridge: [
      async (d) => { d.im('c-guard', 52, 74, 84, 134, 2); 'hhhccl'.split('').forEach((z, i) => d.die(z, true, 128 + (i % 3) * 52, 44 + (i > 2 ? 52 : 0), 42, '', 'tank')); await d.say('The six faces of his shield', 1200); d.halo(180, 44, 156, 50); await d.say('The head: three in six', 1300); },
      async (d) => { 'hhhccl'.split('').forEach((z, i) => d.die(z, true, 45 + i * 40, 34, 34, '', 'tank')); const P = zones(d, 104); d.halo(245, 34, 42, 42, 1); await d.say('The legs are guarded least', 900); await d.tap(...P[2]); },
      async (d) => { d.txt('Your blow', 80, 22, 100); d.txt('His shield', 210, 22, 100); d.die('l', false, 80, 70, 56); const s = d.die('h', true, 210, 70, 56, '', 'tank'); s._kit = 'tank'; await roll(d, [s], ['h']); await d.say('The shield is elsewhere: you pass', 200); d.ok(145, 70, 40); await d.wait(1400); d.root.querySelectorAll('.hit').forEach((e) => e.remove()); await roll(d, [s], ['l']); d.no(145, 70, 40); await d.say('The same zone: caught'); },
      async (d) => { coins(d, 145, 38, 'the stake'); d.btn('Claim', 84, 118, 'gold', 112); d.btn('Next', 206, 118, '', 112); d.halo(84, 118, 124, 46, 1); await d.say('Claim: the stake is yours', 1500); d.root.querySelector('.halo').remove(); d.halo(206, 118, 124, 46); await d.say('Next: more, and a risk'); },
      async (d) => { d.im('c-guard3', 72, 74, 110, 138, 2); d.die('h', true, 176, 62, 52, '', 'tank'); d.die('l', true, 240, 62, 52, '', 'tank'); d.txt('Blow: chest', 208, 112, 130); await d.say('Two shields at once', 1200); await d.say('Neither caught it: you pass'); }],
    poker: [
      async (d) => { const D = dice(d, '.....', 50, 42, 50); d.btn('Throw', 145, 112, '', 124); await d.say('Five dice', 200); await d.tap(190, 114); D.forEach((e) => e.classList.remove('empty')); D[1].classList.add('g'); D[4].classList.add('g'); await roll(d, D, ['h', 'c', 'h', 'l', 'h']); },
      async (d) => { dice(d, 'hh', 48, 50, 60); d.txt('=', 145, 48, 20, 'gold'); await d.say('Both red: a pair', 1400); d.root.querySelectorAll('.die,.tx').forEach((e) => e.remove()); dice(d, 'hH', 48, 50, 60); d.no(145, 100, 34); await d.say('Red and blue: not a pair'); },
      async (d) => { const D = dice(d, 'hChlC', 50, 42, 50); d.btn('Reroll', 145, 114, '', 140); await d.say('Keep the pair'); await d.tap(45, 54); D[0].classList.add('sel'); await d.tap(145, 54); D[2].classList.add('sel'); await d.say('Reroll the rest'); await d.tap(200, 116); const R = [D[1], D[3], D[4]]; R.forEach((e) => e.classList.remove('g')); await roll(d, R, ['c', 'h', 'l']); await d.say('Now three of a kind'); },
      async (d) => { [['Pair', 'hhclC'], ['Two pairs', 'hhccl'], ['Three of a kind', 'hhhcL']].forEach(([t, s], i) => { d.txt(t, 60, 26 + i * 46, 108, 'lft'); [...s].forEach((z, k) => { const e = d.die(z.toLowerCase(), z !== z.toLowerCase(), 142 + k * 33, 26 + i * 46, 29); if (k >= [2, 4, 3][i]) e.style.opacity = 0.35; }); }); await d.say('From low to high', 1500); },
      async (d) => { [['Full house', 'hhhcc'], ['Four of a kind', 'hhhhc'], ['Five of a kind', 'hhhhh']].forEach(([t, s], i) => { d.txt(t, 60, 26 + i * 46, 108, 'lft'); [...s].forEach((z, k) => { const e = d.die(z, false, 142 + k * 33, 26 + i * 46, 29); if (i === 1 && k === 4) e.style.opacity = 0.35; }); }); await d.say('The last one beats all', 1500); }],
    lock: lockSteps(4, [
      async (d) => { dice(d, 'hchl', 30, 34, 44, ['ok', 'no', 'ok', 'mid']); const D = dice(d, 'h.h.', 92, 44, 52, ['ok', '', 'ok']); await d.say('The green ones stay', 700); await d.tap(119, 96); setDie(D[1], 'l'); await d.say('The yellow one moves elsewhere', 300); await d.tap(223, 96); setDie(D[3], 'h'); await d.wait(200); },
      async (d) => { d.im('spot-pool', 145, 42, 96, 80, 2); const D = dice(d, '....', 116, 40, 48); await d.say('Go to the pool first', 700); for (const [i, z] of [[0, 'l'], [1, 'h']]) { setDie(D[i], z); D[i].classList.add('ok'); await d.wait(400); } await d.say('Two blows known beforehand'); }]),
    lock2: lockSteps(5, [
      async (d) => { d.put(h('div.nt', '"The Hand stands third"'), 145, 34, 210, 44, 4); const D = dice(d, '.....', 104, 42, 50); await d.say('Read the note', 900); await d.tap(145, 108); setDie(D[2], 'x'); d.away(); d.halo(145, 104, 54, 54, 1); await d.say('The Hand in the third place'); }]),
    fight: FIGHT, duel: FIGHT,
  };
})();
