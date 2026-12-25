// Training Camp: tents and duckboards on the back of something that sleeps in a black swamp. The way climbs its spine to the skull.
(() => {
  const CALM = { d: [1, 0.3], v: 0.3, a: 3, fx: 0.13, fy: 0.06, gl: 0.3, c: [0.5, 0.62, 0.5] };
  const bosses = [
    {
      place: 'The Dummy Yard',
      lore: 'Nobody remembers who made the eleventh dummy. There were only ten posts.',
      eye: [1.3, 0.75, 0.15],
      glow: 0.6,
      rig: RIG([
        [0.45, 0.2, 0.15, 0.008, 0.005, 0.08, 0.9],
        [0.16, 0.28, 0.13, 0.012, 0.014, 0.14, 1.3, 1],
        [0.83, 0.3, 0.16, 0.01, 0.012, 0.09, 1.1, 2],
        [0.5, 0.5, 0.2, 0, 0.006, 0, 0.9, 0.4],
        [0.28, 0.88, 0.09, 0, 0.01, 0.06, 1.6, 0, 1],
        [0.8, 0.86, 0.09, 0, 0.01, 0.06, 1.6, 1.6, 1]
      ])
    },
    {
      place: 'The Scrap Smithy',
      lore: 'The smith threw away one armour a day. One night the heap asked for more.',
      eye: [1.3, 0.5, 0.12],
      rig: RIG([
        [0.61, 0.17, 0.1, 0.006, 0.004, 0.06, 0.8],
        [0.3, 0.18, 0.16, 0.004, 0.008, 0.02, 1, 0.5],
        [0.15, 0.68, 0.15, 0.01, 0.01, 0.05, 1, 1.2],
        [0.83, 0.7, 0.18, 0.01, 0.012, 0.06, 0.8, 2],
        [0.5, 0.36, 0.2, 0, 0.007, 0, 1]
      ])
    },
    {
      place: 'The Old Cellar',
      lore: 'They kept the supplies here. Now something keeps the men who came for them.',
      eye: [0.35, 1.4, 0.3],
      glow: 0.3,
      rig: RIG([
        [0.65, 0.3, 0.22, 0.004, 0.014, 0.02, 1.4],
        [0.42, 0.58, 0.12, 0.008, 0.006, 0.08, 1.1, 1],
        [0.07, 0.8, 0.1, 0.012, 0.02, 0.1, 2.3, 0, 1],
        [0.2, 0.5, 0.1, 0.01, 0.016, 0.08, 1.9, 1, 1],
        [0.93, 0.76, 0.1, 0.012, 0.02, 0.1, 2.1, 2, 1],
        [0.85, 0.42, 0.1, 0.008, 0.012, 0.06, 1.7, 3],
        [0.38, 0.73, 0.07, 0.01, 0, 0.14, 2.8],
        [0.68, 0.85, 0.1, 0.008, 0.018, 0.08, 2.5, 2.4, 1]
      ])
    },
    {
      place: 'The Fallen Row',
      lore: 'The first fighters lie here. The camp needed a guard and did not ask them twice.',
      eye: [1.4, 0.6, 0.2],
      rig: RIG([
        [0.58, 0.25, 0.14, 0.007, 0.006, 0.07, 1],
        [0.2, 0.25, 0.16, 0.018, 0.012, 0.1, 1.4, 1],
        [0.15, 0.62, 0.13, 0.01, 0.012, 0.07, 0.9, 2],
        [0.52, 0.82, 0.12, 0.012, 0.01, 0.04, 0.9, 2],
        [0.8, 0.45, 0.16, 0.008, 0.01, 0.04, 0.8, 0.6]
      ])
    },
    {
      place: 'The Burnt Kitchen',
      lore: 'Dinner was late once. Since then the cook’s fire has had its own opinion.',
      eye: [1.5, 0.7, 0.15],
      flame: 1,
      glow: 0.5,
      fire: [1.3, 0.9, 0.6],
      float: 0.5,
      rig: RIG([
        [0.42, 0.38, 0.13, 0.008, 0.01, 0.1, 1.7],
        [0.15, 0.4, 0.1, 0.016, 0.02, 0.12, 2, 1],
        [0.37, 0.1, 0.1, 0.02, 0.016, 0.2, 1.7, 2],
        [0.65, 0.16, 0.11, 0.02, 0.02, 0.2, 1.9, 3],
        [0.84, 0.36, 0.17, 0.016, 0.03, 0.14, 3.1, 0.5],
        [0.86, 0.68, 0.13, 0.024, 0.012, 0.16, 2.2, 1]
      ])
    },
    {
      place: 'The Crow Field',
      lore: 'He was hung up to scare the crows. They stayed to watch him practise.',
      eye: [1.4, 0.9, 0.3],
      float: 0.7,
      rig: RIG([
        [0.45, 0.16, 0.15, 0.01, 0.006, 0.08, 0.9],
        [0.1, 0.28, 0.14, 0.01, 0.012, 0.06, 1.2, 1],
        [0.86, 0.18, 0.14, 0.016, 0.02, 0.14, 1.4, 2],
        [0.14, 0.6, 0.14, 0.024, 0.01, 0.1, 1.3, 0.7],
        [0.86, 0.6, 0.14, 0.024, 0.01, 0.1, 1.3, 2.2],
        [0.5, 0.88, 0.12, 0.012, 0.008, 0.04, 0.8, 1]
      ])
    },
    {
      place: 'The Blind House',
      lore: 'Every new fighter had to cross this house without a light. Somebody still counts them.',
      eye: [1.3, 1.3, 1.6],
      rig: RIG([
        [0.63, 0.14, 0.1, 0.01, 0.008, 0.1, 1],
        [0.17, 0.5, 0.16, 0.014, 0.014, 0.08, 0.8, 1],
        [0.86, 0.62, 0.16, 0.016, 0.014, 0.1, 0.9, 2],
        [0.3, 0.92, 0.2, 0.024, 0, 0.05, 1.1],
        [0.62, 0.92, 0.18, 0.024, 0, 0.05, 1.3, 2],
        [0.45, 0.3, 0.18, 0, 0.012, 0, 1, 0.5]
      ])
    },
    {
      place: 'The Old Gate',
      lore: 'The order was to hold the gate until morning. Nobody has told him about the mornings.',
      eye: [1.3, 0.7, 0.25],
      glow: 0.22,
      rig: RIG([
        [0.42, 0.23, 0.1, 0.005, 0.004, 0.05, 0.8],
        [0.72, 0.5, 0.25, 0.006, 0.008, 0.02, 0.7, 1],
        [0.4, 0.7, 0.13, 0.012, 0.012, 0.09, 0.9, 2],
        [0.2, 0.3, 0.15, 0, 0.007, 0, 0.8, 0.4]
      ])
    },
    {
      place: 'The Sick Tent',
      lore: 'The healers left in one night. They took the medicine and left the patient.',
      eye: [0.6, 1.2, 0.3],
      rig: RIG([
        [0.47, 0.15, 0.13, 0.01, 0.006, 0.08, 0.8],
        [0.86, 0.22, 0.14, 0.014, 0.018, 0.12, 1.1, 1],
        [0.14, 0.6, 0.18, 0.008, 0.012, 0.04, 0.7, 2],
        [0.5, 0.5, 0.2, 0.004, 0.012, 0, 1.2, 0.5]
      ])
    },
    {
      place: 'The First Arena',
      lore: 'They built the ring between its teeth. The Warden says it was the only level ground.',
      eye: [1.4, 0.5, 0.2],
      rig: RIG([
        [0.49, 0.18, 0.11, 0.005, 0.005, 0.05, 0.9],
        [0.18, 0.4, 0.18, 0.016, 0.01, 0.05, 1.1, 1],
        [0.88, 0.45, 0.18, 0.02, 0.012, 0.06, 1.2, 2],
        [0.52, 0.76, 0.15, 0.008, 0.008, 0.03, 0.8, 0.4],
        [0.84, 0.82, 0.14, 0.014, 0.006, 0.08, 1.3, 2],
        [0.5, 0.4, 0.18, 0, 0.006, 0, 0.9]
      ])
    }
  ];
  const D = [1, 0.92, 0.74];
  const places = [
    { day: [0.9, 0.88, 0.78], view: [0.5, 0.5], title: [0.5, 0.3], flow: CALM },
    { foot: [0.52, 0.55], size: 222, day: D, flow: CALM },
    { foot: [0.5, 0.56], size: 234, day: [1.02, 0.88, 0.72], flow: CALM, more: [[0.4, 0.3, 0.6, 210, [1.4, 0.62, 0.22], 0.7, 0.5]] },
    { foot: [0.5, 0.54], size: 226, day: [0.86, 0.9, 0.84], flow: CALM, mist: 0.4 },
    { foot: [0.47, 0.63], size: 222, day: [0.72, 0.82, 1.06], flow: CALM, mist: 0.55, more: [[0.52, 0.2, 0.9, 420, [0.5, 0.66, 1.15], 0.95, 0.1]] },
    { foot: [0.45, 0.58], size: 214, day: [1.04, 0.88, 0.7], flow: CALM },
    {
      foot: [0.44, 0.53],
      loot: { gem: [0.72, 0.62] }, // a fence stands where it would lie
      size: 226,
      day: [0.94, 0.82, 1.06],
      flow: CALM,
      mist: 0.4,
      more: [
        [0.26, 0.57, 0.5, 190, [0.85, 0.5, 1.4], 0.9, 0.4],
        [0.6, 0.2, 0.9, 360, [0.62, 0.4, 1], 0.7, 0.15]
      ]
    },
    { foot: [0.52, 0.66], size: 230, day: [0.7, 0.77, 0.94], flow: CALM, mist: 0.5 },
    { foot: [0.5, 0.59], size: 236, day: [0.96, 0.9, 0.8], flow: CALM },
    { foot: [0.52, 0.55], size: 236, day: [0.86, 1, 0.72], flow: CALM, mist: 0.5, more: [[0.55, 0.2, 0.6, 260, [0.66, 1.1, 0.32], 0.9, 0.4]] },
    {
      foot: [0.5, 0.595],
      size: 300,
      day: [1.04, 0.84, 0.76],
      flow: CALM,
      mist: 0.25,
      more: [[0.55, 0.4, 0.5, 420, [1.3, 0.5, 0.26], 0.8, 0.4]],
      opt: () => ({ rig: skull() })
    }
  ];
  const way = [
    {
      in: [
        [0.2, 0.68],
        [0.32, 0.58]
      ],
      s: [0.5, 0.55],
      out: [
        [0.62, 0.45],
        [0.78, 0.38],
        [0.92, 0.36]
      ]
    },
    {
      in: [
        [0.17, 0.77],
        [0.2, 0.68],
        [0.25, 0.6]
      ],
      s: [0.34, 0.57],
      out: [
        [0.6, 0.47],
        [0.7, 0.4],
        [0.79, 0.34],
        [0.9, 0.29]
      ]
    },
    {
      in: [
        [0.13, 0.87],
        [0.2, 0.79],
        [0.28, 0.72],
        [0.35, 0.64]
      ],
      s: [0.305, 0.6],
      out: [
        [0.26, 0.51],
        [0.18, 0.48],
        [0.1, 0.47]
      ]
    },
    {
      in: [
        [0.9, 0.44],
        [0.82, 0.45],
        [0.75, 0.53]
      ],
      s: [0.68, 0.57],
      out: [
        [0.5, 0.66],
        [0.36, 0.7],
        [0.28, 0.75],
        [0.2, 0.8]
      ]
    },
    {
      in: [
        [0.9, 0.76],
        [0.8, 0.7],
        [0.7, 0.66]
      ],
      s: [0.65, 0.6],
      out: [
        [0.74, 0.48],
        [0.82, 0.41],
        [0.9, 0.36]
      ]
    },
    {
      in: [
        [0.12, 0.83],
        [0.19, 0.76],
        [0.27, 0.69]
      ],
      s: [0.3, 0.61],
      out: [
        [0.5, 0.67],
        [0.66, 0.56],
        [0.8, 0.6],
        [0.94, 0.63]
      ]
    },
    {
      in: [
        [0.05, 0.53],
        [0.16, 0.54],
        [0.24, 0.52]
      ],
      s: [0.3, 0.53],
      out: [
        [0.41, 0.42],
        [0.42, 0.33],
        [0.47, 0.24]
      ]
    },
    {
      in: [
        [0.37, 0.86],
        [0.39, 0.78]
      ],
      s: [0.36, 0.7],
      out: [
        [0.33, 0.56],
        [0.25, 0.45],
        [0.16, 0.38],
        [0.07, 0.34]
      ]
    },
    {
      in: [
        [0.93, 0.53],
        [0.83, 0.55],
        [0.74, 0.58]
      ],
      s: [0.68, 0.61],
      out: [
        [0.5, 0.5],
        [0.36, 0.43],
        [0.3, 0.36],
        [0.25, 0.3],
        [0.108, 0.3375]
      ]
    },
    {
      in: [
        [0.84, 0.82],
        [0.77, 0.74],
        [0.7, 0.66]
      ],
      s: [0.67, 0.59],
      out: [
        [0.74, 0.46],
        [0.82, 0.37],
        [0.9, 0.31]
      ]
    },
    {
      in: [
        [0.15, 0.86],
        [0.22, 0.78],
        [0.28, 0.7]
      ],
      s: [0.33, 0.62],
      out: []
    }
  ];
  const rooms = [
    null,
    {
      foot: [0.5, 0.665],
      size: 384,
      day: D,
      rim: [1.15, 0.7, 0.28],
      torch: [1.3, 0.85, 0.45],
      more: [[0.5, 0.4, 0.2, 480, [1.3, 0.75, 0.3], 0.9, 0.6]],
      mist: 0.15
    },
    {
      foot: [0.5, 0.665],
      size: 404,
      day: [1.02, 0.88, 0.72],
      rim: [1.25, 0.56, 0.22],
      torch: [1.25, 0.8, 0.45],
      more: [[0.54, 0.35, 0.2, 380, [1.4, 0.65, 0.25], 0.9, 0.5]],
      mist: 0.15
    },
    {
      foot: [0.5, 0.64],
      size: 392,
      day: [0.88, 0.92, 0.86],
      rim: [0.6, 1.05, 0.75],
      torch: [1.1, 0.9, 0.6],
      more: [
        [0.5, 0.16, 0.2, 460, [0.6, 0.78, 0.95], 1.05, 0.1],
        [0.5, 0.39, 0.1, 300, [0.35, 0.55, 0.5], 0.7, 0.3]
      ],
      mist: 0.35
    },
    {
      foot: [0.5, 0.63],
      size: 392,
      day: [0.72, 0.82, 1.08],
      rim: [0.6, 0.85, 1.35],
      torch: [0.95, 0.88, 0.8],
      more: [[0.5, 0.31, 0.05, 620, [0.62, 0.8, 1.25], 1.35, 0.1]],
      mist: 0.7
    },
    {
      foot: [0.5, 0.68],
      size: 384,
      day: [1.04, 0.88, 0.7],
      rim: [1.35, 0.6, 0.18],
      torch: [1.25, 0.8, 0.45],
      more: [[0.5, 0.5, 0.3, 420, [1.4, 0.7, 0.25], 1, 0.7]],
      mist: 0.15
    },
    {
      foot: [0.46, 0.635],
      size: 392,
      day: [0.94, 0.84, 1.06],
      rim: [1, 0.55, 1.5],
      torch: [1.1, 0.85, 0.7],
      more: [
        [0.5, 0.36, 0.05, 640, [0.85, 0.5, 1.3], 1.15, 0.3],
        [0.43, 0.46, 0.4, 230, [0.9, 0.5, 1.5], 1, 0.5]
      ],
      mist: 0.35,
      burnC: [2, 0.8, 2.4]
    },
    {
      foot: [0.5, 0.69],
      size: 400,
      day: [0.72, 0.78, 0.94],
      rim: [0.8, 0.9, 1.15],
      torch: [0.8, 0.82, 0.95],
      more: [[0.5, 0.48, 0.05, 640, [0.8, 0.9, 1.05], 1.5, 0.15]],
      mist: 0.55
    },
    {
      foot: [0.5, 0.69],
      size: 404,
      day: [0.96, 0.9, 0.8],
      rim: [1.2, 0.72, 0.3],
      torch: [1.2, 0.82, 0.5],
      more: [[0.5, 0.5, 0.3, 380, [1.4, 0.75, 0.3], 1, 0.5]],
      mist: 0.25
    },
    {
      foot: [0.5, 0.665],
      size: 404,
      day: [0.88, 1, 0.72],
      rim: [0.75, 1.2, 0.35],
      torch: [1.05, 0.95, 0.55],
      more: [[0.5, 0.42, 0.2, 480, [0.8, 1.15, 0.36], 1.15, 0.4]],
      mist: 0.5
    },
    {
      foot: [0.5, 0.655],
      size: 410,
      day: [1.04, 0.84, 0.76],
      rim: [1.35, 0.48, 0.24],
      torch: [1.2, 0.78, 0.5],
      more: [[0.5, 0.42, 0.15, 480, [1.3, 0.5, 0.26], 1, 0.4]],
      mist: 0.25
    }
  ];
  rooms.forEach((r) => {
    if (r) r.flow = { d: [0.1, -1], v: 0.5, a: 3, fx: 0.2, fy: 0.12, gl: 0.3, c: [0.7, 0.8, 0.6] };
  });
  rooms[9].flow = { d: [0, -1], v: 0.5, a: 4, fx: 0.3, fy: 0.2, gl: 0.9, c: [0.75, 1.1, 0.3], e: 1 };
  const G = [0.35, 1.3, 0.3];
  const omen = [
    null,
    // one of the dummies is a little closer every time the light goes out
    {
      len: 4.6,
      amb: 'creak',
      cues: [
        [
          1,
          () => {
            SND.hush('creak', 0.05);
            SND.play('torch_ignite', 0.5, 0, 0.5);
          }
        ],
        [1.35, 'cloth_rustle', 0.8, 0, 0.7],
        [2.1, 'torch_ignite', 0.5, 0, 0.5],
        [2.45, 'cloth_rustle', 1, 0, 0.6],
        [3.15, 'torch_ignite', 0.6, 0, 0.5],
        [
          3.5,
          () => {
            thump(0.8);
            SND.play('dungeon_boss_appear', 0.9);
            SND.play('wood_splinter', 0.8);
          }
        ]
      ],
      run(r, p) {
        const far = p < 1.2 ? 0 : p < 2.3 ? 1 : p < 3.45 ? 2 : 3;
        r.amb = 0.5;
        [
          [1, 1.35],
          [2.1, 2.45],
          [3.15, 3.5]
        ].forEach((e) => V.dark(r, p, e[0], e[1], 0.08));
        if (far < 3) {
          r.u = [0.56, 0.45, 0.5][far];
          r.v = [0.5, 0.56, 0.62][far];
          r.scale = [0.3, 0.5, 0.86][far];
          r.sp = far === 2 ? 0.15 : 0;
          r.eye = far === 2 ? 1.5 * ss(2.7, 2.9, p) : 0.05;
          r.sil = [0.35, 0.3, 0.55][far];
        } else {
          r.amb = mix(0.5, AMB, ss(3.5, 4, p));
          r.scale = 1.24 - 0.24 * ss(3.5, 3.95, p);
          r.sp = 2 - ss(3.6, 4.4, p);
          V.flash(r, p, 3.5, [1, 0.75, 0.35], 0.5);
          r.shake = at(p, 3.5, 0.5) * 0.9;
          V.look(r, p, 3.4, 3.9);
        }
      }
    },
    // the scrap heap puts itself together
    {
      len: 5,
      amb: 'forgefire',
      cues: [
        [0.4, 'chain_rattle', 0.6, -0.4],
        [0.8, 'armor_clink', 0.7, 0.5, 0.8],
        [1.2, 'armor_clink_2', 0.8, -0.5, 0.8],
        [1.6, 'chain_rattle', 0.7, 0.3, 0.8],
        [2, 'armor_clink', 0.9, 0, 0.65],
        [2.4, 'armor_clink_2', 1, -0.2, 0.6],
        [2.8, 'anvil_strike', 0.7],
        [
          3.3,
          () => {
            SND.play('dragon_breath', 0.5, 0, 1.2);
            SND.play('creature_growl_3', 1, 0, 0.7);
          }
        ],
        [
          3.75,
          () => {
            thump(1);
            SND.play('anvil_strike', 1, 0, 0.7);
          }
        ]
      ],
      run(r, p) {
        V.build(r, p, 0.4, 0.15, 1.15);
        const u = ss(3.2, 3.7, p);
        r.amb = mix(0.34, AMB, u);
        r.wake = mix(0.5, 1, u);
        r.torch = mix(0.5, 1, u);
        r.sil = mix(0.35, 0, u);
        V.look(r, p, 3.2, 4);
        r.scale = p < 3.75 ? 1 : 1.14 - 0.14 * ss(3.75, 4.2, p);
        r.dy = p > 3.45 && p < 3.75 ? -34 * Math.sin(((p - 3.45) / 0.3) * Math.PI) : 0;
        r.shake = (p < 3 ? 0.12 * ss(0.3, 1, p) : 0) + at(p, 3.75, 0.7) * 1.05;
        if (p > 3.75 && p < 3.85)
          burst(
            0.5,
            0.69,
            10,
            [
              [1, 0.6, 0.2],
              [0.7, 0.5, 0.35]
            ],
            { up: 1 }
          );
      }
    },
    // green eyes, a river of small spiders, then the mother on a thread
    {
      len: 5,
      amb: 'skitter',
      cues: [
        [1.4, 'teeth_clatter', 0.6],
        [
          2.9,
          () => {
            SND.hush('skitter', 0.05);
            SND.hush('tension', 0.1);
          }
        ],
        [3.3, 'armor_clink_2', 0.7, 0, 1.6],
        [
          3.75,
          () => {
            SND.mood(1, 0.2);
            thump(0.9);
            SND.play('dungeon_boss_appear_2', 1, 0, 1.1);
            SND.play('acid_hiss', 0.7);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.7, 4.1, p);
        r.amb = mix(0.14, AMB, u);
        r.wake = mix(0.2, 1, u);
        r.torch = mix(0.3, 1, u);
        r.sil = 1 - u;
        V.eyes(
          r,
          p,
          [
            [0.2, 0.3],
            [0.3, 0.24],
            [0.74, 0.27],
            [0.84, 0.33],
            [0.16, 0.43],
            [0.88, 0.44],
            [0.36, 0.36],
            [0.64, 0.35],
            [0.26, 0.52, 1.4],
            [0.78, 0.55, 1.4]
          ],
          G,
          0.3,
          3.2,
          3
        );
        V.swarm(r, p, 0.9, {
          n: 46,
          gap: 0.035,
          d: 1.25,
          f: ['spider'],
          s: [5, 74],
          wide: 150,
          tall: 60,
          from: [0.5, 0.42],
          c: [0.75, 0.95, 0.7],
          fps: 1
        });
        V.drop(r, p, 3.75, 0.55, 760, 30);
        V.look(r, p, 3.3, 4.2, 1.6);
        if (p > 3.2)
          r.back.push(() => {
            const q = RM.at;
            line(q[0] + 30, 0, q[0] + 30, q[1] - q[2] * 0.9, 3, [0.85, 0.92, 0.85], 1 - ss(3.9, 4.5, p), 0);
          });
      },
      stay(r) {
        for (let j = 0; j < 3; j++)
          r.front.push(() => {
            const l = VH * (0.16 + 0.1 * j + 0.04 * Math.sin(T * 0.5 + j * 2)),
              x = VW * [0.12, 0.86, 0.7][j];
            line(x, 0, x, l, 1.2, [0.7, 0.78, 0.7], 0.5, 0);
            spr(life, 'spider', x, l, 26, { mid: 1, r: Math.sin(T * 2 + j) * 0.2, c: [0.3, 0.36, 0.3] });
          });
      }
    },
    // the grave opens under the moon
    {
      len: 5,
      amb: 'gale',
      cues: [
        [0.5, 'rock_crumble', 0.5],
        [1.1, 'bone_crunch', 0.7, 0, 0.9],
        [1.7, 'debris_settle', 0.7],
        [2.1, 'bone_crunch', 0.8, -0.4],
        [2.5, 'bone_crunch', 0.9, 0.4, 0.9],
        [2.9, 'teeth_clatter', 0.8],
        [
          3.4,
          () => {
            SND.play('swing_whoosh', 1, 0, 0.8);
            SND.play('creature_growl', 0.8, 0, 0.9);
          }
        ],
        [
          3.7,
          () => {
            thump(0.9);
            SND.play('dungeon_boss_appear', 0.9);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.5, 3.9, p);
        r.amb = mix(0.22, AMB, u);
        r.wake = mix(0.4, 1, u);
        r.torch = mix(0.2, 1, u);
        r.sil = 1 - 0.9 * ss(2.8, 3.8, p);
        r.mist = 0.9;
        [
          [0.44, 0.635],
          [0.56, 0.64],
          [0.38, 0.66],
          [0.62, 0.665]
        ].forEach((q, j) => {
          const k = ss(1 + j * 0.22, 1.6 + j * 0.22, p) * (1 - ss(2.7, 3, p));
          if (k > 0)
            r[j > 1 ? 'front' : 'back'].push(() => {
              const s = rp(q[0], q[1]);
              spr(life, 'hand', s[0], s[1] + 4, 74 * k * RM.q.k, { c: [0.7, 0.72, 0.66], cut: 1, r: Math.sin(T * 5 + j * 2) * 0.14, flip: j % 2 });
            });
        });
        V.rise(r, p, 2.2, 3.5, [0.35, 0.5, 0.8], 0.95);
        V.look(r, p, 2.9, 4);
        r.shake = (p > 0.4 && p < 3.4 ? 0.16 : 0) + at(p, 3.7, 0.5) * 0.8;
        r.scale = 1.1 - 0.1 * ss(3.7, 4.1, p);
        if (p > 0.5 && p < 3.4 && Math.random() < 0.5) burst(0.5, 0.635, 1, [0.5, 0.42, 0.32], { up: 1, w: 90, v: [60, 260] });
      }
    },
    // a flame with a sense of humour jumps from pot to pot
    {
      len: 5,
      amb: 'crackle',
      cues: [
        [0.3, 'torch_ignite', 0.8, -0.6, 1.4],
        [0.8, 'torch_ignite', 0.8, 0.6, 1.5],
        [1.25, 'ui_tap_heavy', 0.8, 0.6, 0.6],
        [1.3, 'torch_ignite', 0.8, -0.4, 1.6],
        [1.75, 'armor_clink_2', 0.7, -0.4, 1.4],
        [1.8, 'torch_ignite', 0.9, 0.3, 1.7],
        [
          2.4,
          () => {
            SND.hush('crackle', 0.05);
            SND.play('acid_hiss', 0.8);
          }
        ],
        [
          3.1,
          () => {
            SND.play('finale_burst', 1);
            SND.play('dragon_breath', 0.8, 0, 1.3);
            SND.play('creature_growl', 0.9, 0, 1.6);
          }
        ],
        [3.6, () => thump(0.6)]
      ],
      run(r, p) {
        const b = at(p, 3.1, 0.8);
        r.amb = p < 2.35 ? 0.34 : p < 3.1 ? 0.08 : mix(0.6, AMB, ss(3.2, 3.9, p));
        r.wake = p < 2.35 ? 0.7 : p < 3.1 ? 0.18 : 1;
        r.lamp = 1 + b;
        r.boil = 1 + b * 3;
        r.torch = p < 3.1 ? 0.3 : 1;
        V.orb(
          r,
          p,
          [
            [0.3, 0.12, 0.28],
            [0.8, 0.86, 0.27],
            [1.3, 0.1, 0.49],
            [1.8, 0.9, 0.5],
            [2.35, 0.5, 0.42]
          ],
          [1.3, 0.62, 0.16],
          1.1,
          90
        );
        const f = clamp((p - 3.1) / 0.5, 0, 1);
        r.a = p > 3.1 ? 1 : 0;
        r.v = mix(0.5, 0.68, f);
        r.dy = -330 * Math.sin(f * Math.PI) * (1 - f * 0.2);
        r.scale = mix(0.4, 1, f);
        r.burn = 1 - ss(3.1, 3.7, p);
        V.flash(r, p, 3.1, [1, 0.6, 0.2], 0.75, 0.35);
        V.waves(r, p, [3.1], 0.5, 0.45);
        r.shake = b * 0.9;
        V.look(r, p, 3.1, 4.2);
        if (p > 3.1 && p < 3.25)
          burst(
            0.5,
            0.43,
            16,
            [
              [1, 0.6, 0.2],
              [1, 0.8, 0.3]
            ],
            { v: [200, 700] }
          );
      }
    },
    // he hangs on his post until the lightning looks away
    {
      len: 5.2,
      amb: 'crows',
      cues: [
        [
          0.9,
          () => {
            SND.play('thunder_rumble_2', 1);
          }
        ],
        [
          2,
          () => {
            SND.play('thunder_rumble_3', 1);
            SND.hush('crows', 0.1);
          }
        ],
        [
          2.9,
          () => {
            SND.play('thunder_rumble', 1);
            SND.play('bolt_zap', 0.8);
            SND.hush('tension', 0.05);
          }
        ],
        [
          3.7,
          () => {
            SND.mood(1, 0.2);
            SND.play('dungeon_boss_appear_2', 1);
            SND.play('caw', 1);
            SND.play('magic_spark', 0.8);
          }
        ]
      ],
      run(r, p) {
        const L = at(p, 0.9, 0.5) + at(p, 2, 0.5) + at(p, 2.9, 0.4) + at(p, 3.7, 0.5),
          on = p > 3.65;
        r.amb = on ? mix(0.5, AMB, ss(3.7, 4.2, p)) : 0.13 + L * 0.5;
        r.wake = on ? 1 : 0.25;
        r.torch = on ? 1 : 0.2;
        r.a = on ? 1 : 0;
        [
          [0.9, 0.5],
          [2, 0.5],
          [2.9, 0.4],
          [3.7, 0.4]
        ].forEach((e) => V.flash(r, p, e[0], [0.8, 0.65, 1], 0.45, e[1]));
        if (p < 2.55)
          V.copy(r, 0.5, 0.485, 0.46, { sil: 1 - 0.55 * L, eye: p > 1.9 ? 1.2 : 0.1, dy: 0, sp: 0, rim: 0.4 + L, light: [0.5, 0.42, 0.6] });
        V.bolt(r, p, 2.9, VW * 0.2, 0, VW * 0.5, VH * 0.5, [0.7, 0.5, 1.3], 0.3, 4);
        V.bolt(r, p, 3.7, VW * 0.84, 0, VW * 0.56, VH * 0.4, [0.7, 0.5, 1.3], 0.3, 4);
        V.swarm(r, p, 3.65, {
          n: 30,
          gap: 0.018,
          d: 1.05,
          f: ['crow1', 'crow2', 'crow3', 'crow2'],
          sh: 'own',
          s: [26, 190],
          up: 1,
          wide: 160,
          tall: 200,
          from: [0.46, 0.5],
          c: [0.5, 0.46, 0.6],
          fps: 13
        });
        if (on) {
          r.scale = 1.2 - 0.2 * ss(3.7, 4.2, p);
          r.shake = at(p, 3.7, 0.6) * 0.8;
        }
        V.look(r, p, 3.65, 4.5);
      }
    },
    // somebody crosses the bright door. Then the door goes out
    {
      len: 5.2,
      amb: 'chimes',
      cues: [
        [0.7, 'swing_whoosh_2', 0.3, -0.5, 0.6],
        [1.5, 'footstep_wood', 0.5, 0.5, 0.7],
        [
          2.3,
          () => {
            SND.hush('chimes', 0.3);
            SND.hush('tension', 0.2);
          }
        ],
        [2.7, 'footstep_wood_2', 0.7, 0, 0.6],
        [3.1, 'footstep_wood_3', 1, 0, 0.5],
        [
          3.6,
          () => {
            SND.mood(1, 0.1);
            SND.play('dungeon_boss_appear_2', 1, 0, 0.8);
            SND.play('creature_growl_2', 0.9, 0, 0.6);
          }
        ]
      ],
      run(r, p) {
        const out = ss(2, 2.4, p) * (1 - ss(3.6, 4.1, p));
        r.amb = mix(0.34, 0.015, out);
        r.wake = 1 - out;
        r.torch = 0.9 * (1 - out);
        if (p < 1.9) {
          [
            [0.65, 0.42, 1],
            [1.4, 0.58, -1]
          ].forEach((e) => {
            const k = (p - e[0]) / 0.42;
            if (k > 0 && k < 1) V.copy(r, mix(e[1], 1 - e[1], k), 0.6, 0.34, { sil: 1, sp: 1.5, rim: 0.2 });
          });
          r.a = 0;
        } else if (p < 3.6) {
          r.a = ss(2.6, 2.7, p);
          r.scale = p < 3.05 ? 0.5 : 0.92;
          r.v = p < 3.05 ? 0.62 : 0.69;
          r.sil = 1;
          r.rim = 0.12;
          r.eye = 2.2;
          r.dx = Math.sin(p * 30) * 2;
        } else {
          V.body(r, p, 3.65, 0.5);
          r.scale = 1.34 - 0.34 * ss(3.6, 4.2, p);
          r.shake = at(p, 3.6, 0.7) * 0.9;
          r.amb = mix(0.3, AMB, ss(3.6, 4.3, p));
          V.flash(r, p, 3.6, [0.8, 0.9, 1], 0.5);
          V.look(r, p, 3.5, 4.4);
        }
      }
    },
    // he walks in from the gate. Slowly: he has time
    {
      len: 5.2,
      amb: 'crackle',
      cues: [
        [
          0.7,
          () => {
            thump(0.45);
            SND.play('chain_rattle', 0.4);
          }
        ],
        [1.4, () => thump(0.6)],
        [
          2.1,
          () => {
            thump(0.75);
            SND.play('armor_clink', 0.6);
          }
        ],
        [2.8, () => thump(0.9)],
        [
          3.7,
          () => {
            SND.play('anvil_strike', 1, 0, 0.6);
            SND.play('dungeon_gate_close', 1);
            SND.play('dungeon_boss_appear', 0.9, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const L = [0.7, 1.4, 2.1, 2.8];
        V.walk(r, p, L, 0.52, 0.3);
        V.steps(r, p, L, 0.5);
        const u = ss(2.9, 3.7, p);
        r.amb = mix(0.2, AMB, u);
        r.wake = mix(0.45, 1, u);
        r.sil = 1 - u;
        r.torch = mix(0.25, 1, u);
        V.look(r, p, 1.4, 4.2, 1.2);
        r.shake += at(p, 3.7, 0.7) * 1.1;
        if (p > 3.4 && p < 3.7) r.dy = -20 * Math.sin(((p - 3.4) / 0.3) * Math.PI);
        V.waves(r, p, [3.7], 0.5, 0.66, 0.7);
        if (p > 3.7 && p < 3.8) burst(0.62, 0.7, 8, [1, 0.8, 0.5], { up: 1 });
      }
    },
    // something gets out of the bath
    {
      len: 5.4,
      amb: 'flies',
      cues: [
        [0.6, 'acid_hiss', 0.6],
        [1.3, 'acid_hiss', 0.7, 0, 0.8],
        [
          2.2,
          () => {
            SND.play('creature_growl_2', 0.8, 0, 0.6);
            SND.play('potion_use', 0.8, 0, 0.6);
          }
        ],
        [2.9, () => thump(0.5)],
        [3.4, () => thump(0.7)],
        [
          3.9,
          () => {
            thump(1);
            SND.play('creature_growl_3', 1, 0, 0.6);
            SND.play('dungeon_boss_appear_2', 0.8, 0, 0.7);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.7, 4.3, p);
        r.amb = mix(0.36, AMB, u);
        r.wake = mix(0.7, 1, u);
        r.torch = mix(0.4, 1, u);
        r.boil = 2;
        if (p < 2.5) {
          const k = V.rise(r, p, 0.9, 2.4, [0.5, 1, 0.2], 0.5);
          r.v = 0.475;
          r.scale = 0.46;
          r.dy *= 0.8;
          r.sil = 0.75;
          if (p > 0.9 && Math.random() < 0.8) burst(0.5, 0.44, 1, [0.6, 1, 0.25], { up: 1, w: 26, v: [40, 220], g: 260 });
          if (k > 0.5) r.eye = 0.8;
        } else {
          const L = [2.9, 3.4, 3.9];
          V.walk(r, p, L, 0.5, 0.46);
          V.steps(r, p, L, 0.5);
          r.sil = 0.75 * (1 - u);
          r.eye = 0.8 * (1 - 0.8 * u) + 0.1;
          r.dx += Math.sin(p * 2.6) * 14 * (1 - u);
        }
        r.shake += at(p, 3.9, 0.6) * 0.6;
        if (p > 3.9 && p < 4) burst(0.5, 0.68, 8, [0.6, 1, 0.25], { up: 1 });
      },
      stay(r) {
        fliesOver(r);
      }
    },
    // the drums, the torches, the crowd that is not there, and the man himself
    {
      len: 6.2,
      amb: 'crowd',
      cues: [
        [0.3, 'war_drums', 1],
        [1.5, 'war_drums', 1],
        [2.7, 'war_drums_2', 1],
        [
          3.6,
          () => {
            SND.hush('crowd', 0.1);
            SND.hush('tension', 0.1);
          }
        ],
        [
          4.2,
          () => {
            SND.mood(1, 0.1);
            SND.play('swing_whoosh', 1, 0, 0.6);
          }
        ],
        [
          4.5,
          () => {
            thump(1);
            SND.play('crowd_roar', 1);
            SND.play('gong_hit', 0.8);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
          }
        ],
        [5.2, 'crowd_roar_2', 0.8]
      ],
      run(r, p) {
        const b = at(p, 0.3, 0.5) + at(p, 1.5, 0.5) + at(p, 2.7, 0.6);
        r.wake = ss(0.3, 0.45, p) * 0.3 + ss(1.5, 1.65, p) * 0.35 + ss(2.7, 2.85, p) * 0.4;
        r.lamp = 1 + b * 0.7;
        const hush = ss(3.5, 3.8, p) * (1 - ss(4.45, 4.6, p));
        r.wake *= 1 - 0.8 * hush;
        r.amb = p < 4.45 ? (0.1 + 0.12 * r.wake + b * 0.08) * (1 - 0.6 * hush) : AMB;
        r.torch = p < 4.45 ? 0.15 : 1;
        V.drop(r, p, 4.5, 0.34, 900, 0);
        r.shake += b * 0.28;
        V.body(r, p, 4.5, 0.35);
        V.look(r, p, 4.4, 5.6, 1.6);
        V.flash(r, p, 4.5, [1, 0.6, 0.35], 0.6);
        V.waves(r, p, [4.5, 4.7], 0.5, 0.66);
        if (p > 4.5 && p < 4.62) burst(0.5, 0.665, 14, [0.8, 0.45, 0.32], { up: 1, w: 120, v: [160, 520] });
      }
    }
  ];
  function fliesOver(r) {
    r.front.push(() => {
      for (let j = 0; j < 14; j++) {
        const a = T * (2 + nz(j) * 2) + j * 2.4,
          q = RM.at;
        dot(
          q[0] + Math.cos(a) * q[2] * (0.2 + 0.2 * nz(T * 0.6 + j)),
          q[1] - q[2] * (0.75 - 0.2 * nz(T * 0.5 + j * 3)) + Math.sin(a * 1.7) * 20,
          1.5,
          [0.05, 0.05, 0.03],
          0.9,
          0
        );
      }
    });
  }
  // ---- the beast. It breathes about four times a minute
  let up = 0,
    jaw = 0,
    snakeT = 5,
    snake = null;
  const breath = () => sin(T * 0.42);
  const skull = () => [
    [0.55, 0.2, 0.26, 0, -0.012 * up - 0.02 * jaw - 0.0025 * breath(), 0, 0],
    [0.42, 0.72, 0.2, 0, 0.016 * jaw, 0, 0]
  ];
  const EYES = [
    [0.425, 0.2],
    [0.665, 0.2]
  ];
  const abyss = {
    box: [0, 0, 3000, 5333],
    h0: -110,
    R: 190,
    mx: 66,
    my: 116,
    flow: { d: [0.8, 0.4], v: 0.26, a: 7, fx: 0.03, fy: 0.012, gl: 0.3, c: [0.48, 0.6, 0.5] }
  };
  WORLD('training_camp', {
    lift: { 6: 1.13, 7: 1.5 }, // his painting is dark: more light on the map
    bosses,
    places,
    way,
    rooms,
    omen,
    abyss,
    bridge: [
      null,
      'The rope bridge',
      'The scrap bridge',
      'The cellar bridge',
      'The mourners’ bridge',
      'The cook’s bridge',
      'The crow bridge',
      'The blind bridge',
      'The watch bridge',
      'The bridge behind the gate',
      'The bridge of teeth'
    ],
    rises: 'is laid',
    rest: 'The lamps stay lit. Only ash and your sword are left.',
    loops: ['swamp', 'creak', 'skitter', 'chimes', 'flies', 'crows'],
    hits: ['caw'],
    bed: 'swamp',
    bedVol: 0.5,
    go: 'Go in',
    deeper: 'Move on',
    last: 'Look up',
    hello: 'Drag to look around. Your torch shows what others dropped.',
    quiet: 'The camp is empty',
    listen: 'It breathes in.',
    firstLine: 'The soul runs up the spine. Far ahead something breathes in.',
    lastLine: 'The camp was never built on a hill.',
    sinkTo: [0.513, 0.185, 60, 0.5],
    clear: [0.012, 0.018, 0.012],
    deepAmb: [0.7, 0.78, 0.7],
    deepNear: 0.5,
    deepFog: [0.03, 0.045, 0.034],
    deepMist: 0.55,
    fogC: [0.045, 0.06, 0.05],
    under: [0.05, 0.1, 0.06],
    haze: 0.5,
    mistC: [0.07, 0.095, 0.075],
    mistH: -90,
    supAmb: [0.8, 0.86, 0.8],
    sway: 3.2,
    lv: [0.62, 0.66, 0.58, 0.4, 0.3],
    pad: [60, 110, 60, 300],
    calm: 0,
    birth: {
      fx: 'planks',
      ms: 1900,
      snd: ['footstep_wood', 'wood_splinter', 'footstep_wood_2', 'cloth_rustle', 'footstep_wood_3'],
      end: 'body_thud',
      dust: [0.5, 0.42, 0.3]
    },
    pace: 4,
    look: { vig: 0.64, gain: [1.02, 1, 0.95] },
    moth: ['own', 'moth'],
    air: [
      { n: 34, s: [0.7, 1.5], c: [0.7, 1.1, 0.45], a: 0.5, vx: 4, vy: -3, sway: 26, tw: 1.3, halo: 5 },
      { n: 22, s: [0.5, 1.1], c: [0.8, 0.8, 0.7], a: 0.14, vx: 9, vy: 4, sway: 10 }
    ],
    airIn: [{ n: 26, s: [0.5, 1.3], c: [0.85, 0.75, 0.55], a: 0.22, vx: 5, vy: -6, sway: 14, tw: 0.8 }],
    hide: [[1062, 2170, 1215, 2320]],
    run: [
      [0, 3],
      [4, 3],
      [5, 2],
      [8, 2],
      [9, 4]
    ]
      .map((e) => ({ n: e[0], k: e[1], s: [30, 52], z: 17, hop: 15, idle: 'toad', run: ['toad', 'toad1'], fps: 5 }))
      .concat([
        { n: 7, k: 5, s: [26, 60], z: 13, idle: 'rat0', run: ['rat1', 'rat2', 'rat3'], sh: 'life' },
        { n: 3, k: 6, s: [18, 40], z: 12, idle: 'spider', run: ['spider'], sh: 'life' }
      ]),
    fly: [
      {
        n: 6,
        k: 6,
        sit: [
          [0.24, 0.19],
          [0.8, 0.19],
          [0.53, 0.08],
          [0.64, 0.11],
          [0.36, 0.3],
          [0.7, 0.6]
        ],
        r: [110, 260],
        h: [90, 200],
        z: 26,
        frames: ['crow1', 'crow2', 'crow3', 'crow2'],
        idle: 'crow',
        snd: 'caw',
        fps: 11
      },
      {
        n: 4,
        k: 3,
        sit: [
          [0.12, 0.12],
          [0.72, 0.1],
          [0.58, 0.12]
        ],
        r: [110, 240],
        h: [90, 190],
        z: 25,
        frames: ['crow1', 'crow2', 'crow3', 'crow2'],
        idle: 'crow',
        snd: 'caw',
        fps: 11
      },
      {
        n: 10,
        k: 4,
        sit: [
          [0.45, 0.09],
          [0.62, 0.08],
          [0.84, 0.1],
          [0.14, 0.44]
        ],
        r: [200, 380],
        h: [140, 260],
        z: 27,
        frames: ['crow1', 'crow2', 'crow3', 'crow2'],
        idle: 'crow',
        snd: 'caw',
        fps: 11
      },
      {
        n: 8,
        k: 2,
        sit: [
          [0.2, 0.11],
          [0.56, 0.13]
        ],
        r: [120, 240],
        h: [90, 190],
        z: 25,
        frames: ['crow1', 'crow2', 'crow3', 'crow2'],
        idle: 'crow',
        snd: 'caw',
        fps: 11
      }
    ],
    tick(dt) {
      up += ((won >= 10 ? 1 : 0) - up) * Math.min(1, dt * 1.2);
      jaw = Math.max(0, jaw - dt * 0.5);
    },
    deepRig: (t) => {
      const b = sin(t * 0.42),
        k = 1 + power;
      return [
        [0.7, 0.45, 0.15, 0.0035 * b * k, 0, 0, 16 * b],
        [0.3, 0.47, 0.14, -0.0035 * b * k, 0, 0, 14 * b],
        [0.1, 0.38, 0.1, sin(t * 0.31) * 0.003 * k, sin(t * 0.5) * 0.002, sin(t * 0.37) * 0.03 * k],
        [0.93, 0.64, 0.1, sin(t * 0.27 + 2) * 0.003 * k, 0, sin(t * 0.33 + 1) * 0.03 * k],
        [0.72, 0.74, 0.16, 0, sin(t * 0.36) * 0.003 * k, 0],
        [0.4, 0.92, 0.14, sin(t * 0.33 + 1) * 0.004 * k, 0, 0]
      ];
    },
    deep(dt) {
      // the swamp serpent: three arches and a wake
      snakeT -= dt;
      if (snakeT < 0 && !snake) {
        const a = rnd(6.28);
        snake = { x: cam.x + rnd(-220, 220), y: cam.y + rnd(-260, 260), a: rnd() < 0.5 ? 0 : Math.PI, t: 0 };
        snakeT = rnd(8, 15);
      }
      if (snake) {
        snake.t += dt;
        const L = 5.5,
          k = snake.t / L,
          d = Math.cos(snake.a);
        if (k > 1) snake = null;
        else
          for (let i = 0; i < 3; i++) {
            const q = ss(0, 0.18, k - i * 0.07) * (1 - ss(0.72, 0.92, k - i * 0.04)),
              x = snake.x + d * (snake.t * 46 - i * 74),
              y = snake.y + Math.sin(snake.t * 1.3 + i) * 9,
              p = proj(x, y, -60),
              h = 62 * (1 - i * 0.16) * q * (0.8 + 0.2 * Math.sin(snake.t * 3.4 + i * 1.7));
            if (q <= 0) continue;
            ringQ(p[0], p[1], 66 * p[2], 20 * p[2], [0.45, 0.55, 0.5], 0.3 * q);
            spr(own, 'snake', p[0], p[1] + 4 * p[2], h * p[2], { flip: d < 0, c: mul(W.deepAmb, 0.62) });
          }
      }
    },
    over() {
      const k = clamp(power * 0.28 - 0.06, 0, 0.35) + up * (0.85 + 0.15 * nz(T * 5));
      if (k > 0.02)
        EYES.forEach((e) => {
          const q = GEO.c10,
            p = proj(q[0] + e[0] * q[2], q[1] + (e[1] - 0.012 * up) * q[3], heightIn(10, e[0], e[1]));
          glow(p[0], p[1], 120 * p[2], [1.2, 0.42, 0.1], k);
          glow(p[0], p[1], 44 * p[2], [1.5, 0.8, 0.3], k);
          if (up > 0.4 && Math.random() < 0.3)
            ember(q[0] + e[0] * q[2] + rnd(-20, 20), q[1] + e[1] * q[3], 60, [1, 0.5, 0.15], { l: 1.6, vy: rnd(-70, -30) });
        });
    },
    close() {
      if (near > 0.25) {
        const k = (T * 0.16) % 3.1;
        if (k < 1)
          spr(own, 'crow' + (1 + Math.floor((T * 9) % 3)), mix(-70, VW + 70, k), VH * 0.16 + Math.sin(k * 7) * 26, 74, {
            mid: 1,
            c: [0.09, 0.1, 0.1],
            a: 0.92,
            r: Math.sin(k * 7) * 0.1
          });
      }
    },
    stir() {
      SND.play('creature_growl', 0.3, 0, 0.4);
      tween(2400, (k) => {
        shake = 0.2 * Math.sin(k * Math.PI);
      });
    },
    async finale(w) {
      const q = GEO.c10;
      say('It was built on something that sleeps.', 4200);
      await w(fly({ x: q[0] + q[2] * 0.53, y: q[1] + q[3] * 0.3, z: ZH() * 0.72, h: 0 }, 2600));
      SND.play('dragon_roar', 1, 0, 0.6);
      SND.play('gong_hit', 0.7);
      jaw = 1;
      tween(2600, (k) => {
        shake = 0.55 * (1 - k);
      });
      dust(60, [0.5, 0.47, 0.36]);
      await w(pause(2600));
      await w(fly(whole(), 3000));
      await w(pause(1200));
    }
  });
})();
