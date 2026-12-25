// Scorched Mines: a real shaft. Ten ledges on a spiral, each deeper than the last, and at the bottom an eye that follows your finger.
(() => {
  const LAVA = { d: [0.1, 1], v: 1, a: 5, fx: 0.1, fy: 0.045, gl: 0.8, c: [1.3, 0.6, 0.2], e: 1.2 },
    FIRE = [1.5, 0.66, 0.2],
    RED = [1.6, 0.42, 0.18],
    F2 = [
      [1, 0.6, 0.2],
      [1, 0.82, 0.4],
      [1, 0.4, 0.1]
    ];
  const bosses = [
    {
      place: 'The Lunch Room',
      lore: 'The table is still set for the whole shift. The rats sit closest to the candles.',
      eye: [1.5, 0.9, 0.3],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.95, 0.6],
      rig: RIG([
        [0.15, 0.3, 0.16, 0.03, 0.014, 0.12, 1.8],
        [0.3, 0.1, 0.12, 0.03, 0.02, 0.16, 2.1, 1],
        [0.82, 0.55, 0.14, 0.01, 0.012, 0.05, 1.7, 0.6],
        [0.4, 0.4, 0.2, 0, 0.01, 0, 1.7],
        [0.6, 0.9, 0.08, 0, 0.012, 0.05, 1.9, 2, 1]
      ])
    },
    {
      place: 'The Wash House',
      lore: 'They came here to wash the mine off. One of the tubs kept what it washed.',
      eye: [1.4, 0.8, 0.3],
      glow: 0.35,
      rig: RIG([
        [0.5, 0.2, 0.2, 0.012, 0.014, 0.05, 1.4],
        [0.85, 0.4, 0.14, 0.02, 0.018, 0.14, 1.6, 1],
        [0.12, 0.65, 0.14, 0.016, 0.016, 0.1, 1.5, 2],
        [0.5, 0.6, 0.25, 0.006, 0.01, 0, 1.3, 0.5]
      ])
    },
    {
      place: 'The Pay Office',
      lore: 'He docked them for every lamp they lit. Nobody has been paid since.',
      eye: [1.4, 0.9, 0.4],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.95, 0.6],
      rig: RIG([
        [0.56, 0.3, 0.13, 0.008, 0.008, 0.06, 1],
        [0.28, 0.15, 0.16, 0.012, 0.012, 0.05, 1.2, 1],
        [0.82, 0.3, 0.16, 0.016, 0.016, 0.08, 1.2, 1.3],
        [0.5, 0.6, 0.16, 0.004, 0.007, 0.02, 1, 0.5],
        [0.62, 0.12, 0.07, 0.02, 0.02, 0.2, 2.4]
      ])
    },
    {
      place: 'The Geode',
      lore: 'They broke it open for the red stones. It had not finished hatching.',
      eye: [1.5, 0.7, 0.2],
      glow: 0.45,
      rig: RIG([
        [0.3, 0.58, 0.14, 0.008, 0.008, 0.06, 1.1],
        [0.75, 0.45, 0.2, 0, 0.012, 0, 1.3, 0.5],
        [0.08, 0.85, 0.1, 0.012, 0.012, 0.06, 1.4, 1],
        [0.9, 0.8, 0.12, 0.008, 0.008, 0.04, 1.4, 2],
        [0.6, 0.9, 0.1, 0, 0.012, 0.03, 1.6, 1, 1]
      ])
    },
    {
      place: 'The Gas Pocket',
      lore: 'The canaries fell silent one by one. Then something else began to hum.',
      eye: [1.5, 0.7, 0.2],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.95, 0.6],
      rig: RIG([
        [0.68, 0.25, 0.16, 0.01, 0.01, 0.07, 1.1],
        [0.08, 0.6, 0.14, 0.018, 0.016, 0.1, 1.3, 1],
        [0.88, 0.55, 0.13, 0.018, 0.016, 0.1, 1.3, 2.3],
        [0.4, 0.15, 0.12, 0.014, 0.018, 0.08, 2, 0.6],
        [0.4, 0.5, 0.18, 0, 0.008, 0, 1.1]
      ])
    },
    {
      place: 'The Coal Nest',
      lore: 'A drill the size of a chapel stopped here, because something had laid eggs in it.',
      eye: [1.5, 0.8, 0.25],
      flame: 1,
      glow: 0.45,
      fire: [1.2, 0.92, 0.6],
      rig: RIG([
        [0.15, 0.2, 0.18, 0.014, 0.024, 0.14, 1.7],
        [0.82, 0.18, 0.14, 0.014, 0.02, 0.14, 1.7, 0.3],
        [0.55, 0.28, 0.14, 0.008, 0.01, 0.05, 1.1, 1],
        [0.88, 0.42, 0.16, 0.02, 0.016, 0.06, 3, 0.5],
        [0.12, 0.85, 0.14, 0.02, 0.01, 0.1, 1.2, 2],
        [0.55, 0.7, 0.18, 0, 0.008, 0, 1.1]
      ])
    },
    {
      place: 'The Sealed Door',
      lore: 'The chains are on our side of the door.',
      eye: [1.5, 0.7, 0.2],
      glow: 0.55,
      rig: RIG([
        [0.55, 0.22, 0.12, 0.005, 0.007, 0.04, 0.8],
        [0.2, 0.55, 0.17, 0.008, 0.01, 0.04, 0.9, 1],
        [0.85, 0.55, 0.2, 0.008, 0.008, 0.03, 0.8, 2],
        [0.5, 0.45, 0.2, 0, 0.007, 0, 0.8, 0.4]
      ])
    },
    {
      place: 'The Ember Stage',
      lore: 'Rows of empty boots watch her dance. None of them left early.',
      eye: [1.5, 0.8, 0.3],
      flame: 1,
      glow: 0.5,
      float: 1,
      fire: [1.25, 0.95, 0.6],
      rig: RIG([
        [0.5, 0.15, 0.2, 0.02, 0.012, 0.08, 1.5],
        [0.8, 0.3, 0.13, 0.016, 0.018, 0.1, 1.5, 1],
        [0.2, 0.45, 0.13, 0.016, 0.014, 0.1, 1.3, 2],
        [0.12, 0.35, 0.16, 0.02, 0.02, 0.08, 1.2, 0.6],
        [0.5, 0.72, 0.16, 0.016, 0.008, 0.06, 1.1],
        [0.7, 0.65, 0.16, 0.02, 0.014, 0.06, 1.3, 2.4]
      ])
    },
    {
      place: 'The Machine Hall',
      lore: 'They fed it coal, then timber, then the night shift.',
      eye: [1.5, 0.8, 0.2],
      flame: 1,
      glow: 0.5,
      fire: [1.2, 0.92, 0.6],
      rig: RIG([
        [0.4, 0.4, 0.2, 0.003, 0.007, 0.01, 9],
        [0.85, 0.3, 0.14, 0.005, 0.008, 0.03, 9, 1],
        [0.5, 0.06, 0.14, 0.02, 0.02, 0.1, 3],
        [0.35, 0.62, 0.12, 0, 0.006, 0, 7, 0.5]
      ])
    },
    {
      place: 'The Molten Court',
      lore: 'He rarely sits on the throne. He prefers the view down the shaft.',
      eye: [1.5, 0.8, 0.25],
      glow: 0.5,
      rig: RIG([
        [0.5, 0.22, 0.12, 0.006, 0.007, 0.05, 0.8],
        [0.8, 0.22, 0.16, 0.012, 0.012, 0.05, 0.9, 1],
        [0.75, 0.55, 0.2, 0.016, 0.008, 0.04, 1.1, 2],
        [0.18, 0.5, 0.14, 0.008, 0.01, 0.04, 0.9, 0.6],
        [0.5, 0.5, 0.16, 0, 0.008, 0, 0.8]
      ])
    }
  ];
  const D = [1, 0.88, 0.78];
  const places = [
    { day: [1, 0.92, 0.84], foot: [0.55, 0.56] },
    { foot: [0.5, 0.62], size: 222, day: D },
    { foot: [0.56, 0.56], size: 222, day: D, more: [[0.6, 0.28, 0.5, 280, [1.4, 0.55, 0.16], 0.7, 0.4]] },
    { foot: [0.4, 0.635], size: 238, day: [1, 0.9, 0.76] },
    { foot: [0.44, 0.59], size: 228, day: [1.02, 0.84, 0.8], more: [[0.58, 0.28, 0.3, 300, [1.4, 0.3, 0.24], 0.8, 0.4]] },
    { foot: [0.47, 0.54], size: 226, day: D },
    { foot: [0.5, 0.635], size: 232, day: D, more: [[0.5, 0.33, 0.4, 260, [1.5, 0.45, 0.2], 0.8, 0.5]] },
    { foot: [0.55, 0.61], size: 246, day: [0.9, 0.9, 0.92], more: [[0.6, 0.3, 0.4, 280, [1.5, 0.4, 0.14], 0.8, 0.4]] },
    { foot: [0.5, 0.565], size: 232, day: [1.04, 0.86, 0.78] },
    { foot: [0.5, 0.57], size: 240, day: D },
    { foot: [0.48, 0.585], size: 312, day: [1.04, 0.9, 0.76], more: [[0.6, 0.3, 0.5, 380, [1.5, 0.85, 0.3], 0.9, 0.3]] }
  ];
  places.forEach((p, n) => {
    p.flow = LAVA;
    p.mist = 0.16;
    p.opt = () => {
      const d = clamp((cam.h - GEO['c' + n][5]) / 1700, 0, 1);
      return { amb: mul(lit(n), 1 - 0.5 * d), under: mul([1, 0.36, 0.08], 0.25 + 0.9 * op * (1 - bl)), haze: 0.25 + 0.3 * d };
    };
  });
  const way = [
    {
      in: [[0.42, 0.47]],
      s: [0.55, 0.53],
      out: [
        [0.75, 0.62],
        [0.93, 0.7]
      ]
    },
    {
      in: [
        [0.05, 0.66],
        [0.18, 0.59]
      ],
      s: [0.3, 0.51],
      out: [
        [0.42, 0.455],
        [0.5, 0.44],
        [0.6, 0.455],
        [0.7, 0.5],
        [0.82, 0.58],
        [0.95, 0.65]
      ]
    },
    {
      in: [
        [0.55, 0.08],
        [0.42, 0.17],
        [0.42, 0.4]
      ],
      s: [0.32, 0.47],
      out: [
        [0.45, 0.6],
        [0.62, 0.64],
        [0.75, 0.71],
        [0.87, 0.77]
      ]
    },
    {
      in: [
        [0.9, 0.5],
        [0.84, 0.57],
        [0.76, 0.63]
      ],
      s: [0.68, 0.66],
      out: [
        [0.5, 0.7],
        [0.32, 0.64],
        [0.2, 0.52],
        [0.06, 0.46]
      ]
    },
    {
      in: [
        [0.95, 0.65],
        [0.82, 0.6],
        [0.72, 0.54]
      ],
      s: [0.675, 0.487],
      out: [
        [0.63, 0.44],
        [0.45, 0.42],
        [0.32, 0.41],
        [0.24, 0.35],
        [0.14, 0.3]
      ]
    },
    {
      in: [
        [0.2, 0.78],
        [0.3, 0.72],
        [0.4, 0.685]
      ],
      s: [0.5, 0.67],
      out: [
        [0.62, 0.66],
        [0.72, 0.61],
        [0.745, 0.53],
        [0.69, 0.45],
        [0.7, 0.4],
        [0.78, 0.36],
        [0.86, 0.32]
      ]
    },
    {
      in: [
        [0.04, 0.66],
        [0.13, 0.61]
      ],
      s: [0.2, 0.53],
      out: [
        [0.2, 0.42],
        [0.24, 0.34],
        [0.74, 0.34],
        [0.77, 0.45],
        [0.8, 0.56],
        [0.96, 0.66]
      ]
    },
    {
      in: [
        [0.16, 0.36],
        [0.29, 0.41],
        [0.24, 0.48]
      ],
      s: [0.17, 0.55],
      out: [
        [0.24, 0.65],
        [0.38, 0.715],
        [0.58, 0.8]
      ]
    },
    {
      in: [
        [0.85, 0.22],
        [0.7, 0.23],
        [0.56, 0.2],
        [0.36, 0.44]
      ],
      s: [0.27, 0.455],
      out: [
        [0.15, 0.41],
        [0.05, 0.39]
      ]
    },
    {
      in: [
        [0.95, 0.42],
        [0.84, 0.47]
      ],
      s: [0.73, 0.52],
      out: [
        [0.6, 0.6],
        [0.42, 0.66],
        [0.3, 0.72],
        [0.2, 0.78]
      ]
    },
    { in: [[0.05, 0.68]], s: [0.23, 0.655], out: [] }
  ];
  const RL = { d: [0, 1], v: 1.2, a: 5, fx: 0.09, fy: 0.03, gl: 0.9, c: [1.3, 0.6, 0.2], e: 1.25 };
  const rooms = [
    null,
    {
      foot: [0.47, 0.635],
      size: 388,
      day: D,
      rim: [1.4, 0.9, 0.45],
      torch: [1.15, 0.8, 0.5],
      more: [[0.5, 0.41, 0.1, 460, [1.35, 0.95, 0.5], 0.8, 0.4]]
    },
    {
      foot: [0.5, 0.63],
      size: 392,
      day: D,
      rim: [1.4, 0.7, 0.3],
      torch: [1.15, 0.8, 0.5],
      more: [
        [0.5, 0.43, 0.1, 480, FIRE, 1, 0.4],
        [0.5, 0.22, 0.1, 420, [0.85, 0.9, 0.95], 0.7, 0.1]
      ]
    },
    {
      foot: [0.47, 0.64],
      size: 422,
      day: [1, 0.88, 0.74],
      rim: [1.4, 0.6, 0.3],
      torch: [1.15, 0.8, 0.5],
      more: [[0.5, 0.43, 0.1, 440, RED, 0.9, 0.4]]
    },
    {
      foot: [0.5, 0.63],
      size: 420,
      day: [1.04, 0.84, 0.8],
      rim: [1.5, 0.4, 0.25],
      torch: [1.1, 0.78, 0.52],
      more: [[0.5, 0.46, 0.1, 560, [1.5, 0.45, 0.2], 1.1, 0.4]]
    },
    { foot: [0.5, 0.61], size: 406, day: D, rim: [1.4, 0.65, 0.25], torch: [1.1, 0.78, 0.5], more: [[0.5, 0.37, 0.1, 520, FIRE, 1.1, 0.5]] },
    {
      foot: [0.5, 0.655],
      size: 416,
      day: [1.04, 0.84, 0.78],
      rim: [1.5, 0.5, 0.25],
      torch: [1.1, 0.78, 0.5],
      more: [[0.5, 0.43, 0.1, 560, [1.5, 0.42, 0.2], 1.1, 0.5]]
    },
    {
      foot: [0.52, 0.64],
      size: 436,
      day: [0.92, 0.9, 0.92],
      rim: [1.4, 0.55, 0.25],
      torch: [1.1, 0.82, 0.56],
      more: [[0.5, 0.4, 0.1, 460, [1.5, 0.4, 0.14], 0.9, 0.4]]
    },
    {
      foot: [0.5, 0.555],
      size: 388,
      day: [1.04, 0.86, 0.78],
      rim: [1.5, 0.8, 0.35],
      torch: [1.15, 0.8, 0.48],
      more: [[0.5, 0.5, 0.2, 460, [1.4, 0.75, 0.3], 0.9, 0.4]]
    },
    { foot: [0.5, 0.635], size: 428, day: D, rim: [1.5, 0.7, 0.25], torch: [1.1, 0.78, 0.5], more: [[0.5, 0.45, 0.1, 540, FIRE, 1.1, 0.4]] },
    {
      foot: [0.5, 0.625],
      size: 420,
      day: [1.04, 0.9, 0.76],
      rim: [1.5, 0.75, 0.25],
      torch: [1.1, 0.8, 0.5],
      more: [
        [0.5, 0.31, 0.1, 620, [1.5, 0.6, 0.16], 1.2, 0.3],
        [0.32, 0.5, 0.3, 260, [1.5, 0.85, 0.3], 0.7, 0.3],
        [0.68, 0.5, 0.3, 260, [1.5, 0.85, 0.3], 0.7, 0.3]
      ]
    }
  ];
  rooms.forEach((r) => {
    if (r) {
      r.flow = RL;
      r.mist = 0.14;
      r.heat = 0.5;
    }
  });
  const omen = [
    null,
    // the candles go out from right to left. What runs under the table carries its own light
    {
      len: 4.9,
      amb: 'crackle',
      cues: [
        [0.5, 'creature_growl', 0.4, 0.6, 2],
        [1.1, 'shell_shuffle', 0.7, 0.5, 1.3],
        [
          1.7,
          () => {
            SND.play('shell_shuffle', 0.9, -0.4, 1.2);
            SND.hush('crackle', 0.3);
          }
        ],
        [2.4, 'creature_growl_2', 0.6, -0.5, 1.8],
        [
          3.5,
          () => {
            thump(0.7);
            SND.play('wood_splinter', 1);
            SND.play('creature_growl_3', 1, 0, 1.4);
            SND.play('dungeon_boss_appear', 0.9, 0, 1.2);
          }
        ]
      ],
      run(r, p) {
        const o = ss(0.4, 1.6, p),
          u = ss(3.4, 3.9, p);
        r.amb = mix(mix(0.5, 0.1, o), AMB, u);
        V.shut(r, Math.max(1 - o, u));
        r.torch = mix(0.3, 1, u);
        V.eyes(
          r,
          p,
          [
            [0.4, 0.37],
            [0.59, 0.375],
            [0.12, 0.56],
            [0.86, 0.52]
          ],
          [1.4, 0.8, 0.3],
          0.5,
          3.2,
          3.2,
          0.25
        );
        V.swarm(r, p, 1.1, {
          n: 16,
          gap: 0.11,
          d: 1.25,
          s: [6, 78],
          f: ['rat1', 'rat2'],
          fps: 11,
          from: [0.5, 0.5],
          wide: 230,
          tall: 24,
          c: [0.62, 0.5, 0.42]
        });
        for (let j = 0; j < 16; j++) {
          const k = (p - 1.1 - j * 0.11) / 1.25;
          if (k > 0.1 && k < 1) {
            const a = rr(j) < 0.5 ? -1 : 1,
              q = rp(0.5, 0.5, 0),
              z = k * k;
            r.front.push(() =>
              glow(
                mix(q[0] + (rr(j + 90) - 0.5) * 230, VW * (0.5 + a * rr(j + 200, 0.1, 1.1)), z),
                mix(q[1], VH * 1.1, z),
                14 + 90 * z,
                [1.4, 0.6, 0.15],
                0.4
              )
            );
          }
        }
        V.leap(r, p, 3.5, 0.5, 0.47, 0.25, 150);
        r.sil = 0.7 * (1 - u);
        V.look(r, p, 3, 4.4);
        if (p > 3.5 && p < 3.62) burst(0.47, 0.64, 10, F2, { up: 1, w: 110 });
      }
    },
    // the bath is drawn. It draws itself up
    {
      len: 5.3,
      amb: 'gas',
      cues: [
        [0.4, 'potion_use', 0.6, 0, 0.6],
        [1, 'acid_hiss', 0.7, -0.4],
        [1.6, 'potion_use', 0.8, 0.3, 0.5],
        [
          2.3,
          () => {
            SND.play('acid_hiss', 1);
            SND.play('creature_growl_2', 0.8, 0, 0.6);
          }
        ],
        [
          3.2,
          () => {
            thump(0.7);
            SND.play('potion_use', 1, 0, 0.4);
          }
        ],
        [
          4,
          () => {
            thump(1);
            SND.play('potion_use', 1, 0, 0.35);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.6, 4.3, p);
        r.amb = mix(0.32, AMB, u);
        r.wake = mix(0.7, 1, u);
        r.torch = mix(0.35, 1, u);
        r.boil = 1 + 2 * ss(0.3, 1.6, p);
        r.lamp = 1 + 0.5 * at(p, 2.3, 1);
        [0.4, 1, 1.6].forEach((t, j) => {
          if (p > t && p < t + 0.1) burst([0.45, 0.55, 0.5][j], 0.42, 5, F2, { up: 1, w: 30, v: [80, 300] });
        });
        if (p < 2.75) {
          r.v = 0.47;
          r.scale = 0.4;
          const k = ss(1.7, 2.7, p);
          r.a = p > 1.7 ? 1 : 0;
          r.dy = (1 - k) * 170;
          r.gy = 1;
          r.gc = [2.2, 0.8, 0.15];
        } else if (p < 3.35) V.leap(r, p, 3.2, 0.45, 0.47, 0.4, 130);
        else {
          V.leap(r, p, 4, 0.55, 0.56, 0.7, 150);
          r.a = 1;
          if (p < 3.45) {
            r.v = 0.56;
            r.scale = 0.7;
          }
        }
        if (p >= 2.75 && p < 3.35) {
          const f = clamp((p - 2.75) / 0.45, 0, 1);
          r.a = 1;
          r.v = mix(0.47, 0.56, f);
          r.scale = mix(0.4, 0.7, f);
        }
        r.sil = 0.35 * (1 - u);
        [3.2, 4].forEach((t) => {
          r.shake += at(p, t, 0.5) * 0.7;
          if (p > t && p < t + 0.1) burst(0.5, t < 3.5 ? 0.56 : 0.63, 10, F2, { up: 1, w: 130, v: [140, 560] });
        });
        V.look(r, p, 2.2, 4.6);
      }
    },
    // the pick is dragged along the bars, slowly, so that you can count them
    {
      len: 5.3,
      amb: 'crackle',
      cues: [
        [0.4, 'pickaxe_hit', 0.5, -0.8, 0.8],
        [0.75, 'pickaxe_hit_2', 0.5, -0.5, 0.8],
        [1.1, 'pickaxe_hit_3', 0.55, -0.2, 0.8],
        [1.45, 'pickaxe_hit', 0.6, 0.2, 0.8],
        [1.8, 'pickaxe_hit_2', 0.6, 0.6, 0.8],
        [
          2.3,
          () => {
            SND.play('torch_ignite', 0.8);
            SND.hush('crackle', 0.1);
          }
        ],
        [2.8, 'footstep_stone', 1, 0, 0.7],
        [3.4, 'footstep_stone_2', 1, 0, 0.7],
        [
          4,
          () => {
            SND.play('pickaxe_hit', 1, 0, 0.6);
            SND.play('anvil_strike', 0.9, 0, 0.7);
            SND.play('dungeon_boss_appear_2', 1);
          }
        ]
      ],
      run(r, p) {
        const o = ss(1.7, 2.2, p),
          u = ss(3.9, 4.4, p);
        r.amb = mix(mix(0.4, 0.06, o), AMB, u);
        r.wake = mix(1 - 0.9 * o, 1, u);
        r.torch = mix(0.3, 1, u);
        [
          [0.4, 0.06],
          [0.75, 0.2],
          [1.1, 0.4],
          [1.45, 0.62],
          [1.8, 0.85]
        ].forEach((e) => {
          if (p > e[0] && p < e[0] + 0.12) burst(e[1], 0.47, 6, F2, { v: [80, 380], w: 10 });
          V.spot(r, e[1], 0.47, 90, FIRE, at(p, e[0], 0.3) * 0.7);
        });
        const L = [2.8, 3.4, 4];
        r.a = ss(2.2, 2.4, p);
        V.walk(r, p, L, 0.5, 0.4);
        V.steps(r, p, L, 0.35);
        r.sil = 0.92 * (1 - u);
        r.eye = p > 2.3 ? mix(1.6, 0.12, ss(4.6, 5.2, p)) : 0;
        V.flash(r, p, 4, [1, 0.7, 0.35], 0.4);
        r.shake += at(p, 4, 0.5) * 0.7;
        if (p > 4 && p < 4.1) burst(0.6, 0.64, 12, F2, { up: 1, w: 30, v: [160, 620] });
      }
    },
    // the red stones light up one by one, and the light has legs
    {
      len: 5.2,
      amb: 'hall',
      cues: [
        [0.5, 'magic_spark', 0.5, -0.6, 0.7],
        [0.9, 'magic_spark', 0.5, 0.6, 0.8],
        [1.3, 'magic_spark', 0.6, -0.3, 0.9],
        [1.8, 'enchant_glow', 0.8],
        [2.3, 'shell_shuffle', 0.8, -0.3, 0.7],
        [2.9, 'shell_shuffle', 0.9, 0.3, 0.65],
        [
          3.7,
          () => {
            thump(1);
            SND.play('finale_crack', 1);
            SND.play('dungeon_boss_appear', 0.9, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.6, 4.1, p);
        r.amb = mix(0.28, AMB, u);
        r.wake = mix(0.5, 1, u);
        r.torch = mix(0.3, 1, u);
        [
          [0.12, 0.17, 0.5],
          [0.87, 0.16, 0.9],
          [0.2, 0.32, 1.3],
          [0.86, 0.32, 1.6],
          [0.1, 0.74, 1.9],
          [0.88, 0.74, 2.1]
        ].forEach((e) => V.spot(r, e[0], e[1], 100, [1.5, 0.3, 0.25], ss(e[2], e[2] + 0.15, p) * 0.7));
        r.lamp = 1 + 0.6 * ss(1.8, 2.4, p);
        const k = Math.pow(ss(2, 3.7, p), 1.5);
        r.a = ss(1.9, 2.1, p);
        r.v = mix(0.5, 0.63, k);
        r.scale = mix(0.17, 1, k);
        r.sil = 1 - u;
        r.dy = -Math.abs(Math.sin(p * 13)) * 9 * (1 - u) * k;
        r.dx = Math.sin(p * 6.5) * 26 * (1 - k);
        r.sp = 3 - 2 * u;
        V.look(r, p, 2, 4.4);
        r.shake = 0.2 * k * (1 - u) + at(p, 3.7, 0.6) * 0.8;
        if (p > 3.7 && p < 3.82) {
          burst(0.3, 0.5, 8, [1, 0.25, 0.2], { v: [120, 520], s: [2, 6] });
          burst(0.7, 0.5, 8, [1, 0.25, 0.2], { v: [120, 520], s: [2, 6] });
        }
      }
    },
    // the flames turn blue. That is the last warning
    {
      len: 5,
      amb: 'gas',
      cues: [
        [0.7, 'combat_poison', 0.5, -0.4],
        [1.4, 'acid_hiss', 0.8, 0.4],
        [
          2,
          () => {
            SND.play('acid_hiss', 1);
            SND.hush('gas', 0.4);
          }
        ],
        [
          3,
          () => {
            SND.play('finale_burst', 1, 0, 0.7);
            SND.play('dragon_breath', 1);
            SND.play('dungeon_boss_appear_2', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const b = ss(0.5, 1.6, p),
          o = ss(1.9, 2.4, p) * (1 - ss(2.95, 3.05, p)),
          u = ss(3, 3.3, p);
        r.amb = mix(mix(0.4, 0.22, b), AMB, u) * (1 - 0.8 * o);
        r.lamp = (1 - 0.75 * b) * (1 - o) * (1 - u) + u * (1 + at(p, 3, 1.2) * 1.2);
        r.wake = mix(1 - o, 1, u);
        r.torch = mix(0.3, 1, u) * (1 - 0.6 * o);
        [
          [0.25, 0.5],
          [0.76, 0.49],
          [0.27, 0.6],
          [0.77, 0.57],
          [0.73, 0.42]
        ].forEach((e, j) => V.spot(r, e[0], e[1], 90 + 50 * b, [0.2, 0.55, 1.6], b * (1 - u) * (1 - o) * (0.6 + 0.4 * nz(T * 6 + j))));
        V.kindle(r, p, 2.95, 3.7);
        r.scale = mix(0.5, 1, ss(2.95, 3.3, p));
        r.sil = 0;
        V.flash(r, p, 3, [1, 0.7, 0.35], 0.6, 0.4);
        V.waves(r, p, [3, 3.15], 0.5, 0.5, 1.6);
        r.shake = at(p, 3, 1) * 1;
        if (p > 3 && p < 3.2) burst(0.5, 0.5, 14, F2, { v: [260, 900], w: 60 });
        V.look(r, p, 3, 4.3);
      }
    },
    // three eggs crack. It is not the eggs you should look at
    {
      len: 5.3,
      amb: 'hall',
      cues: [
        [0.6, 'finale_crack', 0.5, -0.2, 1.4],
        [1.2, 'finale_crack', 0.6, 0.2, 1.3],
        [1.7, 'creature_growl', 0.6, 0, 1.8],
        [
          2.4,
          () => {
            SND.play('dragon_wings', 0.9, 0, 1.2);
            SND.play('rock_crumble', 0.6);
          }
        ],
        [3.1, 'debris_settle', 0.8],
        [
          3.7,
          () => {
            thump(1);
            SND.play('dragon_wings', 1);
          }
        ],
        [
          4.1,
          () => {
            SND.play('dragon_breath', 1, 0, 1.3);
            SND.play('dungeon_boss_appear', 0.9, 0, 1.1);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.6, 4.1, p),
          h = at(p, 0.6, 0.4) + at(p, 1.2, 0.5);
        r.amb = mix(0.3, AMB, u);
        r.lamp = 1 + h;
        r.wake = mix(0.8, 1, u);
        r.torch = mix(0.35, 1, u);
        r.shake = h * 0.2;
        [0.6, 1.2].forEach((t, j) => {
          if (p > t && p < t + 0.1) burst(0.46 + 0.08 * j, 0.47, 6, F2, { up: 1, w: 20, v: [60, 260] });
        });
        if (p < 2.5) {
          r.a = p > 1.5 ? 1 : 0;
          r.v = 0.5;
          r.scale = 0.26;
          r.dy = 90 * (1 - ss(1.5, 1.9, p)) - 900 * Math.pow(ss(2.1, 2.5, p), 2);
          r.sil = 0.8;
          r.eye = 1.1;
        } else {
          V.drop(r, p, 3.7, 0.45, 980, 26);
          r.sil = 0.8 * (1 - u);
          V.look(r, p, 3.4, 4.9);
        }
        if (p > 2.6 && p < 3.7 && Math.random() < 0.6)
          ember(rnd(VW * 0.3, VW * 0.7), 60, 0, [0.35, 0.3, 0.28], { scr: 1, vx: 0, vy: rnd(80, 200), g: 420, l: rnd(0.7, 1.3), s: rnd(1.4, 4) });
        if (p > 4.1 && p < 4.7)
          for (let j = 0; j < 4; j++)
            ember(RM.at[0] + 40, RM.at[1] - RM.at[2] * 0.68, 0, F2[j % 3], {
              scr: 1,
              vx: rnd(80, 460),
              vy: rnd(-60, 260),
              g: 80,
              l: rnd(0.4, 0.9),
              s: rnd(3, 9)
            });
        V.spot(r, 0.8, 0.5, 260, FIRE, at(p, 4.1, 0.8), 1);
      }
    },
    // three knocks from the other side. The chains were not decoration
    {
      len: 5.6,
      amb: 'rumble',
      cues: [
        [
          0.6,
          () => {
            SND.play('anvil_strike', 0.8, 0, 0.45);
            thump(0.6);
          }
        ],
        [
          1.4,
          () => {
            SND.play('anvil_strike', 0.9, 0, 0.42);
            thump(0.8);
            SND.play('chain_rattle', 0.8);
          }
        ],
        [
          2.2,
          () => {
            SND.play('anvil_strike', 1, 0, 0.4);
            thump(1);
            SND.play('finale_crack', 1);
          }
        ],
        [
          2.9,
          () => {
            SND.play('chain_break', 1, -0.5);
            SND.play('chain_break', 1, 0.5, 0.9, 0.1);
            SND.play('rock_crumble_2', 1);
          }
        ],
        [3.6, () => thump(0.8)],
        [
          4.2,
          () => {
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 0.65);
          }
        ]
      ],
      run(r, p) {
        const K = [0.6, 1.4, 2.2],
          u = ss(4, 4.6, p),
          g = ss(2.2, 3, p);
        r.amb = mix(0.32, AMB, u);
        r.torch = mix(0.35, 1, u);
        r.wake = mix(0.6, 1, u);
        K.forEach((t, j) => {
          r.shake += at(p, t, 0.5) * (0.5 + 0.2 * j);
          r.sway += at(p, t, 0.8) * 16;
          V.spot(r, 0.5, 0.4, 140 + 60 * j, [1.6, 0.45, 0.14], at(p, t, 0.7));
        });
        V.waves(r, p, K, 0.5, 0.4, 0.9);
        r.lamp = 1 + g * 1.4 * (1 - u);
        V.spot(r, 0.5, 0.4, 330, [1.6, 0.55, 0.18], g * (1 - u) * 0.8);
        if (p < 2.8) r.a = 0;
        else {
          const L = [3.0, 3.6, 4.2];
          V.walk(r, p, L, 0.5, 0.56);
          V.steps(r, p, L, 0.7);
          r.sil = 0.96 * (1 - u);
          V.look(r, p, 2.9, 5);
        }
        V.flash(r, p, 2.9, [1, 0.55, 0.2], 0.5, 0.5);
        if (p > 2.9 && p < 3.05)
          for (let j = 0; j < 4; j++) burst(rnd(0.25, 0.75), rnd(0.28, 0.52), 5, [0.5, 0.46, 0.44], { v: [160, 620], s: [2, 7] });
      }
    },
    // somebody lights the footlights. The boots stamp for her
    {
      len: 5.6,
      amb: 'crackle',
      cues: [
        [0.4, 'torch_ignite', 0.5, -0.4, 1.2],
        [0.9, 'torch_ignite', 0.5, 0.4, 1.2],
        [
          1.4,
          () => {
            thump(0.35);
            SND.play('footstep_wood', 1, -0.3, 0.7);
          }
        ],
        [
          1.8,
          () => {
            thump(0.4);
            SND.play('footstep_wood_2', 1, 0.3, 0.7);
          }
        ],
        [
          2.2,
          () => {
            thump(0.5);
            SND.play('footstep_wood_3', 1, 0, 0.7);
          }
        ],
        [
          2.5,
          () => {
            thump(0.55);
            SND.play('footstep_wood', 1, 0, 0.7);
          }
        ],
        [
          2.8,
          () => {
            thump(0.6);
            SND.play('footstep_wood_2', 1, 0, 0.7);
          }
        ],
        [
          3.3,
          () => {
            SND.play('finale_burst', 0.9, 0, 1.2);
            SND.play('torch_ignite', 1);
            SND.play('dungeon_boss_appear_3', 1);
          }
        ]
      ],
      run(r, p) {
        const l = ss(0.3, 1.6, p),
          u = ss(3.2, 3.7, p);
        r.amb = mix(mix(0.08, 0.3, l), AMB, u);
        r.wake = mix(l, 1, u);
        r.lamp = 1;
        r.torch = mix(0.2, 1, u);
        [1.4, 1.8, 2.2, 2.5, 2.8].forEach((t, j) => {
          r.shake += at(p, t, 0.22) * (0.3 + 0.06 * j);
          r.lamp += at(p, t, 0.3) * 0.4;
        });
        const s = ss(1.5, 3.3, p) * (1 - ss(3.7, 4.4, p));
        if (s > 0.02)
          for (let j = 0; j < 26; j++) {
            const a = p * (3 + 5 * s) + j * 0.2417,
              f = (j % 13) / 13,
              R = mix(150, 74, s);
            (Math.sin(a) > 0 ? r.front : r.back).push(() => {
              const q = rp(0.5, 0.55),
                x = q[0] + Math.cos(a) * R,
                y = q[1] - 10 - f * 150 * s + Math.sin(a) * R * 0.26;
              glow(x, y, 26, [1.5, 0.6, 0.15], 0.55 * s);
              dot(x, y, 3.4, [1.6, 1, 0.5], s);
            });
          }
        V.kindle(r, p, 3, 3.8);
        r.scale = 1 + 0.12 * at(p, 3.3, 0.6);
        r.sil = 0;
        V.flash(r, p, 3.3, [1, 0.7, 0.3], 0.5);
        if (p > 3.3 && p < 3.45) burst(0.5, 0.45, 14, F2, { v: [200, 720], w: 60 });
        V.look(r, p, 3.3, 4.6);
      }
    },
    // two lamps at the end of the tunnel. It does not brake
    {
      len: 5.3,
      amb: 'engine',
      cues: [
        [0.4, 'thunder_rumble', 0.5],
        [1.2, 'wheel_spin', 0.7, 0, 0.6],
        [
          2,
          () => {
            SND.play('dragon_breath', 0.7, 0, 1.6);
            SND.play('rock_crumble', 0.7);
          }
        ],
        [
          2.9,
          () => {
            SND.play('dragon_roar', 1, 0, 1.3);
            SND.play('wheel_spin', 1, 0, 0.8);
            SND.hush('engine', 0.5);
          }
        ],
        [
          3.45,
          () => {
            thump(1);
            SND.play('scorch_sizzle', 1);
            SND.play('acid_hiss', 1);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const k = Math.pow(clamp((p - 0.5) / 2.95, 0, 1), 3),
          u = ss(3.4, 3.9, p);
        r.amb = mix(0.24, AMB, u);
        r.wake = mix(0.7, 1, u);
        r.torch = mix(0.25, 1, u);
        r.a = p > 0.5 ? 1 : 0;
        r.v = mix(0.485, 0.635, k);
        r.scale = mix(0.07, 1.24, k) - 0.24 * ss(3.45, 3.95, p);
        r.sil = 0.96 * (1 - u);
        r.eye = mix(2, 0.12, ss(3.8, 4.8, p));
        r.sp = 2 - u;
        r.shake = k * 0.8 * (1 - u) + at(p, 3.45, 0.7);
        r.dx = Math.sin(p * 31) * 3 * k;
        if (p > 0.5 && p < 3.5)
          r.back.push(() => {
            const e = RM.at;
            [-0.07, 0.09].forEach((d) => glow(e[0] + d * e[2], e[1] - e[2] * 0.55, 20 + e[2] * 0.3, [1.5, 0.9, 0.35], 0.8));
          });
        if (p > 3.45 && p < 4.2)
          for (let j = 0; j < 3; j++)
            ember(RM.at[0] + rnd(-140, 140), RM.at[1] - 20, 0, [0.6, 0.58, 0.56], {
              scr: 1,
              vx: rnd(-160, 160),
              vy: rnd(-80, -10),
              l: rnd(0.8, 1.6),
              s: rnd(3, 9)
            });
        if (p > 3.35 && p < 3.55) burst(0.5, 0.64, 8, F2, { up: 1, w: 160, v: [160, 620] });
      }
    },
    // the eye in the wall closes, and the whole mine with it. When it opens he is standing up
    {
      len: 6.8,
      amb: 'shaft',
      cues: [
        [
          0.5,
          () => {
            SND.play('lid', 1);
            SND.play('thunder_rumble', 0.7);
          }
        ],
        [
          1.5,
          () => {
            SND.hush('tension', 0.1);
            SND.hush('shaft', 0.1);
          }
        ],
        [2.3, 'coins_jingle', 0.5, 0.3, 0.6],
        [
          2.9,
          () => {
            SND.play('lid', 1, 0, 1.2);
            SND.mood(1, 0.2);
            SND.play('gong_hit', 0.7);
          }
        ],
        [3.9, () => thump(0.8)],
        [4.5, () => thump(0.9)],
        [
          5.1,
          () => {
            thump(1);
            SND.play('dragon_roar', 1, 0, 0.7);
            SND.play('dungeon_boss_appear', 1, 0, 0.65);
          }
        ]
      ],
      run(r, p) {
        const c = ss(0.4, 1.4, p) * (1 - ss(2.8, 3.5, p)),
          u = ss(4.8, 5.4, p);
        r.lid = 1 - c;
        r.amb = mix(0.36, AMB, u);
        r.wake = mix(0.8, 1, u);
        r.lamp = 1 + 0.5 * ss(3, 3.6, p);
        r.torch = mix(0.35, 1, u);
        r.boil = 1.6;
        V.spot(r, 0.5, 0.31, 250, [1.6, 0.6, 0.16], 0.5 + 0.5 * ss(3, 3.6, p));
        if (p < 2.2) {
          r.v = 0.52;
          r.scale = 0.42;
          r.sil = 0.6;
          r.sp = 0.3;
          r.eye = 0.4;
        } else {
          const L = [3.9, 4.5, 5.1];
          V.walk(r, p, L, 0.52, 0.5);
          V.steps(r, p, L, 0.7);
          r.sil = 0.55 * (1 - u);
          r.eye = mix(1.4, 0.12, ss(5.5, 6.5, p));
        }
        V.flash(r, p, 5.1, [1, 0.6, 0.2], 0.45, 0.5);
        V.waves(r, p, [5.1, 5.35], 0.5, 0.5);
        if (p > 5.1 && p < 5.25) {
          burst(0.2, 0.6, 8, F2, { up: 1, w: 20, v: [200, 760] });
          burst(0.8, 0.6, 8, F2, { up: 1, w: 20, v: [200, 760] });
        }
      }
    }
  ];

  // ---- the shaft. The camera is a lift: a level is a height, and the place on the spiral follows from it
  const CX = 1300,
    CY = 1300,
    STEP = 280,
    BOT = -2960,
    EYE = [0.508, 0.507];
  let op = 0.04,
    bl = 0,
    blT = 9,
    blP = -1,
    held = 0,
    peek = 0,
    gz = [0, 0],
    idx = 0,
    ghost = null,
    ghostT = 6,
    riding = 0,
    soulUp = 0;
  const lvl = (h) => (h >= 0 ? 0 : h > -2520 ? -h / STEP : 9 + clamp((-2520 - h) / 440, 0, 1)),
    hOf = (s) => (s <= 9 ? -STEP * s : mix(-2520, BOT, s - 9)),
    nearK = () => ss(ZH() * 0.32, ZH() * 0.7, cam.z);
  function spiral(s) {
    const a = ((-162 + 72 * Math.min(s, 9)) * Math.PI) / 180,
      p = { x: CX + 690 * cos(a), y: CY + 690 * sin(a) + 26, z: ZH() * (s < 0.5 ? 0.96 : 1), h: hOf(s) };
    if (s > 9) {
      const k = ss(0, 1, s - 9);
      p.x = mix(p.x, 1300, k);
      p.y = mix(p.y, 1900, k);
      p.z = ZH() * mix(1, 0.66, k);
    }
    return p;
  }
  const path3 = (a, b) => {
    const P = [],
      add = (i, L) =>
        L.forEach((f) => {
          const q = inPlace(i, f);
          P.push([q[0], q[1], heightIn(i, f[0], f[1]) + 2, i]);
        });
    add(a, [way[a].s]);
    for (let i = a; i < b; i++) {
      add(i, way[i].out);
      add(i + 1, way[i + 1].in);
      add(i + 1, [way[i + 1].s]);
    }
    return P;
  };
  function on3(P, d) {
    for (let i = 1; i < P.length; i++) {
      const a = P[i - 1],
        b = P[i],
        l = Math.hypot(b[0] - a[0], b[1] - a[1]);
      if (d <= l || i === P.length - 1) {
        const k = clamp(d / (l || 1), 0, 1);
        return [mix(a[0], b[0], k), mix(a[1], b[1], k), mix(a[2], b[2], k), b[0] - a[0], b[1] - a[1], b[3]];
      }
      d -= l;
    }
    return P[0];
  }
  const blinkNow = () => {
    if (blP < 0) {
      blP = 0;
      SND.play('lid', 0.35, 0, 1.6);
    }
  };
  // eight rings of wall and timber between the ledges
  const RINGS = [...Array(8)].map((_, j) => ({
    h: -3420 + j * 465,
    n: j < 4 ? 'ring2' : 'ring1',
    r: (((j * 7) % 4) * Math.PI) / 2,
    f: j % 2,
    s: 5000 + (j % 3) * 160
  }));
  function ring(q) {
    if (q.h > H() - 80) return;
    const D = Math.hypot(VW, VH);
    // the thickness of a ledge is a plain black under-copy: painted copies would repeat every line of the wood
    for (let j = 2; j >= 0; j--) {
      const p = proj(CX, CY, q.h - [0, 46, 104][j]),
        k = p[2],
        far = Math.hypot(Math.max(p[0], VW - p[0]), Math.max(p[1], VH - p[1]));
      if (q.s * 0.27 * k > far || q.s * k < 30) continue;
      const d = clamp((cam.h - q.h) / 3400, 0, 1),
        c = j ? [0, 0, 0] : mul(mixc([0.6, 0.63, 0.66], [0.3, 0.22, 0.18], d), 1 - 0.62 * bl);
      pic(q.n, p[0], p[1], q.s * k, q.s * k, { r: q.r, uv: q.f ? [1, 0, 0, 1] : null, c, a: [1, 0.86, 0.5][j] });
    }
  }
  const abyss = {
    box: [-900, -1050, 4400, 4400],
    h0: -3800,
    R: 420,
    mx: 88,
    my: 88,
    flow: { d: [0, 1], v: 0.3, a: 5, fx: 0.02, fy: 0.01, gl: 0.6, c: [1.3, 0.5, 0.15], e: 1.1 }
  };
  const e1 = { box: [-20, 424, 2728, 1496], h0: -3800, R: 420, mx: 60, my: 34, flow: abyss.flow };
  WORLD('scorched_mines', {
    lift: { 4: 1.14, 7: 1.13 }, // his painting is dark: more light on the map
    bosses,
    places,
    way,
    rooms,
    omen,
    abyss,
    e1,
    layers: ['e1'],
    pics: { ring1: 'ring1.webp', ring2: 'ring2.webp' },
    bridge: [
      null,
      'The first rails',
      'The wash-house rails',
      'The payday rails',
      'The red rails',
      'The gas rails',
      'The nest rails',
      'The sealed rails',
      'The ember rails',
      'The engine rails',
      'The last rails'
    ],
    rises: 'are laid',
    rest: 'The lamps stay lit. Only ash and your sword are left.',
    loops: ['shaft', 'cart', 'engine', 'gas'],
    hits: ['lid'],
    bed: 'shaft',
    bedVol: 0.55,
    beat: 0.6,
    go: 'Get in the cart',
    deeper: 'Ride deeper',
    last: 'Look down',
    hello: 'Drag up to sink deeper. The eye follows your finger.',
    quiet: 'The shift is over',
    listen: 'It is looking at you.',
    firstLine: 'The soul falls for a long time. Then something opens.',
    lastLine: 'They dug for a god.',
    sinkTo: [0.5, 0.5],
    clear: [0.02, 0.01, 0.008],
    deepAmb: [0.9, 0.72, 0.62],
    deepNear: 0.7,
    deepFog: [0.08, 0.035, 0.02],
    deepMist: 0.3,
    fogC: [0.075, 0.05, 0.04],
    under: [0.6, 0.2, 0.05],
    mists: 0,
    sway: 2.8,
    lv: [0.62, 0.64, 0.56, 0.36, 0.27],
    soulC: [1.4, 0.7, 0.25],
    touch: { c: [1.45, 1.15, 0.78], r: 330, h: 80, halo: [1, 0.8, 0.5], ember: [1, 0.6, 0.25], em: [0.1, 0.06, 0.02, 1] },
    lantern: [1.5, 1, 0.55],
    birth: {
      fx: 'planks',
      ms: 2100,
      snd: ['pickaxe_hit', 'footstep_wood', 'anvil_strike', 'pickaxe_hit_2', 'footstep_wood_2'],
      end: 'wheel_spin',
      dust: [1, 0.6, 0.25]
    },
    look: { vig: 0.66, gain: [1.04, 0.99, 0.93], heat: 0.3 },
    lookIn: { vigIn: 0.6, gain: [1.03, 0.99, 0.94] },
    air: [
      { n: 30, s: [0.7, 1.7], c: [1.4, 0.6, 0.16], a: 0.55, vx: 4, vy: -26, sway: 16, tw: 1.6, halo: 4 },
      { n: 30, s: [0.6, 1.5], c: [0.4, 0.37, 0.35], a: 0.45, vx: -4, vy: 10, sway: 14, add: 0 }
    ],
    airIn: [{ n: 30, s: [0.7, 1.8], c: [1.4, 0.6, 0.16], a: 0.55, vx: 5, vy: -30, sway: 18, tw: 1.6, halo: 4 }],
    hide: [
      [1133, 348, 1466, 441],
      [1632, 1704, 1792, 1872]
    ],
    run: [
      [1, 4],
      [3, 2],
      [6, 3],
      [9, 2]
    ].map((e) => ({ n: e[0], k: e[1], s: [46, 96], z: 15, idle: 'rat0', run: ['rat1', 'rat2'], fps: 10, glow: [0.16, 0.06, 0.01] })),
    fly: [
      {
        n: 0,
        k: 3,
        sit: [
          [0.7, 0.19],
          [0.86, 0.24],
          [0.46, 0.27]
        ],
        r: [90, 200],
        h: [70, 170],
        z: 22,
        frames: ['bird1', 'bird2'],
        idle: 'bird',
        fps: 9
      },
      {
        n: 5,
        k: 3,
        sit: [
          [0.32, 0.2],
          [0.27, 0.53],
          [0.8, 0.4]
        ],
        r: [90, 200],
        h: [70, 170],
        z: 22,
        frames: ['bird1', 'bird2'],
        idle: 'bird',
        fps: 9
      },
      {
        n: 8,
        k: 2,
        sit: [
          [0.42, 0.22],
          [0.6, 0.16]
        ],
        r: [90, 200],
        h: [70, 170],
        z: 22,
        frames: ['bird1', 'bird2'],
        idle: 'bird',
        fps: 9
      }
    ],
    // ---- the camera is a lift
    plane: () => cam.h,
    zmin: () => VW / 2260,
    heightAt(x, y) {
      let b = -1,
        bd = 260;
      for (let i = 0; i < 11; i++) {
        const q = GEO['c' + i],
          u = (x - q[0]) / q[2],
          v = (y - q[1]) / q[3],
          d = abs(q[5] - cam.h);
        if (u > 0.05 && u < 0.95 && v > 0.05 && v < 0.95 && d < bd) {
          bd = d;
          b = i;
        }
      }
      if (b < 0) return cam.h;
      const q = GEO['c' + b];
      return heightIn(b, (x - q[0]) / q[2], (y - q[1]) / q[3]);
    },
    homeOf: (i) => spiral(i),
    wholeOf: () => ({ x: CX, y: CY, z: VW / 2260, h: hOf(clamp(cur() - 1, 0, 7)) }),
    limit() {
      cam.z = clamp(cam.z, VW / 2260, ZH() * 2.1);
      cam.h = clamp(cam.h, BOT, 460);
      const d = Math.hypot(cam.x - CX, cam.y - CY);
      if (d > 1000) {
        cam.x = CX + ((cam.x - CX) * 1000) / d;
        cam.y = CY + ((cam.y - CY) * 1000) / d;
      }
    },
    drag(dx, dy) {
      cam.h = clamp(cam.h + dy * mix(3.4, 2.1, nearK()), BOT, 60);
      peek = clamp(peek - (dx / cam.z) * 0.7, -230, 230);
    },
    vis(i, folk) {
      const h = GEO['c' + i][5],
        up = h - cam.h,
        A = mix(40, 640, nearK()),
        v = 1 - ss(A, A + 220, up);
      if (!folk) return v;
      return v > 0.5 && up > -1260 && up < 520 ? 1 : 0;
    },
    titleCam(t) {
      const p = spiral(0);
      cam.x = mix(CX, p.x, 0.8);
      cam.y = p.y + 90;
      cam.z = ZH() * 0.94;
      cam.h = 0;
      op = 0.12 * ss(1.2, 3, t);
    },
    tick(dt) {
      const want = held ? op : view === 'load' ? op : won >= 10 ? 0.96 : 0.1 + 0.066 * won;
      op += (want - op) * Math.min(1, dt * 1.4);
      if ((blT -= dt) < 0) {
        blT = rnd(7, 14);
        if (view === 'map' && !held && won < 10) blinkNow();
      }
      if (blP >= 0) {
        blP += dt;
        bl = blP < 0.1 ? blP / 0.1 : blP < 0.2 ? 1 : Math.max(0, 1 - (blP - 0.2) / 0.4);
        if (blP > 0.6) {
          blP = -1;
          bl = 0;
        }
      }
      if (view !== 'map') return;
      if (!riding) {
        const q = GEO['c' + hero.place];
        hero.h = heightIn(hero.place, (hero.x - q[0]) / q[2], (hero.y - q[1]) / q[3]) + 2;
      }
      hero.ride = 24;
      if (flight || busy || focus) return;
      const s = lvl(cam.h),
        t = spiral(s),
        n = nearK(),
        a = ((-162 + 72 * Math.min(9, s)) * Math.PI) / 180,
        free = !pts.size && !vel.x && !vel.y;
      const k = Math.min(1, dt * 8);
      cam.x += (mix(CX, t.x, n) + peek - cam.x) * k;
      cam.y += (mix(CY, t.y, n) - cam.y) * k;
      if (!pts.size) peek *= Math.pow(0.03, dt);
      if (free && n > 0.6) {
        cam.h += (hOf(Math.round(s)) - cam.h) * Math.min(1, dt * 2.6);
        if (s > 8.6) cam.z += (t.z - cam.z) * Math.min(1, dt * 3);
      }
      if (pts.size && n > 0.6 && s > 8.8 && pts.size < 2) cam.z += (t.z - cam.z) * Math.min(1, dt * 4);
      if (n > 0.9 && s < 8.8 && cam.z < ZH() * 0.9 && pts.size < 2) cam.z += (ZH() - cam.z) * Math.min(1, dt * 3);
    },
    dim: () => 1 - 0.95 * bl,
    // ---- the eye
    deepRig: () => {
      const e = proj(CX, 1150, abyss.h0),
        tx = ptr.on ? (ptr.x - e[0]) / VW : (VW / 2 - e[0]) / VW,
        ty = ptr.on ? (ptr.y - e[1]) / VW : (VH / 2 - e[1]) / VW,
        j = (nz(T * 0.7) - 0.5) * 0.5;
      gz[0] += (clamp(tx * 1.7 + j, -1, 1) - gz[0]) * 0.1;
      gz[1] += (clamp(ty * 1.5 + (nz(T * 0.6 + 7) - 0.5) * 0.4, -1, 1) - gz[1]) * 0.1;
      return [
        [EYE[0], EYE[1], 0.1, gz[0] * 0.03, gz[1] * 0.017, 0, 0],
        [0.5, 0.3, 0.16, 0, -0.0015 * sin(T * 0.7), 0, 10 * sin(T * 0.7)],
        [0.5, 0.72, 0.16, 0, 0.0015 * sin(T * 0.7), 0, 10 * sin(T * 0.7)]
      ];
    },
    deepOpt: () => ({ emit: 0.4 + 0.36 * op }),
    deep(dt) {
      idx = 0;
      const o = op * (1 - bl);
      if (S.e1)
        relief(S.e1, {
          cam: CAM,
          tilt,
          amb: mul([0.9, 0.74, 0.66], mix(1.02, 0.7, near)),
          sway: 0,
          sh: 0,
          emit: 0.6,
          lid: [
            [o, 0.4968, 0.4161, 1],
            [0.5294, 0.103, 0.394, 0.338]
          ]
        });
      const p = deepAt(EYE[0] + gz[0] * 0.02, EYE[1], abyss.h0 + 260);
      glow(p[0], p[1], 1700 * p[2], [1.3, 0.42, 0.1], 0.26 * o);
      for (let i = 0; i < 4; i++)
        if (Math.random() < dt * (5 + 16 * o)) {
          const a = rnd(6.28),
            R = rnd(80, 900);
          ember(CX + cos(a) * R, 1150 + sin(a) * R * 0.7, -3300, F2[i % 3], {
            vh: rnd(320, 760),
            vx: rnd(-20, 20),
            vy: rnd(-20, 20),
            l: rnd(2.6, 5),
            s: rnd(3, 7)
          });
        }
    },
    before(n) {
      while (idx < RINGS.length && RINGS[idx].h < GEO['c' + n][5] - 60) ring(RINGS[idx++]);
    },
    // ---- carts that nobody pushes
    people(dt) {
      ghostT -= dt;
      if (ghostT < 0 && !ghost && !busy) {
        const a = Math.floor(rnd(Math.max(1, openW))),
          b = Math.min(openW, a + 2);
        if (b > a && b < 10) {
          ghost = { P: path3(a, b), d: 0 };
          ghost.L = lengthOf(ghost.P);
        }
        ghostT = rnd(9, 18);
      }
      if (ghost) {
        ghost.d += 300 * dt;
        const q = on3(ghost.P, ghost.d);
        if (ghost.d > ghost.L) ghost = null;
        else if (
          vis(q[5], 1) &&
          Math.hypot(q[0] - hero.x, q[1] - hero.y, q[2] - (hero.h || 0)) > 60 &&
          !(q[1] < 441 && q[1] > 348 && q[0] > 1133 && q[0] < 1466)
        ) {
          const p = proj(q[0], q[1], q[2] + 3),
            c = litAt(q[0], q[1], q[2] + 20, [0.4, 0.34, 0.3]);
          shadowAt(p[0], p[1], 46 * p[2], 0.5);
          spr(own, 'cart1', p[0], p[1] + (3 - abs(sin(T * 23)) * 1.6) * p[2], 50 * p[2], {
            flip: q[3] < 0,
            c,
            r: clamp(q[4] / 900, -0.12, 0.12) * (q[3] < 0 ? -1 : 1)
          });
          glow(p[0], p[1] - 40 * p[2], 54 * p[2], [1.4, 0.5, 0.12], 0.6);
          if (Math.random() < 0.3) ember(q[0], q[1] - 34, q[2], F2[0], { l: 0.7 });
        }
      }
    },
    mount(p) {
      shadowAt(p[0], p[1], 52 * p[2], 0.6 * hero.a * hero.v);
    },
    mounted(p, c) {
      figure(own, 'cart', p[0], p[1] + (6 - (riding ? abs(sin(T * 24)) * 1.8 : 0)) * p[2], 58 * p[2], {
        flip: hero.dir < 0,
        c,
        a: hero.a * hero.v,
        r: hero.lean || 0
      });
    },
    stir() {
      blinkNow();
      SND.play('rock_crumble', 0.5, rnd(-0.6, 0.6), 0.7);
      SND.play('thunder_rumble', 0.3, 0, 0.6);
      tween(1500, (k) => {
        shake = 0.24 * (1 - k);
      });
      for (let i = 0; i < 34; i++)
        ember(cam.x + (rnd(-0.6, 0.6) * VW) / cam.z, cam.y + (rnd(-0.6, 0.6) * VH) / cam.z, cam.h + rnd(300, 700), [0.5, 0.42, 0.36], {
          vh: rnd(-900, -420),
          vx: 0,
          vy: 0,
          l: rnd(1.6, 3),
          s: rnd(2, 6)
        });
    },
    async intro(w) {
      const c = cur();
      held = 1;
      op = 0.004;
      Object.assign(cam, { x: CX, y: CY - 60, z: ZH() * 0.5, h: 420 });
      limit();
      tween(1600, (k) => {
        blackout = 1 - k;
      });
      await w(pause(1100));
      SND.play('lid', 1);
      SND.play('thunder_rumble', 0.6);
      await w(
        tween(1500, (k) => {
          op = 0.004 + 0.3 * k;
          shake = 0.22 * Math.sin(k * Math.PI);
        })
      );
      await w(pause(500));
      held = 0;
      blinkNow();
      await w(pause(420));
      SND.place('cart', 0.55, 0.3);
      await w(
        tween(
          2300 + 420 * c,
          (k) => {
            cam.h = mix(420, hOf(c), k);
            const t = spiral(lvl(cam.h)),
              m = ss(0, 0.45, k);
            cam.x = mix(CX, t.x, m);
            cam.y = mix(CY - 60, t.y, m);
            cam.z = mix(ZH() * 0.5, t.z, m);
          },
          (k) => (k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2)
        )
      );
      SND.hush('cart', 0.3);
      await w(pause(200));
    },
    // the soul falls all the way, and it takes its time
    async tribute(w, i, last) {
      const f = footOf(i),
        h0 = baseOf(i),
        a = { x: f[0], y: f[1] - 60, h: h0 + 60 };
      soul = { ...a, a: 0, s: 1 };
      SND.play('magic_shimmer', 0.7, 0, 0.7);
      await w(
        tween(800, (k) => {
          soul.a = k;
          soul.y = a.y - 50 * k;
        })
      );
      const s0 = { ...soul };
      held = 1;
      fly({ x: mix(CX, f[0], 0.25), y: mix(1150, f[1], 0.25), z: ZH() * 0.5, h: h0 + 60 }, 1500);
      SND.play('swing_whoosh', 0.5, 0, 0.5);
      await w(
        tween(
          2300,
          (k) => {
            soul.h = mix(s0.h, -3640, Math.pow(k, 1.6));
            soul.x = mix(s0.x, CX, k);
            soul.y = mix(s0.y, 1180, k);
            soul.s = 1 + k * 2.4;
          },
          (k) => k
        )
      );
      soul = null;
      const o0 = op,
        o1 = last ? 1 : 0.1 + 0.066 * won;
      SND.play('lid', 1, 0, last ? 0.7 : 1);
      SND.play('thunder_rumble_2', 1);
      SND.thud(1);
      tween(900, (k) => {
        shake = 0.5 * (1 - k);
      });
      if (firstWin || last) {
        firstWin = false;
        say(last ? W.lastLine : W.firstLine, 3200);
      }
      for (let k = 0; k < 40; k++) {
        const g = rnd(6.28),
          R = rnd(60, 700);
        ember(CX + cos(g) * R, 1150 + sin(g) * R * 0.6, -3400, F2[k % 3], {
          vh: rnd(700, 1700),
          vx: rnd(-60, 60),
          vy: rnd(-60, 60),
          l: rnd(1.4, 3),
          s: rnd(4, 9)
        });
      }
      await w(
        tween(900, (k) => {
          op = mix(o0, Math.min(1, o1 + 0.16), k);
        })
      );
      await w(pause(last ? 1800 : 500));
      held = 0;
      if (!last) blinkNow();
    },
    async bear(w, n) {
      if (n === 10) {
        openW = 10;
        return;
      }
      await bear(w, n);
    },
    async travelBy(w, i, n) {
      const P = path3(i, n),
        L = lengthOf(P),
        c0 = { ...cam };
      flight = null;
      riding = 1;
      hero.walk = 2;
      SND.place('cart', 1, 0.15);
      let z0 = cam.z;
      const step = (q, k, zoom) => {
        hero.x = q[0];
        hero.y = q[1];
        hero.h = q[2];
        if (abs(q[3]) > 6) hero.dir = q[3] > 0 ? 1 : -1;
        hero.lean = clamp(q[4] / 700, -0.16, 0.16) * hero.dir;
        const t = spiral(clamp(lvl(q[2]), i, n)),
          e = ss(0, 0.18, k);
        cam.h = mix(c0.h, q[2], e);
        cam.x = mix(c0.x, mix(t.x, q[0], 0.5), e);
        cam.y = mix(c0.y, mix(t.y, q[1] - 24, 0.5), e);
        cam.z = mix(z0, zoom, e);
        if (Math.random() < 0.55)
          ember(q[0] + rnd(-12, 12), q[1] + 2, q[2], F2[0], {
            vx: -q[3] * 0.8 + rnd(-30, 30),
            vy: rnd(-50, 10),
            g: 160,
            l: rnd(0.2, 0.5),
            s: rnd(0.8, 1.8)
          });
      };
      const soft = (k) => (k < 0.2 ? (k * k) / 0.32 : k > 0.82 ? 1 - ((1 - k) * (1 - k)) / 0.288 : (k - 0.1) / 0.8);
      if (n < 10) {
        await w(
          tween(
            L * 2.75,
            (k) => {
              step(on3(P, L * k), k, ZH() * (1 - 0.1 * sin(k * Math.PI)));
              shake = 0.1;
              if (k > 0.62 && woken < n) {
                woken = n;
                SND.play('torch_ignite', 0.8);
                SND.play('creature_growl', 0.6, 0, 0.8);
              }
            },
            soft
          )
        );
      } else {
        const m = way[9].out.length + 1,
          A = P.slice(0, m),
          B = P.slice(m),
          la = lengthOf(A);
        await w(
          tween(
            la * 2.6,
            (k) => {
              step(on3(A, la * k), k, ZH() * 0.96);
              shake = 0.1;
            },
            (k) => k * k
          )
        );
        SND.hush('cart', 0.06);
        SND.breath(0.12);
        SND.play('swing_whoosh', 1, 0, 0.6);
        say('The rails end. The cart does not.', 3000);
        held = 1;
        const a = A[A.length - 1],
          b = B[0],
          c1 = { ...cam },
          o0 = op;
        await w(
          tween(
            3000,
            (k) => {
              const h = mix(a[2], b[2], k) + 330 * Math.sin(k * Math.PI);
              hero.x = mix(a[0], b[0], k);
              hero.y = mix(a[1], b[1], k) - 40 * Math.sin(k * Math.PI);
              hero.h = h;
              hero.dir = b[0] > a[0] ? 1 : -1;
              hero.lean = mix(-0.5, 0.4, k) * hero.dir;
              const e = ss(0, 0.3, k);
              cam.x = mix(c1.x, mix(hero.x, CX, 0.3), e);
              cam.y = mix(c1.y, hero.y - 150 * (1 - k), e);
              cam.h = mix(c1.h, h - 120, e);
              cam.z = mix(c1.z, ZH() * 0.84, e);
              op = mix(o0, 1, ss(0.1, 0.5, k));
              if (Math.random() < 0.4) ember(hero.x, hero.y, h, F2[1], { vx: rnd(-20, 20), vy: rnd(-10, 40), l: 0.8 });
            },
            (k) => k
          )
        );
        thump(1);
        SND.play('wheel_spin', 1);
        SND.play('rock_crumble', 1);
        SND.breath(1, 0.8);
        tween(700, (k) => {
          shake = 0.8 * (1 - k);
        });
        woken = 10;
        held = 0;
        for (let j = 0; j < 26; j++)
          ember(b[0] + rnd(-20, 20), b[1], b[2], F2[j % 3], { vx: rnd(-160, 160), vy: rnd(-200, -20), g: 300, l: rnd(0.5, 1.2), s: rnd(1, 3) });
        const lb = lengthOf(B),
          c2 = { ...cam };
        await w(
          tween(900, (k) => {
            const q = on3(B, lb * k);
            hero.x = q[0];
            hero.y = q[1];
            hero.h = q[2];
            hero.lean = 0;
            cam.h = mix(c2.h, q[2], k);
          })
        );
      }
      hero.walk = 0;
      hero.lean = 0;
      hero.place = n;
      riding = 0;
      woken = n;
      shake = 0;
      SND.hush('cart', 0.4);
      await w(fly(home(n), 800));
    },
    async finale(w) {
      held = 1;
      await w(fly({ x: CX, y: 1180, z: ZH() * 0.74, h: -2700 }, 2600));
      op = 1;
      say('They found his eye.', 4600);
      SND.play('gong_hit', 0.8, 0, 0.7);
      await w(pause(1500));
      held = 0;
      blP = 0;
      SND.play('lid', 1, 0, 0.8);
      SND.hush('shaft', 0.05);
      SND.breath(0);
      await w(pause(1300));
      SND.breath(1, 1);
      SND.place('shaft', 0.6);
      SND.play('dragon_roar', 1, 0, 0.45);
      tween(2600, (k) => {
        shake = 0.6 * (1 - k);
      });
      W.stir();
      await w(pause(1800));
      await w(fly({ x: CX, y: CY, z: VW / 2260, h: 0 }, 4200));
      await w(pause(1200));
    }
  });
})();
