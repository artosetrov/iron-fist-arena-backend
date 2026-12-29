// Clockwork Citadel: a dial as big as a town. Ten places are ten hours, the hand of the clock carries you, and the face behind the hands is a real one.
(() => {
  const STEAM = { d: [0.25, -1], v: 0.75, a: 6, fx: 0.05, fy: 0.03, gl: 0.3, c: [0.6, 0.62, 0.66] },
    FIRE = [1.5, 0.62, 0.2],
    EL = [0.4, 0.85, 1.7],
    BR = [1.45, 0.95, 0.42],
    B2 = [
      [1, 0.72, 0.3],
      [1, 0.88, 0.5],
      [1, 0.5, 0.16]
    ],
    E2 = [
      [0.5, 0.85, 1],
      [0.8, 0.95, 1],
      [0.3, 0.6, 1]
    ];
  const bosses = [
    {
      place: 'The Toy Bench',
      lore: 'At night the toys wind each other up. One of them never runs down.',
      eye: [1.5, 1.15, 0.6],
      glow: 0.5,
      float: 1,
      rig: RIG([
        [0.5, 0.1, 0.2, 0.012, 0.006, 0.2, 26],
        [0.85, 0.4, 0.14, 0.016, 0.02, 0.16, 3, 1],
        [0.2, 0.72, 0.15, 0.016, 0.018, 0.14, 2.6, 2],
        [0.5, 0.85, 0.16, 0.014, 0.012, 0.1, 3.1, 0.4],
        [0.52, 0.42, 0.24, 0.004, 0.008, 0.02, 1.7]
      ])
    },
    {
      place: 'The Kennel of Springs',
      lore: 'Somebody still comes to wind the dogs. The cages lock from the inside.',
      eye: [1.6, 0.7, 0.2],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.95, 0.6],
      rig: RIG([
        [0.13, 0.22, 0.2, 0.03, 0.02, 0.26, 1.7],
        [0.84, 0.24, 0.2, 0.012, 0.014, 0.08, 1.5, 1],
        [0.84, 0.42, 0.1, 0, 0.016, 0, 3, 0.5],
        [0.75, 0.75, 0.16, 0.008, 0.014, 0.06, 1.8, 2, 1],
        [0.45, 0.5, 0.24, 0.003, 0.006, 0.01, 1.5]
      ])
    },
    {
      place: 'The Press Hall',
      lore: 'It stamps a coin, a plate, a hand. It does not look at what you feed it.',
      eye: [1.5, 0.7, 0.2],
      glow: 0.5,
      rig: RIG([
        [0.86, 0.3, 0.18, 0.024, 0.006, 0.04, 2.2],
        [0.15, 0.72, 0.17, 0.01, 0.018, 0.06, 1.1, 1],
        [0.3, 0.36, 0.14, 0.004, 0.006, 0.02, 1.1, 0.4],
        [0.5, 0.6, 0.22, 0, 0.008, 0, 1.1]
      ])
    },
    {
      place: 'The Music Box',
      lore: 'She was built to turn until the tune ends. Nobody wrote an ending.',
      eye: [1.5, 0.9, 0.4],
      glow: 0.45,
      rig: RIG([
        [0.8, 0.13, 0.13, 0.006, 0.006, 0.12, 19],
        [0.2, 0.52, 0.13, 0.006, 0.006, 0.12, 19, 1],
        [0.82, 0.54, 0.11, 0.006, 0.006, 0.12, 21, 2],
        [0.4, 0.18, 0.13, 0.014, 0.008, 0.12, 1.4],
        [0.46, 0.45, 0.2, 0.012, 0.006, 0.06, 1.4, 0.8]
      ])
    },
    {
      place: 'The Storm Room',
      lore: 'Nobody ever moved the boots. They are still warm.',
      eye: EL,
      glow: 0.55,
      rig: RIG([
        [0.5, 0.12, 0.16, 0.008, 0.008, 0.05, 9],
        [0.41, 0.4, 0.14, 0.006, 0.006, 0.05, 1.3, 1],
        [0.5, 0.62, 0.2, 0.003, 0.012, 0.01, 1.6, 0.5],
        [0.14, 0.86, 0.11, 0.01, 0.012, 0.1, 2, 2, 1],
        [0.88, 0.86, 0.11, 0.01, 0.012, 0.1, 2.1, 0.4, 1]
      ])
    },
    {
      place: 'The Boiler Barracks',
      lore: 'The suits hang empty and at ease. The steam gives the orders.',
      eye: [1.5, 0.7, 0.2],
      glow: 0.45,
      rig: RIG([
        [0.8, 0.55, 0.18, 0.008, 0.014, 0.05, 1.1, 1],
        [0.15, 0.62, 0.16, 0.014, 0.012, 0.06, 1.2],
        [0.6, 0.36, 0.13, 0.006, 0.007, 0.04, 0.9, 0.6],
        [0.45, 0.6, 0.22, 0, 0.008, 0, 1.1]
      ])
    },
    {
      place: 'The Hangar of Wings',
      lore: 'They built it to scare the crows off the roof. There are no crows now.',
      eye: [1.5, 0.8, 0.25],
      flame: 1,
      glow: 0.5,
      float: 1,
      fire: [1.25, 0.95, 0.6],
      rig: RIG([
        [0.14, 0.2, 0.24, 0.01, 0.034, 0.14, 2],
        [0.86, 0.2, 0.24, 0.01, 0.034, -0.14, 2, 0.2],
        [0.75, 0.45, 0.15, 0.014, 0.012, 0.06, 1.2, 1],
        [0.2, 0.75, 0.18, 0.024, 0.014, 0.14, 1.3, 2],
        [0.5, 0.55, 0.2, 0, 0.012, 0, 2, 0.6]
      ])
    },
    {
      place: 'The Workshop',
      lore: 'He takes your measurements first. Then he takes the rest.',
      eye: [0.9, 1.3, 1.5],
      glow: 0.5,
      rig: RIG([
        [0.15, 0.14, 0.16, 0.024, 0.018, 0.16, 1.5],
        [0.87, 0.12, 0.16, 0.02, 0.02, 0.16, 1.7, 1],
        [0.16, 0.72, 0.16, 0.02, 0.016, 0.14, 1.3, 2],
        [0.86, 0.7, 0.15, 0.018, 0.016, 0.14, 1.9, 0.5],
        [0.55, 0.33, 0.15, 0.008, 0.008, 0.06, 1.1, 0.8],
        [0.8, 0.47, 0.12, 0.012, 0.008, 0.08, 1.4, 1.5]
      ])
    },
    {
      place: 'The Proving Wall',
      lore: 'They tested him on this wall. Then on the next one. Then on the town.',
      eye: [1.5, 0.6, 0.18],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.92, 0.6],
      rig: RIG([
        [0.17, 0.28, 0.18, 0.012, 0.008, 0.05, 1],
        [0.86, 0.26, 0.18, 0.012, 0.008, 0.05, 1, 0.5],
        [0.15, 0.7, 0.16, 0.008, 0.014, 0.05, 0.9, 1],
        [0.82, 0.65, 0.17, 0.006, 0.01, 0.03, 0.8, 2],
        [0.5, 0.5, 0.22, 0, 0.007, 0, 0.9]
      ])
    },
    {
      place: 'The Heart Drum',
      lore: 'It has not stopped since they closed the lid. It knows how many beats are left.',
      eye: [1.6, 0.7, 0.2],
      glow: 0.55,
      rig: RIG([
        [0.14, 0.6, 0.19, 0.01, 0.016, 0.05, 0.8, 1],
        [0.88, 0.5, 0.18, 0.014, 0.016, 0.07, 0.9, 2],
        [0.36, 0.28, 0.18, 0.008, 0.009, 0.04, 0.7],
        [0.6, 0.14, 0.15, 0.003, 0.012, 0, 2.2, 0.4],
        [0.5, 0.6, 0.24, 0, 0.008, 0, 0.9]
      ])
    }
  ];
  const D = [1, 0.93, 0.84];
  const places = [
    { day: [1.02, 0.96, 0.88], foot: [0.45, 0.6], view: [0.47, 0.52], more: [[0.74, 0.3, 0.5, 220, BR, 0.5, 0.3]] },
    { foot: [0.47, 0.57], size: 206, day: D, more: [[0.7, 0.42, 0.4, 260, FIRE, 0.8, 0.4]] },
    { foot: [0.5, 0.6], size: 238, day: D },
    { foot: [0.48, 0.575], size: 244, day: [1, 0.9, 0.8] },
    { foot: [0.41, 0.605], size: 226, day: [1.04, 0.92, 0.8], more: [[0.41, 0.585, 0.5, 210, BR, 0.5, 0.3]] },
    { foot: [0.5, 0.57], size: 222, day: [0.84, 0.93, 1.08], more: [[0.5, 0.36, 0.5, 320, EL, 0.5, 0.5]] },
    { foot: [0.47, 0.6], size: 240, day: D, more: [[0.44, 0.36, 0.4, 240, FIRE, 0.7, 0.4]] },
    { foot: [0.47, 0.58], size: 250, day: [0.92, 0.95, 1.02], more: [[0.4, 0.1, 0.8, 300, [0.55, 0.75, 1.2], 0.5, 0.2]] },
    { foot: [0.5, 0.58], size: 246, day: [1.05, 0.95, 0.82], more: [[0.5, 0.42, 0.6, 240, [1.4, 1.1, 0.7], 0.8, 0.2]] },
    { foot: [0.53, 0.57], size: 252, day: [0.98, 0.9, 0.84] },
    {
      foot: [0.5, 0.665],
      size: 324,
      day: [1.03, 0.91, 0.78],
      more: [
        [0.5, 0.53, 0.5, 330, FIRE, 0.5, 0.3],
        [0.5, 0.3, 0.8, 420, BR, 0.6, 0.3]
      ]
    }
  ];
  places.forEach((p) => {
    p.flow = STEAM;
    p.mist = 0.14;
  });
  const S0 = [
      [0.4, 0.62],
      [0.32, 0.66],
      [0.33, 0.67],
      [0.31, 0.665],
      [0.63, 0.68],
      [0.35, 0.665],
      [0.33, 0.675],
      [0.33, 0.66],
      [0.35, 0.66],
      [0.37, 0.665],
      [0.29, 0.7]
    ],
    way = S0.map((s, i) => ({ in: [s], s, out: i < 10 ? [s] : [] }));
  const rooms = [
    null,
    {
      foot: [0.5, 0.62],
      size: 372,
      day: D,
      rim: [1.4, 1.05, 0.6],
      torch: [1.15, 0.85, 0.55],
      more: [
        [0.53, 0.41, 0.2, 330, [1.3, 1.15, 0.8], 0.5, 0.2],
        [0.63, 0.47, 0.1, 330, FIRE, 0.8, 0.4]
      ]
    },
    { foot: [0.5, 0.635], size: 422, day: D, rim: [1.5, 0.65, 0.25], torch: [1.1, 0.82, 0.55], more: [[0.5, 0.455, 0.1, 560, FIRE, 1.1, 0.4]] },
    {
      foot: [0.5, 0.645],
      size: 432,
      day: [1, 0.9, 0.8],
      rim: [1.45, 0.65, 0.25],
      torch: [1.1, 0.82, 0.55],
      more: [[0.5, 0.475, 0.1, 520, FIRE, 1.1, 0.4]]
    },
    {
      foot: [0.5, 0.605],
      size: 398,
      day: [1.04, 0.92, 0.8],
      rim: [1.4, 1.1, 0.7],
      torch: [1.15, 0.86, 0.56],
      more: [
        [0.5, 0.38, 0.1, 520, [1.35, 1.1, 0.72], 0.9, 0.15],
        [0.5, 0.48, 0.3, 300, BR, 0.8, 0.3]
      ]
    },
    {
      foot: [0.5, 0.635],
      size: 404,
      day: [0.84, 0.93, 1.06],
      rim: [0.6, 1.05, 1.7],
      torch: [1, 0.86, 0.66],
      more: [[0.5, 0.27, 0.2, 620, EL, 1.1, 0.5]]
    },
    { foot: [0.5, 0.645], size: 428, day: D, rim: [1.4, 0.7, 0.3], torch: [1.1, 0.82, 0.55], more: [[0.5, 0.55, 0.1, 460, FIRE, 1, 0.4]] },
    {
      foot: [0.5, 0.625],
      size: 440,
      day: [0.9, 0.94, 1.02],
      rim: [0.7, 0.95, 1.5],
      torch: [1.1, 0.84, 0.58],
      more: [
        [0.5, 0.52, 0.1, 540, [0.6, 0.8, 1.3], 1.1, 0.15],
        [0.3, 0.09, 0.4, 360, [0.6, 0.8, 1.3], 0.7, 0.15]
      ]
    },
    {
      foot: [0.5, 0.635],
      size: 430,
      day: [1.03, 0.93, 0.8],
      rim: [1.4, 1.1, 0.65],
      torch: [1.12, 0.84, 0.56],
      more: [
        [0.5, 0.405, 0.1, 560, [1.45, 1.15, 0.7], 1.1, 0.15],
        [0.72, 0.5, 0.1, 260, FIRE, 0.8, 0.4]
      ]
    },
    {
      foot: [0.5, 0.655],
      size: 446,
      day: [0.98, 0.9, 0.84],
      rim: [1.5, 0.7, 0.25],
      torch: [1.1, 0.8, 0.52],
      more: [[0.5, 0.53, 0.1, 640, FIRE, 1.2, 0.5]]
    },
    {
      foot: [0.5, 0.665],
      size: 456,
      day: [1.03, 0.91, 0.78],
      rim: [1.5, 0.8, 0.3],
      torch: [1.1, 0.82, 0.54],
      more: [
        [0.5, 0.6, 0.1, 460, FIRE, 1.1, 0.4],
        [0.5, 0.42, 0.3, 460, BR, 0.8, 0.3]
      ]
    }
  ];
  const RS = { d: [0.2, -1], v: 0.7, a: 7, fx: 0.045, fy: 0.026, gl: 0.35, c: [0.55, 0.56, 0.6] };

  // ---------- one second for everything: gears, lamps, eyes and the needle jump together
  const CX = 1950,
    CY = 1950,
    ang = (h) => ((h * 30 - 90) * Math.PI) / 180,
    HOUR = (i) => (i < 10 ? i + 1 : 12),
    HB = -75,
    RH = 925,
    LEN = 1600,
    HUB = 0.172;
  const spring = (q) => (q >= 0.6 ? 1 : 1 - Math.exp(-q * 13) * Math.cos(q * 31));
  let hand = 4,
    bt = 0,
    bn = 0,
    gp = 0,
    ph = 0,
    rev = 1,
    rate = 1,
    muteT = -9,
    riding = 0,
    held = 0,
    op = 0.2,
    jaw = 0,
    gz = [0, 0],
    fall = null,
    midnight = 0,
    zs = [],
    zt = 0;
  const mute = () => {
      muteT = T;
    },
    near01 = () => ss(ZH() * 0.3, ZH() * 0.75, cam.z);
  const cell = [
    [0, 0, 0.5, 0.5],
    [0.5, 0, 1, 0.5],
    [0, 0.5, 0.5, 1],
    [0.5, 0.5, 1, 1]
  ];
  function gear(c, x, y, h, s, r, col, a = 1, sh = 1) {
    if (H() - h < 70) return;
    const p = proj(x, y, h),
      R = s * 0.52 * p[2];
    if (p[0] < -R || p[0] > VW + R || p[1] < -R || p[1] > VH + R) return;
    if (sh) {
      const q = proj(x + 12, y + 22, h - 34);
      pic('gears', q[0], q[1], s * q[2], s * q[2], { uv: cell[c], r, c: [0, 0, 0], a: 0.5 * a });
    }
    pic('gears', p[0], p[1], s * p[2], s * p[2], { uv: cell[c], r, c: col, a });
  }
  // the big wheel of a gap is missing until its boss is dead; the two small ones wait for it
  const GAP = [...Array(10)].map((_, j) => {
    const a = ang(j < 9 ? j + 1.5 : 11),
      s = j % 2 ? -1 : 1,
      at = (R, da) => [CX + R * Math.cos(a + da), CY + R * Math.sin(a + da)],
      big = j === 9 ? 1.25 : 1;
    return {
      n: j + 1,
      a,
      s,
      W: [
        [0, ...at(1590, 0), -165, 540 * big, 1],
        [2, ...at(1165, 0.05 * s), -215, 440, -1.23],
        [1, ...at(1990, -0.03 * s), -205, 400, -1.35]
      ]
    };
  });
  const wheelC = (n, x, y, h, on) => {
    const b = (0.13 + 0.4 * Math.max(lv[n - 1], lv[n])) * (on ? 1 : 0.6);
    return litAt(x, y, h + 40, [b * 1.04, b * 0.95, b * 0.83]);
  };
  function wheels() {
    for (const e of GAP) {
      const on = e.n <= openW,
        f = fall && fall.n === e.n;
      for (let j = 2; j >= 0; j--) {
        const q = e.W[j];
        if (j === 0 && !on) continue;
        gear(q[0], q[1], q[2], q[3], q[4], (on ? ph : 0) * 0.13 * e.s * q[5] + j * 0.11, wheelC(e.n, q[1], q[2], q[3], on));
      }
      if (!on && !f) {
        const q = e.W[0],
          p = proj(q[1], q[2], q[3] - 20);
        shadowAt(p[0], p[1], 150 * p[2], 0.5);
        dot(p[0], p[1], 21 * p[2], [0.34, 0.28, 0.2], 1, 0);
        dot(p[0], p[1], 12 * p[2], [0.09, 0.07, 0.06], 1, 0);
      }
    }
  }
  // the needle and the big hand
  function hands() {
    const k = 1 - 0.5 * midnight,
      a = ((bn - 1 + spring(bt)) * rev * Math.PI) / 30,
      c = Math.cos(a),
      s = Math.sin(a),
      P = (r, h = -120) => proj(CX + c * r, CY + s * r, h),
      q0 = P(-330),
      q1 = P(1470),
      z = q0[2];
    line(q0[0] + 9 * z, q0[1] + 16 * z, q1[0] + 9 * z, q1[1] + 16 * z, 17 * z, [0, 0, 0], 0.5, 0);
    line(q0[0], q0[1], q1[0], q1[1], 13 * z, [0.36, 0.1, 0.07], 1, 0);
    line(q0[0], q0[1], q1[0], q1[1], 4 * z, [0.85, 0.34, 0.22], 0.8 * k, 0);
    const w = P(-250);
    dot(w[0], w[1], 42 * z, [0.36, 0.1, 0.07], 1, 0);
    dot(w[0], w[1], 23 * z, [0.05, 0.04, 0.04], 1, 0);
    const v0 = mix(1.02, 0.52, near),
      B0 = [v0, v0 * 0.94, v0 * 0.84],
      t = ang(hand) + (riding ? 0 : 0.0016 * Math.exp(-bt * 6) * Math.cos(bt * 60)),
      C = Math.cos(t),
      N = Math.sin(t),
      HH = (LEN * 878) / 2048,
      K = [...Array(13)].map((_, i) => {
        const d = (i / 12 - HUB) * LEN;
        return litAt(CX + C * d, CY + N * d, HB + 50, B0);
      });
    for (const sh of [1, 0])
      for (let i = 0; i < 12; i++) {
        const u0 = i / 12,
          u1 = (i + 1) / 12,
          d = ((u0 + u1) / 2 - HUB) * LEN,
          x = CX + C * d + (sh ? 26 : 0),
          y = CY + N * d + (sh ? 46 : 0),
          h = HB - (sh ? 70 : 0),
          p = proj(x, y, h),
          W0 = (LEN / 12) * p[2];
        if (p[0] < -W0 - 300 || p[0] > VW + W0 + 300 || p[1] < -W0 - 300 || p[1] > VH + W0 + 300) continue;
        pic('hand', p[0], p[1], W0 * 1.012, HH * p[2], { uv: [u0, 0, u1, 1], r: t, c: sh ? [0, 0, 0] : K[i], a: sh ? 0.5 : 1 });
        if (!sh) tint2(K[i + 1]);
      }
  }
  const onHand = (h, r = RH) => [CX + r * Math.cos(ang(h)), CY + r * Math.sin(ang(h))];
  // where a point of the painted body is now, with everything that breathes and lifts
  const onBody = (u, v) => {
    const a = W.abyss,
      A = a.box[3] / a.box[2];
    let x = u,
      y = v,
      h = a.h0 + (S.abyss ? (depAt(S.abyss, u, v) - 0.5) * a.R : 0);
    W.deepRig(T).forEach((e) => {
      const p = u - e[0],
        q = (v - e[1]) * A,
        k = Math.exp(-(p * p + q * q) / (e[2] * e[2]));
      x += k * (e[3] - q * e[5]);
      y += (k * (e[4] + p * e[5])) / A;
      h += k * e[6];
    });
    return proj(a.box[0] + x * a.box[2], a.box[1] + y * a.box[3], h);
  };
  const hk = (u, v) => (S.abyss ? S.abyss.h0 + (depAt(S.abyss, u, v) - 0.5) * S.abyss.R : -420);
  // arcs jump from the finger to the nearest iron
  function arcs(dt) {
    if ((zt -= dt) < 0) {
      zt = 0.11;
      const L = [];
      lamps.forEach((l) => {
        if (!l.big && l.i > 0.05) L.push([l.x, l.y, l.h, 270]);
      });
      GAP.forEach((e) => {
        if (e.n <= openW) L.push([e.W[0][1], e.W[0][2], e.W[0][3], 420], [e.W[1][1], e.W[1][2], e.W[1][3], 330]);
      });
      for (let r = 300; r < 1200; r += 180) {
        const p = onHand(hand, r);
        L.push([p[0], p[1], HB, 300]);
      }
      zs = L.map((e) => [Math.hypot(e[0] - torch.x, e[1] - torch.y) / e[3], e])
        .filter((e) => e[0] < 1 && e[0] > 0.08)
        .sort((a, b) => a[0] - b[0])
        .slice(0, 4)
        .map((e) => e[1]);
      if (zs.length && Math.random() < 0.3) SND.play('bolt_zap', 0.16, (ptr.x / VW - 0.5) * 1.4, rnd(1.2, 1.9));
    }
    zs.forEach((e, j) => {
      const f = nz(T * 17 + j * 9);
      if (f < 0.34) return;
      const p = proj(e[0], e[1], e[2]);
      zap(ptr.x, ptr.y, p[0], p[1], EL, 0.85 * f * ptr.k, 1.7, Math.floor(T * 22) + j * 31);
      glow(p[0], p[1], 46 * near, EL, 0.55 * f * ptr.k);
      if (Math.random() < 0.2)
        ember(e[0], e[1], e[2] + 10, E2[j % 3], { vx: rnd(-90, 90), vy: rnd(-90, 40), g: 260, l: rnd(0.2, 0.6), s: rnd(0.8, 1.8) });
    });
  }
  // the same finger inside a room: it draws the sparks out of the lamps, and out of him
  function roomArcs(r) {
    if (ptr.k < 0.06) return;
    r.front.push(() => {
      const L = (AUTO['r' + RM.i] || [])
        .map((l) => rp(l[0], l[1]))
        .concat(r.a > 0.5 && !RM.gone ? [[RM.at[0], RM.at[1] - RM.at[2] * 0.5]] : [])
        .map((q) => [Math.hypot(q[0] - ptr.x, q[1] - ptr.y), q])
        .filter((e) => e[0] > 24 && e[0] < 330)
        .sort((a, b) => a[0] - b[0])
        .slice(0, 3);
      L.forEach((e, j) => {
        const f = nz(T * 17 + j * 9);
        if (f > 0.34) {
          zap(ptr.x, ptr.y, e[1][0], e[1][1], EL, 0.85 * f * ptr.k, 1.9, Math.floor(T * 22) + j * 31);
          glow(e[1][0], e[1][1], 44, EL, 0.5 * f * ptr.k);
        }
      });
    });
  }
  rooms.forEach((r) => {
    if (r) {
      r.flow = RS;
      r.mist = 0.16;
      r.draw = roomArcs;
    }
  });

  // ---------- ten ways to meet a machine
  const path = (p, K) => {
    let j = 0;
    while (j < K.length - 2 && p > K[j + 1][0]) j++;
    const a = K[j],
      b = K[j + 1],
      k = ss(a[0], b[0], p);
    return [mix(a[1], b[1], k), mix(a[2], b[2], k), mix(a[3], b[3], k)];
  };
  // soft white clouds of steam: from a point of the room upwards
  function steam(L, p, u, v, k, o = {}) {
    if (k <= 0.01) return;
    L.push(() => {
      const q = rp(u, v),
        n = o.n || 9;
      for (let j = 0; j < n; j++) {
        const f = wrap(p * (o.s || 0.55) * (0.7 + 0.6 * hash(j + 3)) + hash(j * 3.1)),
          z = mix(o.a || 40, o.b || 170, f),
          x = q[0] + (hash(j * 7.7) - 0.5) * (o.w || 90) * (0.4 + f) + (o.dx || 0) * f,
          y = q[1] - (o.up === undefined ? 240 : o.up) * f;
        quad(glowTex, 0, x, y, z * 2, z * 1.7, j, 0, 0, 1 / 3, 1, ...(o.c || [0.42, 0.42, 0.45]), k * Math.sin(f * Math.PI) * 0.6);
      }
    });
  }
  const omen = [
    null,
    // somebody turns the crank of the box. It is a small box
    {
      len: 5.6,
      amb: 'works',
      cues: [
        [0.4, 'tick', 0.9, -0.1, 1.7],
        [0.75, 'tick', 0.9, -0.1, 1.8],
        [1.05, 'tick', 0.9, -0.1, 1.9],
        [1.32, 'tick', 0.95, -0.1, 2.05],
        [1.55, 'tick', 1, -0.1, 2.2],
        [1.75, 'tick', 1, -0.1, 2.4],
        [
          1.92,
          () => {
            SND.play('tick', 1, 0, 2.6);
            SND.hush('works', 0.05);
          }
        ],
        [
          3,
          () => {
            thump(0.7);
            SND.play('finale_burst', 0.9, 0, 1.7);
            SND.play('teeth_clatter', 1, 0, 1.3);
            SND.play('wheel_spin', 1, 0, 1.9);
          }
        ],
        [3.6, 'swing_whoosh', 0.8, -0.7, 1.3],
        [4, 'swing_whoosh_2', 0.8, 0.7, 1.3],
        [
          4.4,
          () => {
            SND.play('teeth_clatter', 1, 0, 1.6);
            SND.play('dungeon_boss_appear', 0.8, 0, 1.3);
            thump(0.8);
          }
        ]
      ],
      run(r, p) {
        mute();
        const o = ss(0.2, 1.9, p),
          u = ss(4.3, 4.8, p),
          s = p > 2 && p < 3;
        r.amb = mix(mix(0.5, 0.16, o), AMB, u);
        r.lamp = s ? 0.2 + 0.1 * nz(T * 20) : 1 + 0.3 * at(p, 3, 0.8);
        r.wake = 1;
        r.torch = mix(0.3, 1, u);
        [0.4, 0.75, 1.05, 1.32, 1.55, 1.75, 1.92].forEach((t) => {
          r.shake += at(p, t, 0.12) * 0.16;
        });
        V.spot(r, 0.475, 0.5, 90 + 40 * at(p, 3, 0.6), BR, (0.12 + 0.2 * o) * (1 - u));
        V.eyes(
          r,
          p,
          [
            [0.03, 0.305],
            [0.1, 0.335],
            [0.035, 0.385],
            [0.11, 0.42],
            [0.05, 0.44],
            [0.87, 0.41],
            [0.92, 0.4],
            [0.955, 0.385]
          ],
          [1.5, 0.5, 0.2],
          1.1,
          4.3,
          2.4,
          0.11
        );
        const F = ROOMS[1].foot,
          q = path(p, [
            [3, 0.475, 0.5, 0.1],
            [3.35, 0.4, 0.3, 0.34],
            [3.7, 0.16, 0.4, 0.5],
            [4.05, 0.84, 0.36, 0.62],
            [4.42, 0.5, 0.74, 1.5],
            [4.75, 0.5, 0.73, 1.46],
            [5.4, F[0], F[1], 1]
          ]);
        r.a = p > 3 ? 1 : 0;
        r.u = q[0];
        r.v = q[1];
        r.scale = q[2];
        r.sil = 0.45 * (1 - u);
        r.sp = 2.4 - 1.4 * u;
        r.open = p < 4.4;
        V.look(r, p, 3, 5);
        r.shake += at(p, 3, 0.4) * 0.6 + at(p, 4.42, 0.4) * 0.7;
        if (p > 3 && p < 3.12) burst(0.475, 0.49, 14, B2, { up: 1, w: 20, v: [160, 620] });
        if (p > 3 && p < 4.5 && Math.random() < 0.6)
          ember(RM.at[0] + rnd(-20, 20), RM.at[1] - RM.at[2] * 0.5, 0, B2[1], {
            scr: 1,
            vx: rnd(-120, 120),
            vy: rnd(-60, 120),
            g: 420,
            l: 0.6,
            s: rnd(1, 2.4)
          });
      }
    },
    // three turns of a key, and the cages wake
    {
      len: 5.2,
      amb: 'forgefire',
      cues: [
        [
          0.5,
          () => {
            SND.play('tock', 1, -0.5, 0.6);
            SND.play('chain_rattle', 0.4, -0.5);
          }
        ],
        [
          1.1,
          () => {
            SND.play('tock', 1, -0.5, 0.66);
            SND.play('creature_growl', 0.4, 0.5, 1.5);
          }
        ],
        [
          1.7,
          () => {
            SND.play('tock', 1, -0.5, 0.72);
            SND.play('creature_growl_2', 0.5, -0.6, 1.4);
          }
        ],
        [
          2.3,
          () => {
            SND.play('teeth_clatter', 0.8, 0, 0.7);
            SND.hush('forgefire', 0.2);
          }
        ],
        [
          3,
          () => {
            SND.play('chain_break', 1, 0, 0.9);
            SND.play('creature_growl_3', 1, 0, 1);
          }
        ],
        [
          3.6,
          () => {
            thump(1);
            SND.play('anvil_strike', 0.8, 0, 1.1);
            SND.play('dungeon_boss_appear_2', 1);
          }
        ]
      ],
      run(r, p) {
        if (p < 3.6) mute();
        const u = ss(3.5, 4, p),
          g = [0.5, 1.1, 1.7].reduce((s, t) => s + ss(t, t + 0.2, p) / 3, 0);
        r.amb = mix(0.24, AMB, u);
        r.wake = 1;
        r.torch = mix(0.3, 1, u);
        r.lamp = 0.75 + 0.35 * g;
        [0.5, 1.1, 1.7].forEach((t) => {
          r.shake += at(p, t, 0.25) * 0.35;
        });
        V.eyes(
          r,
          p,
          [
            [0.11, 0.515],
            [0.17, 0.53],
            [0.24, 0.525],
            [0.7, 0.515],
            [0.79, 0.525],
            [0.9, 0.535],
            [0.06, 0.7],
            [0.93, 0.69]
          ],
          [1.6, 0.7, 0.2],
          0.7,
          2.5,
          3.2,
          0.22
        );
        if (p < 3.02) {
          r.u = 0.5;
          r.v = 0.5;
          r.scale = 0.33;
          r.a = ss(1.2, 1.9, p);
          r.sil = 1;
          r.eye = p > 2.3 ? 1.6 : 0;
          r.dx = Math.sin(p * 9) * 5 * ss(2.3, 2.9, p);
        } else {
          V.leap(r, p, 3.6, 0.55, 0.5, 0.33, 170);
          r.a = 1;
          r.sil = 1 - u;
          V.look(r, p, 2.9, 4.4, 1.6);
        }
        if (p > 3 && p < 3.1) burst(0.5, 0.49, 10, B2, { v: [120, 520] });
        if (p > 3.58 && p < 3.7) burst(0.5, 0.64, 14, B2, { up: 1, w: 130, v: [120, 520] });
      }
    },
    // the presses stop. The beat goes on
    {
      len: 5.6,
      amb: 'works',
      cues: [
        [
          0.5,
          () => {
            SND.play('anvil_strike', 1, -0.6, 0.62);
            SND.play('acid_hiss', 0.6, -0.6);
          }
        ],
        [
          1.2,
          () => {
            SND.play('anvil_strike', 1, 0.3, 0.62);
            SND.play('acid_hiss', 0.6, 0.4);
          }
        ],
        [
          1.9,
          () => {
            SND.play('anvil_strike', 1, -0.4, 0.62);
            SND.play('acid_hiss', 0.6, -0.4);
          }
        ],
        [2.2, () => SND.hush('works', 0.1)],
        [
          2.95,
          () => {
            SND.play('anvil_strike', 1, 0, 0.5);
            thump(0.7);
          }
        ],
        [
          3.65,
          () => {
            SND.play('anvil_strike', 1, 0, 0.48);
            thump(0.9);
          }
        ],
        [
          4.35,
          () => {
            SND.play('anvil_strike', 1, 0, 0.46);
            thump(1);
            SND.play('dragon_breath', 0.8, 0, 1.4);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        if (p < 4.4) mute();
        const L = [2.95, 3.65, 4.35],
          u = ss(4.2, 4.7, p),
          o = ss(2, 2.3, p);
        [0.5, 1.2, 1.9].forEach((t, j) => {
          r.shake += at(p, t, 0.3) * 0.5;
          steam(r.front, p - t, [0.13, 0.24, 0.33][j], 0.42, at(p, t, 1.3) * 0.9, { up: 160, w: 60, b: 90 });
        });
        r.lamp = 1 + 0.5 * (at(p, 0.5, 0.4) + at(p, 1.2, 0.4) + at(p, 1.9, 0.4));
        r.amb = mix(mix(0.42, 0.12, o), AMB, u);
        r.lamp *= mix(1 - 0.55 * o, 1, u);
        r.torch = mix(0.3, 1, u);
        V.walk(r, p, L, 0.49, 0.3);
        r.a = ss(2.3, 2.7, p);
        V.steps(r, p, L, 0.75);
        r.sil = 0.96 * (1 - u);
        V.look(r, p, 2.6, 4.8);
        L.forEach((t) => {
          if (p > t && p < t + 0.1) burst(0.5, 0.5 + 0.13 * ss(2.95, 4.35, p), 8, B2, { up: 1, w: 70, v: [80, 420] });
          steam(r.front, p - t, 0.5, 0.62, at(p, t, 1) * 0.6, { up: 60, w: 420, b: 130 });
        });
      }
    },
    // a dancer turns in the mirror. There is nobody in front of it
    {
      len: 5.9,
      amb: 'hall',
      cues: [
        [0.3, 1],
        [0.62, 1.26],
        [0.94, 1.5],
        [1.26, 1.26],
        [1.6, 1.68],
        [1.95, 1.5],
        [2.35, 1.26],
        [2.85, 1.12],
        [3.5, 1]
      ]
        .map((e) => [e[0], 'magic_spark', 0.8, 0, e[1] * 0.9])
        .concat([
          [
            4.2,
            () => {
              SND.play('finale_crack', 1, 0, 1.2);
              SND.play('magic_shimmer', 0.6, 0, 0.5);
              SND.hush('hall', 0.05);
            }
          ],
          [
            4.75,
            () => {
              SND.play('wheel_spin', 1, 0, 1.6);
              SND.play('anvil_strike', 0.7, 0, 1.7);
              SND.play('dungeon_boss_appear_3', 1);
              thump(0.6);
            }
          ]
        ]),
      run(r, p) {
        mute();
        const u = ss(4.7, 5.1, p),
          slow = ss(2, 3.7, p),
          o = ss(4.2, 4.28, p) * (1 - ss(4.68, 4.76, p));
        r.amb = mix(0.2, AMB, u) * (1 - 0.9 * o);
        r.wake = 1 - o;
        r.lamp = (0.8 - 0.35 * slow) * (1 - o) + u * 0.3;
        r.torch = mix(0.2, 1, u) * (1 - o);
        if (p < 4.24) {
          const t = p < 2 ? p : 2 + (p - 2) * (1 - 0.5 * slow),
            b = 1 - ss(3.6, 4.1, p) * 0.4;
          V.copy(r, 0.5, 0.475, 0.4, {
            sil: 0.5,
            light: [0.5 * b, 0.4 * b, 0.28 * b],
            rim: 0.3,
            eye: 0.8,
            dx: Math.sin(t * 2.6) * 26,
            dy: -Math.abs(Math.sin(t * 5.2)) * 7,
            sp: 2.2 - 1.6 * slow
          });
          V.ring(r, 0.5, 0.585, 200 + 10 * Math.sin(p * 5), BR, 0.35 * (1 - slow * 0.6));
        }
        r.a = p > 4.74 ? 1 : 0;
        r.sil = 0.5 * (1 - u);
        V.look(r, p, 4.74, 5.4);
        V.flash(r, p, 4.2, [1, 0.97, 0.9], 0.75, 0.22);
        r.shake = at(p, 4.2, 0.4) * 0.6 + at(p, 4.75, 0.5) * 0.8;
        r.sp = 1 + 1.4 * (1 - ss(4.9, 5.8, p));
        if (p > 4.2 && p < 4.32) burst(0.5, 0.4, 16, [0.8, 0.85, 0.9], { w: 70, h: 100, v: [60, 460], s: [2, 6] });
        if (p > 4.76)
          for (const e of [
            [0.3, 0.87],
            [-0.3, 0.47],
            [0.32, 0.45]
          ])
            if (Math.random() < 0.55)
              ember(RM.at[0] + e[0] * RM.at[2], RM.at[1] - e[1] * RM.at[2], 0, B2[Math.floor(rnd(3))], {
                scr: 1,
                vx: rnd(-260, 260) + e[0] * 400,
                vy: rnd(-300, 60),
                g: 520,
                l: rnd(0.3, 0.8),
                s: rnd(1, 2.8)
              });
      }
    },
    // the coils charge from the back of the room towards you
    {
      len: 5.2,
      amb: 'tesla',
      cues: [
        [0.4, 'bolt_zap', 0.4, -0.3, 0.8],
        [0.9, 'bolt_zap', 0.5, 0.4, 0.9],
        [1.4, 'bolt_zap', 0.6, -0.8, 1],
        [1.8, 'bolt_zap', 0.7, 0.8, 1.1],
        [2.2, () => SND.hush('tesla', 0.04)],
        [
          2.6,
          () => {
            SND.play('bolt_zap', 1);
            SND.play('thunder_rumble', 0.9);
          }
        ],
        [
          3.2,
          () => {
            SND.play('bolt_zap', 1, 0, 0.9);
            SND.play('thunder_rumble_2', 1);
          }
        ],
        [
          3.8,
          () => {
            SND.play('bolt_zap', 1, 0, 0.8);
            SND.play('thunder_rumble_3', 1);
            thump(1);
            SND.play('dungeon_boss_appear', 1);
            SND.place('tesla', 0.9, 0.2);
          }
        ]
      ],
      run(r, p) {
        if (p < 3.8) mute();
        const c = ss(0.3, 2.1, p),
          o = ss(2.15, 2.3, p) * (1 - ss(3.75, 3.85, p)),
          u = ss(3.8, 4.2, p);
        r.amb = mix(mix(0.3, 0.42, c), AMB, u) * (1 - 0.93 * o);
        r.lamp = (1 + 0.35 * c) * (1 - o) * (1 - u) + u;
        r.wake = 1 - o;
        r.torch = mix(0.3, 1, u) * (1 - o);
        r.shake = 0.16 * c * (1 - o) * (1 - u);
        [
          [0.33, 0.45, 0.4],
          [0.8, 0.455, 0.9],
          [0.045, 0.42, 1.4],
          [0.94, 0.55, 1.8]
        ].forEach((e) => {
          V.spot(r, e[0], e[1], 110, EL, ss(e[2], e[2] + 0.15, p) * (1 - o) * (1 - u) * (0.35 + 0.4 * nz(T * 14 + e[0] * 9)));
          if (p > e[2] && p < 2.15)
            r.front.push(() => {
              if (nz(T * 13 + e[0] * 50) > 0.55) {
                const a = rp(e[0], e[1]),
                  b = rp(0.5, 0.27);
                zap(a[0], a[1], b[0], b[1], EL, 0.7, 2, Math.floor(T * 20) + e[0] * 90);
              }
            });
        });
        const K = [
          [2.6, 0.5, 0.36],
          [3.2, 0.56, 0.62],
          [3.8, ROOMS[5].foot[1], 1]
        ];
        let j = -1;
        K.forEach((e, i) => {
          if (p >= e[0]) j = i;
          const x = VW * (0.5 + [0.12, -0.16, 0][i]);
          if (p > e[0] && p < e[0] + 0.3) {
            const q = rp(0.5, e[1]);
            V.bolt(r, p, e[0], rp(0.5, 0.27)[0], rp(0.5, 0.27)[1], i < 2 ? q[0] : x, q[1] - 30, EL, 0.3, 5);
          }
          V.flash(r, p, e[0], [0.75, 0.9, 1], 0.5, 0.16);
          r.amb += at(p, e[0], 0.32) * 0.6;
          r.shake += at(p, e[0], 0.4) * 0.7;
        });
        if (j < 0) r.a = 0;
        else {
          r.v = K[j][1];
          r.scale = K[j][2];
          r.sil = j < 2 ? 1 : 1 - u;
          r.eye = j < 2 ? 0.5 : 1.4 - 1.2 * ss(4.2, 5, p);
        }
        if (p > 3.8 && p < 3.92) burst(0.5, 0.62, 14, E2, { up: 1, w: 120, v: [160, 680] });
      }
    },
    // steam fills the hall. The suits on the wall stand up straight
    {
      len: 5.9,
      amb: 'works',
      cues: [
        [0.3, 'door_creak', 0.7, -0.8, 0.8],
        [0.7, 'acid_hiss', 0.9, -0.6],
        [1.1, 'acid_hiss', 0.9, 0.6, 0.9],
        [1.8, 'armor_clink', 0.8, -0.6, 0.8],
        [2.3, 'armor_clink_2', 0.9, -0.4, 0.7],
        [
          2.9,
          () => {
            SND.play('anvil_strike', 0.8, 0, 0.7);
            SND.play('footstep_stone', 1, 0, 0.6);
          }
        ],
        [
          3.5,
          () => {
            SND.play('anvil_strike', 0.9, 0, 0.66);
            SND.play('footstep_stone_2', 1, 0, 0.6);
          }
        ],
        [
          4.1,
          () => {
            SND.play('anvil_strike', 1, 0, 0.62);
            thump(0.9);
          }
        ],
        [
          4.5,
          () => {
            SND.play('dragon_breath', 1, 0, 1.5);
            SND.play('dungeon_boss_appear_2', 1, 0, 0.85);
            SND.play('swing_whoosh', 1, 0, 0.7);
          }
        ]
      ],
      run(r, p) {
        if (p < 4.5) mute();
        const f = ss(0.5, 2.2, p) * (1 - ss(4.45, 5, p)),
          u = ss(4.4, 4.9, p),
          L = [2.9, 3.5, 4.1];
        r.amb = mix(0.46 - 0.12 * f, AMB, u);
        r.torch = mix(0.35, 1, u);
        r.wake = 1;
        r.lamp = 1 - 0.4 * f;
        V.eyes(
          r,
          p,
          [
            [0.05, 0.37],
            [0.11, 0.385],
            [0.165, 0.395],
            [0.055, 0.465],
            [0.125, 0.47],
            [0.185, 0.475]
          ],
          [1.5, 0.7, 0.2],
          1.7,
          4.5,
          2.8,
          0.16
        );
        V.walk(r, p, L, 0.55, 0.4);
        r.a = p > 2.5 ? 1 : 0;
        V.steps(r, p, L, 0.5);
        r.sil = 1 - u;
        r.eye = p > 2.6 ? mix(1.7, 0.12, ss(5, 5.8, p)) : 0;
        steam(r.front, T, 0.5, 0.66, f * 0.95, { n: 26, s: 0.16, up: 330, w: 620, a: 90, b: 230 });
        steam(r.front, T, 0.1, 0.6, f * 0.8, { n: 9, s: 0.5, up: 200, w: 60, dx: 190, b: 150 });
        steam(r.front, T, 0.9, 0.58, f * 0.8, { n: 9, s: 0.5, up: 200, w: 60, dx: -190, b: 150 });
        V.waves(r, p, [4.5], 0.5, 0.5, 1.4);
        r.shake += at(p, 4.5, 0.5) * 0.6;
        if (p > 4.5 && p < 4.62) burst(0.5, 0.56, 12, B2, { w: 90, v: [120, 520] });
      }
    },
    // something turns over the clouds. Then over the roof. Then it uses the door
    {
      len: 5.8,
      amb: 'gale',
      cues: [
        [0.4, 'dragon_wings', 0.3, 0.1, 0.9],
        [1.7, 'dragon_wings', 0.6, 0.2, 0.9],
        [
          2.3,
          () => {
            SND.play('dragon_wings', 1, -0.8, 0.8);
            SND.play('debris_settle', 0.8);
          }
        ],
        [
          2.75,
          () => {
            SND.play('wood_splinter', 0.7, 0, 0.8);
            SND.play('dragon_wings', 1, 0.8, 0.8);
          }
        ],
        [3.2, () => SND.hush('gale', 0.1)],
        [
          3.9,
          () => {
            SND.play('dragon_wings', 1, 0, 0.7);
            SND.play('swing_whoosh', 1, 0, 0.6);
          }
        ],
        [
          4.3,
          () => {
            thump(1);
            SND.play('dragon_roar', 1, 0, 1.1);
            SND.play('dragon_breath', 1);
            SND.play('dungeon_boss_appear', 1);
          }
        ]
      ],
      run(r, p) {
        if (p < 4.3) mute();
        const u = ss(4.2, 4.7, p),
          s = at(p, 2.3, 0.9);
        r.amb = mix(0.4, AMB, u) * (1 - 0.7 * Math.sin(clamp((p - 2.2) / 0.8, 0, 1) * Math.PI));
        r.wake = 1;
        r.torch = mix(0.3, 1, u);
        r.lamp = 1;
        r.sway = 3 + 26 * at(p, 1.7, 1.6) + 40 * at(p, 2.4, 1.6) + 40 * at(p, 4.1, 1.4);
        r.shake = s * 0.5;
        if (p < 2.1) {
          const k = ss(0.3, 1.8, p);
          V.copy(r, mix(0.47, 0.53, k), mix(0.505, 0.49, k), 0.035 + 0.075 * k * k, {
            sil: 1,
            rim: 0.2,
            dy: -70 * ss(1.7, 2.05, p) - 12 * Math.sin(p * 2),
            a: 1 - ss(1.95, 2.08, p),
            sp: 2.4
          });
        }
        if (p > 2.25 && p < 3.2 && Math.random() < 0.8)
          for (let j = 0; j < 3; j++)
            ember(VW * ss(2.2, 3, p) + rnd(-90, 90), 70, 0, [0.42, 0.37, 0.32], {
              scr: 1,
              vx: 0,
              vy: rnd(90, 260),
              g: 420,
              l: rnd(0.7, 1.4),
              s: rnd(1.4, 4.4)
            });
        V.leap(r, p, 4.3, 0.5, 0.52, 0.07, 130);
        r.open = p < 4.3;
        r.sil = 0.85 * (1 - u);
        r.sp = 2.4 - 1.4 * u;
        V.look(r, p, 3.8, 5);
        V.flash(r, p, 4.32, [1, 0.62, 0.25], 0.5, 0.5);
        if (p > 4.32 && p < 4.9)
          for (let j = 0; j < 4; j++)
            ember(RM.at[0] + RM.at[2] * 0.24, RM.at[1] - RM.at[2] * 0.47, 0, B2[j % 3], {
              scr: 1,
              vx: rnd(60, 460),
              vy: rnd(-40, 260),
              g: 80,
              l: rnd(0.4, 0.9),
              s: rnd(3, 9)
            });
        V.spot(r, 0.8, 0.55, 260, FIRE, at(p, 4.32, 0.9), 1);
      }
    },
    // thin blue lines slide over your eyes. You are being measured
    {
      len: 5.6,
      amb: 'hall',
      cues: [
        [0.5, 'tick', 0.8, -0.6, 1.5],
        [0.9, 'tick', 0.8, 0.6, 1.5],
        [1.3, 'tick', 0.8, 0, 1.7],
        [1.7, 'tick', 0.8, 0, 1.7],
        [2.1, 'tick', 1, -0.4, 2],
        [2.35, 'tick', 1, 0.4, 2.1],
        [
          2.8,
          () => {
            SND.play('stamp_slam', 1);
            SND.play('tock', 1, 0, 0.8);
            SND.hush('hall', 0.05);
          }
        ],
        [3.5, 'swing_whoosh', 0.8, 0, 1.4],
        [
          4.1,
          () => {
            SND.play('teeth_clatter', 0.8, 0, 1.2);
            SND.play('bolt_zap', 0.9);
            SND.play('dungeon_boss_appear_3', 1);
            thump(0.6);
          }
        ]
      ],
      run(r, p) {
        if (p < 4.1) mute();
        const u = ss(4, 4.5, p),
          o = ss(0.2, 0.8, p) * (1 - u),
          k = ss(3.4, 3.75, p);
        r.amb = mix(mix(0.5, 0.13, o), AMB, u);
        r.wake = 1;
        r.lamp = 1 - 0.55 * o;
        r.torch = mix(0.2, 1, u);
        const F = ROOMS[8].foot;
        r.a = p > 3.4 ? 1 : 0;
        r.sil = 1 - u;
        r.eye = p > 3.7 ? 1.9 - 1.75 * ss(4.6, 5.4, p) : 0;
        r.shake = at(p, 2.8, 0.3) * 0.4 + at(p, 4.1, 0.4) * 0.5;
        if (p > 4.1 && p < 4.22) burst(0.72, 0.3, 10, B2, { v: [80, 420] });
        if (p < 3.78)
          r.front.push(() => {
            const e = RM.at,
              gx = e[0] + 0.05 * e[2],
              gy = e[1] - 0.66 * e[2],
              c = p > 2.8 ? [1.4, 0.35, 0.25] : [0.45, 0.95, 1.5],
              put = (a, b) => mix(a, b, k),
              q = (t, a, b) => {
                const z = clamp((p - t) / 0.45, 0, 1);
                return mix(a, b, 1 - Math.pow(1 - z, 3));
              },
              x0 = put(q(0.5, -20, VW * 0.2), gx),
              x1 = put(q(0.9, VW + 20, VW * 0.8), gx + 3),
              y0 = put(q(1.3, -20, VH * 0.27), gy),
              y1 = put(q(1.7, VH + 20, VH * 0.63), gy + 3),
              al = 0.9 * (1 - ss(3.7, 3.78, p)),
              w = p > 2.8 && p < 2.9 ? 3 : 1.3;
            if (p > 0.5) line(x0, mix(0, gy, k), x0, mix(VH, gy, k), w, c, al);
            if (p > 0.9) line(x1, mix(0, gy, k), x1, mix(VH, gy, k), w, c, al);
            if (p > 1.3) line(mix(0, gx, k), y0, mix(VW, gx, k), y0, w, c, al);
            if (p > 1.7) line(mix(0, gx, k), y1, mix(VW, gx, k), y1, w, c, al);
            if (p > 2.1 && k < 0.3)
              for (let j = 0; j <= 24; j++) {
                if (j / 24 > ss(2.1, 2.5, p)) break;
                const l = j % 6 ? 6 : 13,
                  y = mix(y0, y1, j / 24),
                  x = mix(x0, x1, j / 24);
                line(x0 - l, y, x0, y, 1.1, c, al);
                line(x, y1, x, y1 + l, 1.1, c, al);
              }
            if (p > 2.35 && k < 0.3) {
              const m = [(x0 + x1) / 2, (y0 + y1) / 2],
                R = VW * 0.2 * ss(2.35, 2.6, p);
              for (let j = 0; j < 40; j++) {
                const a = (j / 40) * 6.283,
                  b = ((j + 0.6) / 40) * 6.283;
                line(m[0] + cos(a) * R, m[1] + sin(a) * R, m[0] + cos(b) * R, m[1] + sin(b) * R, 1.2, c, al);
              }
              line(m[0] - R * 1.5, m[1], m[0] + R * 1.5, m[1], 1, c, al * 0.7);
              line(m[0], m[1] - R * 1.5, m[0], m[1] + R * 1.5, 1, c, al * 0.7);
            }
            if (k > 0.4) glow(gx, gy, 90 * k, c, k * 0.8);
          });
      }
    },
    // three shots. The third one is for you
    {
      len: 6.2,
      amb: 'forgefire',
      cues: [
        [
          0.4,
          () => {
            SND.play('finale_burst', 0.5, 0.2, 0.5);
          }
        ],
        [
          0.95,
          () => {
            SND.play('rock_crumble', 0.7, -0.6);
            thump(0.4);
          }
        ],
        [
          1.5,
          () => {
            SND.play('finale_burst', 0.7, -0.2, 0.5);
          }
        ],
        [
          1.95,
          () => {
            SND.play('rock_crumble_2', 1, 0.6);
            thump(0.7);
          }
        ],
        [
          2.6,
          () => {
            SND.play('finale_burst', 1, 0, 0.5);
            SND.play('swing_whoosh', 1, 0, 0.4);
          }
        ],
        [
          3,
          () => {
            thump(1);
            SND.play('finale_crack', 1, 0, 0.7);
            SND.play('thunder_rumble_2', 1);
            SND.hush('forgefire', 0.03);
            SND.breath(0, 0.02);
          }
        ],
        [
          4,
          () => {
            SND.play('anvil_strike', 0.9, 0, 0.5);
            thump(0.8);
            SND.play('debris_settle', 0.9);
          }
        ],
        [
          4.6,
          () => {
            SND.play('anvil_strike', 1, 0, 0.48);
            thump(0.9);
          }
        ],
        [
          5.2,
          () => {
            SND.play('anvil_strike', 1, 0, 0.45);
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 0.7);
            SND.place('forgefire', 0.9, 0.3);
          }
        ]
      ],
      run(r, p) {
        if (p < 5.2) mute();
        const L = [4, 4.6, 5.2],
          u = ss(5.05, 5.6, p);
        r.amb = mix(0.36, AMB, u);
        r.wake = 1;
        r.torch = mix(0.3, 1, u);
        r.lamp = 1;
        [
          [0.4, 0.95, 0.25],
          [1.5, 1.95, 0.75]
        ].forEach((e, j) => {
          V.spot(r, 0.5, 0.5, 420, [1.6, 0.8, 0.3], at(p, e[0], 0.3));
          r.lamp += at(p, e[0], 0.3) * 0.8;
          r.shake += at(p, e[1], 0.5) * (0.5 + 0.3 * j);
          if (p > e[1] && p < e[1] + 0.12) burst(e[2], 0.5, 12, [0.5, 0.46, 0.42], { up: 1, w: 40, v: [120, 620], s: [2, 7] });
        });
        if (p > 2.6 && p < 3) {
          const k = Math.pow((p - 2.6) / 0.4, 2.4);
          r.front.push(() => {
            const q = rp(0.5, 0.5),
              x = mix(q[0], VW * 0.5, k),
              y = mix(q[1], VH * 0.45, k),
              R = mix(5, 200, k);
            glow(x, y, R * 2.4, [1.6, 0.7, 0.2], 0.9);
            dot(x, y, R, [0.1, 0.08, 0.07], 1, 0);
          });
        }
        V.flash(r, p, 3, [1, 0.82, 0.55], 1, 0.28);
        r.black = p > 3.08 ? 1 - ss(3.5, 4.1, p) : 0;
        r.shake += at(p, 3, 1) * 1.1;
        steam(r.front, T, 0.5, 0.66, ss(3.1, 3.4, p) * (1 - ss(4.6, 5.5, p)) * 0.9, {
          n: 22,
          s: 0.14,
          up: 330,
          w: 600,
          a: 90,
          b: 230,
          c: [0.24, 0.2, 0.18]
        });
        r.sat = 1 - 0.5 * ss(3, 3.1, p) * (1 - ss(4, 5, p));
        if (p < 3.3) r.a = 0;
        else {
          V.walk(r, p, L, 0.52, 0.5);
          V.steps(r, p, L, 0.85);
          r.sil = 0.95 * (1 - u);
          r.eye = mix(1.7, 0.12, ss(5.4, 6.1, p));
        }
      }
    },
    // the second hand slows down. The drum in the middle does not
    {
      len: 7,
      amb: 'works',
      cues: [
        [0.5, 'tock', 0.9, 0, 0.9],
        [1.5, 'tock', 0.8, 0, 0.75],
        [
          2.8,
          () => {
            SND.play('tock', 0.9, 0, 0.55);
            SND.hush('works', 0.1);
            SND.breath(0, 0.05);
            SND.hush('tension', 0.1);
          }
        ],
        [
          3.6,
          () => {
            SND.play('gong_hit', 0.9, 0, 0.5);
            thump(0.5);
          }
        ],
        [
          4.3,
          () => {
            SND.play('gong_hit', 1, 0, 0.5);
            thump(0.7);
            SND.mood(1, 0.2);
          }
        ],
        [
          4.9,
          () => {
            SND.play('bolt_zap', 1);
            SND.play('bolt_zap', 0.8, 0.5, 0.7, 0.15);
            SND.play('rock_crumble', 1);
            SND.play('wheel_spin', 1, 0, 0.5);
          }
        ],
        [
          5.9,
          () => {
            thump(1);
            SND.play('dragon_roar', 1, 0, 0.6);
            SND.play('dungeon_boss_appear', 1, 0, 0.65);
            SND.place('works', 0.9, 0.3);
          }
        ]
      ],
      run(r, p) {
        if (p < 6) mute();
        const u = ss(5.7, 6.3, p),
          b = at(p, 3.6, 0.7) + at(p, 4.3, 0.7),
          o = ss(0.6, 2.9, p);
        r.amb = mix(mix(0.4, 0.08, o), AMB, u);
        r.wake = mix(1 - o, 1, u);
        r.lamp = 1 + b;
        r.torch = mix(0.2, 1, u) * (1 - 0.7 * o * (1 - u));
        V.spot(r, 0.5, 0.42, 330, FIRE, b * 0.9);
        V.spot(r, 0.5, 0.6, 200, FIRE, 0.3 * o * (1 - u) + b * 0.6);
        r.shake = b * 0.4 + 0.25 * ss(4.8, 5.6, p) * (1 - u) + at(p, 5.9, 0.7) * 0.9;
        [0.472, 0.528].forEach((x) => V.spot(r, x, 0.193, 46, EL, 1.3 * ss(4.5, 4.7, p) * (0.8 + 0.2 * nz(T * 6))));
        V.rise(r, p, 4.7, 5.8, [0.5, 1.1, 2.2], 1);
        r.sil = 0.92 * (1 - u);
        r.eye = mix(1.8, 0.12, ss(6.2, 6.9, p));
        if (p > 4.7 && p < 6) {
          [
            [0.1, 0.4],
            [0.9, 0.4],
            [0.2, 0.33],
            [0.8, 0.33]
          ].forEach((e, j) => {
            if (nz(T * 9 + j * 5) > 0.5)
              r.front.push(() => {
                const a = rp(e[0], e[1]);
                zap(a[0], a[1], RM.at[0] + rnd(-40, 40), RM.at[1] - 60, EL, 0.8, 2.4, Math.floor(T * 20) + j * 17);
              });
          });
          if (Math.random() < 0.7) burst(0.5, 0.66, 3, E2, { up: 1, w: 150, v: [100, 480] });
        }
        V.ring(r, 0.5, 0.685, 330, EL, ss(4.7, 5, p) * (1 - u) * 0.8);
        V.flash(r, p, 5.9, [0.8, 0.92, 1], 0.5, 0.4);
        V.waves(r, p, [5.9, 6.15], 0.5, 0.5);
      }
    }
  ];

  // ---------- the dial
  const abyss = {
    box: [-450, -450, 4800, 4800],
    h0: -420,
    R: 300,
    mx: 96,
    my: 96,
    alpha: 1,
    flow: { d: [0, 1], v: 0.3, a: 0, fx: 0.02, fy: 0.01, gl: 0, c: [1, 1, 1] }
  };
  const SKY = [
    [0, -1500, -3150, 2500, 1],
    [2, 1350, -3420, 2900, -0.86],
    [1, -150, -4750, 2300, 1.1],
    [2, 1450, 3180, 2600, 1],
    [1, -1500, 3300, 2900, -0.9],
    [0, 150, 4750, 2400, 1.1],
    [1, -3500, -300, 2500, -1],
    [0, 3500, 300, 2500, 1]
  ];
  const EYES = [
    [0.4365, 0.441],
    [0.5645, 0.441]
  ];
  const eyeK = () => op * (0.72 + 0.28 * Math.exp(-bt * 5));
  async function hop(w, b, ms, arc) {
    const a = [hero.x, hero.y, hero.h === undefined ? heightAt(hero.x, hero.y) : hero.h];
    hero.walk = 2;
    hero.dir = b[0] > a[0] ? 1 : -1;
    SND.play('swing_whoosh', 0.7, 0, 1);
    await w(
      tween(
        ms,
        (k) => {
          hero.x = mix(a[0], b[0], k);
          hero.y = mix(a[1], b[1], k);
          hero.h = mix(a[2], b[2], k) + arc * Math.sin(k * Math.PI);
          hero.lean = 0.22 * Math.sin(k * Math.PI * 2) * hero.dir;
        },
        (k) => k
      )
    );
    hero.lean = 0;
    SND.play('footstep_stone', 1, 0, 0.8);
    for (let j = 0; j < 9; j++) ember(b[0] + rnd(-14, 14), b[1], b[2], [0.6, 0.5, 0.4], { vx: rnd(-90, 90), vy: rnd(-60, 0), g: 160, l: 0.6 });
  }
  WORLD('clockwork_citadel', {
    bosses,
    places,
    way,
    rooms,
    omen,
    abyss,
    pics: { gears: 'gears.webp', hand: 'hand.webp' },
    bridge: [
      null,
      'The second hour',
      'The third hour',
      'The fourth hour',
      'The fifth hour',
      'The sixth hour',
      'The seventh hour',
      'The eighth hour',
      'The ninth hour',
      'The tenth hour',
      'Midnight'
    ],
    rises: 'strikes',
    rest: 'The lamps stay lit. Only ash and your sword are left.',
    loops: ['works', 'tesla'],
    hits: ['turn', 'midnight', 'tick', 'tock'],
    bed: 'works',
    bedVol: 0.34,
    beat: 0.5,
    ownBeat: 1,
    go: 'Wind it up',
    deeper: 'Next hour',
    last: 'Let it strike',
    hello: 'Drag to look around. Your torch carries a charge.',
    quiet: 'It runs backwards now',
    listen: 'He is counting back.',
    firstLine: 'The soul drops into the works. Somewhere a gear begins to turn.',
    lastLine: 'You were not killing them. You were winding him up.',
    sinkTo: [0.5, 0.3, undefined, 0.56],
    clear: [0.018, 0.013, 0.01],
    deepAmb: [0.92, 0.82, 0.7],
    deepNear: 0.56,
    deepFog: [0.05, 0.038, 0.028],
    deepMist: 0.22,
    fogC: [0.07, 0.055, 0.045],
    under: [0.34, 0.2, 0.07],
    haze: 0.5,
    mists: 0,
    sway: 2.6,
    lv: [0.62, 0.64, 0.57, 0.37, 0.28],
    soulC: [0.45, 0.95, 1.6],
    touch: { c: [0.86, 1.12, 1.5], r: 330, h: 80, halo: [0.45, 0.85, 1.5], ember: [0.55, 0.85, 1], em: [0.03, 0.08, 0.16, 0.9] },
    touchIn: [0.9, 1.1, 1.45],
    lantern: [1.5, 1, 0.55],
    moth: ['own', 'fly'],
    look: { vig: 0.62, gain: [1.05, 1, 0.93] },
    lookIn: { vigIn: 0.6, gain: [1.04, 1, 0.94] },
    air: [
      { n: 26, s: [0.7, 1.6], c: [1.3, 0.8, 0.32], a: 0.5, vx: 6, vy: -14, sway: 12, tw: 1.4, halo: 4 },
      { n: 34, s: [0.5, 1.3], c: [0.46, 0.42, 0.36], a: 0.42, vx: -5, vy: 8, sway: 12, add: 0 }
    ],
    airIn: [
      { n: 22, s: [0.7, 1.7], c: [1.35, 0.8, 0.3], a: 0.5, vx: 6, vy: -18, sway: 14, tw: 1.5, halo: 4 },
      { n: 30, s: [0.5, 1.4], c: [0.46, 0.43, 0.38], a: 0.4, vx: -5, vy: 7, sway: 12, add: 0 }
    ],
    run: [
      [1, 3],
      [3, 2],
      [6, 3],
      [8, 3]
    ].map((e) => ({ n: e[0], k: e[1], s: [50, 110], z: 16, idle: 'mouse0', run: ['mouse1', 'mouse2'], fps: 9 })),
    fly: [
      { n: 0, k: 2, r: [110, 230], h: [90, 180], z: 26, frames: ['bird1', 'bird2', 'bird3', 'bird2'], fps: 8 },
      { n: 4, k: 2, r: [110, 220], h: [100, 190], z: 26, frames: ['bird1', 'bird2', 'bird3', 'bird2'], fps: 8 },
      { n: 7, k: 5, r: [120, 280], h: [80, 200], z: 28, frames: ['bird1', 'bird2', 'bird3', 'bird2'], fps: 8 },
      { n: 5, k: 3, r: [70, 190], h: [50, 130], z: 18, frames: ['fly'], flap: 26 },
      { n: 9, k: 3, r: [120, 260], h: [90, 200], z: 26, frames: ['bird1', 'bird2', 'bird3', 'bird2'], fps: 8 }
    ],
    // ---- the camera never leaves the clock
    zmin: () => VW / 4700,
    wholeOf: () => ({ x: CX, y: CY, z: VW / 4700, h: 0 }),
    limit() {
      const m = VW / 4700;
      cam.z = clamp(cam.z, m, ZH() * 2.1);
      const R = mix(40, 1730, ss(m, ZH() * 0.5, cam.z)),
        dx = cam.x - CX,
        dy = cam.y - CY,
        d = Math.hypot(dx, dy);
      if (d > R) {
        cam.x = CX + (dx * R) / d;
        cam.y = CY + (dy * R) / d;
      }
    },
    titleCam(t) {
      cam.x = CX;
      cam.y = CY - 130;
      cam.z = ZH() * (0.34 + 0.02 * Math.sin(t * 0.2));
      cam.h = 0;
      op = 0.5 * ss(1, 3.4, t);
    },
    setup() {
      hand = HOUR(cur());
      rev = 1;
      rate = 1;
      midnight = 0;
      riding = held = 0;
      jaw = 0;
      fall = null;
      [
        [0.376, 0.28],
        [0.376, 0.745],
        [0.76, 0.385],
        [0.76, 0.64]
      ].forEach((e, j) =>
        lamps.push({ k: 'c0', n: 0, x: CX, y: CY, h: HB + 40, r: 190, c: [1.4, 0.95, 0.5], p: 0.9, id: 0.05 + j * 0.06, s: 6, i: 0, on: e })
      );
    },
    jumped(n) {
      hand = HOUR(n);
      rev = 1;
      rate = 1;
      midnight = 0;
    },
    tick(dt) {
      bt += dt * rate;
      while (bt >= 1) {
        bt -= 1;
        bn++;
        gp += rev;
        if (T - muteT > 0.3 && !held && view !== 'load') SND.play(bn % 2 ? 'tick' : 'tock', view === 'room' ? 0.2 : 0.13 + 0.016 * won, 0, 1);
      }
      ph = gp - rev * (1 - spring(bt));
      if (!busy && view === 'map') hand += (HOUR(cur()) - hand) * Math.min(1, dt * 6);
      if (!held && view !== 'load') op += ((won >= 10 ? 1.25 : 0.16 + 0.07 * won + Math.max(0, power - powerT) * 0.9) - op) * Math.min(1, dt * 2);
      const c = Math.cos(ang(hand)),
        s = Math.sin(ang(hand));
      for (const l of lamps)
        if (l.on) {
          const a = (l.on[0] - HUB) * LEN,
            b = ((l.on[1] - 0.514) * LEN * 878) / 2048;
          l.x = CX + c * a - s * b;
          l.y = CY + s * a + c * b;
        }
      hero.carried = riding === 1;
      if (riding) {
        if (riding === 1) {
          const p = onHand(hand);
          hero.dir = p[0] > hero.x + 0.2 ? 1 : p[0] < hero.x - 0.2 ? -1 : hero.dir;
          hero.x = p[0];
          hero.y = p[1];
          hero.h = HB + 18;
        }
        const q = Math.min(1, dt * 5);
        cam.x += (mix(hero.x, CX, -0.06) - cam.x) * q;
        cam.y += (mix(hero.y, CY, -0.06) - 26 - cam.y) * q;
        cam.z += (ZH() * 0.98 - cam.z) * Math.min(1, dt * 2.4);
        cam.h += (0 - cam.h) * q;
      }
    },
    // giant wheels in the dark carry the whole thing
    sky() {
      const p = proj(CX, CY, -700),
        f = 1 - near;
      glow(p[0], p[1], 3300 * p[2], [0.55, 0.33, 0.13], 0.34);
      for (const e of SKY) {
        const x = CX + e[1],
          y = CY + e[2],
          d = 0.1 + 0.06 * nz(T * 0.2 + e[1]);
        gear(e[0], x, y, -900, e[3], ph * 0.03 * e[4], [d * 1.5, d * 1.12, d * 0.78], 1, 0);
      }
      if (f > 0.05)
        for (let i = 0; i < 6; i++) {
          const q = proj(CX + (hash(i) - 0.5) * 5200 + Math.sin(T * 0.07 + i) * 300, CY + (i % 2 ? 1 : -1) * (2700 + 1500 * hash(i + 9)), -500);
          quad(glowTex, 0, q[0], q[1], 3400 * q[2], 1500 * q[2], 0.1, 0, 0, 1 / 3, 1, 0.05, 0.036, 0.026, 0.5 * f);
        }
    },
    deepRig: () => {
      const a = proj(CX, 1700, -420),
        tx = ptr.on ? ptr.x : proj(hero.x, hero.y)[0],
        ty = ptr.on ? ptr.y : proj(hero.x, hero.y)[1];
      gz[0] += (clamp((tx - a[0]) / VW, -1, 1) - gz[0]) * 0.06;
      gz[1] += (clamp((ty - a[1]) / VH, -1, 1) - gz[1]) * 0.06;
      return [
        [0.5, 0.42, 0.17, gz[0] * 0.008, gz[1] * 0.005 - jaw * 0.004, gz[0] * 0.02, 0],
        [0.5, 0.643, 0.068, 0, jaw * 0.02, 0, 0],
        [0.5, 0.85, 0.2, 0, 0.0012 * Math.sin(T * 0.8), 0, 8 * Math.sin(T * 0.8)]
      ];
    },
    deepOpt: () => ({ emit: 0.3 + 0.5 * op }),
    deep(dt) {
      const n = won >= 10 || midnight ? 12 : HOUR(cur()),
        e = eyeK();
      for (let h = 1; h <= 12; h++) {
        const on = midnight ? h <= midnight : h <= n,
          a = ang(h),
          p = deepAt(0.5 + 0.4065 * Math.cos(a), 0.5 + 0.4065 * Math.sin(a), -380);
        if (on) {
          glow(p[0], p[1], 260 * p[2], BR, 0.34 + 0.12 * Math.exp(-bt * 5));
          line(
            p[0] - Math.cos(a) * 88 * p[2],
            p[1] - Math.sin(a) * 88 * p[2],
            p[0] + Math.cos(a) * 88 * p[2],
            p[1] + Math.sin(a) * 88 * p[2],
            46 * p[2],
            [1, 0.72, 0.32],
            0.34
          );
        }
      }
      EYES.forEach((q, j) => {
        const p = deepAt(q[0] + gz[0] * 0.013, q[1] + gz[1] * 0.008, hk(q[0], q[1]) + 6),
          k = p[2];
        glow(p[0], p[1], 330 * k * (0.6 + 0.4 * op), EL, 0.75 * e);
        glow(p[0], p[1], 110 * k, [0.8, 1.2, 1.7], 0.9 * e);
        dot(p[0], p[1], 21 * k * (0.7 + 0.4 * op), [1, 1.3, 1.6], Math.min(1, e * 1.4));
        if (op > 0.5 && Math.random() < dt * 3 * op)
          ember(p[0], p[1], 0, E2[1], { scr: 1, vx: rnd(-20, 20), vy: rnd(-60, -10), l: 1, s: rnd(0.8, 2) });
      });
      if (jaw > 0.05) {
        const p = onBody(0.501, 0.5785),
          k = p[2],
          b = 0.85 + 0.15 * nz(T * 11);
        flare(p[0], p[1], 700 * k, 190 * k, EL, jaw * 0.75 * b);
        flare(p[0], p[1], 520 * k, (34 + 40 * jaw) * k, [0.9, 1.3, 1.7], jaw * 1.1 * b);
      }
      if (op > 0.3 && nz(T * 3) > 0.74) {
        const a = deepAt(...EYES[0], -260),
          b = deepAt(...EYES[1], -260);
        zap(a[0], a[1], b[0], b[1], EL, 0.5 * op, 1.4, Math.floor(T * 18));
      }
      wheels();
      hands();
    },
    // every place stands on wheels of its own
    before(n) {
      const q = GEO['c' + n],
        k = q[2] / 640,
        r = wk[n] > 0.5 ? ph : 0;
      [
        [0.17, 0.8, 170, 0, 1],
        [0.83, 0.79, 190, 2, -1],
        [0.5, 0.925, 160, 1, 1],
        [0.34, 0.895, 120, 2, -1.4],
        [0.68, 0.89, 130, 0, -1.3]
      ].forEach((e, j) => {
        const x = q[0] + e[0] * q[2],
          y = q[1] + e[1] * q[3],
          c = litAt(
            x,
            y,
            0,
            lit(n).map((v) => v * 0.72)
          );
        gear(e[3], x, y, -52 - j * 5, e[2] * k, r * 0.2 * e[4] + n + j, c);
      });
    },
    finger: arcs,
    mount(p) {
      shadowAt(p[0], p[1], 44 * p[2], 0.7 * hero.a * hero.v);
      if (riding) {
        glow(p[0], p[1] - 34 * p[2], 170 * p[2], [1.3, 0.78, 0.32], 0.42);
        glow(p[0], p[1] - 40 * p[2], 60 * p[2], [1.4, 0.95, 0.5], 0.35);
      }
    },
    over() {
      if (!fall) return;
      const e = GAP[fall.n - 1],
        q = e.W[0],
        h = mix(980, q[3], fall.k);
      gear(q[0], q[1], q[2], h, q[4], ph * 0.13 * e.s + (1 - fall.k) * 3.4 * e.s, wheelC(fall.n, q[1], q[2], q[3], true), Math.min(1, fall.k * 5), 0);
    },
    stir() {
      SND.play('wheel_spin', 0.4, rnd(-0.6, 0.6), 0.6);
      SND.play('chain_rattle', 0.3, rnd(-0.6, 0.6), 0.7);
      tween(1200, (k) => {
        shake = 0.16 * (1 - k);
      });
      const e = GAP[Math.floor(rnd(openW))],
        q = e.W[0];
      for (let j = 0; j < 30; j++)
        ember(q[1] + rnd(-200, 200), q[2] + rnd(-200, 200), q[3] + 20, B2[j % 3], {
          vx: rnd(-160, 160),
          vy: rnd(-160, 60),
          g: 240,
          l: rnd(0.4, 1.1),
          s: rnd(1, 2.6)
        });
    },
    // twelve. One. Two. The hand looks for you
    async intro(w) {
      const c = cur(),
        last = HOUR(c);
      held = 1;
      hand = 0;
      op = 0;
      woken = -1;
      wk.fill(0);
      Object.assign(cam, { x: CX, y: CY, z: VW / 4700, h: 0 });
      tween(1700, (k) => {
        blackout = 1 - k;
      });
      await w(pause(1500));
      for (let k = 0; k < 2; k++) {
        SND.play(k ? 'tock' : 'tick', 1);
        shake = 0.12;
        bt = 0;
        bn++;
        gp++;
        await w(pause(780));
      }
      shake = 0;
      SND.play('thunder_rumble', 0.5);
      await w(
        tween(1100, (k) => {
          op = 0.9 * k;
        })
      );
      await w(pause(420));
      woken = 0;
      await w(fly({ x: CX, y: CY - 1380, z: ZH() * 0.6, h: 0 }, 1500));
      SND.play('turn', 0.8);
      const ms = last > 6 ? 330 : 520;
      for (let h = 1; h <= last; h++) {
        const a = { ...cam },
          p = h - 1;
        SND.play(h % 2 ? 'tick' : 'tock', 1);
        SND.play('anvil_strike', 0.3, 0, 0.6);
        if (p <= c && h !== 11) {
          woken = Math.max(woken, Math.min(p, c));
          SND.play('torch_ignite', 0.35);
        }
        await w(
          tween(
            ms,
            (k) => {
              hand = h - 1 + spring(k);
              const g = ang(h - 1 + ss(0, 1, k)),
                R = 1420;
              cam.x = mix(a.x, CX + R * Math.cos(g), ss(0, 0.5, k));
              cam.y = mix(a.y, CY + R * Math.sin(g), ss(0, 0.5, k));
              shake = 0.22 * (1 - k);
            },
            (k) => k
          )
        );
      }
      hand = last;
      woken = c;
      shake = 0;
      held = 0;
      await w(fly(home(c), 900));
    },
    // the missing wheel falls into its gap, and one more part of him starts to turn
    async bear(w, n) {
      const e = GAP[n - 1],
        q = e.W[0];
      await w(fly({ x: mix(q[1], CX, 0.05), y: mix(q[2], CY, 0.05), z: ZH() * 0.8, h: 0 }, 1100));
      say(W.bridge[n], 2400);
      await w(pause(260));
      SND.play('swing_whoosh', 1, 0, 0.4);
      fall = { n, k: 0 };
      await w(
        tween(
          680,
          (k) => {
            fall.k = k;
          },
          (k) => k * k
        )
      );
      fall = null;
      openW = n;
      thump(1);
      SND.play('anvil_strike', 1, 0, 0.5);
      SND.play('chain_rattle', 0.7);
      SND.play('wheel_spin', 0.9, 0, 0.7, 0.2);
      tween(700, (k) => {
        shake = 0.75 * (1 - k);
      });
      for (let j = 0; j < 46; j++) {
        const a = rnd(6.28),
          v = rnd(120, 520);
        ember(q[1] + Math.cos(a) * 230, q[2] + Math.sin(a) * 230, q[3], B2[j % 3], {
          vx: Math.cos(a) * v,
          vy: Math.sin(a) * v,
          g: 200,
          l: rnd(0.4, 1.2),
          s: rnd(1.2, 3.4)
        });
      }
      bt = 0.99;
      await w(pause(1250));
    },
    // the hand carries the hero, tick by tick
    async travelBy(w, i, n) {
      const a = HOUR(i),
        b = HOUR(n),
        N = (b - a) * 5,
        last = n === 10;
      flight = null;
      const go = fly({ x: hero.x, y: hero.y - 30, z: ZH() * 0.9, h: 0 }, 700);
      await w(go);
      riding = 2;
      await w(hop(w, [...onHand(a), HB + 18], 860, 270));
      SND.play('anvil_strike', 0.5, 0, 0.8);
      riding = 1;
      await w(pause(260));
      SND.play('turn', 1);
      held = 1;
      for (let k = 1; k <= N; k++) {
        const h0 = hand,
          h1 = a + k / 5;
        bt = 0;
        bn++;
        gp += rev;
        SND.play(k % 2 ? 'tick' : 'tock', 1, 0, last ? 1 + k * 0.03 : 1);
        SND.play('anvil_strike', 0.22, 0, 0.6);
        await w(
          tween(
            last ? 430 - 14 * k : 440,
            (q) => {
              hand = mix(h0, h1, spring(q));
              shake = 0.24 * (1 - q);
              spin = 0.035 * Math.sin((Math.PI * (k - 1 + q)) / N);
            },
            (q) => q
          )
        );
        for (let j = 0; j < 7; j++) {
          const p = onHand(hand, rnd(1130, 1280));
          ember(p[0], p[1], HB, B2[j % 3], { vx: rnd(-120, 120), vy: rnd(-120, 40), g: 240, l: rnd(0.3, 0.8), s: rnd(1, 2.4) });
        }
        if (last && k === 5) {
          say('Eleven. Nobody lives at eleven.', 2600);
          SND.breath(0.1);
          await w(
            tween(900, (q) => {
              blackout = 0.72 * Math.sin(q * Math.PI);
            })
          );
          blackout = 0;
          SND.breath(1, 1);
        }
        if (woken < n && k >= N * 0.6) {
          woken = n;
          SND.play('torch_ignite', 0.8);
          SND.play('creature_growl', 0.6, 0, 0.8);
        }
      }
      spin = 0;
      shake = 0;
      hand = b;
      const s = wayPts(n, 's')[0];
      riding = 2;
      await w(hop(w, [s[0], s[1], heightIn(n, WAY[n].s[0], WAY[n].s[1]) + 2], last ? 900 : 780, 240));
      riding = 0;
      held = 0;
      hero.walk = 0;
      hero.h = undefined;
      hero.place = n;
      woken = n;
      await w(fly(home(n), 800));
    },
    // midnight. Everything stops, and then it starts to go the other way
    async finale(w) {
      held = 1;
      await w(fly({ x: CX, y: CY - 60, z: ZH() * 0.3, h: 0 }, 2600));
      say('Midnight.', 4200);
      SND.play('midnight', 1);
      SND.hush('works', 0.4);
      SND.breath(0, 0.4);
      rate = 0;
      for (let h = 1; h <= 12; h++) {
        midnight = h;
        op = 0.5 + h * 0.05;
        SND.play('gong_hit', 0.35 + 0.04 * h, 0, 0.62);
        shake = 0.3;
        await w(
          tween(330, (k) => {
            shake = 0.3 * (1 - k);
          })
        );
      }
      await w(pause(1300));
      rev = -1;
      rate = 0.4;
      SND.play('wheel_spin', 1, 0, 0.5);
      SND.play('turn', 1, 0, 0.8);
      SND.place('works', 1, 0.5);
      tween(3600, (k) => {
        rate = 0.4 + 6 * Math.sin(k * Math.PI);
      });
      tween(3600, (k) => {
        hand = 12 - 12 * k;
      });
      await w(
        tween(1700, (k) => {
          op = 1.1 + 0.7 * k;
          shake = 0.3 * k;
        })
      );
      say('The hands go back. He does not.', 4400);
      SND.play('dragon_roar', 1, 0, 0.42);
      SND.play('thunder_rumble_2', 1);
      await w(
        tween(
          1900,
          (k) => {
            jaw = Math.sin(Math.min(1, k * 1.25) * Math.PI);
            shake = 0.75 * (1 - k);
          },
          (k) => k
        )
      );
      jaw = 0;
      hand = 12;
      rate = 1;
      SND.breath(1, 1.4);
      await w(fly({ x: CX, y: CY, z: VW / 4700, h: 0 }, 3600));
      held = 0;
      await w(pause(1200));
    }
  });
})();
