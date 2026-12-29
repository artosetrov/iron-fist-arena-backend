// Rooms at eye level and the way every host shows up in his. The scripts themselves live in worlds/<id>.js (omens); here are the stage and the tricks they use.
'use strict';
const RM = {
  i: 0,
  t: 0,
  p: 0,
  rush: 0,
  wait: 0,
  mode: 'dark',
  cued: 0,
  done: false,
  hit: 0,
  burn: 0,
  lx: 0,
  ly: 0,
  q: null,
  cx: 0,
  cy: 0,
  H: 900,
  end: null,
  sw: 0,
  slash: 0,
  sl: [1, 0.5, 0],
  gone: false,
  at: [0, 0, 1]
};
const at = (p, a, len) => (p >= a && p < a + len ? 1 - (p - a) / len : 0);
// the painting covers the screen with a margin and sits a little high: the name and the button need the bottom
function roomBox() {
  const s = Math.max((VH * 1.1) / 2048, (VW * 1.16) / 1152),
    w = 1152 * s,
    h = 2048 * s;
  const up = (h - VH) * 0.34;
  return { b: [-w / 2, -h / 2 - up, w, h], k: h / 944, soft: [Math.max(0.03, (w - VW) / 2 / w), Math.max(0.03, (h - VH) / 2 / h)] };
}
// a point of the painting on the screen: x, y, scale, height
function rp(u, v, h) {
  const o = S['r' + RM.i],
    B = RM.q.b;
  if (h === undefined) h = o ? (depAt(o, u, v) - 0.5) * o.R : 0;
  const r = (900 - h) / (RM.H - h),
    k = F / (RM.H - h);
  return [VW / 2 + (B[0] + u * B[2]) * r - RM.cx * k, VH / 2 + (B[1] + v * B[3]) * r - RM.cy * k, r, h];
}
const AMB = 0.8;
const base = () => {
  const b = BOSSES[RM.i - 1],
    R = ROOMS[RM.i];
  return {
    amb: AMB,
    lamp: 1,
    wake: 1,
    sway: 3,
    torch: 1,
    lit: R.lit || 1,
    a: 1,
    sil: 0,
    scale: 1,
    dx: 0,
    dy: 0,
    u: null,
    v: null,
    eye: 0.12,
    hit: 0,
    burn: 0,
    shake: 0,
    black: 0,
    waves: [],
    flash: [0, 0, 0, 0],
    slash: [1, 0, 0, 0],
    red: 0,
    sat: 1,
    ghost: b.ghost || 0,
    pieces: null,
    rim: 1,
    boil: 1,
    mist: R.mist === undefined ? 0.3 : R.mist,
    back: [],
    front: [],
    more: [],
    sp: 1,
    haze: 0,
    gods: 0,
    gy: 0,
    gc: null,
    lid: 1,
    frost: 0,
    heat: R.heat || 0,
    ray: R.ray || null,
    rayC: R.rayC || null,
    turn: 0,
    weather: 1,
    bossTurn: 0
  };
};
const rr = (j, a = 0, b = 1) => a + nz(j * 13.37 + 4.2) * (b - a);
const thump = (v = 1, n = 'boss_land') => SND.play(n, v);

// ---------- tricks. r: this frame; p: seconds since the door closed behind you
const V = {
  // everything goes black at a, and comes back at b
  dark(r, p, a, b, d = 0.15) {
    const k = ss(a, a + d, p) * (1 - ss(b, b + 0.12, p));
    r.amb *= 1 - k * 0.985;
    r.torch *= 1 - k;
    r.lamp *= 1 - k;
    r.wake *= 1 - k;
    return k;
  },
  // light comes up from a to b: from almost nothing to the full room
  light(r, p, a, b, from = 0.1) {
    const k = ss(a, b, p);
    r.amb = mix(from, AMB, k);
    r.torch = mix(0.2, 1, k);
    r.wake = mix(0.12, 1, k);
    return k;
  },
  // a silhouette that turns into a body at t
  body(r, p, t, d = 0.4) {
    r.sil = 1 - ss(t, t + d, p);
  },
  look(r, p, a, b, k = 1.4) {
    r.eye = p > a ? k * (1 - 0.88 * ss(b, b + 0.9, p)) * ss(a, a + 0.12, p) + 0.12 : 0;
  },
  steps(r, p, L, k = 0.45) {
    L.forEach((t) => {
      r.shake += at(p, t, 0.32) * k;
    });
  },
  // walks in from the back of the room: v0 is where he starts (0..1 down the painting), s0 how small he is there
  walk(r, p, L, v0, s0) {
    const n = L.length;
    let k = 0;
    L.forEach((t) => {
      k += ss(t - 0.34, t, p) / n;
    });
    r.v = mix(v0, ROOMS[RM.i].foot[1], Math.pow(k, 1.35));
    r.scale = mix(s0, 1, Math.pow(k, 1.6));
    const j = L.findIndex((t) => p < t);
    if (j >= 0) {
      const q = clamp((p - (L[j] - 0.34)) / 0.34, 0, 1);
      r.dy -= Math.sin(q * Math.PI) * 16 * r.scale;
      r.dx += (j % 2 ? 1 : -1) * 6 * Math.sin(q * Math.PI) * r.scale;
    }
    return k;
  },
  // falls from above and lands at t
  drop(r, p, t, d = 0.4, h = 760, b = 24) {
    const f = clamp((p - t + d) / d, 0, 1);
    r.dy -= h * (1 - f * f);
    if (p > t) r.dy -= Math.abs(Math.sin((p - t) * 9)) * b * Math.exp(-(p - t) * 5);
    r.a = p > t - d ? 1 : 0;
    r.shake += at(p, t, 0.55) * 0.95;
  },
  // comes up out of the floor, the water or the fire; c is the light at the edge
  rise(r, p, a, b, c, deep = 1) {
    const k = ss(a, b, p);
    r.a = p > a ? 1 : 0;
    r.dy += (1 - k) * ROOMS[RM.i].size * deep;
    if (k < 1) {
      r.gy = 1;
      r.gc = c;
    }
    return k;
  },
  // his parts fly in and lock
  build(r, p, a, step, reach = 1, seeds) {
    const L = seeds || BSEED;
    if (p < a + step * L.length + 0.6)
      r.pieces = {
        seeds: L,
        at: (j) => {
          const q = clamp((p - a - j * step) / 0.5, 0, 1),
            e = 1 - Math.pow(1 - q, 3),
            o = 1 - e,
            g = j * 2.4;
          return {
            x: Math.cos(g) * reach * o,
            y: (Math.sin(g) * 0.8 + 0.5) * reach * o - 0.14 * Math.sin(q * Math.PI),
            r: Math.sin(j * 5) * 5 * o,
            a: q <= 0 ? 0 : 1
          };
        }
      };
  },
  // burns itself into being: the fire that eats a loser, played backwards
  kindle(r, p, a, b, c) {
    r.a = p > a ? 1 : 0;
    r.burn = 1 - ss(a, b, p);
    if (c) r.burnC = c;
  },
  // jumps out of the depth: from v0 with size s0, over an arc h, lands at t
  leap(r, p, t, d, v0, s0, h = 220) {
    const f = clamp((p - t + d) / d, 0, 1),
      e = f * f * (3 - 2 * f);
    r.a = p > t - d ? 1 : 0;
    r.v = mix(v0, ROOMS[RM.i].foot[1], e);
    r.scale = mix(s0, 1, e);
    r.dy -= Math.sin(f * Math.PI) * h;
    r.shake += at(p, t, 0.5) * 0.9;
    return f;
  },
  // a ring of light on the floor
  ring(r, u, v, w, c, k) {
    if (k > 0)
      r.back.push(() => {
        const q = rp(u, v);
        ringQ(q[0], q[1], w * RM.q.k, w * 0.3 * RM.q.k, c, k);
      });
  },
  // a soft light somewhere in the painting
  spot(r, u, v, w, c, k, front) {
    if (k > 0.01)
      (front ? r.front : r.back).push(() => {
        const q = rp(u, v);
        glow(q[0], q[1], w * RM.q.k, c, k);
      });
  },
  flash(r, p, t, c, k = 0.55, d = 0.3) {
    const q = at(p, t, d);
    if (q > 0 && q * k > r.flash[3]) r.flash = [...c, q * k];
  },
  waves(r, p, L, u = 0.5, v = 0.4, k = 1) {
    const c = rp(u, v);
    L.forEach((a) => {
      const q = (p - a) / 1.1;
      if (q > 0 && q < 1) r.waves.push([c[0], c[1], q * 860, (1 - q) * k]);
    });
  },
  // pairs of eyes in the dark
  eyes(r, p, L, c, a, b, gap = 3.4, step = 0.06) {
    L.forEach((e, j) => {
      const k = ss(a + j * step, a + 0.2 + j * step, p) * (1 - ss(b, b + 0.3, p)) * (nz(T * 1.6 + j * 7) > 0.2 ? 1 : 0);
      if (k > 0)
        r.back.push(() => {
          const q = rp(e[0], e[1]),
            g = gap * (e[2] || 1);
          [-g, g].forEach((d) => {
            dot(q[0] + d, q[1], g * 0.5, c, k);
            glow(q[0] + d, q[1], g * 2.7, c, k * 0.6);
          });
        });
    });
  },
  // many small bodies run or fly at the camera
  swarm(r, p, a, o) {
    for (let j = 0; j < o.n; j++) {
      const k = (p - a - j * o.gap) / o.d;
      if (k <= 0 || k >= 1) continue;
      const z = k * k,
        s = rr(j) < 0.5 ? -1 : 1,
        u = o.from || [0.5, 0.5],
        c = rp(u[0], u[1], 0),
        x = mix(c[0] + (rr(j + 90) - 0.5) * (o.wide || 120), VW * (0.5 + s * rr(j + 200, 0.1, 1.1)), z),
        y = mix(c[1] + (rr(j + 50) - 0.5) * (o.tall || 30), VH * (o.up ? rr(j + 70, -0.15, 0.9) : 1.16), z),
        h = mix(o.s[0], o.s[1] * rr(j + 11, 0.7, 1.4), z),
        l = (o.c || [0.55, 0.5, 0.45]).map((v) => v * rr(j + 5, 0.7, 1.2));
      (z > 0.12 ? r.front : r.back).push(() =>
        spr(sheetOf(o.sh), o.f[Math.floor(T * (o.fps || 15) + j) % o.f.length], x, y, h, {
          mid: !!o.up,
          flip: s < 0,
          c: l,
          r: Math.sin(T * 20 + j) * 0.07 + (o.rot || 0),
          a: o.a || 1,
          add: o.add
        })
      );
    }
  },
  // a copy of the host somewhere else in the room
  copy(r, u, v, k, o = {}) {
    (o.front ? r.front : r.back).push(() => {
      flush();
      const b = BOSSES[RM.i - 1];
      if (!b.C) return;
      const f = rp(u, v),
        z = ROOMS[RM.i].size * RM.q.k * f[2] * k;
      boss(b, f[0] + (o.dx || 0), f[1] + (o.dy || 0), z, {
        light: o.light || [0.2, 0.2, 0.22],
        sil: o.sil === undefined ? 1 : o.sil,
        a: o.a === undefined ? 1 : o.a,
        eye: eyeCol(RM.i).map((e) => e * (o.eye || 0)),
        rim: ROOMS[RM.i].rim.map((e) => e * (o.rim === undefined ? 0.7 : o.rim)),
        ghost: o.ghost || 0,
        sp: o.sp === undefined ? 1 : o.sp,
        burn: o.burn || 0,
        burnC: o.burnC,
        silC: W.silC,
        gy: o.gy,
        gc: o.gc
      });
    });
  },
  // a light that hops from place to place: L = [[time, u, v], ...]
  orb(r, p, L, c, s = 1, hop = 60, spark = 1) {
    if (p < L[0][0] || p > L[L.length - 1][0]) return null;
    let j = 0;
    while (j < L.length - 2 && p > L[j + 1][0]) j++;
    const a = L[j],
      b = L[j + 1],
      k = clamp((p - a[0]) / (b[0] - a[0]), 0, 1),
      A = rp(a[1], a[2]),
      B = rp(b[1], b[2]),
      x = mix(A[0], B[0], k),
      y = mix(A[1], B[1], k) - Math.sin(k * Math.PI) * hop;
    r.back.push(() => {
      glow(x, y, 70 * s, c, 0.8);
      dot(x, y, 7 * s, [1, 0.95, 0.85], 1);
    });
    r.more.push({ x: (x - VW / 2) / (F / RM.H) + RM.cx, y: (y - VH / 2) / (F / RM.H) + RM.cy, h: 60, r: 260 * s, c, i: 1.1 });
    if (spark && Math.random() < 0.7) ember(x, y, 0, c, { scr: 1, l: rnd(0.3, 0.8) });
    return [x, y];
  },
  // lightning from the top of the screen or between two points
  bolt(r, p, t, x0, y0, x1, y1, c, d = 0.22, w = 3) {
    const k = at(p, t, d);
    if (k <= 0) return;
    r.front.push(() => zap(x0, y0, x1, y1, c, k, w, Math.floor(p * 24) + t));
  },
  threads(r, p, a, b, c, n = 16, red = 5) {
    const q = [VW / 2, VH * 0.44];
    for (let j = 0; j < n; j++) {
      const k = clamp((p - a - (j * 0.13 * 16) / n) / 0.16, 0, 1);
      if (!k) continue;
      const g = j * 2.4 + 0.4,
        R = VH * 0.62,
        x = q[0] + Math.cos(g) * R,
        y = q[1] + Math.sin(g) * R,
        x1 = VW - x + (rr(j) - 0.5) * 200,
        y1 = VH * 0.88 - y + (rr(j + 9) - 0.5) * 240,
        u = Math.max(0, p - b - rr(j + 3) * 0.18),
        fy = u * u * 1500,
        al = (1 - ss(0.1, 0.6, u)) * 0.85,
        z = j % red === 0;
      r.front.push(() => {
        const mx = mix(x, x1, k),
          my = mix(y, y1, k),
          v = Math.sin(T * 40 + j) * 2.5 * (1 - ss(0.16, 0.7, p - a - j * 0.13));
        if (u > 0) {
          thread(x, y, mix(x, mx, 0.46), mix(y, my, 0.46) + fy, z, al, 10, c);
          thread(mix(x, mx, 0.54), mix(y, my, 0.54) + fy, mx, my, z, al, 10, c);
        } else thread(x, y, mx, my, z, al, v * 5, c);
      });
    }
  },
  // the painting's own lights go out one by one: k from 1 (all lit) to 0
  shut(r, k) {
    r.wake = 1.05 - (1 - k) * 1.12;
  }
};
const BSEED = [
  [0.5, 0.95],
  [0.32, 0.9],
  [0.7, 0.9],
  [0.36, 0.72],
  [0.66, 0.72],
  [0.5, 0.6],
  [0.5, 0.45],
  [0.15, 0.8],
  [0.12, 0.62],
  [0.22, 0.45],
  [0.8, 0.4],
  [0.88, 0.25],
  [0.88, 0.1],
  [0.3, 0.25],
  [0.7, 0.22],
  [0.5, 0.14]
];
function zap(x0, y0, x1, y1, c, a, w = 3, seed = 1) {
  let px = x0,
    py = y0;
  const n = 11,
    L = Math.hypot(x1 - x0, y1 - y0);
  for (let i = 1; i <= n; i++) {
    const k = i / n,
      e = i < n ? (hash(seed * 7.7 + i * 3.1) - 0.5) * L * 0.16 : 0,
      x = mix(x0, x1, k) + (e * (y1 - y0)) / L,
      y = mix(y0, y1, k) - (e * (x1 - x0)) / L;
    line(px, py, x, y, w * 5, c, a * 0.35);
    line(px, py, x, y, w, [1, 1, 1], a);
    if (hash(seed + i * 9.1) > 0.72) {
      const g = hash(seed + i) * 6.28;
      line(x, y, x + Math.cos(g) * L * 0.1, y + Math.sin(g) * L * 0.1, w * 0.6, c, a * 0.8);
    }
    px = x;
    py = y;
  }
}
function thread(x0, y0, x1, y1, red, a, wob = 0, c) {
  let px = x0,
    py = y0;
  for (let i = 1; i <= 4; i++) {
    const k = i / 4,
      x = mix(x0, x1, k),
      y = mix(y0, y1, k) + Math.sin(k * Math.PI) * wob;
    line(px, py, x, y, 6.5, [0, 0, 0], a * 0.55, 0);
    line(px, py, x, y, 3.1, red ? (c && c[1]) || [0.86, 0.1, 0.08] : (c && c[0]) || [0.74, 0.76, 0.64], a, 0);
    px = x;
    py = y;
  }
}
// a splash of sparks at a point of the room
function burst(u, v, n, c, o = {}) {
  const q = rp(u, v);
  for (let j = 0; j < n; j++) {
    const a = o.up ? rnd(-2.6, -0.54) : rnd(6.28),
      f = rnd(o.v ? o.v[0] : 120, o.v ? o.v[1] : 520);
    ember(q[0] + rnd(-1, 1) * (o.w || 30), q[1] + rnd(-1, 1) * (o.h || 14), 0, Array.isArray(c[0]) ? c[Math.floor(rnd(c.length))] : c, {
      scr: 1,
      vx: Math.cos(a) * f,
      vy: Math.sin(a) * f,
      g: o.g === undefined ? 520 : o.g,
      l: rnd(0.5, 1.4),
      s: o.s ? rnd(o.s[0], o.s[1]) : rnd(1, 3),
      sp: o.sp,
      sh: o.sh
    });
  }
}
const cue = (c) => {
  if (typeof c[1] === 'string') SND.play(...c.slice(1));
  else c[1]();
};

function openRoom(i, mode) {
  Object.assign(RM, {
    i,
    mode,
    t: 0,
    p: 0,
    cued: 0,
    done: false,
    hit: 0,
    burn: 0,
    gone: false,
    ash: 0,
    loot: null,
    rush: 0,
    wait: 0,
    red: 0,
    H: 900,
    slash: 0,
    sw: 0,
    q: roomBox()
  });
  RM.at = [VW / 2, VH * 0.66, 380];
  sparks.length = 0;
}
// ---------- what is left after him: his own grave, a chest, a sack of gold, a crystal. The app says which of them lie here (fell)
// and what is inside; here is where they stand, how they open, and which one the finger meant.
const LOOT = { grave: 0.45, chest: 0.145, sack: 0.115, gem: 0.07 }; // how wide, in parts of the painting
const GRAVE_DEEP = 0.86; // a grave taller than this for its width is drawn smaller
function spotOf(i, k) {
  const R = ROOMS[i],
    [u, v] = R.foot;
  if (R.loot && R.loot[k]) return R.loot[k];
  if (k === 'chest') return [u - 0.225, v - 0.072];
  if (k === 'sack') return [u + 0.225, v - 0.076];
  if (k === 'gem') return [u - 0.275, v - 0.004];
  return [u, v + 0.035];
}
const EMPTY = [
  { k: 'chest', open: -9 },
  { k: 'grave', open: -9 }
];
function drawLoot(a, dt) {
  const i = RM.i,
    grave = S['g' + i],
    day = ROOMS[i].day,
    tint = mixc([1, 0.97, 0.93], mul(day, 1 / Math.max(...day)), 0.35),
    things = RM.loot || EMPTY;
  for (const e of things) {
    const at = spotOf(i, e.k),
      p = rp(at[0], at[1]),
      isGrave = e.k === 'grave',
      isOpen = e.open !== undefined,
      t = isOpen ? T - e.open : 0, // seconds since it was touched
      goes = !isGrave && e.k !== 'chest', // taken away whole
      k = goes && isOpen ? clamp(t / 0.5, 0, 1) : 0;
    if (k >= 1) continue;
    const deep = isGrave && grave ? grave.h / (grave.w / 2) : 1,
      s = isGrave ? null : loots.map[e.k === 'chest' && isOpen ? 'chestOpen' : e.k],
      w = LOOT[e.k] * (isGrave ? Math.min(1, Math.sqrt(GRAVE_DEEP / deep)) : 1) * RM.q.b[2] * p[2],
      h = isGrave ? w * deep : s ? (w * s[3]) / s[2] : w,
      jolt = isOpen && !goes ? Math.sin(Math.min(1, t / 0.22) * Math.PI) * 7 * RM.q.k : 0,
      x = p[0],
      y = p[1] - jolt - k * 60 * RM.q.k;
    Object.assign(e, { x, y: y - h / 2, w, h });
    shadowAt(x, p[1], w * (isGrave ? 0.95 : 1.15), 0.6 * a * (1 - k));
    // it waits for a finger
    const calls = RM.loot && !isOpen && screen === 'loot';
    if (calls) glow(x, y - h * 0.45, w * (isGrave ? 0.62 : 0.95), [1, 0.68, 0.28], (e.k === 'gem' ? 0.5 : 0.2) + 0.1 * Math.sin(T * 3.2 + at[0] * 9));
    if (isGrave && grave) quad(grave.C, 0, x, y - h / 2, w, h, 0, isOpen ? 0.502 : 0.001, 0, isOpen ? 0.999 : 0.498, 1, ...tint, a);
    else if (isGrave) spr(life, 'ash', x, y, 168 * RM.q.k, { a, c: [1, 0.92, 0.85] });
    else if (s) spr(loots, e.k === 'chest' && isOpen ? 'chestOpen' : e.k, x, y, h, { a: a * (1 - k), c: tint });
    if (isOpen && t < 0.7) glow(x, y - h * 0.5, w * 0.9, [1, 0.8, 0.45], 0.75 * (1 - t / 0.7));
    // a crystal lies among the room's own ones: a glint tells it from them
    if (calls && e.k === 'gem') {
      const g = Math.max(0, Math.sin(T * 2.4));
      dot(x + w * 0.14, y - h * 0.68, (2.6 + 2 * g) * RM.q.k, [1, 0.97, 0.86], g);
      glow(x + w * 0.14, y - h * 0.68, 26 * RM.q.k, [1, 0.88, 0.6], 0.7 * g);
    }
    if (calls && Math.random() < dt * 3)
      ember(x + rnd(-0.4, 0.4) * w, y - h * rnd(0.3, 0.9), 0, [1, 0.8, 0.4], { scr: 1, vy: rnd(-30, -10), l: rnd(0.5, 1) });
  }
}
// the thing under the finger, or null; a small one is met with a margin
function lootAt(x, y) {
  let best = null,
    bd = 1;
  for (const e of RM.loot || []) {
    if (e.open !== undefined || e.x === undefined) continue;
    const d = Math.max(Math.abs(x - e.x) / Math.max(34, e.w * 0.56), Math.abs(y - e.y) / Math.max(34, e.h * 0.56));
    // the small ones lie before the grave
    const n = e.k === 'grave' ? d : d * 0.7;
    if (d < 1 && n < bd) {
      bd = n;
      best = e;
    }
  }
  return best;
}
const LOOT_SOUND = {
  grave: [
    ['rock_crumble', 0.9],
    ['chest_open_2', 0.8, 0, 0.8, 0.12]
  ],
  chest: [['chest_open', 1]],
  sack: [
    ['pouch_drop', 0.9],
    ['coins_jingle', 0.9, 0, 1, 0.1]
  ],
  gem: [['magic_shimmer', 0.9]]
};
function openLoot(e) {
  e.open = T;
  LOOT_SOUND[e.k].forEach((s) => SND.play(...s));
  const c = e.k === 'gem' ? [0.75, 0.5, 1] : [1, 0.75, 0.35];
  for (let j = 0; j < (e.k === 'grave' ? 34 : 18); j++)
    ember(e.x + rnd(-0.4, 0.4) * e.w, e.y + rnd(-0.2, 0.3) * e.h, 0, c, {
      scr: 1,
      vx: rnd(-90, 90),
      vy: rnd(-260, -60),
      g: 420,
      l: rnd(0.5, 1.1),
      s: rnd(1, 2.6)
    });
  tell('loot', e.k);
}
function drawRoom(dt) {
  const i = RM.i,
    R = ROOMS[i],
    o = S['r' + i],
    b = BOSSES[i - 1];
  if (!o) return;
  const q = (RM.q = roomBox());
  o.box = q.b;
  o.R = 420 * q.k;
  o.h0 = 0;
  RM.t += dt;
  const r = base(),
    m = OMEN[i];
  if (RM.mode === 'meet') {
    if (!RM.done) {
      if (!RM.freeze) RM.p += dt * (hurry ? 6 : 1);
      m.run(r, Math.min(RM.p, m.len), dt);
      while (RM.cued < m.cues.length && m.cues[RM.cued][0] <= RM.p) {
        if (!hurry) cue(m.cues[RM.cued]);
        RM.cued++;
      }
      if (RM.p >= m.len) {
        RM.done = true;
        if (RM.end) RM.end();
      }
    } else if (m.stay) {
      RM.p += dt;
      m.stay(r, RM.p, dt);
    }
  } else if (RM.mode === 'dark') {
    r.amb = R.darkAmb || 0.13;
    r.wake = 0;
    r.torch = 0.28;
    r.sil = 0.97;
    r.eye = 1.5 * blink(i);
    r.rim = 0.7;
    r.sp = 0.6;
  }
  if (RM.mode === 'calm' || RM.gone) r.a = 0;
  // FIGHT: he comes at the camera, the light goes; then only his eyes, until the table is laid
  if (RM.rush > 0) {
    const k = RM.rush;
    r.scale *= 1 + k * 0.9;
    r.dy += k * 150;
    r.shake += k * 0.5;
    r.eye += k * 1.5;
    r.red = Math.max(r.red, k * 0.4);
    r.black = Math.max(r.black, ss(0.72, 1, k));
  }
  if (RM.wait) {
    const k = (RM.wait = Math.min(1.5, RM.wait + dt)) - 1;
    r.black = 1 - ss(0, 0.35, k);
    r.scale = 1.3 + k * 0.1;
    r.dy = 70;
    r.shake = 0;
    r.red = 0;
    r.amb = 0.045;
    r.lamp = 0.2;
    r.torch = 0;
    r.wake = 0;
    r.sil = 1;
    r.rim = 0.5;
    r.eye = 2.4 * blink(i);
  }
  RM.hit = Math.max(0, RM.hit - dt * 3.4);
  r.hit = RM.hit * 0.8;
  r.shake += RM.hit * 0.7;
  r.dx += RM.hit * 16;
  r.burn = Math.max(r.burn, RM.burn);
  RM.sw = Math.max(0, RM.sw - dt * 10);
  r.sway += RM.sw;
  RM.slash = Math.max(0, RM.slash - dt * 3);
  if (RM.slash > 0) r.slash = [...RM.sl, RM.slash];
  r.red = RM.red || r.red;
  RM.lx += ((ptr.on ? ptr.x / VW - 0.5 : 0) - RM.lx) * Math.min(1, dt * 3);
  RM.ly += ((ptr.on ? ptr.y / VH - 0.5 : 0) - RM.ly) * Math.min(1, dt * 3);
  ptr.k += ((ptr.on ? 1 : 0) - ptr.k) * Math.min(1, dt * 6);
  const go = still ? 1 : ss(0, 2.4, RM.t * (hurry ? 4 : 1)),
    sq = r.shake * r.shake * 26,
    bob = (1 - go) * Math.sin(RM.t * 7.5) * 5;
  RM.H = 900 * (1 + 0.26 * (1 - go));
  const sw = still ? 0 : 1;
  RM.cx = (Math.sin(T * 0.37) * 9 * sw + RM.lx * 46) * q.k + (nz(T * 33) - 0.5) * sq;
  RM.cy = (Math.cos(T * 0.29) * 5 * sw + RM.ly * 26) * q.k + bob + (nz(T * 39 + 5) - 0.5) * sq;
  const B = q.b,
    C = [RM.cx, RM.cy, RM.H],
    L = [],
    hR = o.R,
    tc = W.touch;
  (AUTO['r' + i] || []).forEach((l, j) => {
    const x = B[0] + l[0] * B[2],
      y = B[1] + l[1] * B[3];
    const id =
      R.order === 1
        ? 1 - l[2] * 1.6
        : R.order === 2
          ? wrap(Math.atan2(y - (B[1] + R.ring[1] * B[3]), x - (B[0] + R.ring[0] * B[2])) / 6.2832 + 0.75)
          : nz(j * 7.7 + i);
    const on = ss(id, id + 0.1, r.wake * 1.12);
    if (on > 0.01)
      L.push({
        x,
        y,
        h: (l[2] - 0.5) * hR + 20,
        r: clamp(130 + l[3] * B[2] * 3.4, 140, 340) * q.k,
        c: [l[4], l[5], l[6]],
        i: on * r.lamp * (0.85 + 0.4 * nz(T * 7 + j * 31)),
        fire: 1
      });
  });
  (R.more || []).forEach((l, j) =>
    L.push({
      x: B[0] + l[0] * B[2],
      y: B[1] + l[1] * B[3],
      h: (l[2] - 0.5) * hR + 30,
      r: l[3] * q.k,
      c: l[4],
      i: l[5] * mix(0.22, 1, clamp(r.wake, 0, 1)) * r.lamp * (1 - l[6] * 0.35 + l[6] * 0.35 * Math.sin(T * 1.7 + j * 2))
    })
  );
  r.more.forEach((l) => L.push(l));
  const w = [mix(Math.sin(T * 0.5) * 26, ptr.x - VW / 2 + RM.cx, ptr.k), mix(B[3] * 0.2, ptr.y - FLAME - VH / 2 + RM.cy, ptr.k)],
    fl = 0.88 + 0.2 * nz(T * 9),
    tl = mixc(R.torch, W.touchIn || R.torch, ptr.k);
  torch = { x: w[0], y: w[1], h: mix(170, 120, ptr.k) * q.k, r: mix(620, 520, ptr.k) * q.k, c: mul(tl, r.torch * fl * mix(0.72, 1.05, ptr.k)) };
  clear(0, 0, 0);
  const amb = R.day.map((v) => v * r.amb);
  relief(o, {
    cam: C,
    rest: [0, 0, 900, 1],
    amb,
    lights: L.sort((a, c) => c.i * c.r - a.i * a.r),
    torch: r.torch > 0.01 ? torch : null,
    touch: tc.em.map((v) => v * ptr.k),
    sh: 14,
    wake: r.wake,
    sway: r.sway,
    mist: r.mist,
    fogC: R.fogC || mul(R.day, 0.1),
    order: R.order,
    ring: R.ring ? [B[0] + R.ring[0] * B[2], B[1] + R.ring[1] * B[3]] : [0, 0],
    boil: r.boil,
    soft: q.soft
  });
  if (R.draw) R.draw(r, dt);
  const f = rp(r.u === null ? R.foot[0] : r.u, r.v === null ? R.foot[1] : r.v),
    k = f[2],
    fd = depAt(o, R.foot[0], r.v === null ? R.foot[1] : r.v),
    bob2 = b.float ? Math.sin(T * 1.15) * 9 * b.float : 0,
    S0 = R.size * q.k,
    E = b.ext || [0, 1],
    fit = Math.min(1, (VW - 12) / ((E[1] - E[0]) * S0)),
    x0 = VW / 2 + (R.foot[0] - 0.5) * B[2],
    push = clamp(0, 6 - x0 - (E[0] - 0.5) * S0 * fit, VW - 6 - x0 - (E[1] - 0.5) * S0 * fit),
    sz = S0 * fit * k * r.scale,
    bx = f[0] + r.dx * q.k + push * r.scale,
    by = f[1] + (r.dy + bob2) * q.k + sole(b, sz);
  RM.at = [bx, by, sz];
  if (r.a > 0.01 && b.ext)
    underfoot(
      b,
      bx,
      f[1] - 2,
      sz,
      (b.float ? 0.35 : 0.46) * r.a * (r.dy < -60 ? 0.4 : 1),
      r.pieces ? 0 : r.a * (1 - r.burn) * (1 - ss(6, 60, -r.dy))
    );
  r.back.forEach((e) => e());
  if (RM.mode === 'calm' || RM.ash) {
    const a = RM.mode === 'calm' ? 1 : RM.ash;
    drawLoot(a, dt);
  }
  if (r.a > 0.01 && b.C) {
    flush();
    const kk = F / (RM.H - f[3]),
      li = r.lit * (1 - r.sil * 0.2),
      lt = [0, 1, 2].map((e) => Math.min(1.25, (R.day[e] * (0.24 + r.amb * 0.9) + R.torch[e] * 0.22 * r.torch) * li));
    if (r.key)
      r.key.forEach((v, e) => {
        lt[e] = v;
      });
    boss(b, bx, by, sz, {
      light: lt,
      sil: r.sil,
      silC: W.silC,
      a: r.a,
      burn: r.burn,
      hit: r.hit,
      ghost: r.ghost,
      eye: eyeCol(i).map((v) => v * r.eye * (b.glow === undefined ? 1 : b.glow)),
      rim: R.rim.map((v) => v * r.rim * mix(0.55, 1, r.sil) * mix(0.5, 1, clamp(r.wake, 0, 1))),
      rimD: [0.007 * Math.sin(T * 0.4), -0.013],
      sp: r.sp,
      pieces: r.pieces,
      burnC: r.burnC || R.burnC,
      gy: r.gy ? f[1] + 6 * q.k : 0,
      gc: r.gc || undefined,
      occ: r.open
        ? null
        : { D: o.D, d: fd + 0.015, m: [-VW / 2 + RM.cx * kk - B[0] * k, -VH / 2 + RM.cy * kk - B[1] * k, 1 / (k * B[2]), 1 / (k * B[3])] }
    });
  }
  r.front.forEach((e) => e());
  for (const l of L) {
    const x = rp((l.x - B[0]) / B[2], (l.y - B[1]) / B[3], l.h);
    glow(x[0], x[1], l.r * (l.fire ? 0.5 : 0.62), l.c, l.i * (l.fire ? 0.24 : 0.12));
    if (l.fire && Math.random() < dt * 0.9) ember(x[0], x[1], 0, l.c, { scr: 1 });
  }
  if (ptr.k > 0.05 && tc.halo) glow(ptr.x, ptr.y - FLAME, 96 * ptr.k, tc.halo, 0.2 * ptr.k * fl);
  sparksDraw(true);
  if (R.air || W.airIn) weather(R.air || W.airIn, RM.cx, RM.cy, (0.4 + r.amb) * r.weather);
  drawTorch(dt);
  const G = W.lookIn || W.look,
    D = RM.mode === 'dark';
  post({
    vig: G.vigIn === undefined ? 0.62 : G.vigIn,
    black: Math.max(blackout, r.black, still ? 0 : 1 - ss(0.05, 0.9, RM.t)),
    flash: r.flash,
    waves: r.waves,
    slash: r.slash,
    red: r.red,
    sat: D ? 0.7 : r.sat,
    lift: G.lift,
    gain: G.gain,
    lid: r.lid,
    frost: Math.max(r.frost, G.frost || 0),
    heat: Math.max(r.heat, G.heat || 0),
    ray: r.ray ? [r.ray[0] * VW, r.ray[1] * VH, r.ray[2] * clamp(r.wake, 0.15, 1), r.ray[3]] : null,
    rayC: r.rayC,
    rot: r.turn
  });
}
