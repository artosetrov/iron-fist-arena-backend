// The order of events on the stage. Words, buttons and everything that counts (stamina, health, rewards, progress) belong to
// the app: LivingDungeonView.swift shows them when this file tells it which screen it is, and calls the functions marked "app:" below.
//
// Screens: film (a scene, a tap skips it) · map <how many are slain> · card <place> (a slain or a closed place, and in a free dungeon one that waits) · meet <n> (he stands before you, FIGHT)
//          loot <n> (he is dead: his grave and what lies behind it wait for a finger) · calm <n> (the room of a slain one) · dark <n> (a look into a closed room) · clash (FIGHT pressed) · fall (he burns) · won · lost
'use strict';
let firstWin = true,
  screen = '',
  line0 = '',
  ready = false,
  streamT = 0;
const seenHosts = new Set();
const tell = (name, text = '', n = 0) => NATIVE.tell(name, text, n);
const ui = (name, n = 0) => {
  screen = name;
  tell('screen', name, n);
};
const say = (t, ms = 3600) => {
  if (t) tell('say', t, ms);
};
const powerOf = (n) => 0.3 + n * 0.075;

// how far the ways are laid: to the next boss, or everywhere
function lay() {
  openW = woken = free ? 10 : cur();
  for (let i = 0; i < 11; i++) wk[i] = i <= woken ? 1 : 0;
}

// ---------- app: a dungeon opens. o: {id, won, free, slain, still, film, quick, line, data, common, finds}
// Without a picture it cannot open: the app has to hear of it, or the player stands before a black screen for good.
async function start(o) {
  try {
    await begin(o);
  } catch (e) {
    console.error(e);
    if (!ready) tell('broken');
  }
}
async function begin(o) {
  const id = (WID = o.id),
    w = WORLDS[id],
    D = JSON.parse(o.data),
    C = JSON.parse(o.common);
  still = !!o.still;
  line0 = o.line || '';
  W = { ...DEF, ...w, touch: { ...DEF.touch, ...w.touch }, birth: { ...DEF.birth, ...w.birth } };
  [WW, WH] = D.size;
  GEO = D.geo;
  AUTO = D.auto;
  PACK = D.pack;
  ({ bosses: BOSSES, places: PLACES, way: WAY, rooms: ROOMS, omen: OMEN } = w);
  W.back = [...W.abyss.box, W.abyss.h0];
  ORDER = W.order || [...Array(11).keys()].sort((a, b) => (GEO['c' + a][5] || 0) - (GEO['c' + b][5] || 0) || GEO['c' + a][1] - GEO['c' + b][1]);
  SUP = Object.keys(GEO).filter((k) => k[0] === 's');
  life.map = C.life;
  [life.w, life.h] = C.life._;
  own.map = D.life || {};
  [own.w, own.h] = D.life ? D.life._ : [1, 1];
  loots.map = C.loot;
  [loots.w, loots.h] = C.loot._;
  light.map = C.light;
  [light.w, light.h] = C.light._;
  SPOTS = D.finds;
  hide(o.finds);
  fgs.map = D.fg || {};
  [fgs.w, fgs.h] = D.fg ? D.fg._ : [1, 1];
  free = !!o.free;
  fallen = new Set(free ? o.slain || [] : []);
  won = free ? fallen.size : clamp(o.won || 0, 0, 10);
  here = alive();
  firstWin = won === 0;
  lampsOf();
  seedLife();
  standHero(cur());
  power = powerT = powerOf(won);
  lv.fill(0.1);
  lay();
  Object.assign(cam, home(0));
  SND.open(W.loops || []);
  if (W.setup) W.setup();
  // the story of the place, for the cards of the app
  tell(
    'world',
    JSON.stringify({
      places: BOSSES.map((b) => ({ name: b.place, lore: b.lore })),
      bridges: W.bridge.slice(1),
      rises: W.rises || 'rises',
      rest: W.rest || '',
      deeper: W.deeper,
      last: W.last,
      quiet: W.quiet,
      hello: W.hello
    })
  );
  const list = [
      'abyss',
      ...(W.layers || []),
      ...ORDER.map((n) => 'c' + n),
      ...Array.from({ length: free ? 10 : Math.min(10, cur() + 1) }, (_, i) => 'w' + (i + 1))
    ].filter((k) => k === 'abyss' || (W.layers || []).includes(k) || GEO[k]),
    sheet = async (at, kind, name) => {
      const p = await ask(kind, name);
      at.t = p.C;
      at.w = at.w || p.w;
      at.h = at.h || p.h;
    };
  const got = await Promise.all([
    sheet(life, 'shared', 'life'),
    sheet(loots, 'shared', 'loot'),
    sheet(light, 'shared', 'light'),
    ...Object.entries(heroS).map(async ([view, at]) => {
      await sheet(at, 'shared', view === 'front' ? 'hero' : 'hero-' + view);
      at.map.hero = [0, 0, at.w, at.h];
    }),
    D.life ? sheet(own, 'picture', 'life') : 1,
    D.fg ? sheet(fgs, 'picture', 'fg') : 1,
    ...list.map(need),
    ...Object.entries(W.pics || {}).map(async ([k, f]) => {
      const p = await ask('picture', f.replace(/\.\w+$/, ''));
      PIC[k] = { t: p.C, w: p.w, h: p.h };
      return 1;
    })
  ]);
  if (got.includes(null)) {
    tell('broken');
    return;
  }
  ready = true;
  tell('ready');
  arrive(o.film && !still && !free);
  const i = cur();
  await sharpen(i);
  for (const k of ['b' + i, 'r' + i, 'b' + Math.min(10, i + 1), ...Object.keys(GEO).filter((e) => e[0] === 's' || e[0] === 'w')]) {
    if (S[k]) continue;
    await need(k);
    await breathe(40);
  }
  NATIVE.tidy();
}

// ---------- the first look at a dungeon is a film; after that the player is simply there
function arrive(film) {
  view = 'map';
  busy = true;
  blackout = 1;
  ui('film');
  SND.play('torch_ignite', 0.8);
  scene(async (w) => {
    if (!film) {
      const h = won >= 10 ? whole() : home(cur());
      Object.assign(cam, h, { z: h.z * (won >= 10 ? 1.2 : 0.8) });
      limit();
      tween(700, (k) => {
        blackout = 1 - k;
      });
      await w(fly(h, 1300));
      return;
    }
    if (W.intro) {
      await W.intro(w);
      return;
    }
    Object.assign(cam, whole());
    limit();
    const old = powerT;
    powerT = power = 0;
    tween(1500, (k) => {
      blackout = 1 - k;
    });
    await w(pause(900));
    SND.play('thunder_rumble', 0.5);
    SND.heart(0.5);
    powerT = old + 0.25;
    await w(pause(W.face ? 500 : 1300));
    if (W.face) {
      await w(fly(W.face(), 1900));
      await w(pause(700));
    }
    const d = home(0);
    await w(fly({ ...d, y: d.y - 60, z: ZH() * 0.92 }, 2300));
    SND.play('dungeon_gate_close', 0.5);
    SND.heart(0.12);
    powerT = old;
    await w(pause(350));
    await w(runWay(0, cur()));
    await w(fly(home(cur()), 900));
  }).then((ok) => {
    if (!ok || !W) return;
    blackout = 0;
    powerT = won >= 10 ? 1.5 : powerOf(won);
    settle();
    if (film)
      setTimeout(() => {
        if (view === 'map' && !busy) say(W.hello, 4200);
      }, 900);
  });
}
// the camera runs down the way to the place where the hero waits
function runWay(a, b) {
  let P = wayPts(a, 'in').concat(wayPts(a, 's'));
  for (let i = a; i < b; i++) P = P.concat(wayPts(i, 'out'), (W.via && W.via[i + 1]) || [], wayPts(i + 1, 'in'), wayPts(i + 1, 's'));
  const L = lengthOf(P),
    c0 = { ...cam },
    z0 = cam.z;
  flight = null;
  return tween(
    1100 + 640 * (b - a),
    (k) => {
      const q = pointOn(P, L * k),
        e = ss(0, 0.12, k);
      cam.x = mix(c0.x, q[0], e);
      cam.y = mix(c0.y, q[1] - 40, e);
      cam.h += (planeAt(cam.x, cam.y) - cam.h) * 0.2;
      cam.z = z0 * (1 - 0.16 * Math.sin(k * Math.PI));
      limit();
    },
    (k) => (k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2)
  );
}
function settle() {
  busy = false;
  view = 'map';
  focus = 0;
  sel = 0;
  const h = home(cur());
  if (won >= 10) {
    Object.assign(cam, whole());
    limit();
  } else if (Math.hypot(cam.x - h.x, cam.y - h.y) > 700 || cam.z < ZH() * 0.5) Object.assign(cam, h);
  standHero(cur());
  tell('here', '', cur());
  ui('map', won);
  SND.mood(0);
  SND.place(OMEN[cur()].amb, 0.32);
  SND.heart((cur() > 7 ? 0.35 : 0.1) * W.beat);
}

// ---------- map
function placeAt(sx, sy) {
  let best = -1,
    bd = 1;
  for (let i = 0; i < 11; i++) {
    if (vis(i) < 0.5) continue;
    const q = GEO['c' + i],
      p = proj(q[0] + q[2] / 2, q[1] + q[3] * 0.48, baseOf(i)),
      d = Math.hypot((sx - p[0]) / (q[2] * 0.45 * p[2]), (sy - p[1]) / (q[3] * 0.42 * p[2]));
    if (d < bd) {
      bd = d;
      best = i;
    }
  }
  return best;
}
function choose(i) {
  if (i < 0) {
    closeCard();
    return;
  }
  SND.play('ui_tap', 0.7);
  if (i === 0) {
    closeCard();
    fly(home(0), 800);
    say(line0, 4200);
    return;
  }
  if (i === cur() && won < 10) {
    closeCard();
    meet(i);
    return;
  }
  show(i);
}
// app: his portrait in the row at the top: his card, also when the hero stands before him
function look(i) {
  if (busy || !ready || view !== 'map') return;
  SND.play('ui_tap', 0.7);
  show(i);
}
function show(i) {
  sel = i;
  focus = 1;
  const slain = isSlain(i),
    h = home(i);
  fly({ ...h, y: h.y + (VH * 0.1) / h.z }, 850);
  ui('card', i);
  SND.place(OMEN[i].amb, slain ? 0.15 : 0.5);
  if (!slain) SND.play('creature_growl', 0.35, 0, 0.7 + i * 0.03);
}
// app: the card's X
function closeCard() {
  if (screen !== 'card') return;
  sel = 0;
  focus = 0;
  ui('map', won);
  SND.place(OMEN[cur()].amb, 0.32);
}
// app: the map button: the whole world, and back to the hero
function world() {
  if (busy || view !== 'map') return;
  SND.play('ui_tap', 0.7);
  closeCard();
  if (cam.z > ZH() * 0.5) fly(whole(), 1300);
  else fly(home(cur()), 1300);
}
// app: the card's button
function visit() {
  const i = sel;
  if (i) meet(i, isSlain(i) ? 'calm' : free || i === cur() ? 'meet' : 'dark');
}
// app: the big button of the map
function go() {
  if (busy || view !== 'map') return;
  if (won < 10) {
    SND.play('ui_tap', 0.8);
    closeCard();
    meet(cur());
  } else {
    SND.play('gong_hit', 1);
    say(W.listen || 'It is listening too.');
  }
}

// ---------- into the room
const WARM = [
  'dungeon_boss_appear',
  'dungeon_boss_appear_2',
  'creature_growl',
  'creature_growl_2',
  'creature_growl_3',
  'boss_land',
  'swing_whoosh',
  'swing_whoosh_2',
  'hit_critical',
  'combat_death',
  'finale_burst'
];
function meet(i, mode = 'meet') {
  if (busy) return;
  busy = true;
  const foot = footOf(i);
  ui('film');
  sel = i;
  focus = 1;
  SND.play('ui_tap_heavy', 0.8);
  if (mode === 'meet') SND.mood(1, 0.8);
  SND.place(OMEN[i].amb, mode === 'meet' ? 0.95 : 0.5, 0.5);
  SND.warm(
    WARM.concat(
      OMEN[i].cues.filter((c) => typeof c[1] === 'string').map((c) => c[1]),
      OMEN[i].warm || []
    )
  );
  scene(async (w) => {
    [0, 330, 640].forEach((d, k) => setTimeout(() => SND.play('footstep_stone' + ['', '_2', '_3'][k], 0.8), d));
    const down = fly({ x: foot[0], y: foot[1] - 60, z: ZH() * 1.7, h: baseOf(i) }, 950, (k) => k * k);
    tween(900, (k) => {
      blackout = k * k * k;
    });
    const grave = need('g' + i),
      both = Promise.all([need('r' + i), need('b' + i), mode === 'calm' ? grave : 1]);
    await w(down);
    await w(both);
    if (!S['r' + i]) throw new Error('room');
    dropRooms(['r' + i, 'g' + i, 'r' + Math.min(10, i + 1)]);
    openRoom(i, mode);
    // picked on the map: the hero has walked over to him
    if (free && mode === 'meet') {
      standHero((here = i));
      tell('here', '', i);
    }
    view = 'room';
    blackout = 0;
    if (mode !== 'meet') {
      await w(pause(700));
      ui(mode, i);
      return;
    }
    // he has burst in once: the next time only the end of it
    if (seenHosts.has(i)) {
      RM.p = Math.max(0, OMEN[i].len - 1.5);
      RM.cued = OMEN[i].cues.filter((c) => c[0] < RM.p).length;
    }
    seenHosts.add(i);
    await w(
      new Promise((ok) => {
        RM.end = ok;
      })
    );
    ui('meet', i);
    SND.play('stamp_slam', 0.8);
    SND.place(OMEN[i].amb, 0.3);
    need('r' + Math.min(10, i + 1));
  }).then((ok) => {
    if (!ok) return;
    busy = false;
    if (screen !== 'film') return;
    // the room did not open: back to the map, the way in is still there
    blackout = 0;
    settle();
  });
}
// app: back from a room to the map
function back() {
  if (busy || view !== 'room') return;
  busy = true;
  SND.play('ui_tap', 0.7);
  ui('film');
  const i = RM.i;
  scene(async (w) => {
    await w(
      tween(380, (k) => {
        blackout = k;
      })
    );
    view = 'map';
    Object.assign(cam, home(i));
    cam.z *= 1.25;
    limit();
    fly(home(i), 900);
    await w(
      tween(500, (k) => {
        blackout = 1 - k;
      })
    );
  }).then((ok) => {
    if (!ok) return;
    blackout = 0;
    settle();
  });
}

// ---------- the fight itself is on the dice table, another screen of the app
// app: FIGHT. He comes at you; then only his eyes are left in the dark until the table is laid ('struck')
function strike() {
  if (busy || view !== 'room') return;
  busy = true;
  ui('clash');
  SND.play('ui_tap_heavy', 1);
  SND.play('creature_growl', 0.9, 0, 0.8);
  SND.play('swing_whoosh', 0.9, 0, 0.7, 0.22);
  scene(async (w) => {
    await w(
      tween(
        620,
        (k) => {
          RM.rush = k;
        },
        (k) => k * k
      )
    );
    SND.play('boss_land', 1);
    RM.wait = 1;
    SND.breath(0, 0.2);
    SND.place('', 0, 0.3);
    tell('struck');
  }).then((ok) => {
    if (ok) busy = false;
  });
}
// app: the table could not be laid, or the player came back without a result
function stay() {
  if (view !== 'room') return;
  seq++;
  busy = false;
  RM.wait = 0;
  RM.burn = 0;
  SND.breath(1, 0.6);
  SND.mood(1, 0.6);
  SND.place(OMEN[RM.i].amb, 0.3);
  const from = RM.rush || 0;
  tween(420, (k) => {
    RM.rush = from * (1 - k);
  });
  ui('meet', RM.i);
}
// app: the fight is over and he won it
function lost() {
  if (view !== 'room') return;
  busy = false;
  RM.wait = 0;
  RM.rush = 0;
  blackout = 0;
  SND.breath(1, 1.2);
  SND.mood(0.6, 1.2);
  ui('lost', RM.i);
}
// app: the fight is over and he is dead: he burns down in his own room to his grave. things: what waits there for a finger,
// of grave, chest, sack, gem; without them the app shows the reward at once
function fell(things) {
  if (view !== 'room') return;
  const i = RM.i,
    list = ['chest', 'sack', 'grave', 'gem'].filter((k) => things && things.includes(k)),
    after = list.length ? 'loot' : 'won',
    ash = ROOMS[i].burnC || [1, 0.5, 0.16],
    top = Math.max(...ash);
  busy = true;
  RM.wait = 0;
  RM.rush = 0;
  RM.burn = 0;
  RM.ash = 0;
  RM.gone = false;
  RM.loot = list.length ? list.map((k) => ({ k })) : null;
  ui('fall', i);
  scene(async (w) => {
    blackout = 1;
    RM.hit = 1;
    RM.sw = 12;
    tween(260, (k) => {
      blackout = 1 - k;
    });
    SND.play('combat_death', 1);
    SND.play('finale_burst', 0.8, 0, 1, 0.15);
    SND.breath(1, 1.5);
    SND.mood(0, 1.5);
    await w(
      tween(
        1700,
        (k) => {
          RM.burn = k;
          RM.ash = ss(0.5, 1, k);
          if (Math.random() < 0.85)
            for (let j = 0; j < 3; j++)
              ember(RM.at[0] + rnd(-0.34, 0.34) * RM.at[2], RM.at[1] - RM.at[2] * mix(0.95, 0.1, k) + rnd(-20, 20), 0, mul(ash, 1 / top), {
                scr: 1,
                vx: rnd(-30, 30),
                vy: rnd(-150, -40),
                l: rnd(0.8, 1.9),
                s: rnd(1, 2.6)
              });
        },
        (k) => k
      )
    );
    RM.gone = true;
    RM.burn = 0;
    SND.hush(OMEN[i].amb, 0.6);
    SND.breath(0.3, 0.8); // the fanfare of the reward is heard over it
    ui(after, i);
  }).then((ok) => {
    if (!ok) return;
    busy = false;
    // whatever happened to his fall, the reward is due
    if (screen === 'fall') ui(after, i);
  });
}

// ---------- after a win: what is left of him goes down, the next way is born, the hero moves on
async function tribute(w, i, last) {
  const f = footOf(i),
    h0 = baseOf(i),
    to = W.sinkTo,
    eye = [W.abyss.box[0] + to[0] * W.abyss.box[2], W.abyss.box[1] + to[1] * W.abyss.box[3]],
    deep = to[2] === undefined ? W.abyss.h0 + 40 : to[2];
  const a = { x: f[0], y: f[1] - 60, h: h0 + 60 };
  soul = { ...a, a: 0, s: 1 };
  SND.play('magic_shimmer', 0.7, 0, 0.7);
  await w(
    tween(900, (k) => {
      soul.a = k;
      soul.y = a.y - 60 * k;
    })
  );
  const s0 = { ...soul };
  if (firstWin || last) {
    firstWin = false;
    fly({ x: mix(eye[0], WW / 2, 0.2), y: eye[1], z: ZH() * (to[3] || 0.62), h: 0 }, 2300, (k) => k * k * (3 - 2 * k));
    await w(
      tween(
        2350,
        (k) => {
          soul.x = mix(s0.x, eye[0], k);
          soul.y = mix(s0.y, eye[1], k);
          soul.h = mix(s0.h, deep, Math.pow(k, 0.8));
          soul.s = 1 + k * 1.6;
        },
        (k) => k * k
      )
    );
    soul = null;
    powerT = last ? 1.5 : powerOf(won);
    power = powerT + 0.9;
    SND.play('thunder_rumble_2', 1);
    SND.play('thunder_rumble', 0.8);
    SND.heart(0.9);
    tween(900, (k) => {
      shake = 0.55 * (1 - k);
    });
    say(last ? W.lastLine : W.firstLine, 3400);
    await w(pause(last ? 3200 : 1700));
  } else {
    await w(
      tween(
        900,
        (k) => {
          soul.h = mix(s0.h, h0 - 900, k);
          soul.a = 1 - k * 0.6;
          soul.x = mix(s0.x, eye[0], k * 0.3);
        },
        (k) => k * k
      )
    );
    soul = null;
    powerT = powerOf(won);
    power = powerT + 0.5;
    SND.play('thunder_rumble', 0.5);
  }
}
async function bear(w, n) {
  const B = W.birth,
    c = centre('w' + n),
    q = GEO['w' + n];
  await w(fly({ x: c[0], y: c[1], z: ZH() * 1.05, h: q[5] || planeAt(c[0], c[1]) }, 1100));
  opening = { i: n, k: 0 };
  say(W.bridge[n], 2200);
  const hb = planeAt(c[0], c[1]);
  for (let k = 0; k < 7; k++)
    setTimeout(
      () => {
        if (opening) SND.play(B.snd[(k + n) % B.snd.length], 0.5, k % 2 ? 0.4 : -0.4, 0.9 + k * 0.04);
      },
      120 + (k * B.ms) / 9
    );
  await w(
    tween(
      B.ms,
      (k) => {
        if (!opening) return;
        opening.k = k;
        if (B.each) B.each(k, n, q);
        else if (Math.random() < 0.5) ember(q[0] + rnd(q[2]), q[1] + rnd(q[3]), hb, B.dust || [0.6, 0.6, 0.65], { vy: rnd(-30, 10), l: 0.9 });
      },
      (k) => k
    )
  );
  openW = n;
  opening = null;
  SND.play(B.end || 'dungeon_gate_close', 0.8);
  tween(300, (k) => {
    shake = 0.35 * (1 - k);
  });
}
async function travel(w, i, n) {
  const P = trail(i, n),
    L = lengthOf(P);
  hero.walk = W.travel === 'walk' ? 1 : 2;
  const c0 = { ...cam };
  flight = null;
  let st = 0;
  if (W.depart) await W.depart(w, i, n);
  await w(
    tween(
      L * W.pace,
      (k) => {
        const p = pointOn(P, L * k);
        hero.x = p[0];
        hero.y = p[1];
        if (Math.abs(p[2]) > 2) hero.dir = p[2] > 0 ? 1 : -1;
        const e = ss(0, 0.3, k);
        cam.x = mix(c0.x, p[0], e);
        cam.y = mix(c0.y, p[1] - 30, e);
        cam.h += (planeAt(cam.x, cam.y) - cam.h) * 0.12;
        limit();
        if (W.riding) W.riding(k, p, L);
        if (hero.walk === 1 && T - st > 0.34) {
          st = T;
          SND.play('footstep_stone' + ['', '_2', '_3'][Math.floor(rnd(3))], 0.5, 0, rnd(0.9, 1.1));
        }
        if (k > 0.62 && woken < n) {
          woken = n;
          SND.play('torch_ignite', 0.8);
          SND.play('creature_growl', 0.6, 0, 0.8);
        }
      },
      (k) => (k < 0.15 ? (k * k) / 0.255 : k > 0.85 ? 1 - ((1 - k) * (1 - k)) / 0.255 : (k - 0.075) / 0.85)
    )
  );
  hero.walk = 0;
  hero.lean = 0;
  woken = n;
  if (W.arrive) await W.arrive(w, n);
  await w(fly(home(n), 700));
}
// app: the victory card is closed
function deeper() {
  if (busy || view !== 'room') return;
  busy = true;
  const i = RM.i;
  if (free) fallen.add(i);
  const last = free ? fallen.size > 9 : i === 10;
  SND.breath(1, 1.5);
  ui('film');
  SND.play('ui_tap_heavy', 0.9);
  scene(async (w) => {
    await w(
      tween(420, (k) => {
        blackout = k;
      })
    );
    view = 'map';
    RM.ash = 0;
    RM.gone = false;
    RM.loot = null;
    won = free ? fallen.size : Math.max(won, i);
    woken = Math.max(woken, i);
    standHero(i);
    focus = 0;
    sel = 0;
    const h = home(i);
    Object.assign(cam, { ...h, z: h.z * 1.2 });
    limit();
    tween(600, (k) => {
      blackout = 1 - k;
    });
    fly(h, 1200);
    if (W.bed) SND.place(W.bed, 0.5);
    await w((W.tribute || tribute)(w, i, last));
    if (last) {
      if (W.finale) await w(W.finale(w));
      else {
        await w(fly(whole(), 3200));
        await w(pause(1500));
      }
      return;
    }
    if (free) {
      // no way to lay: on to the next one alive
      const n = alive(i);
      need('b' + n);
      await w(
        tween(350, (k) => {
          hero.a = 1 - k;
        })
      );
      standHero((here = n));
      hero.a = 0;
      fly(home(n), 1500);
      await w(pause(1100));
      await w(
        tween(400, (k) => {
          hero.a = k;
        })
      );
      return;
    }
    const n = i + 1;
    need('b' + n);
    need('w' + n);
    need('c' + n);
    await w((W.bear || bear)(w, n));
    await w((W.travelBy || travel)(w, i, n));
  }).then((ok) => {
    if (!ok || !W) return;
    opening = null;
    soul = null;
    openW = free ? 10 : Math.max(openW, Math.min(10, won + 1));
    woken = free ? 10 : cur();
    if (free) here = alive(i);
    hero.walk = 0;
    hero.h = undefined;
    hero.a = 1;
    blackout = 0;
    shake = 0;
    powerT = won === 10 ? 1.5 : powerOf(won);
    settle();
    if (last) tell('cleared');
  });
}
// app: the server knows a different number of slain ones (another phone), or the shortcut of a debug build
// list: who is slain in a free dungeon
function jump(n, list) {
  if (busy || !ready) return;
  const k = list ? list.length : clamp(n, 0, 10);
  if (k === won && !!list === free && (list || []).every((i) => fallen.has(i)) && view === 'map') return;
  free = !!list;
  fallen = new Set(list || []);
  won = k;
  if (isSlain(here)) here = alive(here);
  lay();
  powerT = won === 10 ? 1.5 : powerOf(won);
  ['b', 'r', 'c', 'w'].forEach((e) => need(e + cur()));
  if (W.jumped) W.jumped(cur());
  view = 'map';
  settle();
  if (won < 10) fly(home(cur()), 900);
}

// app: a thing in the room by its name (VoiceOver has no finger on the picture)
function take(k) {
  const e = screen === 'loot' && RM.loot && RM.loot.find((l) => l.k === k && l.open === undefined);
  if (e) openLoot(e);
}
// app: a dungeon wakes. The camera runs back from the last slain one to the first and everyone stands up behind it. From now on it is free
function wake() {
  if (busy || !ready || view !== 'map' || (won < 10 && !(free && won))) return;
  closeCard();
  busy = true;
  const list = [10, 9, 8, 7, 6, 5, 4, 3, 2, 1].filter(isSlain);
  fallen = new Set(list);
  free = true;
  here = 1;
  lay();
  sel = focus = 0;
  ui('film');
  for (const i of list) need('b' + i);
  SND.play('gong_hit', 1);
  scene(async (w) => {
    await w(fly(whole(), 900));
    standHero(1);
    power = 2.2;
    powerT = 1.5;
    SND.mood(1, 0.8);
    SND.play('thunder_rumble_2', 1);
    SND.heart(0.9);
    tween(900, (k) => {
      shake = 0.6 * (1 - k);
    });
    await w(pause(700));
    for (const i of list) {
      const h = home(i),
        f = footOf(i),
        c = eyeCol(i);
      await w(fly({ ...h, z: h.z * 0.8 }, i === list[0] ? 800 : 380));
      await w(need('b' + i));
      fallen.delete(i);
      won = fallen.size;
      SND.play(i % 3 ? 'creature_growl' + ['', '_2'][i % 2] : 'dungeon_boss_appear', 0.55, 0, 0.75 + i * 0.03);
      SND.play('rock_crumble', 0.4);
      for (let j = 0; j < 26; j++)
        ember(f[0] + rnd(-60, 60), f[1] - rnd(0, 90), heightIn(i, ...PLACES[i].foot), c, {
          vx: rnd(-20, 20),
          vy: rnd(-140, -40),
          l: rnd(0.6, 1.4),
          s: rnd(1, 2.6)
        });
      await w(pause(i === 1 ? 700 : 170));
    }
    await w(fly(home(1), 600));
  }).then((ok) => {
    if (!ok || !W) return;
    fallen.clear();
    won = 0;
    here = 1;
    lay();
    shake = 0;
    blackout = 0;
    powerT = powerOf(0);
    if (W.jumped) W.jumped(cur());
    settle();
  });
}

// ---------- touch. app: kind 0 down, 1 move, 2 up, 3 taken away; t in ms
const pts = new Map();
let moved = 0,
  pinch = 0,
  lastMove = 0,
  downT = 0;
function touch(kind, id, x, y, t) {
  const n = { x, y, t };
  if (kind === 0) {
    pts.set(id, n);
    if (pts.size === 1) {
      moved = 0;
      downT = t;
      vel.x = vel.y = 0;
      ptr.on = true;
      ptr.x = x;
      ptr.y = y;
    }
    pinch = 0;
    return;
  }
  const o = pts.get(id);
  if (!o) return;
  if (kind > 1) {
    pts.delete(id);
    pinch = 0;
    if (!pts.size) ptr.on = false;
    if (t - lastMove > 70) vel.x = vel.y = 0;
    if (kind === 2 && moved < 8) tap(n);
    return;
  }
  pts.set(id, n);
  ptr.x = x;
  ptr.y = y;
  moved += Math.abs(x - o.x) + Math.abs(y - o.y);
  if (view !== 'map' || busy) return;
  if (pts.size === 1) {
    if (moved < 7) return;
    flight = null;
    const dx = x - o.x,
      dy = y - o.y,
      dt = Math.max(8, t - o.t);
    if (W.drag) W.drag(dx, dy);
    else {
      cam.x -= dx / cam.z;
      cam.y -= dy / cam.z;
    }
    vel.x = vel.x * 0.6 - (dx / cam.z / dt) * 400;
    vel.y = vel.y * 0.6 - (dy / cam.z / dt) * 400;
    lastMove = t;
    limit();
    if (moved > 60) closeCard();
  } else {
    moved = 99;
    flight = null;
    const [a, b] = [...pts.values()],
      d = Math.hypot(a.x - b.x, a.y - b.y);
    if (pinch) zoom((a.x + b.x) / 2, (a.y + b.y) / 2, d / pinch);
    pinch = d;
  }
}
function zoom(x, y, k) {
  const a = unproj(x, y);
  cam.z = clamp(cam.z * k, ZMIN(), ZH() * 2.1);
  const b = unproj(x, y);
  cam.x += a[0] - b[0];
  cam.y += a[1] - b[1];
  limit();
}
function tap(p) {
  if (busy) {
    if (screen === 'film') hurry = true;
    return;
  }
  if (screen === 'loot') {
    const e = lootAt(p.x, p.y);
    if (e) openLoot(e);
    return;
  }
  if (view !== 'map') return;
  if (cam.z >= ZH() * 0.5) {
    const lost = findUnder(p.x, p.y);
    if (lost) {
      find(lost);
      return;
    }
    // held long: the torch was wanted, not the place under it
    if (p.t - downT > 420) return;
  }
  const i = placeAt(p.x, p.y);
  if (cam.z < ZH() * 0.5) {
    if (i >= 0) {
      if (i === cur() || i === 0) fly(home(i), 1100);
      else choose(i);
    }
  } else choose(i);
}

// the pictures of the preview: a finger just below the hidden thing of the hero's place
function holdTorch(on) {
  const i = cur(),
    f = inPlace(i, SPOTS[i]),
    p = proj(f[0], f[1], heightIn(i, ...SPOTS[i]));
  touch(on ? 0 : 3, 99, p[0] + 24, p[1] + FLAME, T * 1000);
}

// app: a scene is long: straight to its end
function skip() {
  if (busy && screen === 'film') hurry = true;
}

// app: what still lies hidden at places 1…10, null where nothing does. What is known already keeps its place in the light
function hide(things) {
  FINDS = [null, ...(things || [])].map((k, i) => {
    const old = FINDS[i];
    return old && old.open !== undefined && T - old.open < 0.7 ? old : k ? (old && old.k === k ? old : { k }) : null;
  });
}
// app: a hidden thing by its place (VoiceOver); the finger comes here too
function find(i) {
  if (busy || view !== 'map' || !findIsOut(i)) return;
  const e = FINDS[i],
    f = inPlace(i, SPOTS[i]);
  e.open = T;
  SND.play(...({ coins: ['coins_jingle', 0.9], purse: ['pouch_drop', 0.9], gem: ['magic_shimmer', 0.8] }[e.k] || ['cloth_rustle', 0.9]));
  for (let j = 0; j < 14; j++)
    ember(f[0] + rnd(-10, 10), f[1] - rnd(0, 20), heightIn(i, ...SPOTS[i]), e.k === 'gem' ? [0.75, 0.5, 1] : [1, 0.8, 0.45], {
      vx: rnd(-40, 40),
      vy: rnd(-120, -30),
      l: rnd(0.4, 0.9),
      s: rnd(1, 2.2)
    });
  tell('find', e.k, i);
}

// ---------- app: one frame; the answer is how many numbers were written
function frame(dt) {
  if (!W || !ready || view === 'none') {
    beginFrame();
    post({ black: 1 });
    return endFrame();
  }
  T += dt;
  runTimers(dt);
  runTweens(dt);
  SND.tick(dt);
  if ((streamT += dt) > 0.26) {
    streamT = 0;
    streamer();
  }
  if (view === 'map') {
    if (!pts.size && !flight && (vel.x || vel.y)) {
      if (W.drag) W.drag(-vel.x * dt * cam.z, -vel.y * dt * cam.z);
      else {
        cam.x += vel.x * dt;
        cam.y += vel.y * dt;
      }
      const k = Math.pow(0.02, dt);
      vel.x *= k;
      vel.y *= k;
      if (Math.hypot(vel.x, vel.y) < 4) vel.x = vel.y = 0;
      limit();
    }
    sink(dt);
    if (!still) {
      tilt[0] = Math.sin(T * 0.43) * 0.055;
      tilt[1] = Math.cos(T * 0.31) * 0.04;
    }
  }
  beginFrame();
  stepLife(dt);
  if (W.tick) W.tick(dt);
  if (view === 'room') drawRoom(dt);
  else drawMap(dt);
  return endFrame();
}
// app: does anything move fast enough to need sixty frames a second?
const lively = () =>
  busy ||
  flight ||
  tw.length ||
  pts.size ||
  vel.x ||
  vel.y ||
  (view === 'room' && (RM.t < 3 || RM.burn > 0 || (RM.loot && RM.loot.some((e) => T - e.open < 1))))
    ? 1
    : 0;
function resize(w, h) {
  VW = w;
  VH = h;
  if (W && W.back && view === 'map') limit();
}
