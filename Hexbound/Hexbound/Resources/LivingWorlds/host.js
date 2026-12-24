// The phone's side of the living dungeons. The worlds were written for a page with WebGL; here a frame
// is written down as numbers, and LivingRenderer.swift reads them and draws with Metal. The layout of every
// block below is the layout of the structs in LivingWorld.metal: change both or neither.
//
// NATIVE is what Swift gives (LivingScript.swift): load, drop, tidy, play, loop, thud, tell.
'use strict';
const F = 900; // focal length, pt
let VW = 402,
  VH = 874,
  T = 0;

// ---------- one frame
const CMD = new Float32Array(49152),
  SPR = new Float32Array(8192 * 16),
  HEAD = 8;
let cn = HEAD,
  qn = 0,
  qs = 0,
  qt = 0,
  qa = 0;
const OP = { sprites: 1, relief: 2, boss: 3, post: 4 };
const room = (n) => cn + n < CMD.length;
function beginFrame() {
  cn = HEAD;
  qn = qs = 0;
  qt = 0;
  qa = 0;
  CMD[1] = CMD[2] = CMD[3] = 0;
}
// [0] length of the commands, [1-3] colour behind everything, [4] number of sprites
function endFrame() {
  flush();
  CMD[0] = cn;
  CMD[4] = qn;
  return cn;
}
function clear(r, g, b) {
  CMD[1] = r;
  CMD[2] = g;
  CMD[3] = b;
}

// ---------- pictures are numbers here: the textures themselves live in LivingArt.swift
const white = 1,
  noiseTex = 2,
  glowTex = 3;

const v4 = (a, b, c, d) => {
  CMD[cn] = a;
  CMD[cn + 1] = b;
  CMD[cn + 2] = c;
  CMD[cn + 3] = d;
  cn += 4;
};
const v3 = (a, w) => {
  CMD[cn] = a[0];
  CMD[cn + 1] = a[1];
  CMD[cn + 2] = a[2];
  CMD[cn + 3] = w;
  cn += 4;
};
const NONE = [0, 0, 0],
  OFF = [0, 0, 0, 0],
  REST = [0, 0, 1, 0],
  NIGHT = [0.05, 0.06, 0.09],
  LEVEL = [0, 0];
const or = (v, d) => (v === undefined || v === null ? d : v);

// ---- relief painting. ob: {C, D, M, box, R, h0, mx, my}; o: camera and light for this frame
const FLOW0 = { d: [0, 1], v: 1, a: 0, fx: 0.1, fy: 0.05, gl: 0, c: [1, 1, 1] };
const RELIEF_FLOATS = 67 * 4;
function relief(ob, o) {
  const P = o.pieces,
    seeds = P ? P.seeds : null;
  if (!room(RELIEF_FLOATS + 8 + 8 * (seeds ? seeds.length : 1))) return;
  const L = o.lights || [],
    nl = Math.min(10, L.length),
    G = o.rig,
    ng = G ? Math.min(8, G.length) : 0,
    q = o.torch,
    f = ob.flow || FLOW0,
    t = o.tilt || LEVEL,
    ring = o.ring || LEVEL,
    soft = o.soft || LEVEL,
    v = o.reveal;
  CMD[cn] = OP.relief;
  CMD[cn + 1] = ob.C;
  CMD[cn + 2] = ob.D;
  CMD[cn + 3] = ob.M;
  CMD[cn + 4] = ob.mx || 72;
  CMD[cn + 5] = ob.my || 72;
  const count = cn + 6;
  CMD[count] = 1;
  CMD[cn + 7] = P ? 1 : 0;
  cn += 8;
  const from = cn;
  v4(ob.box[0], ob.box[1], ob.box[2], ob.box[3]); // box
  const r = o.rest || REST;
  v4(r[0], r[1], r[2], r[3]); // rest
  v4(o.cam[0], o.cam[1], o.cam[2], ob.R * (o.rk || 1)); // cam, R
  v4(VW, VH, t[0], t[1]); // view, tilt
  v4(ob.h0 || 0, T, or(o.sway, 3), or(o.wake, 1)); // h0, t, sway, wake
  v4(or(o.emit, 1), o.boil || 1, o.mist || 0, o.haze || 0); // emit, boil, mist, haze
  v4(or(o.fade, 1), o.order || 0, f.e || 0, 0); // fade, order, flowE
  v3(o.amb, nl);
  q ? v4(q.x, q.y, q.h, q.r) : v4(0, 0, 0, 0);
  v3(q ? q.c : NONE, or(o.sh, 10)); // amb NL, T, Tc SH
  v4(f.d[0], f.d[1], f.v, f.a);
  v4(f.fx, f.fy, f.gl, ng);
  v3(f.c, seeds ? seeds.length : 0); // flow, flowS NG, flowC NS
  v3(o.fogC || NIGHT, 0);
  v3(o.under || NONE, 0);
  v4(ring[0], ring[1], soft[0], soft[1]); // fogC, under, ring soft
  if (v) {
    const dx = v.b[0] - v.a[0],
      dy = v.b[1] - v.a[1],
      l = dx * dx + dy * dy;
    v4(v.a[0], v.a[1], dx / l, dy / l);
    v4(v.k, v.edge || 0.08, v.noise || 0.12, 1);
    v3(v.c, 0);
  } else {
    v4(0, 0, 0, 0);
    v4(0, 0, 0, 0);
    v4(0, 0, 0, 0);
  }
  const b = o.touch || OFF,
    h = o.hole || OFF;
  v4(b[0], b[1], b[2], b[3] || 0);
  v4(h[0], h[1], h[2], h[3]);
  if (o.lid) {
    const [x, y] = o.lid;
    v4(x[0], x[1], x[2], x[3]);
    v4(y[0], y[1], y[2], y[3]);
  } else {
    v4(0, 0, 0, 0);
    v4(0, 0, 0, 0);
  }
  for (let i = 0; i < nl; i++) {
    const l = L[i],
      k = cn + i * 4,
      c = k + 40;
    CMD[k] = l.x;
    CMD[k + 1] = l.y;
    CMD[k + 2] = l.h;
    CMD[k + 3] = l.r;
    CMD[c] = l.c[0] * l.i;
    CMD[c + 1] = l.c[1] * l.i;
    CMD[c + 2] = l.c[2] * l.i;
  }
  cn += 80;
  for (let i = 0; i < ng; i++) {
    const e = G[i],
      k = cn + i * 4,
      a = k + 32;
    CMD[k] = e[0];
    CMD[k + 1] = e[1];
    CMD[k + 2] = e[2];
    CMD[a] = e[3];
    CMD[a + 1] = e[4];
    CMD[a + 2] = e[5] || 0;
    CMD[a + 3] = e[6] || 0;
  }
  cn += 64;
  if (seeds)
    for (let i = 0; i < seeds.length && i < 16; i++) {
      CMD[cn + i * 2] = seeds[i][0];
      CMD[cn + i * 2 + 1] = seeds[i][1];
    }
  cn += 32;
  if (cn - from !== RELIEF_FLOATS) throw new Error('relief block ' + (cn - from));
  CMD[count] = pieces(P, or(o.fade, 1));
}
// the parts of a thing that is not whole yet: where each one is, how far it is turned
function pieces(P, a) {
  if (!P) {
    v4(0, 0, 0, 0);
    v4(0, 0, -1, a);
    return 1;
  }
  let n = 0;
  P.seeds.forEach((s, i) => {
    const e = P.at(i, s);
    if (!e || e.a <= 0) return;
    v4(e.x, e.y, e.r, e.s || 0);
    v4(s[0], s[1], i, e.a);
    n++;
  });
  return n;
}

// ---- flat sprites, in pt on the screen
function flush() {
  if (qn === qs) return;
  if (room(8)) {
    CMD[cn] = OP.sprites;
    CMD[cn + 1] = qt;
    CMD[cn + 2] = qa;
    CMD[cn + 3] = qs;
    CMD[cn + 4] = qn - qs;
    cn += 8;
  }
  qs = qn;
}
function quad(t, add, cx, cy, w, h, r, u0, v0, u1, v1, cr, cg, cb, ca) {
  if (ca <= 0.003 || !t) return;
  if (t !== qt || add !== qa) {
    flush();
    qt = t;
    qa = add;
  }
  if (qn >= 8192) return;
  const k = qn * 16;
  SPR[k] = cx;
  SPR[k + 1] = cy;
  SPR[k + 2] = w;
  SPR[k + 3] = h;
  SPR[k + 4] = u0;
  SPR[k + 5] = v0;
  SPR[k + 6] = u1;
  SPR[k + 7] = v1;
  SPR[k + 8] = cr;
  SPR[k + 9] = cg;
  SPR[k + 10] = cb;
  SPR[k + 11] = ca;
  SPR[k + 12] = r;
  SPR[k + 13] = cr;
  SPR[k + 14] = cg;
  SPR[k + 15] = cb;
  qn++;
}
// the last quad gets a second colour at its far end, so that light runs smoothly along a chain of quads
function tint2(c) {
  if (qn <= qs) return;
  const k = (qn - 1) * 16;
  SPR[k + 13] = c[0];
  SPR[k + 14] = c[1];
  SPR[k + 15] = c[2];
}
function glow(x, y, r, c, a) {
  quad(glowTex, 1, x, y, r * 2, r * 2, 0, 0, 0, 1 / 3, 1, c[0], c[1], c[2], a);
}
function dot(x, y, r, c, a, add = 1) {
  quad(glowTex, add, x, y, r * 2, r * 2, 0, 1 / 3, 0, 2 / 3, 1, c[0], c[1], c[2], a);
}
function ringQ(x, y, rx, ry, c, a) {
  quad(glowTex, 1, x, y, rx * 2, ry * 2, 0, 2 / 3, 0, 1, 1, c[0], c[1], c[2], a);
}
function line(x0, y0, x1, y1, w, c, a, add = 1) {
  const dx = x1 - x0,
    dy = y1 - y0,
    l = Math.hypot(dx, dy);
  quad(glowTex, add, (x0 + x1) / 2, (y0 + y1) / 2, l, w, Math.atan2(dy, dx), 0.49, 0.02, 0.51, 0.98, c[0], c[1], c[2], a);
}
function flare(x, y, w, h, c, a, r = 0) {
  quad(glowTex, 1, x, y, w, h, r, 0, 0, 1 / 3, 1, c[0], c[1], c[2], a);
}
const WHITE = [1, 1, 1];
function spr(sheet, name, x, y, h, o = {}) {
  // x, y = middle of the foot, h = height in pt
  const s = sheet.map[name];
  if (!s || !sheet.t) return;
  const k = h / s[3],
    w = s[2] * k,
    W = sheet.w,
    H = sheet.h,
    fl = o.flip ? 1 : 0,
    c = o.c || WHITE,
    u0 = (s[0] + 0.5) / W,
    u1 = (s[0] + s[2] - 0.5) / W;
  const cy = o.mid ? y : y - (h * (o.sy || 1)) / 2;
  quad(
    sheet.t,
    o.add ? 1 : 0,
    x,
    cy,
    w * (o.sx || 1),
    h * (o.sy || 1),
    o.r || 0,
    fl ? u1 : u0,
    (s[1] + 0.5) / H,
    fl ? u0 : u1,
    (s[1] + (o.cut ? s[3] * o.cut : s[3]) - 0.5) / H,
    c[0],
    c[1],
    c[2],
    o.a === undefined ? 1 : o.a
  );
}

// ---- boss. x, y = middle of the feet on the screen
const BOSS_FLOATS = 41 * 4,
  ASHES = [2.4, 0.95, 0.22],
  EDGE = [0.008, -0.012],
  ALL = [0, 0, 1, 1];
function boss(b, x, y, size, o) {
  if (!b.C) return;
  flush();
  const P = o.pieces,
    seeds = P ? P.seeds : null;
  if (!room(BOSS_FLOATS + 8 + 8 * (seeds ? seeds.length : 1))) return;
  const s = size,
    r = b.rig(T * (o.sp || 1), o),
    nb = Math.min(10, r.length),
    alpha = or(o.a, 1);
  CMD[cn] = OP.boss;
  CMD[cn + 1] = b.C;
  CMD[cn + 2] = b.M;
  CMD[cn + 3] = o.occ ? o.occ.D : white;
  const count = cn + 4;
  CMD[count] = 1;
  cn += 8;
  const from = cn;
  v4(x - s / 2, y - s * 0.98, s, s);
  v4(VW, VH, T, o.sil || 0); // box; view, t, sil
  v4(alpha, o.burn || 0, o.hit || 0, o.occ ? o.occ.d : 1);
  v4(o.ghost || 0, b.flame ? 1 : 0, o.gy || 0, seeds ? seeds.length : 0);
  v3(o.light || WHITE, nb);
  v3(o.rim || NONE, 0);
  v3(o.eye || NONE, 0);
  v3(b.fire || WHITE, 0);
  v3(o.burnC || ASHES, 0);
  v3(o.gc || NONE, 0);
  v3(o.silC || NONE, 0);
  const m = o.occ ? o.occ.m : ALL,
    e = o.rimD || EDGE;
  v4(m[0], m[1], m[2], m[3]);
  v4(e[0], e[1], 0, 0);
  for (let i = 0; i < nb; i++) {
    const j = r[i],
      k = cn + i * 4,
      a = k + 40;
    CMD[k] = j[0];
    CMD[k + 1] = j[1];
    CMD[k + 2] = j[2];
    CMD[a] = j[3];
    CMD[a + 1] = j[4];
    CMD[a + 2] = j[5] || 0;
  }
  cn += 80;
  if (seeds)
    for (let i = 0; i < seeds.length && i < 16; i++) {
      CMD[cn + i * 2] = seeds[i][0];
      CMD[cn + i * 2 + 1] = seeds[i][1];
    }
  cn += 32;
  if (cn - from !== BOSS_FLOATS) throw new Error('boss block ' + (cn - from));
  CMD[count] = pieces(P, alpha);
}

// ---- last pass: the whole picture through one glass
const POST_FLOATS = 11 * 4;
function post(o) {
  flush();
  if (!room(POST_FLOATS + 8)) return;
  CMD[cn] = OP.post;
  cn += 8;
  const w = o.waves || [];
  for (let i = 0; i < 3; i++) {
    const e = w[i] || OFF;
    v4(e[0], e[1], e[2], e[3]);
  }
  const f = o.flash || OFF,
    r = o.ray || OFF,
    s = o.slash || OFF;
  v4(f[0], f[1], f[2], f[3]);
  v4(r[0], r[1], r[2], r[3]);
  v3(o.rayC || NONE, T);
  v3(o.lift || NONE, o.black || 0);
  v3(o.gain || WHITE, or(o.vig, 0.75));
  v4(or(o.sat, 1), o.red || 0, or(o.lid, 1), o.frost || 0);
  v4(o.heat || 0, o.rot || 0, VW, VH);
  v4(s[0], s[1], s[2], s[3]);
}

// ---------- asking the phone for something that takes time
const asks = new Map();
let askN = 0;
const ask = (kind, name, arg) =>
  new Promise((ok, no) => {
    asks.set(++askN, [ok, no]);
    NATIVE.load(askN, kind, name, arg || []);
  });
function answer(id, value, error) {
  const a = asks.get(id);
  if (!a) return;
  asks.delete(id);
  if (error) a[1](new Error(error));
  else a[0](value);
}

// timers run on the clock of the frames: a sleeping screen sleeps with everything in it
const timers = [];
let timerN = 0;
function setTimeout(f, ms = 0) {
  timers.push({ id: ++timerN, t: ms / 1000, f });
  return timerN;
}
function clearTimeout(id) {
  const i = timers.findIndex((e) => e.id === id);
  if (i >= 0) timers.splice(i, 1);
}
function runTimers(dt) {
  for (const e of [...timers]) {
    e.t -= dt;
    if (e.t > 0) continue;
    const i = timers.indexOf(e);
    if (i < 0) continue;
    timers.splice(i, 1);
    e.f();
  }
}
const console = {
  log: (...a) => NATIVE.tell('log', a.map(String).join(' ')),
  warn: (...a) => NATIVE.tell('log', a.map(String).join(' ')),
  error: (...a) => NATIVE.tell('error', a.map((e) => (e && e.stack ? `${e.message}\n${e.stack}` : String(e))).join(' '))
};

// ---------- sound: what plays and how loud is decided here, LivingSound.swift plays it
const SND = {
  long: [],
  place_: '',
  level: 1,
  beat: 0,
  beatT: 0,
  dark: 0,
  open(a) {
    this.long = ['theme', 'tension', ...a];
    this.level = 1;
    this.dark = 0;
    NATIVE.loop('theme', 0.8, 1.6);
    if (W.bed) NATIVE.loop(W.bed, W.bedVol || 0.45, 1);
  },
  warm(l) {
    NATIVE.warm(l);
  },
  play(n, vol = 1, pan = 0, rate = 1, delay = 0) {
    NATIVE.play(n, vol, pan, rate, delay);
  },
  mood(k, s = 1.2) {
    this.dark = k;
    NATIVE.loop('theme', 0.8 * (1 - k) * this.level, s);
    NATIVE.loop('tension', 0.95 * k, s);
  },
  // a held breath: the music goes away, k 0 = silence, 1 = back
  breath(k, s = 0.1) {
    this.level = k;
    NATIVE.loop('theme', 0.8 * k * (1 - this.dark), s);
  },
  place(n, vol = 1, s = 0.9) {
    if (n !== this.place_) {
      if (this.place_ && this.place_ !== W.bed) NATIVE.loop(this.place_, 0, s);
      this.place_ = n;
    }
    if (n) NATIVE.loop(n, vol, s);
  },
  hush(n, s = 0.05) {
    NATIVE.loop(n, 0, s);
  },
  // the heartbeat of the thing below, made on the spot
  heart(k) {
    this.beat = k;
  },
  thud(k, low = 58) {
    if (k > 0.01) NATIVE.thud(k, low);
  },
  tick(dt) {
    if (this.beat <= 0.02 || W.ownBeat) return;
    this.beatT -= dt;
    if (this.beatT > 0) return;
    this.beatT = 1.9 - Math.min(1.4, this.beat) * 0.9;
    this.thud(this.beat);
  }
};
