// Shadow Realm: pieces of a city hang from the fingers of somebody very large. Strings can be plucked, places swing, and every win cuts one string.
(() => {
  const INK = { d: [0.3, 1], v: 0.3, a: 5, fx: 0.04, fy: 0.02, gl: 0.5, c: [0.7, 0.4, 1.1] },
    VIO = [0.95, 0.5, 1.6],
    F2 = [
      [0.8, 0.4, 1.4],
      [0.5, 0.3, 0.9],
      [1.1, 0.8, 1.5]
    ],
    INKC = [0.05, 0.03, 0.08];
  const bosses = [
    {
      place: 'The Nursery',
      lore: 'Look under the beds. Then look at the ceiling.',
      eye: [1.1, 0.6, 1.7],
      glow: 0.8,
      float: 1,
      rig: RIG([
        [0.2, 0.36, 0.14, 0.012, 0.012, 0.07, 1.3],
        [0.8, 0.15, 0.2, 0.024, 0.02, 0.1, 1.1, 1],
        [0.1, 0.62, 0.1, 0.018, 0.016, 0.14, 1.5, 2],
        [0.45, 0.8, 0.18, 0.026, 0.012, 0.08, 1.2, 0.6],
        [0.4, 0.5, 0.1, 0.012, 0.012, 0.08, 1.4]
      ])
    },
    {
      place: 'The Silent Street',
      lore: 'Every door here has a bell. He took out all the clappers.',
      eye: [1.2, 0.5, 1.7],
      glow: 0.9,
      rig: RIG([
        [0.37, 0.22, 0.12, 0.01, 0.008, 0.06, 1.3],
        [0.08, 0.3, 0.12, 0.014, 0.018, 0.1, 1.6, 1],
        [0.88, 0.3, 0.12, 0.014, 0.018, 0.1, 1.6, 2.2],
        [0.2, 0.1, 0.16, 0.026, 0.014, 0.08, 1.1, 0.6],
        [0.7, 0.08, 0.16, 0.026, 0.014, 0.08, 1.1, 2],
        [0.5, 0.75, 0.16, 0.006, 0.012, 0.04, 1.4]
      ])
    },
    {
      place: 'The Lamp Shop',
      lore: 'She does not eat flies. She eats what the flies fly to.',
      eye: [1, 0.5, 1.6],
      glow: 0.7,
      rig: RIG([
        [0.42, 0.58, 0.14, 0.008, 0.012, 0.05, 1.4],
        [0.6, 0.2, 0.2, 0.004, 0.012, 0, 1.2, 0.5],
        [0.1, 0.3, 0.12, 0.012, 0.014, 0.06, 1.8, 1],
        [0.93, 0.4, 0.12, 0.012, 0.014, 0.06, 1.8, 2.4],
        [0.08, 0.8, 0.1, 0, 0.012, 0.03, 2, 1, 1],
        [0.92, 0.85, 0.1, 0, 0.012, 0.03, 2, 2.6, 1]
      ])
    },
    {
      place: 'The Mirror Barracks',
      lore: 'He moves exactly when you do. Almost exactly.',
      eye: [1, 0.5, 1.6],
      glow: 0.5,
      rig: RIG([
        [0.5, 0.22, 0.12, 0.004, 0.006, 0.03, 0.8],
        [0.85, 0.2, 0.18, 0.008, 0.01, 0.03, 0.9, 1],
        [0.15, 0.4, 0.2, 0.024, 0.014, 0.06, 1.1, 2],
        [0.5, 0.5, 0.2, 0, 0.007, 0, 0.8, 0.4],
        [0.9, 0.6, 0.16, 0.024, 0.012, 0.06, 1.1, 0.6]
      ])
    },
    {
      place: 'The Black Sun Square',
      lore: 'The sun went out at market time. Something still does the shopping.',
      eye: [1.4, 1, 0.3],
      glow: 0.32,
      rig: RIG([
        [0.72, 0.45, 0.17, 0.01, 0.014, 0.06, 1.6],
        [0.3, 0.3, 0.22, 0.006, 0.012, 0.02, 1.5, 0.5],
        [0.1, 0.35, 0.14, 0.02, 0.014, 0.1, 1.4, 1],
        [0.85, 0.2, 0.12, 0.016, 0.02, 0.08, 2.2, 2],
        [0.8, 0.85, 0.1, 0, 0.012, 0.03, 1.7, 1, 1]
      ])
    },
    {
      place: 'The Library of the Unwritten',
      lore: 'Every book is empty. He is still looking for an ending he likes.',
      eye: [1, 0.5, 1.7],
      glow: 0.7,
      rig: RIG([
        [0.52, 0.22, 0.13, 0.008, 0.008, 0.05, 1],
        [0.73, 0.4, 0.14, 0.014, 0.016, 0.1, 1.6, 1],
        [0.12, 0.38, 0.12, 0.014, 0.022, 0.1, 1.2, 2],
        [0.17, 0.6, 0.13, 0.014, 0.022, 0.1, 1.3, 0.6],
        [0.83, 0.62, 0.12, 0.014, 0.022, 0.1, 1.25, 1.7],
        [0.4, 0.88, 0.2, 0.014, 0.004, 0.04, 0.9]
      ])
    },
    {
      place: 'The Drained Canal',
      lore: 'They let the water out to see what was at the bottom.',
      eye: [1, 0.5, 1.6],
      glow: 0.6,
      rig: RIG([
        [0.2, 0.24, 0.15, 0.018, 0.018, 0.1, 1.2],
        [0.55, 0.12, 0.15, 0.02, 0.016, 0.1, 1.1, 1.4],
        [0.76, 0.3, 0.15, 0.018, 0.018, 0.1, 1.3, 2.6],
        [0.3, 0.7, 0.22, 0.006, 0.008, 0.02, 0.9],
        [0.8, 0.75, 0.16, 0.02, 0.008, 0.06, 1, 1]
      ])
    },
    {
      place: 'The Fallen Belltower',
      lore: 'The bell rang once, when it fell. He has been sleeping on the sound.',
      eye: [1.1, 0.5, 1.7],
      glow: 0.7,
      float: 0.8,
      rig: RIG([
        [0.2, 0.16, 0.2, 0.014, 0.026, 0.12, 1.6],
        [0.82, 0.16, 0.2, 0.014, 0.026, 0.12, 1.6, 0.3],
        [0.4, 0.42, 0.12, 0.012, 0.012, 0.06, 1.2, 1],
        [0.14, 0.76, 0.17, 0.016, 0.016, 0.16, 1.4, 2],
        [0.75, 0.85, 0.18, 0.022, 0.01, 0.07, 1.1, 0.6],
        [0.53, 0.6, 0.16, 0.006, 0.008, 0.03, 1]
      ])
    },
    {
      place: 'The Missing Quarter',
      lore: 'There were forty streets here. The footprints start at the first.',
      eye: [1.1, 0.5, 1.7],
      glow: 0.8,
      rig: RIG([
        [0.68, 0.22, 0.14, 0.005, 0.007, 0.04, 0.8],
        [0.15, 0.6, 0.17, 0.01, 0.012, 0.05, 0.9, 1],
        [0.82, 0.62, 0.17, 0.01, 0.012, 0.05, 0.9, 2.5],
        [0.5, 0.35, 0.22, 0, 0.008, 0, 0.8, 0.4]
      ])
    },
    {
      place: 'The Theatre',
      lore: 'Every seat is taken. It is better not to look by whom.',
      eye: [1.2, 1.1, 1.3],
      glow: 0.5,
      rig: RIG([
        [0.48, 0.2, 0.14, 0.006, 0.01, 0.04, 1],
        [0.2, 0.15, 0.12, 0.02, 0.02, 0.12, 1.4, 1],
        [0.8, 0.1, 0.13, 0.02, 0.022, 0.12, 1.5, 2],
        [0.06, 0.35, 0.1, 0.018, 0.018, 0.12, 1.3, 0.6],
        [0.92, 0.45, 0.12, 0.018, 0.018, 0.12, 1.2, 2.6],
        [0.1, 0.72, 0.12, 0.016, 0.016, 0.1, 1.4, 1.7],
        [0.9, 0.65, 0.12, 0.016, 0.016, 0.1, 1.5, 0.3],
        [0.5, 0.5, 0.22, 0.008, 0.01, 0.02, 1.1]
      ])
    }
  ];
  const D = [1.14, 1.06, 1.26];
  const places = [
    { day: D, view: [0.5, 0.5], title: [0.56, 0.36] },
    { foot: [0.52, 0.56], size: 214, day: D, more: [[0.66, 0.38, 0.5, 200, VIO, 0.7, 0.7]] },
    { foot: [0.46, 0.61], size: 226, day: D },
    {
      foot: [0.52, 0.61],
      size: 232,
      day: D,
      more: [
        [0.36, 0.3, 0.5, 240, VIO, 0.6, 0.3],
        [0.75, 0.56, 0.5, 200, VIO, 0.5, 0.4]
      ]
    },
    { foot: [0.42, 0.55], size: 238, day: D },
    { foot: [0.5, 0.56], size: 230, day: D, more: [[0.38, 0.16, 0.7, 340, [1, 0.8, 1.3], 0.8, 0.3]] },
    { foot: [0.5, 0.59], size: 232, day: D },
    { foot: [0.47, 0.635], size: 240, day: D },
    { foot: [0.52, 0.59], size: 244, day: D },
    { foot: [0.5, 0.665], size: 244, day: D },
    { foot: [0.53, 0.52], size: 320, day: D, more: [[0.58, 0.3, 0.6, 420, VIO, 0.8, 0.5]] }
  ];
  const way = [
    {
      in: [
        [0.58, 0.4],
        [0.55, 0.5]
      ],
      s: [0.5, 0.57],
      out: [
        [0.7, 0.58],
        [0.95, 0.6]
      ]
    },
    {
      in: [
        [0.07, 0.68],
        [0.2, 0.62]
      ],
      s: [0.3, 0.59],
      out: [
        [0.75, 0.62],
        [0.95, 0.68]
      ]
    },
    {
      in: [
        [0.05, 0.68],
        [0.17, 0.66]
      ],
      s: [0.27, 0.64],
      out: [
        [0.7, 0.68],
        [0.95, 0.7]
      ]
    },
    {
      in: [
        [0.05, 0.65],
        [0.16, 0.63]
      ],
      s: [0.31, 0.63],
      out: [
        [0.58, 0.71],
        [0.64, 0.78],
        [0.68, 0.87]
      ]
    },
    {
      in: [
        [0.93, 0.27],
        [0.8, 0.33],
        [0.72, 0.4]
      ],
      s: [0.65, 0.49],
      out: [
        [0.3, 0.65],
        [0.18, 0.7],
        [0.1, 0.75]
      ]
    },
    {
      in: [
        [0.93, 0.37],
        [0.82, 0.43]
      ],
      s: [0.72, 0.52],
      out: [
        [0.3, 0.62],
        [0.16, 0.65],
        [0.06, 0.68]
      ]
    },
    {
      in: [
        [0.93, 0.73],
        [0.84, 0.65]
      ],
      s: [0.72, 0.6],
      out: [
        [0.6, 0.67],
        [0.55, 0.73],
        [0.55, 0.8]
      ]
    },
    {
      in: [
        [0.2, 0.23],
        [0.3, 0.24],
        [0.45, 0.24],
        [0.58, 0.34],
        [0.65, 0.45]
      ],
      s: [0.67, 0.56],
      out: [
        [0.76, 0.5],
        [0.85, 0.44],
        [0.93, 0.42]
      ]
    },
    {
      in: [
        [0.07, 0.32],
        [0.16, 0.38],
        [0.25, 0.46]
      ],
      s: [0.3, 0.55],
      out: [
        [0.7, 0.65],
        [0.78, 0.7],
        [0.85, 0.78]
      ]
    },
    {
      in: [
        [0.12, 0.32],
        [0.27, 0.42],
        [0.33, 0.5]
      ],
      s: [0.275, 0.6],
      out: [
        [0.36, 0.73],
        [0.2, 0.83]
      ]
    },
    {
      in: [
        [0.92, 0.15],
        [0.84, 0.2],
        [0.86, 0.42],
        [0.8, 0.55]
      ],
      s: [0.75, 0.585],
      out: []
    }
  ];
  const RF = { d: [0, 1], v: 0.35, a: 4, fx: 0.04, fy: 0.03, gl: 0.1, c: [0.7, 0.5, 1] },
    T1 = [0.92, 0.82, 1];
  const rooms = [
    null,
    { foot: [0.5, 0.62], size: 380, day: D, rim: [1, 0.6, 1.6], torch: T1, more: [[0.54, 0.46, 0.1, 420, VIO, 1, 0.5]] },
    { foot: [0.5, 0.64], size: 408, day: D, rim: [0.9, 0.7, 1.4], torch: T1, more: [[0.51, 0.5, 0.05, 520, [0.9, 0.8, 1.2], 1, 0.2]] },
    { foot: [0.5, 0.655], size: 424, day: D, rim: [1, 0.6, 1.6], torch: T1, more: [[0.5, 0.5, 0.05, 560, [1, 0.8, 1.4], 1.1, 0.2]] },
    { foot: [0.5, 0.64], size: 430, day: D, rim: [0.9, 0.7, 1.5], torch: T1, more: [[0.5, 0.47, 0.05, 460, [1, 0.95, 1.2], 1, 0.2]] },
    { foot: [0.5, 0.61], size: 420, day: D, rim: [1.2, 0.9, 1.5], torch: T1, more: [[0.5, 0.32, 0.05, 560, [1.1, 0.95, 1.4], 1, 0.2]] },
    { foot: [0.5, 0.65], size: 418, day: D, rim: [0.9, 0.8, 1.5], torch: T1, more: [[0.5, 0.44, 0.05, 540, [0.95, 0.95, 1.15], 1, 0.2]] },
    { foot: [0.5, 0.6], size: 432, day: D, rim: [1, 0.6, 1.6], torch: T1, more: [[0.5, 0.5, 0.1, 460, VIO, 1, 0.5]] },
    { foot: [0.5, 0.63], size: 432, day: D, rim: [1, 0.9, 1.4], torch: T1, more: [[0.5, 0.5, 0.05, 560, [1, 1, 1.15], 1, 0.1]] },
    { foot: [0.5, 0.655], size: 448, day: D, rim: [1, 0.9, 1.4], torch: T1, more: [[0.5, 0.35, 0.05, 620, [0.95, 0.95, 1.1], 1, 0.1]] },
    { foot: [0.5, 0.63], size: 456, day: D, rim: [1.1, 0.6, 1.7], torch: T1, more: [[0.5, 0.4, 0.05, 480, VIO, 1.1, 0.5]] }
  ];
  rooms.forEach((r) => {
    if (r) {
      r.flow = RF;
      r.mist = 0.3;
      r.burnC = [1.4, 0.7, 2.6];
    }
  });
  const omen = [
    null,
    // the wardrobe is open a finger wide. It was closed when you came in
    {
      len: 5.2,
      amb: 'box',
      cues: [
        [0.5, 'door_creak', 0.7, 0, 0.7],
        [1.5, 'shell_shuffle', 0.5, -0.6, 0.9],
        [2.1, 'shell_shuffle', 0.5, 0.6, 0.9],
        [
          2.7,
          () => {
            SND.play('door_creak_2', 0.9, 0, 0.6);
            SND.hush('box', 0.3);
          }
        ],
        [
          3.7,
          () => {
            SND.play('swing_whoosh_2', 0.9, 0, 0.8);
            SND.play('creature_growl', 0.8, 0, 1.9);
            SND.play('dungeon_boss_appear_2', 0.9, 0, 1.2);
          }
        ]
      ],
      run(r, p) {
        const o = ss(2.6, 3.1, p) * (1 - ss(3.6, 3.8, p)),
          u = ss(3.6, 4.2, p);
        r.amb = mix(0.34, AMB, u) * (1 - 0.8 * o);
        r.wake = Math.max((1 - 0.2 * ss(0.4, 1, p)) * (1 - o), u);
        r.torch = mix(0.4, 1, u) * (1 - 0.6 * o);
        V.spot(r, 0.54, 0.46, 60 + 110 * ss(0.5, 2.6, p), VIO, 0.9 * (1 - u));
        V.eyes(
          r,
          p,
          [
            [0.18, 0.57, 1.3],
            [0.82, 0.57, 1.3],
            [0.27, 0.52],
            [0.74, 0.52]
          ],
          [1.1, 0.6, 1.7],
          1.4,
          3.5,
          3.4,
          0.3
        );
        const k = Math.pow(ss(2.7, 4, p), 1.6);
        r.a = p > 2.7 ? 1 : 0;
        r.u = mix(0.54, 0.5, k);
        r.v = mix(0.5, 0.62, k);
        r.scale = mix(0.1, 1, k);
        r.dx = Math.sin(p * 7) * 40 * (1 - k);
        r.sil = 1 - u;
        V.look(r, p, 2.8, 4.6);
        r.turn = 0.05 * Math.sin(p * 2) * (1 - u);
        r.shake = at(p, 3.7, 0.4) * 0.3;
      }
    },
    // steps behind you. There is no behind in this street
    {
      len: 5.2,
      amb: 'hunt',
      cues: [
        [0.5, 'footstep_stone', 0.7, -0.9, 1.1],
        [0.9, 'footstep_stone_2', 0.7, -0.9, 1.1],
        [
          1.6,
          () => {
            SND.play('footstep_stone_3', 0.9, 0.9, 1.1);
            SND.hush('hunt', 0.2);
          }
        ],
        [2, 'footstep_stone', 0.9, 0.9, 1.1],
        [2.9, () => SND.play('cloth_rustle', 1, 0, 0.8)],
        [
          3.45,
          () => {
            SND.play('swing_whoosh', 1, 0, 1.4);
            SND.play('hit_physical', 0.7);
            SND.play('dungeon_boss_appear', 0.9, 0, 1.2);
          }
        ]
      ],
      run(r, p) {
        const d1 = V.dark(r, p, 1.15, 1.45),
          d2 = V.dark(r, p, 2.25, 2.55),
          d3 = V.dark(r, p, 3.05, 3.45);
        const s = p < 1.3 ? 0 : p < 2.4 ? 1 : p < 3.25 ? 2 : 3,
          L = [null, [0.14, 0.56, 0.4], [0.85, 0.6, 0.6], [0.5, 0.64, 1]][s];
        if (!L) r.a = 0;
        else {
          r.u = L[0];
          r.v = L[1];
          r.scale = L[2];
        }
        r.sil = s === 3 ? 0 : 1;
        r.sp = s === 3 ? 1 : 0.1;
        r.eye = s === 3 ? mix(1.5, 0.12, ss(4.2, 5, p)) : 1.5;
        if (s < 3) {
          r.amb *= 0.55;
          r.torch *= 0.5;
          r.lamp *= 0.7;
        }
        if (p > 3.45 && p < 3.8) r.slash = [1, -0.55, 0, at(p, 3.45, 0.35)];
        V.flash(r, p, 3.45, [0.8, 0.6, 1], 0.4);
        r.shake = at(p, 3.45, 0.5) * 0.6;
      }
    },
    // the lamps go into a sack, one after another. Then the sack comes down
    {
      len: 5.6,
      amb: 'hall',
      cues: [
        [0.5, 'torch_ignite', 0.4, -0.6, 0.5],
        [0.95, 'torch_ignite', 0.4, 0.6, 0.5],
        [1.4, 'torch_ignite', 0.4, -0.3, 0.45],
        [1.85, 'torch_ignite', 0.4, 0.3, 0.45],
        [
          2.4,
          () => {
            SND.play('shell_shuffle', 0.8, 0, 0.6);
            SND.hush('hall', 0.1);
          }
        ],
        [3.2, 'shell_shuffle', 0.9, 0, 0.5],
        [
          4.1,
          () => {
            thump(0.6);
            SND.play('creature_growl_3', 0.8, 0, 1.5);
            SND.play('dungeon_boss_appear', 0.9, 0, 1);
          }
        ]
      ],
      run(r, p) {
        const o = ss(0.4, 2.1, p),
          u = ss(3.9, 4.5, p);
        V.shut(r, Math.max(1 - o, u));
        r.amb = mix(mix(0.4, 0.1, o), AMB, u);
        r.lamp = mix(1 - 0.6 * o, 1, u);
        r.torch = mix(0.3, 1, u);
        V.eyes(
          r,
          p,
          [
            [0.5, 0.28],
            [0.46, 0.3, 0.7],
            [0.54, 0.3, 0.7],
            [0.44, 0.27, 0.6],
            [0.56, 0.27, 0.6]
          ],
          [1, 0.5, 1.7],
          2.2,
          3.1,
          5,
          0.05
        );
        const k = ss(2.4, 4.1, p);
        r.a = ss(2.4, 2.6, p);
        r.dy = -780 * (1 - k);
        r.scale = mix(0.7, 1, k);
        r.dx = Math.sin(p * 2.2) * 26 * (1 - k);
        r.sil = 1 - u;
        r.sp = 1.8;
        V.look(r, p, 2.6, 4.9);
        const s = 1 - ss(4.2, 4.6, p);
        if (r.a > 0)
          r.back.push(() => {
            const e = RM.at;
            line(e[0] + r.dx * 0.3, -20, e[0] + e[2] * 0.08, e[1] - e[2] * 0.84, 2.6, [0.9, 0.8, 1.1], 0.85 * s, 0);
          });
        V.threads(
          r,
          p,
          0.5,
          4.2,
          [
            [0.7, 0.62, 0.85],
            [0.9, 0.7, 1.2]
          ],
          8,
          3
        );
        r.shake = at(p, 4.1, 0.4) * 0.4;
      }
    },
    // the mirror at the end shows the room. It shows somebody behind you too
    {
      len: 5.3,
      amb: 'void',
      cues: [
        [0.7, 'armor_clink', 0.5, 0, 0.8],
        [1.4, 'armor_clink_2', 0.6, 0, 0.8],
        [
          2.3,
          () => {
            SND.play('finale_crack', 0.8, 0, 1.3);
          }
        ],
        [
          2.8,
          () => {
            SND.play('finale_crack', 1);
            SND.play('frost_crackle', 0.9);
            SND.hush('void', 0.1);
          }
        ],
        [
          3.3,
          () => {
            SND.play('armor_clink', 1, 0, 0.7);
            thump(0.6);
          }
        ],
        [
          3.9,
          () => {
            SND.play('armor_clink_2', 1, 0, 0.65);
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.6, 4.2, p);
        r.amb = mix(0.34, AMB, u);
        r.wake = 1;
        r.torch = mix(0.4, 1, u);
        if (p < 2.8) {
          V.copy(r, 0.5, 0.545, mix(0.13, 0.19, ss(0.6, 2.6, p)), { sil: 0.7, light: [0.5, 0.45, 0.6], a: ss(0.4, 0.8, p), eye: 1.4, sp: 0.4 });
          r.a = 0;
        } else {
          const L = [3.3, 3.9];
          V.walk(r, p, L, 0.53, 0.3);
          V.steps(r, p, L, 0.7);
          r.sil = 1 - u;
          V.look(r, p, 2.8, 4.7);
        }
        r.shake += at(p, 2.3, 0.3) * 0.25 + at(p, 2.8, 0.5) * 0.5;
        V.flash(r, p, 2.8, [0.95, 0.9, 1], 0.5);
        if (p > 2.8 && p < 2.98)
          burst(
            0.5,
            0.46,
            14,
            [
              [1, 1, 1.1],
              [0.7, 0.6, 0.9]
            ],
            { v: [200, 820], w: 24, s: [2, 7], g: 700 }
          );
        V.waves(r, p, [2.8], 0.5, 0.46);
        if (p > 0.8 && p < 2.8) r.eye = 0;
      }
    },
    // it is noon. The black sun looks down, and its reflection has legs
    {
      len: 5.2,
      amb: 'gale',
      cues: [
        [0.5, 'gong_hit', 0.6, 0, 0.6],
        [1.4, 'creature_growl', 0.7, -0.7, 0.8],
        [2.1, 'creature_growl_2', 0.8, 0.7, 0.8],
        [2.8, () => SND.hush('gale', 0.2)],
        [
          3.5,
          () => {
            thump(1);
            SND.play('creature_growl_3', 1, 0, 0.8);
            SND.play('dungeon_boss_appear', 1, 0, 0.9);
          }
        ]
      ],
      run(r, p) {
        const g = ss(0.3, 1.5, p),
          u = ss(3.4, 3.9, p),
          a = ss(1.3, 1.9, p),
          b = ss(2.1, 2.7, p);
        r.amb = mix(0.34 - 0.18 * g, AMB, u);
        r.wake = mix(1 - 0.5 * g, 1, u);
        r.torch = mix(0.35, 1, u);
        r.ray = [0.5, 0.32, 0.8 * g * (1 - 0.7 * u), 1.6];
        r.rayC = [0.7, 0.5, 1.2];
        if (g > 0)
          r.back.push(() => {
            const q = rp(0.5, 0.325),
              R = (122 + 5 * Math.sin(p * 5)) * RM.q.k;
            ringQ(q[0], q[1], R, R, [1.5, 1.2, 1.9], 0.5 * g);
          });
        if (a > 0 && a < 1) V.copy(r, mix(-0.3, 1.3, a), 0.52, 0.34, { sil: 1, eye: 1.2, sp: 3 });
        if (b > 0 && b < 1) V.copy(r, mix(1.4, -0.4, b), 0.58, 0.56, { sil: 1, eye: 1.2, sp: 3 });
        V.leap(r, p, 3.5, 0.55, 0.47, 0.18, 230);
        r.sil = 0.85 * (1 - u);
        V.look(r, p, 3, 4.6);
        if (p > 3.5 && p < 3.62) burst(0.5, 0.61, 10, F2, { up: 1, w: 130, v: [100, 480] });
      }
    },
    // the pages leave the shelves. They have found somebody to be about
    {
      len: 5.4,
      amb: 'masks',
      cues: [
        [0.5, 'scroll_unfurl', 0.6, -0.6],
        [1, 'scroll_unfurl', 0.7, 0.6, 0.9],
        [1.5, 'scroll_unfurl', 0.8, 0, 0.8],
        [
          3,
          () => {
            SND.play('hit_magical', 0.9, 0, 0.6);
          }
        ],
        [
          3.8,
          () => {
            SND.play('enchant_glow', 1, 0, 0.6);
            SND.play('dungeon_boss_appear_3', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.7, 4.3, p),
          g = ss(0.4, 1.6, p) * (1 - ss(3.4, 4, p));
        r.amb = mix(0.32, AMB, u);
        r.wake = 1;
        r.torch = mix(0.4, 1, u);
        r.sway += 10 * g;
        for (let j = 0; j < 40; j++) {
          const k = clamp((p - 0.5 - (j % 20) * 0.07) / 2.6, 0, 1);
          if (k <= 0 || k >= 1) continue;
          const a = j * 2.4 + k * 9,
            R = mix(330, 40, k * k),
            s = 12 + 22 * hash(j);
          (Math.sin(a) > 0 ? r.front : r.back).push(() => {
            const q = rp(0.5, 0.5);
            spr(own, 'page', q[0] + Math.cos(a) * R, q[1] + Math.sin(a) * R * 0.34 - (1 - k) * 160 + 40 * Math.sin(j), s, {
              mid: 1,
              r: p * 4 * (hash(j) - 0.5) + j,
              sx: 0.35 + 0.65 * Math.abs(Math.sin(p * 7 + j)),
              c: [0.5, 0.46, 0.6]
            });
          });
        }
        V.build(r, p, 2.2, 0.08, 0.7);
        r.sil = 0.4 * (1 - u);
        r.eye = 1.6 * ss(3.6, 3.8, p) * (1 - 0.9 * ss(4.6, 5.3, p)) + 0.1;
        V.flash(r, p, 3.8, [0.7, 0.4, 1], 0.4);
        V.waves(r, p, [3.8], 0.5, 0.45, 1);
        r.shake = at(p, 3.8, 0.4) * 0.4;
      }
    },
    // three gratings breathe out. The middle one stops
    {
      len: 5.3,
      amb: 'drip',
      cues: [
        [0.5, 'dragon_breath', 0.5, -0.5, 0.7],
        [1.2, 'dragon_breath', 0.5, 0.5, 0.65],
        [1.9, 'dragon_breath', 0.6, 0, 0.6],
        [
          2.7,
          () => {
            SND.play('chain_break', 1, 0, 0.7);
            SND.play('anvil_strike', 0.8, 0, 0.5);
          }
        ],
        [
          3.4,
          () => {
            SND.play('dragon_roar', 0.9, 0, 0.9);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
            thump(1);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.4, 4, p);
        r.amb = mix(0.3, AMB, u);
        r.wake = 1;
        r.torch = mix(0.35, 1, u);
        r.mist = 0.3 + 0.8 * ss(0.5, 2, p) * (1 - u);
        [
          [0.41, 0.5],
          [0.59, 0.57, 1.2],
          [0.5, 0.5, 1.9]
        ].forEach((e, j) => V.spot(r, e[0], 0.5, 90, VIO, at(p, [0.5, 1.2, 1.9][j], 1.1) * 0.8));
        V.eyes(
          r,
          p,
          [
            [0.41, 0.5],
            [0.59, 0.5],
            [0.5, 0.5, 1.5]
          ],
          [1.1, 0.6, 1.7],
          1.9,
          2.9,
          4,
          0.15
        );
        r.shake = at(p, 2.7, 0.5) * 0.6 + at(p, 3.4, 0.7) * 0.8;
        V.rise(r, p, 2.7, 3.5, [1, 0.5, 1.8], 1);
        r.sil = 0.8 * (1 - u);
        V.look(r, p, 2.8, 4.6);
        if (p > 2.7 && p < 2.85)
          burst(
            0.5,
            0.5,
            10,
            [
              [0.5, 0.5, 0.55],
              [0.9, 0.5, 1.5]
            ],
            { v: [160, 700], w: 60, s: [2, 6] }
          );
      }
    },
    // the bright gap in the wall closes. It was not the wall that moved
    {
      len: 5.4,
      amb: 'wind',
      cues: [
        [0.6, 'gong_hit', 0.5, 0.6, 0.5],
        [1.6, 'dragon_wings', 0.7, 0, 0.7],
        [2.4, 'dragon_wings', 0.8, 0, 0.7],
        [
          3,
          () => {
            SND.hush('wind', 0.1);
          }
        ],
        [
          3.7,
          () => {
            thump(1);
            SND.play('gong_hit', 1, 0.6, 0.5);
            SND.play('dragon_roar', 0.9, 0, 0.9);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const c = ss(1.2, 2.6, p),
          u = ss(3.6, 4.2, p);
        r.amb = mix(0.42 - 0.28 * c, AMB, u);
        r.wake = mix(1, 1, u);
        r.lamp = mix(1 - 0.7 * c, 1, u);
        r.torch = mix(0.4, 1, u) * (1 - 0.3 * c * (1 - u));
        if (p < 3.2) V.copy(r, 0.5, 0.53 + 0.05 * c, 0.2 + 0.34 * c, { sil: 1, a: ss(1, 1.4, p), eye: 1.4 * ss(2.5, 2.7, p), sp: 2 });
        V.drop(r, p, 3.7, 0.5, 900, 30);
        r.sil = 0.9 * (1 - u);
        V.look(r, p, 3.3, 4.8);
        r.sway += 8 * at(p, 3.7, 1);
        if (p > 3.2 && p < 3.7) r.shake += 0.2;
        if (p > 3.7 && p < 3.82)
          burst(
            0.5,
            0.64,
            14,
            [
              [0.6, 0.55, 0.7],
              [0.4, 0.3, 0.6]
            ],
            { up: 1, w: 150, v: [140, 620], s: [2, 6] }
          );
        V.waves(r, p, [3.7], 0.75, 0.6, 0.8);
      }
    },
    // the footprints come closer. There is nobody in them
    {
      len: 5.7,
      amb: 'rumble',
      cues: [0.6, 1.3, 2, 2.7]
        .map((t, j) => [
          t,
          () => {
            thump(0.5 + j * 0.15);
            SND.play('rock_crumble', 0.4 + j * 0.15, ((j % 2) - 0.5) * 0.8, 0.7);
          }
        ])
        .concat([
          [
            3.5,
            () => {
              SND.hush('rumble', 0.05);
              SND.hush('tension', 0.05);
            }
          ],
          [
            4.3,
            () => {
              SND.mood(1, 0.1);
              thump(1);
              SND.play('dragon_roar', 0.8, 0, 0.5);
              SND.play('dungeon_boss_appear', 1, 0, 0.6);
            }
          ]
        ]),
      run(r, p) {
        const h = ss(3.4, 3.6, p) * (1 - ss(4.2, 4.35, p)),
          u = ss(4.2, 4.9, p);
        r.amb = mix(0.44, AMB, u) * (1 - 0.5 * h);
        r.wake = 1;
        r.torch = mix(0.45, 1, u) * (1 - 0.5 * h);
        [
          [0.5, 0.545, 0.6, 0.5],
          [0.56, 0.58, 1.3, 0.8],
          [0.45, 0.635, 2, 1.2],
          [0.57, 0.7, 2.7, 1.8]
        ].forEach((e) => {
          r.shake += at(p, e[2], 0.4) * 0.35 * e[3];
          const k = ss(e[2], e[2] + 0.08, p) * (1 - ss(4.3, 5, p));
          if (k > 0)
            r.back.push(() => {
              const q = rp(e[0], e[1]);
              quad(glowTex, 0, q[0], q[1], 60 * e[3], 26 * e[3], 0, 1 / 3, 0, 2 / 3, 1, 0.01, 0.005, 0.02, 0.92 * k);
              [-1, -0.35, 0.35, 1].forEach((s) =>
                quad(
                  glowTex,
                  0,
                  q[0] + s * 24 * e[3],
                  q[1] - (17 - Math.abs(s) * 5) * e[3],
                  13 * e[3],
                  11 * e[3],
                  0,
                  1 / 3,
                  0,
                  2 / 3,
                  1,
                  0.01,
                  0.005,
                  0.02,
                  0.92 * k
                )
              );
              glow(q[0], q[1], 40 * e[3], VIO, 0.3 * at(p, e[2], 0.6));
            });
        });
        r.a = ss(3.5, 4.1, p);
        r.sil = 1 - u;
        r.eye = mix(1.6 * ss(3.7, 3.9, p), 0.12, ss(4.9, 5.6, p));
        r.sp = 0.3 + 0.7 * u;
        V.flash(r, p, 4.3, [0.6, 0.35, 1], 0.4);
        V.waves(r, p, [4.3], 0.5, 0.5, 1.2);
        r.shake += at(p, 4.3, 0.8) * 0.8;
      }
    },
    // the house goes dark, and the audience turns round
    {
      len: 7.4,
      amb: 'masks',
      cues: [
        [0.5, 'door_creak', 0.6, 0, 0.5],
        [1.6, 'teeth_clatter', 0.6, -0.7, 0.8],
        [2.2, 'teeth_clatter', 0.7, 0.7, 0.85],
        [
          2.8,
          () => {
            SND.play('teeth_clatter', 0.9, 0, 0.9);
            SND.hush('tension', 0.4);
          }
        ],
        [
          3.6,
          () => {
            SND.play('swing_whoosh_2', 1, 0, 0.4);
            SND.play('thunder_rumble', 0.8, 0, 0.5);
          }
        ],
        [
          5.1,
          () => {
            SND.mood(1, 0.1);
            SND.hush('masks', 0.1);
            SND.play('finale_burst', 0.9, 0, 0.6);
            SND.play('gong_hit', 0.9, 0, 0.6);
            SND.play('dungeon_boss_appear', 1, 0, 0.55);
          }
        ]
      ],
      run(r, p) {
        const o = ss(0.4, 1.6, p),
          u = ss(5, 5.6, p),
          f = ss(3.5, 4.9, p);
        r.amb = mix(mix(0.42, 0.05, o), AMB, u);
        r.wake = Math.max(1 - o, u);
        r.lamp = Math.max(1 - 0.8 * o, u);
        r.torch = mix(0.4 - 0.3 * o, 1, u);
        const L = [];
        for (let j = 0; j < 34; j++) {
          const s = j % 2 ? 1 : -1;
          L.push([0.5 + s * (0.16 + 0.33 * hash(j * 3.1)), 0.2 + 0.5 * hash(j * 7.7), 0.5 + 1.1 * hash(j * 1.9)]);
        }
        V.eyes(r, p, L, [1.1, 0.9, 1.4], 1.5, 4.8, 3.6, 0.05);
        r.turn = f * Math.PI * 2;
        r.sat = 1 - 0.6 * o * (1 - u);
        V.spot(r, 0.5, 0.495, 120, VIO, (0.4 + 0.6 * ss(3, 4.6, p)) * (1 - u));
        const k = V.rise(r, p, 4.1, 5.2, [1.1, 0.5, 1.9], 1);
        r.scale = mix(0.7, 1, k);
        r.v = mix(0.52, 0.63, ss(4.6, 5.3, p));
        r.sil = 1 - u;
        r.eye = mix(1.6, 0.12, ss(5.8, 7, p));
        V.flash(r, p, 5.1, [0.7, 0.4, 1], 0.5);
        V.waves(r, p, [5.1, 5.3, 5.5], 0.5, 0.45, 1.2);
        r.shake = at(p, 5.1, 1) * 0.8;
      }
    }
  ];

  // ---- the strings. Row by row they go up to the fingertips; a cut one hangs down
  const abyss = {
    box: [-1000, -900, 5300, 7067],
    h0: -800,
    R: 420,
    mx: 66,
    my: 88,
    flow: { d: [0.2, 1], v: 0.14, a: 7, fx: 0.012, fy: 0.006, gl: 0.2, c: [0.5, 0.35, 0.8] }
  };
  const TIP = [
    [0.1, 0.1],
    [0.2, 0.115],
    [0.3, 0.12],
    [0.39, 0.115],
    [0.455, 0.125],
    [0.54, 0.125],
    [0.62, 0.115],
    [0.7, 0.12],
    [0.8, 0.115],
    [0.9, 0.1]
  ];
  const HANG = [
    [0, 1],
    [1, 3],
    [5, 7],
    [8, 9],
    [7, 8],
    [3, 6],
    [0, 2],
    [1, 4],
    [4, 5],
    [6, 9],
    [2, 7]
  ];
  const sw = [...Array(11)].map((_, i) => ({ x: 0, y: 0, r: 0, v: 0, a: 0, ox: 0, oy: 0, i }));
  let still0 = 0,
    px = 0,
    py = 0,
    seeds = [],
    twitch = 0,
    cutI = 0,
    cutT = 9,
    snapT = 0;
  const pl = [...Array(22)].map(() => 0);
  // where the painted ropes of every place are: left x, how far down it goes, right x, how far down
  const ROPE = [
    [0.079, 0.46, 0.921, 0.437],
    [0.0725, 0.53, 0.933, 0.52],
    [0.1, 0.3, 0.9, 0.235],
    [0.104, 0.41, 0.9, 0.228],
    [0.103, 0.297, 0.894, 0.25],
    [0.087, 0.455, 0.9145, 0.355],
    [0.089, 0.19, 0.946, 0.255],
    [0.104, 0.235, 0.8965, 0.23],
    [0.067, 0.5, 0.94, 0.5],
    [0.1015, 0.297, 0.903, 0.274],
    [0.176, 0.149, 0.87, 0.098]
  ];
  const INNER = [
    [0.404],
    [0.317, 0.702],
    [0.266, 0.789],
    [0.319, 0.702],
    [0.5],
    [0.267, 0.7],
    [0.441, 0.594, 0.783],
    [0.223, 0.455, 0.547],
    [0.548],
    [0.298, 0.702],
    [0.201, 0.319, 0.367, 0.466, 0.496, 0.52, 0.577, 0.68, 0.702, 0.739, 0.768, 0.816]
  ];
  const onRope = (i, u, v) => {
      const q = GEO['c' + i],
        r = Math.sin(sw[i].r) * q[2];
      return [q[0] + u * q[2] + (0.58 - v) * r, q[1] + v * q[2] + (u - 0.5) * r, q[5] || 0];
    },
    ropeAt = (i, s, v) => onRope(i, ROPE[i][s * 2], v);
  const topOf = (i, s) => ropeAt(i, s, 0.003),
    isCut = (i, s) => s === 0 && i > 0 && i <= won && !(i === cutI && cutT < 1.2);
  // the string goes on down the painted rope to the stone it holds, with a knot where the two are tied
  function ropes() {
    for (let i = 0; i < 11; i++)
      for (let s = 0; s < 2; s++) {
        if (!vis(i) || isCut(i, s)) continue;
        const a = proj(...ropeAt(i, s, ROPE[i][s * 2 + 1])),
          b = proj(...topOf(i, s));
        if (a[0] < -20 || a[0] > VW + 20 || a[1] < -10 || b[1] > VH + 10) continue;
        const l = lv[i] * 0.9 + 0.16,
          w = clamp(3.2 * b[2], 1.1, 3.8),
          c = [0.95 * l, 0.86 * l, 1.08 * l];
        line(a[0] + 1.2, a[1], b[0] + 1.2, b[1], w * 2.2, [0.01, 0.005, 0.02], 0.7, 0);
        line(a[0], a[1], b[0], b[1], w, c, 1, 0);
        dot(b[0], b[1], w * 2.1, [0.01, 0.005, 0.02], 0.8, 0);
        dot(b[0], b[1], w * 1.35, c, 1, 0);
        dot(a[0], a[1], w * 1.2, c, 1, 0);
      }
  }
  const tipOf = (n) => {
    const t = TIP[n];
    return [abyss.box[0] + t[0] * abyss.box[2], abyss.box[1] + t[1] * abyss.box[3] + 10 * twitch * Math.sin(T * 9 + n), abyss.h0 + 60];
  };
  function strings(dt) {
    // the ropes between the two outer ones go up into the dark and get lost there
    for (let i = 0; i < 11; i++) {
      const h = i === 10 ? 0.24 : 0.36,
        l = lv[i] * 0.7 + 0.1;
      for (const u of INNER[i]) {
        const p = proj(...onRope(i, u, 0.004));
        if (p[0] < -10 || p[0] > VW + 10 || p[1] < -10 || p[1] > VH + 300) continue;
        const q = proj(...onRope(i, u, -h * (1 + 0.3 * Math.sin(u * 40)))),
          w = clamp(2.6 * p[2], 0.8, 3);
        for (let j = 0; j < 7; j++) {
          const a = j / 7,
            b = (j + 1) / 7;
          line(
            mix(p[0], q[0], a),
            mix(p[1], q[1], a),
            mix(p[0], q[0], b),
            mix(p[1], q[1], b),
            w,
            [0.4 * l, 0.33 * l, 0.45 * l],
            0.95 * (1 - a) * (1 - a),
            0
          );
        }
      }
    }
    for (let i = 0; i < 11; i++)
      for (let s = 0; s < 2; s++) {
        const k = i * 2 + s,
          a = topOf(i, s),
          b = tipOf(HANG[i][s]),
          p = proj(...a),
          q = proj(...b);
        if (Math.max(p[0], q[0]) < -20 || Math.min(p[0], q[0]) > VW + 20 || p[1] < -10) continue;
        const cut = isCut(i, s),
          l = lv[i] * 0.9 + 0.16,
          w = clamp(3.2 * p[2], 1.1, 3.8);
        pl[k] = Math.max(0, pl[k] - dt * 0.9);
        if (ptr.on && near > 0.3 && view === 'map') {
          const dx = q[0] - p[0],
            dy = q[1] - p[1],
            t = clamp(((ptr.x - p[0]) * dx + (ptr.y - p[1]) * dy) / (dx * dx + dy * dy || 1), 0, 1),
            d = Math.hypot(ptr.x - p[0] - dx * t, ptr.y - p[1] - dy * t);
          if (d < 9 && pl[k] < 0.35 && !cut) {
            pl[k] = 1;
            sw[i].v += (ptr.x > p[0] ? 1 : -1) * 0.5;
            SND.play('magic_spark', 0.35, clamp((ptr.x / VW - 0.5) * 1.4, -1, 1), 0.5 + ((k * 5) % 12) / 12);
          }
        }
        const n = 10,
          amp = pl[k] * pl[k] * 9,
          pts = [];
        for (let j = 0; j <= n; j++) {
          const t = j / n,
            e = Math.sin(t * Math.PI) * amp * Math.sin(T * 46 + k);
          pts.push([mix(p[0], q[0], t) + e, mix(p[1], q[1], t)]);
        }
        const draw = (from, to, al) => {
          for (let j = from; j < to; j++) {
            const A = pts[j],
              B = pts[j + 1];
            if (Math.max(A[1], B[1]) < -10 || Math.min(A[1], B[1]) > VH + 10) continue;
            const f = 1 - (j / n) * 0.5;
            line(A[0] + 1.2, A[1], B[0] + 1.2, B[1], w * 2.2, [0.01, 0.005, 0.02], 0.7 * al, 0);
            line(A[0], A[1], B[0], B[1], w, [0.95 * l * f, 0.86 * l * f, 1.08 * l * f], al, 0);
          }
        };
        if (!cut) draw(0, n, 1);
        else {
          draw(5, n, 0.9);
          const e = pts[5],
            g = Math.sin(T * 1.1 + i) * 9 * p[2];
          line(e[0], e[1], e[0] + g, e[1] + 60 * p[2], w * 2, [0.01, 0.005, 0.02], 0.7, 0);
          line(e[0], e[1], e[0] + g, e[1] + 60 * p[2], w * 0.9, [0.5 * l, 0.45 * l, 0.6 * l], 0.9, 0);
          line(p[0], p[1], p[0] - 16 * p[2], p[1] - 34 * p[2], w, [0.5 * l, 0.45 * l, 0.6 * l], 0.9, 0);
          line(p[0] - 16 * p[2], p[1] - 34 * p[2], p[0] - 40 * p[2], p[1] - 26 * p[2], w, [0.5 * l, 0.45 * l, 0.6 * l], 0.9, 0);
        }
      }
  }
  places.forEach((p, n) => {
    p.flow = INK;
    p.mist = 0.3;
    p.opt = () => ({ rig: [[0.5, 0.58, 6, 0, 0, sw[n].r, 0]] });
  });
  WORLD('shadow_realm', {
    lift: { 1: 1.23, 2: 1.5, 3: 1.35, 4: 1.3, 5: 1.2, 6: 1.28, 7: 1.23, 8: 1.28, 9: 1.35, 10: 1.3 }, // his painting is dark: more light on the map
    bosses,
    places,
    way,
    rooms,
    omen,
    abyss,
    bridge: [
      null,
      'The small hands',
      'The quiet hands',
      'The thin hands',
      'The mirrored hands',
      'The cold hands',
      'The ink-stained hands',
      'The wet hands',
      'The deaf hands',
      'The empty hands',
      'The last hands'
    ],
    rises: 'reach out',
    rest: 'The lamps stay lit. Only ash and your sword are left.',
    loops: ['void', 'box', 'masks', 'hunt'],
    hits: [],
    bed: 'void',
    bedVol: 0.6,
    beat: 0.45,
    go: 'Step through',
    deeper: 'Go on',
    last: 'Look up',
    hello: 'Drag to look around. Do not hold your finger still.',
    quiet: 'The strings are still',
    listen: 'Somebody up there holds his breath.',
    firstLine: 'The soul climbs the string. A finger lets go.',
    lastLine: 'That was the last string.',
    sinkTo: [0.5, 0.2],
    clear: [0.012, 0.008, 0.02],
    deepAmb: [1.05, 0.98, 1.22],
    deepNear: 0.78,
    deepFog: [0.035, 0.025, 0.06],
    deepMist: 0.5,
    fogC: [0.07, 0.055, 0.11],
    under: [0.2, 0.07, 0.36],
    haze: 0.5,
    mistC: [0.075, 0.055, 0.12],
    mistH: -420,
    sway: 3.6,
    lv: [0.6, 0.64, 0.58, 0.34, 0.24],
    pad: [90, 420, 90, 330],
    soulC: [1, 0.55, 1.6],
    silC: [0.006, 0.003, 0.012],
    touch: { c: [1.05, 0.82, 1.3], r: 330, h: 66, halo: [0.7, 0.4, 1.1], ember: [0.9, 0.5, 1.4], em: [0.1, 0.04, 0.18, 1] },
    lantern: [1.35, 0.95, 0.6],
    birth: {
      fx: 'hands',
      ms: 2300,
      snd: ['cloth_rustle', 'bone_crunch', 'shell_shuffle', 'cloth_rustle'],
      end: 'chain_rattle',
      dust: [0.5, 0.3, 0.8]
    },
    pace: 4,
    look: { vig: 0.66, gain: [1, 0.97, 1.05] },
    moth: ['own', 'moth'],
    air: [
      { n: 34, s: [0.8, 2], c: [0.7, 0.4, 1.2], a: 0.4, vx: 4, vy: -7, sway: 24, tw: 0.9, halo: 4 },
      { n: 7, sp: 'page', s: [7, 15], c: [0.42, 0.38, 0.5], a: 0.8, vx: 7, vy: -9, sway: 34, spin: 0.8, flip: 0.9 }
    ],
    airIn: [{ n: 26, s: [0.8, 2], c: [0.7, 0.45, 1.2], a: 0.4, vx: 4, vy: -8, sway: 20, tw: 0.9, halo: 4 }],
    run: [
      [1, 1],
      [2, 2],
      [5, 2],
      [9, 1]
    ].map((e) => ({ n: e[0], k: e[1], s: [60, 130], z: 26, idle: 'cat0', run: ['cat1', 'cat2'], fps: 8 })),
    fly: [
      { n: 3, k: 5, r: [70, 190], h: [70, 170], z: 17, frames: ['moth'], flap: 15, slow: 0.8 },
      { n: 10, k: 4, r: [160, 340], h: [100, 220], z: 18, frames: ['moth'], flap: 15, slow: 0.7 },
      { n: 6, k: 5, r: [70, 220], h: [60, 190], z: 15, frames: ['page'], flap: 3, slow: 0.5, c: [0.6, 0.55, 0.72] }
    ],
    // the places swing in the shared map of the world, so they are hung back before the door closes
    leave() {
      sw.forEach((s) => {
        const q = GEO['c' + s.i];
        q[0] -= s.ox;
        q[1] -= s.oy;
        for (const w of [s.i, s.i + 1]) {
          const g0 = GEO['w' + w];
          if (g0) {
            g0[0] -= s.ox / 2;
            g0[1] -= s.oy / 2;
          }
        }
        s.ox = s.oy = 0;
      });
    },
    setup() {
      sw.forEach((s) => {
        s.ox = s.oy = s.v = 0;
        s.a = 0;
      });
      cutI = 0;
      cutT = 9;
      spin = 0;
    },
    tick(dt) {
      twitch = Math.max(0, twitch - dt * 0.8);
      cutT += dt;
      if (view !== 'map' && view !== 'load') return;
      for (const s of sw) {
        const i = s.i,
          big = i === 10 ? 0.5 : 1,
          tilt0 = i > 0 && i <= won && !(i === cutI && cutT < 1.2) ? 0.016 * big : 0;
        s.v += (-(s.a - tilt0) * 7 - s.v * 0.7) * dt;
        s.a += s.v * dt * 0.12;
        const base = Math.sin(T * 0.55 + i * 1.7) * 0.006 * big;
        s.r = clamp(s.a + base, -0.09, 0.09);
        const nx = -s.r * 420 * big,
          ny = 3 * Math.cos(T * 1.1 + i * 3.4) * big,
          dx = nx - s.ox,
          dy = ny - s.oy;
        s.ox = nx;
        s.oy = ny;
        const q = GEO['c' + i],
          o = S['c' + i];
        q[0] += dx;
        q[1] += dy;
        if (o) {
          o.box[0] = q[0];
          o.box[1] = q[1];
        }
        for (const l of lamps)
          if (l.n === i) {
            l.x += dx;
            l.y += dy;
          }
        if (hero.place === i && !hero.walk) {
          hero.x += dx;
          hero.y += dy;
        }
        for (const w of [i, i + 1]) {
          const g0 = GEO['w' + w],
            t = S['w' + w];
          if (g0) {
            g0[0] += dx / 2;
            g0[1] += dy / 2;
            if (t) {
              t.box[0] = g0[0];
              t.box[1] = g0[1];
              t.seeds = opening && opening.i === w ? t.seeds : null;
            }
          }
        }
      }
      const mv = Math.hypot(ptr.x - px, ptr.y - py);
      px = ptr.x;
      py = ptr.y;
      still0 = ptr.on ? clamp(still0 + (mv < 1.4 ? dt : -dt * 5), 0, 4) : Math.max(0, still0 - dt * 5);
      if (still0 <= 0) seeds = [...Array(7)].map((_, i) => [i * 0.9 + rnd(0.5), rnd(0.85, 1.25), rnd(24, 42), rnd(-0.4, 0.4), 0.3 + i * 0.26]);
    },
    deepRig: (t) => {
      const k = twitch,
        s = (i) => sin(t * (0.5 + i * 0.07) + i * 2);
      return [
        [0.2, 0.1, 0.16, 0.002 * s(0), 0.002 * s(1), 0.012 * s(2), 26 * s(0)],
        [0.35, 0.18, 0.07, 0.003 * s(1), 0.004 * s(2) - 0.012 * k, 0.05 * s(3), 0],
        [0.45, 0.15, 0.06, 0.003 * s(2), 0.004 * s(3), 0.05 * s(1), 0],
        [0.8, 0.1, 0.16, 0.002 * s(3), 0.002 * s(0), 0.012 * s(1), 26 * s(2)],
        [0.6, 0.19, 0.07, 0.003 * s(0), 0.004 * s(1), 0.05 * s(2), 0],
        [0.54, 0.18, 0.05, 0.003 * s(3), 0.004 * s(0) - 0.012 * k, 0.05 * s(1), 0],
        [0.3, 0.75, 0.2, 0.002 * s(1), 0, 0, 0]
      ];
    },
    deep(dt) {
      strings(dt);
      flush();
    },
    people: ropes,
    // faces gather around a light that does not move
    over() {
      if (still0 < 0.25 || ptr.k < 0.5) return;
      const c = ss(0.3, 3.4, still0);
      for (const s of seeds) {
        const k = ss(s[4], s[4] + 0.5, still0);
        if (k <= 0) continue;
        const R = mix(230, 92, c) * s[1],
          x = ptr.x + Math.cos(s[0]) * R,
          y = ptr.y - 24 + Math.sin(s[0]) * R * 0.86;
        quad(glowTex, 0, x, y, s[2] * 3.2, s[2] * 3.4, 0, 0, 0, 1 / 3, 1, 0, 0, 0.01, 0.8 * k);
        spr(own, 'mask', x, y, s[2] * (1 + 0.25 * c), {
          mid: 1,
          r: s[3] + Math.sin(T * 1.3 + s[0]) * 0.06,
          c: [0.5 + 0.3 * c, 0.46 + 0.28 * c, 0.58 + 0.32 * c],
          a: k
        });
      }
    },
    stir() {
      twitch = 1;
      const i = cur();
      sw[i].v += rnd() < 0.5 ? 0.7 : -0.7;
      SND.play('chain_rattle', 0.35, rnd(-0.5, 0.5), 0.5);
      SND.play('door_creak', 0.3, 0, 0.5);
      tween(1200, (k) => {
        shake = 0.2 * (1 - k);
      });
      dust(34, [0.4, 0.36, 0.46]);
    },
    async intro(w) {
      const c = cur();
      spin = Math.PI;
      Object.assign(cam, whole());
      limit();
      tween(1700, (k) => {
        blackout = 1 - k;
      });
      await w(pause(1300));
      SND.play('door_creak', 0.8, 0, 0.4);
      await w(
        tween(
          2600,
          (k) => {
            spin = Math.PI * (1 - k);
          },
          (k) => (k < 0.5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2)
        )
      );
      spin = 0;
      twitch = 1;
      SND.play('chain_rattle', 0.8, 0, 0.6);
      sw.forEach((s) => {
        s.v += rnd(-0.6, 0.6);
      });
      tween(700, (k) => {
        shake = 0.4 * (1 - k);
      });
      await w(pause(500));
      const d = home(0);
      await w(fly({ ...d, z: ZH() * 0.92 }, 2000));
      await w(pause(250));
      await w(runWay(0, c));
      await w(fly(home(c), 900));
    },
    // the soul climbs, the finger lets go, the place drops a hand's width
    async tribute(w, i, last) {
      const f = footOf(i),
        h0 = baseOf(i),
        a = { x: f[0], y: f[1] - 60, h: h0 + 60 },
        t = topOf(i, 0),
        e = tipOf(HANG[i][0]);
      cutI = i;
      cutT = 0;
      soul = { ...a, a: 0, s: 1 };
      SND.play('magic_shimmer', 0.7, 0, 0.5);
      await w(
        tween(800, (k) => {
          soul.a = k;
          soul.y = a.y - 50 * k;
          cutT = 0;
        })
      );
      const s0 = { ...soul };
      await w(
        tween(700, (k) => {
          soul.x = mix(s0.x, t[0], k);
          soul.y = mix(s0.y, t[1], k);
          soul.h = mix(s0.h, t[2], k);
          cutT = 0;
        })
      );
      const far = firstWin || last;
      const c0 = { ...cam };
      flight = null;
      pl[i * 2] = 1;
      SND.play('magic_spark', 0.7, 0, 0.4);
      await w(
        tween(
          far ? 1900 : 1200,
          (k) => {
            soul.x = mix(t[0], e[0], k);
            soul.y = mix(t[1], e[1], k);
            soul.h = mix(t[2], e[2], k);
            pl[i * 2] = 0.8;
            cutT = 0;
            if (far) {
              cam.x = mix(c0.x, mix(soul.x, WW / 2, 0.4), ss(0, 0.8, k));
              cam.y = mix(c0.y, Math.max(soul.y + 200, 700), ss(0, 0.8, k));
              cam.z = mix(c0.z, ZH() * 0.5, ss(0, 0.7, k));
              limit();
            }
          },
          (k) => k * k
        )
      );
      soul = null;
      if (far) {
        say(last ? W.lastLine : W.firstLine, 3400);
        await w(pause(700));
      }
      firstWin = false;
      twitch = 1;
      cutT = 1.3;
      sw[i].v += 1.2;
      SND.play('chain_break', 1, 0, 1.3);
      SND.play('swing_whoosh', 0.8, 0, 1.4);
      SND.play('rock_crumble', 0.6);
      tween(900, (k) => {
        shake = 0.45 * (1 - k);
      });
      dust(40, [0.4, 0.36, 0.46]);
      powerT = last ? 1.5 : powerOf(won);
      if (far) await w(fly(home(i), 1300));
      await w(pause(last ? 900 : 350));
    },
    // the world was the right way up all the time
    async finale(w) {
      await w(fly(whole(), 2400));
      SND.breath(0);
      SND.hush('void', 0.1);
      await w(pause(900));
      for (let i = 0; i < 11; i++) for (let s = 0; s < 2; s++) pl[i * 2 + s] = 1;
      SND.play('chain_break', 1, -0.5, 1);
      SND.play('chain_break', 1, 0.5, 0.9, 0.2);
      SND.play('thunder_rumble_2', 1, 0, 0.6);
      await w(
        tween(
          3200,
          (k) => {
            spin = Math.PI * k;
            shake = 0.4 * Math.sin(k * Math.PI);
          },
          (k) => (k < 0.5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2)
        )
      );
      SND.breath(1, 1);
      SND.place('void', 0.7);
      say('The city was hanging the right way. You were not.', 5200);
      await w(pause(4600));
      await w(
        tween(1500, (k) => {
          spin = Math.PI * (1 + k);
        })
      );
      spin = 0;
      await w(pause(800));
    }
  });
})();
