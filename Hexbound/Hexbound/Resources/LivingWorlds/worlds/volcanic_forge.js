// Volcanic Forge: ten ledges in a ring round a chained smith. The last fight is on his anvil, right under the fire in his chest.
(() => {
  const LAVA = { d: [0.1, 1], v: 1.1, a: 6, fx: 0.1, fy: 0.045, gl: 0.8, c: [1.3, 0.6, 0.2], e: 1.25 };
  const FIRE = [1.5, 0.62, 0.16],
    F2 = [
      [1, 0.6, 0.2],
      [1, 0.8, 0.35],
      [1, 0.4, 0.1]
    ];
  const bosses = [
    {
      place: 'The Cooling Ponds',
      lore: 'The smiths cooled their blades here. One of the blades was hollow, and something was asleep in it.',
      eye: [1.5, 0.7, 0.2],
      glow: 0.5,
      rig: RIG([
        [0.42, 0.22, 0.16, 0.01, 0.014, 0.1, 1.1],
        [0.42, 0.38, 0.08, 0.006, 0.016, 0.1, 2.1, 1],
        [0.05, 0.5, 0.12, 0.022, 0.012, 0.14, 1.4, 2],
        [0.75, 0.2, 0.16, 0.012, 0.01, 0.05, 1.1, 0.8],
        [0.5, 0.72, 0.2, 0.004, 0.008, 0, 0.9, 0.4],
        [0.8, 0.75, 0.14, 0.008, 0.008, 0.04, 1.2, 2]
      ])
    },
    {
      place: 'The Spark Chimney',
      lore: 'She steals silver spoons and gives them back as puddles.',
      eye: [1.5, 0.9, 0.3],
      flame: 1,
      glow: 0.4,
      fire: [1.25, 0.95, 0.6],
      float: 1,
      rig: RIG([
        [0.47, 0.32, 0.15, 0.014, 0.012, 0.14, 2],
        [0.47, 0.1, 0.16, 0.02, 0.016, 0.1, 2.6, 1],
        [0.8, 0.24, 0.1, 0.016, 0.022, 0.2, 2.3, 2],
        [0.2, 0.38, 0.1, 0.018, 0.02, 0.2, 2.1, 0.6],
        [0.78, 0.54, 0.13, 0.022, 0.016, 0.24, 1.7, 1],
        [0.3, 0.75, 0.16, 0.024, 0.012, 0.14, 1.5, 2],
        [0.75, 0.78, 0.1, 0.014, 0.014, 0.3, 1.9]
      ])
    },
    {
      place: 'The Slag Heap',
      lore: 'They poured the waste of four hundred years into one hole. The hole stood up.',
      eye: [1.5, 0.7, 0.2],
      glow: 0.6,
      rig: RIG([
        [0.5, 0.3, 0.13, 0.005, 0.008, 0.04, 0.9],
        [0.14, 0.6, 0.14, 0.01, 0.014, 0.06, 0.9, 1],
        [0.86, 0.6, 0.14, 0.01, 0.014, 0.06, 0.9, 2.6],
        [0.5, 0.5, 0.22, 0, 0.008, 0, 1, 0.4],
        [0.25, 0.2, 0.12, 0.003, 0.008, 0.02, 1, 0.8],
        [0.76, 0.2, 0.12, 0.003, 0.008, 0.02, 1, 1.8]
      ])
    },
    {
      place: 'The Kennel Kilns',
      lore: 'The smiths had ten dogs. This is what is left of all ten.',
      eye: [1.5, 0.7, 0.2],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.92, 0.6],
      rig: RIG([
        [0.16, 0.6, 0.15, 0.012, 0.01, 0.07, 1.6],
        [0.17, 0.72, 0.07, 0.006, 0.014, 0.12, 2.4, 1],
        [0.4, 0.22, 0.16, 0.018, 0.012, 0.06, 2.4, 1],
        [0.85, 0.3, 0.16, 0.024, 0.012, 0.16, 2.2, 2],
        [0.55, 0.42, 0.2, 0, 0.009, 0, 1.7],
        [0.08, 0.92, 0.08, 0, 0.012, 0.05, 1.8, 0, 1]
      ])
    },
    {
      place: 'The Drum Vent',
      lore: 'He asks the mountain a question every night. It has started to answer.',
      eye: [1.4, 0.8, 0.25],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.92, 0.6],
      rig: RIG([
        [0.5, 0.28, 0.12, 0.008, 0.008, 0.1, 1.3],
        [0.2, 0.13, 0.11, 0.012, 0.012, 0.1, 1.5, 1],
        [0.8, 0.15, 0.12, 0.016, 0.02, 0.16, 1.7, 2],
        [0.13, 0.8, 0.16, 0.024, 0.01, 0.12, 1.4, 0.6],
        [0.86, 0.6, 0.18, 0.026, 0.01, 0.12, 1.3, 2.4],
        [0.5, 0.62, 0.12, 0.012, 0.006, 0.08, 1.6]
      ])
    },
    {
      place: 'The Glass Armoury',
      lore: 'He has been broken nine hundred times. He keeps count on the wall.',
      eye: [1.5, 0.6, 0.2],
      glow: 0.7,
      rig: RIG([
        [0.46, 0.17, 0.12, 0.005, 0.005, 0.05, 0.8],
        [0.86, 0.16, 0.18, 0.014, 0.014, 0.04, 0.8, 1],
        [0.24, 0.3, 0.14, 0.006, 0.008, 0.04, 0.9, 0.5],
        [0.45, 0.65, 0.12, 0.012, 0.006, 0.08, 1.2, 2]
      ])
    },
    {
      place: 'The Bore',
      lore: 'Nobody dug these tunnels. They measured them anyway, and stopped when one of them moved.',
      eye: [1.5, 0.8, 0.2],
      glow: 0.5,
      rig: RIG([
        [0.7, 0.36, 0.17, 0.012, 0.02, 0.08, 1],
        [0.74, 0.48, 0.1, 0.006, 0.024, 0.06, 1.7, 1],
        [0.4, 0.15, 0.2, 0.01, 0.014, 0.04, 0.9, 0.6],
        [0.25, 0.55, 0.18, 0.008, 0.006, 0.02, 0.8, 1.4],
        [0.55, 0.88, 0.22, 0.003, 0.006, 0, 1.1]
      ])
    },
    {
      place: 'The Ash Court',
      lore: 'His guests asked for a warmer hall. They are still here, on both sides of the carpet.',
      eye: [1.5, 0.7, 0.2],
      glow: 0.5,
      rig: RIG([
        [0.5, 0.2, 0.12, 0.007, 0.006, 0.07, 1],
        [0.5, 0.06, 0.12, 0.016, 0.012, 0.08, 2.4, 1],
        [0.8, 0.24, 0.13, 0.012, 0.018, 0.16, 1.5, 2],
        [0.14, 0.32, 0.1, 0.012, 0.014, 0.12, 1.3, 0.6],
        [0.15, 0.65, 0.18, 0.028, 0.012, 0.08, 1.2, 1],
        [0.86, 0.65, 0.16, 0.026, 0.012, 0.08, 1.2, 2.4]
      ])
    },
    {
      place: 'The Cradle of Moulds',
      lore: 'The mould was meant to be filled once. Someone kept pouring.',
      eye: [1.5, 0.7, 0.2],
      glow: 0.5,
      rig: RIG([
        [0.62, 0.22, 0.11, 0.008, 0.006, 0.06, 0.9],
        [0.87, 0.27, 0.13, 0.014, 0.016, 0.08, 1, 1],
        [0.12, 0.52, 0.13, 0.012, 0.012, 0.06, 0.9, 2],
        [0.42, 0.4, 0.2, 0, 0.009, 0, 0.9, 0.4],
        [0.67, 0.82, 0.12, 0, 0.012, 0.03, 0.9, 1, 1]
      ])
    },
    {
      place: 'The Anvil of the First Fire',
      lore: 'The first runes were struck here. The hammer is still held. The hand is chained.',
      eye: [1.5, 0.8, 0.25],
      glow: 0.5,
      flame: 1,
      fire: [1.2, 0.9, 0.62],
      rig: RIG([
        [0.48, 0.24, 0.14, 0.005, 0.006, 0.04, 0.8],
        [0.13, 0.16, 0.17, 0.024, 0.022, 0.12, 1.2, 1],
        [0.88, 0.16, 0.17, 0.024, 0.022, 0.12, 1.2, 2.5],
        [0.12, 0.63, 0.12, 0.012, 0.016, 0.08, 1, 2],
        [0.86, 0.63, 0.12, 0.012, 0.016, 0.08, 1, 0.6],
        [0.5, 0.58, 0.16, 0, 0.01, 0, 1.2],
        [0.5, 0.8, 0.18, 0.01, 0.008, 0.06, 1.6]
      ])
    }
  ];
  const D = [1.04, 0.86, 0.74];
  const places = [
    { day: [0.98, 0.84, 0.74], view: [0.5, 0.5], title: [0.52, 0.36], flow: LAVA },
    { foot: [0.47, 0.65], size: 236, day: D, flow: LAVA },
    { foot: [0.44, 0.61], size: 220, day: D, flow: LAVA },
    { foot: [0.5, 0.61], size: 240, day: D, flow: LAVA },
    { foot: [0.54, 0.57], size: 236, day: D, flow: LAVA },
    { foot: [0.5, 0.56], size: 236, day: [1.06, 0.82, 0.72], flow: LAVA },
    { foot: [0.5, 0.59], size: 232, day: [0.8, 0.86, 1.06], flow: LAVA, more: [[0.6, 0.25, 0.6, 260, [1.2, 0.5, 0.2], 0.7, 0.3]] },
    { foot: [0.5, 0.62], size: 246, day: D, flow: LAVA },
    { foot: [0.5, 0.61], size: 232, day: [0.98, 0.86, 0.86], flow: LAVA },
    { foot: [0.5, 0.69], size: 244, day: D, flow: LAVA, more: [[0.5, 0.38, 0.6, 280, [1.4, 0.62, 0.2], 0.8, 0.4]] },
    {
      foot: [0.5, 0.4],
      size: 300,
      day: [0.98, 0.84, 0.76],
      flow: LAVA,
      dy: 120,
      more: [
        [0.5, 0.34, 0.6, 420, [1.3, 0.55, 0.2], 0.7, 0.3],
        [0.4, 0.85, 0.3, 420, [1.5, 0.6, 0.16], 1, 0.3]
      ]
    }
  ];
  places.forEach((p) => {
    p.mist = 0.15;
  });
  const way = [
    {
      in: [
        [0.57, 0.36],
        [0.55, 0.46]
      ],
      s: [0.5, 0.55],
      out: [
        [0.68, 0.56],
        [0.8, 0.59],
        [0.9, 0.605]
      ]
    },
    {
      in: [
        [0.1, 0.642],
        [0.2, 0.63]
      ],
      s: [0.28, 0.64],
      out: [
        [0.6, 0.7],
        [0.78, 0.67],
        [0.95, 0.64]
      ]
    },
    {
      in: [
        [0.04, 0.56],
        [0.13, 0.57],
        [0.2, 0.6]
      ],
      s: [0.26, 0.63],
      out: [
        [0.45, 0.72],
        [0.55, 0.8],
        [0.62, 0.92]
      ]
    },
    {
      in: [
        [0.12, 0.27],
        [0.2, 0.32],
        [0.28, 0.43]
      ],
      s: [0.29, 0.6],
      out: [
        [0.5, 0.72],
        [0.52, 0.84]
      ]
    },
    {
      in: [
        [0.86, 0.21],
        [0.8, 0.3],
        [0.73, 0.43]
      ],
      s: [0.75, 0.6],
      out: [
        [0.56, 0.7],
        [0.4, 0.77],
        [0.28, 0.87]
      ]
    },
    {
      in: [
        [0.3, 0.19],
        [0.34, 0.28],
        [0.35, 0.38]
      ],
      s: [0.32, 0.53],
      out: [
        [0.2, 0.6],
        [0.12, 0.63],
        [0.05, 0.62]
      ]
    },
    {
      in: [
        [0.93, 0.71],
        [0.82, 0.66],
        [0.74, 0.63]
      ],
      s: [0.68, 0.61],
      out: [
        [0.36, 0.66],
        [0.24, 0.7],
        [0.1, 0.8]
      ]
    },
    {
      in: [
        [0.95, 0.57],
        [0.83, 0.61]
      ],
      s: [0.7, 0.64],
      out: [
        [0.38, 0.62],
        [0.24, 0.5],
        [0.19, 0.3],
        [0.25, 0.17],
        [0.3, 0.12]
      ]
    },
    {
      in: [
        [0.3, 0.9],
        [0.34, 0.78],
        [0.38, 0.7]
      ],
      s: [0.33, 0.62],
      out: [
        [0.42, 0.45],
        [0.45, 0.3],
        [0.42, 0.15]
      ]
    },
    {
      in: [
        [0.1, 0.95],
        [0.2, 0.84],
        [0.28, 0.77]
      ],
      s: [0.32, 0.71],
      out: [
        [0.62, 0.74],
        [0.8, 0.64],
        [0.97, 0.53]
      ]
    },
    {
      in: [
        [0.1, 0.42],
        [0.2, 0.41]
      ],
      s: [0.31, 0.41],
      out: []
    }
  ];
  const RL = { d: [0, 1], v: 1.4, a: 5, fx: 0.09, fy: 0.03, gl: 0.9, c: [1.3, 0.6, 0.2], e: 1.3 };
  const rooms = [
    null,
    { foot: [0.5, 0.7], size: 404, day: D, rim: [1.35, 0.6, 0.2], torch: [1.15, 0.74, 0.45], more: [[0.5, 0.33, 0.1, 460, FIRE, 1.05, 0.4]] },
    { foot: [0.5, 0.675], size: 384, day: D, rim: [1.4, 0.66, 0.2], torch: [1.15, 0.76, 0.45], more: [[0.5, 0.48, 0.2, 420, FIRE, 1, 0.6]] },
    { foot: [0.5, 0.665], size: 420, day: D, rim: [1.4, 0.6, 0.2], torch: [1.1, 0.74, 0.45], more: [[0.5, 0.33, 0.1, 540, FIRE, 1.15, 0.4]] },
    { foot: [0.5, 0.65], size: 412, day: D, rim: [1.4, 0.6, 0.2], torch: [1.15, 0.76, 0.45], more: [[0.5, 0.34, 0.1, 480, FIRE, 1.1, 0.5]] },
    {
      foot: [0.5, 0.6],
      size: 392,
      day: [1.05, 0.82, 0.72],
      rim: [1.45, 0.5, 0.16],
      torch: [1.1, 0.7, 0.42],
      more: [[0.5, 0.38, 0.1, 560, [1.5, 0.55, 0.14], 1.2, 0.6]]
    },
    {
      foot: [0.5, 0.665],
      size: 396,
      day: [0.82, 0.86, 1.04],
      rim: [1.3, 0.6, 0.28],
      torch: [0.95, 0.85, 0.82],
      more: [[0.5, 0.3, 0.1, 460, [1.4, 0.58, 0.2], 1.1, 0.3]]
    },
    { foot: [0.5, 0.67], size: 430, day: D, rim: [1.5, 0.66, 0.2], torch: [1.1, 0.74, 0.45], more: [[0.5, 0.36, 0.1, 620, FIRE, 1.1, 0.3]] },
    {
      foot: [0.5, 0.665],
      size: 396,
      day: [0.98, 0.86, 0.86],
      rim: [1.35, 0.5, 0.2],
      torch: [1.05, 0.8, 0.62],
      more: [[0.5, 0.35, 0.05, 520, [1.4, 0.5, 0.18], 1.1, 0.3]]
    },
    {
      foot: [0.5, 0.69],
      size: 424,
      day: D,
      rim: [1.5, 0.85, 0.35],
      torch: [1.1, 0.78, 0.48],
      more: [[0.5, 0.4, 0.1, 620, [1.6, 1, 0.42], 1.3, 0.15]]
    },
    {
      foot: [0.5, 0.605],
      size: 404,
      day: [0.98, 0.84, 0.76],
      rim: [1.45, 0.6, 0.18],
      torch: [1.1, 0.74, 0.45],
      more: [
        [0.55, 0.33, 0.1, 520, FIRE, 1.2, 0.4],
        [0.5, 0.54, 0.5, 330, [1.3, 0.5, 0.15], 0.7, 0.4]
      ]
    }
  ];
  rooms.forEach((r) => {
    if (r) {
      r.flow = RL;
      r.mist = 0.12;
      r.heat = 0.8;
    }
  });
  const PONDS = [
      [0.3, 0.5],
      [0.17, 0.6],
      [0.27, 0.64],
      [0.67, 0.5],
      [0.82, 0.53],
      [0.85, 0.65],
      [0.75, 0.68]
    ],
    RUNES = [
      [0.205, 0.425],
      [0.33, 0.405],
      [0.5, 0.385],
      [0.675, 0.4],
      [0.82, 0.425]
    ];
  const omen = [
    null,
    // something swims from pond to pond under the crust, then under your feet
    {
      len: 4.8,
      amb: 'lava',
      cues: [
        [0.4, 'acid_hiss', 0.5, -0.5],
        [0.9, 'potion_use', 0.6, -0.4, 0.6],
        [1.4, 'acid_hiss', 0.6, 0.5],
        [1.9, 'potion_use', 0.7, 0.5, 0.6],
        [
          2.5,
          () => {
            SND.hush('lava', 0.1);
            SND.play('rock_crumble', 0.9);
          }
        ],
        [
          3.1,
          () => {
            SND.play('finale_crack', 0.8);
            SND.play('dragon_breath', 1);
          }
        ],
        [
          3.6,
          () => {
            SND.play('dungeon_boss_appear', 0.9);
            SND.play('creature_growl_3', 1, 0, 0.7);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.2, 3.8, p);
        PONDS.forEach((e, j) => {
          const k = at(p, 0.3 + j * 0.3, 0.55);
          V.spot(r, e[0], e[1], 90, [1.6, 0.7, 0.2], k);
          if (k > 0.7 && Math.random() < 0.6) burst(e[0], e[1], 2, F2, { up: 1, w: 24, v: [80, 300] });
        });
        r.amb = mix(0.32, AMB, u);
        r.wake = mix(0.6, 1, u);
        r.torch = mix(0.4, 1, u);
        r.boil = 2;
        if (p > 2.5 && p < 3.2) {
          const k = ss(2.5, 3.1, p);
          V.spot(r, 0.5, 0.7, 60 + 150 * k, [1.7, 0.7, 0.2], k * 0.9);
          r.shake = 0.35 * k;
        }
        V.rise(r, p, 3.05, 3.7, [2.2, 0.8, 0.15], 0.9);
        r.sil = 0.6 * (1 - u);
        if (p > 3.05 && p < 3.3) burst(0.5, 0.7, 6, F2, { up: 1, w: 90, v: [220, 700] });
        V.look(r, p, 3.2, 4.2);
        r.shake += at(p, 3.1, 0.8) * 0.8;
        V.flash(r, p, 3.1, [1, 0.6, 0.2], 0.4);
      }
    },
    // every fire goes out. One spark is laughing
    {
      len: 5,
      amb: 'sprite',
      cues: [
        [0.5, 'torch_ignite', 0.5, -0.5, 0.6],
        [1, 'torch_ignite', 0.5, 0.5, 0.55],
        [1.5, 'torch_ignite', 0.6, 0, 0.5],
        [2, 'magic_spark', 0.6, -0.6],
        [2.5, 'magic_spark', 0.6, 0.6, 1.2],
        [3, 'magic_spark', 0.7, -0.3, 1.4],
        [
          3.55,
          () => {
            SND.play('finale_burst', 1);
            SND.play('torch_ignite', 1);
            SND.play('dungeon_boss_appear_2', 0.9, 0, 1.2);
          }
        ]
      ],
      run(r, p) {
        const k = p < 3.5 ? 1 - ss(0.4, 1.7, p) : ss(3.5, 3.9, p);
        V.shut(r, k);
        r.amb = mix(0.02, AMB, k);
        r.torch = k * 0.9;
        r.lamp = p > 3.5 ? 1 + at(p, 3.5, 0.8) : 1;
        V.orb(
          r,
          p,
          [
            [1.6, 0.5, 0.48],
            [2, 0.2, 0.55],
            [2.5, 0.8, 0.45],
            [3, 0.3, 0.62],
            [3.5, 0.5, 0.6]
          ],
          [1.5, 0.75, 0.25],
          0.7,
          110
        );
        V.kindle(r, p, 3.45, 4.05);
        r.scale = mix(0.3, 1, ss(3.45, 3.8, p)) + 0.1 * at(p, 3.8, 0.4);
        V.flash(r, p, 3.5, [1, 0.7, 0.3], 0.6);
        r.shake = at(p, 3.5, 0.5) * 0.6;
        if (p > 3.5 && p < 3.65) burst(0.5, 0.55, 14, F2, { v: [200, 700] });
        V.look(r, p, 3.5, 4.4);
      }
    },
    // fists against the iron wall, then the curtain opens
    {
      len: 5.2,
      amb: 'lava',
      cues: [
        [
          0.7,
          () => {
            SND.play('anvil_strike', 1, 0, 0.5);
            thump(0.7);
          }
        ],
        [
          1.4,
          () => {
            SND.play('anvil_strike', 1, 0, 0.48);
            thump(0.8);
          }
        ],
        [
          2.1,
          () => {
            SND.play('anvil_strike', 1, 0, 0.45);
            thump(1);
            SND.play('rock_crumble', 0.7);
          }
        ],
        [
          2.9,
          () => {
            SND.play('acid_hiss', 1);
            SND.play('creature_growl_2', 0.9, 0, 0.6);
          }
        ],
        [3.4, () => thump(0.8)],
        [
          3.9,
          () => {
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.6, 4.2, p);
        r.amb = mix(0.3, AMB, u);
        r.wake = mix(0.7, 1, u);
        r.torch = mix(0.35, 1, u);
        [0.7, 1.4, 2.1].forEach((t, j) => {
          r.shake += at(p, t, 0.45) * (0.6 + j * 0.2);
          if (p > t && p < t + 0.1) burst([0.42, 0.56, 0.5][j], 0.26, 8, F2, { v: [120, 480], w: 40 });
        });
        V.waves(r, p, [0.7, 1.4, 2.1], 0.5, 0.27, 0.8);
        if (p < 2.75) r.a = 0;
        else {
          const L = [2.9, 3.4, 3.9];
          V.walk(r, p, L, 0.43, 0.4);
          V.steps(r, p, L, 0.6);
          r.sil = 1 - u;
          r.hit = 0.8 * (1 - ss(2.8, 3.6, p));
          V.look(r, p, 2.8, 4.6);
          if (p < 3.6 && Math.random() < 0.8) burst(0.5, 0.4, 2, F2, { up: 1, w: 70, v: [60, 300] });
        }
      }
    },
    // ten pairs of eyes in ten kilns. The biggest one is not a kiln
    {
      len: 4.8,
      amb: 'crackle',
      cues: [
        [0.4, 'chain_rattle', 0.5, -0.6],
        [1, 'creature_growl', 0.5, -0.5, 1.1],
        [1.5, 'chain_rattle', 0.6, 0.6],
        [1.9, 'creature_growl_2', 0.6, 0.5, 1],
        [
          2.5,
          () => {
            SND.play('chain_break', 1);
            SND.hush('crackle', 0.1);
          }
        ],
        [
          3.25,
          () => {
            thump(1);
            SND.play('creature_growl_3', 1, 0, 0.9);
            SND.play('dungeon_boss_appear', 0.9, 0, 1.1);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.2, 3.6, p),
          o = ss(0.2, 0.8, p) * (1 - ss(3.1, 3.4, p));
        r.amb = mix(mix(0.4, 0.1, o), AMB, u);
        r.wake = 1 - 0.85 * o;
        r.torch = mix(0.3, 1, u);
        V.eyes(
          r,
          p,
          [
            [0.08, 0.44, 1.5],
            [0.17, 0.4, 1.3],
            [0.31, 0.37],
            [0.69, 0.375],
            [0.82, 0.41, 1.3],
            [0.93, 0.43, 1.5],
            [0.13, 0.63, 2]
          ],
          [1, 0.6, 0.15],
          0.5,
          3,
          3.6,
          0.16
        );
        if (p > 2 && p < 2.95) V.eyes(r, p, [[0.5, 0.33, 3]], [1, 0.75, 0.2], 2.1, 2.75);
        V.leap(r, p, 3.25, 0.5, 0.4, 0.28, 90);
        r.sil = 0.8 * (1 - ss(3, 3.5, p));
        V.look(r, p, 2.8, 4.2);
        if (p > 3.25 && p < 3.35) burst(0.5, 0.66, 10, F2, { up: 1, w: 120 });
      }
    },
    // the drums draw the circle, the circle opens the fire
    {
      len: 5.4,
      amb: 'drums',
      cues: [
        [0.4, 'war_drums', 0.9],
        [1.3, 'war_drums', 1],
        [2.2, 'war_drums_2', 1],
        [
          3,
          () => {
            SND.play('dragon_breath', 1, 0, 0.8);
            SND.hush('drums', 0.2);
          }
        ],
        [
          3.8,
          () => {
            SND.play('dungeon_boss_appear_2', 1);
            SND.play('finale_burst', 0.7);
          }
        ]
      ],
      run(r, p) {
        const L = [0.4, 0.85, 1.3, 1.75, 2.2, 2.65];
        let b = 0;
        L.forEach((t, j) => {
          const k = at(p, t, 0.8);
          b += k;
          V.ring(r, 0.5, 0.53, 60 + j * 34, [1.5, 0.55, 0.15], k);
        });
        const u = ss(3.6, 4.2, p),
          g = ss(2.7, 3.2, p);
        r.amb = mix(0.16 + b * 0.08, AMB, u);
        r.wake = mix(0.25, 1, Math.min(1, ss(0.3, 2.7, p)));
        r.lamp = 1 + b * 0.3 + at(p, 3, 1) * 1.5;
        r.boil = 1 + g * 3;
        r.torch = mix(0.2, 1, u);
        r.shake = b * 0.14 + at(p, 3, 0.8) * 0.6;
        const f = ss(3, 3.9, p);
        r.a = ss(2.7, 3, p);
        r.v = mix(0.44, 0.6, f);
        r.scale = mix(0.42, 1, f);
        r.sil = 1 - u;
        r.dx = Math.sin(p * 7) * 10 * (1 - f);
        V.look(r, p, 2.9, 4.6);
        V.flash(r, p, 3, [1, 0.5, 0.15], 0.5, 0.5);
        r.burn = 0.35 * (1 - ss(3, 3.8, p));
      }
    },
    // he falls to pieces before you touch him. Then he changes his mind
    {
      len: 5.2,
      amb: 'hall',
      cues: [
        [0.9, 'armor_clink', 0.6],
        [
          1.5,
          () => {
            SND.play('finale_crack', 1);
            SND.play('frost_crackle', 0.9, 0, 0.8);
          }
        ],
        [2.1, 'debris_settle', 0.8, 0, 1.3],
        [2.8, 'frost_crackle', 0.8, 0, 0.6],
        [
          3.6,
          () => {
            SND.play('armor_clink_2', 1, 0, 0.7);
            SND.play('swing_whoosh', 1, 0, 0.8);
            SND.play('dungeon_boss_appear', 0.9);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.5, 4, p);
        r.amb = mix(0.3, AMB, u);
        r.wake = mix(0.7, 1, u);
        r.torch = mix(0.4, 1, u);
        r.sil = p < 1.5 ? 0.85 : 0.45 * (1 - u);
        r.sp = p < 1.5 ? 0 : 1;
        V.flash(r, p, 1.5, [0.8, 0.85, 1], 0.5);
        if (p > 1.5 && p < 3.7) {
          const o = p < 2.6 ? ss(1.5, 2, p) : 1 - ss(2.7, 3.6, p);
          r.pieces = {
            seeds: BSEED,
            at: (j) => {
              const g = j * 2.4;
              return {
                x: Math.cos(g) * 0.75 * o,
                y: Math.sin(g) * 0.5 * o + 0.5 * o * (p < 2.6 ? ss(1.8, 2.5, p) : 1) * (1 - BSEED[j][1]),
                r: Math.sin(j * 5) * 4 * o,
                a: 1
              };
            }
          };
        }
        r.shake = at(p, 1.5, 0.5) * 0.7 + at(p, 3.6, 0.5) * 0.8;
        if (p > 1.5 && p < 1.62) burst(0.5, 0.5, 12, [0.7, 0.78, 0.95], { sp: 'shard', s: [10, 34], v: [160, 620] });
        V.look(r, p, 3.4, 4.4);
        if (p > 3.55 && p < 4) V.spot(r, 0.5, 0.5, 260, [1.4, 0.6, 0.2], at(p, 3.55, 0.45), 1);
      }
    },
    // the hole in the wall has a throat
    {
      len: 5.2,
      amb: 'worm',
      cues: [
        [0.5, 'rock_crumble', 0.5],
        [1.3, 'rock_crumble_2', 0.7],
        [
          2.1,
          () => {
            SND.play('rock_crumble', 1);
            SND.play('thunder_rumble', 1);
          }
        ],
        [
          2.9,
          () => {
            SND.play('dragon_roar', 1, 0, 0.8);
            SND.hush('worm', 0.4);
          }
        ],
        [
          3.4,
          () => {
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 0.7);
            SND.play('rock_crumble_2', 1);
          }
        ]
      ],
      run(r, p) {
        const k = Math.pow(clamp((p - 0.4) / 3, 0, 1), 2.6),
          u = ss(3.2, 3.7, p);
        r.amb = mix(0.28, AMB, u);
        r.wake = mix(0.8, 1, u);
        r.torch = mix(0.3, 1, u);
        r.a = p > 0.4 ? 1 : 0;
        r.v = mix(0.415, 0.67, k);
        r.scale = mix(0.09, 1.18, k) - 0.18 * ss(3.4, 3.9, p);
        r.dy = Math.sin(p * 9) * 6 * (1 - k);
        r.sil = 1 - u;
        r.eye = 1.4 * ss(0.6, 1, p) * (1 - 0.8 * u) + 0.1;
        r.sp = 2 - u;
        r.shake = ss(0.4, 3.2, p) * 0.7 * (1 - ss(3.2, 3.7, p)) + at(p, 3.4, 0.7);
        if (p > 0.6 && p < 3.6 && Math.random() < 0.8)
          ember(rnd(VW), rnd(40, 160), 0, [0.55, 0.42, 0.34], { scr: 1, vx: rnd(-20, 20), vy: rnd(90, 260), g: 240, l: rnd(0.6, 1.4), s: rnd(1, 3) });
        V.flash(r, p, 3.3, [1, 0.5, 0.15], 0.4);
      }
    },
    // he stands up from the chair without a sound and is already here
    {
      len: 5.2,
      amb: 'crackle',
      cues: [
        [0.8, 'cloth_rustle', 0.5],
        [1.7, 'swing_whoosh_2', 0.6, 0, 0.5],
        [
          2.2,
          () => {
            SND.play('debris_settle', 0.8, -0.4);
            SND.hush('crackle', 0.2);
          }
        ],
        [2.8, 'debris_settle', 0.8, 0.4],
        [
          3.4,
          () => {
            SND.play('torch_ignite', 1, 0, 0.8);
            SND.play('dungeon_boss_appear_2', 1, 0, 0.9);
            SND.play('creature_growl', 0.7, 0, 1.2);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.4, 4, p),
          d = ss(1.6, 2.2, p);
        r.amb = mix(mix(0.4, 0.08, d), AMB, u);
        r.wake = mix(1 - 0.8 * d, 1, u);
        r.torch = mix(0.3, 1, u);
        if (p < 2)
          V.copy(r, 0.5, 0.535 - 0.02 * ss(0.7, 1.1, p), 0.26 + 0.05 * ss(0.7, 1.1, p), {
            sil: 1,
            eye: 1,
            burn: ss(1.5, 2, p),
            burnC: [1.6, 0.6, 0.2],
            sp: 0.5
          });
        for (let j = 0; j < 46; j++) {
          const k = (p - 1.7 - j * 0.03) / 1.6;
          if (k <= 0 || k >= 1) continue;
          const a = j * 2.1 + k * 6,
            R = mix(20, 210, Math.sin(k * Math.PI));
          (j % 2 ? r.front : r.back).push(() => {
            const s = rp(0.5, 0.5),
              e = RM.at,
              x = mix(s[0], e[0], k) + Math.cos(a) * R,
              y = mix(s[1], e[1] - e[2] * 0.45, k) + Math.sin(a) * R * 0.5;
            dot(x, y, 2 + 3 * hash(j), j % 3 ? [0.4, 0.38, 0.38] : [1.4, 0.5, 0.12], 0.85, j % 3 ? 0 : 1);
          });
        }
        V.kindle(r, p, 3.1, 3.9, [1.8, 0.7, 0.24]);
        r.scale = 1.08 - 0.08 * u;
        r.sil = 0.5 * (1 - u);
        V.look(r, p, 3.2, 4.5);
        V.flash(r, p, 3.4, [1, 0.55, 0.25], 0.35);
        r.shake = at(p, 3.4, 0.4) * 0.5;
      }
    },
    // the casting climbs out of its mould before it is cold
    {
      len: 5.4,
      amb: 'forgefire',
      cues: [
        [0.6, 'finale_crack', 0.6],
        [1.2, 'finale_crack', 0.8, 0, 0.8],
        [
          1.8,
          () => {
            SND.play('rock_crumble_2', 1);
            SND.play('creature_growl_3', 1, 0, 0.5);
          }
        ],
        [2.5, () => thump(0.7)],
        [
          3.1,
          () => {
            thump(0.9);
            SND.play('acid_hiss', 0.8);
          }
        ],
        [
          3.7,
          () => {
            thump(1);
            SND.play('acid_hiss', 1);
            SND.play('dungeon_boss_appear', 1, 0, 0.75);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.3, 4.4, p),
          b = at(p, 0.6, 0.4) + at(p, 1.2, 0.4) + at(p, 1.8, 0.7);
        r.amb = mix(0.34, AMB, u);
        r.lamp = 1 + b * 0.8;
        r.torch = mix(0.3, 1, u);
        r.shake = b * 0.5;
        if (p < 1.8) r.a = ss(1.2, 1.8, p);
        const L = [2.5, 3.1, 3.7];
        if (p < 2.2) {
          r.v = 0.6;
          r.scale = 0.62;
        } else {
          V.walk(r, p, L, 0.6, 0.62);
          V.steps(r, p, L, 0.7);
        }
        r.hit = 1.1 * (1 - ss(1.8, 4.2, p));
        r.burnC = [2.6, 1.4, 0.5];
        r.sil = 0;
        r.eye = 0.3;
        V.flash(r, p, 1.8, [1, 0.85, 0.5], 0.6, 0.5);
        if (p > 1.8 && p < 4 && Math.random() < 0.8) burst(0.5, 0.56, 2, F2, { w: 80, up: 1, v: [60, 320] });
        V.waves(r, p, [1.8], 0.5, 0.4);
      }
    },
    // five runes, five blows, and the oldest fire remembers its name
    {
      len: 6.4,
      amb: 'titan',
      cues: [0, 1, 2, 3, 4]
        .map((j) => [
          0.5 + j * 0.55,
          () => {
            SND.play('anvil_strike', 1, (j - 2) * 0.3, 0.55 + j * 0.04);
            thump(0.4 + j * 0.1);
          }
        ])
        .concat([
          [
            3.5,
            () => {
              SND.hush('tension', 0.1);
              SND.play('dragon_breath', 1, 0, 0.6);
            }
          ],
          [
            4.3,
            () => {
              SND.mood(1, 0.1);
              SND.play('finale_burst', 1);
              SND.play('dragon_roar', 1, 0, 0.8);
              SND.play('gong_hit', 0.8);
              SND.play('dungeon_boss_appear', 1, 0, 0.7);
            }
          ]
        ]),
      run(r, p) {
        let b = 0;
        RUNES.forEach((e, j) => {
          const t = 0.5 + j * 0.55,
            k = ss(t, t + 0.08, p),
            f = at(p, t, 0.5);
          b += f;
          V.spot(r, e[0], e[1], 70 + 60 * f, [1.6, 0.7, 0.2], k * 0.55 + f);
          if (p > t && p < t + 0.06) burst(e[0], e[1], 6, F2, { up: 1, w: 20 });
        });
        const g = ss(3.3, 4.2, p),
          u = ss(4.25, 4.8, p);
        r.amb = mix(0.12 + b * 0.1, AMB, u);
        r.wake = mix(0.3, 1, Math.max(ss(0.5, 3, p) * 0.6, u));
        r.lamp = 1 + g * (1 - u) * 1.2;
        r.boil = 1 + g * 2;
        r.torch = mix(0.1, 1, u);
        r.shake = b * 0.3 + g * (1 - u) * 0.5 + at(p, 4.3, 0.8);
        if (g > 0 && p < 5) {
          r.back.push(() => {
            const s = rp(0.5, 0.6),
              w = 120 * g * (1 - ss(4.4, 5, p));
            flare(s[0], s[1] - 190 * RM.q.k, w * 1.6, 760 * RM.q.k * g, [1.7, 0.7, 0.2], 0.9);
            flare(s[0], s[1] - 170 * RM.q.k, w * 0.7, 640 * RM.q.k * g, [1.8, 1.4, 0.8], 0.9);
          });
          if (Math.random() < 0.9) burst(0.5, 0.6, 3, F2, { up: 1, w: 60, v: [200, 800], g: 200 });
        }
        V.kindle(r, p, 4.15, 4.9, [2.6, 1.1, 0.3]);
        V.flash(r, p, 4.3, [1, 0.75, 0.4], 0.8, 0.45);
        V.waves(r, p, [4.3, 4.5], 0.5, 0.5);
        V.look(r, p, 4.3, 5.8, 1.5);
        r.scale = 1.12 - 0.12 * ss(4.3, 4.9, p);
      },
      stay(r) {
        RUNES.forEach((e, j) => V.spot(r, e[0], e[1], 70, [1.5, 0.6, 0.18], 0.35 + 0.2 * Math.sin(T * 2 + j)));
      }
    }
  ];
  // ---- the smith. His head is at (.45, .3) of the painting, the fire at (.5, .455)
  let up = 0,
    blow = 0;
  const HEART = [0.5, 0.458],
    EYES = [
      [0.391, 0.3622],
      [0.4475, 0.3585]
    ];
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
  const abyss = {
    box: [-900, -900, 4600, 6133],
    h0: -900,
    R: 520,
    mx: 72,
    my: 96,
    flow: { d: [0.15, 1], v: 0.8, a: 20, fx: 0.012, fy: 0.007, gl: 0.8, c: [1.3, 0.55, 0.16], e: 1.15 }
  };
  const beat = () => Math.pow(Math.max(0, sin(T * 0.9)), 3);
  WORLD('volcanic_forge', {
    lift: { 1: 1.12, 6: 1.15 }, // his painting is dark: more light on the map
    bosses,
    places,
    way,
    rooms,
    omen,
    abyss,
    bridge: [
      null,
      'The first causeway',
      'The spark causeway',
      'The slag causeway',
      'The hounds’ causeway',
      'The causeway of drums',
      'The glass causeway',
      'The worm’s causeway',
      'The ash causeway',
      'The moulders’ causeway',
      'The causeway to the anvil'
    ],
    rises: 'cools',
    rest: 'The fire stays lit. Only ash and your sword are left.',
    loops: ['titan', 'lava', 'sprite', 'drums', 'worm'],
    hits: [],
    bed: 'titan',
    bedVol: 0.5,
    go: 'Go in',
    deeper: 'Go on',
    last: 'Look at him',
    hello: 'Drag to look around. The embers flare under your finger.',
    quiet: 'The hammer is still',
    listen: 'He is listening for the hammer.',
    firstLine: 'The soul falls into the fire in his chest. A chain snaps.',
    lastLine: 'He waited for someone to put the fire out.',
    sinkTo: [0.5, 0.458, -640, 0.5],
    clear: [0.03, 0.012, 0.008],
    deepAmb: [0.92, 0.7, 0.6],
    deepNear: 0.62,
    deepFog: [0.1, 0.045, 0.028],
    deepMist: 0.5,
    fogC: [0.1, 0.055, 0.04],
    under: [0.55, 0.22, 0.06],
    haze: 0.35,
    mistC: [0.16, 0.07, 0.035],
    mistH: -760,
    sway: 2.6,
    lv: [0.6, 0.64, 0.56, 0.36, 0.27],
    pad: [70, 360, 70, 330],
    soulC: [1.4, 0.7, 0.25],
    touch: { c: [1.45, 0.8, 0.36], r: 340, h: 70, halo: [1, 0.5, 0.16], ember: [1, 0.55, 0.18], em: [0.55, 0.2, 0.05, 1] },
    lantern: [1.5, 0.9, 0.42],
    birth: {
      c: [2.3, 0.85, 0.18],
      edge: 0.2,
      noise: 0.16,
      ms: 2300,
      snd: ['scorch_sizzle', 'acid_hiss', 'rock_crumble', 'scorch_sizzle'],
      end: 'anvil_strike',
      each(k, n, q) {
        const P = wayEnds(n),
          e = mix(-0.1, 1.1, k),
          x = mix(P[0][0], P[1][0], e),
          y = mix(P[0][1], P[1][1], e);
        for (let i = 0; i < 2; i++) ember(x + rnd(-40, 40), y + rnd(-26, 26), planeAt(x, y) + 20, F2[i], { vy: rnd(-90, -20), l: rnd(0.6, 1.4) });
        if (Math.random() < 0.5) ember(x + rnd(-30, 30), y, planeAt(x, y), [0.35, 0.33, 0.33], { vy: rnd(-60, -30), l: 1.6, s: 3 });
      }
    },
    pace: 3.9,
    look: { vig: 0.62, gain: [1.04, 0.99, 0.94], heat: 0.5 },
    lookIn: { vigIn: 0.6, gain: [1.03, 0.99, 0.95] },
    moth: ['own', 'amoth'],
    air: [
      { n: 46, s: [0.7, 1.7], c: [1.4, 0.6, 0.16], a: 0.62, vx: 7, vy: -30, sway: 20, tw: 1.7, halo: 4 },
      { n: 24, s: [0.8, 1.8], c: [0.42, 0.4, 0.4], a: 0.42, vx: -6, vy: 18, sway: 22, add: 0 }
    ],
    airIn: [{ n: 34, s: [0.7, 1.8], c: [1.4, 0.6, 0.16], a: 0.6, vx: 5, vy: -34, sway: 18, tw: 1.6, halo: 4 }],
    run: [
      [1, 3],
      [2, 2],
      [5, 2],
      [7, 3],
      [9, 3]
    ].map((e) => ({ n: e[0], k: e[1], s: [40, 78], z: 13, idle: 'sal', run: ['sal1', 'sal2'], fps: 9, love: 1, glow: [0.32, 0.12, 0.03] })),
    fly: [
      { n: 3, k: 3, r: [120, 260], h: [90, 200], z: 26, frames: ['bird1', 'bird2', 'bird3', 'bird2'], fps: 10, glow: [0.8, 0.3, 0.07] },
      { n: 8, k: 3, r: [120, 260], h: [90, 200], z: 26, frames: ['bird1', 'bird2', 'bird3', 'bird2'], fps: 10, glow: [0.8, 0.3, 0.07] },
      {
        at: [1320, 1500],
        h0: -500,
        k: 5,
        r: [200, 420],
        h: [40, 240],
        z: 30,
        frames: ['bird1', 'bird2', 'bird3', 'bird2'],
        fps: 10,
        glow: [0.9, 0.35, 0.08],
        c: [1, 0.8, 0.6]
      }
    ],
    tick(dt) {
      up += ((won >= 10 ? 1 : 0) - up) * Math.min(1, dt * 0.9);
      blow = Math.max(0, blow - dt * 0.7);
    },
    deepRig: (t) => {
      const b = sin(t * 0.45),
        s = 0.004 * power;
      return [
        [0.45, 0.3, 0.1, sin(t * 0.3) * 0.003, -0.028 * up - 0.0035 * b + 0.006 * blow, 0.02 * sin(t * 0.23), 150 * up],
        [0.66, 0.33, 0.16, 0, -0.004 * b - 0.008 * up, 0, 20 * b],
        [0.27, 0.35, 0.14, 0, -0.004 * b - 0.008 * up, 0, 20 * b],
        [0.07, 0.43, 0.1, sin(t * 0.5) * s, sin(t * 0.7) * s - 0.012 * up, 0.03 * sin(t * 0.4), 0],
        [0.83, 0.57, 0.12, sin(t * 0.43 + 1) * s, sin(t * 0.6) * s - 0.02 * up, 0.03 * sin(t * 0.37), 60 * up],
        [0.5, 0.45, 0.1, 0, 0, 0, 24 * b]
      ];
    },
    deep(dt) {
      const k = clamp(power, 0.2, 1.6) * (0.8 + 0.35 * beat()),
        p = deepAt(HEART[0], HEART[1], abyss.h0 + 180);
      glow(p[0], p[1], 620 * p[2], [1.5, 0.6, 0.14], k * 0.5);
      glow(p[0], p[1], 260 * p[2], [1.6, 0.95, 0.4], k * 0.8);
      for (let i = 0; i < 3; i++)
        if (Math.random() < dt * 14) {
          const u = mix(0.42, 0.62, Math.random()),
            v = mix(0.46, 0.86, Math.random()),
            a = abyss.box;
          ember(a[0] + u * a[2], a[1] + v * a[3], abyss.h0 + 60, F2[i], { vy: rnd(-140, -40), l: rnd(1.4, 3), s: rnd(2, 5) });
        }
      if (up > 0.03)
        EYES.forEach((e, i) => {
          const q = onBody(e[0], e[1]),
            k = up * (0.86 + 0.14 * nz(T * 7 + i * 3)),
            r = i ? 1 : 0.8;
          glow(q[0], q[1], 210 * r * q[2], [1.6, 0.52, 0.1], k * 0.8);
          glow(q[0], q[1], 84 * r * q[2], [1.8, 0.95, 0.3], k);
          glow(q[0], q[1], 34 * r * q[2], [2, 1.7, 1.2], k * 1.3);
        });
    },
    stir() {
      blow = 1;
      SND.play('anvil_strike', 0.3, 0, 0.4);
      SND.play('chain_rattle', 0.4, rnd(-0.6, 0.6), 0.6);
      tween(1300, (k) => {
        shake = 0.3 * (1 - k);
      });
      dust(46, [0.5, 0.4, 0.36]);
    },
    async tribute(w, i, last) {
      await tribute(w, i, last);
      blow = 1;
      SND.play('chain_break', 1, 0, 0.7);
      for (let k = 0; k < 14; k++) {
        const a = abyss.box,
          u = rnd(0.3, 0.7);
        ember(a[0] + u * a[2], a[1] + 0.3 * a[3], abyss.h0 + 400, F2[k % 3], {
          vx: rnd(-200, 200),
          vy: rnd(-260, 60),
          g: 420,
          l: rnd(1, 2),
          s: rnd(3, 7)
        });
      }
    },
    async finale(w) {
      say('You did not.', 4600);
      await w(fly({ x: 1200, y: 1220, z: ZH() * 0.6, h: 0 }, 2600));
      SND.play('dragon_roar', 1, 0, 0.5);
      SND.play('chain_break', 1, -0.4, 0.6);
      SND.play('chain_break', 1, 0.4, 0.5, 0.3);
      tween(2800, (k) => {
        shake = 0.6 * (1 - k);
      });
      dust(70, [0.55, 0.42, 0.36]);
      await w(pause(3200));
      await w(fly(whole(), 3000));
      await w(pause(1200));
    }
  });
})();
