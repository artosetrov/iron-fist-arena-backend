// The order of events on the stage. Words, buttons and everything that counts (stamina, health, rewards, progress) belong to
// the app: LivingDungeonView.swift shows them when this file tells it which screen it is, and calls the functions marked "app:" below.
//
// Screens: film (a scene, a tap skips it) · map · card <place> (a slain or a closed place) · meet <n> (he stands before you, FIGHT)
//          calm <n> (the room of a slain one) · dark <n> (a look into a closed room) · clash (FIGHT pressed) · fall (he burns) · won · lost
'use strict';
let firstWin = true, screen = '', line0 = '', ready = false, streamT = 0;
const seenHosts = new Set();
const tell = (name, text = '', n = 0) => NATIVE.tell(name, text, n);
const ui = (name, n = 0) => { screen = name; tell('screen', name, n); };
const say = (t, ms = 3600) => { if (t) tell('say', t, ms); };
const powerOf = (n) => .3 + n * .075;

// ---------- app: a dungeon opens. o: {id, won, still, film, quick, line, data, common}
async function start(o) {
  const id = (WID = o.id), w = WORLDS[id], D = JSON.parse(o.data), C = JSON.parse(o.common); still = !!o.still; line0 = o.line || '';
  W = { ...DEF, ...w, touch: { ...DEF.touch, ...w.touch }, birth: { ...DEF.birth, ...w.birth } }; [WW, WH] = D.size; GEO = D.geo; AUTO = D.auto; PACK = D.pack; ({ bosses: BOSSES, places: PLACES, way: WAY, rooms: ROOMS, omen: OMEN } = w); W.back = [...W.abyss.box, W.abyss.h0];
  ORDER = W.order || [...Array(11).keys()].sort((a, b) => (GEO['c' + a][5] || 0) - (GEO['c' + b][5] || 0) || GEO['c' + a][1] - GEO['c' + b][1]); SUP = Object.keys(GEO).filter((k) => k[0] === 's');
  life.map = C.life; [life.w, life.h] = C.life._; own.map = D.life || {}; [own.w, own.h] = D.life ? D.life._ : [1, 1]; fgs.map = D.fg || {}; [fgs.w, fgs.h] = D.fg ? D.fg._ : [1, 1];
  won = clamp(o.won || 0, 0, 10); firstWin = won === 0; lampsOf(); seedLife(); standHero(cur()); power = powerT = powerOf(won); lv.fill(.1); wk.fill(0); for (let i = 0; i <= cur(); i++) wk[i] = 1; openW = woken = cur(); Object.assign(cam, home(0)); SND.open(W.loops || []); if (W.setup) W.setup();
  // the story of the place, for the cards of the app
  tell('world', JSON.stringify({ places: BOSSES.map((b) => ({ name: b.place, lore: b.lore })), bridges: W.bridge.slice(1), rises: W.rises || 'rises', rest: W.rest || '', deeper: W.deeper, last: W.last, quiet: W.quiet, hello: W.hello }));
  const list = ['abyss', ...(W.layers || []), ...ORDER.map((n) => 'c' + n), ...Array.from({ length: Math.min(10, cur() + 1) }, (_, i) => 'w' + (i + 1))].filter((k) => k === 'abyss' || (W.layers || []).includes(k) || GEO[k]), sheet = async (at, kind, name) => { const p = await ask(kind, name); at.t = p.C; at.w = at.w || p.w; at.h = at.h || p.h; };
  const got = await Promise.all([sheet(life, 'shared', 'life'), sheet(heroS, 'shared', 'hero'), D.life ? sheet(own, 'picture', 'life') : 1, D.fg ? sheet(fgs, 'picture', 'fg') : 1, ...list.map(need), ...Object.entries(W.pics || {}).map(async ([k, f]) => { const p = await ask('picture', f.replace(/\.\w+$/, '')); PIC[k] = { t: p.C, w: p.w, h: p.h }; return 1; })]);
  if (got.includes(null)) { tell('broken'); return; }
  ready = true; tell('ready'); arrive(o.film && !still); const i = cur();
  await sharpen(i); for (const k of ['b' + i, 'r' + i, 'b' + Math.min(10, i + 1), ...Object.keys(GEO).filter((e) => e[0] === 's' || e[0] === 'w')]) { if (S[k]) continue; await need(k); await breathe(40); } NATIVE.tidy();
}

// ---------- the first look at a dungeon is a film; after that the player is simply there
function arrive(film) {
  view = 'map'; busy = true; blackout = 1; ui('film'); SND.play('torch_ignite', .8);
  scene(async (w) => {
    if (!film) { const h = won >= 10 ? whole() : home(cur()); Object.assign(cam, h, { z: h.z * (won >= 10 ? 1.2 : .8) }); limit(); tween(700, (k) => { blackout = 1 - k; }); await w(fly(h, 1300)); return; }
    if (W.intro) { await W.intro(w); return; }
    Object.assign(cam, whole()); limit(); const old = powerT; powerT = power = 0; tween(1500, (k) => { blackout = 1 - k; });
    await w(pause(900)); SND.play('thunder_rumble', .5); SND.heart(.5); powerT = old + .25; await w(pause(W.face ? 500 : 1300)); if (W.face) { await w(fly(W.face(), 1900)); await w(pause(700)); }
    const d = home(0); await w(fly({ ...d, y: d.y - 60, z: ZH() * .92 }, 2300)); SND.play('dungeon_gate_close', .5); SND.heart(.12); powerT = old; await w(pause(350)); await w(runWay(0, cur()));
    await w(fly(home(cur()), 900));
  }).then((ok) => { if (!ok || !W) return; blackout = 0; powerT = won >= 10 ? 1.5 : powerOf(won); settle(); if (film) setTimeout(() => { if (view === 'map' && !busy) say(W.hello, 4200); }, 900); });
}
// the camera runs down the way to the place where the hero waits
function runWay(a, b) {
  let P = wayPts(a, 'in').concat(wayPts(a, 's')); for (let i = a; i < b; i++) P = P.concat(wayPts(i, 'out'), (W.via && W.via[i + 1]) || [], wayPts(i + 1, 'in'), wayPts(i + 1, 's')); const L = lengthOf(P), c0 = { ...cam }, z0 = cam.z; flight = null;
  return tween(1100 + 640 * (b - a), (k) => { const q = pointOn(P, L * k), e = ss(0, .12, k); cam.x = mix(c0.x, q[0], e); cam.y = mix(c0.y, q[1] - 40, e); cam.h += (planeAt(cam.x, cam.y) - cam.h) * .2; cam.z = z0 * (1 - .16 * Math.sin(k * Math.PI)); limit(); }, (k) => k < .5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2);
}
function settle() {
  busy = false; view = 'map'; focus = 0; sel = 0; const h = home(cur());
  if (won >= 10) { Object.assign(cam, whole()); limit(); } else if (Math.hypot(cam.x - h.x, cam.y - h.y) > 700 || cam.z < ZH() * .5) Object.assign(cam, h);
  standHero(cur()); ui('map', cur()); SND.mood(0); SND.place(OMEN[cur()].amb, .32); SND.heart((cur() > 7 ? .35 : .1) * W.beat);
}

// ---------- map
function placeAt(sx, sy) { let best = -1, bd = 1; for (let i = 0; i < 11; i++) { if (vis(i) < .5) continue; const q = GEO['c' + i], p = proj(q[0] + q[2] / 2, q[1] + q[3] * .48, baseOf(i)), d = Math.hypot((sx - p[0]) / (q[2] * .45 * p[2]), (sy - p[1]) / (q[3] * .42 * p[2])); if (d < bd) { bd = d; best = i; } } return best; }
function choose(i) {
  if (i < 0) { closeCard(); return; } SND.play('ui_tap', .7); if (i === 0) { closeCard(); fly(home(0), 800); say(line0, 4200); return; }
  if (i === cur() && won < 10) { closeCard(); meet(i); return; }
  sel = i; focus = 1; const slain = i <= won, h = home(i); fly({ ...h, y: h.y + VH * .1 / h.z }, 850); ui('card', i); SND.place(OMEN[i].amb, slain ? .15 : .5); if (!slain) SND.play('creature_growl', .35, 0, .7 + i * .03);
}
// app: the card's X
function closeCard() { if (screen !== 'card') return; sel = 0; focus = 0; ui('map', cur()); SND.place(OMEN[cur()].amb, .32); }
// app: the map button: the whole world, and back to the hero
function world() { if (busy || view !== 'map') return; SND.play('ui_tap', .7); closeCard(); if (cam.z > ZH() * .5) fly(whole(), 1300); else fly(home(cur()), 1300); }
// app: the card's button
function visit() { const i = sel; if (i) meet(i, i <= won ? 'calm' : 'dark'); }
// app: the big button of the map
function go() { if (busy || view !== 'map') return; if (won < 10) { SND.play('ui_tap', .8); closeCard(); meet(cur()); } else { SND.play('gong_hit', 1); say(W.listen || 'It is listening too.'); } }

// ---------- into the room
const WARM = ['dungeon_boss_appear', 'dungeon_boss_appear_2', 'creature_growl', 'creature_growl_2', 'creature_growl_3', 'boss_land', 'swing_whoosh', 'swing_whoosh_2', 'hit_critical', 'combat_death', 'finale_burst'];
function meet(i, mode = 'meet') {
  if (busy) return; busy = true; const foot = footOf(i); ui('film'); sel = i; focus = 1; SND.play('ui_tap_heavy', .8); if (mode === 'meet') SND.mood(1, .8); SND.place(OMEN[i].amb, mode === 'meet' ? .95 : .5, .5); SND.warm(WARM.concat(OMEN[i].cues.filter((c) => typeof c[1] === 'string').map((c) => c[1]), OMEN[i].warm || []));
  scene(async (w) => {
    [0, 330, 640].forEach((d, k) => setTimeout(() => SND.play('footstep_stone' + ['', '_2', '_3'][k], .8), d)); const down = fly({ x: foot[0], y: foot[1] - 60, z: ZH() * 1.7, h: baseOf(i) }, 950, (k) => k * k); tween(900, (k) => { blackout = k * k * k; }); const both = Promise.all([need('r' + i), need('b' + i)]); await w(down); await w(both); if (!S['r' + i]) throw new Error('room');
    dropRooms(['r' + i, 'r' + Math.min(10, i + 1)]); openRoom(i, mode); view = 'room'; blackout = 0;
    if (mode !== 'meet') { await w(pause(700)); ui(mode, i); return; }
    // he has burst in once: the next time only the end of it
    if (seenHosts.has(i)) { RM.p = Math.max(0, OMEN[i].len - 1.5); RM.cued = OMEN[i].cues.filter((c) => c[0] < RM.p).length; } seenHosts.add(i);
    await w(new Promise((ok) => { RM.end = ok; })); ui('meet', i); SND.play('seal_stamp', .8); SND.place(OMEN[i].amb, .3); need('r' + Math.min(10, i + 1));
  }).then((ok) => { if (ok) busy = false; });
}
// app: back from a room to the map
function back() { if (busy || view !== 'room') return; busy = true; SND.play('ui_tap', .7); ui('film'); const i = RM.i; scene(async (w) => { await w(tween(380, (k) => { blackout = k; })); view = 'map'; Object.assign(cam, home(i)); cam.z *= 1.25; limit(); fly(home(i), 900); await w(tween(500, (k) => { blackout = 1 - k; })); }).then((ok) => { if (!ok) return; blackout = 0; settle(); }); }

// ---------- the fight itself is on the dice table, another screen of the app
// app: FIGHT. He comes at you; then only his eyes are left in the dark until the table is laid ('struck')
function strike() {
  if (busy || view !== 'room') return; busy = true; ui('clash'); SND.play('ui_tap_heavy', 1); SND.play('creature_growl', .9, 0, .8); SND.play('swing_whoosh', .9, 0, .7, .22);
  scene(async (w) => { await w(tween(620, (k) => { RM.rush = k; }, (k) => k * k)); SND.play('boss_land', 1); RM.wait = 1; SND.breath(0, .2); SND.place('', 0, .3); tell('struck'); }).then((ok) => { if (ok) busy = false; });
}
// app: the table could not be laid, or the player came back without a result
function stay() { if (view !== 'room') return; seq++; busy = false; RM.wait = 0; RM.burn = 0; SND.breath(1, .6); SND.mood(1, .6); SND.place(OMEN[RM.i].amb, .3); const from = RM.rush || 0; tween(420, (k) => { RM.rush = from * (1 - k); }); ui('meet', RM.i); }
// app: the fight is over and he won it
function lost() { if (view !== 'room') return; busy = false; RM.wait = 0; RM.rush = 0; blackout = 0; SND.breath(1, 1.2); SND.mood(.6, 1.2); ui('lost', RM.i); }
// app: the fight is over and he is dead: he falls to ash in his own room, then the app shows what he left
function fell() {
  if (view !== 'room') return; const i = RM.i, ash = ROOMS[i].burnC || [1, .5, .16], top = Math.max(...ash); busy = true; RM.wait = 0; RM.rush = 0; RM.burn = 0; RM.ash = 0; RM.gone = false; ui('fall', i);
  scene(async (w) => {
    blackout = 1; RM.hit = 1; RM.sw = 12; tween(260, (k) => { blackout = 1 - k; }); SND.play('combat_death', 1); SND.play('finale_burst', .8, 0, 1, .15); SND.breath(1, 1.5); SND.mood(0, 1.5);
    await w(tween(1700, (k) => { RM.burn = k; RM.ash = ss(.5, 1, k); if (Math.random() < .85) for (let j = 0; j < 3; j++) ember(RM.at[0] + rnd(-.34, .34) * RM.at[2], RM.at[1] - RM.at[2] * mix(.95, .1, k) + rnd(-20, 20), 0, mul(ash, 1 / top), { scr: 1, vx: rnd(-30, 30), vy: rnd(-150, -40), l: rnd(.8, 1.9), s: rnd(1, 2.6) }); }, (k) => k));
    RM.gone = true; RM.burn = 0; SND.hush(OMEN[i].amb, .6); ui('won', i);
  }).then((ok) => { if (ok) busy = false; });
}

// ---------- after a win: what is left of him goes down, the next way is born, the hero moves on
async function tribute(w, i, last) {
  const f = footOf(i), h0 = baseOf(i), to = W.sinkTo, eye = [W.abyss.box[0] + to[0] * W.abyss.box[2], W.abyss.box[1] + to[1] * W.abyss.box[3]], deep = to[2] === undefined ? W.abyss.h0 + 40 : to[2];
  const a = { x: f[0], y: f[1] - 60, h: h0 + 60 }; soul = { ...a, a: 0, s: 1 }; SND.play('magic_shimmer', .7, 0, .7); await w(tween(900, (k) => { soul.a = k; soul.y = a.y - 60 * k; })); const s0 = { ...soul };
  if (firstWin || last) { firstWin = false; fly({ x: mix(eye[0], WW / 2, .2), y: eye[1], z: ZH() * (to[3] || .62), h: 0 }, 2300, (k) => k * k * (3 - 2 * k)); await w(tween(2350, (k) => { soul.x = mix(s0.x, eye[0], k); soul.y = mix(s0.y, eye[1], k); soul.h = mix(s0.h, deep, Math.pow(k, .8)); soul.s = 1 + k * 1.6; }, (k) => k * k)); soul = null; powerT = last ? 1.5 : powerOf(won); power = powerT + .9; SND.play('thunder_rumble_2', 1); SND.play('thunder_rumble', .8); SND.heart(.9); tween(900, (k) => { shake = .55 * (1 - k); }); say(last ? W.lastLine : W.firstLine, 3400); await w(pause(last ? 3200 : 1700)); }
  else { await w(tween(900, (k) => { soul.h = mix(s0.h, h0 - 900, k); soul.a = 1 - k * .6; soul.x = mix(s0.x, eye[0], k * .3); }, (k) => k * k)); soul = null; powerT = powerOf(won); power = powerT + .5; SND.play('thunder_rumble', .5); }
}
async function bear(w, n) {
  const B = W.birth, c = centre('w' + n), q = GEO['w' + n]; await w(fly({ x: c[0], y: c[1], z: ZH() * 1.05, h: q[5] || planeAt(c[0], c[1]) }, 1100)); opening = { i: n, k: 0 }; say(W.bridge[n], 2200); const hb = planeAt(c[0], c[1]);
  for (let k = 0; k < 7; k++) setTimeout(() => { if (opening) SND.play(B.snd[(k + n) % B.snd.length], .5, k % 2 ? .4 : -.4, .9 + k * .04); }, 120 + k * B.ms / 9);
  await w(tween(B.ms, (k) => { if (!opening) return; opening.k = k; if (B.each) B.each(k, n, q); else if (Math.random() < .5) ember(q[0] + rnd(q[2]), q[1] + rnd(q[3]), hb, B.dust || [.6, .6, .65], { vy: rnd(-30, 10), l: .9 }); }, (k) => k)); openW = n; opening = null; SND.play(B.end || 'dungeon_gate_close', .8); tween(300, (k) => { shake = .35 * (1 - k); });
}
async function travel(w, i, n) {
  const P = trail(i, n), L = lengthOf(P); hero.walk = W.travel === 'walk' ? 1 : 2; const c0 = { ...cam }; flight = null; let st = 0; if (W.depart) await W.depart(w, i, n);
  await w(tween(L * W.pace, (k) => {
    const p = pointOn(P, L * k); hero.x = p[0]; hero.y = p[1]; if (Math.abs(p[2]) > 2) hero.dir = p[2] > 0 ? 1 : -1; const e = ss(0, .3, k); cam.x = mix(c0.x, p[0], e); cam.y = mix(c0.y, p[1] - 30, e); cam.h += (planeAt(cam.x, cam.y) - cam.h) * .12; limit(); if (W.riding) W.riding(k, p, L);
    if (hero.walk === 1 && T - st > .34) { st = T; SND.play('footstep_stone' + ['', '_2', '_3'][Math.floor(rnd(3))], .5, 0, rnd(.9, 1.1)); } if (k > .62 && woken < n) { woken = n; SND.play('torch_ignite', .8); SND.play('creature_growl', .6, 0, .8); }
  }, (k) => k < .15 ? k * k / .255 : k > .85 ? 1 - (1 - k) * (1 - k) / .255 : (k - .075) / .85)); hero.walk = 0; hero.lean = 0; woken = n; if (W.arrive) await W.arrive(w, n); await w(fly(home(n), 700));
}
// app: the victory card is closed
function deeper() {
  if (busy || view !== 'room') return; busy = true; const i = RM.i, last = i === 10; ui('film'); SND.play('ui_tap_heavy', .9);
  scene(async (w) => {
    await w(tween(420, (k) => { blackout = k; })); view = 'map'; RM.ash = 0; RM.gone = false; won = Math.max(won, i); woken = Math.max(woken, i); standHero(i); focus = 0; sel = 0; const h = home(i); Object.assign(cam, { ...h, z: h.z * 1.2 }); limit(); tween(600, (k) => { blackout = 1 - k; }); fly(h, 1200); if (W.bed) SND.place(W.bed, .5);
    await w((W.tribute || tribute)(w, i, last)); if (last) { if (W.finale) await w(W.finale(w)); else { await w(fly(whole(), 3200)); await w(pause(1500)); } return; }
    const n = i + 1; need('b' + n); need('w' + n); need('c' + n); await w((W.bear || bear)(w, n)); await w((W.travelBy || travel)(w, i, n));
  }).then((ok) => { if (!ok || !W) return; opening = null; soul = null; openW = Math.max(openW, Math.min(10, won + 1)); woken = cur(); hero.walk = 0; hero.h = undefined; hero.a = 1; blackout = 0; shake = 0; powerT = won === 10 ? 1.5 : powerOf(won); settle(); if (last) tell('cleared'); });
}
// app: the server knows a different number of slain ones (another phone), or the shortcut of a debug build
function jump(n) { if (busy || !ready) return; const k = clamp(n, 0, 10); if (k === won && view === 'map') return; won = k; openW = woken = cur(); powerT = won === 10 ? 1.5 : powerOf(won); for (let i = 0; i < 11; i++) wk[i] = i <= cur() ? 1 : 0; ['b', 'r', 'c', 'w'].forEach((e) => need(e + cur())); if (W.jumped) W.jumped(cur()); view = 'map'; settle(); if (won < 10) fly(home(cur()), 900); }

// ---------- touch. app: kind 0 down, 1 move, 2 up, 3 taken away; t in ms
const pts = new Map(); let moved = 0, pinch = 0, lastMove = 0;
function touch(kind, id, x, y, t) {
  const n = { x, y, t };
  if (kind === 0) { pts.set(id, n); if (pts.size === 1) { moved = 0; vel.x = vel.y = 0; ptr.on = true; ptr.x = x; ptr.y = y; } pinch = 0; return; }
  const o = pts.get(id); if (!o) return;
  if (kind > 1) { pts.delete(id); pinch = 0; if (!pts.size) ptr.on = false; if (t - lastMove > 70) vel.x = vel.y = 0; if (kind === 2 && moved < 8) tap(n); return; }
  pts.set(id, n); ptr.x = x; ptr.y = y; moved += Math.abs(x - o.x) + Math.abs(y - o.y); if (view !== 'map' || busy) return;
  if (pts.size === 1) { if (moved < 7) return; flight = null; const dx = x - o.x, dy = y - o.y, dt = Math.max(8, t - o.t); if (W.drag) W.drag(dx, dy); else { cam.x -= dx / cam.z; cam.y -= dy / cam.z; } vel.x = vel.x * .6 - dx / cam.z / dt * 400; vel.y = vel.y * .6 - dy / cam.z / dt * 400; lastMove = t; limit(); if (moved > 60) closeCard(); }
  else { moved = 99; flight = null; const [a, b] = [...pts.values()], d = Math.hypot(a.x - b.x, a.y - b.y); if (pinch) zoom((a.x + b.x) / 2, (a.y + b.y) / 2, d / pinch); pinch = d; }
}
function zoom(x, y, k) { const a = unproj(x, y); cam.z = clamp(cam.z * k, ZMIN(), ZH() * 2.1); const b = unproj(x, y); cam.x += a[0] - b[0]; cam.y += a[1] - b[1]; limit(); }
function tap(p) {
  if (busy) { if (screen === 'film') hurry = true; return; } if (view !== 'map') return; const i = placeAt(p.x, p.y);
  if (cam.z < ZH() * .5) { if (i >= 0) { if (i === cur() || i === 0) fly(home(i), 1100); else choose(i); } } else choose(i);
}

// app: a scene is long: straight to its end
function skip() { if (busy && screen === 'film') hurry = true; }

// ---------- app: one frame; the answer is how many numbers were written
function frame(dt) {
  if (!W || !ready || view === 'none') { beginFrame(); post({ black: 1 }); return endFrame(); }
  T += dt; runTimers(dt); runTweens(dt); SND.tick(dt); if ((streamT += dt) > .26) { streamT = 0; streamer(); }
  if (view === 'map') { if (!pts.size && !flight && (vel.x || vel.y)) { if (W.drag) W.drag(-vel.x * dt * cam.z, -vel.y * dt * cam.z); else { cam.x += vel.x * dt; cam.y += vel.y * dt; } const k = Math.pow(.02, dt); vel.x *= k; vel.y *= k; if (Math.hypot(vel.x, vel.y) < 4) vel.x = vel.y = 0; limit(); } sink(dt); if (!still) { tilt[0] = Math.sin(T * .43) * .055; tilt[1] = Math.cos(T * .31) * .04; } }
  beginFrame(); stepLife(dt); if (W.tick) W.tick(dt); if (view === 'room') drawRoom(dt); else drawMap(dt); return endFrame();
}
// app: does anything move fast enough to need sixty frames a second?
const lively = () => busy || flight || tw.length || pts.size || vel.x || vel.y || view === 'room' && (RM.t < 3 || RM.burn > 0) ? 1 : 0;
function resize(w, h) { VW = w; VH = h; if (W && W.back && view === 'map') limit(); }
