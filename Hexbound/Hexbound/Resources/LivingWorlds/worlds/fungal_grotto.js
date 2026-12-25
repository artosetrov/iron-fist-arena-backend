// Fungal Grotto: you are swallowed. Throat, lungs, heart: the way down is the way through a body, and it notices.
(() => {
  const SLIME = { d: [0.2, 1], v: 0.5, a: 5, fx: 0.05, fy: 0.025, gl: 0.6, c: [0.45, 0.95, 0.7] },
    G2 = [
      [0.6, 1.5, 0.5],
      [0.45, 1.1, 0.75],
      [0.95, 1.3, 0.5]
    ],
    TEAL = [0.45, 1.25, 0.95];
  const bosses = [
    {
      place: 'The Puffball Meadow',
      lore: 'Step on one and it laughs. Step on two and they all know where you are.',
      eye: [0.7, 1.4, 0.5],
      glow: 0.8,
      float: 0.5,
      rig: RIG([
        [0.46, 0.24, 0.2, 0.012, 0.01, 0.07, 1.8],
        [0.2, 0.55, 0.1, 0.02, 0.02, 0.2, 2.2, 1],
        [0.7, 0.58, 0.1, 0.02, 0.02, 0.2, 2.2, 2],
        [0.28, 0.74, 0.12, 0.016, 0.016, 0.12, 2, 0.5],
        [0.55, 0.86, 0.1, 0.016, 0.012, 0.12, 2, 2.2],
        [0.85, 0.4, 0.16, 0.02, 0.02, 0.1, 1.1, 1]
      ])
    },
    {
      place: 'The Fighting Stump',
      lore: 'Whoever loses on the stump leaves a helmet on the tree.',
      eye: [1.2, 0.8, 0.4],
      glow: 0.5,
      rig: RIG([
        [0.2, 0.14, 0.17, 0.012, 0.014, 0.06, 1.4],
        [0.77, 0.13, 0.17, 0.012, 0.014, 0.06, 1.4, 1.2],
        [0.5, 0.34, 0.13, 0.006, 0.008, 0.05, 1.1],
        [0.5, 0.6, 0.2, 0, 0.008, 0, 1.1, 0.5],
        [0.66, 0.84, 0.1, 0, 0.014, 0.04, 1.4, 1, 1]
      ])
    },
    {
      place: 'The Hanging Garden',
      lore: 'It does not pull. It waits until you stop struggling.',
      eye: [1.3, 1.2, 0.3],
      glow: 0.9,
      rig: RIG([
        [0.56, 0.2, 0.13, 0.014, 0.008, 0.08, 1],
        [0.1, 0.53, 0.13, 0.022, 0.016, 0.12, 1.2, 1],
        [0.86, 0.5, 0.13, 0.022, 0.016, 0.12, 1.2, 2.4],
        [0.14, 0.14, 0.14, 0.02, 0.016, 0.14, 1.4, 0.6],
        [0.92, 0.2, 0.14, 0.02, 0.016, 0.14, 1.5, 1.9],
        [0.3, 0.75, 0.16, 0.014, 0.006, 0.05, 0.9, 1]
      ])
    },
    {
      place: 'The Licking Pool',
      lore: 'Three licks and you see colours. Nobody has counted further.',
      eye: [1.3, 0.9, 0.3],
      glow: 0.6,
      rig: RIG([
        [0.35, 0.46, 0.2, 0, 0.02, 0, 1.3],
        [0.4, 0.15, 0.16, 0.004, 0.01, 0.03, 1.3, 0.5],
        [0.7, 0.25, 0.16, 0.004, 0.008, 0.02, 1.3, 0.9],
        [0.12, 0.28, 0.07, 0.014, 0.012, 0.2, 2.2]
      ])
    },
    {
      place: 'The White Nursery',
      lore: 'The bed is made and the house is still warm. The blanket grew by itself.',
      eye: [0.5, 1.5, 0.5],
      glow: 0.9,
      rig: RIG([
        [0.42, 0.2, 0.12, 0.006, 0.008, 0.05, 0.8],
        [0.12, 0.66, 0.17, 0.012, 0.012, 0.05, 0.9, 1],
        [0.87, 0.66, 0.17, 0.012, 0.012, 0.05, 0.9, 2.6],
        [0.5, 0.45, 0.22, 0, 0.008, 0, 0.9, 0.4],
        [0.8, 0.12, 0.13, 0.008, 0.008, 0.04, 1.1, 1]
      ])
    },
    {
      place: 'The Compost Kitchen',
      lore: 'All her recipes begin with the same word: wait.',
      eye: [1.2, 1, 0.3],
      glow: 0.6,
      rig: RIG([
        [0.52, 0.24, 0.15, 0.01, 0.008, 0.05, 1],
        [0.8, 0.24, 0.13, 0.012, 0.012, 0.06, 1.2, 1],
        [0.68, 0.42, 0.09, 0.014, 0.016, 0.1, 1.7, 2],
        [0.86, 0.3, 0.14, 0.024, 0.02, 0.14, 1.4, 0.6],
        [0.14, 0.2, 0.16, 0.024, 0.018, 0.12, 1.1, 2],
        [0.3, 0.88, 0.2, 0.014, 0.004, 0.04, 0.9]
      ])
    },
    {
      place: 'The Three-Throat Well',
      lore: 'Drop a coin and three voices tell you what it was worth.',
      eye: [0.7, 1.5, 0.3],
      glow: 0.7,
      rig: RIG([
        [0.15, 0.28, 0.16, 0.022, 0.018, 0.12, 1.2],
        [0.55, 0.14, 0.16, 0.024, 0.018, 0.12, 1.1, 1.4],
        [0.8, 0.38, 0.15, 0.022, 0.02, 0.12, 1.3, 2.6],
        [0.87, 0.1, 0.1, 0.02, 0.02, 0.16, 1.6, 0.6],
        [0.36, 0.72, 0.2, 0.004, 0.007, 0.01, 0.9],
        [0.92, 0.72, 0.13, 0.02, 0.014, 0.14, 1.2, 1]
      ])
    },
    {
      place: 'The Thinking Cave',
      lore: 'A giant left his skull here. It still thinks, but the thoughts are not his.',
      eye: [1.2, 0.8, 1],
      glow: 0.5,
      float: 1,
      rig: RIG([
        [0.5, 0.36, 0.22, 0.008, 0.012, 0.03, 1.2],
        [0.3, 0.14, 0.14, 0.02, 0.018, 0.1, 1.1, 1],
        [0.9, 0.4, 0.14, 0.02, 0.018, 0.1, 1.2, 2],
        [0.16, 0.8, 0.16, 0.02, 0.016, 0.1, 1, 2.6],
        [0.5, 0.8, 0.18, 0.012, 0.012, 0.05, 1.6, 1]
      ])
    },
    {
      place: 'The Last Tree',
      lore: 'The last tree of the swamp came down here to die. It was not allowed to.',
      eye: [1.4, 0.7, 0.2],
      glow: 0.5,
      flame: 1,
      fire: [1.25, 0.95, 0.6],
      rig: RIG([
        [0.6, 0.18, 0.14, 0.01, 0.008, 0.06, 0.9],
        [0.1, 0.55, 0.15, 0.016, 0.014, 0.08, 1, 1],
        [0.87, 0.52, 0.15, 0.016, 0.014, 0.08, 1, 2.4],
        [0.4, 0.2, 0.14, 0.006, 0.008, 0.03, 0.9, 0.5],
        [0.5, 0.45, 0.18, 0, 0.008, 0, 1]
      ])
    },
    {
      place: 'The Heart of the Grotto',
      lore: 'Everything that grows down here is fed from this room.',
      eye: [1.3, 1.3, 0.3],
      glow: 0.7,
      rig: RIG([
        [0.5, 0.26, 0.13, 0.007, 0.008, 0.05, 0.8],
        [0.14, 0.68, 0.17, 0.014, 0.014, 0.06, 0.9, 1],
        [0.87, 0.68, 0.17, 0.014, 0.014, 0.06, 0.9, 2.5],
        [0.4, 0.08, 0.11, 0.01, 0.008, 0.07, 1.1, 0.6],
        [0.7, 0.07, 0.11, 0.01, 0.008, 0.07, 1.2, 1.9],
        [0.5, 0.5, 0.2, 0, 0.01, 0, 0.8]
      ])
    }
  ];
  const D = [0.9, 0.94, 0.82],
    pal = (r, g, b) => [r, g, b];
  const places = [
    { day: [1, 0.9, 0.82], view: [0.52, 0.46], title: [0.62, 0.34], flow: SLIME },
    {
      foot: [0.5, 0.55],
      size: 214,
      day: D,
      flow: SLIME,
      more: [
        [0.35, 0.66, 0.4, 220, [0.5, 1.2, 0.7], 0.5, 0.6],
        [0.64, 0.66, 0.4, 220, [0.5, 1.2, 0.7], 0.5, 0.6]
      ]
    },
    { foot: [0.5, 0.47], size: 232, day: [1, 0.9, 0.8], flow: SLIME },
    { foot: [0.52, 0.53], size: 236, day: [0.84, 0.98, 0.88], flow: SLIME, more: [[0.45, 0.3, 0.5, 260, [0.4, 1.1, 0.8], 0.5, 0.3]] },
    { foot: [0.46, 0.58], size: 226, day: D, flow: SLIME, more: [[0.42, 0.3, 0.3, 300, [0.35, 0.9, 1.1], 0.7, 0.4]] },
    { foot: [0.42, 0.6], size: 236, day: [0.94, 0.95, 0.95], flow: SLIME, more: [[0.42, 0.36, 0.4, 300, [0.8, 1, 0.75], 0.5, 0.4]] },
    { foot: [0.49, 0.57], size: 226, day: [1, 0.92, 0.76], flow: SLIME, more: [[0.34, 0.4, 0.5, 240, [1.4, 0.8, 0.3], 0.7, 0.4]] },
    { foot: [0.5, 0.58], size: 238, day: [1, 0.9, 0.8], flow: SLIME, more: [[0.52, 0.36, 0.4, 280, [0.7, 1.3, 0.35], 0.6, 0.5]] },
    { foot: [0.46, 0.57], size: 226, day: [1, 0.88, 0.9], flow: SLIME, more: [[0.5, 0.2, 0.6, 320, [1.1, 0.85, 1.1], 0.8, 0.5]] },
    { foot: [0.49, 0.61], size: 240, day: [0.86, 0.92, 1], flow: SLIME, more: [[0.36, 0.3, 0.4, 220, [1.4, 0.65, 0.2], 0.6, 0.4]] },
    {
      foot: [0.52, 0.585],
      size: 316,
      day: [1.04, 0.84, 0.8],
      flow: SLIME,
      dy: -20,
      more: [
        [0.64, 0.3, 0.5, 420, [1.4, 0.4, 0.35], 0.8, 0.8],
        [0.2, 0.3, 0.5, 300, [0.5, 1.1, 0.5], 0.5, 0.5]
      ]
    }
  ];
  places.forEach((p) => {
    p.mist = 0.34;
  });
  const way = [
    {
      in: [
        [0.86, 0.66],
        [0.7, 0.62]
      ],
      s: [0.54, 0.58],
      out: [
        [0.34, 0.63],
        [0.2, 0.69],
        [0.1, 0.72]
      ]
    },
    {
      in: [
        [0.76, 0.25],
        [0.69, 0.33],
        [0.67, 0.45]
      ],
      s: [0.71, 0.56],
      out: [
        [0.8, 0.59],
        [0.95, 0.62]
      ]
    },
    {
      in: [
        [0.06, 0.62],
        [0.15, 0.61]
      ],
      s: [0.25, 0.6],
      out: [
        [0.31, 0.71],
        [0.4, 0.77],
        [0.45, 0.82]
      ]
    },
    {
      in: [
        [0.4, 0.2],
        [0.42, 0.33],
        [0.37, 0.45]
      ],
      s: [0.3, 0.53],
      out: [
        [0.22, 0.62],
        [0.14, 0.68],
        [0.06, 0.72]
      ]
    },
    {
      in: [
        [0.93, 0.36],
        [0.81, 0.38],
        [0.75, 0.47]
      ],
      s: [0.71, 0.57],
      out: [
        [0.5, 0.67],
        [0.3, 0.66],
        [0.1, 0.72]
      ]
    },
    {
      in: [
        [0.8, 0.3],
        [0.8, 0.4],
        [0.74, 0.5]
      ],
      s: [0.68, 0.57],
      out: [
        [0.8, 0.57],
        [0.93, 0.56]
      ]
    },
    {
      in: [
        [0.07, 0.7],
        [0.18, 0.67]
      ],
      s: [0.26, 0.6],
      out: [
        [0.6, 0.67],
        [0.77, 0.68],
        [0.92, 0.7]
      ]
    },
    {
      in: [
        [0.13, 0.28],
        [0.24, 0.35],
        [0.31, 0.47]
      ],
      s: [0.28, 0.57],
      out: [
        [0.2, 0.66],
        [0.08, 0.72]
      ]
    },
    {
      in: [
        [0.93, 0.64],
        [0.8, 0.61]
      ],
      s: [0.69, 0.58],
      out: [
        [0.4, 0.66],
        [0.22, 0.6],
        [0.06, 0.58]
      ]
    },
    {
      in: [
        [0.93, 0.6],
        [0.83, 0.6]
      ],
      s: [0.73, 0.61],
      out: [
        [0.71, 0.7],
        [0.72, 0.8]
      ]
    },
    {
      in: [
        [0.16, 0.3],
        [0.24, 0.38],
        [0.31, 0.47]
      ],
      s: [0.3, 0.57],
      out: []
    }
  ];
  const RF = { d: [0, 1], v: 0.6, a: 5, fx: 0.05, fy: 0.02, gl: 0.7, c: [0.5, 1.1, 0.7] };
  const rooms = [
    null,
    {
      foot: [0.5, 0.665],
      size: 372,
      day: [0.9, 1, 0.86],
      rim: [0.6, 1.4, 0.6],
      torch: [1.1, 0.86, 0.6],
      more: [[0.5, 0.3, 0.2, 480, [0.5, 1.3, 0.7], 1, 0.4]]
    },
    {
      foot: [0.5, 0.555],
      size: 392,
      day: [1, 0.94, 0.84],
      rim: [0.9, 1.2, 1],
      torch: [1.15, 0.84, 0.55],
      more: [[0.5, 0.18, 0.1, 560, [0.9, 1.15, 1], 0.55, 0.2]]
    },
    {
      foot: [0.5, 0.655],
      size: 424,
      day: [0.82, 1, 0.92],
      rim: [0.4, 1.3, 1],
      torch: [1, 0.9, 0.66],
      more: [[0.5, 0.46, 0.1, 580, [0.4, 1.25, 1], 1.2, 0.3]]
    },
    {
      foot: [0.5, 0.64],
      size: 420,
      day: [0.88, 0.98, 0.92],
      rim: [0.5, 1.2, 0.9],
      torch: [1.1, 0.85, 0.6],
      more: [
        [0.47, 0.24, 0.1, 540, [0.6, 1.2, 0.7], 1, 0.3],
        [0.5, 0.42, 0.2, 360, [0.4, 0.8, 1.1], 0.6, 0.6]
      ]
    },
    {
      foot: [0.5, 0.66],
      size: 428,
      day: [0.95, 0.97, 0.95],
      rim: [1, 1.3, 0.8],
      torch: [1.1, 0.86, 0.62],
      more: [[0.5, 0.38, 0.1, 560, [0.8, 1, 0.6], 0.8, 0.4]]
    },
    {
      foot: [0.5, 0.65],
      size: 396,
      day: [1, 0.92, 0.78],
      rim: [1.4, 0.9, 0.35],
      torch: [1.15, 0.84, 0.52],
      more: [
        [0.5, 0.43, 0.2, 540, [1.5, 0.85, 0.3], 1.2, 0.4],
        [0.55, 0.3, 0.2, 380, [0.9, 1.2, 0.4], 0.6, 0.6]
      ]
    },
    {
      foot: [0.5, 0.625],
      size: 430,
      day: [1, 0.92, 0.82],
      rim: [0.7, 1.4, 0.4],
      torch: [1.1, 0.84, 0.56],
      more: [
        [0.5, 0.44, 0.1, 480, [0.5, 1.05, 0.3], 0.7, 0.5],
        [0.26, 0.44, 0.1, 300, [0.5, 1.05, 0.3], 0.5, 0.5],
        [0.74, 0.44, 0.1, 300, [0.5, 1.05, 0.3], 0.5, 0.5]
      ]
    },
    {
      foot: [0.5, 0.67],
      size: 392,
      day: [1, 0.9, 0.92],
      rim: [1.3, 0.9, 1.2],
      torch: [1.1, 0.85, 0.7],
      more: [[0.5, 0.33, 0.2, 580, [0.95, 0.7, 0.85], 0.55, 0.5]]
    },
    {
      foot: [0.5, 0.66],
      size: 430,
      day: [0.84, 0.92, 1.06],
      rim: [0.8, 0.95, 1.4],
      torch: [1.1, 0.85, 0.58],
      more: [
        [0.55, 0.19, 0.05, 760, [0.75, 0.88, 1.2], 0.7, 0.1],
        [0.42, 0.31, 0.2, 380, [1.5, 0.65, 0.2], 0.8, 0.5]
      ]
    },
    {
      foot: [0.5, 0.67],
      size: 452,
      day: [1.04, 0.84, 0.82],
      rim: [1.4, 0.55, 0.5],
      torch: [1.1, 0.82, 0.62],
      more: [
        [0.5, 0.36, 0.2, 640, [1.5, 0.5, 0.45], 1.2, 0.9],
        [0.22, 0.42, 0.3, 330, [0.5, 1.2, 0.5], 0.6, 0.5],
        [0.78, 0.42, 0.3, 330, [0.5, 1.2, 0.5], 0.6, 0.5]
      ]
    }
  ];
  rooms.forEach((r) => {
    if (r) {
      r.flow = RF;
      r.mist = 0.3;
    }
  });
  const pop = (u, v, n = 5) => burst(u, v, n, G2, { up: 1, w: 26, v: [50, 260], g: -30, s: [1.6, 4.6] });
  const omen = [
    null,
    // the meadow giggles: one puffball after another. The biggest one has a door
    {
      len: 4.9,
      amb: 'spores',
      cues: [
        [0.5, 'potion_use', 0.7, -0.6, 1.6],
        [0.9, 'creature_growl', 0.35, -0.5, 2.1],
        [1.1, 'potion_use', 0.7, 0.6, 1.5],
        [1.6, 'potion_use', 0.8, -0.2, 1.8],
        [1.9, 'creature_growl_2', 0.35, 0.5, 2.2],
        [2.1, 'potion_use', 0.8, 0.4, 1.7],
        [
          2.7,
          () => {
            SND.play('wood_splinter', 0.8, 0, 0.7);
            SND.play('enchant_glow', 0.7);
          }
        ],
        [
          3.3,
          () => {
            SND.play('finale_burst', 0.7, 0, 1.4);
            SND.play('creature_growl_3', 0.8, 0, 1.9);
          }
        ],
        [
          3.75,
          () => {
            SND.play('body_thud', 0.8, 0, 1.3);
            SND.play('dungeon_boss_appear', 0.8, 0, 1.3);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.3, 3.8, p);
        r.amb = mix(0.3, AMB, u);
        r.wake = mix(0.55, 1, u);
        r.torch = mix(0.35, 1, u);
        [
          [0.5, 0.12, 0.47],
          [1.1, 0.9, 0.49],
          [1.6, 0.42, 0.385],
          [2.1, 0.7, 0.37],
          [2.4, 0.25, 0.37]
        ].forEach((e) => {
          const k = at(p, e[0], 0.7);
          V.spot(r, e[1], e[2], 120, TEAL, k);
          if (k > 0.84) pop(e[1], e[2]);
        });
        if (p > 2.6 && p < 3.4) {
          const k = ss(2.6, 3.2, p);
          V.spot(r, 0.5, 0.3, 120 + 200 * k, [0.5, 1.4, 0.6], 0.6 * k);
          r.shake = 0.3 * k;
        }
        V.leap(r, p, 3.75, 0.5, 0.4, 0.2, 190);
        r.sil = 0.5 * (1 - u);
        V.look(r, p, 3.2, 4.4);
        V.flash(r, p, 3.3, [0.6, 1, 0.5], 0.35);
        if (p > 3.75 && p < 3.87) pop(0.5, 0.665, 10);
      }
    },
    // nobody on the stump. Then he comes back from the ceiling and tells you about it
    {
      len: 5.2,
      amb: 'wind',
      cues: [
        [0.6, 'wood_splinter', 0.4, 0.4],
        [1.3, 'debris_settle', 0.6, -0.3],
        [2, 'swing_whoosh', 0.6, 0, 0.5],
        [
          2.6,
          () => {
            thump(1);
            SND.play('wood_splinter_2', 1, 0, 0.7);
            SND.play('body_thud', 1, 0, 0.6);
          }
        ],
        [
          3.4,
          () => {
            SND.play('war_drums', 0.8, -0.2, 1.2);
            thump(0.4);
          }
        ],
        [
          3.7,
          () => {
            SND.play('war_drums', 0.9, 0.2, 1.2);
            thump(0.5);
          }
        ],
        [
          4,
          () => {
            SND.play('war_drums_2', 1, 0, 1.1);
            SND.play('creature_growl_2', 1, 0, 0.6);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const u = ss(2.6, 3.1, p);
        r.amb = mix(0.42, AMB, u);
        r.wake = mix(0.7, 1, u);
        r.torch = mix(0.4, 1, u);
        if (p < 2.6 && Math.random() < 0.5)
          ember(rnd(VW * 0.2, VW * 0.8), rnd(40, 120), 0, [0.6, 0.5, 0.36], {
            scr: 1,
            vx: rnd(-10, 10),
            vy: rnd(60, 200),
            g: 200,
            l: rnd(0.8, 1.6),
            s: rnd(1, 2.4)
          });
        if (p < 2.6) V.spot(r, 0.5, 0.545, 60 + 160 * ss(1.4, 2.6, p), [0, 0, 0], 0);
        V.drop(r, p, 2.6, 0.36, 980, 14);
        V.body(r, p, 2.6, 0.5);
        if (p > 2.6 && p < 2.72) burst(0.5, 0.555, 12, [0.75, 0.6, 0.4], { up: 1, w: 150, v: [140, 560] });
        V.waves(r, p, [2.6], 0.5, 0.55);
        [3.4, 3.7, 4].forEach((t) => {
          r.shake += at(p, t, 0.3) * 0.5;
          r.dy -= at(p, t, 0.22) * 12;
        });
        V.waves(r, p, [3.4, 3.7, 4], 0.5, 0.38, 0.6);
        V.look(r, p, 2.7, 4.5);
      }
    },
    // the garden closes behind you and in front of you, and two flowers open their eyes
    {
      len: 5.3,
      amb: 'wind',
      cues: [
        [0.3, 'cloth_rustle', 0.7, -0.6, 0.7],
        [0.8, 'cloth_rustle', 0.8, 0.6, 0.6],
        [1.3, 'chain_rattle', 0.5, 0, 0.6],
        [2.1, () => SND.hush('wind', 0.3)],
        [
          3.1,
          () => {
            SND.play('wood_splinter', 1, -0.3, 0.8);
            SND.play('swing_whoosh_2', 1, 0, 0.7);
          }
        ],
        [
          3.5,
          () => {
            SND.play('wood_splinter_2', 1, 0.3, 0.7);
            SND.play('dungeon_boss_appear_2', 1, 0, 0.9);
          }
        ]
      ],
      run(r, p) {
        const c = ss(0.4, 2.2, p),
          u = ss(3.1, 3.7, p);
        r.amb = mix(mix(0.4, 0.08, c), AMB, u);
        r.wake = mix(1 - 0.85 * c, 1, u);
        r.torch = mix(0.35, 1, u);
        V.threads(
          r,
          p,
          0.3,
          3.05,
          [
            [0.2, 0.3, 0.1],
            [0.62, 0.3, 0.42]
          ],
          18,
          6
        );
        V.eyes(r, p, [[0.5, 0.47, 1.2]], [1.4, 1.2, 0.3], 1.9, 3, 5);
        const k = ss(2.1, 3.5, p);
        r.a = ss(2.1, 2.4, p);
        r.v = mix(0.5, 0.655, k);
        r.scale = mix(0.22, 1, k);
        r.sil = 1 - u;
        r.sp = 1.8 - 0.8 * u;
        V.look(r, p, 2.2, 4.6);
        r.shake = at(p, 3.1, 0.6) * 0.5;
        if (p > 3.1 && p < 3.24)
          burst(
            0.5,
            0.45,
            9,
            [
              [0.4, 0.55, 0.2],
              [1, 0.6, 0.75]
            ],
            { v: [120, 520], w: 120, s: [2, 5] }
          );
      }
    },
    // rings on the pool, and then the lick. The colours are real, the room is not
    {
      len: 5.4,
      amb: 'brew',
      cues: [
        [0.6, 'potion_use', 0.6, -0.3, 0.6],
        [1.2, 'creature_growl', 0.7, 0, 0.5],
        [
          1.9,
          () => {
            SND.play('acid_hiss', 0.7);
            SND.play('creature_growl_2', 0.8, 0, 0.5);
          }
        ],
        [
          2.6,
          () => {
            SND.play('swing_whoosh', 1, 0, 1.4);
            SND.play('body_thud', 0.7, 0, 1.6);
          }
        ],
        [2.9, 'magic_shimmer', 0.9, 0, 0.6],
        [
          3.9,
          () => {
            thump(1);
            SND.play('body_thud', 1, 0, 0.6);
            SND.play('dungeon_boss_appear', 0.9, 0, 0.7);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.8, 4.4, p),
          l = ss(2.6, 2.8, p) * (1 - ss(4.2, 5.3, p));
        r.amb = mix(0.34, AMB, u);
        r.wake = mix(0.7, 1, u);
        r.torch = mix(0.4, 1, u);
        r.boil = 1 + l * 4;
        [0.6, 1.1, 1.6].forEach((t, j) => V.ring(r, 0.47, 0.44, 50 + 130 * ss(t, t + 0.9, p), [0.5, 1, 0.9], at(p, t, 0.95)));
        if (p < 3.4) {
          r.a = p > 1.1 ? 1 : 0;
          r.v = 0.47;
          r.scale = 0.36;
          const k = ss(1.1, 2, p);
          r.dy = (1 - k) * 150;
          r.gy = 1;
          r.gc = [0.4, 1, 0.8];
          r.sil = 0.7 - 0.5 * k;
          r.eye = 1.1 * k;
        } else V.leap(r, p, 3.9, 0.5, 0.47, 0.36, 210);
        const k = at(p, 2.6, 0.3);
        if (k > 0)
          r.front.push(() => {
            const a = rp(0.47, 0.42),
              e = Math.sin(k * Math.PI),
              x = mix(a[0], VW * 0.54, e),
              y = mix(a[1], VH * 0.6, e);
            for (let i = 0; i < 3; i++)
              line(
                a[0],
                a[1],
                x,
                y,
                16 - i * 5,
                [
                  [0.3, 0.08, 0.14],
                  [0.75, 0.25, 0.35],
                  [1, 0.6, 0.65]
                ][i],
                1,
                0
              );
            dot(x, y, 15, [0.75, 0.25, 0.35], 1, 0);
          });
        r.turn = Math.sin(p * 5) * 0.05 * l;
        r.sat = 1 + 1.6 * l;
        V.waves(r, p, [2.62, 2.9, 3.2], 0.5, 0.5, 1.4 * l);
        V.flash(r, p, 2.66, [1, 0.5, 0.9], 0.5);
        if (l > 0) r.torch *= 1 + 0.4 * Math.sin(p * 9) * l;
        r.eye = Math.max(r.eye, 1.2 * (1 - ss(4.2, 5, p)) * (p > 1.6 ? 1 : 0)) || 0.12;
        if (p > 3.9 && p < 4)
          burst(
            0.5,
            0.64,
            10,
            [
              [0.6, 1, 0.8],
              [1, 0.7, 0.9]
            ],
            { up: 1, w: 130 }
          );
      }
    },
    // the white threads let go of the walls and walk to the middle of the room
    {
      len: 5.2,
      amb: 'nerves',
      cues: [
        [0.6, 'enchant_glow', 0.5],
        [1.3, 'cloth_rustle', 0.8, -0.4, 0.5],
        [1.9, 'cloth_rustle', 0.8, 0.4, 0.45],
        [2.5, 'bone_crunch', 0.7, 0, 0.6],
        [
          3.4,
          () => {
            thump(0.9);
            SND.play('creature_growl_3', 0.9, 0, 0.5);
            SND.play('dungeon_boss_appear', 0.9, 0, 0.7);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.3, 3.9, p),
          b = 0.5 + 0.5 * Math.sin(p * 7);
        r.amb = mix(0.3, AMB, u);
        r.wake = mix(0.8, 1, u);
        r.torch = mix(0.35, 1, u);
        r.lamp = 1 + 0.6 * b * (1 - u);
        V.spot(r, 0.5, 0.385, 150 + 50 * b, [0.8, 1.1, 0.6], 0.38 * (1 - ss(2.6, 3.4, p)));
        for (let j = 0; j < 14; j++) {
          const k = clamp((p - 0.5 - j * 0.08) / 1.1, 0, 1);
          if (k <= 0 || p > 3.5) continue;
          r.back.push(() => {
            const g = j * 0.449 + 0.2,
              a = rp(0.5 + Math.cos(g) * 0.46, 0.36 + Math.sin(g) * 0.3),
              z = rp(0.5, 0.58 - 0.02 * (j % 5));
            thread(a[0], a[1], mix(a[0], z[0], k), mix(a[1], z[1], k), 0, 0.8 * (1 - ss(2.9, 3.5, p)), Math.sin(p * 12 + j) * 5, [
              [0.88, 0.92, 0.84],
              [0.88, 0.92, 0.84]
            ]);
          });
        }
        V.build(r, p, 1.7, 0.09, 0.9);
        r.sil = 0.3 * (1 - u);
        r.eye = 1.6 * ss(3.2, 3.4, p) * (1 - 0.85 * ss(4, 4.8, p)) + 0.1;
        r.shake = at(p, 3.4, 0.5) * 0.6;
        V.waves(r, p, [3.4], 0.5, 0.5, 0.7);
      }
    },
    // the lamp blinks. She is closer. It blinks again
    {
      len: 5.4,
      amb: 'brew',
      cues: [
        [
          0.9,
          () => {
            SND.play('acid_hiss', 0.7);
            SND.hush('brew', 0.05);
          }
        ],
        [1.25, 'teeth_clatter', 0.5, -0.3],
        [
          2,
          () => {
            SND.play('acid_hiss', 0.7, 0, 0.9);
          }
        ],
        [2.35, 'teeth_clatter', 0.7, 0.3, 0.9],
        [3.1, () => SND.play('acid_hiss', 0.8, 0, 0.8)],
        [
          3.6,
          () => {
            SND.play('torch_ignite', 1);
            SND.play('creature_growl', 0.8, 0, 1.4);
            SND.play('dungeon_boss_appear_2', 0.9);
          }
        ]
      ],
      run(r, p) {
        const o = V.dark(r, p, 0.9, 1.25),
          o2 = V.dark(r, p, 2, 2.35),
          o3 = V.dark(r, p, 3.1, 3.6);
        r.boil = 2;
        const s = p < 1.08 ? 0 : p < 2.18 ? 1 : p < 3.35 ? 2 : 3,
          L = [null, [0.68, 0.5, 0.34], [0.35, 0.56, 0.62], [0.5, 0.65, 1]][s];
        if (!L) r.a = 0;
        else {
          r.u = L[0];
          r.v = L[1];
          r.scale = L[2];
        }
        r.sil = s === 3 ? 0.0 : 0.82;
        r.sp = s === 3 ? 1 : 0.15;
        r.eye = s === 3 ? 0.9 * (1 - ss(4.4, 5.2, p)) + 0.1 : 1.2;
        if (s < 3) {
          r.amb *= 0.6;
          r.torch *= 0.6;
        }
        V.flash(r, p, 3.6, [1, 0.8, 0.3], 0.35);
        r.shake = at(p, 3.6, 0.4) * 0.4;
        if (p > 3.6 && p < 3.75)
          burst(
            0.5,
            0.43,
            8,
            [
              [1.4, 0.9, 0.3],
              [0.7, 1.2, 0.3]
            ],
            { up: 1, w: 60, v: [120, 460] }
          );
      }
    },
    // three throats breathe in. The air goes there, and you nearly do too
    {
      len: 5.5,
      amb: 'throats',
      cues: [
        [0.5, 'dragon_breath', 0.5, -0.7, 0.8],
        [1.1, 'dragon_breath', 0.6, 0.7, 0.75],
        [1.7, 'dragon_breath', 0.8, 0, 0.65],
        [
          2.6,
          () => {
            SND.hush('throats', 0.1);
            SND.play('creature_growl', 0.9, -0.5, 0.7);
          }
        ],
        [2.9, 'creature_growl_2', 0.9, 0.5, 0.7],
        [
          3.2,
          () => {
            SND.play('creature_growl_3', 1, 0, 0.6);
            SND.play('acid_hiss', 0.9);
          }
        ],
        [
          3.8,
          () => {
            thump(1);
            SND.play('dragon_roar', 0.8, 0, 1.2);
            SND.play('dungeon_boss_appear', 0.9, 0, 0.9);
          }
        ]
      ],
      run(r, p) {
        const T3 = [
            [0.26, 0.44, 0.5],
            [0.74, 0.44, 1.1],
            [0.5, 0.44, 1.7]
          ],
          u = ss(3.6, 4.2, p),
          pull = ss(0.4, 1.8, p) * (1 - ss(2.5, 2.8, p));
        r.amb = mix(0.32, AMB, u);
        r.wake = mix(0.7, 1, u);
        r.torch = mix(0.35, 1, u);
        r.boil = 1 + pull * 2;
        r.sway += pull * 9;
        T3.forEach((e, j) => {
          V.spot(r, e[0], e[1], 130, [0.6, 1.4, 0.3], ss(e[2], e[2] + 0.3, p) * (1 - ss(3.1, 3.6, p)) * 0.42);
        });
        if (pull > 0)
          for (let i = 0; i < 3; i++) {
            const e = T3[i],
              q = rp(e[0], e[1]),
              a = rnd(6.28),
              d = rnd(160, 420),
              x = q[0] + Math.cos(a) * d,
              y = q[1] + Math.sin(a) * d;
            if (Math.random() < pull)
              ember(x, y, 0, [0.75, 0.8, 0.55], { scr: 1, vx: (q[0] - x) * 1.7, vy: (q[1] - y) * 1.7, l: 0.55, s: rnd(1, 2.4) });
          }
        V.eyes(
          r,
          p,
          [
            [0.26, 0.43],
            [0.74, 0.43],
            [0.5, 0.43, 1.4]
          ],
          [0.8, 1.6, 0.3],
          2.5,
          3.3,
          5,
          0.3
        );
        V.rise(r, p, 3.1, 3.8, [0.5, 1.3, 0.3], 0.95);
        r.sil = 0.6 * (1 - u);
        V.look(r, p, 3.2, 4.8);
        r.shake = pull * 0.2 + at(p, 3.2, 0.5) * 0.5 + at(p, 3.8, 0.6) * 0.7;
        if (p > 3.1 && p < 3.4) burst(0.5, 0.62, 5, [0.6, 1.4, 0.3], { up: 1, w: 120, v: [160, 620], s: [1.5, 4] });
      }
    },
    // ten thousand small thoughts leave the eyes of the skull and agree on something
    {
      len: 5.5,
      amb: 'nerves',
      cues: [
        [0.3, 'magic_spark', 0.5, -0.5, 1.4],
        [0.7, 'magic_spark', 0.5, 0.5, 1.6],
        [1.1, 'magic_spark', 0.6, 0, 1.8],
        [
          1.6,
          () => {
            SND.play('teeth_clatter', 0.7, -0.4, 1.4);
            SND.play('enchant_glow', 0.7);
          }
        ],
        [2.3, 'teeth_clatter', 0.8, 0.4, 1.6],
        [
          3.5,
          () => {
            SND.hush('nerves', 0.1);
            SND.play('hit_magical_3', 0.9, 0, 0.7);
            SND.play('dungeon_boss_appear_3', 1);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.5, 4.1, p),
          t = ss(0.3, 1.6, p);
        r.amb = mix(0.24, AMB, u);
        r.wake = mix(0.2 + 0.8 * t, 1, u);
        r.torch = mix(0.3, 1, u);
        r.lamp = 1 + 0.7 * Math.abs(Math.sin(p * 11)) * (1 - u) * t;
        V.spot(r, 0.5, 0.33, 110 + 130 * t, [1.1, 0.8, 1], 0.4 * t * (1 - ss(3.3, 3.7, p)));
        [
          [0.35, 0.4],
          [0.65, 0.4]
        ].forEach((e, j) => {
          V.spot(r, e[0], e[1], 100, [0.6, 1.3, 0.8], ss(1.4, 1.8, p) * (1 - ss(3.4, 3.7, p)) * 0.8);
          V.swarm(r, p, 1.5 + j * 0.06, {
            n: 15,
            gap: 0.09,
            d: 1.1,
            s: [6, 52],
            f: ['spore', 'spore1'],
            fps: 3,
            from: e,
            wide: 40,
            tall: 24,
            up: 1,
            c: [0.8, 1, 0.9],
            a: 0.75
          });
        });
        V.kindle(r, p, 3, 3.9, [1.5, 1.2, 1.5]);
        r.scale = mix(1.25, 1, ss(3, 4, p));
        r.sil = 0;
        r.dy -= 40 * (1 - ss(3, 4.4, p));
        V.waves(r, p, [3.5, 3.8], 0.5, 0.45, 1.2);
        V.flash(r, p, 3.5, [1, 0.85, 1], 0.4, 0.4);
        r.shake = at(p, 3.5, 0.5) * 0.5;
        r.sat = 1 + 0.5 * at(p, 3.5, 1.4);
      }
    },
    // one of the trees in front of the moon is not a tree
    {
      len: 5.6,
      amb: 'wind',
      cues: [
        [0.7, 'wood_splinter', 0.5, -0.4, 0.6],
        [1.5, 'wood_splinter_2', 0.7, -0.3, 0.5],
        [
          2.2,
          () => {
            SND.play('thunder_rumble', 0.8);
            SND.play('rock_crumble', 0.7);
          }
        ],
        [
          2.7,
          () => {
            thump(0.7);
            SND.play('torch_ignite', 0.8, 0, 0.6);
          }
        ],
        [3.3, () => thump(0.8)],
        [
          3.9,
          () => {
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 0.7);
            SND.play('creature_growl_3', 0.8, 0, 0.5);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.6, 4.4, p),
          g = ss(1.4, 2.3, p);
        r.amb = mix(0.32, AMB, u);
        r.wake = mix(0.8, 1, u);
        r.torch = mix(0.3, 1, u);
        if (p < 2.35) {
          r.u = 0.36;
          r.v = 0.47 + 0.01 * g;
          r.scale = mix(0.42, 0.5, g);
          r.sil = 1;
          r.sp = 0.25 + g;
          r.eye = 0.9 * ss(1.3, 1.7, p);
          r.dx = Math.sin(p * 40) * 2 * g * (1 - ss(2, 2.3, p));
        } else {
          const L = [2.7, 3.3, 3.9];
          V.walk(r, p, L, 0.48, 0.5);
          V.steps(r, p, L, 0.7);
          r.u = mix(0.36, 0.5, ss(2.4, 3.9, p));
          r.sil = 1 - u;
          r.eye = 1 - 0.85 * ss(4.4, 5.2, p);
        }
        r.shake += at(p, 1.5, 0.5) * 0.3 + at(p, 2.2, 0.6) * 0.5;
        if (p > 1.5 && p < 2.4 && Math.random() < 0.7) burst(0.36, 0.46, 2, [0.55, 0.45, 0.35], { up: 1, w: 70, v: [60, 260] });
        V.spot(r, 0.5, 0.5, 260, [1.5, 0.7, 0.2], 0.7 * at(p, 2.7, 0.5), 1);
      }
    },
    // the heart beats faster. It stops. In the silence the floor stands up
    {
      len: 6.8,
      amb: 'body',
      cues: [
        [0.4, () => SND.thud(1)],
        [1.4, () => SND.thud(1)],
        [2.2, () => SND.thud(1.2)],
        [2.8, () => SND.thud(1.3)],
        [
          3.2,
          () => {
            SND.hush('tension', 0.05);
            SND.hush('body', 0.05);
          }
        ],
        [
          4.1,
          () => {
            SND.play('rock_crumble_2', 0.8, 0, 0.7);
            SND.play('wood_splinter', 0.8, -0.4, 0.6);
          }
        ],
        [
          4.9,
          () => {
            SND.mood(1, 0.1);
            SND.thud(1.5);
            SND.play('dragon_roar', 1, 0, 0.6);
            SND.play('gong_hit', 0.7);
            SND.play('dungeon_boss_appear', 1, 0, 0.6);
          }
        ]
      ],
      run(r, p) {
        let b = 0;
        [0.4, 0.66, 1.4, 1.66, 2.2, 2.44, 2.8, 3].forEach((t) => {
          b += at(p, t, 0.34);
        });
        const h = ss(3.1, 3.3, p) * (1 - ss(4.8, 4.95, p)),
          u = ss(4.7, 5.3, p);
        r.amb = mix(0.22 + 0.16 * b, AMB, u) * (1 - 0.75 * h);
        r.lamp = (0.6 + 0.8 * b) * (1 - 0.8 * h) + u * 0.6;
        r.wake = mix(0.5 + 0.3 * b, 1, u) * (1 - h);
        r.torch = mix(0.25, 1, u);
        r.sway += b * 5;
        r.shake = b * 0.16;
        V.spot(r, 0.5, 0.37, 200 + 90 * b, [1.6, 0.4, 0.35], (0.4 + 0.6 * b) * (1 - h));
        V.waves(r, p, [0.4, 1.4, 2.2], 0.5, 0.37, 0.7);
        V.eyes(
          r,
          p,
          [
            [0.24, 0.41],
            [0.76, 0.41],
            [0.2, 0.52],
            [0.8, 0.53],
            [0.33, 0.49],
            [0.67, 0.5]
          ],
          [0.6, 1.5, 0.4],
          3.4,
          4.7,
          4,
          0.12
        );
        const k = V.rise(r, p, 3.9, 4.9, [1.2, 0.35, 0.3], 1);
        r.scale = mix(0.8, 1, k);
        r.sil = 0.9 * (1 - u);
        V.look(r, p, 4.2, 6);
        r.shake += ss(3.9, 4.8, p) * (1 - u) * 0.5 + at(p, 4.9, 0.9);
        V.flash(r, p, 4.9, [1, 0.35, 0.3], 0.5, 0.5);
        V.waves(r, p, [4.9, 5.2], 0.5, 0.45);
        if (p > 4 && p < 5 && Math.random() < 0.8)
          burst(
            rnd(0.3, 0.7),
            0.67,
            2,
            [
              [0.8, 0.25, 0.2],
              [0.4, 0.5, 0.2]
            ],
            { up: 1, w: 60, v: [80, 420], s: [1.5, 4] }
          );
      }
    }
  ];

  // ---- the body: two lungs, one heart. The heart slows down with every host you kill
  let clock = 0,
    pulse = 0,
    hold = 0,
    gx = 0,
    gy = 0;
  const HEART = [0.5, 0.87],
    grown = [],
    bump = (x, c, w) => Math.exp(-(((x - c) / w) ** 2));
  const abyss = {
    box: [-440, -250, 3300, 5867],
    h0: -620,
    R: 380,
    mx: 60,
    my: 108,
    flow: { d: [0.1, 1], v: 0.3, a: 6, fx: 0.02, fy: 0.01, gl: 0.5, c: [0.45, 1, 0.7] }
  };
  const ground = (x, y) => {
    for (let i = 0; i < 11; i++) {
      const q = GEO['c' + i],
        u = (x - q[0]) / q[2] - 0.5,
        v = (y - q[1]) / q[3] - (i === 10 ? 0.6 : 0.58);
      if ((u / 0.38) ** 2 + (v / 0.17) ** 2 < 1) return wk[i] > 0.4 ? i + 1 : 0;
    }
    return 0;
  };
  WORLD('fungal_grotto', {
    lift: { 3: 1.1, 9: 1.19 }, // his painting is dark: more light on the map
    bosses,
    places,
    way,
    rooms,
    omen,
    abyss,
    bridge: [
      null,
      'The puffball steps',
      'The shelf steps',
      'The vine steps',
      'The lily steps',
      'The white steps',
      'The compost steps',
      'The wet steps',
      'The thinking steps',
      'The bark steps',
      'The steps to the heart'
    ],
    rises: 'grow',
    rest: 'The mushrooms stay lit. Only ash and your sword are left.',
    loops: ['body', 'spores', 'brew', 'throats', 'nerves'],
    hits: [],
    bed: 'body',
    bedVol: 0.55,
    ownBeat: 1,
    go: 'Climb in',
    deeper: 'Go deeper',
    last: 'Look at the heart',
    hello: 'Drag to look around. Things grow under your finger.',
    quiet: 'The heart is quiet',
    listen: 'It is counting your steps.',
    firstLine: 'The soul falls into the heart. It skips a beat.',
    lastLine: 'It stopped for a breath.',
    sinkTo: [HEART[0], HEART[1], -520, 0.5],
    face: () => ({ x: 1210, y: 4700, z: ZH() * 0.5, h: 0 }),
    clear: [0.014, 0.016, 0.012],
    deepAmb: [0.94, 0.8, 0.8],
    deepNear: 0.56,
    deepFog: [0.075, 0.035, 0.04],
    deepMist: 0.5,
    fogC: [0.05, 0.075, 0.052],
    under: [0.16, 0.3, 0.15],
    haze: 0.5,
    mistC: [0.09, 0.085, 0.06],
    mistH: -420,
    sway: 3.2,
    lv: [0.6, 0.64, 0.56, 0.36, 0.27],
    pad: [80, 170, 80, 330],
    soulC: [0.6, 1.4, 0.7],
    touch: { c: [0.9, 1.25, 0.85], r: 330, h: 66, halo: [0.45, 1.2, 0.8], ember: [0.55, 1.3, 0.8], em: [0.05, 0.34, 0.2, 1] },
    lantern: [1.5, 0.95, 0.5],
    birth: { fx: 'grow', ms: 2300, snd: ['potion_use', 'wood_splinter', 'cloth_rustle', 'potion_use'], end: 'body_thud', dust: [0.55, 1.2, 0.7] },
    pace: 4.1,
    look: { vig: 0.64, gain: [1.01, 1.02, 0.95] },
    moth: ['own', 'moth'],
    air: [
      { n: 44, s: [0.8, 1.9], c: [0.5, 1.2, 0.7], a: 0.5, vx: 5, vy: -9, sway: 26, tw: 0.9, halo: 5 },
      { n: 5, sp: ['spore', 'spore1'], s: [16, 34], c: [0.75, 1, 0.92], a: 0.5, vx: 6, vy: -10, sway: 30, w: 0.4 }
    ],
    airIn: [{ n: 34, s: [0.8, 2.1], c: [0.55, 1.2, 0.7], a: 0.5, vx: 5, vy: -10, sway: 22, tw: 0.9, halo: 5 }],
    run: [
      [1, 3],
      [2, 2],
      [4, 2],
      [8, 4],
      [10, 2]
    ]
      .map((e) => ({ n: e[0], k: e[1], s: [16, 34], z: 25, hop: 3, idle: 'shroom0', run: ['shroom1', 'shroom', 'shroom2', 'shroom'], fps: 7 }))
      .concat(
        [
          [3, 2],
          [5, 2],
          [9, 2]
        ].map((e) => ({ n: e[0], k: e[1], s: [3, 7], z: 12, idle: 'snail', run: ['snail'] })),
        [
          [6, 4],
          [7, 3],
          [9, 3]
        ].map((e) => ({ n: e[0], k: e[1], s: [24, 60], z: 10, idle: 'beetle', run: ['beetle'], love: 1 }))
      ),
    fly: [1, 3, 5, 8, 10]
      .map((n) => ({ n, k: 3, r: [120, 280], h: [80, 220], z: 34, frames: ['spore', 'spore1'], fps: 2.2, slow: 0.22, a: 0.8, glow: [0.3, 0.8, 0.6] }))
      .concat([
        { n: 2, k: 2, r: [90, 200], h: [80, 160], z: 20, frames: ['moth'], flap: 13, slow: 0.7 },
        { n: 9, k: 3, r: [90, 220], h: [80, 180], z: 20, frames: ['moth'], flap: 13, slow: 0.7 }
      ]),
    dim: () => 1 + 0.22 * pulse,
    deepOpt: () => ({ emit: 0.34 + 0.34 * pulse }),
    tick(dt) {
      if (hold > 0) {
        pulse *= Math.pow(0.01, dt);
        return;
      }
      const per = won >= 10 ? 0.66 : mix(1.35, 2.7, won / 10);
      clock += dt;
      if (clock > per) {
        clock -= per;
        SND.thud(view === 'load' ? 0.15 : (0.14 + 0.03 * won) * (view === 'room' && RM.i !== 10 ? 0.5 : 1) + (won >= 10 ? 0.3 : 0));
      }
      pulse = bump(clock, 0.07, 0.07) + 0.6 * bump(clock, 0.33, 0.08);
    },
    deepRig: (t) => {
      const b = sin(t * 0.55),
        p = pulse;
      return [
        [0.35, 0.38, 0.12, -0.007 * b, -0.005 * b, 0, 30 * b],
        [0.65, 0.38, 0.12, 0.007 * b, -0.005 * b, 0, 30 * b],
        [0.5, 0.87, 0.1, 0, -0.004 * p, 0, 60 * p],
        [0.5, 0.74, 0.12, 0, 0.002 * p, 0, 22 * p],
        [0.5, 0.15, 0.16, 0, 0.003 * sin(t * 0.4), 0, 14 * sin(t * 0.4)],
        [0.18, 0.62, 0.14, 0.003 * sin(t * 0.3), 0, 0, 12 * b],
        [0.82, 0.62, 0.14, -0.003 * sin(t * 0.3), 0, 0, 12 * b]
      ];
    },
    deep(dt) {
      const p = deepAt(HEART[0], HEART[1] + 0.01, abyss.h0 + 160),
        k = clamp(power, 0.25, 1.5) * (0.55 + 0.8 * pulse);
      glow(p[0], p[1], 520 * p[2], [1.5, 0.3, 0.22], k * 0.5);
      glow(p[0], p[1], 210 * p[2], [1.6, 0.8, 0.4], k * 0.7);
      [
        [0.35, 0.38],
        [0.65, 0.38]
      ].forEach((e) => {
        const q = deepAt(e[0], e[1], abyss.h0 + 120);
        glow(q[0], q[1], 430 * q[2], [0.3, 0.95, 0.75], 0.2 + 0.1 * sin(T * 0.55));
      });
      for (let i = 0; i < 2; i++)
        if (Math.random() < dt * 9) {
          const a = abyss.box;
          ember(a[0] + rnd(0.2, 0.8) * a[2], a[1] + rnd(0.3, 0.95) * a[3], abyss.h0 + 80, G2[i], { vy: rnd(-60, -16), l: rnd(2, 4), s: rnd(2, 5) });
        }
    },
    // puffballs come up where the finger was, and go off when it leaves
    finger() {
      if (Math.hypot(torch.x - gx, torch.y - gy) < 34 || grown.length > 30 || view !== 'map') return;
      const n = ground(torch.x, torch.y);
      if (!n) return;
      gx = torch.x;
      gy = torch.y;
      const x = gx + rnd(-18, 18),
        y = gy + rnd(-12, 12);
      grown.push({ x, y, h: heightAt(x, y), t: 0, s: rnd(15, 34), w: rnd(0.3, 1.6), n: n - 1, pop: 0, f: rnd() < 0.5 });
    },
    people(dt) {
      grown.sort((a, b) => a.y - b.y);
      for (let i = grown.length - 1; i >= 0; i--) {
        const e = grown[i];
        e.t += dt;
        if (!ptr.on || e.t > 9) e.w -= dt;
        if (e.w < 0) {
          if (!e.pop) {
            const p = proj(e.x, e.y, e.h);
            SND.play('potion_use', 0.16, clamp((p[0] / VW - 0.5) * 1.4, -1, 1), rnd(1.6, 2.4));
            for (let k = 0; k < 7; k++)
              ember(e.x + rnd(-6, 6), e.y - e.s * 0.8, e.h, G2[k % 3], { vx: rnd(-36, 36), vy: rnd(-80, -20), l: rnd(0.7, 1.6), s: rnd(1, 2.6) });
          }
          e.pop += dt;
          if (e.pop > 1.3) grown.splice(i, 1);
        }
      }
      for (const e of grown) {
        const q = clamp(e.t / 0.5, 0, 1),
          k = 1 + 2.7 * (q - 1) ** 3 + 1.7 * (q - 1) ** 2,
          p = proj(e.x, e.y, e.h),
          c = litAt(e.x, e.y, e.h + 10, lit(e.n)),
          a = 1 - ss(0.5, 1.3, e.pop);
        shadowAt(p[0], p[1], e.s * 1.3 * p[2] * k, 0.5 * a);
        spr(own, e.pop ? 'puff1' : 'puff', p[0], p[1] + 2 * p[2], e.s * (e.pop ? 1.4 : 1) * k * p[2], {
          flip: e.f,
          a,
          c: [c[0] + 0.1, c[1] + 0.3, c[2] + 0.2]
        });
        if (!e.pop) glow(p[0], p[1] - e.s * 0.5 * p[2], e.s * 1.7 * p[2], [0.4, 1.1, 0.7], 0.3 * k);
      }
    },
    stir() {
      SND.play('dragon_breath', 0.3, 0, 0.45);
      tween(2600, (k) => {
        shake = 0.16 * Math.sin(k * Math.PI);
      });
      for (let i = 0; i < 46; i++)
        ember(cam.x + (rnd(-0.7, 0.7) * VW) / cam.z, cam.y + (VH / cam.z) * rnd(-0.2, 0.6), cam.h + rnd(-60, 60), G2[i % 3], {
          vx: rnd(-20, 20),
          vy: rnd(-190, -70),
          l: rnd(1.2, 2.8),
          s: rnd(1, 3)
        });
    },
    async tribute(w, i, last) {
      await tribute(w, i, last);
      hold = 1;
      await w(pause(last ? 900 : 260));
      hold = 0;
      clock = 0;
    },
    async finale(w) {
      hold = 1;
      SND.breath(0);
      SND.hush('body', 0.1);
      await w(fly({ x: 1210, y: 4720, z: ZH() * 0.56, h: 0 }, 2400));
      await w(pause(1500));
      say('Then it noticed you.', 4400);
      hold = 0;
      clock = 0;
      SND.breath(1, 0.6);
      SND.place('body', 0.6);
      SND.thud(1.6);
      SND.play('dragon_roar', 0.9, 0, 0.5);
      tween(2600, (k) => {
        shake = 0.55 * (1 - k);
      });
      dust(50, [0.7, 0.35, 0.3]);
      await w(pause(2600));
      await w(fly(whole(), 3600));
      await w(pause(1200));
    }
  });
})();
