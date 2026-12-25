// Infernal Throne: ten places in the open hand of something that lies in a sea of fire. The hand is alive, and it is in no hurry to close.
(() => {
  const LAVA = { d: [0.1, 1], v: 1, a: 5, fx: 0.1, fy: 0.045, gl: 0.8, c: [1.3, 0.6, 0.2], e: 1.2 },
    FIRE = [1.5, 0.6, 0.18],
    RED = [1.6, 0.34, 0.16],
    GOLD = [1.5, 1.05, 0.35],
    PALE = [0.75, 0.88, 1.1],
    F2 = [
      [1, 0.6, 0.2],
      [1, 0.82, 0.4],
      [1, 0.4, 0.1]
    ];
  const bosses = [
    {
      place: 'The Nest Kettle',
      lore: 'Somebody used to cook for a thousand here. The thousand moved in.',
      eye: [1.5, 1.1, 0.3],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.95, 0.6],
      rig: RIG([
        [0.5, 0.09, 0.13, 0.012, 0.024, 0.1, 3],
        [0.26, 0.2, 0.14, 0.016, 0.022, 0.12, 3.4, 1],
        [0.8, 0.27, 0.14, 0.016, 0.024, 0.12, 3.1, 2],
        [0.15, 0.64, 0.16, 0.012, 0.016, 0.07, 2.6, 0.5],
        [0.86, 0.64, 0.16, 0.012, 0.016, 0.07, 2.8, 1.4],
        [0.5, 0.5, 0.2, 0.007, 0.014, 0.03, 3.3, 0.8],
        [0.3, 0.86, 0.16, 0.01, 0.01, 0.05, 2.9],
        [0.72, 0.86, 0.16, 0.01, 0.01, 0.05, 3.2, 2]
      ])
    },
    {
      place: 'The Gate of Three Collars',
      lore: 'Three collars on the wall, two heads on the dog. Do not ask about the third.',
      eye: [1.5, 1.1, 0.4],
      flame: 1,
      glow: 0.55,
      fire: [1.25, 0.95, 0.6],
      rig: RIG([
        [0.12, 0.42, 0.15, 0.014, 0.016, 0.1, 1.6],
        [0.42, 0.4, 0.16, 0.012, 0.016, 0.08, 1.4, 1],
        [0.92, 0.3, 0.16, 0.022, 0.02, 0.16, 1.8, 2],
        [0.2, 0.84, 0.14, 0.008, 0.014, 0.06, 1.7, 0.5, 1],
        [0.55, 0.6, 0.24, 0.002, 0.007, 0.01, 1.5]
      ])
    },
    {
      place: 'The Silk Room',
      lore: 'Every man on these walls proposed to her. The frames are still warm.',
      eye: [1.5, 0.9, 0.3],
      flame: 1,
      glow: 0.5,
      float: 1,
      fire: [1.3, 0.95, 0.6],
      rig: RIG([
        [0.13, 0.28, 0.2, 0.012, 0.024, 0.12, 1.5],
        [0.87, 0.28, 0.2, 0.012, 0.024, -0.12, 1.5, 0.2],
        [0.5, 0.1, 0.18, 0.016, 0.014, 0.06, 2, 1],
        [0.72, 0.82, 0.16, 0.022, 0.012, 0.14, 1.4, 2],
        [0.5, 0.5, 0.18, 0.008, 0.008, 0.03, 1.2, 0.6]
      ])
    },
    {
      place: 'The Chain Foundry',
      lore: 'They pour one link for every lie. By now the chain reaches the surface.',
      eye: [1.6, 0.7, 0.2],
      flame: 1,
      glow: 0.55,
      fire: [1.25, 0.92, 0.6],
      rig: RIG([
        [0.88, 0.12, 0.13, 0.03, 0.02, 0.1, 1.3],
        [0.15, 0.78, 0.16, 0.012, 0.012, 0.1, 1.1, 1],
        [0.9, 0.55, 0.15, 0.012, 0.016, 0.07, 1.2, 2],
        [0.56, 0.3, 0.15, 0.004, 0.006, 0.02, 0.9, 0.4],
        [0.52, 0.6, 0.22, 0, 0.008, 0, 1]
      ])
    },
    {
      place: 'The War Room',
      lore: 'The table shows every battle ever lost. At night he moves the pieces.',
      eye: [1.6, 0.9, 0.3],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.92, 0.6],
      rig: RIG([
        [0.1, 0.35, 0.2, 0.01, 0.024, 0.1, 1.2],
        [0.92, 0.3, 0.18, 0.01, 0.024, -0.1, 1.2, 0.2],
        [0.48, 0.1, 0.16, 0.022, 0.008, 0.1, 1, 1],
        [0.86, 0.42, 0.13, 0.012, 0.014, 0.08, 1.4, 2],
        [0.5, 0.55, 0.22, 0, 0.008, 0, 1]
      ])
    },
    {
      place: 'The Weigh House',
      lore: 'He weighs your soul against a feather, and eats the difference.',
      eye: [0.7, 1.6, 0.3],
      glow: 0.55,
      rig: RIG([
        [0.9, 0.17, 0.15, 0.024, 0.026, 0.14, 1.3],
        [0.1, 0.42, 0.14, 0.02, 0.024, 0.12, 1.2, 1],
        [0.14, 0.76, 0.15, 0.022, 0.02, 0.12, 1.4, 2],
        [0.85, 0.62, 0.15, 0.022, 0.02, 0.12, 1.25, 0.5],
        [0.6, 0.13, 0.14, 0.01, 0.008, 0.07, 0.9, 0.8],
        [0.46, 0.45, 0.16, 0, 0.012, 0, 1.6]
      ])
    },
    {
      place: 'The Burning Hoard',
      lore: 'Nobody ever finished counting it. The counters are in there too.',
      eye: [1.6, 0.9, 0.3],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.92, 0.6],
      rig: RIG([
        [0.17, 0.25, 0.24, 0.01, 0.03, 0.12, 1.4],
        [0.83, 0.22, 0.2, 0.01, 0.03, -0.12, 1.4, 0.2],
        [0.6, 0.24, 0.15, 0.012, 0.01, 0.06, 1.1, 1],
        [0.14, 0.7, 0.17, 0.022, 0.014, 0.12, 1.2, 2],
        [0.45, 0.6, 0.2, 0, 0.011, 0, 1.3]
      ])
    },
    {
      place: 'The Fallen Chapel',
      lore: 'It fell down here together with him. On quiet nights it still tries to ring.',
      eye: [1.6, 0.25, 0.15],
      glow: 0.6,
      float: 1.2,
      rig: RIG([
        [0.13, 0.2, 0.2, 0.012, 0.03, 0.12, 1.2],
        [0.87, 0.2, 0.2, 0.012, 0.03, -0.12, 1.2, 0.1],
        [0.1, 0.48, 0.16, 0.012, 0.024, 0.1, 1.2, 0.5],
        [0.9, 0.48, 0.16, 0.012, 0.024, -0.1, 1.2, 0.6],
        [0.12, 0.84, 0.14, 0.014, 0.01, 0.08, 1, 1],
        [0.5, 0.3, 0.15, 0.005, 0.007, 0.03, 0.9, 0.4]
      ])
    },
    {
      place: 'The Last Door',
      lore: 'It has no lock. It has him.',
      eye: [1.6, 0.6, 0.2],
      flame: 1,
      glow: 0.55,
      fire: [1.25, 0.92, 0.6],
      rig: RIG([
        [0.12, 0.16, 0.18, 0.012, 0.01, 0.06, 0.8],
        [0.86, 0.48, 0.2, 0.008, 0.012, 0.03, 0.8, 1],
        [0.5, 0.2, 0.14, 0.004, 0.006, 0.02, 0.8, 0.4],
        [0.5, 0.6, 0.24, 0, 0.007, 0, 0.8]
      ])
    },
    {
      place: 'The Throne in the Palm',
      lore: 'It was never a throne. It was always a hand, held out.',
      eye: [1.5, 0.9, 0.3],
      flame: 1,
      glow: 0.5,
      fire: [1.25, 0.95, 0.65],
      rig: RIG([
        [0.1, 0.35, 0.2, 0.01, 0.02, 0.08, 0.9],
        [0.9, 0.35, 0.2, 0.01, 0.02, -0.08, 0.9, 0.2],
        [0.23, 0.34, 0.14, 0.012, 0.02, 0.1, 1.3, 1],
        [0.78, 0.36, 0.13, 0.006, 0.014, 0.05, 0.8, 2],
        [0.5, 0.32, 0.13, 0.005, 0.006, 0.03, 0.8, 0.4]
      ])
    }
  ];
  const D = [1, 0.87, 0.79];
  const places = [
    { day: [1, 0.9, 0.83], foot: [0.48, 0.57], view: [0.48, 0.54], more: [[0.7, 0.36, 0.5, 220, GOLD, 0.5, 0.3]] },
    { foot: [0.5, 0.665], size: 220, day: D, more: [[0.5, 0.42, 0.5, 260, FIRE, 0.6, 0.4]] },
    { foot: [0.48, 0.625], size: 246, day: [1.02, 0.85, 0.77], more: [[0.42, 0.25, 0.3, 280, RED, 0.7, 0.4]] },
    { foot: [0.46, 0.62], size: 236, day: [1.05, 0.88, 0.84], more: [[0.63, 0.38, 0.5, 260, [1.5, 0.5, 0.34], 0.7, 0.3]] },
    { foot: [0.45, 0.635], size: 250, day: D, more: [[0.38, 0.3, 0.5, 300, FIRE, 0.9, 0.5]] },
    { foot: [0.5, 0.585], size: 252, day: D },
    {
      foot: [0.5, 0.59],
      size: 244,
      day: [0.95, 0.9, 1.02],
      more: [
        [0.47, 0.24, 0.4, 300, [0.9, 0.6, 1.5], 0.6, 0.3],
        [0.83, 0.43, 0.6, 190, [0.9, 0.6, 1.5], 0.7, 0.4]
      ]
    },
    {
      foot: [0.5, 0.62],
      size: 262,
      day: [0.9, 0.78, 0.68],
      more: [
        [0.33, 0.43, 0.6, 260, GOLD, 0.25, 0.3],
        [0.62, 0.35, 0.4, 240, FIRE, 0.3, 0.4]
      ]
    },
    { foot: [0.42, 0.665], size: 244, day: [1.02, 0.95, 0.94], more: [[0.71, 0.19, 0.7, 260, RED, 0.7, 0.4]] },
    { foot: [0.58, 0.575], size: 254, day: D, more: [[0.66, 0.27, 0.4, 260, FIRE, 0.8, 0.4]] },
    {
      foot: [0.352, 0.425],
      size: 346,
      day: [1.02, 0.88, 0.8],
      more: [
        [0.35, 0.16, 0.8, 330, RED, 0.8, 0.3],
        [0.55, 0.68, 0.3, 330, FIRE, 0.8, 0.5]
      ]
    }
  ];
  places.forEach((p) => {
    p.flow = LAVA;
    p.mist = 0.15;
  });
  places[7].opt = () => ({ emit: 0.55 });
  const way = [
    {
      in: [[0.45, 0.8]],
      s: [0.43, 0.62],
      out: [
        [0.5, 0.42],
        [0.52, 0.2],
        [0.62, 0.13],
        [0.71, 0.1]
      ]
    },
    {
      in: [
        [0.67, 0.815],
        [0.6, 0.74]
      ],
      s: [0.32, 0.7],
      out: [
        [0.28, 0.6],
        [0.25, 0.5],
        [0.32, 0.425],
        [0.43, 0.19]
      ]
    },
    {
      in: [
        [0.815, 0.735],
        [0.7, 0.68]
      ],
      s: [0.285, 0.7],
      out: [
        [0.52, 0.56],
        [0.66, 0.38],
        [0.7, 0.24],
        [0.725, 0.14]
      ]
    },
    {
      in: [
        [0.13, 0.8],
        [0.2, 0.7]
      ],
      s: [0.33, 0.69],
      out: [
        [0.42, 0.5],
        [0.455, 0.3],
        [0.46, 0.16]
      ]
    },
    {
      in: [
        [0.5, 0.87],
        [0.5, 0.77]
      ],
      s: [0.27, 0.705],
      out: [
        [0.55, 0.65],
        [0.75, 0.635],
        [0.93, 0.66]
      ]
    },
    {
      in: [
        [0.13, 0.71],
        [0.24, 0.65]
      ],
      s: [0.325, 0.665],
      out: [
        [0.62, 0.61],
        [0.8, 0.66],
        [0.92, 0.725]
      ]
    },
    {
      in: [
        [0.08, 0.695],
        [0.2, 0.67]
      ],
      s: [0.36, 0.67],
      out: [
        [0.54, 0.64],
        [0.6, 0.73],
        [0.69, 0.86],
        [0.78, 0.94]
      ]
    },
    {
      in: [
        [0.53, 0.1],
        [0.45, 0.2],
        [0.42, 0.36],
        [0.4, 0.5]
      ],
      s: [0.32, 0.685],
      out: [
        [0.62, 0.67],
        [0.8, 0.61],
        [0.93, 0.6]
      ]
    },
    {
      in: [
        [0.09, 0.48],
        [0.2, 0.54]
      ],
      s: [0.215, 0.68],
      out: [
        [0.4, 0.7],
        [0.42, 0.8],
        [0.42, 0.88]
      ]
    },
    {
      in: [
        [0.45, 0.1],
        [0.36, 0.15],
        [0.26, 0.21],
        [0.3, 0.32],
        [0.37, 0.42]
      ],
      s: [0.375, 0.615],
      out: [
        [0.3, 0.61],
        [0.2, 0.69],
        [0.07, 0.77]
      ]
    },
    {
      in: [
        [0.92, 0.22],
        [0.84, 0.2],
        [0.73, 0.3],
        [0.64, 0.38]
      ],
      s: [0.6, 0.56],
      out: []
    }
  ];
  // where the drawn planks of a chain bridge run, in the world as painted
  const VIA0 = [
    null,
    [
      [1428, 3925],
      [1330, 3880],
      [1190, 3798],
      [1050, 3700],
      [960, 3610]
    ],
    [
      [786, 3143],
      [714, 3048],
      [640, 2950]
    ],
    [
      [596, 2405],
      [672, 2310],
      [705, 2225]
    ],
    [
      [955, 1660],
      [930, 1520],
      [912, 1400],
      [903, 1290]
    ],
    [
      [1190, 1107],
      [1333, 988],
      [1452, 893]
    ],
    [
      [2040, 800],
      [2119, 905],
      [2215, 1010]
    ],
    [
      [2643, 1238],
      [2524, 1350],
      [2381, 1432]
    ],
    [
      [2530, 1822],
      [2619, 1881],
      [2700, 1932]
    ],
    [
      [2945, 2250],
      [2917, 2334],
      [2869, 2405]
    ],
    [
      [2560, 2885],
      [2476, 2834],
      [2333, 2738],
      [2214, 2643],
      [2130, 2575]
    ]
  ];
  const RL = { d: [0, 1], v: 1.1, a: 6, fx: 0.08, fy: 0.03, gl: 0.9, c: [1.3, 0.6, 0.2], e: 1.25 };
  const rooms = [
    null,
    { foot: [0.48, 0.665], size: 404, day: D, rim: [1.5, 0.65, 0.2], torch: [1.15, 0.82, 0.52], more: [[0.69, 0.46, 0.1, 520, FIRE, 1.1, 0.4]] },
    {
      foot: [0.5, 0.64],
      size: 432,
      day: [1.02, 0.85, 0.77],
      rim: [1.5, 0.6, 0.2],
      torch: [1.1, 0.8, 0.5],
      more: [[0.5, 0.3, 0.1, 600, FIRE, 1.2, 0.5]]
    },
    {
      foot: [0.5, 0.625],
      size: 404,
      day: [1.05, 0.88, 0.84],
      rim: [1.5, 0.55, 0.3],
      torch: [1.15, 0.82, 0.54],
      more: [[0.5, 0.4, 0.1, 480, [1.5, 0.36, 0.24], 1, 0.3]]
    },
    { foot: [0.5, 0.645], size: 440, day: D, rim: [1.5, 0.65, 0.22], torch: [1.1, 0.8, 0.5], more: [[0.51, 0.41, 0.1, 520, FIRE, 1.2, 0.5]] },
    { foot: [0.5, 0.645], size: 446, day: D, rim: [1.5, 0.45, 0.2], torch: [1.12, 0.82, 0.52], more: [[0.5, 0.39, 0.1, 520, RED, 1, 0.3]] },
    {
      foot: [0.5, 0.65],
      size: 430,
      day: [0.94, 0.9, 1.02],
      rim: [0.7, 1.4, 0.5],
      torch: [1.1, 0.84, 0.6],
      more: [[0.51, 0.5, 0.1, 520, [0.9, 0.6, 1.6], 1, 0.4]]
    },
    {
      foot: [0.5, 0.655],
      size: 456,
      day: [1.04, 0.9, 0.74],
      rim: [1.5, 0.75, 0.22],
      torch: [1.1, 0.8, 0.5],
      more: [
        [0.5, 0.22, 0.1, 640, FIRE, 1.1, 0.5],
        [0.2, 0.6, 0.4, 300, GOLD, 0.7, 0.3],
        [0.75, 0.62, 0.4, 280, GOLD, 0.7, 0.3]
      ]
    },
    {
      foot: [0.5, 0.625],
      size: 440,
      day: [1.02, 0.96, 0.96],
      rim: [1.5, 0.4, 0.3],
      torch: [1.1, 0.88, 0.66],
      more: [
        [0.5, 0.29, 0.1, 460, RED, 0.8, 0.3],
        [0.5, 0.47, 0.2, 380, [1.3, 0.95, 0.6], 0.7, 0.3]
      ]
    },
    { foot: [0.5, 0.665], size: 452, day: D, rim: [1.5, 0.6, 0.2], torch: [1.1, 0.8, 0.5], more: [[0.5, 0.37, 0.1, 580, FIRE, 1.2, 0.5]] },
    {
      foot: [0.5, 0.65],
      size: 474,
      day: [1.02, 0.87, 0.79],
      rim: [1.5, 0.55, 0.2],
      torch: [1.1, 0.8, 0.5],
      more: [
        [0.5, 0.36, 0.1, 640, FIRE, 1.1, 0.4],
        [0.18, 0.62, 0.3, 260, FIRE, 0.8, 0.5],
        [0.83, 0.62, 0.3, 260, FIRE, 0.8, 0.5]
      ]
    }
  ];

  // ---------- the hand. Joints: u, v, reach, finger, share; fingers: thumb, index, middle, ring, little
  const BOX = [-350, -300, 3900, 5200],
    ASP = BOX[3] / BOX[2],
    PALM = [0.53, 0.6],
    OWN = [[2], [3, 4], [5], [6, 7], [8, 9]];
  const J = [
    [0.315, 0.2, 0.13, 1, 1],
    [0.335, 0.335, 0.11, 1, 0.42],
    [0.545, 0.17, 0.135, 2, 1],
    [0.53, 0.315, 0.11, 2, 0.42],
    [0.73, 0.225, 0.13, 3, 1],
    [0.695, 0.355, 0.1, 3, 0.42],
    [0.86, 0.36, 0.125, 4, 1],
    [0.17, 0.5, 0.135, 0, 1]
  ].map((e) => {
    const x = PALM[0] - e[0],
      y = (PALM[1] - e[1]) * ASP,
      l = Math.hypot(x, y);
    return { u: e[0], v: e[1], r: e[2], f: e[3], k: e[4], x: x / l, y: y / l, A: [0, 0, 0, 0] };
  });
  const CU = [0, 0, 0, 0, 0],
    via = [...Array(11)];
  let all = 0,
    grip = 0,
    twitch = 0,
    pulse = 0,
    hbT = 1,
    muteT = -9,
    B0 = null,
    VF = null,
    seat = 0;
  const mute = () => {
    muteT = T;
  };
  function joints(dt) {
    OWN.forEach((L, f) => {
      const want = (0.4 * L.filter((n) => n <= won).length) / L.length;
      CU[f] += (want - CU[f]) * Math.min(1, dt * 1.5);
    });
    J.forEach((e) => {
      const c = (CU[e.f] + all + 0.03 * Math.sin(T * 0.5 + e.f * 1.4) + twitch * 0.12 * Math.sin(T * 11 + e.f * 2)) * e.k;
      e.A[0] = e.x * 0.085 * c;
      e.A[1] = e.y * 0.085 * c;
      e.A[2] = 0.05 * c * (e.f === 0 ? 1 : e.f > 2 ? -1 : 0.4);
      e.A[3] = 190 * c;
    });
  }
  function field(x, y) {
    const u = (x - BOX[0]) / BOX[2],
      v = (y - BOX[1]) / BOX[3];
    let a = 0,
      b = 0,
      h = 0;
    for (const e of J) {
      const p = u - e.u,
        q = (v - e.v) * ASP,
        k = Math.exp(-(p * p + q * q) / (e.r * e.r));
      a += BOX[2] * k * (e.A[0] - q * e.A[2]);
      b += BOX[2] * k * (e.A[1] + p * e.A[2]);
      h += k * e.A[3];
    }
    return [a, b, h];
  }
  // everything that stands on a finger goes where the finger goes; the bridges stretch between them
  function carry() {
    const at = [],
      put = (k, x, y, w, h, z) => {
        const q = GEO[k],
          o = S[k];
        q[0] = x;
        q[1] = y;
        q[2] = w;
        q[3] = h;
        q[5] = z;
        if (o) {
          o.box[0] = x;
          o.box[1] = y;
          o.box[2] = w;
          o.box[3] = h;
          o.h0 = z;
          if (o.hi) o.hi.h0 = z;
        }
      };
    for (let i = 0; i < 11; i++) {
      const b = B0['c' + i],
        d = (at[i] = field(b[0] + b[2] / 2, b[1] + b[3] / 2));
      put('c' + i, b[0] + d[0], b[1] + d[1], b[2], b[3], b[5] + d[2] + pulse * 2);
    }
    for (let i = 1; i < 11; i++) {
      const b = B0['w' + i],
        p = at[i - 1],
        q = at[i],
        E = b[6],
        sx = (E[0] * (q[0] - p[0])) / 2,
        sy = (E[1] * (q[1] - p[1])) / 2,
        mx = (p[0] + q[0]) / 2,
        my = (p[1] + q[1]) / 2;
      put('w' + i, b[0] + mx - sx, b[1] + my - sy, b[2] + 2 * sx, b[3] + 2 * sy, b[5] + (p[2] + q[2]) / 2);
      const g0 = GEO['w' + i];
      via[i] = VF[i].map((f) => [g0[0] + f[0] * g0[2], g0[1] + f[1] * g0[3]]);
    }
    for (const l of lamps) {
      if (!l.b) l.b = [l.x, l.y, l.h];
      const n = Math.abs(l.n),
        d = l.n >= 0 ? at[n] : [(at[n - 1][0] + at[n][0]) / 2, (at[n - 1][1] + at[n][1]) / 2, (at[n - 1][2] + at[n][2]) / 2];
      l.x = l.b[0] + d[0];
      l.y = l.b[1] + d[1];
      l.h = l.b[2] + d[2];
    }
    if (!hero.walk && !busy) {
      const s = seat ? inPlace(10, SEAT) : wayPts(hero.place, 's')[0];
      hero.x = s[0];
      hero.y = s[1];
    }
  }
  const SEAT = [0.389, 0.306];
  // the fingers close over the glass
  const FIST = [
    ['f3', 0.98, 0.7, 0.84, 0.1],
    ['f2', 0.74, 0.84, 0.86, 0.05],
    ['f1', 0.47, 0.93, 0.9, -0.01],
    ['f0', 0.18, 0.85, 0.86, -0.08]
  ];
  function fist(k) {
    if (k <= 0.003) return;
    quad(white, 0, VW / 2, VH / 2, VW + 9, VH + 9, 0, 0, 0, 1, 1, 0.02, 0.004, 0, 0.82 * ss(0.3, 1, k));
    FIST.forEach((e, j) => {
      const p = PIC[e[0]];
      if (!p) return;
      const q = ss(0.07 * j, 0.6 + 0.13 * j, k),
        h = VH * e[3],
        w = (h * p.w) / p.h,
        y = mix(-h * 0.56, VH * e[2] - h / 2, q),
        c = mix(1.05, 0.52, q);
      pic(e[0], VW * e[1] + (1 - q) * (e[1] - 0.5) * 90, y, w, h, { r: Math.PI + e[4] * (2 - q), c: [c, c * 0.9, c * 0.86] });
    });
    const t = PIC.f4,
      q = ss(0.35, 1, k);
    if (t && q > 0) {
      const h = VW * 1.22,
        w = (h * t.w) / t.h,
        c = mix(1.05, 0.6, q);
      pic('f4', mix(-h * 0.7, VW * 0.33, q), VH * 0.87, w, h, { r: 1.75 - 0.25 * (1 - q), c: [c, c * 0.9, c * 0.86] });
    }
  }
  // ---------- the dead over the lava come to the finger, because it is warm
  const HOMES = [
    [300, 1450],
    [1430, 1420],
    [1420, 1180],
    [2060, 1330],
    [2700, 1500],
    [3300, 1500],
    [150, 3500],
    [330, 3900],
    [700, 3900],
    [1950, 3900],
    [2500, 3400],
    [2900, 3300],
    [2300, 4250],
    [3100, 3700],
    [420, 2150],
    [2100, 2160]
  ];
  let folk = [];
  const newFolk = () => {
    folk = HOMES.map((h, i) => ({
      hx: h[0],
      hy: h[1],
      x: h[0],
      y: h[1],
      h: 10,
      a: rnd(6.28),
      s: rnd(0.7, 1.2),
      k: i % 3,
      R: rnd(58, 118),
      z: rnd(48, 74),
      g: 0,
      id: rnd(9)
    }));
  };
  function souls(dt) {
    if (view !== 'map') return;
    const on = ptr.on && torch && near > 0.2;
    for (const s of folk) {
      s.a += dt * (on ? 1.5 : 0.3) * s.s;
      const d = on ? Math.hypot(torch.x - s.x, torch.y - s.y) : 1e9,
        call = on && d < 1250;
      s.g += ((call ? 1 : 0) - s.g) * Math.min(1, dt * (call ? 2 : 0.8));
      const tx = call ? torch.x + ((Math.cos(s.a) * s.R) / cam.z) * 0.8 : s.hx + Math.cos(s.a) * 190,
        ty = call ? torch.y + ((Math.sin(s.a) * s.R) / cam.z) * 0.8 : s.hy + Math.sin(s.a * 1.7) * 90,
        f = Math.min(1, dt * (call ? 1.1 + 0.8 * s.s : 0.35)),
        ox = s.x;
      s.x += (tx - s.x) * f;
      s.y += (ty - s.y) * f;
      s.h += ((call ? torch.h + 16 : 24) - s.h) * f;
      s.d = s.x - ox < 0;
    }
    for (const s of folk) {
      const p = proj(s.x, s.y, s.h);
      if (p[0] < -60 || p[0] > VW + 60 || p[1] < -60 || p[1] > VH + 60) continue;
      const z = s.z * p[2] * (1 + 0.15 * s.g),
        a = (0.34 + 0.42 * s.g) * (0.75 + 0.25 * Math.sin(T * 1.3 + s.id));
      glow(p[0], p[1], z * 1.5, PALE, 0.2 + 0.16 * s.g);
      spr(
        own,
        s.g > 0.6 && nz(T * 0.8 + s.id) > 0.5 ? 'soul1' : s.k === 2 && s.g < 0.4 ? 'soul2' : 'soul',
        p[0],
        p[1] + Math.sin(T * 1.9 + s.id) * 4,
        z,
        { mid: 1, flip: s.d, a, c: [0.95, 1, 1.12], r: Math.sin(T * 0.9 + s.id) * 0.13 }
      );
    }
  }
  let ring = [];
  function roomSouls(r, dt) {
    if (!ptr.on) {
      ring = [];
      return;
    }
    if (!ring.length)
      ring = [...Array(6)].map((_, i) => ({
        a: i * 1.05,
        x: rnd() < 0.5 ? -50 : VW + 50,
        y: rnd(VH * 0.2, VH),
        R: rnd(66, 118),
        z: rnd(40, 62),
        t: -0.3 - i * 0.25,
        id: rnd(9)
      }));
    for (const s of ring) {
      s.t += dt;
      if (s.t < 0) continue;
      s.a += dt * 1.5;
      const ox = s.x;
      s.x += (ptr.x + Math.cos(s.a) * s.R - s.x) * Math.min(1, dt * 1.7);
      s.y += (ptr.y + Math.sin(s.a) * s.R * 0.8 - s.y) * Math.min(1, dt * 1.7);
      const f = s.x < ox;
      r.front.push(() => {
        glow(s.x, s.y, s.z * 1.4, PALE, 0.22);
        spr(own, nz(T * 0.8 + s.id) > 0.5 ? 'soul1' : 'soul', s.x, s.y, s.z, { mid: 1, flip: f, a: 0.62, c: [0.95, 1, 1.12] });
      });
    }
  }
  const FEATHER = [
    { n: 13, sp: ['feather', 'feather1', 'feather1'], s: [15, 34], c: [0.95, 0.9, 0.9], a: 0.95, vx: 7, vy: 30, sway: 46, spin: 0.8, flip: 0.8 }
  ];
  rooms.forEach((r, i) => {
    if (r) {
      r.flow = RL;
      r.mist = 0.15;
      r.heat = i === 8 ? 0.1 : 0.5;
      r.draw = roomSouls;
      if (i === 8) r.air = FEATHER;
    }
  });

  // ---------- ten ways to be received
  function smoke(L, p, u, v, k, o = {}) {
    if (k <= 0.01) return;
    L.push(() => {
      const q = rp(u, v),
        n = o.n || 9;
      for (let j = 0; j < n; j++) {
        const f = wrap(p * (o.s || 0.5) * (0.7 + 0.6 * hash(j + 3)) + hash(j * 3.1)),
          z = mix(o.a || 40, o.b || 170, f);
        quad(
          glowTex,
          0,
          q[0] + (hash(j * 7.7) - 0.5) * (o.w || 90) * (0.4 + f),
          q[1] - (o.up || 240) * f,
          z * 2,
          z * 1.7,
          j,
          0,
          0,
          1 / 3,
          1,
          ...(o.c || [0.16, 0.1, 0.08]),
          k * Math.sin(f * Math.PI) * 0.6
        );
      }
    });
  }
  const PILE = [
    [0.12, 0.9],
    [0.35, 0.93],
    [0.58, 0.93],
    [0.78, 0.9],
    [0.95, 0.86],
    [0.1, 0.72],
    [0.3, 0.75],
    [0.52, 0.74],
    [0.72, 0.74],
    [0.9, 0.68],
    [0.2, 0.52],
    [0.42, 0.52],
    [0.63, 0.5],
    [0.82, 0.4],
    [0.38, 0.28],
    [0.5, 0.08]
  ];
  const K10 = [
    [0, 0.5, 0.425, 0.2],
    [1.2, 0.5, 0.505, 0.42],
    [2.2, 0.5, 0.58, 0.72],
    [3.3, 0.5, 0.65, 1]
  ];
  const omen = [
    null,
    // the first one sits down and grins. Then the others climb on him
    {
      len: 5.6,
      amb: 'imps',
      cues: [
        [0.3, 'creature_growl', 0.3, 0.7, 2.6],
        [0.8, 'creature_growl_2', 0.3, 0.5, 2.8]
      ]
        .concat(PILE.map((_, j) => [1.72 + j * 0.165, j % 3 ? 'creature_growl' : 'body_thud', 0.4, ((j % 5) - 2) * 0.3, 2 + (j % 4) * 0.28]))
        .concat([
          [
            4.55,
            () => {
              thump(0.9);
              SND.place('imps', 1, 0.1);
              SND.play('crowd_cheer', 0.8, 0, 1.6);
              SND.play('dungeon_boss_appear_2', 1, 0, 1.3);
            }
          ]
        ]),
      run(r, p) {
        const u = ss(4.5, 5, p);
        r.amb = mix(0.3, AMB, u);
        r.wake = 1;
        r.lamp = 0.85 + 0.15 * u;
        r.torch = mix(0.3, 1, u);
        r.pieces =
          p < 4.6
            ? {
                seeds: PILE,
                at: (j) => {
                  const t = 1.4 + j * 0.165,
                    q = clamp((p - t) / 0.32, 0, 1),
                    b = Math.max(0, p - t - 0.32);
                  return {
                    x: Math.sin(j * 2.3) * 0.16 * (1 - q),
                    y: -1.2 * (1 - q * q) - 0.05 * Math.abs(Math.sin(b * 12)) * Math.exp(-b * 7),
                    r: Math.sin(j * 5) * 1.4 * (1 - q),
                    a: q > 0 ? 1 : 0
                  };
                }
              }
            : null;
        r.a = p > 1.4 ? 1 : 0;
        r.sil = 0.72 * (1 - u);
        r.eye = 0.5 + 1.4 * at(p, 4.55, 0.9);
        r.shake = p > 1.7 && p < 4.4 ? 0.14 : at(p, 4.55, 0.5) * 0.6;
        for (let j = 0; j < 5; j++) {
          const k = (p - 0.25 - j * 0.27) / 0.8;
          if (k > 0 && k < 1)
            r.back.push(() => {
              const a = rp(mix(0.5, 0.9, k), 0.56),
                s = RM.q.k;
              spr(own, Math.floor(T * 11 + j) % 2 ? 'imp1' : 'imp2', a[0], a[1] - Math.abs(Math.sin(k * 15)) * 9, (38 + 8 * (j % 3)) * s, {
                c: [0.06, 0.02, 0.015]
              });
            });
        }
        V.eyes(
          r,
          p,
          [
            [0.2, 0.455],
            [0.22, 0.46],
            [0.08, 0.6],
            [0.93, 0.55],
            [0.35, 0.28],
            [0.12, 0.33]
          ],
          [1.5, 1.1, 0.3],
          0.5,
          4.4,
          2.6,
          0.16
        );
      }
    },
    // a growl on your left. A growl on your right. A warm breath on your neck
    {
      len: 5.5,
      amb: 'hound',
      cues: [
        [0.5, 'creature_growl_2', 0.9, -1, 0.75],
        [1.4, 'creature_growl_3', 0.9, 1, 0.7],
        [
          2.2,
          () => {
            SND.play('dragon_breath', 0.8, 0, 0.5);
            SND.hush('hound', 0.1);
            SND.breath(0.1);
          }
        ],
        [2.7, 'creature_growl_3', 1, 0, 0.45],
        [
          3.5,
          () => {
            SND.play('chain_break', 1);
            SND.play('chain_break', 0.9, 0.4, 0.8, 0.08);
            SND.play('finale_burst', 0.9, 0, 0.7);
          }
        ],
        [
          4,
          () => {
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 0.9);
            SND.place('hound', 1, 0.2);
          }
        ]
      ],
      run(r, p) {
        if (p < 4) mute();
        const u = ss(3.9, 4.4, p),
          o = ss(0.2, 0.8, p) * (1 - ss(3.4, 3.6, p)),
          b = ss(2.1, 2.5, p) * (1 - ss(3, 3.4, p));
        r.amb = mix(mix(0.42, 0.1, o), AMB, u);
        r.wake = 1;
        r.lamp = mix(1 - 0.75 * o, 1, u);
        r.torch = mix(0.25, 1, u);
        V.eyes(r, p, [[0.13, 0.43, 1.3]], [1.5, 1, 0.35], 0.5, 2, 4.4);
        V.eyes(r, p, [[0.86, 0.43, 1.3]], [1.5, 1, 0.35], 1.35, 2, 4.4);
        r.heat = 0.5 + 3.4 * b;
        r.red = 0.7 * b;
        smoke(r.front, p, 0.5, 0.98, b, { n: 14, s: 0.5, up: 420, w: 420, a: 80, b: 210, c: [0.3, 0.15, 0.1] });
        r.shake = 0.12 * b + at(p, 3.5, 0.4) * 0.6;
        if (p < 3.5) {
          r.a = 0;
        } else {
          V.leap(r, p, 4, 0.5, 0.43, 0.28, 150);
          r.a = 1;
          r.sil = 1 - u;
          V.look(r, p, 3.5, 4.9, 1.8);
        }
        V.flash(r, p, 3.5, [1, 0.55, 0.2], 0.5, 0.3);
        if (p > 3.5 && p < 3.62) burst(0.5, 0.33, 16, F2, { w: 60, h: 60, v: [160, 700] });
      }
    },
    // one candle does not go out. It gets down and walks
    {
      len: 5.6,
      amb: 'crackle',
      cues: [
        [0.5, 'swing_whoosh', 0.3, -0.5, 1.5],
        [0.9, 'swing_whoosh', 0.35, 0.5, 1.5],
        [1.3, 'swing_whoosh_2', 0.4, 0, 1.4],
        [
          1.7,
          () => {
            SND.hush('crackle', 0.05);
            SND.play('torch_ignite', 0.5, -0.8, 1.3);
          }
        ],
        [2.4, 'magic_shimmer', 0.5, -0.3, 0.7],
        [3.1, 'magic_shimmer', 0.6, 0.5, 0.6],
        [
          3.9,
          () => {
            SND.play('finale_burst', 1, 0, 0.9);
            SND.play('dragon_breath', 0.9, 0, 1.3);
            SND.play('torch_ignite', 1);
          }
        ],
        [
          4.3,
          () => {
            thump(0.6);
            SND.play('dungeon_boss_appear_3', 1);
            SND.place('crackle', 0.9, 0.2);
          }
        ]
      ],
      run(r, p) {
        if (p < 4.2) mute();
        const o = ss(0.4, 1.6, p) * (1 - ss(3.9, 4.15, p)),
          u = ss(3.9, 4.5, p);
        r.amb = mix(mix(0.4, 0.06, o), AMB, u);
        r.wake = p < 3.9 ? 1.05 - 1.12 * ss(0.4, 1.6, p) : ss(3.9, 4.6, p) * 1.1;
        r.lamp = 1 - 0.8 * o;
        r.torch = mix(0.2, 1, u);
        V.eyes(
          r,
          p,
          [
            [0.105, 0.42],
            [0.13, 0.475],
            [0.9, 0.385],
            [0.935, 0.44],
            [0.885, 0.475],
            [0.07, 0.5]
          ],
          [1.4, 0.5, 0.35],
          1.8,
          3.8,
          2.4,
          0.2
        );
        const g = 1 + 1.6 * ss(2.4, 3.9, p);
        V.orb(
          r,
          p,
          [
            [1.65, 0.07, 0.21],
            [2.3, 0.47, 0.55],
            [3.05, 0.9, 0.24],
            [3.6, 0.42, 0.5],
            [3.95, 0.5, 0.46]
          ],
          [1.5, 0.72, 0.25],
          0.55 * g,
          70
        );
        V.kindle(r, p, 3.85, 4.6);
        r.sil = 0;
        V.flash(r, p, 3.95, [1, 0.7, 0.35], 0.55, 0.35);
        V.waves(r, p, [3.95], 0.5, 0.46, 1.2);
        r.shake = at(p, 3.95, 0.5) * 0.6;
        if (p > 3.95 && p < 4.1) burst(0.5, 0.48, 16, F2, { v: [160, 700], w: 60 });
        V.look(r, p, 3.95, 5);
      }
    },
    // it swings past you three times. The third time you can count the spikes
    {
      len: 6.2,
      amb: 'forgefire',
      cues: [
        [0.5, 'chain_rattle', 0.5, 0, 0.7],
        [1, 'swing_whoosh', 0.5, 0, 0.9],
        [2, 'swing_whoosh_2', 0.8, 0, 0.65],
        [2.95, 'swing_whoosh', 1, 0, 0.42],
        [
          3.8,
          () => {
            thump(1);
            SND.play('anvil_strike', 1, 0, 0.5);
            SND.play('rock_crumble_2', 1);
          }
        ],
        [4.35, 'chain_rattle', 1, 0, 0.8],
        [
          4.6,
          () => {
            SND.play('anvil_strike', 0.8, 0, 0.62);
            thump(0.7);
          }
        ],
        [
          5.2,
          () => {
            SND.play('anvil_strike', 0.9, 0, 0.58);
            thump(1);
            SND.play('dungeon_boss_appear', 1, 0, 0.75);
          }
        ]
      ],
      run(r, p) {
        if (p < 5.2) mute();
        const u = ss(5.05, 5.5, p),
          L = [4.6, 5.2];
        r.amb = mix(0.26, AMB, u);
        r.wake = 1;
        r.lamp = 0.9 + 0.1 * u;
        r.torch = mix(0.3, 1, u);
        [
          [0.55, 0.95, 66, 1],
          [1.5, 1, 140, -1],
          [2.45, 1.05, 330, 1]
        ].forEach((e, i) => {
          const k = (p - e[0]) / e[1];
          if (k <= 0 || k >= 1) return;
          r.shake += Math.sin(k * Math.PI) * [0.05, 0.15, 0.4][i];
          r.front.push(() => ball(e[3] * mix(-1.05, 1.05, k * k * (3 - 2 * k)), e[2], [0.36, 0.44, 0.5][i]));
        });
        if (p > 3.4 && p < 4.75)
          r.front.push(() => {
            const k = Math.pow(clamp((p - 3.4) / 0.4, 0, 1), 2),
              b = ss(4.3, 4.7, p),
              a = rp(0.22, 0.67),
              x = mix(mix(VW * 1.1, a[0], k), VW * 0.5, b),
              y = mix(mix(-120, a[1] - 50, k), VH * 0.4, b),
              s = mix(250, 120, b);
            chain(p < 4.3 ? VW * 0.56 : VW * 0.52, p < 4.3 ? mix(-60, VH * 0.34, k) : VH * 0.42, x, y - s * 0.3, s * 0.3, 0.75);
            ballAt(x, y, s, -p * 5 * (1 - k) + 2.4 * b, 0.8);
          });
        r.shake += at(p, 3.8, 0.6) * 1;
        V.waves(r, p, [3.8], 0.22, 0.64, 1.2);
        if (p > 3.8 && p < 3.95)
          burst(
            0.22,
            0.68,
            14,
            [
              [0.5, 0.42, 0.36],
              [1, 0.6, 0.2]
            ],
            { up: 1, w: 70, v: [160, 700], s: [2, 7] }
          );
        V.walk(r, p, L, 0.475, 0.24);
        r.a = ss(3.9, 4.3, p);
        V.steps(r, p, L, 0.7);
        r.sil = 1 - u;
        V.look(r, p, 4.1, 5.8, 1.7);
      }
    },
    // the horizon lights its torches. They are not here for you. They are here to watch
    {
      len: 5.7,
      amb: 'crowd',
      cues: [
        [0.3, 'war_drums', 0.8],
        [1.6, 'crowd_roar', 0.35, -0.3, 0.8],
        [2.3, 'war_drums_2', 0.9],
        [
          3,
          () => {
            SND.play('crowd_roar', 0.6, 0.2, 0.75);
          }
        ],
        [
          3.7,
          () => {
            SND.play('dragon_wings', 1, 0, 0.6);
            SND.hush('crowd', 0.1);
          }
        ],
        [
          4.2,
          () => {
            thump(1);
            SND.play('anvil_strike', 0.8, 0, 0.6);
            SND.play('dungeon_boss_appear', 1, 0, 0.85);
            SND.play('crowd_roar', 0.9, 0, 0.7, 0.15);
            SND.place('crowd', 0.6, 0.3);
          }
        ]
      ],
      run(r, p) {
        if (p < 4.2) mute();
        const u = ss(4.1, 4.6, p),
          n = 74,
          b = nz(p * 6);
        r.amb = mix(0.24, AMB, u);
        r.wake = 1;
        r.lamp = 0.7 + 0.3 * b * (1 - u) + 0.3 * u;
        r.torch = mix(0.3, 1, u);
        r.back.push(() => {
          for (let j = 0; j < n; j++) {
            const t = 0.4 + 2.6 * rr(j + 3),
              k = ss(t, t + 0.2, p);
            if (!k) continue;
            const x = 0.27 + 0.46 * rr(j),
              y = 0.385 + 0.052 * rr(j + 40);
            if (Math.abs(x - 0.5) < 0.07) continue;
            const q = rp(x, y),
              z = 1.1 + (2.2 * (y - 0.385)) / 0.052;
            dot(q[0], q[1] - Math.abs(Math.sin(p * 5.2 + j)) * 2 * z, z, [1.6, 0.8, 0.3], k * (0.6 + 0.4 * nz(T * 6 + j)));
            glow(q[0], q[1], z * 6, RED, 0.3 * k);
          }
        });
        for (let j = 0; j < 8; j++) r.shake += at(p, 0.45 + j * 0.46, 0.16) * (0.12 + 0.03 * j) * (p < 3.7 ? 1 : 0);
        r.sway = 3 + 26 * at(p, 3.7, 1.2);
        V.drop(r, p, 4.2, 0.42, 960, 20);
        r.sil = 0.85 * (1 - u);
        V.look(r, p, 3.8, 5.2);
        V.waves(r, p, [4.2, 4.36], 0.5, 0.62);
        V.flash(r, p, 4.2, [1, 0.4, 0.18], 0.35, 0.35);
        if (p > 4.2 && p < 4.34) {
          burst(0.32, 0.66, 9, F2, { up: 1, w: 60, v: [160, 720] });
          burst(0.68, 0.66, 9, F2, { up: 1, w: 60, v: [160, 720] });
        }
      }
    },
    // your soul goes up on the scale. The world has no colour until it comes back. It does not come back
    {
      len: 6.4,
      amb: 'hall',
      cues: [
        [
          0.5,
          () => {
            SND.play('magic_shimmer', 0.9, 0, 0.6);
            SND.breath(0.1, 0.4);
          }
        ],
        [2.2, 'door_creak', 0.9, -0.4, 0.7],
        [
          2.9,
          () => {
            SND.play('gong_hit', 0.8, 0.4, 0.7);
            SND.play('enchant_glow', 0.7, 0.4, 0.6);
          }
        ],
        [3.3, 'footstep_stone', 0.9, 0, 0.6],
        [3.9, 'footstep_stone_2', 1, 0, 0.6],
        [4.5, 'footstep_stone_3', 1, 0, 0.6],
        [4.8, 'chain_rattle', 0.9],
        [
          5.2,
          () => {
            SND.play('swing_whoosh', 1, 0, 0.5);
            SND.play('creature_growl_3', 1, 0, 0.6);
            SND.play('dungeon_boss_appear_3', 1, 0, 0.8);
            thump(0.8);
            SND.mood(1, 0.2);
          }
        ]
      ],
      run(r, p) {
        if (p < 5.2) mute();
        const u = ss(5.05, 5.5, p),
          L = [3.3, 3.9, 4.5];
        r.sat = 1 - 0.92 * ss(0.7, 1.9, p) * (1 - u);
        r.amb = mix(mix(0.55, 0.24, ss(0.5, 2, p)), AMB, u);
        r.wake = 1;
        r.lamp = mix(1 - 0.4 * ss(0.7, 2, p), 1, u);
        r.torch = mix(0.3, 1, u);
        V.walk(r, p, L, 0.54, 0.42);
        r.a = ss(3, 3.4, p);
        V.steps(r, p, L, 0.3);
        r.sil = 0.95 * (1 - u);
        r.eye = mix(1.7, 0.12, ss(5.4, 6.2, p)) * ss(3, 3.3, p);
        r.key = null;
        const P = [
            [0.4, VW * 0.5, VH * 1.04],
            [1.3, VW * 0.5, VH * 0.74],
            [2.3, 0, 0],
            [4.75, 0, 0],
            [5.2, RM.at[0] - 8, RM.at[1] - RM.at[2] * 0.5]
          ],
          pan = rp(0.352, 0.425),
          z = Math.sin(p * 1.4) * 3;
        P[2][1] = P[3][1] = pan[0];
        P[2][2] = P[3][2] = pan[1] - 14 + 10 * ss(2.3, 2.7, p) + z;
        if (p > 0.4 && p < 5.22) {
          let j = 0;
          while (j < 3 && p > P[j + 1][0]) j++;
          const k = ss(P[j][0], P[j + 1][0], p),
            x = mix(P[j][1], P[j + 1][1], k),
            y = mix(P[j][2], P[j + 1][2], k),
            s = mix(mix(150, 44, ss(1, 2.3, p)), 70, ss(4.8, 5.2, p));
          r.front.push(() => {
            glow(x, y, s * 1.6, PALE, 0.5);
            spr(own, p > 4.7 ? 'soul1' : 'soul2', x, y, s, { mid: 1, a: 0.95, c: [1.05, 1.1, 1.2], r: Math.sin(p * 2) * 0.12 });
            if (p > 4.7)
              for (let i = 0; i < 3; i++) line(x, y, RM.at[0] + (i - 1) * 24, RM.at[1] - RM.at[2] * 0.5, 2, [0.5, 1.5, 0.4], 0.6 * nz(T * 20 + i));
          });
        }
        V.spot(r, 0.665, 0.37, 80, [0.6, 1.5, 0.3], ss(2.8, 3, p) * (1 - u));
        V.flash(r, p, 5.2, [0.6, 1, 0.5], 0.4, 0.4);
        r.shake += at(p, 5.2, 0.5) * 0.6;
      }
    },
    // the gold opens one eye
    {
      len: 5.9,
      amb: 'forgefire',
      cues: [
        [0.6, 'coins_jingle', 0.5, -0.3, 0.8],
        [
          1.3,
          () => {
            SND.play('coins_jingle', 0.7, 0, 0.6);
            SND.play('creature_growl_2', 0.6, 0, 0.45);
          }
        ],
        [2.7, 'dragon_breath', 0.5, 0, 0.5],
        [
          3.1,
          () => {
            SND.play('coins_jingle', 1, -0.4, 0.6);
            SND.play('coins_jingle', 1, 0.4, 0.7, 0.12);
            SND.play('thunder_rumble_2', 0.9);
          }
        ],
        [
          3.9,
          () => {
            SND.play('dragon_wings', 1, 0, 0.7);
            SND.play('rock_crumble_2', 0.9);
          }
        ],
        [
          4.4,
          () => {
            thump(1);
            SND.play('dragon_roar', 1, 0, 0.9);
            SND.play('dragon_breath', 1);
            SND.play('dungeon_boss_appear', 1, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        if (p < 4.4) mute();
        const u = ss(4.3, 4.8, p),
          e = ss(1.1, 1.6, p) * (1 - ss(2.75, 2.95, p)),
          q = ss(3, 3.9, p) * (1 - u);
        r.amb = mix(0.4 - 0.16 * e, AMB, u);
        r.wake = 1;
        r.lamp = 1;
        r.torch = mix(0.3, 1, u);
        r.shake = 0.1 * at(p, 0.6, 0.5) + 0.55 * q + at(p, 4.4, 0.7) * 0.8;
        if (e > 0.01)
          r.back.push(() => {
            const c = rp(0.485, 0.315),
              s = RM.q.k,
              w = 74 * s,
              h = 34 * s * e * (1 - at(p, 2.1, 0.16)),
              gx = p < 1.8 ? -1 : p < 2.25 ? 1 : 0,
              px = c[0] + gx * w * 0.34 * ss(1.6, 1.75, p);
            quad(glowTex, 0, c[0], c[1], w * 2.7, h * 4.4 + 16, 0, 0, 0, 1 / 3, 1, 0.05, 0.02, 0, 0.85 * e);
            glow(c[0], c[1], w * 1.6, [1.5, 0.7, 0.12], 0.5 * e);
            quad(glowTex, 0, c[0], c[1], w * 2, h * 2, 0, 1 / 3, 0, 2 / 3, 1, 1.5, 0.72, 0.1, e);
            quad(glowTex, 1, px, c[1], w * 1.1, h * 1.7, 0, 0, 0, 1 / 3, 1, 1.2, 0.9, 0.3, 0.8 * e);
            quad(glowTex, 0, px, c[1], 9 * s, h * 1.86, 0, 1 / 3, 0, 2 / 3, 1, 0.02, 0.01, 0, e);
          });
        if (q > 0.05 && Math.random() < 0.9)
          for (let j = 0; j < 4; j++) {
            const a = rp(rnd(0.28, 0.72), rnd(0.26, 0.38));
            ember(a[0], a[1], 0, [1, 0.78, 0.28], { scr: 1, vx: rnd(-160, 160), vy: rnd(-420, -60), g: 620, l: rnd(0.7, 1.5), s: rnd(1.4, 3.6) });
          }
        if (p < 3.4) r.a = 0;
        else {
          V.leap(r, p, 4.4, 0.75, 0.42, 0.3, 190);
          r.a = ss(3.4, 3.7, p);
          r.sil = 0.8 * (1 - u);
          V.look(r, p, 3.4, 5.2);
        }
        V.flash(r, p, 4.42, [1, 0.6, 0.22], 0.45, 0.5);
        if (p > 4.42 && p < 5)
          for (let j = 0; j < 4; j++)
            ember(RM.at[0] + RM.at[2] * 0.15, RM.at[1] - RM.at[2] * 0.68, 0, F2[j % 3], {
              scr: 1,
              vx: rnd(60, 420),
              vy: rnd(60, 380),
              g: 60,
              l: rnd(0.4, 0.9),
              s: rnd(3, 9)
            });
      }
    },
    // first the white feathers, then the black ones, then the bird
    {
      len: 6,
      amb: 'wind',
      cues: [
        [0.5, 'gong_hit', 0.6, 0, 1.5],
        [1.5, 'gong_hit', 0.6, 0, 1.4],
        [
          2.4,
          () => {
            SND.play('dragon_wings', 0.5, 0, 0.5);
            SND.hush('wind', 0.3);
          }
        ],
        [3.4, 'dragon_wings', 0.8, 0, 0.5],
        [
          4.6,
          () => {
            SND.play('dragon_wings', 1, 0, 0.7);
            SND.play('finale_burst', 0.8, 0, 0.7);
            SND.play('dungeon_boss_appear_3', 1, 0, 0.7);
            thump(0.6);
            SND.place('wind', 0.8, 0.4);
          }
        ]
      ],
      run(r, p) {
        if (p < 4.6) mute();
        const u = ss(4.5, 5, p),
          o = ss(1.6, 3, p);
        r.amb = mix(mix(0.55, 0.16, o), AMB, u);
        r.wake = 1;
        r.lamp = mix(1 - 0.6 * o, 1, u);
        r.torch = mix(0.3, 1, u);
        r.ray = [0.5, 0.06, 1.3 * o * (1 - u) + 0.3 * u, 1];
        r.rayC = mixc([1, 0.95, 0.88], [1, 0.25, 0.16], ss(2.6, 4, p));
        const k = ss(2.3, 4.6, p);
        r.a = p > 2.3 ? 1 : 0;
        r.dy = -900 * (1 - k);
        r.sil = 1 - u;
        r.sp = 1.6 - 0.6 * u;
        r.eye = mix(1.6, 0.12, ss(5, 5.8, p));
        r.flash = p > 4.6 ? [1, 0.2, 0.12, 0.28 * (1 - ss(4.6, 5, p))] : r.flash;
        r.sway = 3 + 14 * ss(2.4, 4.6, p) * (1 - u);
        r.shake = at(p, 4.6, 0.5) * 0.5;
        V.ring(r, 0.5, 0.63, 230 * k, RED, 0.5 * k * (1 - u));
        for (let j = 0; j < 26; j++) {
          const t0 = 0.3 + j * 0.13,
            f = (p - t0) / 2.1;
          if (f <= 0 || f >= 1) continue;
          const w = p > 4.6 ? (p - 4.6) * 500 * (rr(j) - 0.5) : 0;
          r.front.push(() =>
            spr(
              own,
              j < 9 ? 'feather' : 'feather1',
              VW * rr(j + 5, 0.06, 0.94) + Math.sin(p * 2.2 + j) * 34 + w,
              mix(-40, VH * 0.92, f),
              20 + 24 * rr(j + 8),
              {
                mid: 1,
                r: Math.sin(p * 1.9 + j) * 0.9 + j,
                sx: 0.4 + 0.6 * Math.abs(Math.sin(p * 1.6 + j)),
                c: j < 9 ? [0.95, 0.92, 0.9] : [0.6, 0.55, 0.6],
                a: Math.min(1, (1 - f) * 5)
              }
            )
          );
        }
      }
    },
    // three knocks with the pole. Each time the stone men look at you a little longer
    {
      len: 6.3,
      amb: 'rumble',
      cues: [
        [
          0.7,
          () => {
            SND.play('anvil_strike', 1, 0, 0.5);
            SND.play('gong_hit', 0.5, 0, 0.6);
            thump(0.6);
          }
        ],
        [
          1.6,
          () => {
            SND.play('anvil_strike', 1, 0, 0.48);
            SND.play('gong_hit', 0.6, 0, 0.58);
            thump(0.7);
          }
        ],
        [
          2.5,
          () => {
            SND.play('anvil_strike', 1, 0, 0.46);
            SND.play('gong_hit', 0.8, 0, 0.55);
            thump(0.8);
          }
        ],
        [
          3.3,
          () => {
            SND.play('rock_crumble', 0.9, -0.6, 0.7);
            SND.play('rock_crumble', 0.9, 0.6, 0.65);
            SND.play('torch_ignite', 1, 0, 0.7);
          }
        ],
        [
          4,
          () => {
            SND.play('anvil_strike', 0.7, 0, 0.62);
            thump(0.8);
          }
        ],
        [
          4.6,
          () => {
            SND.play('anvil_strike', 0.8, 0, 0.6);
            thump(0.9);
          }
        ],
        [
          5.2,
          () => {
            thump(1);
            SND.play('armor_clink', 1, 0, 0.6);
            SND.play('anvil_strike', 1, 0, 0.7);
            SND.play('dungeon_boss_appear', 1, 0, 0.7);
          }
        ]
      ],
      run(r, p) {
        if (p < 5.2) mute();
        const K = [0.7, 1.6, 2.5],
          L = [4, 4.6, 5.2],
          u = ss(5.05, 5.5, p),
          o = ss(0.1, 0.5, p) * (1 - ss(3.2, 3.9, p));
        let h = 0;
        K.forEach((t, j) => {
          h = Math.max(h, at(p, t, 0.45 + 0.22 * j));
          r.shake += at(p, t, 0.35) * (0.35 + 0.12 * j);
        });
        r.amb = mix(mix(0.4, 0.02, o) + h * 0.34, AMB, u);
        r.wake = mix(1 - o, 1, u);
        r.lamp = 1;
        r.torch = mix(0.2, 1, u) * (1 - o * (1 - h));
        const n = K.filter((t) => p > t).length;
        [
          [0.095, 0.205],
          [0.13, 0.207],
          [0.868, 0.207],
          [0.905, 0.205]
        ].forEach((e) => V.spot(r, e[0], e[1], 26 + 8 * n, [1.6, 0.5, 0.16], n && p < 5.4 ? Math.min(1, 0.3 * n + h) * (1 - u) : 0, 1));
        V.walk(r, p, L, 0.5, 0.42);
        r.a = p > 3.3 ? 1 : 0;
        V.steps(r, p, L, 0.75);
        r.sil = 0.97 * (1 - u);
        V.look(r, p, 3.4, 5.7, 1.7);
        V.flash(r, p, 5.2, [1, 0.6, 0.25], 0.35, 0.3);
        if (p > 5.2 && p < 5.34) burst(0.62, 0.55, 14, F2, { w: 40, h: 60, v: [140, 620] });
      }
    },
    // he claps, slowly. Every time it gets dark, and every time the throne is closer
    {
      len: 7.2,
      amb: 'hell',
      cues: [
        [
          1,
          () => {
            SND.play('hit_physical', 1, 0, 0.8);
            SND.hush('hell', 0.02);
            SND.breath(0, 0.02);
          }
        ],
        [1.25, () => SND.place('hell', 0.8, 0.05)],
        [
          2,
          () => {
            SND.play('hit_physical', 1, 0, 0.76);
            SND.hush('hell', 0.02);
            SND.hush('tension', 0.02);
          }
        ],
        [2.25, () => SND.place('hell', 0.9, 0.05)],
        [
          3,
          () => {
            SND.play('hit_physical', 1, 0, 0.7);
            SND.hush('hell', 0.02);
          }
        ],
        [
          3.9,
          () => {
            SND.play('torch_ignite', 1, -0.3, 0.7);
            SND.play('hit_magical_3', 0.8, -0.3, 0.6);
          }
        ],
        [
          5.1,
          () => {
            SND.play('grip', 1);
            SND.play('finale_burst', 1, 0, 0.6);
            SND.play('dragon_roar', 0.9, 0, 0.5);
            SND.play('dungeon_boss_appear', 1, 0, 0.6);
            SND.mood(1, 0.1);
            SND.place('hell', 1, 0.2);
            thump(1);
          }
        ]
      ],
      run(r, p) {
        if (p < 5.1) mute();
        const o = p < 3 ? (at(p, 1, 0.3) + at(p, 2, 0.3) > 0 ? 1 : 0) : 1 - ss(5.05, 5.2, p),
          u = ss(5.1, 5.6, p),
          m = p > 3.85 ? ss(3.85, 4.2, p) * (0.8 + 0.3 * nz(T * 8)) : 0,
          j = p < 1.15 ? 0 : p < 2.15 ? 1 : p < 3.4 ? 2 : 3,
          e = K10[j];
        r.amb = mix(p < 3 ? 0.5 : 0, AMB, u) * (1 - (p < 5.05 ? o : 0)) + 0.1 * m * (1 - u);
        r.wake = p < 5.05 ? 1 - o : ss(5.05, 5.5, p);
        r.lamp = 1;
        r.torch = mix(0.3, 1, u) * (1 - (p < 5.05 ? o : 0));
        r.v = e[2];
        r.scale = e[3];
        r.a = p > 3 && p < 3.85 ? 0 : p < 3 && o ? 0 : 1;
        r.sil = j < 3 ? 0.55 : 0.93 * (1 - u) - 0.3 * m * (1 - u);
        r.eye = j < 3 ? 0.9 : mix(1.5, 0.12, ss(6, 6.9, p));
        r.rim = j < 3 ? 0.7 : 1;
        r.shake = at(p, 5.1, 0.9) * 1;
        r.sp = j < 3 ? 0.5 : 1;
        if (m && !u) {
          const q = [RM.at[0] - RM.at[2] * 0.27, RM.at[1] - RM.at[2] * 0.66];
          r.front.push(() => {
            glow(q[0], q[1], 190, [1.6, 0.25, 0.85], 0.55 * m);
            glow(q[0], q[1], 60, [1.8, 0.8, 1.4], 0.7 * m);
          });
          r.more.push({
            x: (q[0] - VW / 2) / (F / RM.H) + RM.cx,
            y: (q[1] - VH / 2) / (F / RM.H) + RM.cy,
            h: 90,
            r: 420,
            c: [1.5, 0.3, 0.9],
            i: 1.2 * m
          });
          if (Math.random() < 0.6)
            ember(q[0] + rnd(-14, 14), q[1], 0, [1, 0.35, 0.75], { scr: 1, vx: rnd(-20, 20), vy: rnd(-120, -40), l: rnd(0.5, 1.2), s: rnd(1, 3) });
        }
        V.flash(r, p, 5.1, [1, 0.5, 0.2], 0.6, 0.5);
        V.waves(r, p, [5.1, 5.35], 0.5, 0.5);
        if (p > 5.1 && p < 5.25) {
          burst(0.18, 0.61, 10, F2, { up: 1, w: 24, v: [200, 800] });
          burst(0.83, 0.61, 10, F2, { up: 1, w: 24, v: [200, 800] });
        }
      }
    }
  ];
  // a chain from here to there, and the ball at its end
  function chain(x0, y0, x1, y1, z, l = 0.5) {
    const L = Math.hypot(x1 - x0, y1 - y0),
      a = Math.atan2(y1 - y0, x1 - x0),
      n = Math.min(40, Math.max(2, Math.round(L / (z * 0.62))));
    for (let j = 0; j < n; j++) {
      const k = (j + 0.5) / n;
      spr(own, 'link', mix(x0, x1, k), mix(y0, y1, k), z, {
        mid: 1,
        r: a + 0.785,
        c: [l * (j % 2 ? 0.62 : 1), l * (j % 2 ? 0.56 : 0.9), l * (j % 2 ? 0.52 : 0.82)]
      });
    }
  }
  function ballAt(x, y, s, a, l) {
    quad(glowTex, 0, x + s * 0.06, y + s * 0.1, s * 1.5, s * 1.5, 0, 0, 0, 1 / 3, 1, 0, 0, 0, 0.5);
    pic('ball', x, y, s, s, { r: a, c: [l, l * 0.92, l * 0.86] });
  }
  function ball(k, s, y0) {
    const a = k * 1.05,
      R = VH * 0.82,
      px = VW * 0.5,
      py = VH * y0 - R,
      x = px + Math.sin(a) * R * 0.95,
      y = py + Math.cos(a) * R;
    chain(px, py, x, y - s * 0.2, Math.max(14, s * 0.3), 0.42);
    ballAt(x, y, s, -a, 0.62);
  }

  // ---------- the sea of fire
  const abyss = {
    box: [...BOX],
    h0: -190,
    R: 260,
    mx: 132,
    my: 176,
    alpha: 1,
    flow: { d: [1, 0.22], v: 0.5, a: 9, fx: 0.013, fy: 0.006, gl: 0.9, c: [1.4, 0.55, 0.14], e: 1.12 }
  };
  const FALL = [
    [0.12, 0.27],
    [0.135, 0.33],
    [0.8, 0.28],
    [0.84, 0.62],
    [0.09, 0.72],
    [0.62, 0.4]
  ];
  WORLD('infernal_throne', {
    lift: { 4: 1.16, 8: 1.27, 9: 1.14 }, // his painting is dark: more light on the map
    bosses,
    places,
    way,
    rooms,
    omen,
    abyss,
    via,
    pics: { f0: 'f0.webp', f1: 'f1.webp', f2: 'f2.webp', f3: 'f3.webp', f4: 'f4.webp', ball: 'ball.webp' },
    bridge: [
      null,
      'The toll chains',
      'The kettle chains',
      'The collar chains',
      'The silk chains',
      'The iron chains',
      'The war chains',
      'The heavy chains',
      'The golden chains',
      'The broken chains',
      'The last chains'
    ],
    rises: 'are thrown',
    rest: 'The fires stay lit. Only ash and your sword are left.',
    loops: ['hell', 'imps', 'hound'],
    hits: ['grip'],
    bed: 'hell',
    bedVol: 0.42,
    beat: 0.5,
    ownBeat: 1,
    go: 'Pay the toll',
    deeper: 'Go deeper',
    last: 'Take the seat',
    hello: 'Drag to look around. The dead come to where you touch.',
    quiet: 'The seat is warm',
    listen: 'It is yours now.',
    firstLine: 'The soul sinks into the palm. A finger moves.',
    lastLine: 'The hand was waiting for somebody to sit down.',
    sinkTo: [0.53, 0.485, undefined, 0.6],
    clear: [0.03, 0.009, 0.005],
    deepAmb: [0.98, 0.82, 0.75],
    deepNear: 0.6,
    deepFog: [0.1, 0.032, 0.018],
    deepMist: 0.3,
    fogC: [0.085, 0.045, 0.035],
    under: [1.05, 0.34, 0.07],
    haze: 0.35,
    mists: 0,
    sway: 3,
    lv: [0.62, 0.64, 0.57, 0.36, 0.26],
    pad: [90, 210, 90, 330],
    soulC: [0.8, 0.95, 1.2],
    touch: { c: [1.5, 0.92, 0.46], r: 330, h: 74, halo: [1, 0.55, 0.2], ember: [1, 0.55, 0.2], em: [0.1, 0.04, 0.01, 1] },
    lantern: [1.5, 0.98, 0.5],
    birth: {
      c: [2.3, 0.95, 0.22],
      edge: 0.1,
      noise: 0.1,
      ms: 1900,
      snd: ['chain_rattle', 'swing_whoosh', 'anvil_strike', 'chain_rattle'],
      end: 'anvil_strike',
      dust: [1, 0.5, 0.15]
    },
    pace: 4.1,
    look: { vig: 0.62, gain: [1.06, 0.98, 0.9], heat: 0.3 },
    lookIn: { vigIn: 0.6, gain: [1.05, 0.98, 0.92] },
    air: [
      { n: 44, s: [0.7, 1.9], c: [1.5, 0.55, 0.14], a: 0.6, vx: 5, vy: -34, sway: 18, tw: 1.6, halo: 4 },
      { n: 26, s: [0.7, 1.8], c: [0.34, 0.27, 0.25], a: 0.5, vx: -4, vy: -9, sway: 16, add: 0 }
    ],
    airIn: [{ n: 34, s: [0.7, 1.9], c: [1.5, 0.55, 0.14], a: 0.6, vx: 5, vy: -36, sway: 18, tw: 1.6, halo: 4 }],
    hide: [[700, 3085, 960, 3330]],
    run: [
      [1, 4],
      [4, 2],
      [5, 2],
      [7, 2]
    ].map((e) => ({ n: e[0], k: e[1], s: [70, 150], z: 27, idle: 'imp', run: ['imp1', 'imp2'], fps: 9, hop: 5 })),
    fly: [
      { n: 1, k: 3, r: [90, 220], h: [80, 180], z: 32, frames: ['imp3', 'imp4'], fps: 6 },
      { n: 5, k: 2, r: [120, 260], h: [90, 200], z: 32, frames: ['imp3', 'imp4'], fps: 6 },
      { n: 9, k: 2, r: [120, 260], h: [90, 200], z: 32, frames: ['imp3', 'imp4'], fps: 6 },
      { n: 10, k: 4, r: [220, 460], h: [110, 260], z: 36, frames: ['imp3', 'imp4'], fps: 6 },
      { n: 8, k: 6, r: [70, 240], h: [40, 200], z: 20, frames: ['feather', 'feather1'], fps: 0.1, flap: 2.2, slow: 0.35 }
    ],
    zmin: () => VW / 3300,
    wholeOf: () => ({ x: 1660, y: 2230, z: VW / 3300, h: 0 }),
    setup() {
      if (!B0) {
        B0 = {};
        Object.keys(GEO).forEach((k) => {
          B0[k] = GEO[k].slice();
        });
        for (let i = 1; i < 11; i++) {
          const b = B0['w' + i],
            a = inPlace(i - 1, way[i - 1].out[way[i - 1].out.length - 1]),
            c = inPlace(i, way[i].in[0]);
          b[6] = [clamp((c[0] - a[0]) / b[2], -1, 1), clamp((c[1] - a[1]) / b[3], -1, 1)];
        }
        VF = VIA0.map(
          (L, i) =>
            L &&
            L.map((p) => {
              const b = B0['w' + i];
              return [(p[0] - b[0]) / b[2], (p[1] - b[1]) / b[3]];
            })
        );
      }
      CU.fill(0);
      all = grip = twitch = pulse = seat = 0;
      ring = [];
      newFolk();
      joints(9);
      carry();
    },
    jumped() {
      seat = 0;
    },
    tick(dt) {
      hbT -= dt;
      if (hbT < 0) {
        hbT = mix(2.3, 1.2, Math.min(1, won / 10));
        pulse = 1;
        if (view !== 'load' && T - muteT > 0.3) SND.thud((view === 'room' ? 0.5 : 1) * (0.13 + 0.045 * won), 50);
      }
      pulse *= Math.exp(-dt * 3);
      twitch = Math.max(0, twitch - dt * 0.6);
      if (view === 'room') return;
      joints(dt);
      if (B0) carry();
      if (won < 10) seat = 0;
    },
    sky() {
      const f = 1 - near;
      if (f < 0.02) return;
      for (const s of [-1, 1])
        for (let i = 0; i < 4; i++) {
          const p = proj(200 + i * 960, 2310 + s * (2700 + 260 * hash(i + s)), -190);
          quad(
            glowTex,
            0,
            p[0],
            p[1] + Math.sin(T * 0.3 + i) * 6,
            3300 * p[2],
            1900 * p[2],
            0.1,
            0,
            0,
            1 / 3,
            1,
            ...(s > 0 ? [0.42, 0.1, 0.02] : [0.17, 0.05, 0.028]),
            0.5 * f
          );
        }
    },
    deepRig: () => J.map((e) => [e.u, e.v, e.r, e.A[0], e.A[1], e.A[2], e.A[3]]),
    deepOpt: () => ({ emit: 0.5 + 0.4 * pulse * (0.4 + 0.06 * won) }),
    deep(dt) {
      const p = deepAt(0.535, 0.565, -90),
        k = 0.12 + 0.05 * won;
      glow(p[0], p[1], 900 * p[2], FIRE, k * (0.5 + 0.5 * pulse));
      for (const e of FALL)
        if (Math.random() < dt * 5) {
          const q = [BOX[0] + (e[0] + rnd(-0.02, 0.02)) * BOX[2], BOX[1] + e[1] * BOX[3]];
          ember(q[0], q[1], -120, F2[Math.floor(rnd(3))], { vx: rnd(-50, 50), vy: rnd(-170, -40), g: 130, l: rnd(0.8, 1.9), s: rnd(2, 5) });
        }
    },
    // imps carry the end of the chain across
    people() {
      if (!opening) return;
      const P = [wayEnds(opening.i)[0], ...via[opening.i], wayEnds(opening.i)[1]],
        L = lengthOf(P),
        k = clamp(opening.k * 1.1, 0, 1);
      if (k >= 1) return;
      const q = pointOn(P, L * k),
        h = (GEO['w' + opening.i][5] || 0) + 40;
      [-1, 1].forEach((s, j) => {
        const n = Math.hypot(q[2], q[3]) || 1,
          x = q[0] - (q[3] / n) * 34 * s,
          y = q[1] + (q[2] / n) * 34 * s,
          p = proj(x, y, h + 14 * Math.sin(T * 9 + j));
        spr(own, Math.floor(T * 11 + j) % 2 ? 'imp3' : 'imp4', p[0], p[1], 48 * p[2], { mid: 1, flip: q[2] < 0, c: [1.1, 0.95, 0.85] });
        if (Math.random() < 0.5) ember(x, y, h, F2[j], { vx: rnd(-40, 40), vy: rnd(-40, 20), g: 160, l: 0.6 });
      });
    },
    over(dt) {
      souls(dt);
    },
    close() {
      fist(grip);
    },
    stir() {
      twitch = 0.8;
      SND.play('grip', 0.35, 0, 0.8);
      SND.play('debris_settle', 0.4, rnd(-0.6, 0.6), 0.8);
      tween(1500, (k) => {
        shake = 0.2 * (1 - k);
      });
      dust(40, [0.45, 0.32, 0.26]);
    },
    // the fist opens, and there you are
    async intro(w) {
      const c = cur();
      grip = 1;
      all = 1.15;
      Object.assign(cam, whole());
      limit();
      tween(1300, (k) => {
        blackout = 1 - k;
      });
      await w(pause(1500));
      SND.play('grip', 1);
      SND.play('thunder_rumble_2', 0.7);
      twitch = 0.5;
      tween(900, (k) => {
        shake = 0.3 * (1 - k);
      });
      await w(
        tween(
          2400,
          (k) => {
            grip = 1 - k;
          },
          (k) => k * k * (3 - 2 * k)
        )
      );
      grip = 0;
      await w(
        tween(
          1900,
          (k) => {
            all = 1.15 * (1 - k);
          },
          (k) => 1 - Math.pow(1 - k, 3) * Math.cos(k * 5)
        )
      );
      all = 0;
      await w(pause(250));
      const d = home(0);
      await w(fly({ ...d, z: ZH() * 0.92 }, 2100));
      await w(pause(200));
      await w(runWay(0, c));
      await w(fly(home(c), 900));
    },
    async tribute(w, i, last) {
      await tribute(w, i, last);
      const f = OWN.findIndex((L) => L.includes(i)),
        far = last || i === 1;
      SND.play('grip', last ? 1 : 0.6, 0, 1);
      twitch = 1;
      tween(1100, (k) => {
        shake = (far ? 0.5 : 0.3) * (1 - k);
      });
      if (f >= 0 && !last) await w(pause(700));
      await w(pause(last ? 1500 : 300));
    },
    // he goes up the steps and sits down. The seat is warm
    async finale(w) {
      const P = [[0.6, 0.56], [0.5, 0.53], [0.43, 0.46], [0.405, 0.4], SEAT].map((f) => inPlace(10, f)),
        L = lengthOf(P),
        t = inPlace(10, SEAT);
      hero.place = 10;
      await w(fly({ x: t[0] + 60, y: t[1] + 90, z: ZH() * 1.05, h: baseOf(10) }, 1500));
      hero.walk = 1;
      let st = 0;
      await w(
        tween(
          2600,
          (k) => {
            const q = pointOn(P, L * k);
            hero.x = q[0];
            hero.y = q[1];
            if (abs(q[2]) > 2) hero.dir = q[2] > 0 ? 1 : -1;
            if (T - st > 0.36) {
              st = T;
              SND.play('footstep_stone' + ['', '_2', '_3'][Math.floor(rnd(3))], 0.7, 0, 0.85);
            }
          },
          (k) => k
        )
      );
      hero.walk = 0;
      hero.dir = 1;
      seat = 1;
      SND.play('cloth_rustle', 1, 0, 0.8);
      await w(pause(500));
      say('The seat is warm.', 3200);
      SND.breath(0, 0.5);
      SND.hush('hell', 0.5);
      await w(pause(1900));
      SND.play('grip', 1);
      SND.play('thunder_rumble_3', 1);
      twitch = 1;
      tween(2400, (k) => {
        shake = 0.55 * k;
      });
      tween(2600, (k) => {
        all = 0.9 * k;
      });
      await w(
        tween(
          2600,
          (k) => {
            grip = k;
          },
          (k) => k * k
        )
      );
      thump(1);
      SND.play('dungeon_gate_close', 1, 0, 0.6);
      shake = 0;
      await w(
        tween(500, (k) => {
          blackout = k;
        })
      );
      await w(pause(1100));
      for (let k = 0; k < 3; k++) {
        SND.thud(1, 46);
        await w(pause(720));
      }
      say('It is yours.', 4200);
      await w(pause(1400));
      SND.play('epic_horn_fanfare', 0.8, 0, 0.7);
      SND.breath(1, 1);
      SND.place('hell', 0.7);
      tween(900, (k) => {
        blackout = 1 - k;
      });
      Object.assign(cam, whole());
      limit();
      SND.play('grip', 0.9, 0, 0.9);
      tween(3000, (k) => {
        all = 0.9 * (1 - k);
      });
      await w(
        tween(2800, (k) => {
          grip = 1 - k;
        })
      );
      grip = 0;
      all = 0;
      await w(pause(1600));
    }
  });
})();
