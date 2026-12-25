// Desecrated Catacombs: tombs hanging over a dead god.
(() => {
  const CALM = { d: [0, 1], v: 0, a: 0, fx: 0.1, fy: 0.05, gl: 0, c: [1, 1, 1] };
  // ---- ten hosts. rig: [x, y, reach, dx, dy, turn] in parts of the sprite
  const bosses = [
    {
      n: 'Tomb Rat King',
      lv: 10,
      hp: 350,
      line: 'Leads a swarm of diseased vermin.',
      place: 'The Rat Court',
      lore: 'The rats crowned the fattest one. Nobody voted twice.',
      gold: '40+',
      xp: '28+',
      eye: [1, 0.75, 0.3],
      loot: [],
      rig: (t) => [
        [0.42, 0.5, 0.2, 0, sin(t * 1.5) * 0.008, 0],
        [0.49, 0.24, 0.13, sin(t * 0.8) * 0.007, sin(t * 1.5 + 0.6) * 0.006, sin(t * 0.8) * 0.045],
        [0.27, 0.23, 0.09, sin(t * 2.1) * 0.012, sin(t * 2.6) * 0.012, sin(t * 2.3) * 0.16],
        [0.74, 0.76, 0.15, sin(t * 1.25) * 0.014, cos(t * 1.1) * 0.012, sin(t * 1.25) * 0.1],
        [0.1, 0.9, 0.08, 0, -abs(sin(t * 5.3)) * 0.007, 0],
        [0.3, 0.93, 0.07, 0, -abs(sin(t * 4.1 + 1)) * 0.006, 0],
        [0.9, 0.9, 0.08, sin(t * 6) * 0.004, -abs(sin(t * 4.7 + 2)) * 0.007, 0]
      ]
    },
    {
      n: 'Crypt Walker',
      lv: 11,
      hp: 408,
      line: 'Shambles endlessly through the dark corridors.',
      place: 'The Endless Embalming',
      lore: 'He has walked this circle for three hundred years. He is almost done.',
      gold: '50+',
      xp: '36+',
      eye: [1, 0.85, 0.4],
      loot: [['loot-crypt-sword', 'Crypt Sword', 'Uncommon', '#5fbf5f']],
      rig: (t) => [
        [0.42, 0.2, 0.15, sin(t * 0.9) * 0.012, sin(t * 1.8) * 0.006, sin(t * 0.9) * 0.09],
        [0.15, 0.31, 0.13, sin(t * 1.3) * 0.016, sin(t * 1.7) * 0.014, sin(t * 1.3) * 0.1],
        [0.5, 0.45, 0.25, sin(t * 0.9 + 0.5) * 0.009, sin(t * 1.8) * 0.005, sin(t * 0.9) * 0.02],
        [0.8, 0.6, 0.14, sin(t * 1.1) * 0.014, 0, sin(t * 1.1) * 0.08],
        [0.12, 0.88, 0.1, 0, -abs(sin(t * 0.9)) * 0.012, 0]
      ]
    },
    {
      n: 'Ghoul Brute',
      lv: 12,
      hp: 467,
      line: 'Feeds on the fallen. Grows stronger each bite.',
      place: 'The Larder',
      lore: 'The door was locked from the inside. The bolts are bitten through.',
      gold: '60+',
      xp: '44+',
      eye: [1, 0.3, 0.2],
      loot: [['loot-ghoul-hide', 'Ghoul Hide', 'Rare', '#4d8fe0']],
      rig: (t) => [
        [0.45, 0.28, 0.3, 0, sin(t * 1.35) * 0.013, 0],
        [0.68, 0.28, 0.14, sin(t * 0.75) * 0.01, sin(t * 1.35 + 0.7) * 0.011, sin(t * 0.75) * 0.05],
        [0.15, 0.87, 0.14, sin(t * 1.7) * 0.006, -abs(sin(t * 0.7)) * 0.01, sin(t * 1.7) * 0.05],
        [0.88, 0.87, 0.14, sin(t * 1.9 + 1) * 0.006, -abs(sin(t * 0.7 + 1.5)) * 0.01, sin(t * 1.5) * 0.05],
        [0.5, 0.55, 0.2, 0, sin(t * 1.35 + 0.4) * 0.006, 0]
      ]
    },
    {
      n: 'Banshee',
      lv: 13,
      hp: 513,
      line: 'Her wail pierces flesh and soul alike.',
      place: 'The Weeping Chapel',
      lore: 'Every pane of glass broke in one night. The bells have been afraid to ring since.',
      gold: '70+',
      xp: '52+',
      eye: [0.6, 0.85, 1.3],
      ghost: 0.14,
      loot: [['loot-wail-scroll', 'Wail Scroll', 'Rare', '#4d8fe0']],
      float: 1,
      rig: (t) => [
        [0.5, 0.26, 0.15, sin(t * 0.9) * 0.01, sin(t * 1.3) * 0.008, sin(t * 0.9) * 0.07],
        [0.1, 0.26, 0.13, sin(t * 1.1) * 0.014, sin(t * 1.4) * 0.022, sin(t * 1.2) * 0.12],
        [0.92, 0.26, 0.13, -sin(t * 1.1 + 0.6) * 0.014, sin(t * 1.4 + 0.8) * 0.022, -sin(t * 1.2) * 0.12],
        [0.5, 0.85, 0.22, sin(t * 0.8) * 0.025, 0, sin(t * 0.8) * 0.05],
        [0.5, 0.1, 0.16, sin(t * 1.2) * 0.016, 0, 0]
      ]
    },
    {
      n: 'Skeleton Knight',
      lv: 14,
      hp: 554,
      line: 'Once a king’s champion. Now a hollow guard.',
      place: 'The Hall of Oaths',
      lore: 'Six knights swore to wait for their king. One of them got up.',
      gold: '80+',
      xp: '60+',
      eye: [0.8, 0.6, 1.3],
      loot: [['loot-knights-edge', 'Knight’s Edge', 'Rare', '#4d8fe0']],
      rig: (t) => [
        [0.3, 0.22, 0.13, sin(t * 0.8) * 0.005, sin(t * 1.4) * 0.005, sin(t * 0.8) * 0.04],
        [0.68, 0.3, 0.16, sin(t * 1.1) * 0.008, sin(t * 1.4) * 0.01, sin(t * 1.1) * 0.03],
        [0.95, 0.06, 0.18, sin(t * 1.1) * 0.014, sin(t * 1.4) * 0.02, 0],
        [0.35, 0.45, 0.2, 0, sin(t * 1.4) * 0.006, 0],
        [0.1, 0.12, 0.13, sin(t * 1.9) * 0.018, cos(t * 1.6) * 0.012, 0]
      ]
    },
    {
      n: 'Corpse Weaver',
      lv: 15,
      hp: 612,
      line: 'Stitches the dead into abominations.',
      place: 'The Sewing Room',
      lore: 'She takes your measurements first. She is very polite about it.',
      gold: '90+',
      xp: '68+',
      eye: [0.85, 1.2, 0.4],
      loot: [['loot-death-thread', 'Death Thread', 'Rare', '#4d8fe0']],
      rig: (t) => [
        [0.65, 0.2, 0.14, sin(t * 0.9) * 0.01, sin(t * 1.5) * 0.006, sin(t * 0.9) * 0.08],
        [0.1, 0.08, 0.12, sin(t * 2.2) * 0.01, sin(t * 1.9) * 0.022, sin(t * 1.9) * 0.08],
        [0.9, 0.14, 0.12, sin(t * 2.6) * 0.012, sin(t * 3.1) * 0.018, sin(t * 3.1) * 0.1],
        [0.62, 0.62, 0.1, 0, -abs(sin(t * 2.4)) * 0.024, 0],
        [0.88, 0.5, 0.1, sin(t * 4) * 0.008, 0, sin(t * 4) * 0.1],
        [0.1, 0.72, 0.12, sin(t * 1.2) * 0.012, 0, sin(t * 1.2) * 0.06],
        [0.5, 0.4, 0.2, 0, sin(t * 1.5) * 0.006, 0]
      ]
    },
    {
      n: 'Wraith Assassin',
      lv: 16,
      hp: 671,
      line: 'Phases through walls. Strikes from nowhere.',
      place: 'The Shattered Gallery',
      lore: 'Do not look for him in the mirrors. He is the one who looks back.',
      gold: '100+',
      xp: '76+',
      eye: [0.8, 0.5, 1.4],
      loot: [['loot-wraith-blade', 'Wraith Blade', 'Epic', '#a45cf0']],
      rig: (t) => [
        [0.3, 0.22, 0.15, sin(t * 0.9) * 0.012, sin(t * 1.6) * 0.007, sin(t * 0.9) * 0.05],
        [0.2, 0.5, 0.16, sin(t * 1.3) * 0.018, sin(t * 1.7) * 0.012, sin(t * 1.3) * 0.1],
        [0.75, 0.35, 0.25, sin(t * 1.1) * 0.02, cos(t * 0.9) * 0.016, 0],
        [0.8, 0.85, 0.2, sin(t * 1.3) * 0.024, 0, 0],
        [0.45, 0.5, 0.2, 0, sin(t * 1.6) * 0.007, 0]
      ]
    },
    {
      n: 'Bone Colossus',
      lv: 17,
      hp: 758,
      line: 'A tower of fused skeletons. Unstoppable.',
      place: 'The Great Ossuary',
      lore: 'Ten thousand skeletons. One opinion.',
      gold: '110+',
      xp: '84+',
      eye: [0.9, 0.5, 1.5],
      loot: [['loot-bone-armor', 'Bone Armor', 'Epic', '#a45cf0']],
      flame: 1,
      fire: [1, 0.9, 1.25],
      rig: (t) => [
        [0.5, 0.17, 0.15, sin(t * 0.7) * 0.008, sin(t * 1.2) * 0.008, sin(t * 0.7) * 0.05],
        [0.89, 0.14, 0.15, sin(t * 0.9) * 0.012, sin(t * 1.2) * 0.016, sin(t * 0.9) * 0.06],
        [0.15, 0.75, 0.16, sin(t * 0.8) * 0.012, sin(t * 1.2 + 1) * 0.012, sin(t * 0.8) * 0.05],
        [0.5, 0.4, 0.22, 0, sin(t * 1.2) * 0.009, 0],
        [0.5, 0.27, 0.06, 0, abs(sin(t * 1.2)) * 0.012, 0]
      ]
    },
    {
      n: 'Necro Priest',
      lv: 18,
      hp: 846,
      line: 'Commands the dead with whispered curses.',
      place: 'The Black Chapel',
      lore: 'The sermon is short. The congregation is under your feet.',
      gold: '120+',
      xp: '92+',
      eye: [0.5, 1.4, 0.4],
      loot: [['loot-necrotic-tome', 'Necrotic Tome', 'Epic', '#a45cf0']],
      float: 0.6,
      rig: (t) => [
        [0.48, 0.24, 0.12, sin(t * 0.8) * 0.006, sin(t * 1.3) * 0.005, sin(t * 0.8) * 0.05],
        [0.8, 0.12, 0.14, sin(t * 1.4) * 0.014, sin(t * 1.1) * 0.018, sin(t * 1.4) * 0.14],
        [0.86, 0.36, 0.12, sin(t * 1.1) * 0.012, sin(t * 1.7) * 0.026, sin(t * 1.2) * 0.16],
        [0.12, 0.25, 0.16, sin(t * 0.9) * 0.008, sin(t * 1.3) * 0.01, sin(t * 0.9) * 0.03],
        [0.08, 0.88, 0.09, 0, sin(t * 1.5) * 0.024, sin(t * 2.1) * 0.1],
        [0.25, 0.93, 0.08, 0, sin(t * 1.8 + 1) * 0.024, sin(t * 2.4) * 0.1],
        [0.75, 0.93, 0.08, 0, sin(t * 1.6 + 2) * 0.024, sin(t * 2) * 0.1],
        [0.92, 0.86, 0.09, 0, sin(t * 1.7 + 3) * 0.024, sin(t * 2.2) * 0.1]
      ]
    },
    {
      n: 'Lich King Verath',
      lv: 20,
      hp: 1050,
      line: 'Death incarnate. The catacombs are his domain.',
      place: 'The Throne over the Abyss',
      lore: 'He did not build the catacombs. He woke up in them.',
      gold: '130+',
      xp: '100+',
      eye: [0.75, 0.5, 1.5],
      loot: [
        ['loot-lich-scythe', 'Lich Scythe', 'Legendary', '#f0a03c'],
        ['icon-gems', '10–20 Gems', 'Sure drop', '#6fe0d8']
      ],
      rig: (t) => [
        [0.5, 0.35, 0.12, sin(t * 0.6) * 0.005, sin(t * 1.1) * 0.005, sin(t * 0.6) * 0.04],
        [0.78, 0.4, 0.1, sin(t * 1.9) * 0.008, sin(t * 1.5) * 0.01, sin(t * 1.9) * 0.16],
        [0.68, 0.06, 0.1, sin(t * 0.9) * 0.02, cos(t * 0.8) * 0.02, sin(t * 0.9) * 0.1],
        [0.86, 0.13, 0.13, cos(t * 0.7) * 0.024, sin(t * 0.9) * 0.024, sin(t * 0.7) * 0.1],
        [0.95, 0.28, 0.1, sin(t * 1.1) * 0.02, cos(t) * 0.02, 0],
        [0.1, 0.35, 0.12, cos(t * 0.9) * 0.022, sin(t * 0.7) * 0.024, sin(t * 0.8) * 0.1],
        [0.5, 0.6, 0.22, 0, sin(t * 1.1) * 0.006, 0]
      ]
    }
  ];
  // ---- places on the map. foot: where the host stands; day: how lamp-lit stone looks here; extra lights: x, y, height, reach, colour, power, pulse
  const places = [
    {
      mist: 0.35,
      day: [0.6, 0.72, 0.95],
      flow: { d: [0.35, 1], v: 0.5, a: 5, fx: 0.06, fy: 0.03, gl: 0.35, c: [0.4, 0.6, 1] },
      more: [[0.31, 0.3, 0.7, 300, [0.5, 0.7, 1.25], 1.5, 0.2]]
    },
    {
      mist: 0.15,
      foot: [0.5, 0.72],
      size: 236,
      day: [1.05, 0.9, 0.64],
      flow: { d: [0.25, 1], v: 2.6, a: 6, fx: 0.35, fy: 0.07, gl: 0.5, c: [0.8, 0.7, 0.45] },
      more: []
    },
    {
      mist: 0.2,
      foot: [0.47, 0.67],
      size: 226,
      day: [1.05, 0.92, 0.7],
      flow: { d: [0, 1], v: 5.5, a: 7, fx: 0.55, fy: 0.05, gl: 0.5, c: [1, 0.85, 0.5] },
      more: []
    },
    { mist: 0.15, foot: [0.5, 0.66], size: 232, day: [1.05, 0.84, 0.72], flow: CALM, more: [] },
    {
      mist: 0.55,
      foot: [0.49, 0.59],
      size: 226,
      day: [0.62, 0.78, 1.08],
      flow: { d: [1, 0.25], v: 0.55, a: 7, fx: 0.16, fy: 0.05, gl: 0.34, c: [0.45, 0.7, 1.1] },
      more: [
        [0.55, 0.2, 0.7, 330, [0.45, 0.62, 1.25], 1.25, 0.1],
        [0.5, 0.55, 0.6, 200, [0.4, 0.6, 1], 0.5, 0.3]
      ]
    },
    { mist: 0.15, foot: [0.5, 0.67], size: 232, day: [0.95, 0.86, 1], flow: CALM, more: [[0.36, 0.42, 0.6, 240, [1.2, 0.85, 0.4], 0.4, 0.2]] },
    {
      mist: 0.25,
      foot: [0.5, 0.67],
      size: 236,
      day: [0.95, 1, 0.74],
      flow: { d: [0, -1], v: 0.5, a: 3, fx: 0.3, fy: 0.2, gl: 0.9, c: [0.6, 1, 0.3], e: 1 },
      more: [
        [0.26, 0.43, 0.5, 170, [0.65, 1.1, 0.3], 0.9, 0.3],
        [0.88, 0.42, 0.5, 170, [0.65, 1.1, 0.3], 0.8, 0.3]
      ]
    },
    {
      mist: 0.5,
      foot: [0.49, 0.58],
      size: 224,
      day: [0.68, 0.74, 1.05],
      flow: CALM,
      more: [
        [0.5, 0.12, 0.5, 330, [0.45, 0.38, 1.15], 1.1, 0.5],
        [0.12, 0.6, 0.5, 180, [0.4, 0.4, 1], 0.5, 0.4]
      ]
    },
    { mist: 0.2, foot: [0.49, 0.62], size: 250, day: [0.98, 0.92, 1.02], flow: CALM, more: [[0.66, 0.38, 0.6, 220, [0.75, 0.35, 1.3], 1, 0.5]] },
    {
      mist: 0.55,
      foot: [0.49, 0.6],
      size: 228,
      day: [0.7, 0.95, 0.72],
      flow: { d: [1, 0], v: 0.8, a: 2, fx: 0.1, fy: 0.1, gl: 1.2, c: [0.4, 1.2, 0.3], e: 1.1 },
      more: [[0.49, 0.52, 0.5, 250, [0.3, 1.1, 0.25], 0.95, 0.5]]
    },
    {
      mist: 0.45,
      foot: [0.69, 0.285],
      size: 300,
      day: [0.84, 0.78, 1.1],
      flow: { d: [0.2, 1], v: 2.4, a: 9, fx: 0.12, fy: 0.035, gl: 0.9, c: [0.5, 1, 0.85], e: 0.95 },
      more: [
        [0.68, 0.1, 0.6, 430, [0.62, 0.34, 1.25], 1.25, 0.4],
        [0.76, 0.5, 0.5, 280, [0.3, 1, 0.8], 0.95, 0.4],
        [0.4, 0.3, 0.5, 220, [0.3, 1, 0.8], 0.6, 0.4]
      ]
    }
  ];
  // ---- the hero's way through every place (parts of the painting); s: where he waits for the fight
  const way = [
    {
      in: [
        [0.36, 0.43],
        [0.55, 0.43],
        [0.66, 0.42],
        [0.74, 0.5],
        [0.6, 0.58],
        [0.5, 0.66]
      ],
      s: [0.5, 0.66],
      out: [
        [0.58, 0.72],
        [0.68, 0.78],
        [0.8, 0.87]
      ]
    },
    {
      in: [
        [0.16, 0.26],
        [0.22, 0.33],
        [0.35, 0.46]
      ],
      s: [0.36, 0.57],
      out: [
        [0.5, 0.68],
        [0.7, 0.7],
        [0.82, 0.66]
      ]
    },
    {
      in: [[0.2, 0.56]],
      s: [0.3, 0.62],
      out: [
        [0.55, 0.73],
        [0.72, 0.77],
        [0.83, 0.82]
      ]
    },
    {
      in: [
        [0.69, 0.2],
        [0.67, 0.36]
      ],
      s: [0.68, 0.5],
      out: [
        [0.4, 0.66],
        [0.2, 0.67],
        [0.09, 0.7]
      ]
    },
    {
      in: [
        [0.87, 0.71],
        [0.8, 0.69]
      ],
      s: [0.7, 0.61],
      out: [
        [0.52, 0.63],
        [0.34, 0.66],
        [0.27, 0.74],
        [0.2, 0.83]
      ]
    },
    {
      in: [
        [0.8, 0.16],
        [0.76, 0.23],
        [0.66, 0.33]
      ],
      s: [0.64, 0.46],
      out: [
        [0.68, 0.58],
        [0.76, 0.6]
      ]
    },
    {
      in: [[0.15, 0.58]],
      s: [0.29, 0.6],
      out: [
        [0.55, 0.72],
        [0.72, 0.78],
        [0.78, 0.82]
      ]
    },
    {
      in: [
        [0.42, 0.08],
        [0.55, 0.2]
      ],
      s: [0.655, 0.43],
      out: [
        [0.36, 0.6],
        [0.2, 0.66],
        [0.03, 0.73]
      ]
    },
    {
      in: [
        [0.92, 0.76],
        [0.8, 0.69]
      ],
      s: [0.66, 0.6],
      out: [
        [0.42, 0.69],
        [0.3, 0.74],
        [0.15, 0.86]
      ]
    },
    {
      in: [
        [0.86, 0.17],
        [0.8, 0.27]
      ],
      s: [0.68, 0.42],
      out: [
        [0.72, 0.66],
        [0.8, 0.75],
        [0.88, 0.85]
      ]
    },
    {
      in: [
        [0.2, 0.485],
        [0.33, 0.5],
        [0.44, 0.47]
      ],
      s: [0.52, 0.42],
      out: []
    }
  ];
  // ---- rooms at eye level. foot: x, y of the host, size in pt; order: how candles wake (1 far to near, 2 round the ring)
  const rooms = [
    null,
    {
      mist: 0.15,
      foot: [0.5, 0.715],
      size: 392,
      day: [1.05, 0.9, 0.66],
      rim: [1, 0.72, 0.32],
      torch: [1.25, 0.8, 0.42],
      flow: { d: [0, 1], v: 3, a: 5, fx: 0.4, fy: 0.06, gl: 0.5, c: [0.7, 0.6, 0.4] },
      more: [[0.5, 0.43, 0.35, 330, [1.2, 0.85, 0.4], 0.9, 0.2]]
    },
    {
      mist: 0.2,
      foot: [0.5, 0.69],
      size: 384,
      day: [1.05, 0.9, 0.68],
      rim: [1, 0.8, 0.45],
      torch: [1.2, 0.85, 0.5],
      flow: { d: [0, 1], v: 6, a: 8, fx: 0.5, fy: 0.05, gl: 0.55, c: [1, 0.85, 0.5] },
      order: 1,
      more: [[0.5, 0.5, 0.1, 260, [1.1, 0.85, 0.45], 0.8, 0.3]]
    },
    {
      mist: 0.15,
      foot: [0.5, 0.7],
      size: 404,
      day: [1.05, 0.82, 0.7],
      rim: [1.1, 0.45, 0.2],
      torch: [1.3, 0.75, 0.4],
      flow: CALM,
      more: [
        [0.32, 0.455, 0.3, 300, [1.4, 0.7, 0.25], 1.1, 0.7],
        [0.64, 0.455, 0.3, 300, [1.4, 0.7, 0.25], 1.1, 0.7]
      ]
    },
    {
      mist: 0.75,
      foot: [0.5, 0.63],
      size: 392,
      day: [0.62, 0.78, 1.1],
      rim: [0.5, 0.8, 1.35],
      torch: [0.9, 0.85, 0.8],
      flow: { d: [1, 0.2], v: 0.6, a: 9, fx: 0.12, fy: 0.03, gl: 0.32, c: [0.45, 0.7, 1.1] },
      more: [
        [0.5, 0.3, 0.25, 520, [0.5, 0.72, 1.3], 1.4, 0.1],
        [0.5, 0.62, 0.5, 300, [0.4, 0.6, 1.1], 0.6, 0.3]
      ]
    },
    {
      mist: 0.15,
      foot: [0.5, 0.64],
      size: 384,
      day: [0.98, 0.9, 0.98],
      rim: [1.1, 0.8, 0.42],
      torch: [1.2, 0.85, 0.55],
      flow: CALM,
      more: [[0.5, 0.4, 0.15, 400, [1.2, 0.82, 0.42], 0.66, 0.3]],
      visors: [
        [0.267, 0.357],
        [0.735, 0.357],
        [0.18, 0.38],
        [0.823, 0.381],
        [0.058, 0.404],
        [0.94, 0.408],
        [0.205, 0.595]
      ]
    },
    {
      mist: 0.25,
      foot: [0.5, 0.69],
      size: 392,
      day: [0.95, 1.02, 0.7],
      rim: [0.7, 1.15, 0.35],
      torch: [1.15, 0.9, 0.5],
      flow: { d: [0, -1], v: 0.5, a: 3, fx: 0.3, fy: 0.2, gl: 1.1, c: [0.6, 1.1, 0.3], e: 1.05 },
      more: [[0.5, 0.4, 0.15, 380, [0.75, 1.15, 0.32], 1.05, 0.4]]
    },
    {
      mist: 0.6,
      foot: [0.44, 0.66],
      size: 396,
      day: [0.7, 0.74, 1.05],
      rim: [0.62, 0.5, 1.4],
      torch: [0.8, 0.72, 1],
      flow: CALM,
      more: [[0.47, 0.32, 0.15, 420, [0.6, 0.42, 1.35], 1.25, 0.6]]
    },
    {
      mist: 0.2,
      foot: [0.5, 0.675],
      size: 420,
      day: [0.98, 0.92, 1.02],
      rim: [0.85, 0.45, 1.4],
      torch: [1.1, 0.85, 0.7],
      flow: CALM,
      more: [[0.5, 0.43, 0.2, 420, [0.78, 0.36, 1.35], 1.2, 0.6]]
    },
    {
      mist: 0.6,
      foot: [0.5, 0.62],
      size: 384,
      day: [0.74, 0.98, 0.76],
      rim: [0.45, 1.35, 0.35],
      torch: [1, 0.9, 0.55],
      flow: CALM,
      order: 2,
      ring: [0.5, 0.545],
      more: [
        [0.5, 0.545, 0.55, 330, [0.32, 1.2, 0.28], 1.1, 0.5],
        [0.52, 0.33, 0.1, 300, [0.35, 1.2, 0.25], 0.9, 0.5]
      ]
    },
    {
      mist: 0.7,
      foot: [0.5, 0.545],
      size: 372,
      day: [0.84, 0.78, 1.12],
      rim: [0.6, 1.2, 1.05],
      torch: [1, 0.8, 0.85],
      flow: { d: [0.1, 1], v: 1.3, a: 10, fx: 0.05, fy: 0.03, gl: 0.5, c: [0.5, 1, 0.85], e: 0.8 },
      more: [
        [0.5, 0.3, 0.1, 480, [0.4, 1.1, 0.92], 1.05, 0.3],
        [0.5, 0.44, 0.3, 330, [0.65, 0.36, 1.3], 0.9, 0.5]
      ]
    }
  ];
  const EYES = [
    [0.474, 0.272],
    [0.53, 0.272]
  ];
  const eyesOfGod = (r) =>
    r.back.push(() =>
      EYES.forEach((e) => {
        const p = rp(e[0], e[1]),
          k = Math.max(r.gods, power * 0.3) * (0.8 + 0.2 * Math.sin(T * 1.7));
        glow(p[0], p[1], 34 * RM.q.k, [0.4, 1.1, 0.8], k);
        dot(p[0], p[1], 4.4 * RM.q.k, [0.9, 1, 0.95], k);
      })
    );
  function visor(v, k) {
    if (k <= 0) return;
    const q = rp(v[0], v[1]),
      w = v[1] > 0.55 ? 2.4 : v[1] > 0.39 ? 1.4 : 1;
    [-3, 3].forEach((d) => {
      dot(q[0] + d * w, q[1], 1.6 * w, [0.85, 0.65, 1.4], k);
      glow(q[0] + d * w, q[1], 13 * w, [0.6, 0.35, 1.3], k * 0.75);
    });
  }
  function hands(r, f) {
    [
      [0.12, 0.6],
      [0.2, 0.53],
      [0.84, 0.56],
      [0.9, 0.63],
      [0.3, 0.5],
      [0.74, 0.515],
      [0.08, 0.69],
      [0.66, 0.72]
    ].forEach((q, j) => {
      const k = f(j);
      if (k <= 0) return;
      r[q[1] > 0.6 ? 'front' : 'back'].push(() => {
        const s = rp(q[0], q[1]),
          h = (34 + (q[1] - 0.5) * 330) * RM.q.k;
        spr(life, 'hand', s[0] + Math.sin(T * 2 + j) * 2, s[1] + 6, h * k, {
          c: [0.5, 1, 0.55],
          a: 0.9 * k,
          r: Math.sin(T * 1.7 + j * 2) * 0.13,
          flip: j % 2
        });
      });
    });
  }
  // ---- how every host shows up
  const omen = [
    null,
    {
      len: 3.9,
      amb: 'rats',
      cues: [
        [0.6, () => SND.play('teeth_clatter', 0.5)],
        [1.9, () => SND.play('creature_growl', 0.5, 0, 0.8)],
        [
          2.75,
          () => {
            SND.play('dungeon_boss_appear', 0.9);
            SND.play('creature_growl_3', 0.8, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        r.wake = ss(2.5, 3.6, p);
        r.amb = mix(0.11, AMB, ss(2.4, 3.2, p));
        r.torch = mix(0.3, 1, ss(1.9, 3, p));
        r.a = ss(1.8, 2.3, p);
        r.sil = 1 - ss(2.6, 3.1, p);
        r.scale = 1.12 - 0.12 * ss(2.75, 3.1, p);
        r.eye = 1.4 * at(p, 1.9, 1.6) + 0.12;
        r.shake = 0.25 * ss(0.7, 1.1, p) * (1 - ss(2, 2.5, p)) + at(p, 2.75, 0.5) * 0.8;
        const E = [
          [0.12, 0.32],
          [0.2, 0.25],
          [0.31, 0.33],
          [0.38, 0.37],
          [0.56, 0.3],
          [0.63, 0.28],
          [0.72, 0.31],
          [0.79, 0.36],
          [0.86, 0.39],
          [0.1, 0.43],
          [0.24, 0.4],
          [0.69, 0.4],
          [0.9, 0.29],
          [0.83, 0.24],
          [0.45, 0.27],
          [0.17, 0.5]
        ];
        E.forEach((e, j) => {
          const k = ss(0.1 + j * 0.06, 0.3 + j * 0.06, p) * (1 - ss(2.3, 2.7, p)) * (nz(T * 1.6 + j * 7) > 0.22 ? 1 : 0);
          if (k)
            r.back.push(() => {
              const q = rp(e[0], e[1]);
              [-3.4, 3.4].forEach((d) => {
                dot(q[0] + d, q[1], 1.7, [1, 0.25, 0.1], k);
                glow(q[0] + d, q[1], 9, [1, 0.2, 0.05], k * 0.6);
              });
            });
        });
        for (let j = 0; j < 54; j++) {
          const k = (p - 0.55 - j * 0.03) / 1.15;
          if (k <= 0 || k >= 1) continue;
          const z = k * k,
            s = rr(j) < 0.5 ? -1 : 1,
            x = VW * mix(0.5 + (rr(j + 90) - 0.5) * 0.5, 0.5 + s * rr(j + 200, 0.15, 1.05), z),
            y = VH * mix(0.6 + rr(j + 50) * 0.03, 1.16, z),
            h = mix(9, 96 + 60 * rr(j + 11), z),
            l = mix(0.34, 0.62, rr(j + 5));
          (z > 0.12 ? r.front : r.back).push(() =>
            spr(life, 'rat' + (1 + (Math.floor(T * 15 + j) % 3)), x, y, h, { flip: s < 0, c: [l * 1.2, l, l * 0.8], r: Math.sin(T * 20 + j) * 0.07 })
          );
        }
      }
    },
    {
      len: 4.5,
      amb: 'shuffle',
      cues: [
        [0.5, () => SND.play('footstep_stone', 1, 0, 0.7)],
        [1.25, () => SND.play('footstep_stone_2', 1, 0, 0.7)],
        [2.05, () => SND.play('cloth_rustle', 0.9, 0, 0.7)],
        [
          2.65,
          () => {
            SND.hush('shuffle');
            SND.hush('tension', 0.1);
            SND.play('swing_whoosh', 0.5, 0, 0.6);
          }
        ],
        [
          3.15,
          () => {
            SND.mood(1, 0.2);
            SND.play('torch_ignite', 1);
            SND.play('dungeon_boss_appear_2', 1);
          }
        ]
      ],
      run(r, p) {
        const st = ss(0.45, 0.7, p) * 0.3 + ss(1.2, 1.45, p) * 0.3 + ss(1.95, 2.5, p) * 0.3;
        r.wake = p < 2.65 ? 1.05 - st * 1.12 : ss(3.4, 4.3, p);
        r.lamp = 1;
        const dark = p > 2.6 && p < 3.15;
        r.amb = dark ? 0.004 : p < 2.65 ? mix(0.3, 0.05, st) : 0.52;
        r.torch = p < 3.15 ? mix(0.5, 0, ss(1.9, 2.6, p)) : 1;
        if (p < 3.15) {
          const k = 0.22 + st * 0.72;
          r.v = mix(0.515, ROOMS[2].foot[1], Math.pow(st / 0.9, 1.6));
          r.scale = k;
          r.sil = 1;
          r.eye = 1.7;
          r.a = dark ? 0 : 1;
          r.dx = Math.sin(p * 4) * 8 * k;
          if (dark)
            r.front.push(() => {
              const e = rp(0.5, 0.45);
              const q = 1 - ss(2.9, 3.12, p);
              dot(e[0] - 14, e[1], 4.5, [1, 0.8, 0.35], q);
              glow(e[0] - 14, e[1], 34, [1, 0.7, 0.2], q * 0.7);
            });
        } else {
          r.scale = 1.55 - 0.55 * ss(3.15, 3.75, p);
          r.dy = 90 * (1 - ss(3.15, 3.75, p));
          r.flash = [1, 0.7, 0.35, at(p, 3.15, 0.25) * 0.55];
        }
        r.shake = (at(p, 0.55, 0.25) + at(p, 1.3, 0.25)) * 0.35 + at(p, 3.15, 0.5) * 0.9;
      }
    },
    {
      len: 4,
      amb: 'gnaw',
      cues: [
        [
          1.45,
          () => {
            SND.hush('gnaw', 0.02);
            SND.hush('tension', 0.05);
          }
        ],
        [
          2.25,
          () => {
            thump(0.8);
            SND.play('chain_rattle', 0.8);
          }
        ],
        [2.55, () => thump(0.9)],
        [
          2.85,
          () => {
            SND.mood(1, 0.1);
            thump(1);
            SND.play('creature_growl_2', 1, 0, 0.75);
            SND.play('chain_rattle', 1);
            SND.play('rock_crumble', 0.7);
          }
        ]
      ],
      run(r, p) {
        const b = at(p, 2.25, 0.5) + at(p, 2.55, 0.5) + at(p, 2.85, 0.9),
          up = ss(2.8, 3.05, p);
        r.wake = mix(0.3, 1, up);
        r.lamp = mix(0.6, 1, up) * (1 + b * 0.5);
        r.amb = mix(0.1, AMB, up);
        r.torch = mix(0.2, 1, up);
        r.sway = 3 + b * 15;
        r.shake = b * 0.8;
        r.sil = 1 - up;
        r.scale = p < 2.8 ? 0.93 : 1.22 - 0.22 * ss(2.85, 3.3, p);
        r.dy = p < 2.8 ? 26 + Math.abs(Math.sin(p * 7)) * 5 * (p < 1.45 ? 1 : 0) : 0;
        r.eye = p > 1.75 && p < 2.9 ? 2 : 0.1;
        r.sp = p < 1.45 ? 2 : 1;
        if (b > 0.1 && Math.random() < 0.7)
          ember(rnd(VW), rnd(60, 160), 0, [0.55, 0.48, 0.42], {
            scr: 1,
            vx: rnd(-10, 10),
            vy: rnd(80, 200),
            g: 160,
            l: rnd(0.6, 1.3),
            s: rnd(0.8, 2)
          });
      }
    },
    {
      len: 4.6,
      amb: 'sob',
      cues: [
        [
          2.5,
          () => {
            SND.hush('sob', 0.03);
            SND.hush('tension', 0.06);
          }
        ],
        [
          2.8,
          () => {
            SND.mood(1, 0.3);
            SND.play('scream', 1);
            SND.play('finale_crack', 0.5);
          }
        ],
        [3.05, () => SND.play('debris_settle', 0.6, 0, 1.6)]
      ],
      run(r, p) {
        const s = ss(2.78, 2.95, p);
        r.wake = mix(0.42, 1, ss(3.2, 4.2, p));
        r.amb = mix(0.17, AMB, s);
        r.torch = mix(0.15, 0.9, s);
        r.ghost = mix(1, 0.14, ss(2.8, 3.4, p));
        r.a = p < 2.8 ? ss(0.4, 2, p) * 0.62 : 1;
        r.dy = p < 2.8 ? -26 - 10 * Math.sin(p * 1.4) : 0;
        r.scale = p < 2.8 ? 0.9 : 1.24 - 0.24 * ss(2.9, 3.7, p);
        r.sp = p < 2.8 ? 0.7 : 1.6 - 0.6 * ss(3, 4.4, p);
        r.eye = mix(0, 0.9, s) * (1 - 0.6 * ss(3.4, 4.4, p)) + 0.1;
        r.mist = 1;
        const c = rp(0.5, 0.4);
        [2.8, 3.08, 3.36].forEach((a) => {
          const k = (p - a) / 1.1;
          if (k > 0 && k < 1) r.waves.push([c[0], c[1], k * 860, (1 - k) * 1.1]);
        });
        r.flash = [0.55, 0.8, 1, at(p, 2.8, 0.35) * 0.6];
        r.shake = at(p, 2.8, 1.3) * 0.85;
        for (let j = 0; j < 4; j++) {
          const k = (p * 0.55 + j * 0.25) % 1;
          r.back.push(() => {
            const q = rp(0.5, 0.6);
            ringQ(q[0], q[1], 60 + k * 190, 14 + k * 44, [0.5, 0.75, 1.1], (1 - k) * 0.5);
          });
        }
        if (p > 2.8 && p < 3.1)
          for (let j = 0; j < 4; j++) {
            const a = rnd(6.28),
              v = rnd(160, 620);
            ember(c[0] + Math.cos(a) * 40, c[1] - 60 + Math.sin(a) * 40, 0, rnd() < 0.5 ? [0.6, 0.8, 1.2] : [0.75, 0.5, 1.1], {
              scr: 1,
              vx: Math.cos(a) * v,
              vy: Math.sin(a) * v,
              g: 420,
              l: rnd(0.7, 1.5),
              s: rnd(1, 3)
            });
          }
      }
    },
    {
      len: 4.2,
      amb: 'crackle',
      cues: [
        [0.5, () => SND.play('armor_clink', 0.5, -0.4)],
        [0.8, () => SND.play('armor_clink_2', 0.55, 0.4)],
        [1.1, () => SND.play('armor_clink', 0.6, -0.5, 0.9)],
        [1.4, () => SND.play('armor_clink_2', 0.7, 0.5, 0.9)],
        [1.7, () => SND.play('armor_clink', 0.8, -0.6, 0.8)],
        [2, () => SND.play('armor_clink_2', 0.9, 0.6, 0.8)],
        [
          2.3,
          () => {
            SND.play('armor_clink', 1, -0.7, 0.65);
            SND.play('rock_crumble', 0.5);
          }
        ],
        [2.85, () => SND.play('swing_whoosh', 1, 0, 0.8)],
        [
          3.1,
          () => {
            thump(0.9);
            SND.play('dungeon_boss_appear', 0.8);
          }
        ]
      ],
      run(r, p) {
        const u = ss(2.8, 3.2, p);
        r.wake = mix(0.16, 1, ss(2.9, 3.9, p));
        r.amb = mix(0.12, AMB, u);
        r.torch = mix(0.2, 1, u);
        r.sil = 1 - u;
        r.a = ss(1.2, 2.4, p);
        r.scale = 1.1 - 0.1 * ss(3.1, 3.5, p);
        r.eye = p > 2.4 ? 1.2 * (1 - 0.8 * ss(3.4, 4.2, p)) + 0.1 : 0;
        r.shake = at(p, 3.1, 0.5) * 0.8;
        rooms[5].visors.forEach((v, j) => {
          const k = ss(0.5 + j * 0.3, 0.62 + j * 0.3, p) * (1 - 0.55 * ss(3.4, 4.2, p));
          r.back.push(() => visor(v, k));
        });
        const k = (p - 2.82) / 0.42;
        if (k > 0 && k < 1)
          r.front.push(() => {
            const q = RM.at;
            const x = q[0] + (mix(0.66, 0.985, k) - 0.5) * q[2],
              y = q[1] + (mix(0.3, 0.02, k) - 0.98) * q[2];
            glow(x, y, 70, [0.9, 0.85, 1.2], 1 - k * 0.4);
            flare(x, y, 210, 13, [1, 0.95, 1.1], 1);
            flare(x, y, 13, 150, [1, 0.95, 1.1], 0.9);
            flare(x, y, 90, 7, [1, 0.9, 1.2], 0.8, 0.78);
            flare(x, y, 90, 7, [1, 0.9, 1.2], 0.8, -0.78);
          });
      }
    },
    {
      len: 4.4,
      amb: 'tailor',
      cues: [...Array(8)]
        .map((_, j) => [0.35 + j * 0.24, () => SND.play('swing_whoosh_2', 0.35, j % 2 ? 0.6 : -0.6, 1.7)])
        .concat([
          [
            2.5,
            () => {
              SND.hush('tailor', 0.02);
              SND.play('armor_clink_2', 1, 0, 1.4);
            }
          ],
          [
            3,
            () => {
              thump(0.9);
              SND.play('dungeon_boss_appear_2', 0.9);
              SND.play('cloth_rustle', 1);
            }
          ]
        ]),
      run(r, p) {
        const u = ss(2.95, 3.3, p);
        r.wake = mix(0.2, 1, ss(2.9, 3.8, p));
        r.amb = mix(0.14, AMB, u);
        r.torch = mix(0.2, 1, u);
        const f = clamp((p - 2.6) / 0.42, 0, 1);
        r.dy = -700 * (1 - f * f) - (p > 3.02 ? Math.abs(Math.sin((p - 3.02) * 9)) * 26 * Math.exp(-(p - 3.02) * 5) : 0);
        r.a = p > 2.55 ? 1 : 0;
        r.sil = 1 - u;
        r.eye = p > 2.6 ? 1.3 * (1 - 0.8 * ss(3.3, 4.2, p)) + 0.12 : 0;
        r.shake = at(p, 3.02, 0.5) * 0.9;
        const c = [VW / 2, VH * 0.44];
        for (let j = 0; j < 16; j++) {
          const k = clamp((p - 0.3 - j * 0.13) / 0.16, 0, 1);
          if (!k) continue;
          const a = j * 2.4 + 0.4,
            R = VH * 0.62,
            x = c[0] + Math.cos(a) * R,
            y = c[1] + Math.sin(a) * R,
            x1 = VW - x + (rr(j) - 0.5) * 200,
            y1 = VH * 0.88 - y + (rr(j + 9) - 0.5) * 240,
            cut = Math.max(0, p - 2.5 - rr(j + 3) * 0.18),
            fy = cut * cut * 1500,
            al = (1 - ss(0.1, 0.6, cut)) * 0.85,
            red = j % 5 === 0;
          r.front.push(() => {
            const mx = mix(x, x1, k),
              my = mix(y, y1, k),
              v = Math.sin(T * 40 + j) * 2.5 * (1 - ss(0.16, 0.7, p - 0.3 - j * 0.13));
            if (cut > 0) {
              thread(x, y, mix(x, mx, 0.46), mix(y, my, 0.46) + fy, red, al, 10);
              thread(mix(x, mx, 0.54), mix(y, my, 0.54) + fy, mx, my, red, al, 10);
            } else thread(x, y, mx, my, red, al, v * 5);
          });
        }
        if (p > 2.55 && p < 3.6)
          r.back.push(() => {
            const q = RM.at;
            line(q[0], 0, q[0], q[1] - q[2] * 0.9, 3, [0.85, 0.88, 0.78], 1 - ss(3.05, 3.5, p), 0);
          });
      }
    },
    {
      len: 4.4,
      amb: 'whisper',
      cues: [
        [
          0.4,
          () => {
            SND.play('swing_whoosh', 0.9, 0, 0.5);
            SND.hush('tension', 0.05);
          }
        ],
        [
          1.55,
          () => {
            SND.play('swing_whoosh_2', 1, -0.7, 1.2);
            SND.play('hit_critical', 0.5, -0.6, 1.3);
          }
        ],
        [
          2.25,
          () => {
            SND.play('swing_whoosh_2', 1, 0.7, 1.1);
            SND.play('hit_critical_2', 0.5, 0.6, 1.2);
          }
        ],
        [
          3,
          () => {
            SND.mood(1, 0.4);
            SND.play('dungeon_boss_appear', 0.9, 0, 0.8);
          }
        ]
      ],
      run(r, p) {
        const out = ss(0.35, 0.55, p),
          back = ss(3, 3.7, p);
        r.wake = 1 - out + back;
        r.lamp = 1;
        r.amb = mix(mix(0.4, 0.012, out), AMB, back);
        r.torch = mix(mix(0.8, 0, out), 1, back);
        r.rim = 1;
        const A = p > 1.55 && p < 1.88,
          B = p > 2.25 && p < 2.56;
        if (A || B) {
          r.dx = A ? 46 : 176;
          r.dy = 150;
          r.scale = A ? 1.75 : 1.95;
          r.key = [0.85, 0.85, 1.25];
          r.open = 1;
          r.a = 1;
          r.eye = 1.4;
          r.amb = 0.16;
        } else if (p < 3) r.a = 0;
        else {
          r.a = 1;
          r.burn = 1 - ss(3, 3.75, p);
          r.scale = 1.08 - 0.08 * back;
          r.burnC = [1.1, 0.7, 2.6];
        }
        r.slash = p < 2.1 ? [1, -0.62, -30, at(p, 1.55, 0.4)] : [1, 0.7, 26, at(p, 2.25, 0.4)];
        r.flash = [0.7, 0.75, 1, (at(p, 1.55, 0.12) + at(p, 2.25, 0.12)) * 0.5];
        r.shake = (at(p, 1.55, 0.3) + at(p, 2.25, 0.3)) * 0.7;
        if (p > 0.6 && p < 3)
          for (let j = 0; j < 3; j++) {
            const k = nz(T * 0.9 + j * 17);
            r.back.push(() => {
              const x = VW * nz(T * 0.35 + j * 5),
                y = VH * (0.3 + 0.25 * nz(T * 0.3 + j * 9));
              if (k > 0.55)
                [-6, 6].forEach((d) => {
                  dot(x + d, y, 2, [0.8, 0.5, 1.3], (k - 0.55) * 2);
                  glow(x + d, y, 14, [0.6, 0.3, 1.2], k - 0.55);
                });
            });
          }
      }
    },
    {
      len: 4.8,
      amb: 'bones',
      cues: [
        [0.3, () => SND.play('rock_crumble', 0.8)],
        [0.8, () => SND.play('bone_crunch', 0.5, -0.5)],
        [1.2, () => SND.play('bone_crunch', 0.6, 0.5, 0.9)],
        [1.6, () => SND.play('teeth_clatter', 0.7)],
        [2, () => SND.play('bone_crunch', 0.8, 0, 0.8)],
        [2.4, () => SND.play('bone_crunch', 0.9, 0, 0.7)],
        [
          2.95,
          () => {
            SND.play('torch_ignite', 1, 0, 0.7);
            SND.play('creature_growl_3', 1, 0, 0.6);
          }
        ],
        [
          3.3,
          () => {
            thump(1);
            SND.play('rock_crumble_2', 1);
          }
        ]
      ],
      run(r, p) {
        const u = ss(2.9, 3.3, p);
        r.wake = ss(2.8, 3.8, p);
        r.amb = mix(0.24, AMB, u);
        r.torch = mix(0.45, 1, u);
        r.sil = mix(0.5, 0, u);
        r.scale = p < 3.3 ? 1.02 : 1.16 - 0.16 * ss(3.3, 3.8, p);
        r.eye = p > 2.85 ? 1 - 0.7 * ss(3.6, 4.6, p) : 0;
        r.shake = (p < 2.8 ? 0.16 * ss(0.2, 0.8, p) : 0) + at(p, 3.3, 0.8) * 1.1;
        r.dy = p > 3 && p < 3.3 ? -40 * Math.sin(((p - 3) / 0.3) * Math.PI) : 0;
        if (p < 2.9)
          r.pieces = {
            seeds: BSEED,
            at: (j, v) => {
              const q = clamp((p - 0.35 - j * 0.115) / 0.55, 0, 1),
                e = 1 - Math.pow(1 - q, 3),
                o = 1 - e,
                a = j * 2.4;
              return {
                x: Math.cos(a) * 1.05 * o,
                y: (Math.sin(a) * 0.8 + 0.5) * o - 0.16 * Math.sin(q * Math.PI),
                r: Math.sin(j * 5) * 5 * o,
                a: q <= 0 ? 0 : 1
              };
            }
          };
      }
    },
    {
      len: 4.8,
      amb: 'chant',
      cues: [
        [0.4, () => SND.play('magic_shimmer', 0.5, 0, 0.6)],
        [1.3, () => SND.play('debris_settle', 0.6, -0.4)],
        [1.8, () => SND.play('debris_settle', 0.6, 0.4)],
        [
          3.25,
          () => {
            SND.play('dungeon_boss_appear_2', 1);
            SND.play('finale_crack', 0.7);
          }
        ]
      ],
      run(r, p) {
        const u = ss(3.1, 3.4, p);
        r.wake = ss(0.3, 2.7, p) * 1.02;
        r.lamp = mix(0.75, 1, u);
        r.amb = mix(0.1, AMB, u);
        r.torch = mix(0.15, 0.9, u);
        r.dy = 200 * (1 - ss(2.1, 3.3, p));
        r.a = ss(2, 2.7, p);
        r.sil = 1 - u;
        r.eye = p > 2.4 ? 1.1 * (1 - 0.8 * ss(3.6, 4.6, p)) + 0.1 : 0;
        r.flash = [0.4, 1, 0.35, at(p, 3.25, 0.4) * 0.45];
        r.shake = at(p, 3.25, 0.5) * 0.7 + (p > 1.2 && p < 3 ? 0.1 : 0);
        hands(r, (j) => ss(1.2 + j * 0.16, 1.8 + j * 0.16, p));
      }
    },
    {
      len: 6,
      amb: 'souls',
      cues: [
        [0.3, () => SND.play('bell', 1)],
        [1.6, () => SND.play('bell', 1, 0, 0.94)],
        [
          2.9,
          () => {
            SND.play('bell', 1, 0, 0.88);
            SND.play('thunder_rumble', 0.8);
          }
        ],
        [
          4.4,
          () => {
            SND.play('finale_burst', 0.8);
            SND.play('dungeon_boss_appear', 1, 0, 0.75);
            SND.play('gong_hit', 0.8);
          }
        ]
      ],
      run(r, p) {
        const u = ss(4.35, 4.7, p),
          b = at(p, 0.3, 0.9) + at(p, 1.6, 0.9) + at(p, 2.9, 1.2);
        r.wake = ss(0.3, 0.5, p) * 0.34 + ss(1.6, 1.8, p) * 0.33 + ss(2.9, 3.1, p) * 0.4;
        r.lamp = 1 + b * 0.7;
        r.boil = 1 + b * 2;
        r.amb = mix(0.07 + b * 0.05, AMB, u);
        r.torch = mix(0.08, 0.9, u);
        r.shake = b * 0.5 + at(p, 4.4, 0.6) * 0.8;
        r.sil = 1 - u;
        r.a = ss(1.8, 3, p);
        r.eye = p > 2.9 ? 2 * ss(2.9, 3.3, p) * (1 - 0.85 * ss(4.8, 5.8, p)) + 0.1 : 0;
        r.gods = ss(2.9, 3.4, p);
        eyesOfGod(r);
        r.flash = [0.6, 1, 0.9, at(p, 4.4, 0.5) * 0.6];
        r.scale = p > 4.4 ? 1.1 - 0.1 * ss(4.4, 5, p) : 1;
        r.haze = 0;
        for (let j = 0; j < 30; j++) {
          const k = (p - 0.9 - j * 0.11) / 1.7;
          if (k <= 0 || k >= 1) continue;
          const a = j * 2.1 + k * 5,
            R = mix(8, 190, Math.sin(k * Math.PI));
          r[k > 0.5 && j % 2 ? 'front' : 'back'].push(() => {
            const s = rp(0.5, 0.3, 0),
              e = RM.at,
              x = mix(s[0], e[0], k) + Math.cos(a) * R,
              y = mix(s[1], e[1] - e[2] * 0.5, k) + Math.sin(a) * R * 0.55;
            spr(life, 'soul' + (j % 4), x, y, mix(20, 92, Math.sin(k * Math.PI)), {
              mid: 1,
              add: 1,
              a: Math.sin(k * Math.PI) * 0.75,
              flip: Math.sin(a) > 0,
              r: Math.cos(a) * 0.4
            });
          });
        }
      }
    }
  ];
  omen[5].stay = (r) => rooms[5].visors.forEach((v) => r.back.push(() => visor(v, 0.45)));
  omen[9].stay = (r) => hands(r, () => 1);
  omen[10].stay = (r) => {
    r.gods = 1;
    eyesOfGod(r);
  };

  // ---- under the tombs: the god's eyes and the river of souls between his ribs
  const abyss = {
    box: [-900, -1000, 3600, 6400],
    h0: -1400,
    R: 420,
    mx: 60,
    my: 106,
    flow: { d: [0.45, 0.9], v: 0.7, a: 26, fx: 0.012, fy: 0.006, gl: 0.6, c: [0.35, 0.8, 0.66], e: 0.95 }
  };
  const RIVER = [
    [0.215, 0.325],
    [0.27, 0.355],
    [0.25, 0.4],
    [0.3, 0.45],
    [0.29, 0.5],
    [0.36, 0.545],
    [0.45, 0.565],
    [0.6, 0.6],
    [0.66, 0.64],
    [0.6, 0.665],
    [0.7, 0.69],
    [0.62, 0.73],
    [0.52, 0.77],
    [0.4, 0.79],
    [0.36, 0.85],
    [0.42, 0.92]
  ];
  const souls = Array.from({ length: 16 }, (_, i) => ({ k: rnd(1), s: rnd(0.018, 0.036), o: rnd(-60, 60), n: i % 4, z: rnd(120, 250) }));
  let heart = 0;
  WORLD('desecrated_catacombs', {
    lift: { 7: 1.4 }, // his painting is dark: more light on the map
    bosses,
    places,
    way,
    rooms,
    omen,
    abyss,
    bridge: [
      null,
      'The grave stair',
      'The gnawed bridge',
      'The coffin scaffold',
      'The hook bridge',
      'The drowned stair',
      'The broken railing',
      'The thread bridge',
      'The hanging slabs',
      'The stair of bones',
      'The last procession'
    ],
    loops: ['rats', 'shuffle', 'gnaw', 'sob', 'tailor', 'whisper', 'chant', 'souls', 'bones'],
    hits: ['scream', 'bell'],
    bed: 'drip',
    order: [0, 1, 2, 4, 3, 5, 6, 8, 7, 9, 10],
    quiet: 'It is quiet now',
    listen: 'He is listening too.',
    firstLine: 'The soul sinks. Something down there opens an eye.',
    lastLine: 'Ten souls. Now he has enough to stand up.',
    sinkTo: [0.48, 0.825],
    run: [
      [1, 12, 26, 60],
      [2, 2],
      [3, 3],
      [5, 2],
      [6, 2],
      [8, 2],
      [9, 2]
    ].map((r) => ({ n: r[0], k: r[1], s: [r[2] || 24, r[3] || 48], z: 13, idle: 'rat0', run: ['rat1', 'rat2', 'rat3'], sh: 'life' })),
    fly: [{ n: 0, k: 9, r: [60, 220], h: [60, 190], z: 20, frames: ['bat0', 'bat1', 'bat2', 'bat3'], sh: 'life', c: [0.34, 0.38, 0.5] }],
    front: [
      ['roots', 60, 20, 380, 300],
      ['chains', 1120, 300, 340, 330, 0, 0.05],
      ['cage', 1010, 1290, 330, 230, 0, 0.05],
      ['roots', 1560, 1980, 380, 330],
      ['chains', 120, 1420, 400, 380, 0, 0.05],
      ['cage', 1160, 3010, 360, 260, 0, 0.05],
      ['chains', 1720, 2560, 330, 340, 0, 0.05],
      ['roots', 1700, 720, 400, 340],
      ['chains', 1640, 3300, 360, 380, 0, 0.05]
    ],
    tick() {
      heart = Math.pow(Math.max(0, Math.sin(T * 1.7)), 6);
    },
    deepOpt: () => ({ rk: 1 + heart * 0.05 }),
    deep(dt) {
      [
        [0.432, 0.808],
        [0.533, 0.841]
      ].forEach((e) => {
        const p = deepAt(e[0], e[1], abyss.h0 - 60),
          k = power * (0.75 + 0.25 * heart + 0.1 * nz(T * 6));
        glow(p[0], p[1], 430 * p[2], [0.22, 1, 0.62], Math.min(1, k * 0.85));
        glow(p[0], p[1], 150 * p[2], [0.5, 1.3, 0.9], Math.min(1.4, k * 1.7));
        const w = 74 * p[2] * Math.min(1.15, 0.35 + k);
        flare(p[0], p[1], w, w * 2.2, [0.95, 1.2, 1], Math.min(1.5, k * 2), 0.55);
        dot(p[0], p[1], w * 0.13, [0, 0.05, 0.03], Math.min(1, k * 1.5), 0);
      });
      for (const s of souls) {
        s.k += s.s * dt;
        if (s.k > 1) s.k -= 1;
        const q = along(RIVER, s.k),
          p = deepAt(q[0] + Math.sin(T * 0.7 + s.o) * 0.006, q[1] + s.o / 6400, abyss.h0 + 120),
          f = Math.cos(q[2]) < 0;
        spr(life, 'soul' + s.n, p[0], p[1], s.z * p[2], {
          mid: 1,
          add: 1,
          a: 0.55 * Math.sin(s.k * Math.PI) ** 0.5 * mix(1, 0.7, near),
          r: (f ? Math.PI + q[2] : q[2]) + (f ? 0.5 : -0.5) + 0.2 * Math.sin(T * 2 + s.o),
          flip: f
        });
      }
    },
    people() {
      const cw = Math.min(cur(), woken);
      // the dead under the chapel reach out; spiders come down on their threads
      if (wk[9] > 0.2 || cw === 8)
        [
          [0.24, 0.4],
          [0.2, 0.55],
          [0.26, 0.72],
          [0.78, 0.62],
          [0.42, 0.84],
          [0.7, 0.3]
        ].forEach((q, i) => {
          const k = Math.sin(T * 0.5 + i * 1.9);
          if (k < 0) return;
          const x = GEO.c9[0] + q[0] * GEO.c9[2],
            y = GEO.c9[1] + q[1] * GEO.c9[3],
            p = proj(x, y, heightIn(9, q[0], q[1]));
          spr(life, 'hand', p[0], p[1], 40 * p[2] * k, { cut: 1, c: [0.5, 1, 0.55], a: 0.85 * k });
        });
      if (wk[6] > 0.2)
        [
          [0.36, 0.2, 60],
          [0.6, 0.16, 90],
          [0.82, 0.24, 46]
        ].forEach((q, i) => {
          const l = q[2] * (0.55 + 0.45 * Math.sin(T * 0.4 + i * 2)),
            p = proj(GEO.c6[0] + q[0] * GEO.c6[2], GEO.c6[1] + q[1] * GEO.c6[3], 30);
          line(p[0], p[1], p[0], p[1] + l * p[2], 1.2, [0.7, 0.75, 0.65], 0.5, 0);
          spr(life, 'spider', p[0], p[1] + l * p[2], 20 * p[2], {
            mid: 1,
            r: Math.sin(T * 2 + i) * 0.2,
            c: litAt(GEO.c6[0] + q[0] * 640, GEO.c6[1] + q[1] * 640, 30, lit(6))
          });
        });
      // rings on black water
      if (wk[4] > 0.3)
        for (let i = 0; i < 5; i++) {
          const k = (T * 0.33 + i * 0.21) % 1,
            q = [
              [0.27, 0.5],
              [0.72, 0.46],
              [0.6, 0.74],
              [0.3, 0.66],
              [0.5, 0.3]
            ][i],
            p = proj(GEO.c4[0] + q[0] * 640, GEO.c4[1] + q[1] * 640, heightIn(4, q[0], q[1]));
          ringQ(p[0], p[1], 34 * k * p[2], 17 * k * p[2], [0.5, 0.7, 1], (1 - k) * 0.4);
        }
    },
    over() {
      // souls circle the last throne
      const f = footOf(10);
      for (let i = 0; i < 5; i++) {
        const a = T * 0.5 + i * 1.257,
          x = f[0] + Math.cos(a) * 170,
          y = f[1] - 60 + Math.sin(a) * 74,
          p = proj(x, y, 90 + 40 * Math.sin(T + i));
        if (p[1] < -60 || p[1] > VH + 60) continue;
        spr(life, 'soul' + (i % 4), p[0], p[1], 66 * p[2], {
          mid: 1,
          add: 1,
          a: 0.34 + wk[10] * 0.4,
          flip: -Math.sin(a) < 0,
          r: Math.sin(T * 2 + i) * 0.15
        });
      }
    },
    close() {
      if (near > 0.2)
        for (let i = 0; i < 2; i++) {
          const k = (T * 0.21 + i * 2.1) % 4.7;
          if (k > 1) continue;
          const x = mix(-60, VW + 60, i ? 1 - k : k),
            y = VH * (0.15 + 0.1 * i) + Math.sin(k * 9) * 34;
          spr(life, 'bat' + Math.floor((T * 13) % 4), x, y, 60, { mid: 1, c: [0.12, 0.12, 0.16], a: 0.93, r: Math.sin(k * 9) * 0.16 });
        }
    }
  });
})();
