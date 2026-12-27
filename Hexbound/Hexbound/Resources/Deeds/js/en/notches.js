// Ten notches of difficulty at a place (Art, 2026-12-27: "the mini-games must get harder, say ten levels").
// The server keeps which are open and what each pays (world-deeds.ts); here is what a notch changes in its game.
// `base` is the game as it was before there were notches: it is played when nobody named one, and in the shown round
// (js/demo.js). at[n - 1] is laid over it. `say` is the notch's own brief: what is wanted, in its own numbers.
// Something new enters a game on the tenth notch, in most of them on the fifth too. The odds were played through by a bot.
(function () {
  const HX = window.HX;
  const HALF = ' For a new notch carry off at least half.';
  HX.NOTCH = {
    // The puzzles whose boards are made ahead (scripts/deeds_levels.py): the notch picks the deck, the board says the rest.
    queens: { say: (p, b) => 'Place ' + (b.n === 5 ? 'five fighters' : b.n === 6 ? 'six fighters' : 'seven fighters') + ': one a row, one a column, one a land, and nobody touching.' + (b.given != null ? ' One stands already.' : '') + (b.void ? ' Nobody stands in a pit.' : '') },
    zip: { say: (p, b) => 'From the first lantern to the last, in order, through every clearing. Lanterns: ' + b.marks.length + '.' + (b.logs ? ' Go round the fallen trunks.' : '') },
    arrows: { say: (p, b) => 'Pull the roots with a free way ahead. ' + (b.lives === 1 ? 'The very first noise wakes the forest.' : 'The forest wakes at noise No.' + (b.lives || 3) + '.') },
    sort: { say: (p, b) => 'One kind in every cart. Kinds of load: ' + (new Set(b.carts.flat())).size + '.' + (b.dark ? ' Some of it is in crates: you see what it is when the crate is on top.' : '') },
    rivets: { say: (p, b) => 'Gather three by one master. Masters: ' + (new Set(b.rivets.map((r) => r.c))).size + ', places in the tray: ' + b.tray + '.' + (b.rivets.some((r) => r.rust) ? ' Scrape a rusty one first: whose it is, you cannot see.' : '') },

    // extra: slabs that lie about the yard besides the half-paved rows. small: no big slabs in the tray.
    blocks: { base: { goal: 5, extra: 0 }, at: [{ goal: 3, small: true }, { goal: 4, small: true }, {}, { extra: 3 }, { goal: 6, extra: 4 }, { goal: 7, extra: 5 }, { goal: 8, extra: 6 }, { goal: 8, extra: 8 }, { goal: 9, extra: 10 }, { goal: 10, extra: 12 }],
      say: (p) => 'Fill rows and columns, a full one sinks. To sink: ' + p.goal + '.' + (p.extra ? ' Odd slabs lie in the yard already.' : '') },
    merge: { base: { goal: 6, moves: 42, stone: [4, 3, 2, 2, 1, 1] }, at: [{ goal: 5, moves: 30, stone: [3, 2, 2, 1, 1] }, { moves: 50 }, {}, { moves: 34 },
      { goal: 7, moves: 56, stone: [5, 4, 4, 3, 2, 2] }, { goal: 7, moves: 50, stone: [5, 4, 4, 3, 2, 2] }, { goal: 7, moves: 36, stone: [6, 4, 4, 3, 2, 1] },
      { goal: 8, moves: 64, stone: [7, 5, 4, 4, 3, 2] }, { goal: 8, moves: 56, stone: [7, 5, 4, 4, 3, 2] }, { goal: 8, moves: 70, stone: [7, 5, 4, 4, 3, 2], jam: true }],
      say: (p) => 'Slide, and like sticks to like. Make the last bone of the ladder. Turns: ' + p.moves + '.' + (p.jam ? ' One cell is jammed.' : '') },
    // bones: how many cells each piece takes. lie: one number in the ground is a step too big.
    dig: { base: { strikes: 16, bones: [3, 2, 1] }, at: [{ bones: [3, 2] }, { bones: [3, 2], strikes: 14 }, {}, { strikes: 14 }, { strikes: 13 }, { bones: [3, 2, 2, 1], strikes: 20 }, { bones: [3, 2, 2, 1], strikes: 18 }, { bones: [3, 2, 2, 1], strikes: 17 }, { bones: [3, 2, 2, 1], strikes: 16 }, { bones: [3, 2, 2, 1], strikes: 18, lie: true }],
      say: (p) => 'The number in a pit: steps to the nearest bone. Pieces: ' + p.bones.length + ', strikes: ' + p.strikes + '.' + (p.lie ? ' One number lies: it is a step too big.' : '') },

    // links[i]: what the ring i takes with it, and which way.
    rings: { base: { spare: 8, links: [[[1, 1]], [[2, -1]], []] }, at: [{ spare: 10, links: [[[1, 1]], [], []] }, { spare: 12 }, {}, { spare: 4 },
      { links: [[[1, 1]], [[2, -1]], [[3, 1]], []] }, { links: [[[1, 1]], [[2, -1]], [[3, 1]], []], spare: 5 }, { links: [[[1, 1]], [[2, -1]], [[3, 1]], []], spare: 2 },
      { links: [[[1, 1]], [[2, -1]], [[3, 1]], [[4, -1]], []] }, { links: [[[1, 1]], [[2, -1]], [[3, 1]], [[4, -1]], []], spare: 4 }, { links: [[[1, 1], [3, 1]], [[2, -1]], [[3, 1]], [[4, -1]], []], spare: 5 }],
      say: (p) => 'Bring every mark under the pointer, the outer ring first. Rings: ' + p.links.length + '.' + (p.links[0].length > 1 ? ' The outer one drags two at once.' : '') },
    // pile: whose riddles. lies: how many lie in each.
    liar: { base: { pile: 'LIAR', rounds: 3, miss: 1, lies: 1 }, at: [{ rounds: 2 }, { miss: 2 }, {}, { miss: 0 }, { pile: 'LIAR4', miss: 2 }, { pile: 'LIAR4' }, { pile: 'LIAR4', miss: 0 }, { pile: 'LIAR5' }, { pile: 'LIAR5', miss: 0 }, { pile: 'LIAR52', lies: 2 }],
      say: (p) => ({ LIAR: 'Three speak, one lies.', LIAR4: 'Four speak, one lies.', LIAR5: 'Five speak, one lies.', LIAR52: 'Five speak, two lie. Name both.' })[p.pile] + (p.miss ? ' Mistakes allowed: ' + p.miss + '.' : ' No mistakes allowed.') },
    faces: { base: { want: 3, time: 34 }, at: [{ want: 2 }, { want: 2, time: 26 }, {}, { time: 28 }, { want: 4, time: 40 }, { want: 4, time: 34 }, { want: 5, time: 42 }, { want: 5, time: 36 }, { want: 6, time: 42 }, { want: 6, time: 46, dim: true }],
      say: (p) => 'Find in the ice those they look for: ' + p.want + '. Seconds: ' + p.time + ', a mistake eats four.' + (p.dim ? ' The signs are few: compare the faces.' : '') },
    // wide, true: how far off a pull may be to count, and to count as a clean one. beat: the ring's round, ms. drift: the mark moves.
    sword: { base: { wide: 28, clean: 12, beat: 1300 }, at: [{ wide: 40, clean: 16, beat: 1500 }, { wide: 34, clean: 14, beat: 1400 }, {}, { wide: 25, beat: 1200 }, { wide: 23, clean: 11, beat: 1100 }, { wide: 21, clean: 10, beat: 1050 }, { wide: 19, clean: 10, beat: 1000 }, { wide: 18, clean: 9, beat: 950 }, { wide: 17, clean: 9, beat: 900 }, { wide: 19, clean: 9, beat: 1100, drift: true }],
      say: (p) => 'Three pulls. Press when the ring lies on the dotted one.' + (p.drift ? ' The dotted one will not stand still.' : '') + HALF },
    // open: how long the eyes are open, ms. noise: crows and flashes. fake: somebody else's eyes, not to ring at.
    watch: { base: { open: 950, noise: 5, need: 4, fake: 0 }, at: [{ open: 1500, noise: 2 }, { open: 1200, noise: 3 }, {}, { open: 900, noise: 6 }, { open: 850, noise: 8 }, { open: 850, noise: 8, need: 5 }, { open: 780, noise: 9, need: 5 }, { open: 720, noise: 9, need: 5 }, { open: 660, noise: 10, need: 5 }, { open: 720, noise: 7, need: 5, fake: 4 }],
      say: (p) => 'The eyes open: ring the bell. Crows and flashes do not count. Points you need: ' + p.need + '.' + (p.fake ? ' Green eyes are somebody else\'s, do not ring at them.' : '') },
    // fall: the ground goes at the soonest, and how much later at the latest. warn: how long before that the cracks show, ms. fake: cracks that lie.
    hold: { base: { fall: 5200, more: 5600, warn: 900, fake: 0 }, at: [{ fall: 7600, more: 4000, warn: 1500 }, { fall: 6400, more: 5000, warn: 1200 }, {}, { warn: 800 }, { warn: 720 }, { warn: 660 }, { warn: 610 }, { warn: 560 }, { warn: 520 }, { fall: 6000, more: 5000, warn: 640, fake: 2 }],
      say: (p) => 'Hold as long as you can. The cracks begin: let go at once.' + (p.fake ? ' A thin crack lies: stand on.' : '') + HALF },
    // crab: how many of a hundred are crabs. stay: how long a find lies, ms.
    tide: { base: { time: 16, need: 6, full: 10, crab: 22, stay: 1250 }, at: [{ need: 5, full: 8, crab: 8, stay: 1500 }, { need: 5, full: 9, crab: 15, stay: 1400 }, {}, { need: 7, full: 11, crab: 24, stay: 1150 }, { need: 8, full: 12, crab: 28, stay: 1100 }, { need: 9, full: 13, crab: 30, stay: 1050 }, { need: 9, full: 13, crab: 33, stay: 950 }, { need: 10, full: 14, crab: 34, stay: 900 }, { need: 11, full: 15, crab: 36, stay: 850 }, { time: 14, need: 10, full: 14, crab: 40, stay: 850 }],
      say: (p) => 'Grab what glints. Finds you need: ' + p.need + '. Leave the crabs alone.' + (p.time < 16 ? ' The water comes back early.' : '') },
    // step: from one blow to the next, ms.
    vision: { base: { blows: 4, step: 1000 }, at: [{ blows: 3, step: 1100 }, { step: 1100 }, {}, { blows: 5 }, { blows: 6 }, { blows: 6, step: 850 }, { blows: 7, step: 850 }, { blows: 8, step: 800 }, { blows: 8, step: 650 }, { blows: 9, step: 500 }],
      say: (p) => 'Remember the blows and repeat them in order. Blows: ' + p.blows + '.' + (p.step < 700 ? ' The pool is in a hurry.' : ' The pool shows them once.') },

    // dice: how many the lock has. clue: Edric says how many times he struck the head.
    lock: { base: { dice: 4, tries: 5, clue: true }, at: [{ tries: 7 }, { tries: 6 }, {}, { tries: 4 }, { tries: 4, clue: false }, { dice: 5 }, { dice: 5, clue: false }, { dice: 5, tries: 4 }, { dice: 5, tries: 4, clue: false }, { dice: 5, tries: 3, clue: false }],
      say: (p) => 'Find the blows that lock the chest. Dice: ' + p.dice + ', tries: ' + p.tries + '.' + (p.clue ? '' : ' Edric is in a mood today and gives no clue.') },
    // note: the paper under the door says where the Hand stands.
    lock2: { base: { dice: 5, tries: 6, note: true }, at: [{ dice: 4 }, { dice: 4, tries: 5 }, {}, { tries: 5 }, { tries: 4 }, { tries: 4, note: false }, { dice: 6, tries: 5 }, { dice: 6, tries: 4 }, { dice: 6, tries: 4, note: false }, { dice: 6, tries: 3, note: false }],
      say: (p) => 'Find the faces of the lock. There is one Hand in it. Dice: ' + p.dice + ', tries: ' + p.tries + '.' + (p.note ? ' Read the note.' : ' There is no note today.') },
    // guards: the shield dice of each (H, C, L by face); pots: what is in the pot behind him. hide: how many of the last one's faces are covered.
    bridge: { base: { guards: [['HHHCCL'], ['HHCCLL'], ['HHCCLL', 'HCCLLL']], pots: [0.25, 0.56, 1] }, at: [{ guards: [['HHHCCC'], ['HHHCCL']], pots: [0.4, 1] }, { guards: [['HHHCCL'], ['CCCHHL'], ['HHCCLL']], pots: [0.2, 0.5, 1] }, {},
      { guards: [['HHHCCL'], ['HHCCLL'], ['HHCCLL', 'HHCCLL']] }, { guards: [['HHHCCL'], ['CCCHHL'], ['HHCCLL'], ['HHCCLL', 'HCCLLL']], pots: [0.15, 0.35, 0.6, 1] }, { guards: [['HHHCCL'], ['CCCHHL'], ['HHCCLL'], ['HHCCLL', 'HHCCLL']], pots: [0.15, 0.35, 0.6, 1] },
      { guards: [['HHHCCL'], ['HHCCLL'], ['CCCHHL'], ['HHCCLL', 'HCCLLL']], pots: [0.1, 0.3, 0.55, 1] }, { guards: [['HHHCCL'], ['CCCHHL'], ['LLLCCH'], ['HHCCLL'], ['HHCCLL', 'HCCLLL']], pots: [0.1, 0.2, 0.35, 0.6, 1] }, { guards: [['HHHCCL'], ['CCCHHL'], ['LLLCCH'], ['HHCCLL'], ['HHCCLL', 'HHCCLL']], pots: [0.1, 0.2, 0.35, 0.6, 1] },
      { guards: [['HHHCCL'], ['CCCHHL'], ['LLLCCH'], ['HHCCLL'], ['HHCCLL', 'HCCLLL']], pots: [0.1, 0.2, 0.35, 0.6, 1], hide: 3 }],
      say: (p) => 'Strike where his shield has the fewest. Guards: ' + p.guards.length + '. After each you may take yours.' + (p.hide ? ' The last one covers half of his faces.' : '') + HALF },
    // throws: yours in all. again: how often a hunter rerolls. hunters: how many sit there.
    poker: { base: { throws: 3, again: 1, hunters: 1 }, at: [{ throws: 4, again: 0 }, { again: 0 }, {}, { throws: 4, again: 2 }, { throws: 4, hunters: 2 }, { again: 2 }, { throws: 2 }, { hunters: 2 }, { throws: 4, again: 2, hunters: 2 }, { again: 2, hunters: 2 }],
      say: (p) => (p.hunters > 1 ? 'Two hunters. Beat them both.' : 'Make a hand higher than the hunter\'s.') + ' Your throws: ' + p.throws + '.' },
  };
  HX.TOP = 10;
  // What this go is played with.
  HX.tune = (ctx, id) => { const N = HX.NOTCH[id] || {}, n = ctx.demo ? 0 : ctx.notch; return Object.assign({}, N.base, n && N.at ? N.at[n - 1] : null); };
  // The deck of a notch; null where the go has none, or its board is not made ahead.
  HX.notchDeck = (id, n) => (n && window.HX_NOTCH_LEVELS && window.HX_NOTCH_LEVELS[id] && window.HX_NOTCH_LEVELS[id][n]) || null;
  HX.notchBrief = (ctx, id) => { const N = HX.NOTCH[id]; return ctx.notch && N ? N.say(HX.tune(ctx, id), HX.L[id]) : null; };
})();
