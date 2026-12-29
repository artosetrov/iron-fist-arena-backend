// Living dungeons: one engine for all ten. A dungeon is worlds/<id>.js (its story, hosts and tricks), worlds/<id>.json (numbers made by
// the art scripts) and its art pack in Assets.xcassets/LivingWorlds.
'use strict';
const clamp = (x, a, b) => Math.max(a, Math.min(b, x)),
  mix = (a, b, k) => a + (b - a) * k,
  ss = (a, b, x) => {
    x = clamp((x - a) / (b - a), 0, 1);
    return x * x * (3 - 2 * x);
  };
const mixc = (a, b, k) => [mix(a[0], b[0], k), mix(a[1], b[1], k), mix(a[2], b[2], k)],
  mul = (a, k) => [a[0] * k, a[1] * k, a[2] * k],
  sin = Math.sin,
  cos = Math.cos,
  abs = Math.abs;
let still = false; // Reduce Motion, set by start()
const rnd = (a = 1, b) => (b === undefined ? Math.random() * a : a + Math.random() * (b - a));
const hash = (n) => {
  const s = Math.sin(n * 127.1) * 43758.5453;
  return s - Math.floor(s);
};
const nz = (x) => {
  const i = Math.floor(x),
    f = x - i;
  return mix(hash(i), hash(i + 1), f * f * (3 - 2 * f));
};
const wrap = (x) => ((x % 1) + 1) % 1;
// a rig written as a table: x, y, reach of a joint in parts of the sprite; how far it goes across, up and round; speed, phase; 1 = lifts like a foot
const RIG = (L) => (t) =>
  L.map((e) => {
    const w = e[6] || 1,
      p = e[7] || 0,
      s = Math.sin(t * w + p);
    return [
      e[0],
      e[1],
      e[2],
      s * e[3],
      (e[8] ? -Math.abs(Math.sin(t * w * 0.8 + p + 0.8)) : Math.sin(t * w * 1.3 + p + 0.9)) * e[4],
      s * (e[5] || 0)
    ];
  });

// ---------- the dungeon that is open now
let W = null,
  WID = '',
  WW = 1,
  WH = 1,
  GEO = {},
  AUTO = {},
  PACK = {},
  BOSSES = [],
  PLACES = [],
  WAY = [],
  ROOMS = [],
  OMEN = [],
  ORDER = [],
  SUP = [];
const WORLDS = {};
const WORLD = (id, d) => {
  WORLDS[id] = d;
};
// what a dungeon looks like if it does not say otherwise
const DEF = {
  clear: [0.02, 0.025, 0.04],
  deepAmb: [0.66, 0.72, 0.92],
  deepNear: 0.66,
  fogC: [0.035, 0.055, 0.075],
  deepFog: [0.03, 0.05, 0.075],
  deepMist: 0.8,
  under: [0.07, 0.27, 0.21],
  haze: 0.85,
  mistC: [0.06, 0.1, 0.125],
  mists: 9,
  mistH: -520,
  supAmb: [0.72, 0.8, 1],
  lv: [0.56, 0.62, 0.54, 0.34, 0.25],
  zh: 1,
  look: {},
  sway: 2.8,
  pad: [90, 160, 90, 330],
  zoomIn: 1,
  touch: { c: [1.5, 0.98, 0.5], r: 330, h: 62, halo: [1, 0.62, 0.26], ember: [1, 0.62, 0.25], em: [0, 0, 0, 0] },
  lantern: [1.5, 0.98, 0.5],
  birth: { fx: 'stones', ms: 1900, snd: ['rock_crumble', 'chain_rattle', 'bone_crunch', 'debris_settle', 'rock_crumble_2'] },
  travel: 'walk',
  pace: 4.2,
  air: [{ n: 46, s: [0.5, 1.5], c: [0.75, 0.8, 0.85], a: 0.16, vx: 5, vy: -4, sway: 14, tw: 0.8 }],
  front: [],
  run: [],
  fly: [],
  moth: ['life', 'moth'],
  hello: 'Drag to look around. The torch follows your finger.',
  go: 'Go down',
  deeper: 'Go deeper',
  last: 'Look down',
  quiet: 'It is quiet now',
  done: 'All ten slain',
  beat: 1
};

// ---------- state
let won = 0,
  view = 'none',
  sel = 0,
  openW = 0,
  opening = null,
  seq = 0,
  blackout = 1,
  shake = 0,
  power = 0.3,
  powerT = 0.3,
  focus = 0,
  woken = 4,
  spin = 0;
// A dungeon walked again is free: every place is open, `fallen` are the slain ones and the hero stands `here`, at one who still lives
let free = false,
  fallen = new Set(),
  here = 1;
const isSlain = (i) => (free ? fallen.has(i) : i > 0 && i <= won);
// the first one alive behind this place, then from the start; the place itself when all are slain
const alive = (after = 0) => {
  for (let k = 0; k < 10; k++) {
    const i = ((after + k) % 10) + 1;
    if (!isSlain(i)) return i;
  }
  return Math.max(1, after);
};
const cur = () => (free ? here : Math.min(10, won + 1));
const cam = { x: 900, y: 2100, z: 0.21, h: 0 },
  vel = { x: 0, y: 0 },
  ptr = { on: false, x: 0, y: 0, k: 0 },
  hero = { x: 0, y: 0, walk: 0, dir: 1, place: 0, a: 1, ride: 0 };
const S = {},
  wk = new Array(11).fill(0),
  lv = new Array(11).fill(0.1); // pictures, awake places, light level
const life = { map: {}, w: 1, h: 1, t: null },
  own = { map: {}, w: 1, h: 1, t: null },
  fgs = { map: {}, w: 1, h: 1, t: null },
  loots = { map: {}, w: 1, h: 1, t: null }, // chest, sack and crystal of a slain one's room
  light = { map: {}, w: 1, h: 1, t: null }, // the torch, its flame and the small things hidden on the way
  heroS = { front: { map: {}, w: 0, h: 0, t: null }, back: { map: {}, w: 0, h: 0, t: null }, side: { map: {}, w: 0, h: 0, t: null } }; // the piece of his race and class from three sides: the size comes with the picture
const sheetOf = (n) => (n === 'life' ? life : own);

// ---------- loading. Swift reads, cuts and unpacks off the main thread; here is what to load and when to let it go
const breathe = (ms = 30) => new Promise((r) => setTimeout(r, ms));
const PIC = {}; // loose pictures a dungeon brings along: rings of a shaft, a clock hand, an ice sheet
function pic(n, x, y, w, h, o = {}) {
  const q = PIC[n];
  if (!q) return;
  const c = o.c || [1, 1, 1],
    u = o.uv || [0, 0, 1, 1];
  quad(q.t, o.add ? 1 : 0, x, y, w, h, o.r || 0, u[0], u[1], u[2], u[3], c[0], c[1], c[2], o.a === undefined ? 1 : o.a);
}
const depAt = (o, u, v) => o.dep[clamp(Math.floor(v * o.m), 0, o.m - 1) * o.n + clamp(Math.floor(u * o.n), 0, o.n - 1)] / 255;
const jobs = {};
// every place is loaded small first; the full painting comes only where the camera is.
// An answer: {C, D, M} the textures, dep the heights as a small grid n x m, w and h in pixels
const painting = (file, solid) => ask('painting', file, [solid ? 1 : 0]);
const slice = (p, k) => ask('slice', p, PACK[p][k]);
// what the painting of a host tells about him: how wide he really is (in his room he has to fit a narrow phone), how low he reaches, and where his feet are
function spread(a) {
  const n = 64;
  let l = n,
    r = -1,
    low = 0;
  const B = [];
  for (let i = 0; i < n; i++) {
    let h = 0,
      m = -1;
    for (let j = 0; j < n; j++)
      if (a[j * n + i] > 110) {
        h++;
        m = j;
      }
    B.push(m);
    if (h > 2) {
      l = Math.min(l, i);
      r = i;
      low = Math.max(low, m);
    }
  }
  const feet = [];
  for (let i = 0, s = -1; i <= n; i++) {
    const on = i < n && B[i] >= low - 10 && (s < 0 || Math.abs(B[i] - B[i - 1]) <= 2);
    if (on && s < 0) s = i;
    else if (!on && s >= 0) {
      if (i - s > 1) feet.push([(s + i) / 2 / n, (i - s) / n, (Math.max(...B.slice(s, i)) + 1) / n]);
      s = i < n && B[i] >= low - 10 ? i : -1;
    }
  }
  return r < 0 ? { ext: [0, 1], low: 0.98, feet: [] } : { ext: [l / n, (r + 1) / n], low: (low + 1) / n, feet };
}
// a wide soft shadow under all of him and a small dark one under every foot
const sole = (b, s) => (b.float || !b.low ? 0 : (0.985 - b.low) * s);
function underfoot(b, x, y, s, a, k) {
  shadowAt(x + ((b.ext[0] + b.ext[1]) / 2 - 0.5) * s * 0.6, y, s * 0.86, a);
  if (b.float || k <= 0.02) return;
  for (const q of b.feet) shadowAt(x + (q[0] - 0.5) * s, y - (b.low - q[2]) * s, Math.min(0.5, q[1] * 1.7 + 0.03) * s, 0.72 * k);
}
function need(k) {
  const t = k[0],
    n = +k.slice(1),
    id = WID;
  if ((t === 'w' || t === 's') && !GEO[k]) return Promise.resolve(null);
  if (jobs[k]) return jobs[k];
  return (jobs[k] = (async () => {
    if (t === 'g') {
      // what is left of a boss: shut on the left half, open on the right
      const o = await ask('picture', k);
      if (id !== WID) return null;
      return (S[k] = o);
    }
    if (t === 'b') {
      const c = await ask('boss', k, [n]);
      if (id !== WID) return null;
      const b = BOSSES[n - 1];
      Object.assign(b, spread(c.alpha));
      b.C = c.C;
      b.M = c.M;
      return b;
    }
    const o = t === 'c' ? await slice('small', k) : t === 'w' || t === 's' ? await slice('ways', k) : await painting(k, !(W[k] && W[k].alpha)),
      q = GEO[k];
    if (id !== WID) return null;
    if (t === 'a' || t === 'e')
      Object.assign(o, W[k]); // the thing below, an extra layer
    else if (t === 'r') Object.assign(o, { mx: 90, my: 160, R: 420, flow: ROOMS[n].flow });
    else if (t === 'c') Object.assign(o, { box: q.slice(0, 4), R: q[4], h0: q[5] || 0, mx: 64, my: 64, flow: PLACES[n].flow });
    else
      Object.assign(o, {
        box: q.slice(0, 4),
        R: q[4],
        h0: q[5] || 0,
        mx: Math.max(8, Math.round(q[2] / 9)),
        my: Math.max(8, Math.round(q[3] / 9)),
        flow: (W.wayFlow || {})[k] || null
      });
    S[k] = o;
    return o;
  })().catch((e) => {
    console.error(e);
    if (id === WID) delete jobs[k];
    return null;
  }));
}
let full = {},
  loading = 0;
const drop = (o) =>
  [o.C, o.D, o.M].forEach((t) => {
    if (t) NATIVE.drop(t);
  });
async function sharpen(n) {
  if (full[n] || !S['c' + n]) return;
  full[n] = 1;
  loading++;
  const id = WID;
  try {
    const o = await painting('c' + n),
      s = S['c' + n];
    if (id === WID && s) {
      s.hi = Object.assign(o, { box: s.box, R: s.R, h0: s.h0, mx: 84, my: 84, flow: s.flow });
      s.dep = o.dep;
      s.n = o.n;
      s.m = o.m;
    }
  } catch (e) {
    console.error(e);
    full[n] = 0;
  }
  loading--;
}
function soften(n) {
  const s = S['c' + n],
    o = s && s.hi;
  if (!o) return;
  s.hi = null;
  full[n] = 0;
  drop(o);
}
const centre = (k) => {
  const q = GEO[k];
  return [q[0] + q[2] / 2, q[1] + q[3] / 2];
};
// keeps six full paintings at most: the ones around the camera
function streamer() {
  if (!W || view !== 'map' || loading > 1) return;
  const d = ORDER.map((n) => {
    const q = centre('c' + n);
    return [n, Math.hypot(q[0] - cam.x, (q[1] - cam.y) * 0.7, baseOf(n) - cam.h) - (n === cur() ? 500 : 0)];
  }).sort((a, b) => a[1] - b[1]);
  if (cam.z > ZH() * 0.4) {
    const w = d.slice(0, 5).find((e) => e[1] < 1150 && !full[e[0]]);
    if (w) sharpen(w[0]);
  }
  d.slice(6).forEach((e) => {
    if (full[e[0]] === 1 && S['c' + e[0]] && S['c' + e[0]].hi) soften(e[0]);
  });
  const b = d.slice(0, 7).find((e) => e[0] && !jobs['b' + e[0]]);
  if (b && loading < 1) need('b' + b[0]);
}
function dropRooms(keep) {
  Object.keys(S)
    .filter((k) => (k[0] === 'r' || k[0] === 'g') && !keep.includes(k))
    .forEach((k) => {
      drop(S[k]);
      delete S[k];
      delete jobs[k];
    });
}

// ---------- time: tweens and scenes that can be skipped
const tw = [];
let hurry = false,
  busy = false,
  soul = null;
function tween(ms, f, ease = (k) => k * k * (3 - 2 * k)) {
  if (still) ms = Math.min(ms, 220);
  return new Promise((ok) => tw.push({ t: 0, ms, f, ease, ok }));
}
const pause = (ms) => tween(ms, () => {});
function runTweens(dt) {
  for (let i = tw.length - 1; i >= 0; i--) {
    const e = tw[i];
    if (!e) continue;
    e.t += dt * 1000 * (hurry ? 14 : 1);
    const k = clamp(e.t / e.ms, 0, 1);
    e.f(e.ease(k), k);
    if (k >= 1) {
      const j = tw.indexOf(e);
      if (j >= 0) tw.splice(j, 1);
      e.ok();
    }
  }
}
async function scene(f) {
  const id = ++seq;
  hurry = false;
  const live = () => {
    if (id !== seq) throw 'cut';
  };
  try {
    await f(async (p) => {
      await p;
      live();
    }, live);
    return true;
  } catch (e) {
    if (e !== 'cut') console.error(e);
    return e !== 'cut';
  } finally {
    if (id === seq) hurry = false;
  }
}

// ---------- map geometry. cam.h is the depth the camera looks at: some dungeons go down for real
const ZH = () => (VW / 560) * (W ? W.zh : 1);
function ZMIN() {
  if (W.zmin) return W.zmin();
  const b = W.back,
    m = 4 + abs(b[4]) * 0.055,
    fit = Math.min(VW / (WW + 40), VH / (WH - 20)),
    k = Math.max(VW / (b[2] - 2 * m), VH / (b[3] - 2 * m)) * 1.01,
    cover = F / Math.max(80, F / k + b[4]);
  return Math.min(Math.max(fit, cover), ZH() * 0.8);
}
const H = () => F / cam.z + cam.h;
let tilt = [0, 0];
function proj(x, y, h = 0) {
  const k = F / Math.max(40, H() - h),
    d = h - cam.h;
  return [(x - cam.x) * k + VW / 2 + tilt[0] * d * k, (y - cam.y) * k + VH / 2 + tilt[1] * d * k, k];
}
const unproj = (sx, sy) => [(sx - VW / 2) / cam.z + cam.x, (sy - VH / 2) / cam.z + cam.y];
const camera = () => [cam.x + tilt[0] * cam.h, cam.y + tilt[1] * cam.h, H()];
const inPlace = (i, f) => {
  const q = GEO['c' + i];
  return [q[0] + f[0] * q[2], q[1] + f[1] * q[3]];
};
const baseOf = (i) => GEO['c' + i][5] || 0;
function heightIn(i, u, v) {
  const o = S['c' + i];
  return baseOf(i) + (o ? (depAt(o, u, v) - 0.5) * o.R : 0);
}
function planeAt(x, y) {
  if (W.plane) return W.plane(x, y);
  let s = 0,
    w = 0;
  for (let i = 0; i < 11; i++) {
    const c = centre('c' + i),
      d = Math.hypot(c[0] - x, c[1] - y) / 300 + 0.15,
      k = 1 / (d * d * d * d);
    s += baseOf(i) * k;
    w += k;
  }
  return s / w;
}
function heightAt(x, y) {
  if (W.heightAt) return W.heightAt(x, y);
  for (let j = ORDER.length - 1; j >= 0; j--) {
    const i = ORDER[j],
      q = GEO['c' + i],
      u = (x - q[0]) / q[2],
      v = (y - q[1]) / q[3];
    if (u > 0.06 && u < 0.94 && v > 0.06 && v < 0.94) return heightIn(i, u, v);
  }
  return planeAt(x, y);
}
const footOf = (i) => inPlace(i, PLACES[i].foot);
function home(i) {
  if (W.homeOf) return W.homeOf(i);
  if (!i) {
    const p = inPlace(0, PLACES[0].view || [0.5, 0.5]);
    return { x: p[0], y: p[1], z: ZH() * 0.96, h: baseOf(0) };
  }
  const f = footOf(i),
    c = centre('c' + i),
    P = PLACES[i],
    big = GEO['c' + i][2] > 800;
  return { x: mix(f[0], c[0], 0.55), y: f[1] + (P.dy === undefined ? (big ? 40 : -34) : P.dy), z: ZH() * (P.z || (big ? 0.8 : 1)), h: baseOf(i) };
}
function whole() {
  if (W.wholeOf) return W.wholeOf();
  const v = W.wide || [WW / 2, WH / 2];
  return { x: v[0], y: v[1], z: ZMIN(), h: 0 };
}
function limit() {
  if (W.limit) {
    W.limit();
    return;
  }
  cam.z = clamp(cam.z, ZMIN(), ZH() * 2.1);
  const hx = VW / 2 / cam.z,
    hy = VH / 2 / cam.z,
    p = W.pad,
    px = Math.min(p[0], hx * 0.3),
    b = W.back,
    m = 4 + abs(b[4]) * 0.055,
    k = F / Math.max(80, H() - b[4]),
    bx = VW / 2 / k,
    by = VH / 2 / k; // m: the camera sways, and nothing black may show at the edge
  const fit = (v, a, c) => (a > c ? (a + c) / 2 : clamp(v, a, c));
  cam.x = fit(fit(cam.x, hx - px, WW - hx + px), b[0] + bx + m, b[0] + b[2] - bx - m);
  cam.y = fit(fit(cam.y, hy - p[1], WH - hy + p[3]), b[1] + by + m, b[1] + b[3] - by - m);
}
let flight = null;
function fly(to, ms = 1100, ease) {
  vel.x = vel.y = 0;
  const a = { ...cam },
    za = Math.log(a.z),
    zb = Math.log(to.z),
    hb = to.h === undefined ? planeAt(to.x, to.y) : to.h;
  const id = (flight = {});
  return tween(
    ms,
    (k) => {
      if (flight !== id || !W) return;
      const hop = to.hop ? Math.sin(k * Math.PI) * to.hop : 0;
      cam.z = Math.exp(mix(za, zb, k) - hop);
      cam.h = mix(a.h, hb, k);
      cam.x = mix(a.x, to.x, k);
      cam.y = mix(a.y, to.y, k);
      limit();
      if (k >= 1) flight = null;
    },
    ease
  );
}
function sink(dt) {
  if (flight || busy || W.plane) return;
  const far = ss(ZH() * 0.75, ZH() * 0.35, cam.z),
    t = planeAt(cam.x, cam.y) * (1 - far);
  cam.h += (t - cam.h) * Math.min(1, dt * 4);
}

const vis = (i, folk) => (W.vis ? W.vis(i, folk) : 1);

// ---------- lights of the whole world
const lamps = [];
function lampsOf() {
  Object.keys(AUTO).forEach((k) => {
    if (k[0] === 'r' || k[0] === 'a' || !GEO[k]) return;
    const q = GEO[k],
      n = +k.slice(1),
      R = q[4],
      b = q[5] || 0;
    AUTO[k].forEach((l, j) =>
      lamps.push({
        k,
        n: k[0] === 'c' ? n : -n,
        x: q[0] + l[0] * q[2],
        y: q[1] + l[1] * q[3],
        h: b + (l[2] - 0.5) * R + 16,
        r: clamp(84 + l[3] * q[2] * 5.2, 96, 235),
        c: [l[4], l[5], l[6]],
        p: 1.12 - clamp((l[3] * q[2] * 5.2 - 12) / 139, 0, 1) * 0.42,
        id: nz(j * 7.7 + n * 3.1),
        s: 7,
        i: 0
      })
    );
  });
  PLACES.forEach((p, n) => {
    const q = GEO['c' + n];
    (p.more || []).forEach((l, j) =>
      lamps.push({
        k: 'c' + n,
        n,
        x: q[0] + l[0] * q[2],
        y: q[1] + l[1] * q[3],
        h: (q[5] || 0) + (l[2] - 0.5) * q[4] + 40,
        r: l[3],
        c: l[4],
        p: l[5],
        id: 0.3 + j * 0.2,
        s: 1.1,
        soft: l[6],
        big: 1,
        i: 0
      })
    );
  });
}
function lampPower(l) {
  const a = l.n >= 0 ? wk[l.n] : -l.n <= openW ? 1 : 0;
  const on = ss(l.id, l.id + 0.1, a * 1.12);
  return on * l.p * (l.soft !== undefined ? 1 - l.soft * 0.5 + l.soft * 0.5 * Math.sin(T * 1.6 + l.id * 9) : 0.8 + 0.32 * nz(T * l.s + l.id * 50));
}
function lightsFor(b, h0 = 0) {
  const cx = b[0] + b[2] / 2,
    cy = b[1] + b[3] / 2,
    r = [];
  for (const l of lamps) {
    if (l.i <= 0.01 || Math.abs(l.h - h0) > 520) continue;
    const dx = Math.max(0, Math.abs(l.x - cx) - b[2] / 2),
      dy = Math.max(0, Math.abs(l.y - cy) - b[3] / 2);
    const d = Math.hypot(dx, dy);
    if (d < l.r) r.push([l, (1 - d / l.r) * l.r * l.i]);
  }
  return r
    .sort((a, c) => c[1] - a[1])
    .slice(0, 10)
    .map((e) => e[0]);
}
let torch = null;
function litAt(x, y, h, base, mine) {
  const c = [...base];
  for (const l of lamps) {
    if (l.i <= 0.01) continue;
    const d = Math.hypot(l.x - x, l.y - y, l.h - h);
    if (d < l.r) {
      const a = (1 - d / l.r) ** 2 * l.i * 0.8;
      c[0] += l.c[0] * a;
      c[1] += l.c[1] * a;
      c[2] += l.c[2] * a;
    }
  }
  const t = mine ? null : torch;
  if (t) {
    const d = Math.hypot(t.x - x, t.y - y, (t.h - h) * 0.6);
    if (d < t.r) {
      const a = (1 - d / t.r) ** 2 * 0.9;
      c[0] += t.c[0] * a;
      c[1] += t.c[1] * a;
      c[2] += t.c[2] * a;
    }
  }
  return c.map((v) => clamp(v, 0.02, 1.7));
}

// ---------- small life: runners on the floor, flyers in the air
const runners = [],
  flyers = [],
  sparks = [];
function seedLife() {
  W.run.forEach((d) => {
    for (let i = 0; i < d.k; i++)
      runners.push({ d, n: d.n, u: rnd(0.3, 0.7), v: rnd(0.52, 0.72), a: rnd(6), s: rnd(d.s[0], d.s[1]), w: rnd(3), id: rnd(9), f: rnd() < 0.5 });
  });
  W.fly.forEach((d) => {
    for (let i = 0; i < d.k; i++) {
      const sit = d.sit && d.sit[i % d.sit.length];
      flyers.push({ d, t: rnd(9), n: rnd(9), r: rnd(d.r[0], d.r[1]), s: rnd(0.6, 1.1), h: rnd(d.h[0], d.h[1]), sit, up: sit ? 0 : 1, wait: rnd(2) });
    }
  });
}
function stepLife(dt) {
  if (W && view !== 'room')
    for (const r of runners) {
      r.w -= dt;
      if (r.w < (-r.a % 2) - 1.2) {
        r.w = rnd(0.3, 2.6);
        r.a = rnd(6.28);
      }
      const q = GEO['c' + r.n],
        x = q[0] + r.u * q[2],
        y = q[1] + r.v * q[3];
      let run = r.w < 0,
        a = r.a,
        s = r.s;
      if (ptr.on && torch) {
        const d = Math.hypot(torch.x - x, torch.y - y);
        if (d < 130) {
          a = Math.atan2(y - torch.y, x - torch.x) + (r.d.love ? Math.PI : 0);
          s = r.d.love ? (d < 34 ? 0 : 90) : 150;
          run = s > 0;
          r.a = a;
        }
      }
      r.run = run;
      if (run) {
        r.u += (Math.cos(a) * s * dt) / q[2];
        r.v += (Math.sin(a) * s * dt * 0.7) / q[3];
      }
      if ((r.u - 0.5) ** 2 / 0.062 + (r.v - 0.6) ** 2 / 0.022 > 1) {
        r.a = Math.atan2(0.6 - r.v, 0.5 - r.u) + rnd(-0.6, 0.6);
        r.u += (0.5 - r.u) * dt * 1.4;
        r.v += (0.6 - r.v) * dt * 1.4;
      }
      if (Math.abs(Math.cos(a)) > 0.12) r.f = Math.cos(a) < 0;
    }
  for (const e of sparks) {
    e.t += dt;
    e.x += e.vx * dt;
    e.y += e.vy * dt;
    if (e.vh) e.h += e.vh * dt;
    e.vx += Math.sin(T * 3 + e.p) * 14 * dt;
    e.vy += (e.g || 0) * dt;
  }
  for (let i = sparks.length - 1; i >= 0; i--) if (sparks[i].t > sparks[i].l) sparks.splice(i, 1);
}
function ember(x, y, h, c, o = {}) {
  if (sparks.length > 460) return;
  sparks.push({
    x,
    y,
    h,
    c,
    t: 0,
    l: o.l || rnd(0.8, 2),
    vx: o.vx === undefined ? rnd(-9, 9) : o.vx,
    vy: o.vy === undefined ? rnd(-46, -18) : o.vy,
    s: o.s || rnd(0.8, 2),
    p: rnd(9),
    g: o.g,
    vh: o.vh,
    scr: o.scr,
    sp: o.sp,
    r: rnd(6),
    w: rnd(-5, 5),
    sh: o.sh || 'own'
  });
}
function drawRunners(lit) {
  for (const r of runners) {
    if (wk[r.n] < 0.4 || !vis(r.n, 1)) continue;
    const d = r.d,
      q = GEO['c' + r.n],
      x = q[0] + r.u * q[2],
      y = q[1] + r.v * q[3],
      h = heightIn(r.n, r.u, r.v),
      p = proj(x, y, h);
    if (p[0] < -30 || p[0] > VW + 30 || p[1] < -30 || p[1] > VH + 30) continue;
    const c = litAt(x, y, h, lit(r.n)),
      hop = d.hop && r.run ? Math.abs(Math.sin(T * 7 + r.id)) * d.hop : 0;
    shadowAt(p[0], p[1], d.z * 2 * p[2], 0.5);
    spr(sheetOf(d.sh), r.run ? d.run[Math.floor(T * (d.fps || 12) + r.id * 5) % d.run.length] : d.idle, p[0], p[1] + (2 - hop) * p[2], d.z * p[2], {
      flip: r.f,
      c: d.glow ? c.map((v, i) => v + d.glow[i]) : c
    });
    if (d.glow) glow(p[0], p[1] - d.z * 0.4 * p[2], d.z * 1.6 * p[2], d.glow, 0.3);
  }
}
function drawFlyers(dt, lit) {
  for (const b of flyers) {
    const d = b.d,
      c0 = d.n === undefined ? d.at : centre('c' + d.n);
    let x, y, h, f, fr;
    if (b.sit && b.up <= 0) {
      // sits until the light comes close
      const q = inPlace(d.n, b.sit);
      x = q[0];
      y = q[1];
      h = heightIn(d.n, b.sit[0], b.sit[1]) + 6;
      b.fx = x;
      b.fy = y;
      b.fh = h;
      f = b.n > 4.5;
      fr = d.idle;
      if ((ptr.on && torch && Math.hypot(torch.x - x, torch.y - y) < 130) || (b.wait -= dt) < -14 - b.n * 3) {
        b.up = 1;
        b.t = 0;
        b.wait = rnd(4, 9);
        if (d.snd && ptr.on) SND.play(d.snd, 0.5, clamp((proj(x, y, h)[0] / VW - 0.5) * 1.4, -1, 1));
      }
    } else {
      b.t += dt * b.s * (d.slow || 1);
      const a = b.t * 1.1 + b.n,
        R = b.r,
        k = b.sit ? ss(0, 1.6, b.t) * (b.wait < 0 ? Math.max(0, 1 + b.wait * 0.5) : 1) : 1;
      if (b.sit) {
        b.wait -= dt;
        if (b.wait < -2) {
          b.up = 0;
          b.wait = rnd(6);
          continue;
        }
      }
      x = mix(b.fx || c0[0], c0[0] + Math.cos(a) * R, k);
      y = mix(b.fy || c0[1], c0[1] + Math.sin(a * 1.5) * R * 0.6, k);
      h = mix(b.fh || 0, (d.n === undefined ? d.h0 || 0 : baseOf(d.n)) + b.h, k);
      const nx = Math.cos(a + 0.1) - Math.cos(a);
      f = b.sit && k < 0.5 ? Math.cos(b.n) < 0 : nx < 0;
      fr = d.frames[Math.floor(b.t * (d.fps || 16)) % d.frames.length];
    }
    if (d.n !== undefined && !vis(d.n, 1)) continue;
    const p = proj(x, y, h);
    if (p[0] < -40 || p[0] > VW + 40 || p[1] < -40 || p[1] > VH + 40) continue;
    spr(sheetOf(d.sh), fr, p[0], p[1], d.z * p[2], {
      mid: 1,
      flip: f,
      sx: d.flap ? 0.28 + 0.72 * Math.abs(Math.sin(T * d.flap + b.n)) : 1,
      a: d.a || 1,
      add: d.add,
      c: d.c || (d.n === undefined ? [0.5, 0.52, 0.6] : lit(d.n).map((v) => v * 1.3 + 0.08))
    });
    if (d.glow) glow(p[0], p[1], d.z * 1.5 * p[2], d.glow, 0.4);
  }
}

// ---------- the way of the hero in world units
function wayPts(i, part) {
  const w = WAY[i];
  return (part === 's' ? [w.s] : w[part]).map((f) => inPlace(i, f));
}
function trail(a, b) {
  let P = [wayPts(a, 's')[0]];
  for (let i = a; i < b; i++) P = P.concat(wayPts(i, 'out'), (W.via && W.via[i + 1]) || [], wayPts(i + 1, 'in'), wayPts(i + 1, 's'));
  return P;
}
function lengthOf(P) {
  let s = 0;
  for (let i = 1; i < P.length; i++) s += Math.hypot(P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1]);
  return s;
}
function pointOn(P, d) {
  for (let i = 1; i < P.length; i++) {
    const l = Math.hypot(P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1]);
    if (d <= l || i === P.length - 1) {
      const k = clamp(d / (l || 1), 0, 1);
      return [mix(P[i - 1][0], P[i][0], k), mix(P[i - 1][1], P[i][1], k), P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1]];
    }
    d -= l;
  }
  return [...P[P.length - 1], 0, 0];
}
function standHero(i) {
  const p = wayPts(i, 's')[0];
  hero.x = p[0];
  hero.y = p[1];
  hero.place = i;
  hero.dir = i ? (footOf(i)[0] > p[0] ? 1 : -1) : 1;
  hero.a = 1;
  hero.ride = 0;
  hero.lean = 0;
  hero.h = undefined;
}
const along = (P, k) => {
  const f = clamp(k, 0, 0.9999) * (P.length - 1),
    i = Math.floor(f),
    a = P[i],
    b = P[i + 1];
  return [mix(a[0], b[0], f - i), mix(a[1], b[1], f - i), Math.atan2(b[1] - a[1], b[0] - a[0])];
};

// ---------- small drawing helpers
function shadowAt(x, y, w, a) {
  quad(glowTex, 0, x, y, w, w * 0.34, 0, 0, 0, 1 / 3, 1, 0, 0, 0, a);
}
function sparksDraw(scr) {
  for (const e of sparks) {
    if (!!e.scr !== scr) continue;
    const k = e.t / e.l,
      a = Math.min(1, k * 6) * (1 - k);
    let x = e.x,
      y = e.y,
      z = 1;
    if (!scr) {
      if (e.vh && e.h > H() - 90) continue;
      const p = proj(e.x, e.y, e.h);
      x = p[0];
      y = p[1];
      z = p[2];
      if (x < -20 || x > VW + 20 || y < -20 || y > VH + 20) continue;
    }
    if (e.sp) {
      spr(sheetOf(e.sh), e.sp, x, y, e.s * z, { mid: 1, r: e.r + e.t * e.w, c: e.c, a: Math.min(1, a * 1.6) });
      continue;
    }
    if (scr) {
      dot(x, y, e.s * (1.2 - k * 0.5), e.c, a);
      if (e.s > 1.6) glow(x, y, e.s * 6, e.c, a * 0.3);
    } else {
      dot(x, y, Math.max(0.7, e.s * z), e.c, a);
      glow(x, y, e.s * 5 * z, e.c, a * 0.35);
    }
  }
}
// what drifts in the air: layers of dots, streaks or sprites that wrap around the screen
function weather(L, cx, cy, k) {
  L.forEach((l, q) => {
    for (let i = 0; i < l.n; i++) {
      const z = 0.55 + hash(i * 3.3 + q) * 0.9,
        sz = mix(l.s[0], l.s[1], hash(i * 1.7 + q)) * z,
        x =
          wrap(hash(i * 7.1 + q * 13) + (T * l.vx * z - cx * z * 0.55) / (VW + 80)) * (VW + 80) -
          40 +
          Math.sin(T * (l.w || 0.6) * z + i * 2.4) * (l.sway || 0),
        y = wrap(hash(i * 5.3 + q * 29) + (T * l.vy * z - cy * z * 0.55) / (VH + 80)) * (VH + 80) - 40,
        a = l.a * k * (l.tw ? 0.45 + 0.9 * nz(T * l.tw + i * 3.1) : 1);
      if (l.sp)
        spr(sheetOf(l.sh || 'own'), Array.isArray(l.sp) ? l.sp[i % l.sp.length] : l.sp, x, y, sz, {
          mid: 1,
          r: T * (l.spin || 0) * (hash(i) - 0.5) * 2 + i,
          c: l.c,
          a,
          sx: l.flip ? 0.3 + 0.7 * Math.abs(Math.sin(T * l.flip + i)) : 1
        });
      else if (l.len)
        line(
          x,
          y,
          x + (l.len * z * l.vx) / Math.hypot(l.vx, l.vy),
          y + (l.len * z * l.vy) / Math.hypot(l.vx, l.vy),
          sz,
          l.c,
          a,
          l.add === undefined ? 1 : l.add
        );
      else {
        dot(x, y, sz, l.c, a, l.add === undefined ? 1 : l.add);
        if (l.halo) glow(x, y, sz * l.halo, l.c, a * 0.5);
      }
    }
  });
}

// ---------- the torch in the player's hand: it burns with the dungeon's own colour, and in the Realm of Light with a black fire
const FLAME = 96; // how high above the finger the fire is, in pt: a hand must not cover what it lights
let lean = 0,
  leanX = 0;
function drawTorch(dt) {
  const d = ptr.x - leanX;
  leanX = ptr.x;
  lean += (clamp(ptr.on && ptr.k > 0.2 ? d * 0.03 : 0, -0.3, 0.3) - lean) * Math.min(1, dt * 7);
  const a = ss(0.3, 0.85, ptr.k);
  if (a < 0.02 || !light.t) return;
  const halo = W.touch.halo,
    h = 116,
    r = lean + Math.sin(T * 1.7) * 0.025,
    x = ptr.x + Math.sin(r) * (h / 2 - 22),
    y = ptr.y - Math.cos(r) * (h / 2 - 22),
    hx = ptr.x + Math.sin(r) * (h - 42), // the basket
    hy = ptr.y - Math.cos(r) * (h - 42),
    n = Math.floor(T * 11),
    f = Math.floor(hash(n * 3.7) * 4),
    top = halo ? 1.35 / Math.max(...halo) : 0,
    c = halo ? halo.map((v) => 0.16 + v * top) : [0.13, 0.1, 0.17],
    tall = 66 * (0.94 + 0.12 * nz(T * 8)) * (0.7 + 0.3 * a);
  if (halo) glow(hx, hy - 22, 62, halo, 0.5 * a);
  spr(light, 'torch', x, y, h, { mid: 1, r, a, c: halo ? mixc([0.95, 0.9, 0.86], c, 0.25) : [0.8, 0.78, 0.76] });
  // the fire hangs back behind a moving hand
  spr(light, 'flame' + f, hx - Math.sin(lean * 1.6) * 30, hy - tall / 2 + 10, tall, {
    mid: 1,
    r: -lean * 1.6,
    a: a * 0.96,
    c,
    flip: hash(n * 7.1) < 0.5
  });
  if (halo) dot(hx, hy - 12, 17, [1, 0.96, 0.86], 0.55 * a);
}

// ---------- small things hidden on the way, one at a place. The app says what still lies there (coins, purse, gem, note, journal);
// here is where, and that only the torch shows it. FINDS[place] = { k, seen, open }
let FINDS = [],
  SPOTS = [];
const FIND_TALL = { coins: 25, purse: 38, gem: 30, note: 36, journal: 36 };
const findIsOut = (i) => FINDS[i] && FINDS[i].open === undefined && (isSlain(i) || i === (free ? alive() : cur())) && vis(i, 1);
function drawFinds(dt) {
  if (near < 0.3 || !light.t) return;
  for (let i = 1; i <= 10; i++) {
    const e = FINDS[i],
      t = e && e.open !== undefined ? T - e.open : 0;
    if (!e) continue;
    e.x = undefined;
    if (t > 0.6 || (e.open === undefined && !findIsOut(i))) continue;
    const at = SPOTS[i],
      w = inPlace(i, at),
      h = heightIn(i, at[0], at[1]),
      p = proj(w[0], w[1], h);
    if (p[0] < -40 || p[0] > VW + 40 || p[1] < -40 || p[1] > VH + 40) continue;
    const by = ptr.k > 0.3 && torch ? (1 - ss(95, 175, Math.hypot(torch.x - w[0], torch.y - w[1]))) * ptr.k : 0,
      size = FIND_TALL[e.k] * p[2],
      gone = clamp(t / 0.6, 0, 1);
    if (by > 0.35 && !e.seen) {
      e.seen = true;
      SND.play('magic_spark', 0.3, clamp((p[0] / VW - 0.5) * 1.4, -1, 1));
    }
    e.a = e.a === undefined ? 0 : e.a + ((e.seen ? Math.max(0.55, by) : by) - e.a) * Math.min(1, dt * 6);
    Object.assign(e, { x: p[0], y: p[1] - size / 2 });
    const y = p[1] - gone * 70,
      a = (t ? 1 : e.a) * (1 - gone * gone),
      c = litAt(w[0], w[1], h + 20, lit(i)).map((v) => clamp(v, 0.55, 1.2));
    if (a > 0.02) {
      if (!t) shadowAt(p[0], p[1], size * 1.3, 0.5 * a);
      spr(light, e.k, p[0], y, size, { a, c });
    }
    // one short glint now and then: something lies there, look closer
    const q = (T * 0.21 + i * 0.37) % 1;
    if (!t && q < 0.09) {
      const g = Math.sin((q / 0.09) * Math.PI);
      dot(p[0] + size * 0.15, p[1] - size * 0.6, 2.4 + g, [1, 0.95, 0.8], g * 0.9);
      glow(p[0] + size * 0.15, p[1] - size * 0.6, 13, [1, 0.85, 0.5], g * 0.4);
    }
    if (t) glow(p[0], y - size / 2, size * 1.4, [1, 0.8, 0.45], 0.6 * (1 - gone));
  }
}
// the seen thing under the finger, or 0
function findUnder(x, y) {
  let best = 0,
    bd = 32;
  for (let i = 1; i <= 10; i++) {
    const e = FINDS[i];
    if (!findIsOut(i) || !e.seen || e.x === undefined) continue;
    const d = Math.hypot(x - e.x, y - e.y);
    if (d < bd) {
      bd = d;
      best = i;
    }
  }
  return best;
}

// ---------- map
const seen = (b, m = 60, h = 0) => {
  const a = proj(b[0], b[1], h + 60),
    c = proj(b[0] + b[2], b[1] + b[3], h + 60),
    d = proj(b[0], b[1], h - 60),
    e = proj(b[0] + b[2], b[1] + b[3], h - 60);
  return Math.min(a[0], d[0]) < VW + m && Math.max(c[0], e[0]) > -m && Math.min(a[1], d[1]) < VH + m && Math.max(c[1], e[1]) > -m;
};
const lit = (n) => PLACES[n].day.map((v) => v * lv[n]);
let near = 1,
  CAM = [0, 0, 1000];
// the big thing below: its frame on the screen
const deepAt = (u, v, h) => {
  const a = W.abyss;
  return proj(a.box[0] + u * a.box[2], a.box[1] + v * a.box[3], h === undefined ? a.h0 : h);
};
function drawMap(dt) {
  near = ss(ZH() * 0.55, ZH(), cam.z);
  const far = 1 - near,
    cw = Math.min(cur(), woken),
    D = W.lv,
    tc = W.touch;
  for (let i = 0; i < 11; i++) {
    const on = free || i <= cw,
      a = i === 0 ? D[0] : isSlain(i) ? D[1] : free || i === cw ? D[2] : i === cw + 1 ? D[3] : D[4];
    lv[i] +=
      ((a + far * (on ? 0.14 : 0.2)) * (1 - focus * (sel === i ? 0 : 0.6)) + (focus && sel === i && !on ? 0.24 : 0) - lv[i]) * Math.min(1, dt * 3);
    wk[i] += clamp((on ? 1 : 0) - wk[i], -dt * 2, dt * 0.55);
  }
  power += (powerT - power) * Math.min(1, dt * 1.5);
  const dim = W.dim ? W.dim() : 1;
  for (const l of lamps) l.i = lampPower(l) * dim;
  // torch: under the finger, otherwise in the hero's hand
  ptr.k += ((ptr.on ? 1 : 0) - ptr.k) * Math.min(1, dt * 7);
  const w = unproj(ptr.x, ptr.y - FLAME),
    hh = [hero.x + torchAt(hero.face) * 0.6, hero.y - 40],
    tx = mix(hh[0], w[0], ptr.k),
    ty = mix(hh[1], w[1], ptr.k),
    fl = 0.86 + 0.2 * nz(T * 9),
    tr = mix(150, tc.r, ptr.k);
  torch = {
    x: tx,
    y: ty,
    h: heightAt(tx, ty) + mix(34, tc.h, ptr.k),
    r: tr * (0.96 + 0.06 * nz(T * 5)),
    c: mul(mixc(W.lantern, tc.c, ptr.k), fl * mix(0.8, 1.1, ptr.k))
  };
  const bio = tc.em.map((v) => v * ptr.k);
  const sq = shake * shake,
    C = (CAM = camera());
  C[0] += (nz(T * 31) - 0.5) * sq * 24;
  C[1] += (nz(T * 37 + 9) - 0.5) * sq * 24;
  clear(W.clear[0], W.clear[1], W.clear[2]);
  if (W.sky) W.sky(dt);
  if (S.abyss)
    relief(S.abyss, {
      cam: C,
      tilt,
      amb: mul(W.deepAmb, mix(1.02, W.deepNear, near)),
      sway: 6,
      sh: 0,
      fogC: W.deepFog,
      mist: W.deepMist,
      lights: [],
      rig: W.deepRig ? W.deepRig(T) : null,
      ...(W.deepOpt ? W.deepOpt(bio) : null)
    });
  if (W.deep) W.deep(dt);
  for (let i = 0; i < W.mists; i++) {
    const x = ((i * 397 + T * (9 + (i % 3) * 5)) % (WW + 1200)) - 600,
      y = 300 + i * (WH / W.mists) + Math.sin(T * 0.11 + i) * 60,
      p = proj(x, y, W.mistH + (i % 3) * 120);
    quad(glowTex, 0, p[0], p[1], 1500 * p[2], 640 * p[2], 0.15, 0, 0, 1 / 3, 1, ...W.mistC, 0.26);
  }
  flush();
  for (const k of SUP) {
    const o = S[k];
    if (o && seen(o.box, 60, o.h0)) {
      const c = centre(k);
      let n = 0,
        bd = 1e9;
      for (let i = 0; i < 11; i++) {
        const e = centre('c' + i),
          d = Math.hypot(e[0] - c[0], e[1] - c[1]);
        if (d < bd) {
          bd = d;
          n = i;
        }
      }
      relief(o, {
        cam: C,
        tilt,
        amb: mul(W.supAmb, 0.16 + lv[n] * 0.5),
        lights: lightsFor(o.box, o.h0),
        torch: ptr.k > 0.1 ? torch : null,
        sh: 0,
        under: W.under,
        sway: 2.6
      });
    }
  }
  if (soul && soul.h < planeAt(soul.x, soul.y) - 60) drawSoul();
  flush();
  for (const n of ORDER) {
    const o = S['c' + n],
      v = vis(n);
    if (W.before) {
      W.before(n, dt);
      flush();
    }
    if (!o || v < 0.01 || !seen(o.box, 60, o.h0)) continue;
    const b = o.box,
      t = torch,
      nearT = t && t.x > b[0] - t.r && t.x < b[0] + b[2] + t.r && t.y > b[1] - t.r && t.y < b[1] + b[3] + t.r;
    relief(o.hi || o, {
      cam: C,
      tilt,
      fade: v,
      amb: lit(n),
      lights: lightsFor(b, o.h0),
      torch: nearT ? t : null,
      touch: bio,
      sh: near > 0.3 ? 9 : 0,
      wake: wk[n],
      mist: PLACES[n].mist === undefined ? 0.3 : PLACES[n].mist,
      haze: W.haze,
      under: W.under,
      fogC: W.fogC,
      sway: W.sway,
      emit: 1,
      ...(PLACES[n].opt ? PLACES[n].opt(n) : null)
    });
  }
  // ways that are already open, and the one that is being born
  const B = W.birth;
  for (let i = 1; i <= 10; i++) {
    const o = S['w' + i],
      v = Math.min(vis(i - 1), vis(i)) * vis(i, 1);
    if (!o || v < 0.01 || !seen(o.box, 60, o.h0)) continue;
    const amb = mixc(lit(i - 1), lit(i), 0.4),
      op = {
        cam: C,
        tilt,
        fade: v,
        amb: i <= openW ? amb.map((v) => Math.max(v, 0.22)) : amb,
        lights: lightsFor(o.box, o.h0),
        torch,
        touch: bio,
        sh: near > 0.3 ? 7 : 0,
        sway: 5,
        under: W.under,
        fogC: W.fogC,
        ...(W.wayOpt ? W.wayOpt(i) : null)
      };
    if (i <= openW) {
      relief(o, op);
      continue;
    }
    const now = opening && opening.i === i;
    if (B.c) {
      if (now) {
        const P = wayEnds(i);
        relief(o, {
          ...op,
          reveal: { a: P[0], b: P[1], k: mix(-0.12, 1.2, opening.k), edge: B.edge, noise: B.noise, c: mul(B.c, 1 - ss(0.86, 1, opening.k) * 0.8) }
        });
      }
      continue;
    }
    const s = (o.seeds = o.seeds || seedsOf(o.box, i));
    if (now) relief(o, { ...op, pieces: { seeds: s, at: (j, v) => PIECE[B.fx](opening.k, j, v, s) } });
    else if (B.stub !== false)
      relief(o, {
        ...op,
        pieces: { seeds: s, at: (j) => ((j === 0 || j === s.length - 1) && (free || i <= cw + 1) ? { x: 0, y: 3, r: j ? 0.05 : -0.05, a: 1 } : null) }
      });
  }
  drawFinds(dt);
  drawPeople(dt);
  if (soul && soul.h >= planeAt(soul.x, soul.y) - 60) drawSoul();
  // halos of real fire
  for (const l of lamps) {
    if (l.i < 0.05 || !vis(Math.abs(l.n), 1)) continue;
    const p = proj(l.x, l.y, l.h);
    if (p[0] < -90 || p[0] > VW + 90 || p[1] < -90 || p[1] > VH + 90) continue;
    glow(p[0], p[1], l.r * (l.big ? 0.8 : 0.44) * p[2], l.c, l.i * (l.big ? 0.13 : 0.22));
    if (!l.big && Math.random() < dt * 0.55 * near) ember(l.x + rnd(-5, 5), l.y - 4, l.h, l.c);
  }
  if (ptr.k > 0.05) {
    if (tc.halo) glow(ptr.x, ptr.y - FLAME, 86 * ptr.k, tc.halo, 0.2 * ptr.k * fl);
    if (tc.ember && Math.random() < dt * 16 * ptr.k) ember(torch.x + rnd(-6, 6), torch.y, torch.h, tc.ember, { l: rnd(0.4, 1) });
    if (W.finger) W.finger(dt);
  }
  sparksDraw(false);
  if (view === 'map') tremor(dt);
  if (W.over) W.over(dt);
  drawTorch(dt);
  weather(W.air, cam.x * cam.z, cam.y * cam.z, near);
  if (fgs.t && near > 0.02)
    for (const f of W.front) {
      const p = proj(f[1], f[2], f[3] + planeAt(f[1], f[2])),
        h = f[4] * p[2];
      if (p[0] < -h || p[0] > VW + h || p[1] < -h || p[1] > VH + h) continue;
      spr(fgs, f[0], p[0], p[1], h, {
        mid: 1,
        a: 0.97 * near,
        r: (f[5] || 0) + (f[6] ? Math.sin(T * 0.8 + f[1]) * f[6] : 0),
        c: W.frontC || [0.55, 0.6, 0.75],
        flip: f[7]
      });
    }
  if (W.close) W.close(dt);
  const L = W.look;
  post({
    vig: L.vig === undefined ? 0.66 : L.vig,
    sat: L.sat,
    lift: L.lift,
    gain: L.gain,
    heat: L.heat,
    frost: L.frost,
    black: blackout,
    rot: spin,
    red: 0,
    ...(W.lens ? W.lens() : null)
  });
}
const wayEnds = (i) => {
  const a = WAY[i - 1].out,
    b = WAY[i].in;
  return [inPlace(i - 1, a[a.length - 1]), inPlace(i, b[0])];
};
let nextQ = 14;
// the thing below turns in its sleep: dust and a low rumble
function tremor(dt) {
  if (W.calm) return;
  nextQ -= dt;
  if (nextQ > 0 || busy) return;
  nextQ = rnd(16, 28);
  if (still) return;
  if (W.stir) {
    W.stir();
    return;
  }
  SND.play('debris_settle', 0.35, rnd(-0.6, 0.6), 0.8);
  SND.play('thunder_rumble', 0.22, 0, 0.7);
  tween(1500, (k) => {
    shake = 0.16 * (1 - k);
  });
  dust(70, [0.5, 0.47, 0.42]);
}
function dust(n, c) {
  for (let i = 0; i < n; i++) {
    const x = cam.x + ((rnd(-1, 1) * VW) / cam.z) * 0.5,
      q = Math.round(x / 90) * 90 + rnd(-12, 12);
    ember(q, cam.y - (VH / cam.z) * 0.55 - rnd(0, 160), cam.h + rnd(-40, 90), c, {
      vx: 0,
      vy: rnd(150, 330),
      g: 120,
      l: rnd(1.2, 2.6),
      s: rnd(0.7, 2)
    });
  }
}
function drawSoul() {
  const p = proj(soul.x, soul.y, soul.h),
    a = soul.a,
    c = W.soulC || [0.4, 1, 0.8];
  if (W.drawSoul) {
    W.drawSoul(p, a);
    return;
  }
  glow(p[0], p[1], 150 * soul.s * p[2], c, 0.55 * a);
  spr(life, 'rise', p[0], p[1], 120 * soul.s * p[2], {
    mid: 1,
    add: 1,
    a,
    r: Math.sin(T * 3) * 0.15,
    c: W.soulC ? c.map((v) => v * 1.2) : undefined
  });
  if (Math.random() < 0.5) ember(soul.x + rnd(-14, 14), soul.y + rnd(-20, 20), soul.h, c, { l: 1.1, vy: rnd(-30, 0) });
}
function seedsOf(b, i) {
  const v = b[2] < b[3],
    n = 13,
    r = [];
  for (let k = 0; k < n; k++) {
    const f = (k + 0.5) / n,
      w = nz(k * 5.3 + i * 11) - 0.5;
    r.push(v ? [b[0] + b[2] * (0.5 + w * 0.7), b[1] + b[3] * f] : [b[0] + b[2] * f, b[1] + b[3] * (0.5 + w * 0.7)]);
  }
  return r;
}
// how the parts of a way find their place
const PIECE = {
  stones(k, j, v, s) {
    const d = (j / s.length) * 0.55,
      q = clamp((k - d) / 0.42, 0, 1),
      e = 1 - Math.pow(1 - q, 3),
      o = 1 - e;
    return {
      x: Math.sin(j * 2.7) * 130 * o,
      y: 330 * o * (1 + 0.4 * Math.sin(j * 4.1)) - Math.sin(q * Math.PI) * 26,
      r: Math.sin(j * 9.1) * 2.6 * o,
      a: q <= 0 ? (j === 0 || j === s.length - 1 ? 1 : 0) : Math.min(1, q * 4)
    };
  },
  planks(k, j, v, s) {
    const d = (j / s.length) * 0.62,
      q = clamp((k - d) / 0.3, 0, 1),
      b = q < 1 ? 1 - Math.abs(Math.cos(q * Math.PI * 1.5)) * (1 - q) : 1,
      o = 1 - Math.min(1, b);
    return {
      x: Math.sin(j * 2.7) * 30 * o,
      y: -420 * (1 - q) * (1 - q) - 12 * Math.sin(q * Math.PI * 2) * (1 - q),
      r: Math.sin(j * 7.1) * 1.6 * (1 - q),
      a: q <= 0 ? 0 : 1
    };
  },
  // every piece swells out of its own spot, a little too big at first
  grow(k, j, v, s) {
    const d = (j / s.length) * 0.62,
      q = clamp((k - d) / 0.32, 0, 1),
      e = q <= 0 ? 0 : 1 + 2.9 * Math.pow(q - 1, 3) + 1.9 * Math.pow(q - 1, 2);
    return { x: 0, y: 12 * (1 - q), r: (1 - q) * 0.7 * Math.sin(j * 5.1), a: q > 0 ? 1 : 0, s: Math.max(0.01, e) };
  },
  hands(k, j, v, s) {
    const m = (s.length - 1) / 2,
      d = (1 - Math.abs(j - m) / m) * 0.5,
      q = clamp((k - d) / 0.42, 0, 1),
      e = 1 - Math.pow(1 - q, 2),
      o = 1 - e,
      w = j < m ? -1 : 1;
    return {
      x: w * 60 * o + Math.sin(k * 14 + j) * 10 * o,
      y: 90 * o,
      r: w * 0.7 * o + Math.sin(k * 11 + j * 2) * 0.12 * o,
      a: Math.min(1, q * 2.4)
    };
  }
};
const eyeCol = (i) => BOSSES[i - 1].eye || [1, 0.6, 0.3];
const blink = (i) => {
  const k = (T * 0.23 + i * 0.37) % 1;
  return k > 0.955 ? Math.abs(k - 0.9775) / 0.0225 : 1;
};
const MOTH = {};
function drawPeople(dt) {
  if (!life.t) return;
  const cw = Math.min(cur(), woken);
  drawRunners(lit);
  if (W.people) W.people(dt);
  for (let i = 1; i <= 10; i++) {
    if (!vis(i, 1)) continue;
    const b = BOSSES[i - 1],
      P = PLACES[i],
      f = footOf(i),
      h = heightIn(i, P.foot[0], P.foot[1]),
      p = proj(f[0], f[1], h),
      s = P.size * p[2];
    if (p[0] < -s || p[0] > VW + s || p[1] < -s * 0.3 || p[1] > VH + s * 1.1) continue;
    if (isSlain(i)) {
      const c = litAt(f[0], f[1], h + 20, lit(i));
      shadowAt(p[0], p[1], 120 * p[2], 0.5);
      spr(life, 'ash', p[0], p[1] + 16 * p[2], 118 * p[2], { c: c.map((v) => v * 1.15) });
      glow(p[0], p[1] - 4 * p[2], 34 * p[2], [1, 0.4, 0.12], 0.25 + 0.12 * nz(T * 3 + i));
      if (Math.random() < dt * 1.4) ember(f[0] + rnd(-20, 20), f[1] - 6, h, [1, 0.5, 0.2]);
      continue;
    }
    if (!b.C) continue;
    const awake = free || i === cw ? 1 : 0,
      bob = b.float ? Math.sin(T * 1.2 + i) * 6 * b.float * p[2] : 0,
      c = litAt(f[0], f[1] - 60, h + 50, lit(i)),
      n1 = !free && i === cw + 1;
    const li = awake ? (W.lift && W.lift[i]) || 1 : 1;
    if (awake) glow(p[0], p[1] - s * 0.46, s * 0.66, P.day, 0.2);
    underfoot(b, p[0], p[1], s, b.float ? 0.3 : 0.42, 1);
    flush();
    const e = eyeCol(i),
      bl = blink(i) * (awake ? 0.5 : b.flame ? 0.5 : 1.6) * (b.glow === undefined ? 1 : b.glow),
      amb = lv[i];
    boss(b, p[0], p[1] + bob + sole(b, s), s, {
      light: c.map((v) => (awake ? Math.max(v, 0.9) : v) * 1.12 * li),
      sil: awake ? 0 : n1 ? 0.82 : 0.95,
      silC: W.silC,
      a: awake ? 1 : n1 ? 0.97 : 0.9,
      eye: e.map((v) => v * bl),
      rim: P.day.map((v) => v * amb * (awake ? 0.7 : 0.9)),
      ghost: b.ghost || 0,
      sp: awake ? 1 : 0.6
    });
  }
  drawFlyers(dt, lit);
  // moths dance around the flames
  if (W.moth)
    for (let n = 1, k = 0; n <= 10; n++) {
      if (wk[n] < 0.8 || !vis(n, 1)) continue;
      const L = MOTH[n] || (MOTH[n] = lamps.filter((l) => l.n === n && !l.big).slice(0, 2));
      for (const l of L) {
        k++;
        const a = T * 2.1 + k * 2.4,
          x = l.x + Math.cos(a) * 17 + Math.sin(a * 2.7) * 7,
          y = l.y - 10 + Math.sin(a * 1.3) * 12,
          p = proj(x, y, l.h + 14);
        if (p[0] < -20 || p[0] > VW + 20 || p[1] < -20 || p[1] > VH + 20) continue;
        spr(sheetOf(W.moth[0]), W.moth[1], p[0], p[1], 7 * p[2], {
          mid: 1,
          sx: 0.35 + 0.65 * Math.abs(Math.sin(T * 21 + k)),
          r: Math.sin(a) * 0.6,
          c: [1, 0.9, 0.7]
        });
      }
    }
  if (heroS.front.t && hero.a > 0.01 && vis(hero.place, 1)) {
    const h = W.hide && W.hide.some((b) => hero.x > b[0] && hero.x < b[2] && hero.y > b[1] && hero.y < b[3]);
    hero.v = clamp((hero.v === undefined ? 1 : hero.v) + (h ? -dt : dt) * 6, 0, 1);
    drawHero(dt);
  }
}
// The pawn has to be found at a glance on any ground: a dark edge all around, then the painting itself.
const HERO = 84;
function figure(sheet, name, x, y, h, o) {
  const r = Math.max(1, h * 0.026),
    a = (o.a === undefined ? 1 : o.a) * 0.5;
  for (let i = 0; i < 8; i++)
    spr(sheet, name, x + Math.cos((i * Math.PI) / 4) * r, y + Math.sin((i * Math.PI) / 4) * r, h, { ...o, c: [0, 0, 0], a });
  spr(sheet, name, x, y, h, o);
}
// The piece is turned on its base like one in a hand: across the picture its side, up and away its back, down
// and standing its face. The way is read from his own steps, so carts, clock hands and jumps turn him too.
const TURN = 0.18;
function turnHero(dt) {
  const f = hero.face || (hero.face = { x: hero.x, y: hero.y, vx: 0, vy: 0, view: 'front', dir: hero.dir, t: 1 }),
    dx = hero.x - f.x,
    dy = hero.y - f.y,
    goes = hero.walk && dt > 0 && Math.hypot(dx, dy) < 120, // farther in one frame: he was put there
    n = Math.min(1, dt * 12);
  f.x = hero.x;
  f.y = hero.y;
  f.vx += ((goes ? dx / dt : 0) - f.vx) * n;
  f.vy += ((goes ? dy / dt : 0) - f.vy) * n;
  const u = Math.abs(f.vx),
    v = Math.abs(f.vy);
  let view = f.next ? f.next[0] : f.view;
  if (!hero.walk || hero.carried) view = 'front';
  else if (W.mounted)
    view = 'side'; // a cart is painted from its side
  else if (u + v > 14) view = v < u * (view === 'side' ? 0.85 : 0.55) ? 'side' : f.vy < 0 ? 'back' : 'front';
  const dir = hero.carried ? f.dir : hero.dir; // what carries him shakes him, it does not turn him
  if (!f.next && (view !== f.view || dir !== f.dir)) {
    f.next = [view, dir];
    f.t = 0;
  }
  if (!f.next) return f;
  f.t = Math.min(1, f.t + dt / TURN);
  if (f.t >= 0.5) [f.view, f.dir] = f.next;
  if (f.t === 1) f.next = null;
  return f;
}
// where the torch burns, from the middle of the piece: behind his back it is in the other hand
const torchAt = (f) => (f && f.view === 'back' ? -20 : 15) * (f ? f.dir : hero.dir);
function drawHero(dt) {
  const f = turnHero(dt),
    A = hero.a * hero.v;
  if (A < 0.02) return;
  const h = hero.h === undefined ? heightAt(hero.x, hero.y) : hero.h,
    p = proj(hero.x, hero.y, h + 4),
    by = hero.walk === 1 ? Math.abs(Math.sin(T * 9)) * 4 : 0,
    c = litAt(hero.x, hero.y - 20, h + 30, [1.02, 0.94, 0.88], true).map((v) => Math.min(1.25, v));
  quad(glowTex, 0, p[0], p[1] - 34 * p[2], 150 * p[2], 150 * p[2], 0, 0, 0, 1 / 3, 1, 0, 0, 0, 0.42 * A);
  if (W.mount) W.mount(p, c);
  else shadowAt(p[0], p[1], 50 * p[2], 0.7 * A);
  const y = p[1] + (5 - by - (hero.ride || 0)) * p[2];
  figure(heroS[f.view].t ? heroS[f.view] : heroS.front, 'hero', p[0], y, HERO * p[2], {
    flip: f.dir < 0,
    sx: f.next ? Math.max(0.12, Math.abs(1 - 2 * f.t)) : 1,
    c,
    a: A,
    r: hero.walk === 1 ? Math.sin(T * 9) * 0.05 : hero.lean || 0
  });
  if (W.mounted) W.mounted(p, c);
  const at = torchAt(f),
    fx = p[0] + at * p[2],
    fy = y - 78 * p[2];
  glow(fx, fy, 44 * p[2], [1, 0.6, 0.24], 0.5 * (0.8 + 0.3 * nz(T * 9)) * A);
  if (Math.random() < dt * 5 * A) ember(hero.x + at, hero.y - 72 - (hero.ride || 0), h + 10, [1, 0.6, 0.25], { l: 0.7 });
}
