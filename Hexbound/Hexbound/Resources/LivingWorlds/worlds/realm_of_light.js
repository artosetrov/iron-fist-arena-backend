// Realm of Light: a white tower climbs up the front of a faceless angel. Here light is the enemy, and your finger casts a shade. Things live in the shade.
(() => {
  const AIRY = { d: [0.3, 1], v: 0.3, a: 3, fx: 0.03, fy: 0.02, gl: 0.4, c: [1, 0.92, 0.66] },
    GOLD = [1.5, 1.2, 0.62],
    WHITE = [1.4, 1.32, 1.1],
    F2 = [
      [1.3, 1.05, 0.5],
      [1.4, 1.3, 1],
      [1.2, 0.8, 0.3]
    ],
    BOW = [
      [1.4, 0.3, 0.25],
      [1.4, 0.8, 0.2],
      [1.2, 1.2, 0.3],
      [0.3, 1.2, 0.45],
      [0.3, 0.7, 1.4],
      [0.8, 0.35, 1.3]
    ];
  const bosses = [
    {
      place: 'The Candle Garden',
      lore: 'Somebody lights every candle here each morning. Nobody has ever seen the match.',
      eye: [1.4, 1.2, 0.7],
      glow: 0.4,
      float: 1,
      rig: RIG([
        [0.15, 0.2, 0.16, 0.018, 0.02, 0.14, 4],
        [0.85, 0.16, 0.18, 0.018, 0.02, 0.14, 4, 0.3],
        [0.47, 0.36, 0.14, 0.01, 0.01, 0.05, 1.6],
        [0.48, 0.1, 0.1, 0.008, 0.01, 0.1, 1.8, 1],
        [0.22, 0.62, 0.14, 0.016, 0.016, 0.1, 1.7, 2],
        [0.7, 0.78, 0.12, 0.014, 0.012, 0.1, 1.9, 0.6]
      ])
    },
    {
      place: 'The Golden Range',
      lore: 'He stopped using targets. They kept falling over.',
      eye: [1.4, 1.1, 0.5],
      glow: 0.4,
      flame: 1,
      fire: [1.2, 1.02, 0.76],
      rig: RIG([
        [0.47, 0.22, 0.12, 0.006, 0.007, 0.04, 1],
        [0.7, 0.3, 0.16, 0.008, 0.01, 0.03, 1.1, 1],
        [0.2, 0.6, 0.18, 0.024, 0.01, 0.07, 1.2, 2],
        [0.8, 0.65, 0.16, 0.022, 0.01, 0.07, 1.2, 0.5],
        [0.5, 0.45, 0.16, 0, 0.007, 0, 1]
      ])
    },
    {
      place: 'The Prism Menagerie',
      lore: 'The cages were built to keep the visitors in.',
      eye: [1.2, 1.2, 1.2],
      glow: 0.4,
      rig: RIG([
        [0.33, 0.38, 0.2, 0.008, 0.01, 0.05, 1.1],
        [0.9, 0.3, 0.18, 0.024, 0.016, 0.12, 1.4, 1],
        [0.55, 0.45, 0.2, 0, 0.01, 0, 1.1, 0.5],
        [0.15, 0.85, 0.1, 0, 0.008, 0.03, 1.2, 2]
      ])
    },
    {
      place: 'The Burning Courtyard',
      lore: 'He looked at the sun until it looked away.',
      eye: [1.5, 0.9, 0.35],
      glow: 0.4,
      flame: 1,
      float: 0.8,
      fire: [1.2, 0.95, 0.66],
      rig: RIG([
        [0.4, 0.2, 0.12, 0.006, 0.008, 0.05, 1.2],
        [0.12, 0.5, 0.14, 0.014, 0.014, 0.08, 1.5, 1],
        [0.75, 0.2, 0.14, 0.014, 0.014, 0.08, 1.5, 2],
        [0.85, 0.5, 0.18, 0.024, 0.014, 0.07, 1.7, 0.6],
        [0.5, 0.7, 0.18, 0.008, 0.01, 0.03, 1.2]
      ])
    },
    {
      place: 'The Offering Hall',
      lore: 'They melted their gold into one saint. It came back to collect the rest.',
      eye: [1.2, 0.3, 0.5],
      glow: 0.3,
      rig: RIG([
        [0.6, 0.26, 0.14, 0.005, 0.007, 0.04, 0.8],
        [0.12, 0.55, 0.17, 0.01, 0.012, 0.05, 0.9, 1],
        [0.88, 0.6, 0.15, 0.01, 0.012, 0.05, 0.9, 2.5],
        [0.5, 0.5, 0.2, 0, 0.008, 0, 0.9, 0.4]
      ])
    },
    {
      place: 'The Judgement Steps',
      lore: 'He asks no questions. Nobody has asked him one twice.',
      eye: [1.5, 1, 0.5],
      glow: 0.4,
      flame: 1,
      float: 0.5,
      fire: [1.2, 0.95, 0.66],
      rig: RIG([
        [0.14, 0.18, 0.17, 0.012, 0.022, 0.09, 1.1],
        [0.86, 0.18, 0.17, 0.012, 0.022, 0.09, 1.1, 3.1],
        [0.1, 0.42, 0.15, 0.012, 0.018, 0.07, 1.1, 0.5],
        [0.9, 0.42, 0.15, 0.012, 0.018, 0.07, 1.1, 2.6],
        [0.2, 0.76, 0.15, 0.014, 0.012, 0.06, 1.1, 1],
        [0.8, 0.76, 0.15, 0.014, 0.012, 0.06, 1.1, 2.1],
        [0.5, 0.25, 0.1, 0.003, 0.006, 0.02, 0.9],
        [0.5, 0.85, 0.1, 0.006, 0.008, 0.03, 2]
      ])
    },
    {
      place: 'The Rainbow Nave',
      lore: 'The great window was a masterpiece. Then it opened its mouth.',
      eye: [1.2, 1.2, 1.2],
      glow: 0.4,
      rig: RIG([
        [0.42, 0.28, 0.15, 0.014, 0.014, 0.06, 1.2],
        [0.85, 0.2, 0.17, 0.014, 0.024, 0.12, 1.7],
        [0.18, 0.62, 0.2, 0.02, 0.02, 0.05, 2.6, 1],
        [0.45, 0.78, 0.17, 0.01, 0.008, 0.05, 1, 2],
        [0.85, 0.8, 0.14, 0.02, 0.014, 0.12, 1.3, 0.6],
        [0.65, 0.5, 0.15, 0.008, 0.01, 0.04, 1.2]
      ])
    },
    {
      place: 'The Loom of Rays',
      lore: 'She is mending the daylight. She always needs a little more thread.',
      eye: [1.4, 1.3, 0.9],
      glow: 0.4,
      float: 0.3,
      rig: RIG([
        [0.47, 0.25, 0.12, 0.005, 0.006, 0.04, 0.8],
        [0.22, 0.2, 0.13, 0.014, 0.018, 0.08, 1.1],
        [0.75, 0.2, 0.13, 0.014, 0.018, 0.08, 1.1, 1.5],
        [0.12, 0.4, 0.12, 0.016, 0.014, 0.08, 1.2, 0.7],
        [0.88, 0.38, 0.12, 0.016, 0.014, 0.08, 1.2, 2.2],
        [0.2, 0.62, 0.12, 0.014, 0.014, 0.08, 1.1, 2.8],
        [0.8, 0.62, 0.12, 0.014, 0.014, 0.08, 1.1, 0.4],
        [0.5, 0.85, 0.2, 0.01, 0.004, 0.03, 0.8]
      ])
    },
    {
      place: 'The Sun Dial',
      lore: 'It has been noon here for two hundred years.',
      eye: [1.5, 1, 0.4],
      glow: 0.4,
      flame: 1,
      fire: [1.18, 0.98, 0.74],
      rig: RIG([
        [0.57, 0.2, 0.15, 0.006, 0.008, 0.05, 0.8],
        [0.12, 0.5, 0.17, 0.012, 0.014, 0.05, 0.9, 1],
        [0.88, 0.5, 0.16, 0.012, 0.014, 0.05, 0.9, 2.5],
        [0.45, 0.45, 0.2, 0, 0.008, 0, 0.9, 0.4]
      ])
    },
    {
      place: 'The Monstrance',
      lore: 'They put the heart of a god behind glass. It learned to look out.',
      eye: [1.5, 1.2, 0.5],
      glow: 0.45,
      float: 0.5,
      rig: RIG([
        [0.5, 0.25, 0.12, 0.006, 0.008, 0.04, 0.9],
        [0.14, 0.18, 0.18, 0.014, 0.024, 0.1, 1.1],
        [0.86, 0.18, 0.18, 0.014, 0.024, 0.1, 1.1, 3.1],
        [0.2, 0.8, 0.13, 0.012, 0.012, 0.06, 1, 1],
        [0.87, 0.78, 0.13, 0.012, 0.012, 0.06, 1, 2.4],
        [0.5, 0.5, 0.14, 0, 0.008, 0, 1.6],
        [0.5, 0.88, 0.2, 0.01, 0.004, 0.03, 0.9]
      ])
    }
  ];
  const D = [1, 0.97, 0.92];
  const places = [
    { day: D, view: [0.5, 0.5], title: [0.4, 0.38] },
    { foot: [0.5, 0.56], size: 214, day: D },
    { foot: [0.55, 0.57], size: 226, day: D },
    { foot: [0.47, 0.58], size: 234, day: D },
    { foot: [0.48, 0.61], size: 230, day: D, more: [[0.52, 0.27, 0.6, 260, [1.2, 0.9, 0.4], 0.6, 0.4]] },
    { foot: [0.54, 0.57], size: 238, day: [1, 0.95, 0.86], more: [[0.2, 0.4, 0.4, 220, [1.4, 0.7, 0.25], 0.7, 0.4]] },
    { foot: [0.5, 0.63], size: 244, day: D },
    { foot: [0.5, 0.61], size: 242, day: D },
    { foot: [0.46, 0.61], size: 242, day: D, more: [[0.58, 0.38, 0.5, 260, [1.2, 1, 0.5], 0.6, 0.5]] },
    { foot: [0.47, 0.58], size: 246, day: D },
    { foot: [0.47, 0.61], size: 312, day: D, more: [[0.64, 0.24, 0.7, 460, [1.4, 1.1, 0.5], 0.8, 0.5]] }
  ];
  places.forEach((p) => {
    p.flow = AIRY;
    p.mist = 0.22;
  });
  const way = [
    {
      in: [
        [0.25, 0.36],
        [0.36, 0.48],
        [0.42, 0.56]
      ],
      s: [0.52, 0.62],
      out: [
        [0.7, 0.6],
        [0.82, 0.56],
        [0.93, 0.52]
      ]
    },
    {
      in: [
        [0.08, 0.62],
        [0.22, 0.6]
      ],
      s: [0.31, 0.6],
      out: [
        [0.64, 0.52],
        [0.71, 0.42],
        [0.82, 0.27],
        [0.9, 0.27]
      ]
    },
    {
      in: [
        [0.1, 0.87],
        [0.2, 0.77],
        [0.3, 0.69]
      ],
      s: [0.34, 0.62],
      out: [
        [0.24, 0.5],
        [0.14, 0.45],
        [0.07, 0.43]
      ]
    },
    {
      in: [
        [0.93, 0.72],
        [0.84, 0.62],
        [0.77, 0.63]
      ],
      s: [0.69, 0.61],
      out: [
        [0.36, 0.47],
        [0.26, 0.35],
        [0.18, 0.24],
        [0.05, 0.24]
      ]
    },
    {
      in: [
        [0.9, 0.8],
        [0.83, 0.75],
        [0.75, 0.7]
      ],
      s: [0.69, 0.63],
      out: [
        [0.68, 0.5],
        [0.78, 0.4],
        [0.92, 0.38]
      ]
    },
    {
      in: [
        [0.1, 0.82],
        [0.2, 0.72],
        [0.3, 0.64]
      ],
      s: [0.34, 0.6],
      out: [
        [0.72, 0.6],
        [0.84, 0.62],
        [0.95, 0.72]
      ]
    },
    {
      in: [
        [0.07, 0.62],
        [0.18, 0.61]
      ],
      s: [0.28, 0.62],
      out: [
        [0.46, 0.52],
        [0.42, 0.37],
        [0.42, 0.25],
        [0.42, 0.14]
      ]
    },
    {
      in: [
        [0.5, 0.85],
        [0.46, 0.75]
      ],
      s: [0.285, 0.68],
      out: [
        [0.26, 0.56],
        [0.14, 0.5],
        [0.06, 0.42]
      ]
    },
    {
      in: [
        [0.93, 0.65],
        [0.83, 0.6]
      ],
      s: [0.69, 0.62],
      out: [
        [0.42, 0.5],
        [0.34, 0.4],
        [0.24, 0.29],
        [0.06, 0.3]
      ]
    },
    {
      in: [
        [0.93, 0.7],
        [0.84, 0.62]
      ],
      s: [0.7, 0.64],
      out: [
        [0.74, 0.5],
        [0.74, 0.36],
        [0.82, 0.22],
        [0.9, 0.2]
      ]
    },
    {
      in: [
        [0.1, 0.87],
        [0.2, 0.78],
        [0.3, 0.7]
      ],
      s: [0.33, 0.64],
      out: []
    }
  ];
  const T1 = [1, 0.95, 0.84];
  const rooms = [
    null,
    { foot: [0.5, 0.64], size: 372, day: D, rim: [1.3, 1.1, 0.8], torch: T1, more: [[0.5, 0.3, 0.05, 640, [1.1, 1.05, 0.95], 0.34, 0.1]] },
    { foot: [0.5, 0.65], size: 400, day: D, rim: [1.4, 1.2, 0.8], torch: T1, more: [[0.51, 0.44, 0.05, 560, [1.3, 1.15, 0.85], 0.75, 0.2]] },
    { foot: [0.5, 0.655], size: 420, day: D, rim: [1.2, 1.15, 1.1], torch: T1, more: [[0.5, 0.42, 0.05, 560, [1.2, 1.12, 1], 0.8, 0.2]] },
    { foot: [0.5, 0.61], size: 408, day: D, rim: [1.5, 1.1, 0.6], torch: T1, more: [[0.49, 0.43, 0.1, 540, [1.4, 1.1, 0.6], 1, 0.3]] },
    {
      foot: [0.5, 0.64],
      size: 428,
      day: [1, 0.95, 0.86],
      rim: [1.4, 1.1, 0.6],
      torch: T1,
      more: [
        [0.5, 0.25, 0.05, 520, [1.1, 1.1, 1], 0.9, 0.1],
        [0.17, 0.5, 0.3, 260, [1.5, 0.75, 0.25], 0.8, 0.5]
      ]
    },
    { foot: [0.5, 0.66], size: 446, day: D, rim: [1.3, 1.2, 0.95], torch: T1, more: [[0.5, 0.3, 0.05, 600, [1.2, 1.15, 1], 0.75, 0.2]] },
    { foot: [0.5, 0.645], size: 440, day: D, rim: [1.2, 1.1, 1.2], torch: T1, more: [[0.5, 0.42, 0.05, 560, [1.1, 1.05, 1.15], 0.75, 0.2]] },
    { foot: [0.5, 0.665], size: 430, day: D, rim: [1.4, 1.2, 0.7], torch: T1, more: [[0.5, 0.42, 0.1, 560, [1.35, 1.1, 0.6], 1, 0.4]] },
    { foot: [0.52, 0.66], size: 446, day: D, rim: [1.4, 1.2, 0.8], torch: T1, more: [[0.5, 0.22, 0.05, 720, [1.15, 1.08, 0.92], 0.42, 0.1]] },
    {
      foot: [0.5, 0.635],
      size: 440,
      day: D,
      rim: [1.5, 1.25, 0.7],
      torch: T1,
      more: [
        [0.5, 0.31, 0.1, 620, [1.4, 1.2, 0.75], 1.1, 0.3],
        [0.5, 0.6, 0.4, 300, [1.3, 1.05, 0.5], 0.6, 0.5]
      ]
    }
  ];
  rooms.forEach((r) => {
    if (r) {
      r.flow = AIRY;
      r.mist = 0.16;
      r.burnC = [2.4, 2, 1];
      r.fogC = [0.3, 0.3, 0.3];
      r.lit = 1;
    }
  });
  const omen = [
    null,
    // the candles light themselves in a row that ends at you. Then somebody blows them out, faster than you can turn
    {
      len: 5.1,
      amb: 'shine',
      cues: [
        [0.3, 'torch_ignite', 0.4, -0.5, 1.5],
        [0.7, 'torch_ignite', 0.4, 0.5, 1.6],
        [1.1, 'torch_ignite', 0.4, 0, 1.7],
        [1.9, 'swing_whoosh', 0.7, -0.6, 1.6],
        [2.2, 'swing_whoosh_2', 0.7, 0.6, 1.7],
        [2.5, 'swing_whoosh', 0.8, 0, 1.8],
        [2.9, 'magic_spark', 0.8, 0, 1.6],
        [
          3.5,
          () => {
            SND.play('finale_burst', 0.9, 0, 1.4);
            SND.play('creature_growl', 0.7, 0, 2.2);
            SND.play('dungeon_boss_appear', 0.9, 0, 1.4);
          }
        ]
      ],
      run(r, p) {
        const a = ss(0.2, 1.5, p),
          o = ss(1.8, 2.7, p),
          u = ss(3.4, 3.8, p),
          k = Math.max(a * (1 - o), u);
        r.amb = mix(0.22 + 0.4 * a * (1 - o), AMB, u);
        r.wake = k;
        r.torch = mix(0.3, 1, u);
        V.orb(
          r,
          p,
          [
            [1.75, 0.1, 0.45],
            [1.95, 0.85, 0.5],
            [2.15, 0.2, 0.62],
            [2.35, 0.8, 0.38],
            [2.55, 0.15, 0.52],
            [2.8, 0.7, 0.64],
            [3.1, 0.3, 0.44],
            [3.5, 0.5, 0.5]
          ],
          GOLD,
          0.8,
          40
        );
        V.kindle(r, p, 3.4, 3.9, [2.6, 2.2, 1]);
        r.scale = mix(0.4, 1, ss(3.4, 3.7, p));
        r.sil = 0;
        V.flash(r, p, 3.5, [1, 0.98, 0.85], 0.8, 0.5);
        V.look(r, p, 3.5, 4.5);
        r.shake = at(p, 3.5, 0.4) * 0.4;
        if (p > 3.5 && p < 3.62) burst(0.5, 0.48, 14, F2, { v: [240, 800] });
      }
    },
    // one arrow for the floor, one for the air beside you. He is counting for you
    {
      len: 5.2,
      amb: 'hall',
      cues: [
        [0.5, 'cloth_rustle', 0.5, 0, 1.2],
        [
          1.2,
          () => {
            SND.play('swing_whoosh', 0.9, -0.3, 1.7);
            SND.play('finale_crack', 0.7, 0, 1.6);
          }
        ],
        [
          2.1,
          () => {
            SND.play('swing_whoosh_2', 1, 0.5, 1.6);
            SND.play('finale_crack', 0.6, 0.8, 1.8);
          }
        ],
        [
          3,
          () => {
            SND.play('swing_whoosh', 1, 0, 1.4);
            SND.play('hit_magical', 0.8, 0, 1.3);
          }
        ],
        [
          3.9,
          () => {
            thump(0.8);
            SND.play('cloth_rustle', 1);
            SND.play('dungeon_boss_appear', 0.9, 0, 1.1);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.8, 4.3, p);
        r.amb = mix(0.36, AMB, u);
        r.torch = mix(0.4, 1, u);
        r.wake = 1;
        if (p < 3.3) V.copy(r, 0.51, 0.545, 0.2, { sil: 1, a: ss(0.2, 0.6, p), eye: 1.2, rim: 1.2 });
        const A = (t, x, y, w) => {
          const k = (p - t) / 0.13;
          if (k > 0 && k < 1.6)
            r.front.push(() => {
              const s = rp(0.51, 0.5),
                e = clamp(k, 0, 1),
                b = Math.max(0, k - 0.5);
              line(mix(s[0], x, b), mix(s[1], y, b), mix(s[0], x, e), mix(s[1], y, e), w, [1.6, 1.35, 0.7], 1.6 - k);
              glow(mix(s[0], x, e), mix(s[1], y, e), w * 5, GOLD, 1.6 - k);
            });
          if (k > 1 && p < t + 1.6)
            r.front.push(() => {
              line(x, y, x - 16, y - 74, 4, [1.5, 1.25, 0.6], 1 - (p - t) / 1.6);
              glow(x, y, 30, GOLD, 0.7 * (1 - (p - t) / 1.6));
            });
        };
        A(1.2, VW * 0.36, VH * 0.8, 7);
        A(2.1, VW * 0.93, VH * 0.5, 11);
        V.flash(r, p, 3.02, [1, 0.97, 0.86], 0.95, 0.8);
        if (p > 1.33 && p < 1.45)
          for (let j = 0; j < 5; j++) ember(VW * 0.36, VH * 0.8, 0, F2[j % 3], { scr: 1, vx: rnd(-160, 160), vy: rnd(-260, -40), g: 520, l: 0.6 });
        V.leap(r, p, 3.9, 0.7, 0.53, 0.22, 200);
        r.sil = 0.6 * (1 - u);
        V.look(r, p, 3.6, 4.7);
      }
    },
    // rainbows walk over the floor and look for each other
    {
      len: 5.3,
      amb: 'shine',
      cues: [
        [0.5, 'magic_shimmer', 0.6, -0.5, 0.9],
        [1.2, 'magic_shimmer', 0.6, 0.5, 1],
        [1.9, 'door_creak', 0.7, 0, 0.8],
        [
          2.6,
          () => {
            SND.play('frost_crackle', 0.9);
            SND.play('magic_spark', 0.8, 0, 0.7);
          }
        ],
        [
          3.8,
          () => {
            thump(1);
            SND.play('creature_growl_3', 1, 0, 0.8);
            SND.play('finale_crack', 0.8, 0, 1.3);
            SND.play('dungeon_boss_appear', 0.9, 0, 0.9);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.6, 4.2, p),
          g = 1 - ss(3.2, 3.8, p);
        r.amb = mix(0.34, AMB, u);
        r.wake = 1;
        r.torch = mix(0.4, 1, u);
        BOW.forEach((c, j) => {
          const k = ss(0.3 + j * 0.1, 0.7 + j * 0.1, p) * g,
            m = ss(1.6, 3.2, p),
            a = p * 1.1 + j * 1.05,
            x = mix(0.5 + Math.cos(a) * 0.4, 0.5, m),
            y = mix(0.66 + Math.sin(a * 1.3) * 0.12, 0.56, m);
          V.spot(r, x, y, 90, c, 0.75 * k);
        });
        V.build(r, p, 2.3, 0.07, 1.2);
        r.eye = 1.3 * ss(3.4, 3.6, p) * (1 - 0.9 * ss(4.4, 5.1, p)) + 0.1;
        r.sil = 0;
        V.flash(r, p, 3.8, [1, 1, 0.95], 0.5);
        V.waves(r, p, [3.8], 0.5, 0.5);
        r.shake = at(p, 3.8, 0.5) * 0.7;
        if (p > 3.8 && p < 3.95) BOW.forEach((c) => burst(0.5, 0.52, 3, c, { v: [180, 700], w: 60 }));
      }
    },
    // he sits in front of the sun. When he opens his eyes, it goes out
    {
      len: 5.6,
      amb: 'burn',
      cues: [
        [0.3, 'gong_hit', 0.6, 0, 0.9],
        [1.7, 'gong_hit', 0.6, 0, 0.9],
        [
          2.7,
          () => {
            SND.play('torch_ignite', 1, 0, 0.6);
            SND.hush('burn', 0.1);
          }
        ],
        [
          3.3,
          () => {
            SND.play('dragon_breath', 0.9, 0, 1.4);
            SND.play('torch_ignite', 1);
          }
        ],
        [
          3.9,
          () => {
            SND.play('swing_whoosh', 1);
            SND.play('hit_critical', 0.8);
            thump(0.8);
            SND.play('dungeon_boss_appear_2', 1);
          }
        ]
      ],
      run(r, p) {
        const g = ss(0.2, 1.6, p),
          o = ss(2.65, 2.75, p) * (1 - ss(3.25, 3.4, p)),
          u = ss(3.6, 4.1, p);
        r.amb = mix(0.4 + 0.2 * g, AMB, u) * (1 - 0.8 * o);
        r.lamp = (1 + 0.5 * g) * (1 - 0.9 * o);
        r.wake = 1 - o;
        r.torch = mix(0.4, 1, u) * (1 - 0.8 * o);
        V.spot(r, 0.49, 0.43, 170 + 90 * g, [1.6, 1.25, 0.6], 0.5 * g * (1 - o) * (1 - u));
        if (p < 3.5) {
          r.u = 0.49;
          r.v = 0.52;
          r.scale = 0.5;
          r.sil = 1 - 0.5 * ss(3.2, 3.5, p);
          r.sp = 0.4;
          r.eye = 1.8 * ss(2.6, 2.7, p);
          r.dy = Math.sin(p * 1.6) * 6;
        } else V.leap(r, p, 3.9, 0.4, 0.52, 0.5, 120);
        if (p >= 3.5) {
          r.sil = 0.5 * (1 - u);
          r.eye = mix(1.4, 0.12, ss(4.6, 5.4, p));
        }
        for (let j = 0; j < 9; j++) {
          const a = p * 2 + j * 0.7,
            k = ss(3.2, 3.4, p) * (1 - ss(3.8, 4.1, p));
          if (k > 0)
            r.front.push(() => {
              const e = RM.at;
              glow(e[0] + Math.cos(a) * e[2] * 0.5, e[1] - e[2] * 0.5 + Math.sin(a) * e[2] * 0.36, 40, [1.5, 0.75, 0.25], k);
            });
        }
        V.flash(r, p, 3.9, [1, 0.85, 0.5], 0.5);
        V.waves(r, p, [3.9], 0.5, 0.5, 1.2);
        r.shake = at(p, 3.9, 0.5) * 0.6;
      }
    },
    // golden footprints. Nobody is making them yet
    {
      len: 5.5,
      amb: 'burn',
      cues: [
        [0.5, 'coins_jingle', 0.5, 0, 0.7],
        [1.1, 'coins_jingle', 0.6, -0.2, 0.7],
        [1.7, 'coins_jingle', 0.7, 0.2, 0.65],
        [2.3, 'coins_jingle', 0.8, 0, 0.6],
        [
          3,
          () => {
            SND.play('anvil_strike', 0.8, 0, 0.6);
            SND.play('coins_jingle', 1, 0, 0.5);
          }
        ],
        [
          4,
          () => {
            thump(1);
            SND.play('anvil_strike', 1, 0, 0.45);
            SND.play('dungeon_boss_appear', 1, 0, 0.75);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.8, 4.4, p);
        r.amb = mix(0.4, AMB, u);
        r.wake = 1;
        r.torch = mix(0.45, 1, u);
        [
          [0.52, 0.42, 0.5],
          [0.47, 0.47, 1.1],
          [0.53, 0.53, 1.7],
          [0.46, 0.6, 2.3]
        ].forEach((e, j) => {
          V.spot(r, e[0], e[1], 50 + j * 16, GOLD, at(p, e[2], 0.5) + 0.35 * ss(e[2], e[2] + 0.1, p) * (1 - ss(3.8, 4.3, p)));
          r.shake += at(p, e[2], 0.25) * (0.15 + j * 0.07);
        });
        V.rise(r, p, 2.8, 4, [2.2, 1.6, 0.4], 0.95);
        r.hit = 0.7 * (1 - ss(3.4, 4.6, p));
        r.sil = 0;
        V.look(r, p, 3.6, 4.9);
        r.shake += at(p, 4, 0.6) * 0.8;
        if (p > 2.9 && p < 4) burst(0.5, 0.645, 1, F2, { up: 1, w: 110, v: [80, 420], s: [1.5, 4] });
        V.flash(r, p, 4, [1, 0.85, 0.45], 0.4);
      }
    },
    // feathers first. Then the light through the window gets wings
    {
      len: 5.8,
      amb: 'shine',
      cues: [
        [0.4, 'wings', 0.5, -0.3, 0.8],
        [1.6, 'wings', 0.7, 0.3, 0.75],
        [
          2.6,
          () => {
            SND.play('epic_horn_fanfare', 0.6, 0, 0.8);
          }
        ],
        [3, 'wings', 0.9, 0, 0.7],
        [
          4.2,
          () => {
            thump(0.9);
            SND.play('swing_whoosh', 0.9, 0, 0.5);
            SND.play('gong_hit', 0.7);
            SND.play('dungeon_boss_appear', 1, 0, 0.85);
          }
        ]
      ],
      run(r, p) {
        const g = ss(1.4, 3.2, p),
          u = ss(3.9, 4.6, p);
        r.amb = mix(0.38 + 0.24 * g, AMB, u);
        r.wake = 1;
        r.lamp = 1 + g * 0.9 * (1 - u);
        r.torch = mix(0.45, 1, u);
        r.ray = [0.5, 0.28, 0.9 * g * (1 - 0.6 * u), 1.2];
        r.rayC = [1, 0.95, 0.75];
        if (p > 0.3 && p < 5 && Math.random() < 0.35)
          ember(rnd(VW), -20, 0, [1, 0.98, 0.92], { scr: 1, sp: 'feather', vx: rnd(-30, 30), vy: rnd(70, 150), l: rnd(3, 5), s: rnd(22, 46) });
        const k = ss(2.2, 4.2, p);
        r.a = ss(2.2, 2.7, p);
        r.dy = -620 * (1 - k);
        r.scale = mix(0.8, 1, k);
        r.sil = 0.85 * (1 - u);
        r.sp = 1.6;
        V.look(r, p, 3, 5);
        r.shake = at(p, 4.2, 0.5) * 0.5;
        V.waves(r, p, [4.2], 0.5, 0.6, 0.8);
      }
    },
    // something passes behind the coloured window. The window follows it into the room
    {
      len: 5.3,
      amb: 'gale',
      cues: [
        [0.6, 'dragon_wings', 0.6, -0.6, 1.1],
        [1.5, 'dragon_wings', 0.7, 0.6, 1.1],
        [
          2.4,
          () => {
            SND.hush('gale', 0.1);
          }
        ],
        [
          2.9,
          () => {
            SND.play('finale_crack', 1);
            SND.play('frost_crackle', 1, 0, 1.3);
            SND.play('dragon_roar', 0.9, 0, 1.3);
          }
        ],
        [
          3.6,
          () => {
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 1);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.4, 4, p),
          a = ss(0.4, 1.3, p),
          b = ss(1.4, 2.2, p);
        r.amb = mix(0.36, AMB, u);
        r.wake = 1;
        r.torch = mix(0.4, 1, u);
        if (a > 0 && a < 1) V.copy(r, mix(0.2, 0.8, a), 0.45, 0.3, { sil: 1, a: 0.7 });
        if (b > 0 && b < 1) V.copy(r, mix(0.85, 0.2, b), 0.49, 0.42, { sil: 1, a: 0.8 });
        r.lamp = 1 - 0.5 * (at(p, 0.85, 0.4) + at(p, 1.8, 0.4));
        V.flash(r, p, 2.9, [1, 1, 1], 0.55);
        if (p > 2.9 && p < 3.1) BOW.forEach((c) => burst(0.5, 0.36, 3, c, { v: [260, 900], w: 60, s: [2, 7], g: 700 }));
        V.leap(r, p, 3.6, 0.7, 0.46, 0.2, 190);
        r.sil = 0.7 * (1 - u);
        V.look(r, p, 3, 4.6);
        if (p > 3.7 && p < 4.6)
          BOW.forEach((c, j) => {
            if (Math.random() < 0.8)
              ember(RM.at[0] - RM.at[2] * 0.1, RM.at[1] - RM.at[2] * 0.64, 0, c, {
                scr: 1,
                vx: rnd(-520, -120),
                vy: rnd(60, 340) + j * 26,
                l: rnd(0.4, 0.9),
                s: rnd(3, 8)
              });
          });
        r.shake = at(p, 2.9, 0.5) * 0.4 + at(p, 3.6, 0.6) * 0.7;
        r.sat = 1 + 0.5 * at(p, 2.9, 2);
      }
    },
    // the loom works by itself. What it weaves has six hands
    {
      len: 5.6,
      amb: 'loom',
      cues: [
        [0.4, 'scroll_unfurl', 0.5, -0.4],
        [1.1, 'scroll_unfurl', 0.6, 0.4, 1.1],
        [1.8, 'scroll_unfurl', 0.7, 0, 1.2],
        [
          3.2,
          () => {
            SND.play('swing_whoosh', 1, 0, 1.5);
            SND.play('chain_break', 0.7, 0, 1.6);
            SND.hush('loom', 0.1);
          }
        ],
        [
          4,
          () => {
            SND.play('enchant_glow', 1);
            SND.play('dungeon_boss_appear_3', 1, 0, 0.9);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.6, 4.3, p);
        r.amb = mix(0.36, AMB, u);
        r.wake = 1;
        r.torch = mix(0.4, 1, u);
        r.lamp = 1 + 0.3 * Math.abs(Math.sin(p * 6)) * (1 - u);
        V.threads(
          r,
          p,
          0.3,
          3.2,
          [
            [1.2, 1, 0.55],
            [1.3, 1.25, 1.1]
          ],
          26,
          4
        );
        V.build(r, p, 1.9, 0.1, 0.5);
        r.sil = 0;
        r.hit = 0.5 * (1 - ss(3.2, 4.4, p));
        r.eye = 1.6 * ss(3.7, 3.9, p) * (1 - 0.9 * ss(4.8, 5.5, p)) + 0.1;
        V.flash(r, p, 3.2, [1, 0.95, 0.8], 0.35);
        r.shake = at(p, 3.2, 0.3) * 0.3;
        V.waves(r, p, [4], 0.5, 0.45, 0.8);
      }
    },
    // noon ends for a moment: the shadow on the dial runs round once
    {
      len: 6,
      amb: 'burn',
      cues: [
        [0.5, 'wheel_spin', 0.7, 0, 0.5],
        [1.3, 'thunder_rumble', 0.7, 0, 0.7],
        [
          2.4,
          () => {
            SND.play('dragon_breath', 0.9, 0, 0.6);
            SND.play('thunder_rumble_2', 0.8);
          }
        ],
        [3.4, () => thump(0.8)],
        [4, () => thump(0.9)],
        [
          4.6,
          () => {
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 0.7);
            SND.play('torch_ignite', 1, 0, 0.6);
          }
        ]
      ],
      run(r, p) {
        const d = ss(0.4, 2.2, p),
          u = ss(4.3, 5, p),
          n = Math.sin(d * Math.PI);
        r.amb = mix(mix(0.6, 0.16, n), AMB, u);
        r.lamp = 1 - 0.7 * n + 0.5 * ss(2.4, 3, p) * (1 - u);
        r.wake = 1;
        r.torch = mix(0.4, 1, u);
        r.sat = 1 - 0.4 * n;
        r.back.push(() => {
          const c = rp(0.55, 0.44),
            a = -2.2 + d * 12.6,
            R = 120;
          if (d < 1) line(c[0], c[1], c[0] + Math.cos(a) * R, c[1] + Math.sin(a) * R * 0.3, 14, [0.02, 0.02, 0.05], 0.85, 0);
        });
        V.spot(r, 0.48, 0.33, 260, [1.6, 1.15, 0.5], ss(2.2, 3.2, p) * (1 - u) * 0.6);
        if (p < 3.1) {
          const k = V.rise(r, p, 2.2, 3.1, [2.4, 1.6, 0.5], 0.6);
          r.v = 0.43;
          r.scale = 0.5;
          r.dy *= 0.5;
          r.sil = 0.5;
          r.eye = 0.8 * k;
        } else {
          const L = [3.4, 4, 4.6];
          V.walk(r, p, L, 0.43, 0.5);
          V.steps(r, p, L, 0.9);
          r.sil = 0.5 * (1 - u);
          r.eye = mix(0.8, 0.12, u);
        }
        V.flash(r, p, 4.6, [1, 0.9, 0.55], 0.5);
      }
    },
    // every candle goes out. Everything that was light goes to one place. Then it is all white, and very quiet
    {
      len: 7.2,
      amb: 'shine',
      cues: [
        [0.4, 'gong_hit', 0.7, 0, 1.1],
        [1.4, 'gong_hit', 0.7, 0, 1.1],
        [
          2.4,
          () => {
            SND.play('gong_hit', 0.8, 0, 1.1);
            SND.hush('shine', 0.8);
          }
        ],
        [
          3.4,
          () => {
            SND.play('hit_magical_3', 1, 0, 0.6);
            SND.hush('tension', 0.03);
          }
        ],
        [
          4.9,
          () => {
            SND.mood(1, 0.15);
            SND.play('epic_horn_fanfare', 0.9, 0, 0.7);
            SND.play('wings', 1, 0, 0.6);
            SND.play('dungeon_boss_appear', 1, 0, 0.7);
            thump(1);
          }
        ]
      ],
      run(r, p) {
        const o = ss(0.4, 2.8, p),
          w = ss(3.35, 3.5, p) * (1 - ss(4.7, 5.5, p)),
          u = ss(4.6, 5.4, p);
        r.amb = mix(mix(0.6, 0.06, o), AMB, u);
        r.wake = Math.max(1 - o, u);
        r.lamp = mix(1, 1.6, o) * (1 - u) + u;
        r.torch = mix(0.5, 1, u) * (1 - 0.8 * o * (1 - u));
        V.spot(r, 0.5, 0.31, 150 + 260 * o, [1.6, 1.4, 0.95], 0.7 * o * (1 - u));
        r.ray = [0.5, 0.31, 1.3 * o * (1 - 0.5 * u), 1.4];
        r.rayC = [1, 0.95, 0.75];
        r.flash = [1, 0.99, 0.94, 0.96 * w];
        r.a = p > 3.5 ? 1 : 0;
        r.dy = -90 * (1 - ss(4.6, 5.6, p));
        r.sil = 0;
        r.hit = 0.8 * (1 - u);
        V.look(r, p, 4.5, 6.3);
        V.waves(r, p, [4.9, 5.15, 5.4], 0.5, 0.42, 1.2);
        r.shake = at(p, 4.9, 1) * 0.7;
        for (let j = 0; j < 2; j++)
          if (o > 0.2 && p < 3.4 && Math.random() < 0.8) {
            const e = rp(0.5, 0.31),
              a = rnd(6.28),
              d = rnd(200, 460),
              x = e[0] + Math.cos(a) * d,
              y = e[1] + Math.sin(a) * d;
            ember(x, y, 0, F2[j], { scr: 1, vx: (e[0] - x) * 1.5, vy: (e[1] - y) * 1.5, l: 0.62, s: rnd(1, 3) });
          }
      }
    }
  ];

  // ---- the one without a face. Every soul makes the crack wider
  let gape = 0,
    gz = [0, 0],
    still0 = 0,
    px = 0,
    py = 0,
    lift0 = 0,
    ray0 = 0.3,
    seeds = [];
  const FACE = [0.4987, 0.171],
    GAPE = [0, 70, 105, 140, 175, 205, 235, 262, 288, 312, 700];
  const abyss = {
    box: [-500, -680, 3900, 6933],
    h0: -420,
    R: 420,
    mx: 60,
    my: 106,
    flow: { d: [1, 0.1], v: 0.16, a: 6, fx: 0.008, fy: 0.006, gl: 0.2, c: [1, 1, 1] }
  };
  const e1 = { box: [826, -194.7, 1248, 1490.6], h0: -420, R: 420, mx: 40, my: 48, flow: null };
  const body = (t) => {
    const b = sin(t * 0.4);
    return [
      [0.5, 0.165, 0.11, 0.0018 * gz[0], 0.0012 * b, 0.012 * gz[0] + 0.006 * sin(t * 0.23), 26 * lift0],
      [0.12, 0.16, 0.2, 0.002 * b, 0.0024 * b, 0.012 * b, 14 * b],
      [0.88, 0.16, 0.2, -0.002 * b, 0.0024 * b, -0.012 * b, 14 * b],
      [0.13, 0.52, 0.09, 0, 0.002 * sin(t * 0.5), 0, 18 * sin(t * 0.5)],
      [0.87, 0.52, 0.09, 0, 0.002 * sin(t * 0.5 + 1), 0, 18 * sin(t * 0.5 + 1)]
    ];
  };
  const crackAt = () => deepAt(FACE[0], FACE[1], abyss.h0 + 180);
  WORLD('realm_of_light', {
    bosses,
    places,
    way,
    rooms,
    omen,
    abyss,
    e1,
    layers: ['e1'],
    bridge: [
      null,
      'The candle bridge',
      'The archer’s bridge',
      'The glass bridge',
      'The noon bridge',
      'The golden bridge',
      'The bridge of verdicts',
      'The rainbow bridge',
      'The thread bridge',
      'The shadowless bridge',
      'The last stair of light'
    ],
    rises: 'is drawn',
    rest: 'The candles stay lit. Only ash and your sword are left.',
    loops: ['shine', 'loom', 'burn'],
    hits: ['wings'],
    bed: 'shine',
    bedVol: 0.5,
    beat: 0.35,
    go: 'Step into the light',
    deeper: 'Go higher',
    last: 'Look up',
    hello: 'Drag to look around. Your finger casts a shade here.',
    quiet: 'The light is still',
    listen: 'It has never blinked.',
    firstLine: 'The soul flies into the crack. The crack grows.',
    lastLine: 'They said he had no face.',
    sinkTo: [FACE[0], FACE[1], -200, 0.5],
    face: () => ({ x: 1450, y: 760, z: ZH() * 0.46, h: 0 }),
    clear: [0.6, 0.64, 0.68],
    deepAmb: [0.92, 0.93, 0.94],
    deepNear: 0.8,
    deepFog: [0.62, 0.66, 0.7],
    deepMist: 0.5,
    fogC: [0.72, 0.75, 0.78],
    under: [0.1, 0.1, 0.08],
    haze: 0.62,
    mistC: [0.74, 0.77, 0.8],
    mistH: -260,
    mists: 11,
    sway: 2.6,
    lv: [0.77, 0.79, 0.75, 0.56, 0.44],
    pad: [80, 640, 80, 330],
    soulC: [1.4, 1.15, 0.6],
    silC: [0.6, 0.47, 0.22],
    touch: { c: [-1.02, -0.98, -0.84], r: 380, h: 90, halo: null, ember: null, em: [0, 0, 0, 0] },
    touchIn: [-0.86, -0.82, -0.7],
    lantern: [1, 0.8, 0.5],
    moth: null,
    birth: {
      c: [2.6, 2.2, 1.3],
      edge: 0.16,
      noise: 0.05,
      ms: 2100,
      snd: ['magic_shimmer', 'enchant_glow', 'magic_spark', 'magic_shimmer'],
      end: 'hit_magical',
      each(k, n) {
        const P = wayEnds(n),
          e = mix(-0.05, 1.05, k),
          x = mix(P[0][0], P[1][0], e),
          y = mix(P[0][1], P[1][1], e);
        for (let i = 0; i < 2; i++)
          ember(x + rnd(-40, 40), y + rnd(-26, 26), planeAt(x, y) + 10, F2[i], { vy: rnd(-90, -20), l: rnd(0.5, 1.2), s: rnd(1, 2.6) });
      }
    },
    pace: 4,
    look: { vig: 0.42, gain: [1, 0.99, 0.96], lift: [0.01, 0.01, 0.015] },
    lookIn: { vigIn: 0.55, gain: [1.02, 1, 0.95] },
    air: [
      { n: 40, s: [0.8, 2], c: [1.3, 1.1, 0.7], a: 0.5, vx: 4, vy: -8, sway: 20, tw: 1, halo: 4 },
      { n: 5, sp: 'feather', s: [16, 34], c: [0.96, 0.96, 0.96], a: 0.85, vx: 8, vy: 20, sway: 36, spin: 0.5, w: 0.5, flip: 0.7 }
    ],
    airIn: [{ n: 34, s: [0.8, 2], c: [1.3, 1.12, 0.75], a: 0.5, vx: 4, vy: -6, sway: 18, tw: 1, halo: 4 }],
    run: [
      [1, 2],
      [3, 2],
      [6, 3],
      [9, 2]
    ]
      .map((e) => ({ n: e[0], k: e[1], s: [14, 30], z: 34, hop: 3, idle: 'lamb', run: ['lamb', 'lamb1'], fps: 4 }))
      .concat(
        [
          [2, 3],
          [5, 5],
          [8, 3]
        ].map((e) => ({ n: e[0], k: e[1], s: [20, 50], z: 11, idle: 'scarab', run: ['scarab'] }))
      ),
    fly: [
      {
        n: 0,
        k: 4,
        sit: [
          [0.27, 0.08],
          [0.6, 0.17],
          [0.8, 0.37],
          [0.14, 0.32]
        ],
        r: [110, 260],
        h: [80, 200],
        z: 24,
        frames: ['dove1', 'dove2', 'dove3', 'dove2'],
        idle: 'dove',
        fps: 11,
        snd: 'wings'
      },
      {
        n: 4,
        k: 3,
        sit: [
          [0.55, 0.06],
          [0.16, 0.23],
          [0.72, 0.12]
        ],
        r: [110, 260],
        h: [80, 200],
        z: 24,
        frames: ['dove1', 'dove2', 'dove3', 'dove2'],
        idle: 'dove',
        fps: 11
      },
      {
        n: 7,
        k: 3,
        sit: [
          [0.35, 0.1],
          [0.93, 0.28],
          [0.08, 0.35]
        ],
        r: [110, 260],
        h: [80, 200],
        z: 24,
        frames: ['dove1', 'dove2', 'dove3', 'dove2'],
        idle: 'dove',
        fps: 11
      },
      { n: 10, k: 5, r: [200, 420], h: [140, 320], z: 26, frames: ['dove1', 'dove2', 'dove3', 'dove2'], fps: 11 },
      {
        at: [1450, 700],
        h0: 0,
        k: 6,
        r: [260, 620],
        h: [40, 260],
        z: 26,
        frames: ['dove1', 'dove2', 'dove3', 'dove2'],
        fps: 10,
        c: [0.98, 0.98, 0.98]
      },
      { n: 9, k: 3, r: [90, 200], h: [60, 150], z: 14, frames: ['scarab1'], flap: 30 }
    ],
    setup() {
      gape = GAPE[Math.min(10, won)];
      lift0 = 0;
    },
    jumped(n) {
      gape = GAPE[n - 1];
    },
    tick(dt) {
      const want = GAPE[Math.min(10, won)];
      if (!busy) gape += (want - gape) * Math.min(1, dt);
      lift0 += ((won >= 10 ? 1 : 0) - lift0) * dt * 0.8;
      const f = crackAt(),
        tx = ptr.on ? clamp((ptr.x - f[0]) / VW, -1, 1) : clamp((VW / 2 - f[0]) / VW, -1, 1),
        ty = ptr.on ? clamp((ptr.y - f[1]) / VH, -1, 1) : clamp((VH / 2 - f[1]) / VH, -1, 1);
      gz[0] += (tx - gz[0]) * Math.min(1, dt * 3);
      gz[1] += (ty - gz[1]) * Math.min(1, dt * 3);
      const mv = Math.hypot(ptr.x - px, ptr.y - py);
      px = ptr.x;
      py = ptr.y;
      still0 = ptr.on ? clamp(still0 + (mv < 1.4 ? dt : -dt * 5), 0, 3) : Math.max(0, still0 - dt * 6);
      if (still0 <= 0) seeds = [...Array(7)].map((_, i) => [rnd(6.28), rnd(44, 112), rnd(0.7, 1.5), rnd(9), 0.25 + i * 0.22]);
      ray0 += (0.16 + 0.03 * won + (opening ? 0.5 : 0) - ray0) * dt * 2;
    },
    lens() {
      const f = crackAt();
      return { ray: [f[0], f[1], clamp(ray0, 0, 1.4) * (0.85 + 0.15 * Math.sin(T * 0.8)), 1.1], rayC: [1, 0.93, 0.72] };
    },
    deepRig: body,
    deepOpt: () => ({ emit: 0.8 }),
    deep() {
      if (S.e1 && gape > 4) {
        const G = body(T).map((e) => [(e[0] - 0.34) / 0.32, (e[1] - 0.07) / 0.215, e[2] * 3.125, e[3] * 3.125, e[4] * 3.125, e[5], e[6]]);
        G.push([0.496, 0.471, 0.16, gz[0] * 0.035, gz[1] * 0.03, 0, 0]);
        relief(S.e1, {
          cam: CAM,
          tilt,
          amb: mul([0.92, 0.93, 0.94], mix(1.02, 0.86, near)),
          sh: 0,
          sway: 0,
          emit: 0.5,
          wake: 1,
          rig: G,
          hole: [mix(826, 2074, 0.496), mix(-194.7, 1295.9, 0.471), gape, -1],
          soft: [0.14, 0.17]
        });
      }
      const f = crackAt(),
        k = 0.25 + gape / 700;
      glow(f[0], f[1], 900 * f[2], [1.2, 1.05, 0.7], 0.13 * k);
      glow(f[0], f[1], (170 + gape * 0.7) * f[2], [1.4, 1.1, 0.6], 0.12 * k * (0.85 + 0.15 * Math.sin(T * 1.7)));
    },
    // the bridge is drawn by a ray out of the crack; what hides in your shade looks at you
    over() {
      if (opening) {
        const P = wayEnds(opening.i),
          e = clamp(mix(-0.05, 1.05, opening.k), 0, 1),
          x = mix(P[0][0], P[1][0], e),
          y = mix(P[0][1], P[1][1], e),
          p = proj(x, y, planeAt(x, y) + 10),
          f = crackAt();
        line(f[0], f[1], p[0], p[1], 26, [1.2, 1, 0.55], 0.3);
        line(f[0], f[1], p[0], p[1], 7, [1.5, 1.35, 0.95], 0.75);
        glow(p[0], p[1], 70, GOLD, 0.9);
      }
      if (still0 > 0.2 && ptr.k > 0.5)
        for (const s of seeds) {
          const k = ss(s[4], s[4] + 0.3, still0),
            b = (T * 0.31 + s[3]) % 1 > 0.94 ? 0.1 : 1;
          if (k <= 0) continue;
          const x = ptr.x + Math.cos(s[0]) * s[1],
            y = ptr.y + Math.sin(s[0]) * s[1] * 0.8 - 20,
            g = 4.2 * s[2];
          [-g, g].forEach((d) => {
            quad(glowTex, 0, x + d, y, g * 1.3, g * 1.3 * b, 0, 1 / 3, 0, 2 / 3, 1, 1.3, 0.62, 0.2, k);
            glow(x + d, y, g * 2.6, [1.2, 0.5, 0.15], 0.5 * k * b);
          });
        }
    },
    stir() {
      SND.play('wings', 0.5, rnd(-0.5, 0.5), 0.6);
      SND.play('magic_shimmer', 0.3, 0, 0.5);
      ray0 = 1.2;
      for (let i = 0; i < 9; i++)
        ember(cam.x + (rnd(-0.6, 0.6) * VW) / cam.z, cam.y - (VH / cam.z) * rnd(0.2, 0.7), cam.h + rnd(20, 160), [1, 0.98, 0.94], {
          sp: 'feather',
          vx: rnd(-30, 30),
          vy: rnd(60, 130),
          l: rnd(3, 5),
          s: rnd(24, 50)
        });
    },
    // souls go up here
    async tribute(w, i, last) {
      const f = footOf(i),
        h0 = baseOf(i),
        a = { x: f[0], y: f[1] - 60, h: h0 + 60 },
        e = [abyss.box[0] + FACE[0] * abyss.box[2], abyss.box[1] + FACE[1] * abyss.box[3]];
      soul = { ...a, a: 0, s: 1 };
      SND.play('magic_shimmer', 0.8, 0, 0.8);
      await w(
        tween(800, (k) => {
          soul.a = k;
          soul.y = a.y - 60 * k;
        })
      );
      const s0 = { ...soul },
        g0 = gape,
        g1 = GAPE[Math.min(10, won)];
      if (firstWin || last || i > 8) {
        const l = firstWin || last;
        firstWin = false;
        const c0 = { ...cam },
          z1 = ZH() * 0.46;
        flight = null;
        SND.play('swing_whoosh', 0.7, 0, 0.5);
        await w(
          tween(
            2700,
            (k) => {
              soul.x = mix(s0.x, e[0], k) + Math.sin(k * 9) * 90 * (1 - k);
              soul.y = mix(s0.y, e[1], k);
              soul.h = mix(s0.h, -120, k);
              const m = ss(0, 0.25, k);
              cam.x = mix(c0.x, mix(soul.x, 1450, k), m);
              cam.y = mix(c0.y, soul.y + 260 * k, m);
              cam.z = mix(c0.z, z1, ss(0, 0.7, k));
              cam.h = mix(c0.h, 0, k);
              limit();
            },
            (k) => k * k * (3 - 2 * k)
          )
        );
        soul = null;
        SND.play('finale_crack', 1, 0, 0.8);
        SND.play('hit_magical', 1, 0, 0.7);
        ray0 = 1.6;
        if (l) say(last ? W.lastLine : W.firstLine, 3400);
        tween(900, (k) => {
          shake = 0.45 * (1 - k);
        });
        for (let j = 0; j < 30; j++)
          ember(e[0] + rnd(-120, 120), e[1] + rnd(-160, 160), -100, j % 4 ? F2[j % 3] : [1, 1, 1], {
            sp: j % 4 ? undefined : 'piece',
            vx: rnd(-160, 160),
            vy: rnd(-90, 60),
            g: 160,
            l: rnd(1, 2.4),
            s: j % 4 ? rnd(2, 5) : rnd(20, 60)
          });
        await w(
          tween(1100, (k) => {
            gape = mix(g0, last ? 330 : g1, k);
          })
        );
        await w(pause(last ? 1500 : 700));
      } else {
        await w(
          tween(
            1000,
            (k) => {
              soul.y = mix(s0.y, s0.y - 1500, k);
              soul.x = mix(s0.x, e[0], k * 0.3);
              soul.h = mix(s0.h, h0 + 200, k);
            },
            (k) => k * k
          )
        );
        soul = null;
        ray0 = 1.3;
        gape = g1;
        SND.play('finale_crack', 0.7, 0, 0.9);
        SND.play('magic_shimmer', 0.5);
        tween(500, (k) => {
          shake = 0.2 * (1 - k);
        });
      }
      powerT = last ? 1.5 : powerOf(won);
    },
    async finale(w) {
      await w(fly({ x: 1450, y: 640, z: ZH() * 0.62, h: 0 }, 2200));
      SND.breath(0);
      SND.hush('shine', 0.2);
      await w(pause(1100));
      SND.play('finale_burst', 1, 0, 0.8);
      SND.play('finale_crack', 1, 0, 0.5);
      SND.play('epic_horn_fanfare', 0.8, 0, 0.6);
      ray0 = 2;
      const g0 = gape;
      for (let j = 0; j < 60; j++)
        ember(1450 + rnd(-260, 260), 500 + rnd(-380, 380), -60, j % 3 ? F2[j % 3] : [1, 1, 1], {
          sp: j % 3 ? undefined : 'piece',
          vx: rnd(-420, 420),
          vy: rnd(-320, 160),
          vh: rnd(0, 240),
          g: 260,
          l: rnd(1, 2.6),
          s: j % 3 ? rnd(2, 6) : rnd(24, 90)
        });
      tween(2400, (k) => {
        shake = 0.7 * (1 - k);
      });
      await w(
        tween(700, (k) => {
          gape = mix(g0, 700, k);
        })
      );
      say('He was only waiting for you to look.', 4800);
      await w(pause(1200));
      SND.breath(1, 1.4);
      SND.place('shine', 0.6);
      await w(pause(3000));
      await w(fly(whole(), 4200));
      await w(pause(1200));
    }
  });
})();
