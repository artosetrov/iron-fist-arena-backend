// Frozen Abyss: ten floes on a dead sea. Under the ice lies a drowned city, and something as long as a street swims through it.
(() => {
  const SEA = { d: [0.6, 0.5], v: 0.28, a: 4, fx: 0.04, fy: 0.02, gl: 0.5, c: [0.55, 0.8, 1] },
    COLD = [0.55, 0.9, 1.35],
    ICE = [
      [0.75, 0.95, 1.2],
      [1, 1.1, 1.2],
      [0.5, 0.8, 1.2]
    ];
  const bosses = [
    {
      place: 'The Lamp Floe',
      lore: 'They left a light on for the second ship. Something moved in.',
      eye: [0.8, 1.3, 1.6],
      glow: 0.7,
      float: 1,
      rig: RIG([
        [0.33, 0.28, 0.15, 0.01, 0.012, 0.07, 1.2],
        [0.12, 0.48, 0.12, 0.022, 0.02, 0.16, 1.5, 1],
        [0.85, 0.35, 0.13, 0.02, 0.02, 0.16, 1.4, 2],
        [0.6, 0.75, 0.2, 0.024, 0.01, 0.06, 1.1],
        [0.3, 0.88, 0.16, 0.03, 0.01, 0.08, 1.2, 1.6]
      ])
    },
    {
      place: 'The Den Hull',
      lore: 'The ship went down with all hands. The pack is still finding them.',
      eye: [0.8, 1.3, 1.6],
      glow: 0.6,
      rig: RIG([
        [0.78, 0.38, 0.16, 0.012, 0.014, 0.07, 1.6],
        [0.08, 0.65, 0.14, 0.02, 0.014, 0.12, 1.8, 1],
        [0.45, 0.3, 0.18, 0, 0.01, 0, 1.7, 0.5],
        [0.65, 0.82, 0.1, 0, 0.014, 0.04, 1.8, 1, 1]
      ])
    },
    {
      place: 'The Avalanche Shelf',
      lore: 'He has never thrown the snow at anyone. He only sneezes.',
      eye: [0.8, 1.2, 1.5],
      glow: 0.5,
      rig: RIG([
        [0.55, 0.28, 0.14, 0.008, 0.008, 0.05, 0.9],
        [0.85, 0.25, 0.16, 0.014, 0.014, 0.06, 1, 1],
        [0.35, 0.35, 0.2, 0, 0.01, 0, 0.9, 0.5],
        [0.35, 0.7, 0.14, 0.008, 0.012, 0.05, 1, 2]
      ])
    },
    {
      place: 'The Standing Army',
      lore: 'They were told to hold the line. Nobody came back to tell them to stop.',
      eye: [0.5, 1.2, 1.7],
      glow: 0.9,
      rig: RIG([
        [0.46, 0.18, 0.12, 0.004, 0.005, 0.03, 0.7],
        [0.8, 0.3, 0.14, 0.008, 0.006, 0.03, 0.8, 1],
        [0.15, 0.5, 0.12, 0.006, 0.008, 0.04, 0.8, 2],
        [0.45, 0.45, 0.18, 0, 0.006, 0, 0.7, 0.4]
      ])
    },
    {
      place: 'The Crow’s Nest',
      lore: 'Ring the bell and she comes. Do not ring the bell and she comes.',
      eye: [1.1, 1.2, 1.3],
      glow: 0.6,
      float: 1,
      rig: RIG([
        [0.2, 0.3, 0.2, 0.02, 0.026, 0.12, 2],
        [0.8, 0.25, 0.2, 0.02, 0.026, 0.12, 2, 0.3],
        [0.42, 0.4, 0.13, 0.01, 0.01, 0.07, 1.4, 1],
        [0.3, 0.78, 0.1, 0.014, 0.014, 0.1, 1.6, 2],
        [0.85, 0.75, 0.14, 0.02, 0.012, 0.08, 1.5, 0.6]
      ])
    },
    {
      place: 'The Mirror Cave',
      lore: 'Count the reflections. There is always one too many.',
      eye: [0.7, 1.2, 1.6],
      glow: 0.6,
      rig: RIG([
        [0.57, 0.2, 0.12, 0.005, 0.007, 0.04, 0.8],
        [0.15, 0.55, 0.16, 0.01, 0.012, 0.05, 0.9, 1],
        [0.87, 0.55, 0.15, 0.01, 0.012, 0.05, 0.9, 2.5],
        [0.5, 0.45, 0.2, 0, 0.008, 0, 0.9, 0.4]
      ])
    },
    {
      place: 'The Hoard Below Deck',
      lore: 'The gold is real. The frost on it is breath.',
      eye: [0.9, 1.3, 1.6],
      glow: 0.6,
      rig: RIG([
        [0.35, 0.42, 0.15, 0.012, 0.014, 0.07, 1.2],
        [0.75, 0.2, 0.2, 0.014, 0.026, 0.12, 1.8],
        [0.28, 0.2, 0.13, 0.014, 0.024, 0.12, 1.8, 0.2],
        [0.15, 0.75, 0.18, 0.02, 0.014, 0.08, 2, 0.6],
        [0.87, 0.65, 0.15, 0.02, 0.012, 0.1, 1.2, 2]
      ])
    },
    {
      place: 'The Frozen Observatory',
      lore: 'He found the star he was looking for. It was looking back.',
      eye: [0.5, 1.3, 1.6],
      glow: 0.8,
      float: 0.4,
      rig: RIG([
        [0.45, 0.25, 0.13, 0.008, 0.008, 0.05, 1],
        [0.17, 0.25, 0.13, 0.014, 0.018, 0.1, 1.3, 1],
        [0.82, 0.35, 0.13, 0.01, 0.01, 0.05, 1, 2],
        [0.5, 0.8, 0.2, 0.014, 0.005, 0.04, 0.9, 0.6]
      ])
    },
    {
      place: 'The Giant’s Bed',
      lore: 'Nobody carved the outline in the ice. It is where he lies down.',
      eye: [0.5, 1.2, 1.6],
      glow: 0.7,
      rig: RIG([
        [0.65, 0.3, 0.15, 0.006, 0.008, 0.04, 0.7],
        [0.13, 0.55, 0.17, 0.01, 0.012, 0.05, 0.8, 1],
        [0.87, 0.6, 0.16, 0.01, 0.012, 0.05, 0.8, 2.4],
        [0.45, 0.4, 0.22, 0, 0.01, 0, 0.7, 0.4]
      ])
    },
    {
      place: 'The Throne Ship',
      lore: 'He sailed here to end the winter, and took its seat.',
      eye: [0.5, 1.3, 1.5],
      glow: 0.7,
      rig: RIG([
        [0.5, 0.22, 0.13, 0.006, 0.008, 0.05, 0.8],
        [0.14, 0.3, 0.15, 0.012, 0.012, 0.05, 1, 1],
        [0.88, 0.3, 0.15, 0.014, 0.014, 0.08, 1, 2.2],
        [0.5, 0.5, 0.2, 0, 0.009, 0, 0.8],
        [0.15, 0.75, 0.16, 0.016, 0.006, 0.05, 0.9, 0.6],
        [0.87, 0.75, 0.16, 0.016, 0.006, 0.05, 0.9, 1.8]
      ])
    }
  ];
  const D = [0.8, 0.92, 1.08];
  const places = [
    { day: D, view: [0.5, 0.5], title: [0.45, 0.4] },
    { foot: [0.56, 0.575], size: 216, day: D, more: [[0.63, 0.24, 0.6, 300, COLD, 0.8, 0.4]] },
    { foot: [0.54, 0.56], size: 226, day: D },
    { foot: [0.5, 0.57], size: 240, day: D, more: [[0.57, 0.28, 0.4, 220, [0.4, 0.8, 1.1], 0.5, 0.4]] },
    { foot: [0.53, 0.56], size: 232, day: D },
    { foot: [0.53, 0.61], size: 238, day: D },
    { foot: [0.5, 0.585], size: 234, day: [0.84, 0.96, 1.1], more: [[0.5, 0.3, 0.5, 340, COLD, 0.7, 0.3]] },
    { foot: [0.5, 0.645], size: 240, day: [0.94, 0.94, 0.98], more: [[0.57, 0.36, 0.5, 240, [0.5, 1.1, 1.3], 0.8, 0.7]] },
    { foot: [0.56, 0.6], size: 230, day: [0.88, 0.92, 1.04] },
    { foot: [0.52, 0.61], size: 246, day: D },
    {
      foot: [0.5, 0.535],
      size: 306,
      day: [0.84, 0.94, 1.08],
      more: [
        [0.76, 0.22, 0.6, 380, [0.5, 1.1, 1.3], 0.9, 0.4],
        [0.5, 0.51, 0.4, 260, [0.5, 1.1, 1.4], 0.7, 0.6]
      ]
    }
  ];
  places.forEach((p) => {
    p.flow = SEA;
    p.mist = 0.3;
  });
  const way = [
    {
      in: [
        [0.2, 0.72],
        [0.34, 0.64]
      ],
      s: [0.48, 0.5],
      out: [
        [0.66, 0.38],
        [0.8, 0.3],
        [0.88, 0.25]
      ]
    },
    {
      in: [
        [0.1, 0.87],
        [0.22, 0.78],
        [0.33, 0.7]
      ],
      s: [0.36, 0.59],
      out: [
        [0.42, 0.44],
        [0.44, 0.32],
        [0.42, 0.19]
      ]
    },
    {
      in: [
        [0.5, 0.86],
        [0.48, 0.74]
      ],
      s: [0.34, 0.64],
      out: [
        [0.7, 0.62],
        [0.84, 0.55],
        [0.94, 0.5]
      ]
    },
    {
      in: [
        [0.06, 0.6],
        [0.2, 0.6]
      ],
      s: [0.29, 0.59],
      out: [
        [0.4, 0.7],
        [0.38, 0.86]
      ]
    },
    {
      in: [
        [0.45, 0.15],
        [0.44, 0.3],
        [0.4, 0.42]
      ],
      s: [0.33, 0.48],
      out: [
        [0.48, 0.7],
        [0.6, 0.8],
        [0.72, 0.92]
      ]
    },
    {
      in: [
        [0.42, 0.16],
        [0.4, 0.3],
        [0.35, 0.44]
      ],
      s: [0.32, 0.56],
      out: [
        [0.72, 0.65],
        [0.93, 0.65]
      ]
    },
    {
      in: [
        [0.06, 0.66],
        [0.2, 0.64]
      ],
      s: [0.28, 0.6],
      out: [
        [0.66, 0.5],
        [0.7, 0.4],
        [0.66, 0.24],
        [0.62, 0.1]
      ]
    },
    {
      in: [
        [0.42, 0.9],
        [0.42, 0.78]
      ],
      s: [0.29, 0.66],
      out: [
        [0.7, 0.6],
        [0.76, 0.46],
        [0.64, 0.24],
        [0.6, 0.12]
      ]
    },
    {
      in: [
        [0.29, 0.91],
        [0.36, 0.8],
        [0.4, 0.72]
      ],
      s: [0.35, 0.63],
      out: [
        [0.74, 0.63],
        [0.86, 0.64],
        [0.96, 0.68]
      ]
    },
    {
      in: [
        [0.06, 0.55],
        [0.18, 0.56]
      ],
      s: [0.27, 0.6],
      out: [
        [0.76, 0.67],
        [0.95, 0.68]
      ]
    },
    {
      in: [
        [0.1, 0.4],
        [0.18, 0.42],
        [0.27, 0.47]
      ],
      s: [0.33, 0.53],
      out: []
    }
  ];
  const T1 = [1, 0.92, 0.82];
  const rooms = [
    null,
    { foot: [0.5, 0.62], size: 384, day: D, rim: [0.6, 1.1, 1.5], torch: T1, more: [[0.57, 0.33, 0.2, 460, COLD, 1, 0.4]] },
    { foot: [0.5, 0.62], size: 402, day: D, rim: [0.6, 1.1, 1.5], torch: T1, more: [[0.52, 0.42, 0.05, 520, [0.6, 1, 1.2], 1.1, 0.2]] },
    { foot: [0.5, 0.61], size: 424, day: D, rim: [0.7, 1.1, 1.5], torch: T1, more: [[0.58, 0.37, 0.05, 560, [0.8, 1, 1.2], 1, 0.2]] },
    { foot: [0.5, 0.58], size: 420, day: D, rim: [0.6, 1, 1.5], torch: T1, more: [[0.62, 0.26, 0.1, 520, [0.6, 0.9, 1.2], 0.9, 0.2]] },
    { foot: [0.5, 0.64], size: 424, day: D, rim: [0.7, 1.1, 1.3], torch: T1, more: [[0.42, 0.33, 0.05, 600, [0.6, 0.95, 0.95], 0.9, 0.2]] },
    { foot: [0.5, 0.56], size: 414, day: [0.84, 0.96, 1.1], rim: [0.6, 1.1, 1.5], torch: T1, more: [[0.62, 0.38, 0.1, 520, [0.6, 1, 1.25], 1, 0.3]] },
    {
      foot: [0.5, 0.655],
      size: 436,
      day: [0.94, 0.94, 0.98],
      rim: [0.6, 1.2, 1.4],
      torch: [1.05, 0.88, 0.66],
      more: [
        [0.52, 0.36, 0.05, 480, [0.7, 0.95, 1.1], 0.9, 0.2],
        [0.61, 0.43, 0.2, 260, [0.5, 1.1, 1.3], 0.9, 0.8]
      ]
    },
    {
      foot: [0.5, 0.61],
      size: 404,
      day: [0.88, 0.92, 1.04],
      rim: [0.6, 1.3, 1.1],
      torch: [1.05, 0.9, 0.72],
      more: [
        [0.5, 0.25, 0.05, 640, [0.5, 1.1, 0.85], 1, 0.6],
        [0.35, 0.22, 0.05, 380, [0.8, 0.5, 1.1], 0.7, 0.5]
      ]
    },
    { foot: [0.5, 0.6], size: 452, day: D, rim: [0.7, 1.1, 1.5], torch: T1, more: [[0.5, 0.3, 0.1, 560, [0.7, 0.95, 1.2], 0.8, 0.2]] },
    {
      foot: [0.5, 0.59],
      size: 440,
      day: [0.84, 0.94, 1.08],
      rim: [0.6, 1.2, 1.5],
      torch: T1,
      more: [
        [0.5, 0.2, 0.05, 640, [0.8, 1, 1.2], 1, 0.1],
        [0.5, 0.59, 0.5, 330, [0.4, 1, 1.3], 0.8, 0.6],
        [0.37, 0.35, 0.3, 220, [0.4, 1.1, 1.3], 0.7, 0.4],
        [0.64, 0.35, 0.3, 220, [0.4, 1.1, 1.3], 0.7, 0.4]
      ]
    }
  ];
  rooms.forEach((r) => {
    if (r) {
      r.flow = SEA;
      r.mist = 0.34;
      r.burnC = [0.7, 1.5, 2.2];
      r.air = [{ n: 60, s: [1, 2.8], c: [0.9, 0.97, 1.05], a: 0.6, vx: 16, vy: 46, sway: 18, add: 0 }];
    }
  });
  const snow = (n, vx = 0) => {
    for (let j = 0; j < n; j++)
      ember(rnd(-40, VW + 40), -10, 0, [0.9, 0.96, 1.05], {
        scr: 1,
        vx: vx + rnd(-60, 60),
        vy: rnd(240, 700),
        g: 300,
        l: rnd(0.7, 1.5),
        s: rnd(2, 6)
      });
  };
  const omen = [
    null,
    // the lamps go out towards you, and something carries the last flame across
    {
      len: 5,
      amb: 'fog',
      cues: [
        [0.5, 'frost_crackle', 0.6, -0.6],
        [1, 'frost_crackle', 0.6, 0.6, 1.1],
        [1.5, 'frost_crackle', 0.7, -0.2, 1.2],
        [2.2, 'magic_shimmer', 0.7, 0, 0.8],
        [
          3.4,
          () => {
            SND.play('enchant_glow', 1);
            SND.play('dungeon_boss_appear_2', 0.9, 0, 1.2);
            SND.play('creature_growl', 0.7, 0, 1.8);
          }
        ]
      ],
      run(r, p) {
        const o = ss(0.4, 1.9, p),
          u = ss(3.3, 3.9, p);
        r.amb = mix(mix(0.4, 0.08, o), AMB, u);
        V.shut(r, Math.max(1 - o, u));
        r.torch = mix(0.3, 1, u);
        V.orb(
          r,
          p,
          [
            [1.7, 0.18, 0.42],
            [2.1, 0.8, 0.44],
            [2.5, 0.3, 0.56],
            [2.9, 0.68, 0.58],
            [3.4, 0.5, 0.5]
          ],
          [0.6, 1.2, 1.6],
          0.8,
          70
        );
        V.kindle(r, p, 3.2, 4, [0.7, 1.6, 2.3]);
        r.scale = mix(0.5, 1, ss(3.2, 3.7, p));
        r.sil = 0;
        V.flash(r, p, 3.4, [0.7, 0.95, 1], 0.45);
        r.frost = 0.4 * at(p, 3.4, 1.4);
        V.look(r, p, 3.4, 4.6);
        r.shake = at(p, 3.4, 0.4) * 0.35;
      }
    },
    // one howls on the left, one on the right. The third is already in the hull
    {
      len: 4.9,
      amb: 'pack',
      cues: [
        [0.4, 'whale', 0],
        [0.6, 'creature_growl', 0.5, -0.8, 1.3],
        [1.4, 'creature_growl_2', 0.6, 0.8, 1.2],
        [2.2, 'shell_shuffle', 0.7, -0.4, 0.8],
        [2.7, 'shell_shuffle', 0.8, 0.4, 0.8],
        [
          3.45,
          () => {
            thump(0.9);
            SND.play('creature_growl_3', 1, 0, 1);
            SND.play('dungeon_boss_appear', 0.9, 0, 1.1);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.35, 3.8, p);
        r.amb = mix(0.24, AMB, u);
        r.torch = mix(0.3, 1, u);
        V.eyes(
          r,
          p,
          [
            [0.22, 0.35],
            [0.75, 0.33],
            [0.17, 0.52, 1.5],
            [0.84, 0.5, 1.5],
            [0.33, 0.43],
            [0.68, 0.44]
          ],
          [0.7, 1.2, 1.5],
          0.7,
          3.2,
          3.6,
          0.3
        );
        V.copy(r, 0.24 + 0.1 * ss(2, 3, p), 0.5, 0.3, { sil: 1, a: ss(1.9, 2.2, p) * (1 - ss(3, 3.2, p)), eye: 1.2 });
        V.copy(r, 0.78 - 0.1 * ss(2.4, 3.1, p), 0.5, 0.3, { sil: 1, a: ss(2.4, 2.6, p) * (1 - ss(3, 3.2, p)), eye: 1.2 });
        V.leap(r, p, 3.45, 0.55, 0.43, 0.16, 150);
        r.sil = 0.8 * (1 - u);
        V.look(r, p, 2.9, 4.4);
        if (p > 3.45 && p < 3.58) burst(0.5, 0.62, 12, ICE, { up: 1, w: 130, v: [120, 520] });
      }
    },
    // the snow comes first, and there is somebody in it
    {
      len: 5.2,
      amb: 'gale',
      cues: [
        [0.5, 'thunder_rumble', 0.7, 0, 0.7],
        [
          1.2,
          () => {
            SND.play('rock_crumble_2', 1);
            SND.play('thunder_rumble_2', 1);
          }
        ],
        [
          2.4,
          () => {
            SND.play('debris_settle', 1);
            SND.hush('gale', 0.8);
          }
        ],
        [3, () => thump(0.8)],
        [
          3.7,
          () => {
            thump(1);
            SND.play('creature_growl_2', 1, 0, 0.5);
            SND.play('dungeon_boss_appear', 1, 0, 0.7);
          }
        ]
      ],
      run(r, p) {
        const w = ss(1, 1.9, p) * (1 - ss(2.4, 4, p)),
          u = ss(3.4, 4, p);
        r.amb = mix(0.36, AMB, u);
        r.torch = mix(0.4, 1, u);
        r.flash = [0.8, 0.9, 1, 0.9 * w];
        r.shake = ss(0.4, 1.6, p) * (1 - ss(2, 2.6, p)) * 0.8;
        if (p > 0.4 && p < 2.4) snow(4, -60);
        if (p < 2.2) r.a = 0;
        else {
          const L = [2.4, 3, 3.7];
          V.walk(r, p, L, 0.5, 0.6);
          V.steps(r, p, L, 0.7);
          r.sil = 1 - u;
          V.look(r, p, 2.6, 4.7);
        }
        if (p > 3.7 && p < 3.85) burst(0.5, 0.61, 16, ICE, { up: 1, w: 150, v: [160, 640], s: [2, 6] });
      }
    },
    // the soldiers open their eyes, row by row. One of the blocks is empty
    {
      len: 5.4,
      amb: 'wind',
      cues: [
        [0.5, 'frost_crackle', 0.5, -0.6, 0.8],
        [0.9, 'frost_crackle', 0.5, 0.6, 0.8],
        [1.3, 'frost_crackle', 0.6, -0.4, 0.9],
        [1.7, 'frost_crackle', 0.6, 0.4, 0.9],
        [
          2.5,
          () => {
            SND.play('finale_crack', 1);
            SND.play('rock_crumble', 0.8);
          }
        ],
        [
          3,
          () => {
            SND.play('armor_clink', 1, 0, 0.7);
            thump(0.6);
          }
        ],
        [
          3.6,
          () => {
            SND.play('armor_clink_2', 1, 0, 0.7);
            thump(0.7);
          }
        ],
        [
          4.2,
          () => {
            thump(1);
            SND.play('armor_clink', 1, 0, 0.6);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.9, 4.5, p);
        r.amb = mix(0.3, AMB, u);
        r.torch = mix(0.35, 1, u);
        V.eyes(
          r,
          p,
          [
            [0.3, 0.41],
            [0.7, 0.41],
            [0.23, 0.43],
            [0.77, 0.43],
            [0.17, 0.46, 1.4],
            [0.83, 0.46, 1.4],
            [0.08, 0.5, 1.8],
            [0.92, 0.5, 1.8]
          ],
          [0.5, 1.2, 1.7],
          0.5,
          5.2,
          3,
          0.17
        );
        V.flash(r, p, 2.5, [0.8, 0.95, 1], 0.5);
        if (p > 2.5 && p < 2.65) burst(0.62, 0.3, 14, ICE, { sp: 'shard', s: [10, 30], v: [120, 560] });
        if (p < 2.5) r.a = 0;
        else {
          const L = [3, 3.6, 4.2];
          V.walk(r, p, L, 0.39, 0.34);
          V.steps(r, p, L, 0.5);
          r.u = mix(0.6, 0.5, ss(2.6, 4, p));
          r.sil = 1 - u;
          r.eye = mix(1.7, 0.12, ss(4.6, 5.3, p));
        }
        r.shake += at(p, 2.5, 0.5) * 0.5;
      }
    },
    // the bell rings on its own
    {
      len: 5.2,
      amb: 'hail',
      cues: [
        [0.4, 'gong_hit', 0.35, 0.7, 2.2],
        [1.1, 'gong_hit', 0.4, 0.7, 2.2],
        [
          1.8,
          () => {
            SND.play('gong_hit', 0.5, 0.7, 2.2);
            SND.play('dragon_wings', 0.6, -0.5, 1.4);
          }
        ],
        [2.6, 'dragon_wings', 0.9, 0.5, 1.3],
        [
          3.4,
          () => {
            SND.play('dragon_wings', 1);
            SND.play('swing_whoosh', 1, 0, 0.8);
          }
        ],
        [
          3.75,
          () => {
            SND.play('creature_growl_3', 1, 0, 1.9);
            SND.play('dungeon_boss_appear', 0.9, 0, 1.3);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.5, 4, p);
        r.amb = mix(0.32, AMB, u);
        r.torch = mix(0.35, 1, u);
        r.sway += 14 * (at(p, 0.4, 0.7) + at(p, 1.1, 0.7) + at(p, 1.8, 0.7));
        const a = ss(1.6, 2.5, p),
          b = ss(2.4, 3.2, p);
        if (a > 0 && a < 1) V.copy(r, mix(-0.2, 1.2, a), 0.3 + 0.05 * Math.sin(p * 4), 0.16, { sil: 1, a: 0.95, eye: 0 });
        if (b > 0 && b < 1) V.copy(r, mix(1.3, -0.3, b), 0.38, 0.36, { sil: 1, a: 0.95, eye: 0.6 });
        if (p > 1.6 && p < 4.4 && Math.random() < 0.7) snow(2, -160);
        V.drop(r, p, 3.75, 0.42, 900, 30);
        r.sil = 0.7 * (1 - u);
        V.look(r, p, 3.4, 4.7);
        V.waves(r, p, [3.8, 4, 4.2], 0.5, 0.42, 1.1);
        r.frost = 0.5 * at(p, 3.8, 1.4);
      }
    },
    // five of him in the crystals. The sixth is not a reflection
    {
      len: 5.4,
      amb: 'drip',
      cues: [
        [0.5, 'magic_spark', 0.5, -0.7, 0.7],
        [0.9, 'magic_spark', 0.5, 0.7, 0.75],
        [1.3, 'magic_spark', 0.5, -0.4, 0.8],
        [1.7, 'magic_spark', 0.6, 0.4, 0.85],
        [
          2.5,
          () => {
            SND.play('finale_crack', 1);
            SND.play('frost_crackle', 1);
          }
        ],
        [
          3.8,
          () => {
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 0.75);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.6, 4.2, p);
        r.amb = mix(0.34, AMB, u);
        r.torch = mix(0.4, 1, u);
        [
          [0.24, 0.44, 0.34, 0.4],
          [0.8, 0.46, 0.34, 0.8],
          [0.1, 0.56, 0.3, 1.2],
          [0.9, 0.6, 0.3, 1.6],
          [0.44, 0.4, 0.22, 2]
        ].forEach((e, j) =>
          V.copy(r, e[0], e[1], e[2], {
            sil: 0.35,
            light: [0.4, 0.62, 0.85],
            a: 0.5 * ss(e[3], e[3] + 0.3, p) * (1 - ss(2.45, 2.6, p)),
            eye: 1,
            sp: 0.3
          })
        );
        V.flash(r, p, 2.5, [0.85, 0.97, 1], 0.6);
        if (p > 2.5 && p < 2.65)
          [
            [0.24, 0.4],
            [0.8, 0.42],
            [0.12, 0.52],
            [0.88, 0.55]
          ].forEach((e) => burst(e[0], e[1], 5, ICE, { sp: 'shard', s: [8, 26], v: [120, 480] }));
        V.build(r, p, 2.5, 0.07, 1.3);
        r.sil = 0;
        r.eye = 1.4 * ss(3.5, 3.7, p) * (1 - 0.9 * ss(4.4, 5.2, p)) + 0.1;
        r.shake = at(p, 2.5, 0.4) * 0.4 + at(p, 3.8, 0.5) * 0.7;
        V.waves(r, p, [3.8], 0.5, 0.54);
      }
    },
    // the egg glows. The mother breathes out
    {
      len: 5.3,
      amb: 'fog',
      cues: [
        [0.5, 'enchant_glow', 0.7, 0.3],
        [
          1.3,
          () => {
            SND.play('dragon_breath', 0.6, 0, 0.5);
          }
        ],
        [2.4, 'coins_jingle', 0.7, -0.4, 0.8],
        [
          3,
          () => {
            SND.play('coins_jingle', 0.9, 0.3, 0.7);
            SND.play('dragon_wings', 0.8);
          }
        ],
        [
          3.6,
          () => {
            SND.play('dragon_roar', 0.8, 0, 1.5);
            SND.play('frost_crackle', 1);
            SND.play('dungeon_boss_appear', 0.9, 0, 1.1);
          }
        ]
      ],
      run(r, p) {
        const f = ss(1.1, 2.2, p) * (1 - ss(3.2, 3.8, p)),
          u = ss(3.4, 4, p);
        r.amb = mix(0.3, AMB, u);
        r.torch = mix(0.35, 1, u);
        r.mist = 0.3 + 1.3 * f;
        V.spot(r, 0.61, 0.43, 120 + 50 * Math.sin(p * 4), [0.5, 1.2, 1.5], 0.7 * (1 - u));
        V.eyes(r, p, [[0.46, 0.4, 2.4]], [0.8, 1.3, 1.6], 2, 3.3, 4);
        const k = ss(2.6, 3.7, p);
        r.a = ss(2.6, 2.9, p);
        r.v = mix(0.5, 0.655, k);
        r.scale = mix(0.3, 1, k);
        r.sil = 1 - u;
        V.look(r, p, 2.8, 4.7);
        r.frost = 0.75 * ss(3.6, 4, p) * (1 - ss(4.2, 5.3, p));
        if (p > 3.6 && p < 4.2)
          for (let j = 0; j < 4; j++)
            ember(RM.at[0] - RM.at[2] * 0.28, RM.at[1] - RM.at[2] * 0.42, 0, ICE[j % 3], {
              scr: 1,
              vx: rnd(-420, 60),
              vy: rnd(-40, 420),
              g: 60,
              l: rnd(0.4, 1),
              s: rnd(3, 10)
            });
        r.shake = at(p, 3.6, 0.7) * 0.5;
      }
    },
    // the lights in the sky stop moving. So do you
    {
      len: 5.5,
      amb: 'wind',
      cues: [
        [0.5, 'magic_shimmer', 0.7, 0, 0.6],
        [1.2, 'scroll_unfurl', 0.7, -0.5],
        [1.7, 'scroll_unfurl', 0.7, 0.5, 0.9],
        [
          2.4,
          () => {
            SND.hush('tension', 0.04);
            SND.hush('wind', 0.04);
            SND.play('finale_crack', 0.6, 0, 1.6);
          }
        ],
        [
          3.5,
          () => {
            SND.mood(1, 0.1);
            SND.play('hit_magical', 1, 0, 0.7);
            SND.play('dungeon_boss_appear_3', 1);
          }
        ]
      ],
      run(r, p) {
        const h = ss(2.35, 2.45, p) * (1 - ss(3.45, 3.55, p)),
          u = ss(3.5, 4, p),
          g = Math.sin(p * 3);
        r.amb = mix(0.34 + 0.06 * g, AMB, u) * (1 - 0.35 * h);
        r.lamp = (1 + 0.5 * g) * (1 - 0.5 * h);
        r.torch = mix(0.35, 1, u) * (1 - 0.7 * h);
        r.sway *= 1 - h;
        r.sat = 1 - 0.85 * h;
        r.weather = 1 - 0.9 * h;
        V.copy(r, 0.52, 0.5, 0.2, { sil: 1, a: ss(1.4, 1.7, p) * (1 - ss(2.38, 2.42, p)), eye: 1.4 });
        if (p > 2.45 && p < 3.45) V.copy(r, 0.5, 0.56, 0.62, { sil: 1, a: 1, eye: 1.4, sp: 0 });
        V.kindle(r, p, 3.35, 3.9, [0.6, 1.6, 1.9]);
        r.sil = 0;
        r.scale = mix(0.8, 1, u);
        V.flash(r, p, 3.5, [0.6, 1, 0.95], 0.45);
        V.waves(r, p, [3.5], 0.5, 0.4, 1.3);
        V.look(r, p, 3.5, 4.8);
        r.shake = at(p, 3.5, 0.4) * 0.4;
      }
    },
    // the wall has a shape, and the shape turns over
    {
      len: 5.8,
      amb: 'ice',
      cues: [
        [0.5, 'thunder_rumble', 0.7, 0, 0.6],
        [
          1.3,
          () => {
            SND.play('finale_crack', 0.8, 0, 0.6);
          }
        ],
        [
          2,
          () => {
            SND.play('finale_crack', 1, 0, 0.5);
            SND.play('thunder_rumble_2', 1);
          }
        ],
        [
          2.8,
          () => {
            SND.play('rock_crumble_2', 1);
            SND.play('rock_crumble', 1, 0, 0.6);
            SND.play('chain_break', 0.9);
          }
        ],
        [3.4, () => thump(1)],
        [
          4.4,
          () => {
            thump(1);
            SND.play('creature_growl_3', 1, 0, 0.4);
            SND.play('dungeon_boss_appear', 1, 0, 0.6);
          }
        ]
      ],
      run(r, p) {
        const u = ss(4.1, 4.8, p),
          c = at(p, 1.3, 0.6) + at(p, 2, 0.7);
        r.amb = mix(0.36, AMB, u);
        r.torch = mix(0.4, 1, u);
        r.shake = c * 0.5 + at(p, 2.8, 0.9) * 1;
        r.lamp = 1 + c;
        if (p < 2.8) {
          V.copy(r, 0.5, 0.47, 0.74, { sil: 0.55, light: [0.35, 0.55, 0.75], a: 0.25 + 0.5 * ss(0.5, 2.4, p), eye: 1.4 * ss(1.9, 2.2, p), sp: 0.2 });
          r.a = 0;
          if ((p > 1.3 && p < 1.42) || (p > 2 && p < 2.15)) burst(0.5, 0.3, 6, ICE, { v: [80, 420], w: 90, s: [2, 6] });
        } else {
          const L = [3.4, 4.4];
          V.walk(r, p, L, 0.47, 0.74);
          V.steps(r, p, L, 1);
          r.sil = 0.8 * (1 - u);
          r.eye = mix(1.3, 0.12, ss(4.8, 5.6, p));
        }
        if (p > 2.8 && p < 3) for (let j = 0; j < 3; j++) burst(rnd(0.25, 0.75), rnd(0.2, 0.44), 7, ICE, { sp: 'shard', s: [12, 46], v: [200, 760] });
        V.flash(r, p, 2.8, [0.85, 0.95, 1], 0.5);
        if (p > 2.8 && p < 4.5) snow(1);
      }
    },
    // the frost closes over the glass. When it breaks, winter is standing there
    {
      len: 6.8,
      amb: 'hail',
      cues: [
        [0.5, 'magic_shimmer', 0.6, 0, 0.5],
        [1.3, 'frost_crackle', 0.8, -0.5, 0.7],
        [2, 'frost_crackle', 0.9, 0.5, 0.6],
        [
          2.8,
          () => {
            SND.hush('hail', 0.05);
            SND.hush('tension', 0.05);
          }
        ],
        [
          3.7,
          () => {
            SND.play('whale', 1, 0, 0.8);
          }
        ],
        [
          4.7,
          () => {
            SND.mood(1, 0.1);
            SND.play('finale_burst', 1);
            SND.play('finale_crack', 1, 0, 0.6);
            SND.play('gong_hit', 0.8, 0, 0.8);
            SND.play('dungeon_boss_appear', 1, 0, 0.6);
            thump(1);
          }
        ]
      ],
      run(r, p) {
        const f = ss(0.8, 2.9, p) * (1 - ss(4.68, 4.74, p)),
          u = ss(4.7, 5.2, p);
        r.frost = 1.5 * f;
        r.amb = mix(mix(0.42, 0.2, f), AMB, u);
        r.torch = mix(0.4, 1, u) * (1 - 0.6 * f);
        r.mist = 0.34 + f;
        V.ring(r, 0.5, 0.585, 170, [0.5, 1.2, 1.5], 0.5 + 0.5 * f);
        V.ring(r, 0.5, 0.585, 120, [0.5, 1.2, 1.5], f);
        r.a = p > 3 ? 1 : 0;
        r.sil = 1 - u;
        r.eye = mix(1.7 * ss(3.2, 3.8, p), 0.12, ss(5.4, 6.4, p));
        r.sp = 0.4 + 0.6 * u;
        r.scale = mix(0.92, 1, u);
        V.flash(r, p, 4.7, [0.85, 0.97, 1], 0.7, 0.5);
        V.waves(r, p, [4.7, 4.9], 0.5, 0.5, 1.4);
        if (p > 4.7 && p < 4.85)
          for (let j = 0; j < 8; j++)
            ember(rnd(VW), rnd(VH), 0, ICE[j % 3], {
              scr: 1,
              sp: 'shard',
              vx: rnd(-320, 320),
              vy: rnd(-200, 300),
              g: 700,
              l: rnd(0.7, 1.4),
              s: rnd(12, 48)
            });
        r.shake = at(p, 4.7, 1) * 0.9;
      }
    }
  ];

  // ---- the thing under the ice: a long body that follows its own head
  const LEN = 1750,
    NSEG = 52,
    lev = { x: 900, y: 1300, a: 0, v: 150, h: -430, tr: [], go: null, sw: 0, lum: 0 };
  let melt = { x: 0, y: 0, k: 0 },
    froz = 0,
    leap = null,
    crk = [];
  function levStep(dt) {
    const g0 = lev.go || [2125 + 1750 * Math.sin(T * 0.1 + 1.2), 1450 + 1050 * Math.sin(T * 0.163)],
      v = lev.go ? lev.go[2] || 620 : 165;
    lev.v += (v - lev.v) * Math.min(1, dt * 1.6);
    const want = Math.atan2(g0[1] - lev.y, g0[0] - lev.x);
    let d = want - lev.a;
    d = Math.atan2(Math.sin(d), Math.cos(d));
    lev.a += clamp(d, -1, 1) * dt * (lev.go ? 2.6 : 0.8);
    lev.x += cos(lev.a) * lev.v * dt;
    lev.y += sin(lev.a) * lev.v * dt;
    lev.sw += dt * lev.v * 0.012;
    const L = lev.tr[0];
    if (!L || Math.hypot(L[0] - lev.x, L[1] - lev.y) > 26) {
      lev.tr.unshift([lev.x, lev.y]);
      if (lev.tr.length > 90) lev.tr.pop();
    }
  }
  const levReset = (x, y, a) => {
    lev.x = x;
    lev.y = y;
    lev.a = a;
    lev.tr = [];
    for (let i = 0; i < 80; i++) lev.tr.push([x - cos(a) * i * 26, y - sin(a) * i * 26]);
  };
  function levDraw(hAt, c, a) {
    if (!PIC.lev || lev.tr.length < 3) return;
    const P = [[lev.x, lev.y]].concat(lev.tr),
      at0 = (d) => {
        for (let i = 1; i < P.length; i++) {
          const l = Math.hypot(P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1]);
          if (d <= l || i === P.length - 1) {
            const k = l ? Math.min(d / l, 3) : 0;
            return [mix(P[i - 1][0], P[i][0], k), mix(P[i - 1][1], P[i][1], k), Math.atan2(P[i - 1][1] - P[i][1], P[i - 1][0] - P[i][0])];
          }
          d -= l;
        }
        return [...P[P.length - 1], 0];
      };
    // a chain of slices laid along the way it takes on the glass, so the body bends without steps
    const s = LEN / NSEG,
      wide = (LEN * PIC.lev.h) / PIC.lev.w,
      E = [];
    for (let j = 0; j <= NSEG; j++) {
      const d = j * s,
        h = hAt ? hAt(d) : lev.h;
      if (h === null) {
        E.push(null);
        continue;
      }
      const q = at0(Math.max(0.5, d)),
        w = Math.sin(d * 0.0062 - lev.sw) * 34 * ss(0.1, 1, d / LEN) * (1 + 0.4 * (lev.go ? 1 : 0));
      E.push(proj(q[0] - sin(q[2]) * w, q[1] + cos(q[2]) * w, h));
    }
    for (let j = NSEG - 1; j >= 0; j--) {
      const A = E[j + 1],
        B = E[j];
      if (!A || !B) continue;
      const dx = B[0] - A[0],
        dy = B[1] - A[1],
        l = Math.hypot(dx, dy),
        k = (A[2] + B[2]) / 2;
      pic('lev', (A[0] + B[0]) / 2, (A[1] + B[1]) / 2, l * 1.12 + 1, wide * k, {
        r: Math.atan2(dy, dx),
        uv: [1 - (j + 1.06) / NSEG, 0, 1 - (j - 0.06) / NSEG, 1],
        c: typeof c === 'function' ? c((j + 0.5) * s) : c,
        a
      });
    }
  }
  // a star of cracks where it has knocked
  const crack = (x, y, id, r = 330) => {
    const L = [];
    for (let k = 0; k < 8; k++) {
      let a = k * 0.785 + hash(id * 3.1 + k) * 0.7,
        px = x,
        py = y;
      const n = 6,
        len = r * (0.5 + hash(id + k * 7.7));
      for (let i = 1; i <= n; i++) {
        a += (hash(id * 9.1 + k * 3 + i) - 0.5) * 0.9;
        const nx = px + (cos(a) * len) / n,
          ny = py + (sin(a) * len) / n;
        L.push([px, py, nx, ny, 1 - i / (n + 1), (k * n + i) / (8 * n)]);
        px = nx;
        py = ny;
      }
    }
    return { L, x, y, t: 0 };
  };
  const spotOf = (i) => {
    if (i >= 10) return [2960, 1500];
    const w = WAY,
      a = wayEnds(i + 1);
    return [
      mix(a[0][0], a[1][0], 0.5) + [0, 210, 60, 150, 190, 60, 90, 230, -190, 30][i],
      mix(a[0][1], a[1][1], 0.5) + [0, 0, 200, 60, 0, 190, 130, 0, 60, 230][i]
    ];
  };
  const abyss = {
    box: [-900, -800, 6050, 4033],
    h0: -900,
    R: 420,
    mx: 96,
    my: 64,
    flow: { d: [1, 0.2], v: 0.2, a: 6, fx: 0.02, fy: 0.01, gl: 0.4, c: [0.3, 0.7, 0.9] }
  };
  const e1 = { box: [-700, -433, 5650, 3767], h0: -60, R: 26, mx: 24, my: 16, flow: null, alpha: 1 };
  WORLD('frozen_abyss', {
    bosses,
    places,
    way,
    rooms,
    omen,
    abyss,
    e1,
    layers: ['e1'],
    pics: { lev: 'lev.webp' },
    bridge: [
      null,
      'The lantern ice',
      'The pack ice',
      'The shelf ice',
      'The marching ice',
      'The harpy’s ice',
      'The mirror ice',
      'The hoard ice',
      'The star ice',
      'The giant’s ice',
      'The royal ice'
    ],
    rises: 'freezes over',
    rest: 'The lamps stay lit. Only ash and your sword are left.',
    loops: ['ice', 'pack', 'hail', 'fog'],
    hits: ['whale'],
    bed: 'ice',
    bedVol: 0.6,
    beat: 0.5,
    go: 'Step onto the ice',
    deeper: 'Go on',
    last: 'Look under the ice',
    hello: 'Drag to look around. Your torch melts the ice.',
    quiet: 'The ice is quiet',
    listen: 'It knocks once, from below.',
    firstLine: 'The soul goes through the ice. A shadow turns to follow it.',
    lastLine: 'The winter was never the danger.',
    sinkTo: [0.5, 0.45, -420, 0.5],
    clear: [0.008, 0.02, 0.03],
    deepAmb: [0.86, 1.02, 1.12],
    deepNear: 0.74,
    deepFog: [0.02, 0.06, 0.08],
    deepMist: 0.3,
    fogC: [0.1, 0.15, 0.2],
    under: [0.06, 0.2, 0.28],
    haze: 0.34,
    mistC: [0.09, 0.13, 0.17],
    mists: 5,
    mistH: -20,
    sway: 3.6,
    lv: [0.52, 0.55, 0.5, 0.33, 0.25],
    pad: [110, 150, 110, 330],
    soulC: [0.5, 1.2, 1.5],
    silC: [0.01, 0.03, 0.05],
    touch: { c: [1.25, 1.02, 0.82], r: 330, h: 70, halo: [1, 0.8, 0.55], ember: [0.9, 1, 1.15], em: [0.05, 0.08, 0.1, 1] },
    lantern: [1.4, 1, 0.62],
    moth: null,
    birth: {
      c: [1, 1.7, 2.2],
      edge: 0.16,
      noise: 0.2,
      ms: 2200,
      snd: ['frost_crackle', 'finale_crack', 'frost_crackle'],
      end: 'finale_crack',
      each(k, n) {
        const P = wayEnds(n),
          e = mix(-0.1, 1.1, k),
          x = mix(P[0][0], P[1][0], e),
          y = mix(P[0][1], P[1][1], e);
        for (let i = 0; i < 3; i++)
          ember(x + rnd(-46, 46), y + rnd(-34, 34), 10, ICE[i], { vy: rnd(-70, -10), vx: rnd(-40, 40), l: rnd(0.5, 1.2), s: rnd(1, 3) });
        if (Math.random() < 0.3) ember(x + rnd(-40, 40), y + rnd(-30, 30), 10, [1, 1, 1], { sp: 'flake', s: rnd(8, 18), l: 1.4, vy: rnd(-40, -10) });
      }
    },
    wayOpt: (i) => (i <= openW ? { amb: mul([0.78, 0.98, 1.16], 0.8) } : null),
    wholeOf: () => ({ x: clamp(centre('c' + cur())[0], 900, 3500), y: 1450, z: ZMIN(), h: 0 }),
    travel: 'slide',
    pace: 2.7,
    riding(k, p, L) {
      hero.lean = clamp(p[2] / 260, -0.2, 0.2) * Math.sin((Math.min(1, k * 4) * Math.PI) / 2) * (1 - ss(0.86, 1, k));
      if (Math.random() < 0.6)
        ember(hero.x - hero.dir * 12 + rnd(-8, 8), hero.y + 2, heightAt(hero.x, hero.y) + 4, ICE[1], {
          vx: -hero.dir * rnd(20, 90),
          vy: rnd(-40, 0),
          g: 120,
          l: rnd(0.3, 0.7),
          s: rnd(1, 2.4)
        });
    },
    look: { vig: 0.6, gain: [0.97, 1, 1.05] },
    lookIn: { vigIn: 0.58, gain: [0.97, 1, 1.05], frost: 0.07 },
    air: [
      { n: 70, s: [0.9, 2.6], c: [0.92, 0.97, 1.04], a: 0.62, vx: 26, vy: 40, sway: 22, add: 0 },
      { n: 6, sp: 'flake', s: [8, 16], c: [0.9, 1, 1.1], a: 0.5, vx: 18, vy: 24, sway: 30, spin: 0.7 }
    ],
    hide: [[2512, 1420, 2672, 1580]],
    run: [
      [2, 3],
      [3, 1],
      [9, 2]
    ].map((e) => ({ n: e[0], k: e[1], s: [60, 110], z: 26, idle: 'fox0', run: ['fox1', 'fox2'], fps: 7 })),
    fly: [
      { n: 0, k: 3, r: [140, 300], h: [120, 240], z: 30, frames: ['gull1', 'gull2', 'gull3', 'gull2'], fps: 7, slow: 0.7, c: [0.62, 0.68, 0.76] },
      { n: 5, k: 4, r: [120, 280], h: [140, 260], z: 30, frames: ['gull1', 'gull2', 'gull3', 'gull2'], fps: 7, slow: 0.7, c: [0.62, 0.68, 0.76] },
      { n: 10, k: 4, r: [220, 420], h: [180, 320], z: 32, frames: ['gull1', 'gull2', 'gull3', 'gull2'], fps: 7, slow: 0.6, c: [0.62, 0.68, 0.76] }
    ],
    setup() {
      levReset(300, 1500, -0.2);
      lev.go = null;
      lev.h = -430;
      crk = [];
      for (let i = 1; i <= 10; i++) {
        if (!isSlain(i)) continue;
        const s = spotOf(i);
        crk.push({ ...crack(s[0], s[1], i), t: 9 });
      }
      melt.k = 0;
      leap = null;
    },
    jumped() {
      crk = [];
      for (let i = 1; i <= 10; i++) {
        if (!isSlain(i)) continue;
        const s = spotOf(i);
        crk.push({ ...crack(s[0], s[1], i), t: 9 });
      }
    },
    tick(dt) {
      levStep(dt);
      crk.forEach((c) => {
        c.t += dt;
      });
      if (ptr.on && torch && view === 'map') {
        melt.x = torch.x;
        melt.y = torch.y;
        melt.k += (1 - melt.k) * Math.min(1, dt * 2.6);
      } else melt.k = Math.max(0, melt.k - dt * 0.3);
      froz += ((ptr.on ? 0 : 0.13) - froz) * dt * (ptr.on ? 3 : 0.16);
      lev.lum += ((lev.go ? 1 : 0.35) - lev.lum) * dt * 2;
    },
    lens: () => ({ frost: froz }),
    deep(dt) {
      levDraw(null, [0.56 + 0.24 * lev.lum, 0.76 + 0.26 * lev.lum, 0.86 + 0.24 * lev.lum], 1);
      const e = [cos(lev.a), sin(lev.a)];
      [-54, 30].forEach((o) => {
        const p = proj(lev.x - e[0] * 134 - e[1] * o, lev.y - e[1] * 134 + e[0] * o, lev.h + 20);
        glow(p[0], p[1], 62 * p[2], [0.4, 1.3, 1.2], 0.4 + 0.5 * lev.lum);
        glow(p[0], p[1], 17 * p[2], [0.9, 1.5, 1.4], 0.5 + 0.6 * lev.lum);
      });
      flush();
      if (S.e1)
        relief(S.e1, {
          cam: CAM,
          tilt,
          amb: mul([0.74, 0.9, 1.02], mix(1, 0.8, near)),
          torch: ptr.k > 0.05 ? torch : null,
          sh: 0,
          sway: 0,
          hole: melt.k > 0.02 ? [melt.x, melt.y, 250 * (0.35 + 0.65 * melt.k), Math.min(1, melt.k * 1.6)] : null
        });
      for (const c of crk) {
        const k = ss(0, 0.7, c.t);
        for (const l of c.L) {
          if (l[5] * 0.8 > k) continue;
          const a = proj(l[0], l[1], -58),
            b = proj(l[2], l[3], -58);
          if (Math.max(a[0], b[0]) < -20 || Math.min(a[0], b[0]) > VW + 20) continue;
          line(a[0], a[1] + 1.5, b[0], b[1] + 1.5, 7 * l[4] * a[2] + 1, [0.01, 0.04, 0.06], 0.6, 0);
          line(a[0], a[1], b[0], b[1], 3.4 * l[4] * a[2] + 0.6, [0.85, 1.05, 1.2], 0.55, 1);
        }
      }
      if (melt.k > 0.3 && near > 0.4 && Math.random() < dt * 9)
        ember(melt.x + rnd(-120, 120), melt.y + rnd(-120, 120), -300, [0.6, 0.9, 1], { vh: rnd(80, 200), vx: 0, vy: 0, l: 1.3, s: rnd(1.5, 4) });
    },
    // once it jumps, it jumps over everything
    over(dt) {
      if (!leap) return;
      leap.t += dt;
      const k = leap.t / leap.d;
      levDraw(
        (d) => {
          const q = k * 1.9 - 0.05 - (d / LEN) * 0.62;
          if (q < 0 || q > 1) return null;
          return -90 + 760 * Math.sin(q * Math.PI);
        },
        (d) => {
          const q = clamp(k * 1.9 - 0.05 - (d / LEN) * 0.62, 0, 1),
            z = 0.62 + 0.5 * Math.sin(q * Math.PI);
          return [z, z * 1.06, z * 1.12];
        },
        1
      );
      if (k > 1.1) leap = null;
    },
    stir() {
      const p = [cam.x + rnd(-120, 120), cam.y + rnd(-80, 160)];
      lev.go = [p[0], p[1], 520];
      setTimeout(() => {
        if (WID === 'frozen_abyss' && lev.go && lev.go[2] === 520) {
          lev.go = null;
          if (view !== 'map') return;
          SND.play('whale', 0.7, rnd(-0.4, 0.4), rnd(0.8, 1));
          thump(0.4);
          tween(900, (k) => {
            shake = 0.3 * (1 - k);
          });
          for (let i = 0; i < 18; i++)
            ember(cam.x + (rnd(-0.5, 0.5) * VW) / cam.z, cam.y + (rnd(-0.4, 0.5) * VH) / cam.z, 0, ICE[i % 3], {
              vy: rnd(-90, -20),
              l: rnd(0.6, 1.4),
              s: rnd(1, 3)
            });
        }
      }, 3200);
    },
    // it comes for every soul
    async tribute(w, i, last) {
      const f = footOf(i),
        h0 = baseOf(i),
        a = { x: f[0], y: f[1] - 60, h: h0 + 60 },
        s = spotOf(i);
      soul = { ...a, a: 0, s: 1 };
      SND.play('magic_shimmer', 0.7, 0, 0.7);
      const d0 = Math.atan2(s[1] - f[1], s[0] - f[0]) + 1.9;
      levReset(s[0] - cos(d0) * 2100, s[1] - sin(d0) * 2100, d0);
      lev.v = 165;
      lev.go = [s[0], s[1], 180];
      await w(
        tween(800, (k) => {
          soul.a = k;
          soul.y = a.y - 50 * k;
        })
      );
      const s0 = { ...soul };
      fly({ x: s[0], y: s[1], z: ZH() * 0.72, h: -60 }, 1500);
      if (firstWin || last) say(last ? W.lastLine : W.firstLine, 3400);
      firstWin = false;
      await w(
        tween(1500, (k) => {
          soul.x = mix(s0.x, s[0], k);
          soul.y = mix(s0.y, s[1], k) - 60 * Math.sin(k * Math.PI);
          soul.h = mix(s0.h, 10, k);
        })
      );
      SND.play('frost_crackle', 0.8);
      melt.x = s[0];
      melt.y = s[1];
      const far = Math.hypot(lev.x - s[0], lev.y - s[1]) - 60;
      lev.v = far / 1.6;
      lev.go = [s[0], s[1], far / 1.6];
      await w(
        tween(
          1600,
          (k, t) => {
            melt.x = s[0];
            melt.y = s[1];
            melt.k = t;
            soul.h = mix(10, -400, k);
          },
          (k) => Math.min(1, k * 1.3) ** 2
        )
      );
      soul = null;
      crk.push(crack(s[0], s[1], i));
      SND.play('whale', 1, 0, last ? 0.7 : 0.9);
      SND.play('finale_crack', 1, 0, 0.7);
      thump(1);
      tween(1000, (k) => {
        shake = 0.6 * (1 - k);
      });
      powerT = last ? 1.5 : powerOf(won);
      for (let k = 0; k < 40; k++)
        ember(s[0] + rnd(-120, 120), s[1] + rnd(-90, 90), 0, ICE[k % 3], {
          vx: rnd(-140, 140),
          vy: rnd(-220, -20),
          g: 260,
          l: rnd(0.6, 1.5),
          s: rnd(1.4, 5)
        });
      lev.go = [s[0] + cos(lev.a) * 2600, s[1] + sin(lev.a) * 2600, 700];
      await w(pause(last ? 2200 : 900));
      lev.go = null;
    },
    async finale(w) {
      const c = [2960, 1330];
      lev.go = null;
      await w(fly({ x: c[0], y: c[1] + 60, z: ZH() * 0.42, h: 0 }, 2600));
      SND.hush('ice', 0.3);
      SND.breath(0);
      await w(pause(1300));
      say('Winter was the lid.', 4600);
      levReset(c[0] - 1500, c[1] + 760, -0.42);
      lev.go = [c[0] + 3200, c[1] - 900, 980];
      leap = { t: 0, d: 4.6 };
      crk.push(crack(c[0] - 900, c[1] + 480, 77, 700), crack(c[0] + 900, c[1] - 260, 78, 700));
      SND.play('finale_burst', 1);
      SND.play('finale_crack', 1, 0, 0.5);
      SND.play('whale', 1, 0, 0.6);
      SND.play('dragon_roar', 1, 0, 0.5, 0.3);
      SND.breath(1, 0.8);
      SND.place('ice', 0.6);
      tween(3400, (k) => {
        shake = 0.75 * (1 - k);
      });
      for (let k = 0; k < 110; k++)
        ember(c[0] - 900 + rnd(-240, 240), c[1] + 480 + rnd(-160, 160), rnd(0, 60), ICE[k % 3], {
          sp: k % 3 ? undefined : 'shard',
          vx: rnd(-320, 420),
          vy: rnd(-460, 40),
          g: 380,
          l: rnd(1, 2.6),
          s: k % 3 ? rnd(3, 9) : rnd(14, 60)
        });
      await w(pause(4300));
      SND.play('rock_crumble_2', 1, 0, 0.6);
      tween(1200, (k) => {
        shake = 0.6 * (1 - k);
      });
      await w(pause(700));
      lev.go = null;
      await w(fly(whole(), 3400));
      await w(pause(1200));
    }
  });
})();
