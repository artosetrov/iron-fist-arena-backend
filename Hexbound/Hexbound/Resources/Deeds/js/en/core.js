// The frame every mini-game runs in: the map, the card of a point, the stage, the rewards, the journal.
// Nothing here knows the rules of a particular game; those live in g-*.js and register in HX.games.
(function () {
  const D = window.HX_DATA;
  // HX.DECKS: many boards a puzzle. HX.L: the one on the table, dealt when a go begins.
  const HX = window.HX = { games: {}, D, DECKS: window.HX_LEVELS, L: {} };
  const $ = HX.$ = (s, el) => (el || document).querySelector(s);
  const A = HX.A = (n) => 'a/' + n + (/\.(jpg|webp)$/.test(n) ? '' : '.webp');
  const ZONES = HX.ZONES = ['head', 'chest', 'legs'];
  // Games played with a finger on the board alone: no row of deeds under the hint.
  const BOARD = ['queens', 'zip', 'arrows', 'blocks', 'merge', 'dig', 'sort', 'rivets', 'rings', 'liar', 'faces', 'tide'];
  // The height of the painted frame round a board: its rim, the gap over it and the board's own edge.
  HX.FRAME = () => (innerHeight <= 700 ? 32 : 66);
  const ZBTN = { head: 'Head', chest: 'Chest', legs: 'Legs' };
  HX.ZRU = { head: 'head', chest: 'chest', legs: 'legs', hand: 'Hand' };

  // h('div.cls', {attrs}, kids...): the whole page is built with it.
  const h = HX.h = function (sel, a, ...kids) {
    const [tag, ...cls] = sel.split('.');
    const el = document.createElement(tag || 'div');
    if (cls.length) el.className = cls.join(' ');
    if (a && (typeof a !== 'object' || a.nodeType || Array.isArray(a))) { kids.unshift(a); a = null; }
    for (const k in a || {}) {
      const v = a[k];
      if (k === 'on') for (const e in v) el.addEventListener(e, v[e]);
      else if (k === 'style' && typeof v === 'object') for (const p in v) { if (p[0] === '-') el.style.setProperty(p, v[p]); else el.style[p] = v[p]; }
      else if (k === 'html') el.innerHTML = v;
      else if (v === true) el.setAttribute(k, '');
      else if (v !== false && v != null) el.setAttribute(k, v);
    }
    kids.flat(9).forEach((k) => { if (k != null && k !== false) el.append(k.nodeType ? k : document.createTextNode(k)); });
    return el;
  };
  const img = HX.img = (n, cls, alt) => h('img' + (cls ? '.' + cls : ''), { src: A(n), alt: alt || '', draggable: 'false' });
  HX.rnd = (n) => Math.floor(Math.random() * n);
  HX.pick = (a) => a[HX.rnd(a.length)];
  HX.shuffle = (a) => { a = a.slice(); for (let i = a.length - 1; i > 0; i--) { const j = HX.rnd(i + 1); [a[i], a[j]] = [a[j], a[i]]; } return a; };

  // A die face: the game's own frame with the zone's emblem on it. kit: whose emblems.
  HX.die = function (zone, guard, opt) {
    opt = opt || {};
    const d = h('div.die' + (guard ? '.g' : '') + (opt.cls ? '.' + opt.cls : ''));
    HX.face(d, zone, opt.kit);
    return d;
  };
  HX.face = function (d, zone, kit) {
    d.dataset.z = zone || '';
    d.replaceChildren();
    if (!zone) return;
    d.append(zone === 'hand' ? img('crest-hand-base') : img('dice-emblem-' + (kit || 'warrior') + '-' + zone));
  };

  // ---------- what the hero has ----------
  const fresh = () => ({
    lvl: 50, st: 142, gold: 5310, gems: 14, scraps: 0, scrolls: 0, done: {}, first: {}, tries: {},
    hp: 1, focus: 1, tokens: 0, notches: 2, torch: false, fingers: {}, dryOpen: false, sets: 0,
    omen: ['stones', 'cart', 'burrow', 'graves', 'pines', 'colossus'], seen: {}, sound: true,
    code: [0, 1, 2, 3].map(() => HX.pick(ZONES)), codeKnown: 0,
    code2: HX.shuffle(['hand', 'head', 'chest', 'legs', HX.pick(ZONES)]),
  });
  let S = HX.S = fresh();
  const KEY = 'hx-wall-1';
  HX.load = function (boot) {
    let o = boot && boot.S;
    if (!o) try { o = JSON.parse(localStorage.getItem(KEY) || 'null'); } catch (e) {}
    if (o && o.code && o.done) { Object.assign(S, o); }
  };
  const save = HX.save = function () { try { localStorage.setItem(KEY, JSON.stringify(S)); } catch (e) {} };
  // A new board every go: the deck is dealt to the end before a board comes back, and what is left of it is remembered.
  HX.deal = function (id, size, n) {
    S.deck = S.deck || {}; const out = [];
    let left = (S.deck[id] || []).filter((i) => i < size);
    while (out.length < Math.min(n, size)) {
      if (!left.length) left = HX.shuffle([...Array(size).keys()].filter((i) => !out.includes(i)));
      const i = left.pop(); if (!out.includes(i)) out.push(i);
    }
    S.deck[id] = left; save(); return out;
  };
  // The order a lock is shut with: never the one before it, never one zone all the way.
  HX.newCode = function (old) { let c; do c = [0, 1, 2, 3].map(() => HX.pick(ZONES)); while (new Set(c).size < 2 || (old && c.join() === old.join())); return c; };
  // n blows in any order, and an order of four that begins with these: what the pool shows of the wreck's chest.
  HX.anyCode = function (n) { let c; do c = Array.from({ length: n }, () => HX.pick(ZONES)); while (new Set(c).size < 2); return c; };
  HX.codeFrom = function (c) { let o; do o = c.slice(0, 2).concat(HX.pick(ZONES), HX.pick(ZONES)); while (new Set(o).size < 2); return o; };
  HX.newCode2 = function (old) { let c; do c = HX.shuffle(['hand', 'head', 'chest', 'legs', HX.pick(ZONES)]); while (old && c.join() === old.join()); return c; };
  HX.nightCode = (n) => HX.shuffle(['hand', 'head', 'chest', 'legs'].concat(Array.from({ length: n - 4 }, () => HX.pick(ZONES))));
  HX.newDay = function () { S.done = {}; S.tries = {}; S.torch = false; S.refills = 0; S.st = Math.min(180, S.st + 90); S.omen = fresh().omen; save(); hud(); pins(); omen(); };
  HX.reset = function () { const snd = S.sound; S = HX.S = fresh(); S.sound = snd; save(); hud(); buildPins(); omen(); };

  // ---------- sound: the game's own effects ----------
  const aud = {}; let amb, ambKey = '', lastSfx = 0;
  // n: a sound of the game, or several through | for a random one. rate bends the pitch, so one sound can answer three rings.
  const sfx = HX.sfx = function (n, vol, rate) {
    lastSfx = performance.now();
    if (!S.sound) return;
    try {
      if (n.indexOf('|') > 0) n = HX.pick(n.split('|'));
      const a = (aud[n] = aud[n] || new Audio('s/' + n + '.mp3')).cloneNode();
      a.volume = vol == null ? 0.6 : vol; if (rate) { a.preservesPitch = false; a.playbackRate = rate; } a.play().catch(() => {});
    } catch (e) {}
  };
  // Every place has its own air under the music: dripping stone, rain, a fire somewhere, or the wind.
  const AMB = { burrow: 'amb_cave_drip', cart: 'amb_cave_drip', gallery: 'amb_cave_drip', pool: 'amb_cave_drip', wheel: 'amb_cave_drip', colossus: 'amb_cave_drip',
    bell: 'amb_rain_loop', rock: 'amb_rain_loop', graves: 'amb_rain_loop', shallows: 'amb_rain_loop', wreck: 'amb_rain_loop',
    bones: 'amb_fire_distant', camp: 'amb_fire_distant', lantern: 'amb_fire_distant', pines: 'amb_fire_distant', cross: 'amb_fire_distant', mill: 'amb_fire_distant' };
  function ambient(id) {
    try {
      const k = (id && AMB[id]) || 'amb_wind';
      if (k !== ambKey) { if (amb) amb.pause(); amb = new Audio('s/' + k + '.mp3'); amb.loop = true; amb.volume = k === 'amb_wind' ? 0.22 : 0.3; ambKey = k; }
      if (S.sound) amb.play().catch(() => {}); else amb.pause();
    } catch (e) {}
  }
  // A frame of the game's own make around a board, with the crest of what the place is about.
  const CR = {"arena-gold": {"ar": 1.519, "an": 0.498}, "arena-silver": {"ar": 1.506, "an": 0.497}, "ascension-mythic": {"ar": 0.392, "an": 0.352}, "dungeon-bronze": {"ar": 1.101, "an": 0.432}, "dungeon-gold": {"ar": 1.108, "an": 0.435}, "dungeon-iron": {"ar": 1.115, "an": 0.448}, "dungeon-mythic": {"ar": 1.104, "an": 0.433}, "dungeon-silver": {"ar": 1.098, "an": 0.432}, "fortune-iron": {"ar": 1.905, "an": 0.636}, "fortune-mythic": {"ar": 1.05, "an": 0.632}, "fortune-silver": {"ar": 1.05, "an": 0.633}, "glory-bronze": {"ar": 1.358, "an": 0.44}, "merchant-iron": {"ar": 0.94, "an": 0.515}, "mine-bronze": {"ar": 1.117, "an": 0.481}, "mine-iron": {"ar": 1.117, "an": 0.479}, "tribute-iron": {"ar": 2.812, "an": 0.648}};
  HX.frame = (el, mat, crest, grow) => h('div.fr.m-' + mat + (grow ? '.grow' : ''), el,
    crest ? h('i.crest', { style: { backgroundImage: 'url(' + A('crest-' + crest) + ')', aspectRatio: String(CR[crest].ar), '--an': CR[crest].an } }) : null);

  // ---------- small things on top ----------
  function hud() {
    const set = (id, v) => { const b = $('#' + id + ' b'); if (b.textContent !== String(v)) { b.textContent = v; const c = b.parentNode; c.classList.remove('bump'); void c.offsetWidth; c.classList.add('bump'); } };
    set('c-st', S.st + '/180'); set('c-gold', S.gold.toLocaleString('ru-RU')); set('c-gems', S.gems);
    $('#snd').src = A(S.sound ? 'hud-sound-on' : 'hud-sound-off');
    $('#j-dot').classList.toggle('on', S.scraps > 0 && !S.seen.bag);
  }
  HX.hud = hud;
  let toastT;
  const toast = HX.toast = function (t) {
    const el = $('#toast'); el.textContent = t; el.hidden = false; el.style.animation = 'none'; void el.offsetWidth; el.style.animation = '';
    clearTimeout(toastT); toastT = setTimeout(() => { el.hidden = true; }, 2600);
  };
  function omen() {
    const names = S.omen.map((id) => spot(id)).filter((s) => s && !S.done[s.id]).map((s) => s.ru);
    $('#omen').innerHTML = '<b>Omen of the day</b><br>' + (names.length ? 'The blood runs thick: ' + names.join(', ') + '. Scraps lie there today. ' : 'Today\'s scraps are gathered. ') + 'Scraps: ' + S.scraps + ' of 6.';
  }
  HX.omen = omen;
  const spot = HX.spot = (id) => D.SPOTS.find((s) => s.id === id);

  // ---------- the map: drag, pinch, fly ----------
  const W = () => $('#app').clientWidth, H = () => $('#app').clientHeight;
  const cam = { x: 640, y: 420, z: 0.62 };
  const ptrs = new Map(); let dragged = false, from = [0, 0], vel = [0, 0], raf = 0, sel = null, slack = false;
  const still = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  function clamp() {
    const far = Math.max(W() / 1500, H() / 2000);
    cam.z = Math.min(1.7, Math.max(far, cam.z));
    const hw = W() / 2 / cam.z, hh = H() / 2 / cam.z, extra = sel || slack ? 380 / cam.z : 0;
    cam.x = Math.min(1500 - hw, Math.max(hw, cam.x));
    cam.y = Math.min(2000 - hh + extra, Math.max(hh, cam.y));
  }
  function draw() {
    clamp();
    const { x, y, z } = cam, ox = W() / 2 - x * z, oy = H() / 2 - y * z, near = z > 0.72;
    $('#map').style.transform = 'translate(' + ox + 'px,' + oy + 'px) scale(' + z + ')';
    const P = $('#pins'); P.classList.toggle('near', near); P.classList.toggle('far', !near);
    for (const p of P.children) {
      const sx = p.dataset.x * z + ox, sy = p.dataset.y * z + oy;
      p.style.transform = 'translate(' + sx + 'px,' + sy + 'px)';
      p.style.visibility = sx > -120 && sx < W() + 120 && sy > -80 && sy < H() + 120 ? 'visible' : 'hidden';
    }
  }
  function fly(x, y, z, ms) {
    cancelAnimationFrame(raf);
    const a = { ...cam }, t0 = performance.now(); if (still()) ms = 0;
    const step = (now) => {
      const t = ms ? Math.min(1, Math.max(0, (now - t0) / ms)) : 1, e = t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
      cam.x = a.x + (x - a.x) * e; cam.y = a.y + (y - a.y) * e; cam.z = a.z * Math.pow(z / a.z, e);
      draw(); if (t < 1) raf = requestAnimationFrame(step);
    };
    step(ms ? t0 : t0 + 1);
  }
  HX.fly = fly;
  function bindMap() {
    const r = $('#world');
    r.addEventListener('pointerdown', (e) => { dragged = false; vel = [0, 0]; ptrs.set(e.pointerId, [e.clientX, e.clientY]); from = [e.clientX, e.clientY]; ambient(); });
    r.addEventListener('pointermove', (e) => {
      const p = ptrs.get(e.pointerId); if (!p) return;
      const q = [e.clientX, e.clientY];
      if (!dragged && ptrs.size < 2 && Math.hypot(q[0] - from[0], q[1] - from[1]) < 8) return;
      if (!dragged) { dragged = true; cancelAnimationFrame(raf); closeCard(); }
      if (ptrs.size === 2) {
        const o = [...ptrs].find(([i]) => i !== e.pointerId)[1];
        cam.z *= Math.hypot(q[0] - o[0], q[1] - o[1]) / (Math.hypot(p[0] - o[0], p[1] - o[1]) || 1);
      } else { const dx = (q[0] - p[0]) / cam.z, dy = (q[1] - p[1]) / cam.z; cam.x -= dx; cam.y -= dy; vel = [dx, dy]; }
      ptrs.set(e.pointerId, q); draw();
    });
    const up = (e) => {
      if (!ptrs.delete(e.pointerId) || !dragged || ptrs.size || still()) return;
      const glide = () => { vel[0] *= 0.93; vel[1] *= 0.93; cam.x -= vel[0]; cam.y -= vel[1]; draw(); if (Math.hypot(vel[0], vel[1]) > 0.2) raf = requestAnimationFrame(glide); };
      raf = requestAnimationFrame(glide);
    };
    ['pointerup', 'pointercancel', 'pointerleave'].forEach((n) => r.addEventListener(n, up));
    r.addEventListener('click', (e) => { if (dragged) { e.stopPropagation(); e.preventDefault(); dragged = false; return; } if (!e.target.closest('button')) closeCard(); }, true);
    r.addEventListener('wheel', (e) => { e.preventDefault(); cancelAnimationFrame(raf); cam.z *= Math.exp(-e.deltaY * 0.0016); draw(); }, { passive: false });
    addEventListener('resize', draw);
  }

  // ---------- pins ----------
  const lockedBy = (lvl) => S.lvl < lvl;
  function spotState(s) {
    if (lockedBy(s.lvl)) return 'lock';
    const huntOpen = s.hunt && !lockedBy(s.hunt.lvl) && !S.done[s.id + ':hunt'];
    return S.done[s.id] && !huntOpen ? 'done' : 'open';
  }
  function buildPins() {
    const P = $('#pins'); P.replaceChildren();
    D.PLACES.forEach(([n, x, y]) => P.append(h('div.pin', { 'data-x': x, 'data-y': y },
      h('button.place', { on: { click: () => toast('The dungeons live their own life. Here is everything that lies between them.') } }, n))));
    P.append(h('div.pin', { 'data-x': 424, 'data-y': 504 }, h('div.heroglow'), h('img', { id: 'hero', src: A('figurine-orc-warrior'), alt: 'Your hero' })));
    D.SPOTS.forEach((s) => {
      if (s.hidden && !S.dryOpen) return;
      P.append(h('div.pin', { 'data-x': s.x, 'data-y': s.y }, h('button.spot', { id: 'pin-' + s.id, 'aria-label': s.ru, on: { click: () => openCard(s.id) } },
        h('span.dot', h('i'), h('b')), h('span.hex', img(s.icon)), h('span.tag'), h('span.nm', s.ru))));
    });
    P.append(h('div.pin', { 'data-x': D.DOOR.x, 'data-y': D.DOOR.y }, h('button.spot', { id: 'pin-door', 'aria-label': D.DOOR.ru, on: { click: () => openCard('door') } },
      h('span.dot', h('i'), h('b')), h('span.hex', img('world-dragon-face')), h('span.nm', D.DOOR.ru))));
    pins(); draw();
  }
  function pins() {
    D.SPOTS.forEach((s) => {
      const b = $('#pin-' + s.id); if (!b) return;
      const st = spotState(s); b.dataset.s = st;
      b.dataset.omen = S.omen.includes(s.id) && !S.done[s.id] && st !== 'lock' ? 1 : 0;
      $('.tag', b).textContent = '';
    });
  }
  HX.pins = pins; HX.buildPins = buildPins;

  // ---------- the card ----------
  const payLine = (g, mode) => {
    const p = mode === 'g' ? g.pay : { g: 1, x: 1 }, out = [];
    if (p.g) out.push(h('span', img('icon-gold'), (g.id === 'bridge' || g.id === 'mines' || g.id === 'hold' ? 'up to ' : '') + Math.round(p.g * D.AW)));
    if (p.x) out.push(h('span', img('icon-xp'), Math.round(p.x * D.XW)));
    return out;
  };
  function actBlock(s, mode) {
    const g = mode === 'g' ? s.g : s[mode], hunt = mode !== 'g';
    const lvl = hunt ? (g.lvl || s.lvl) : s.lvl, locked = lockedBy(lvl), key = s.id + (hunt ? ':' + mode : ''), done = S.done[key];
    // A place gives three goes a day: the first at its price, the second for energy, the third for gems.
    const n = done ? 0 : (S.tries[key] || 0), spent = n >= 3, cost = n === 1 ? 5 : g.cost;
    const go = () => {
      if (n === 1) return play(s, mode, 5);
      if (n === 2) { if (S.gems < 15) return shop(15, () => openCard(s.id)); S.gems -= 15; save(); hud(); return play(s, mode, 0); }
      play(s, mode);
    };
    const btn = h('button.pl.go.hascap' + (locked || spent ? '' : done ? '.smoke' : hunt ? '.crimson' : ''), { disabled: locked || spent, on: { click: go } },
      h('span.in', locked ? 'Closed' : spent ? 'Tomorrow' : done || n ? 'Again' : hunt ? 'Hunt' : 'Begin'),
      h('small.cap', locked ? 'from level ' + lvl + '' : spent ? 'three goes done' : done ? 'no reward' : n === 2 ? [img('icon-gems'), '15'] : cost ? [img('icon-stamina'), String(cost)] : 'free'));
    const pay = hunt ? [h('span', img('icon-gold'), D.AW), h('span', img('icon-xp'), D.XW), h('span', g.drop)] : payLine(g, mode);
    if (!hunt && S.omen.includes(s.id) && !g.noScrap) pay.push(h('span', { style: { color: 'var(--hex)' } }, img('t-scrap'), 'scrap'));
    if (!hunt && g.big) pay.push(h('span', img('mine-chest-closed'), 'chest of the week'));
    return h('div.act' + (hunt ? '.hunt' : ''),
      hunt ? img(g.art, 'mon') : null,
      h('h3', hunt ? g.ru : g.name),
      h('div.meta', h('span.chip', hunt ? (mode === 'rare' ? 'Rare beast' : 'Monster') : g.kind), hunt ? h('span.chip.ref', 'lv. ' + lvl) : h('span.chip.ref', 'like ' + g.ref),
        !hunt && !cost ? h('span.chip.hexc', 'free') : null),
      h('div.pay', pay), btn,
      h('div.st', locked ? 'Opens at level ' + lvl + ': beyond that the guards have not heard of you.' : spent ? 'Three goes a day. The place is shut until tomorrow.' : done ? 'Paid for today already. You can play again, with no reward.' : hunt ? g.line : ''));
  }
  function openCard(id) {
    const c = $('#card'); sfx('ui_open', 0.4);
    const door = id === 'door', s = door ? D.DOOR : spot(id); sel = id;
    c.className = 'panel'; c.hidden = false; c.style.animation = 'none'; void c.offsetWidth; c.style.animation = '';
    const bgpos = (-s.x * 1.5 + (W() - 16) / 2) + 'px ' + (-s.y * 1.5 + 60) + 'px';
    const body = h('div.body');
    if (door) {
      const F = ['pinky', 'ring', 'middle', 'index', 'thumb'], n = F.filter((f) => S.fingers[f]).length;
      body.append(h('h2', s.ru), h('div.en', s.en), h('p.lore', s.lore),
        h('div.hand', img('crest-hand-base', 'off'), F.filter((f) => S.fingers[f]).map((f) => img('crest-hand-' + f))),
        h('p.lore', { style: { textAlign: 'center' } }, 'Fingers: ' + n + ' of 5. The little finger is on the ship, the ring finger in the gallery, the index finger in the belly of the thing by the Ribs. The middle one moves through the black market, the thumb is with Malachar.'));
    } else {
      body.append(h('h2', s.ru), h('div.en', s.en + ' · from level ' + s.lvl + ''), h('p.lore', s.lore),
        // The same way into the Book the game's card has: a quiet line with a book by it.
        h('button.book', { on: { click: () => { sfx('scroll_unfurl', 0.4); modal({ parch: true, title: s.ru, text: [h('p', { style: { margin: '0 0 10px' } }, s.lore), h('p', { style: { margin: 0, color: '#5a2a18', fontWeight: 600 } }, 'In the game this line opens the place\'s page in the Book.')], btns: [{ t: 'Close', cls: 'smoke' }] }); } } }, img('ic-rules'), 'In the Book'),
        actBlock(s, 'g'));
      if (s.hunt) body.append(actBlock(s, 'hunt'));
      if (s.rare) body.append(actBlock(s, 'rare'));
    }
    c.replaceChildren(h('button.xbtn', { 'aria-label': 'Close', on: { click: () => closeCard() } }),
      h('div.win', h('div.bg', h('i', { style: { backgroundImage: 'url(' + A('map.webp') + ')', backgroundPosition: bgpos } })), h('div.rail'),
        img(door ? 'world-dragon' : s.art, 'art', s.ru)), body);
    fly(s.x, s.y + (H() / 2 - 150) / 1.07, 1.07, 600);
    $('#omen').hidden = true;
  }
  function closeCard(quiet) {
    if (!sel) return; if (quiet !== true) sfx('ui_close', 0.3); sel = null; $('#card').hidden = true; $('#omen').hidden = false;
    // The card let the camera hang past the map's lower edge; ease it back instead of snapping.
    const low = 2000 - H() / 2 / cam.z;
    if (cam.y > low) { slack = true; fly(cam.x, low, cam.z, 320); setTimeout(() => { slack = false; draw(); }, 380); }
  }
  HX.openCard = openCard; HX.closeCard = closeCard;

  // ---------- modal ----------
  const modal = HX.modal = function (o) {
    const m = $('#modal');
    const close = () => { m.hidden = true; m.replaceChildren(); }, got = (o.loot || []).filter((l) => l.img);
    const inner = o.parch
      ? h('div.parch', h('h3', o.title), h('div', o.text), h('div.btns', { style: { marginTop: '14px', display: 'flex', justifyContent: 'center' } }, btns()))
      : h('div.panel', o.art ? img(o.art, 'art') : null, h('h2' + (o.bad ? '.bad' : ''), o.title), o.text ? h('p', o.text) : null,
        got.length ? h('div.got', o.bad ? 'Still with you' : 'You got') : null,
        got.length ? h('div.loot', got.map((l, i) => h('span' + (l.cls ? '.' + l.cls : ''), { style: { animationDelay: 0.12 * i + 's' } }, img(l.img), h('b', l.t), l.l ? h('small', l.l) : null))) : null,
        (o.loot || []).filter((l) => !l.img).map((l) => h('p.lnote', l.t)),
        o.more || null, h('div.btns', btns()), o.fine ? h('div.fine', o.fine) : null);
    function btns() { return (o.btns || [{ t: 'Next' }]).map((b) => { const short = b.gems && S.gems < b.gems, cap = b.cap || (b.img ? [img(b.img), String(b.n)] : null); return h('button.pl.sm' + (b.cls ? '.' + b.cls : '') + (short ? '.short' : '') + (cap ? '.hascap' : ''), { on: { click: () => { close(); sfx(b.snd || (b.cls === 'smoke' ? 'ui_back' : 'ui_confirm'), 0.5); if (b.gems && S.gems < b.gems) return shop(b.gems, () => modal(o)); b.fn && b.fn(); } } }, h('span.in', b.t), cap ? h('small.cap', cap) : null); }); }
    m.replaceChildren(o.parch ? h('div', { style: { width: 'calc(100% - 40px)', maxWidth: '380px' } }, inner) : inner);
    m.hidden = false;
    return close;
  };

  // Not enough gems: this is the moment the game sells. The prototype hands them over and says so.
  function shop(need, back) {
    modal({ art: 'icon-gems', title: 'Not enough gems', text: 'You need ' + need + ', you have ' + S.gems + '. In the game the shop opens here: the player has already decided to go on, all that is left is not to get in the way.',
      btns: [{ t: 'Take', cap: '100 gems, demo', cls: 'gold', fn: () => { S.gems += 100; save(); hud(); sfx('ui_purchase', 0.6); back(); } }, { t: 'Back', cls: 'smoke', fn: back }],
      fine: 'Gems are free in the prototype. In the game this is a pack from the shop.' });
  }

  // ---------- rewards ----------
  // mult: how well it went, 0..1 (push-your-luck games bank less than the top).
  function grant(s, mode, mult, extra) {
    const hunt = mode !== 'g', g = hunt ? s[mode] : s.g, key = s.id + (hunt ? ':' + mode : ''), loot = [], paid = !S.done[key];
    if (!paid) return { loot: [{ t: 'This place has paid today already. That one was for the soul.' }], paid };
    const p = hunt ? { g: 1, x: 1 } : g.pay;
    const gold = Math.round(p.g * D.AW * mult / 5) * 5, xp = Math.round(p.x * D.XW * Math.max(mult, 0.5));
    if (gold) { S.gold += gold; loot.push({ img: 'icon-gold', t: '+' + gold, l: 'gold' }); }
    if (xp) loot.push({ img: 'icon-xp', t: '+' + xp, l: 'XP' });
    if (!hunt && !S.first[key]) { S.first[key] = 1; S.gems += 2; loot.push({ img: 'icon-gems', t: '+2', l: 'gems', cls: 'new' }); }
    if (!hunt && S.omen.includes(s.id) && !g.noScrap) { S.scraps++; S.seen.bag = false; loot.push({ img: 't-scrap', t: '+1', l: 'scrap, ' + Math.min(S.scraps, 6) + ' of 6', cls: 'new' }); }
    const r = Math.random();
    if (!hunt && g.cost && r < 0.12) { S.hp++; loot.push({ img: 'health_potion_small', t: '+1', l: 'health potion' }); }
    else if (!hunt && g.cost && r < 0.18) { S.focus++; loot.push({ img: 'focus-potion', t: '+1', l: 'Focus potion' }); }
    if (hunt) {
      const ch = mode === 'rare' ? 1 : /40/.test(g.drop) ? 0.4 : 0.2;
      if (mode === 'rare') { S.fingers.index = 1; loot.push({ img: 'crest-hand-base', t: 'the index finger', cls: 'new' }); }
      else if (Math.random() < ch) { S.sets++; loot.push({ img: 'dice-emblem-tank-chest', t: g.drop.split(',')[0], cls: 'new' }); }
      else loot.push({ t: 'No item dropped. The chance is the same tomorrow.' });
    }
    (extra || []).forEach((l) => loot.push(l));
    S.done[key] = 1; save(); hud(); pins(); omen();
    return { loot, paid };
  }
  function scrollCheck(then) {
    if (S.scraps < 6) return then && then();
    S.scraps -= 6; const sc = D.SCROLLS[S.scrolls % D.SCROLLS.length]; S.scrolls++;
    if (sc.open === 'dry') S.dryOpen = true;
    save(); sfx('scroll_unfurl', 0.7);
    modal({ parch: true, title: sc.t, text: [h('p', { style: { margin: '0 0 10px' } }, sc.body), h('p', { style: { margin: 0, color: '#5a2a18', fontWeight: 600 } }, sc.note)],
      btns: [{ t: 'Roll up', snd: 'cloth_rustle', fn: () => { buildPins(); omen(); if (sc.open === 'dry') { closeStage(); fly(318, 742, 1.07, 900); toast('New point: the Dry City'); } else then && then(); } }] });
  }

  // ---------- the stage ----------
  let live = null;
  // Inside the game the page is one place's deed: the app opens it and is told when it is over.
  HX.host = (m) => { try { window.webkit.messageHandlers.deed.postMessage(m); } catch (e) {} };
  // There the server keeps the purse: what a go costs, whether the place still pays today, and how much. The app asks it
  // and tells the page. pays: false is a go for nothing: the place has paid today, or (closed) it pays nobody yet.
  // Nothing is sold inside the page: no hint for gold, no second try for stamina or gems, no ransom.
  const SRV = HX.SRV = window.HX_EMBED ? (window.HX_EMBED.server || { pays: false, closed: true }) : null;
  const UNPAID = () => ({ t: SRV && SRV.closed ? 'Nobody is paid here yet. That one was for the soul.' : 'This place has paid today already. That one was for the soul.' });
  // A win is answered by the app with what the server paid: HX.reward({ gold, xp, notch, purse, hero }), or { failed: true } when no word came back.
  // climbs: a win of this go opens the next notch of the place (js/notches.js), whether or not the place still pays.
  let paidWord = null, onPaid = null;
  HX.reward = (r) => { paidWord = r || {}; if (onPaid) { const f = onPaid; onPaid = null; f(paidWord); } };
  function serverLoot(then) {
    const read = (r) => {
      if (r.failed) return then({ loot: [{ t: SRV.pays ? 'Word did not reach the city. No pay was given.' : 'No word came back from the city.' }], paid: false });
      const loot = [], next = r.notch ? [{ img: 't-stone', t: String(r.notch), l: 'notch opened', cls: 'new' }] : [];
      if (r.gold) loot.push({ img: 'icon-gold', t: '+' + r.gold, l: 'gold' });
      if (r.xp) loot.push({ img: 'icon-xp', t: '+' + r.xp, l: 'XP' });
      then({ loot: loot.concat(next, loot.length ? [] : [UNPAID()]), paid: loot.length > 0, word: r });
    };
    if (!SRV.pays && !SRV.climbs) return then({ loot: [UNPAID()], paid: false });
    if (paidWord) return read(paidWord);
    onPaid = read; setTimeout(() => { if (onPaid === read) { onPaid = null; read({ failed: true }); } }, 15000);
  }
  function closeStage(keep) {
    if (!live) return;
    live.dead = true; live.ti.forEach((o) => clearTimeout(o.id)); live.iv.forEach(clearInterval); cancelAnimationFrame(live.raf); live.off.forEach((f) => f());
    live = null; const st = $('#stage'); st.hidden = true; st.replaceChildren(); hud(); pins(); omen(); ambient(); HX.music('world');
    if (window.HX_EMBED && keep !== true) HX.host({ type: 'close' });
  }
  HX.closeStage = closeStage;
  // The game already sells this: a full bar for gems, dearer each time, four times a day.
  const REFILL = [50, 80, 140, 240];
  function needEnergy(cost, go) {
    const k = S.refills || 0, price = REFILL[k]; sfx('focus_empty', 0.6);
    modal({ art: 'stamina_potion_small', title: 'The tribute has run out', bad: true,
      text: 'You need ' + cost + ' stamina, you have ' + S.st + '. It comes back by itself: one every eight minutes. Or top up with someone else\'s.',
      btns: (price ? [{ t: 'Refill', snd: 'potion_use', img: 'icon-gems', n: price, gems: price, fn: () => { S.gems -= price; S.refills = k + 1; S.st = 180; save(); hud(); go(); } }] : []).concat([{ t: 'Wait', cls: 'smoke' }]),
      fine: price ? 'The game has this already: a full bar for gems, the price grows (50, 80, 140, 240), up to four times a day. The prototype only leads to it at the right moment.' : 'Four refills today already. Now you can only wait.' });
  }
  // The app holds its own curtain over the page until the place stands: painting in, lettering in (or late), one paint done.
  function standing(ctx) {
    if (!window.HX_EMBED) return;
    const late = new Promise((ok) => setTimeout(ok, 600)), type = document.fonts ? document.fonts.ready : late;
    Promise.race([type, late]).then(() => setTimeout(() => { if (!ctx.dead) HX.host({ type: 'ready' }); }, 50));
  }
  function play(s, mode, retry) {
    const hunt = mode !== 'g', g = hunt ? s[mode] : s.g, key = s.id + (hunt ? ':' + mode : '');
    const fn = HX.games[hunt ? 'fight' : g.id]; if (!fn) return toast('This game is not built yet.');
    const paid = !S.done[key], cost = SRV ? 0 : paid ? (retry != null ? retry : g.cost) : 0;
    paidWord = onPaid = null;
    if (cost > S.st) return needEnergy(cost, () => play(s, mode, retry));
    if (cost) { S.st -= cost; save(); hud(); }
    closeCard(true); closeStage(true); sfx(hunt ? 'dungeon_boss_appear' : 'dungeon_enter', 0.5);
    const st = $('#stage'), fell = S.fell = S.fell || {}, step = key + '@' + ((SRV && SRV.notch) || 0);
    const ctx = live = { s, g, mode, notch: (!hunt && SRV && SRV.notch) || 0, ti: [], iv: [], off: [], raf: 0, dead: false,
      body: h('div.st-body'), foot: h('div.st-foot'), infoEl: h('div.info'), acts: h('div.acts'),
      // Numbers go on plates, big; the sentence that is left stays a hint under them.
      info(t) {
        const el = this.infoEl;
        if (typeof t !== 'string') { el.dataset.t = ''; el.replaceChildren(...[].concat(t)); return; }
        if (t === el.dataset.t) return; el.dataset.t = t;
        const stats = [], rest = [];
        t.split(/(?<=[.!?])\s+/).forEach((part) => { const m = part.match(/^([A-Z][a-z ]*?):?\s(\d+)(?:\sof\s(\d+))?\.?$/); if (m) stats.push(m); else rest.push(part); });
        const old = {}; el.querySelectorAll('.sc').forEach((n) => { old[n.dataset.k] = n.dataset.v; });
        el.replaceChildren(...[
          stats.length ? h('div.score', stats.map((m) => { const v = m[2] + (m[3] ? '/' + m[3] : ''); return h('span.sc' + (old[m[1]] != null && old[m[1]] !== v ? '.bump' : ''), { 'data-k': m[1], 'data-v': v }, h('b', m[2], m[3] ? h('i', '/' + m[3]) : null), h('small', m[1])); })) : null,
          rest.length ? h('p.hint', rest.join(' ')) : null].filter(Boolean));
      },
      after(f, ms) { const o = { left: ms, go: () => { o.at = performance.now(); o.id = setTimeout(() => { o.done = true; if (!this.dead) f(); }, o.left); } }; this.ti.push(o); if (!this.paused) o.go(); return o; },
      every(f, ms) { const t = setInterval(() => { if (!this.dead && !this.paused) f(); }, ms); this.iv.push(t); return t; },
      // While the rules lie over a game, or a round is being shown, its clock stands.
      pause() { if (this.paused) return; this.paused = true; this.ti.forEach((o) => { if (!o.done && o.id) { clearTimeout(o.id); o.left = Math.max(0, o.left - (performance.now() - o.at)); } }); },
      resume() { if (!this.paused) return; this.paused = false; this.ti.forEach((o) => { if (!o.done) o.go(); }); },
      frame(f) { const loop = (now) => { if (this.dead) return; if (f(now) !== false) this.raf = requestAnimationFrame(loop); }; this.raf = requestAnimationFrame(loop); },
      // One desk for every game (css: "the desk"): the numbers, the hint, the row of deeds. The main button is ember, big and on the
      // right; what helps stands dark on its left; gold takes the loot and leaves. opt.tool: Restart, beside the hint.
      btn(t, cls, fn, opt) { opt = opt || {}; const cap = opt.img ? [img(opt.img), String(opt.n)] : null; const b = h('button.pl.sm' + (cls ? '.' + cls : opt.tool ? '' : '.main') + (cap ? '.hascap' : '') + (opt.tool ? '.tool' : ''), { on: { click: () => { sfx(opt.snd || 'ui_tap', 0.5); fn(b); } } }, h('span.in', opt.icon ? img(opt.icon) : null, t), cap ? h('small.cap', cap) : null); (opt.tool ? this.foot : this.acts).append(b); return b; },
      clear() { this.acts.replaceChildren(); },
      // The desk takes its full height before the scene is measured, and keeps the row of deeds through the whole game.
      stand(id) { this.infoEl.dataset.t = ''; this.infoEl.replaceChildren(h('div.score', h('span.sc')), h('p.hint')); this.acts.classList.toggle('keep', !BOARD.includes(id)); },
      // Head, chest or legs: the same three plates wherever a zone is chosen.
      zones(fn) { this.clear(); return ZONES.map((z) => this.btn(ZBTN[z], 'iron', (b) => fn(z, b), { icon: 'dice-emblem-warrior-' + z, snd: 'ui_tap' })); },
      hintBtn(fn) { const price = 150; const b = this.btn('Hint', 'smoke', (b) => { if (S.gold < price) { sfx('ui_error', 0.5); return toast('Not enough gold.'); } S.gold -= price; save(); hud(); sfx('enchant_glow', 0.5); fn(b); }, { img: 'icon-gold', n: price, snd: 'coin_drop' }); if (SRV) b.remove(); return b; },
      win(o) { if (this.over) return; this.over = true; o = o || {}; delete fell[step]; sfx(o.sfx || 'ui_quest_complete', 0.5); if (this.fx) this.fx.burst();
        const mult = o.mult == null ? 1 : o.mult, wait = o.wait == null ? 500 : o.wait;
        // The win is celebrated at once (js/win.js); the server's word on the pay joins it when it comes.
        let feast = null, came = null;
        const pay = (r) => {
          if (!feast) { came = r; return; }
          const w = r.word || {}, take = (n) => r.loot.find((l) => l.img === n), of = (l) => l ? +l.t.slice(1) : 0;
          feast.pay({ paid: r.paid, word: w, gold: of(take('icon-gold')), xp: of(take('icon-xp')), notch: w.notch || 0,
            more: r.loot.filter((l) => l.img && !['icon-gold', 'icon-xp'].includes(l.img) && !(SRV && l.img === 't-stone')), note: r.loot.filter((l) => !l.img).map((l) => l.t).join(' ') });
        };
        this.after(() => {
          feast = HX.victory({ art: o.art || (hunt ? 'reward-art-gold-heap' : g.big ? 'mine-chest-open' : 'reward-art-gold-purse'), title: o.title || (hunt ? 'It fell' : 'It came together'), text: o.text,
            onTake: () => scrollCheck(() => { closeStage(); o.then && o.then(); }) });
          if (came) pay(came);
        }, wait);
        // In the game the card shows what the server paid and nothing else: the prototype's own finds stay in the prototype.
        if (SRV) { save(); HX.host({ type: 'result', spot: s.id, mode, win: true, mult }); return serverLoot(pay); }
        pay(grant(s, mode, mult, o.loot)); },
      lose(o) { if (this.over) return; this.over = true; o = o || {}; fell[step] = (fell[step] || 0) + 1; sfx(o.sfx || 'ui_upgrade_fail', 0.6); st.classList.add('hurt'); setTimeout(() => st.classList.remove('hurt'), 650);
        const n = S.tries[key] = (S.tries[key] || 0) + 1, btns = []; HX.host({ type: 'result', spot: s.id, mode, win: false });
        if (SRV) { if (!SRV.pays && !SRV.climbs) btns.push({ t: 'Again', cap: 'no reward', fn: () => play(s, mode) }); }
        else if (paid && n === 1) btns.push({ t: 'Again', img: 'icon-stamina', n: 5, fn: () => play(s, mode, 5) });
        else if (paid && n === 2) btns.push({ t: 'Again', img: 'icon-gems', n: 15, gems: 15, fn: () => { S.gems -= 15; save(); play(s, mode, 0); } });
        else if (!paid) btns.push({ t: 'Again', cap: 'no reward', fn: () => play(s, mode) });
        if (o.buyout && paid && !SRV) btns.push({ t: 'Ransom', snd: 'pouch_drop', img: 'icon-gems', n: 20, cls: 'gold', gems: 20, fn: () => { S.gems -= 20; this.over = false; this.win({ mult: o.buyout, title: 'Carried off', text: 'The guards looked away. It cost twenty gems.' }); } });
        btns.push({ t: 'Leave', cls: 'smoke', fn: closeStage });
        save();
        this.after(() => modal({ art: o.art, title: o.title || 'Not this time', bad: true, text: o.text, btns,
          // Three falls in a row on a notch: a lower one is offered, nothing is taken away.
          fine: SRV ? (ctx.notch > 1 && fell[step] >= 3 ? 'Three falls in a row. The notch below is easier: pick it on the place\'s card.' : SRV.pays ? 'The place still pays today. A new go starts from its card.' : SRV.climbs ? 'A new go starts from the place\'s card.' : null)
            : paid ? (n === 1 ? 'The first extra try costs stamina, the second gems. A place gives no more than two a day.' : n === 2 ? 'The second try is for gems. There will be no third today.' : 'That is all for today. The place opens again tomorrow.') : null }), o.wait == null ? 450 : o.wait); },
    };
    const bgpos = (-s.x * 0.75 + W() / 2) + 'px ' + (-s.y * 0.75 + H() / 3) + 'px';
    const fxc = h('canvas.fxl'), gid = hunt ? 'fight' : g.id;
    // The board first: the notch's brief is said in its own numbers. A notch has its own deck, a go without one the old deck.
    const own = HX.notchDeck(gid, ctx.notch), deck = own || HX.DECKS[gid];
    if (deck) HX.L[gid] = deck[HX.deal(own ? gid + ctx.notch : gid, deck.length, 1)[0]];
    const where = [s.ru, hunt ? 'hunt' : ctx.notch ? 'notch ' + ctx.notch : g.kind].join(' · ');
    st.replaceChildren(h('div.bg.scene', { style: { backgroundImage: 'url(' + A('bg-' + s.id) + ')' } }), h('div.bg2'), fxc,
      h('div.st-top', h('div.where', where), h('h2', hunt ? g.ru : g.name),
        h('button.rbtn', { 'aria-label': 'Rules', on: { click: () => { sfx('scroll_unfurl', 0.4); ctx.pause(); const back = () => ctx.resume(); HX.rules(s, mode, back, HX.DEMO[gid] && !ctx.over && (() => HX.demo(ctx, gid, back))); } } }, img('ic-rules')),
        h('button.xbtn', { 'aria-label': 'Exit', on: { click: () => { sfx('dungeon_door_close', 0.5); closeStage(); } } })),
      hunt ? null : h('div.st-brief', HX.notchBrief(ctx, gid) || g.brief), ctx.body, ctx.foot);
    ctx.foot.append(ctx.infoEl, ctx.acts);
    st.hidden = false; st.style.animation = 'none'; void st.offsetWidth; st.style.animation = '';
    const pre = new Image(), ldr = h('div.ldr', h('i')); pre.onload = pre.onerror = () => { ldr.remove(); standing(ctx); }; pre.src = A('bg-' + s.id); if (!pre.complete) st.append(ldr);
    st.dataset.g = gid; st.classList.add('fresh'); setTimeout(() => st.classList.remove('fresh'), 800);
    ctx.fx = HX.fx(ctx, fxc, HX.FXK[s.id]); ambient(s.id); HX.music(hunt || g.id === 'duel' ? 'fight' : 'world');
    // The first time at a game a round of it is played before the hero's eyes (js/demo.js); a game that has none opens its
    // rules instead. The game, and any clock in it, starts after that.
    const begin = () => {
      if (ctx.dead) return;
      ctx.stand(gid); fn(ctx);
    };
    S.rs = S.rs || {}; S.dm = S.dm || {};
    if (HX.DEMO[gid] && !S.dm[gid]) { S.dm[gid] = S.rs[gid] = 1; save(); HX.demo(ctx, gid, begin); }
    else if (!S.rs[gid]) { S.rs[gid] = 1; save(); HX.rules(s, mode, begin, null, true); } else begin();
  }
  HX.play = play;
  // The plates of the desk are at hand before the first of them is needed: a button never comes up as a bare word.
  ['plate-ember', 'plate-smoke', 'plate-gold', 'plate-iron', 'plate-disabled', 'plate-ember-pressed'].forEach((n) => { (HX.plates = HX.plates || []).push(Object.assign(new Image(), { src: A(n) })); });

  // ---------- journal ----------
  let jtab = 'do';
  function journal() {
    const j = $('#journal'); S.seen.bag = true; hud();
    const tab = (id, t) => h('button' + (jtab === id ? '.on' : ''), { on: { click: () => { jtab = id; sfx('ui_slide', 0.4); journal(); } } }, t);
    const body = h('div.jb');
    if (jtab === 'do') {
      body.append(h('div.jsec', 'Hero level in the prototype'), h('div.jlv', [12, 32, 50].map((l) => h('button' + (S.lvl === l ? '.on' : ''), { on: { click: () => { S.lvl = l; sfx('ui_toggle', 0.5); save(); pins(); journal(); } } }, l + ' lvl'))),
        h('p.src', 'Places open by level: the higher your name in Grotmund\'s book, the farther the guards let you go.'),
        h('div.jlv', h('button', { on: { click: () => { HX.newDay(); sfx('count_drum', 0.6); journal(); toast('A new day: the places are open again, the omen has changed.'); } } }, 'New day'),
          h('button', { on: { click: () => { HX.reset(); sfx('chain_break', 0.5); journal(); toast('From the start.'); } } }, 'Reset all')),
        h('div.jsec', 'Deeds beyond the wall: ' + D.SPOTS.filter((s) => !s.hidden || S.dryOpen).length));
      D.SPOTS.forEach((s) => {
        if (s.hidden && !S.dryOpen) return;
        const st = spotState(s);
        body.append(h('button.jrow', { on: { click: () => { j.hidden = true; openCard(s.id); } } }, img(s.icon),
          h('b', s.ru), h('em' + (st === 'done' ? '.done' : st === 'lock' ? '.lock' : ''), st === 'done' ? 'done' : st === 'lock' ? 'lv. ' + s.lvl : s.g.cost ? s.g.cost + ' stamina' : 'free'),
          h('small', s.g.name + ' · ' + s.g.kind.toLowerCase() + ', like ' + s.g.ref + (s.hunt ? ' · monster at ' + s.hunt.lvl + ' lvl' : ''))));
      });
    } else if (jtab === 'bag') {
      const F = ['pinky', 'ring', 'middle', 'index', 'thumb'].filter((f) => S.fingers[f]).length;
      body.append(h('div.jsec', 'Loot'), h('div.jbag',
        h('div', img('t-scrap'), S.scraps + ' / 6', h('small', 'scraps toward a scroll')),
        h('div', img('loot-arcane-scroll'), S.scrolls, h('small', 'scrolls read')),
        h('div', img('crest-hand-base'), F + ' / 5', h('small', 'fingers of the hand')),
        h('div', img('health_potion_small'), S.hp, h('small', 'health potions')),
        h('div', img('focus-potion'), S.focus, h('small', 'Focus potions')),
        h('div', img('t-crystal'), S.tokens, h('small', 'blue for Rix')),
        h('div', img('t-stone'), S.notches, h('small', 'notches on the sword')),
        h('div', img('dice-emblem-tank-chest'), S.sets, h('small', 'set gear')),
        h('div', img('rush2-icon-torch'), S.torch ? 'burning' : 'no', h('small', 'Rowan\'s torch'))),
        h('div.jsec', 'Scrolls'));
      if (!S.scrolls) body.append(h('p.src', 'None yet. Six scraps from the places of the omen make a scroll.'));
      D.SCROLLS.slice(0, Math.min(S.scrolls, D.SCROLLS.length)).forEach((sc) => body.append(h('div.say', img('loot-wail-scroll'), h('div', h('b', sc.t), sc.body))));
      body.append(h('div.jsec', 'Locks'), h('p.src', S.codeKnown ? 'The pool has shown the first two blows of the chest on the ship. They are in the lock already.' : 'The Glow Pool shows the code of the chest on the ship.'));
    } else {
      D.RULES.forEach(([t, list]) => { body.append(h('div.jsec', t)); list.forEach((x) => body.append(h('p.jtxt', x))); });
      body.append(h('div.jsec', 'What this stands on'),
        h('p.src', h('b', 'The market, December 2026. '), 'Block Blast: second of the year by downloads, 237.6M. Arrows – Puzzle Escape: seventh, 122.3M. Arrow puzzles became the most common trend of the autumn, sorting games next; the new genre is turning rings.'),
        h('p.src', h('b', 'Habit. '), 'NYT daily puzzles were played 11.2 billion times in 2025. The lock, the trail and "The Five" are one task a day, like Wordle, Zip and Queens.'),
        h('p.src', h('b', 'Money. '), 'Casual puzzles earn on "one more try", lives and hints. The same here, but through stamina, gems and gold, which the game already has.'),
        h('p.src', 'The numbers in the prototype are rough. Before the move they must go through the economy simulator.'));
    }
    j.replaceChildren(h('div.jh', h('h2', 'Journal'), h('button.xbtn', { 'aria-label': 'Close', on: { click: () => { j.hidden = true; sfx('ui_back', 0.4); hud(); } } })),
      h('div.tabs', tab('do', 'Deeds'), tab('bag', 'Loot'), tab('rules', 'Rules')), body);
    j.hidden = false;
  }
  HX.journal = journal;

  // A finger lifted off a plate presses it at once. WebKit asks first whether the page changed under the finger and, when it did,
  // takes the tap for a hover and sends no click: while a deed is running (things surface, seconds tick) the way out, the rules
  // and the plates of the lesson stood dead. The late click of the same finger is dropped, or it would press what came up there.
  function quick() {
    const NEAR = 24, LATE = 600; let held = null, sent = null;
    const far = (e, p) => Math.hypot(e.clientX - p.x, e.clientY - p.y) > NEAR;
    document.addEventListener('pointerdown', (e) => {
      const b = e.isTrusted && e.isPrimary && e.pointerType !== 'mouse' && e.target.closest && e.target.closest('button');
      held = b ? { b, id: e.pointerId, x: e.clientX, y: e.clientY } : null;
    }, true);
    document.addEventListener('pointercancel', () => { held = null; }, true);
    document.addEventListener('pointerup', (e) => {
      const p = held; held = null;
      if (!p || p.id !== e.pointerId || far(e, p) || !p.b.isConnected) return;
      sent = { x: e.clientX, y: e.clientY, t: performance.now() }; p.b.click();
    }, true);
    addEventListener('click', (e) => {
      if (!e.isTrusted || !sent || performance.now() - sent.t > LATE || far(e, sent)) return;
      sent = null; e.stopImmediatePropagation(); e.preventDefault();
    }, true);
  }

  HX.start = function (boot) {
    HX.load(boot);
    buildPins(); bindMap(); hud(); omen();
    $('#b-journal').onclick = () => { sfx('quill_scratch', 0.5); journal(); };
    $('#b-world').onclick = () => { closeCard(true); sfx('ui_slide', 0.4); const far = Math.max(W() / 1500, H() / 2000); if (cam.z > far * 1.15) fly(750, 1000, far, 700); else fly(640, 420, 1.0, 700); };
    $('#b-sound').onclick = () => { S.sound = !S.sound; save(); hud(); sfx('ui_toggle', 0.5); ambient(live && live.s.id); HX.music(); };
    // Nothing is pressed in silence: a button that has no sound of its own still gets the plate tap.
    document.addEventListener('click', (e) => { const b = e.target.closest && e.target.closest('button'); if (b && !b.disabled && performance.now() - lastSfx > 90) sfx('ui_tap', 0.35); });
    quick();
    draw();
    if (window.HX_EMBED) {
      // One deed, always open. What it costs and pays is the server's to decide (SRV), not this page's.
      document.documentElement.classList.add('embed'); S.tries = {}; S.st = 180; S.lvl = 50; S.scraps = 0; S.sound = !window.HX_EMBED.silent;
      const e = spot(window.HX_EMBED.spot); S.done = e && !SRV.pays ? { [e.id]: 1 } : {};
      if (e) play(e, 'g'); else HX.host({ type: 'close' });
      return;
    }
    setTimeout(() => fly(600, 430, 0.95, 1400), 350);
  };
})();
