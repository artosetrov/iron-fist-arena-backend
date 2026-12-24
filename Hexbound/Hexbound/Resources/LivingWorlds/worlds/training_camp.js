// Training Camp: tents and duckboards on the back of something that sleeps in a black swamp. The way climbs its spine to the skull.
(() => {
const CALM = { d: [1, .3], v: .3, a: 3, fx: .13, fy: .06, gl: .3, c: [.5, .62, .5] };
const bosses = [
  { place: 'The Dummy Yard', lore: 'Nobody remembers who made the eleventh dummy. There were only ten posts.', eye: [1.3, .75, .15], glow: .6, rig: RIG([[.45, .2, .15, .008, .005, .08, .9], [.16, .28, .13, .012, .014, .14, 1.3, 1], [.83, .3, .16, .01, .012, .09, 1.1, 2], [.5, .5, .2, 0, .006, 0, .9, .4], [.28, .88, .09, 0, .01, .06, 1.6, 0, 1], [.8, .86, .09, 0, .01, .06, 1.6, 1.6, 1]]) },
  { place: 'The Scrap Smithy', lore: 'The smith threw away one armour a day. One night the heap asked for more.', eye: [1.3, .5, .12], rig: RIG([[.61, .17, .1, .006, .004, .06, .8], [.3, .18, .16, .004, .008, .02, 1, .5], [.15, .68, .15, .01, .01, .05, 1, 1.2], [.83, .7, .18, .01, .012, .06, .8, 2], [.5, .36, .2, 0, .007, 0, 1]]) },
  { place: 'The Old Cellar', lore: 'They kept the supplies here. Now something keeps the men who came for them.', eye: [.35, 1.4, .3], glow: .3, rig: RIG([[.65, .3, .22, .004, .014, .02, 1.4], [.42, .58, .12, .008, .006, .08, 1.1, 1], [.07, .8, .1, .012, .02, .1, 2.3, 0, 1], [.2, .5, .1, .01, .016, .08, 1.9, 1, 1], [.93, .76, .1, .012, .02, .1, 2.1, 2, 1], [.85, .42, .1, .008, .012, .06, 1.7, 3], [.38, .73, .07, .01, 0, .14, 2.8], [.68, .85, .1, .008, .018, .08, 2.5, 2.4, 1]]) },
  { place: 'The Fallen Row', lore: 'The first fighters lie here. The camp needed a guard and did not ask them twice.', eye: [1.4, .6, .2], rig: RIG([[.58, .25, .14, .007, .006, .07, 1], [.2, .25, .16, .018, .012, .1, 1.4, 1], [.15, .62, .13, .01, .012, .07, .9, 2], [.52, .82, .12, .012, .01, .04, .9, 2], [.8, .45, .16, .008, .01, .04, .8, .6]]) },
  { place: 'The Burnt Kitchen', lore: 'Dinner was late once. Since then the cook’s fire has had its own opinion.', eye: [1.5, .7, .15], flame: 1, glow: .5, fire: [1.3, .9, .6], float: .5, rig: RIG([[.42, .38, .13, .008, .01, .1, 1.7], [.15, .4, .1, .016, .02, .12, 2, 1], [.37, .1, .1, .02, .016, .2, 1.7, 2], [.65, .16, .11, .02, .02, .2, 1.9, 3], [.84, .36, .17, .016, .03, .14, 3.1, .5], [.86, .68, .13, .024, .012, .16, 2.2, 1]]) },
  { place: 'The Crow Field', lore: 'He was hung up to scare the crows. They stayed to watch him practise.', eye: [1.4, .9, .3], float: .7, rig: RIG([[.45, .16, .15, .01, .006, .08, .9], [.1, .28, .14, .01, .012, .06, 1.2, 1], [.86, .18, .14, .016, .02, .14, 1.4, 2], [.14, .6, .14, .024, .01, .1, 1.3, .7], [.86, .6, .14, .024, .01, .1, 1.3, 2.2], [.5, .88, .12, .012, .008, .04, .8, 1]]) },
  { place: 'The Blind House', lore: 'Every new fighter had to cross this house without a light. Somebody still counts them.', eye: [1.3, 1.3, 1.6], rig: RIG([[.63, .14, .1, .01, .008, .1, 1], [.17, .5, .16, .014, .014, .08, .8, 1], [.86, .62, .16, .016, .014, .1, .9, 2], [.3, .92, .2, .024, 0, .05, 1.1], [.62, .92, .18, .024, 0, .05, 1.3, 2], [.45, .3, .18, 0, .012, 0, 1, .5]]) },
  { place: 'The Old Gate', lore: 'The order was to hold the gate until morning. Nobody has told him about the mornings.', eye: [1.3, .7, .25], glow: .22, rig: RIG([[.42, .23, .1, .005, .004, .05, .8], [.72, .5, .25, .006, .008, .02, .7, 1], [.4, .7, .13, .012, .012, .09, .9, 2], [.2, .3, .15, 0, .007, 0, .8, .4]]) },
  { place: 'The Sick Tent', lore: 'The healers left in one night. They took the medicine and left the patient.', eye: [.6, 1.2, .3], rig: RIG([[.47, .15, .13, .01, .006, .08, .8], [.86, .22, .14, .014, .018, .12, 1.1, 1], [.14, .6, .18, .008, .012, .04, .7, 2], [.5, .5, .2, .004, .012, 0, 1.2, .5]]) },
  { place: 'The First Arena', lore: 'They built the ring between its teeth. The Warden says it was the only level ground.', eye: [1.4, .5, .2], rig: RIG([[.49, .18, .11, .005, .005, .05, .9], [.18, .4, .18, .016, .01, .05, 1.1, 1], [.88, .45, .18, .02, .012, .06, 1.2, 2], [.52, .76, .15, .008, .008, .03, .8, .4], [.84, .82, .14, .014, .006, .08, 1.3, 2], [.5, .4, .18, 0, .006, 0, .9]]) }
];
const D = [1, .92, .74];
const places = [
  { day: [.9, .88, .78], view: [.5, .5], title: [.5, .3], flow: CALM },
  { foot: [.52, .55], size: 222, day: D, flow: CALM },
  { foot: [.5, .56], size: 234, day: [1.02, .88, .72], flow: CALM, more: [[.4, .3, .6, 210, [1.4, .62, .22], .7, .5]] },
  { foot: [.5, .54], size: 226, day: [.86, .9, .84], flow: CALM, mist: .4 },
  { foot: [.47, .63], size: 222, day: [.72, .82, 1.06], flow: CALM, mist: .55, more: [[.52, .2, .9, 420, [.5, .66, 1.15], .95, .1]] },
  { foot: [.45, .58], size: 214, day: [1.04, .88, .7], flow: CALM },
  { foot: [.44, .53], size: 226, day: [.94, .82, 1.06], flow: CALM, mist: .4, more: [[.26, .57, .5, 190, [.85, .5, 1.4], .9, .4], [.6, .2, .9, 360, [.62, .4, 1], .7, .15]] },
  { foot: [.52, .66], size: 230, day: [.7, .77, .94], flow: CALM, mist: .5 },
  { foot: [.5, .59], size: 236, day: [.96, .9, .8], flow: CALM },
  { foot: [.52, .55], size: 236, day: [.86, 1, .72], flow: CALM, mist: .5, more: [[.55, .2, .6, 260, [.66, 1.1, .32], .9, .4]] },
  { foot: [.5, .595], size: 300, day: [1.04, .84, .76], flow: CALM, mist: .25, more: [[.55, .4, .5, 420, [1.3, .5, .26], .8, .4]], opt: () => ({ rig: skull() }) }
];
const way = [
  { in: [[.2, .68], [.32, .58]], s: [.5, .55], out: [[.62, .45], [.78, .38], [.92, .36]] },
  { in: [[.17, .77], [.2, .68], [.25, .6]], s: [.34, .57], out: [[.6, .47], [.7, .4], [.79, .34], [.9, .29]] },
  { in: [[.13, .87], [.2, .79], [.28, .72], [.35, .64]], s: [.305, .6], out: [[.26, .51], [.18, .48], [.1, .47]] },
  { in: [[.9, .44], [.82, .45], [.75, .53]], s: [.68, .57], out: [[.5, .66], [.36, .7], [.28, .75], [.2, .8]] },
  { in: [[.9, .76], [.8, .7], [.7, .66]], s: [.65, .6], out: [[.74, .48], [.82, .41], [.9, .36]] },
  { in: [[.12, .83], [.19, .76], [.27, .69]], s: [.3, .61], out: [[.5, .67], [.66, .56], [.8, .6], [.94, .63]] },
  { in: [[.05, .53], [.16, .54], [.24, .52]], s: [.3, .53], out: [[.41, .42], [.42, .33], [.47, .24]] },
  { in: [[.37, .86], [.39, .78]], s: [.36, .7], out: [[.33, .56], [.25, .45], [.16, .38], [.07, .34]] },
  { in: [[.93, .53], [.83, .55], [.74, .58]], s: [.68, .61], out: [[.5, .5], [.36, .43], [.3, .36], [.25, .3], [.108, .3375]] },
  { in: [[.84, .82], [.77, .74], [.7, .66]], s: [.67, .59], out: [[.74, .46], [.82, .37], [.9, .31]] },
  { in: [[.15, .86], [.22, .78], [.28, .7]], s: [.33, .62], out: [] }
];
const rooms = [null,
  { foot: [.5, .665], size: 384, day: D, rim: [1.15, .7, .28], torch: [1.3, .85, .45], more: [[.5, .4, .2, 480, [1.3, .75, .3], .9, .6]], mist: .15 },
  { foot: [.5, .665], size: 404, day: [1.02, .88, .72], rim: [1.25, .56, .22], torch: [1.25, .8, .45], more: [[.54, .35, .2, 380, [1.4, .65, .25], .9, .5]], mist: .15 },
  { foot: [.5, .64], size: 392, day: [.88, .92, .86], rim: [.6, 1.05, .75], torch: [1.1, .9, .6], more: [[.5, .16, .2, 460, [.6, .78, .95], 1.05, .1], [.5, .39, .1, 300, [.35, .55, .5], .7, .3]], mist: .35 },
  { foot: [.5, .63], size: 392, day: [.72, .82, 1.08], rim: [.6, .85, 1.35], torch: [.95, .88, .8], more: [[.5, .31, .05, 620, [.62, .8, 1.25], 1.35, .1]], mist: .7 },
  { foot: [.5, .68], size: 384, day: [1.04, .88, .7], rim: [1.35, .6, .18], torch: [1.25, .8, .45], more: [[.5, .5, .3, 420, [1.4, .7, .25], 1, .7]], mist: .15 },
  { foot: [.46, .635], size: 392, day: [.94, .84, 1.06], rim: [1, .55, 1.5], torch: [1.1, .85, .7], more: [[.5, .36, .05, 640, [.85, .5, 1.3], 1.15, .3], [.43, .46, .4, 230, [.9, .5, 1.5], 1, .5]], mist: .35, burnC: [2, .8, 2.4] },
  { foot: [.5, .69], size: 400, day: [.72, .78, .94], rim: [.8, .9, 1.15], torch: [.8, .82, .95], more: [[.5, .48, .05, 640, [.8, .9, 1.05], 1.5, .15]], mist: .55 },
  { foot: [.5, .69], size: 404, day: [.96, .9, .8], rim: [1.2, .72, .3], torch: [1.2, .82, .5], more: [[.5, .5, .3, 380, [1.4, .75, .3], 1, .5]], mist: .25 },
  { foot: [.5, .665], size: 404, day: [.88, 1, .72], rim: [.75, 1.2, .35], torch: [1.05, .95, .55], more: [[.5, .42, .2, 480, [.8, 1.15, .36], 1.15, .4]], mist: .5 },
  { foot: [.5, .655], size: 410, day: [1.04, .84, .76], rim: [1.35, .48, .24], torch: [1.2, .78, .5], more: [[.5, .42, .15, 480, [1.3, .5, .26], 1, .4]], mist: .25 }
];
rooms.forEach((r) => { if (r) r.flow = { d: [.1, -1], v: .5, a: 3, fx: .2, fy: .12, gl: .3, c: [.7, .8, .6] }; });
rooms[9].flow = { d: [0, -1], v: .5, a: 4, fx: .3, fy: .2, gl: .9, c: [.75, 1.1, .3], e: 1 };
const G = [.35, 1.3, .3];
const omen = [null,
  // one of the dummies is a little closer every time the light goes out
  { len: 4.6, amb: 'creak', cues: [[1, () => { SND.hush('creak', .05); SND.play('torch_ignite', .5, 0, .5); }], [1.35, 'cloth_rustle', .8, 0, .7], [2.1, 'torch_ignite', .5, 0, .5], [2.45, 'cloth_rustle', 1, 0, .6], [3.15, 'torch_ignite', .6, 0, .5], [3.5, () => { thump(.8); SND.play('dungeon_boss_appear', .9); SND.play('wood_splinter', .8); }]],
    run(r, p) {
      const far = p < 1.2 ? 0 : p < 2.3 ? 1 : p < 3.45 ? 2 : 3; r.amb = .5;
      [[1, 1.35], [2.1, 2.45], [3.15, 3.5]].forEach((e) => V.dark(r, p, e[0], e[1], .08));
      if (far < 3) { r.u = [.56, .45, .5][far]; r.v = [.5, .56, .62][far]; r.scale = [.3, .5, .86][far]; r.sp = far === 2 ? .15 : 0; r.eye = far === 2 ? 1.5 * ss(2.7, 2.9, p) : .05; r.sil = [.35, .3, .55][far]; }
      else { r.amb = mix(.5, AMB, ss(3.5, 4, p)); r.scale = 1.24 - .24 * ss(3.5, 3.95, p); r.sp = 2 - ss(3.6, 4.4, p); V.flash(r, p, 3.5, [1, .75, .35], .5); r.shake = at(p, 3.5, .5) * .9; V.look(r, p, 3.4, 3.9); }
    } },
  // the scrap heap puts itself together
  { len: 5, amb: 'forgefire', cues: [[.4, 'chain_rattle', .6, -.4], [.8, 'armor_clink', .7, .5, .8], [1.2, 'armor_clink_2', .8, -.5, .8], [1.6, 'chain_rattle', .7, .3, .8], [2, 'armor_clink', .9, 0, .65], [2.4, 'armor_clink_2', 1, -.2, .6], [2.8, 'anvil_strike', .7], [3.3, () => { SND.play('dragon_breath', .5, 0, 1.2); SND.play('creature_growl_3', 1, 0, .7); }], [3.75, () => { thump(1); SND.play('anvil_strike', 1, 0, .7); }]],
    run(r, p) { V.build(r, p, .4, .15, 1.15); const u = ss(3.2, 3.7, p); r.amb = mix(.34, AMB, u); r.wake = mix(.5, 1, u); r.torch = mix(.5, 1, u); r.sil = mix(.35, 0, u); V.look(r, p, 3.2, 4); r.scale = p < 3.75 ? 1 : 1.14 - .14 * ss(3.75, 4.2, p); r.dy = p > 3.45 && p < 3.75 ? -34 * Math.sin((p - 3.45) / .3 * Math.PI) : 0; r.shake = (p < 3 ? .12 * ss(.3, 1, p) : 0) + at(p, 3.75, .7) * 1.05; if (p > 3.75 && p < 3.85) burst(.5, .69, 10, [[1, .6, .2], [.7, .5, .35]], { up: 1 }); } },
  // green eyes, a river of small spiders, then the mother on a thread
  { len: 5, amb: 'skitter', cues: [[1.4, 'teeth_clatter', .6], [2.9, () => { SND.hush('skitter', .05); SND.hush('tension', .1); }], [3.3, 'armor_clink_2', .7, 0, 1.6], [3.75, () => { SND.mood(1, .2); thump(.9); SND.play('dungeon_boss_appear_2', 1, 0, 1.1); SND.play('acid_hiss', .7); }]],
    run(r, p) {
      const u = ss(3.7, 4.1, p); r.amb = mix(.14, AMB, u); r.wake = mix(.2, 1, u); r.torch = mix(.3, 1, u); r.sil = 1 - u; V.eyes(r, p, [[.2, .3], [.3, .24], [.74, .27], [.84, .33], [.16, .43], [.88, .44], [.36, .36], [.64, .35], [.26, .52, 1.4], [.78, .55, 1.4]], G, .3, 3.2, 3);
      V.swarm(r, p, .9, { n: 46, gap: .035, d: 1.25, f: ['spider'], s: [5, 74], wide: 150, tall: 60, from: [.5, .42], c: [.75, .95, .7], fps: 1 }); V.drop(r, p, 3.75, .55, 760, 30); V.look(r, p, 3.3, 4.2, 1.6);
      if (p > 3.2) r.back.push(() => { const q = RM.at; line(q[0] + 30, 0, q[0] + 30, q[1] - q[2] * .9, 3, [.85, .92, .85], 1 - ss(3.9, 4.5, p), 0); });
    }, stay(r) { for (let j = 0; j < 3; j++) r.front.push(() => { const l = VH * (.16 + .1 * j + .04 * Math.sin(T * .5 + j * 2)), x = VW * [.12, .86, .7][j]; line(x, 0, x, l, 1.2, [.7, .78, .7], .5, 0); spr(life, 'spider', x, l, 26, { mid: 1, r: Math.sin(T * 2 + j) * .2, c: [.3, .36, .3] }); }); } },
  // the grave opens under the moon
  { len: 5, amb: 'gale', cues: [[.5, 'rock_crumble', .5], [1.1, 'bone_crunch', .7, 0, .9], [1.7, 'debris_settle', .7], [2.1, 'bone_crunch', .8, -.4], [2.5, 'bone_crunch', .9, .4, .9], [2.9, 'teeth_clatter', .8], [3.4, () => { SND.play('swing_whoosh', 1, 0, .8); SND.play('creature_growl', .8, 0, .9); }], [3.7, () => { thump(.9); SND.play('dungeon_boss_appear', .9); }]],
    run(r, p) {
      const u = ss(3.5, 3.9, p); r.amb = mix(.22, AMB, u); r.wake = mix(.4, 1, u); r.torch = mix(.2, 1, u); r.sil = 1 - .9 * ss(2.8, 3.8, p); r.mist = .9; [[.44, .635], [.56, .64], [.38, .66], [.62, .665]].forEach((q, j) => { const k = ss(1 + j * .22, 1.6 + j * .22, p) * (1 - ss(2.7, 3, p)); if (k > 0) r[j > 1 ? 'front' : 'back'].push(() => { const s = rp(q[0], q[1]); spr(life, 'hand', s[0], s[1] + 4, 74 * k * RM.q.k, { c: [.7, .72, .66], cut: 1, r: Math.sin(T * 5 + j * 2) * .14, flip: j % 2 }); }); });
      V.rise(r, p, 2.2, 3.5, [.35, .5, .8], .95); V.look(r, p, 2.9, 4); r.shake = (p > .4 && p < 3.4 ? .16 : 0) + at(p, 3.7, .5) * .8; r.scale = 1.1 - .1 * ss(3.7, 4.1, p); if (p > .5 && p < 3.4 && Math.random() < .5) burst(.5, .635, 1, [.5, .42, .32], { up: 1, w: 90, v: [60, 260] });
    } },
  // a flame with a sense of humour jumps from pot to pot
  { len: 5, amb: 'crackle', cues: [[.3, 'torch_ignite', .8, -.6, 1.4], [.8, 'torch_ignite', .8, .6, 1.5], [1.25, 'ui_tap_heavy', .8, .6, .6], [1.3, 'torch_ignite', .8, -.4, 1.6], [1.75, 'armor_clink_2', .7, -.4, 1.4], [1.8, 'torch_ignite', .9, .3, 1.7], [2.4, () => { SND.hush('crackle', .05); SND.play('acid_hiss', .8); }], [3.1, () => { SND.play('finale_burst', 1); SND.play('dragon_breath', .8, 0, 1.3); SND.play('creature_growl', .9, 0, 1.6); }], [3.6, () => thump(.6)]],
    run(r, p) {
      const b = at(p, 3.1, .8); r.amb = p < 2.35 ? .34 : p < 3.1 ? .08 : mix(.6, AMB, ss(3.2, 3.9, p)); r.wake = p < 2.35 ? .7 : p < 3.1 ? .18 : 1; r.lamp = 1 + b; r.boil = 1 + b * 3; r.torch = p < 3.1 ? .3 : 1; V.orb(r, p, [[.3, .12, .28], [.8, .86, .27], [1.3, .1, .49], [1.8, .9, .5], [2.35, .5, .42]], [1.3, .62, .16], 1.1, 90);
      const f = clamp((p - 3.1) / .5, 0, 1); r.a = p > 3.1 ? 1 : 0; r.v = mix(.5, .68, f); r.dy = -330 * Math.sin(f * Math.PI) * (1 - f * .2); r.scale = mix(.4, 1, f); r.burn = 1 - ss(3.1, 3.7, p); V.flash(r, p, 3.1, [1, .6, .2], .75, .35); V.waves(r, p, [3.1], .5, .45); r.shake = b * .9; V.look(r, p, 3.1, 4.2); if (p > 3.1 && p < 3.25) burst(.5, .43, 16, [[1, .6, .2], [1, .8, .3]], { v: [200, 700] });
    } },
  // he hangs on his post until the lightning looks away
  { len: 5.2, amb: 'crows', cues: [[.9, () => { SND.play('thunder_rumble_2', 1); }], [2, () => { SND.play('thunder_rumble_3', 1); SND.hush('crows', .1); }], [2.9, () => { SND.play('thunder_rumble', 1); SND.play('bolt_zap', .8); SND.hush('tension', .05); }], [3.7, () => { SND.mood(1, .2); SND.play('dungeon_boss_appear_2', 1); SND.play('caw', 1); SND.play('magic_spark', .8); }]],
    run(r, p) {
      const L = at(p, .9, .5) + at(p, 2, .5) + at(p, 2.9, .4) + at(p, 3.7, .5), on = p > 3.65; r.amb = on ? mix(.5, AMB, ss(3.7, 4.2, p)) : .13 + L * .5; r.wake = on ? 1 : .25; r.torch = on ? 1 : .2; r.a = on ? 1 : 0; [[.9, .5], [2, .5], [2.9, .4], [3.7, .4]].forEach((e) => V.flash(r, p, e[0], [.8, .65, 1], .45, e[1]));
      if (p < 2.55) V.copy(r, .5, .485, .46, { sil: 1 - .55 * L, eye: p > 1.9 ? 1.2 : .1, dy: 0, sp: 0, rim: .4 + L, light: [.5, .42, .6] }); V.bolt(r, p, 2.9, VW * .2, 0, VW * .5, VH * .5, [.7, .5, 1.3], .3, 4); V.bolt(r, p, 3.7, VW * .84, 0, VW * .56, VH * .4, [.7, .5, 1.3], .3, 4);
      V.swarm(r, p, 3.65, { n: 30, gap: .018, d: 1.05, f: ['crow1', 'crow2', 'crow3', 'crow2'], sh: 'own', s: [26, 190], up: 1, wide: 160, tall: 200, from: [.46, .5], c: [.5, .46, .6], fps: 13 }); if (on) { r.scale = 1.2 - .2 * ss(3.7, 4.2, p); r.shake = at(p, 3.7, .6) * .8; } V.look(r, p, 3.65, 4.5);
    } },
  // somebody crosses the bright door. Then the door goes out
  { len: 5.2, amb: 'chimes', cues: [[.7, 'swing_whoosh_2', .3, -.5, .6], [1.5, 'footstep_wood', .5, .5, .7], [2.3, () => { SND.hush('chimes', .3); SND.hush('tension', .2); }], [2.7, 'footstep_wood_2', .7, 0, .6], [3.1, 'footstep_wood_3', 1, 0, .5], [3.6, () => { SND.mood(1, .1); SND.play('dungeon_boss_appear_2', 1, 0, .8); SND.play('creature_growl_2', .9, 0, .6); }]],
    run(r, p) {
      const out = ss(2, 2.4, p) * (1 - ss(3.6, 4.1, p)); r.amb = mix(.34, .015, out); r.wake = 1 - out; r.torch = .9 * (1 - out); if (p < 1.9) { [[.65, .42, 1], [1.4, .58, -1]].forEach((e) => { const k = (p - e[0]) / .42; if (k > 0 && k < 1) V.copy(r, mix(e[1], 1 - e[1], k), .6, .34, { sil: 1, sp: 1.5, rim: .2 }); }); r.a = 0; }
      else if (p < 3.6) { r.a = ss(2.6, 2.7, p); r.scale = p < 3.05 ? .5 : .92; r.v = p < 3.05 ? .62 : .69; r.sil = 1; r.rim = .12; r.eye = 2.2; r.dx = Math.sin(p * 30) * 2; } else { V.body(r, p, 3.65, .5); r.scale = 1.34 - .34 * ss(3.6, 4.2, p); r.shake = at(p, 3.6, .7) * .9; r.amb = mix(.3, AMB, ss(3.6, 4.3, p)); V.flash(r, p, 3.6, [.8, .9, 1], .5); V.look(r, p, 3.5, 4.4); }
    } },
  // he walks in from the gate. Slowly: he has time
  { len: 5.2, amb: 'crackle', cues: [[.7, () => { thump(.45); SND.play('chain_rattle', .4); }], [1.4, () => thump(.6)], [2.1, () => { thump(.75); SND.play('armor_clink', .6); }], [2.8, () => thump(.9)], [3.7, () => { SND.play('anvil_strike', 1, 0, .6); SND.play('dungeon_gate_close', 1); SND.play('dungeon_boss_appear', .9, 0, .8); }]],
    run(r, p) { const L = [.7, 1.4, 2.1, 2.8]; V.walk(r, p, L, .52, .3); V.steps(r, p, L, .5); const u = ss(2.9, 3.7, p); r.amb = mix(.2, AMB, u); r.wake = mix(.45, 1, u); r.sil = 1 - u; r.torch = mix(.25, 1, u); V.look(r, p, 1.4, 4.2, 1.2); r.shake += at(p, 3.7, .7) * 1.1; if (p > 3.4 && p < 3.7) r.dy = -20 * Math.sin((p - 3.4) / .3 * Math.PI); V.waves(r, p, [3.7], .5, .66, .7); if (p > 3.7 && p < 3.8) burst(.62, .7, 8, [1, .8, .5], { up: 1 }); } },
  // something gets out of the bath
  { len: 5.4, amb: 'flies', cues: [[.6, 'acid_hiss', .6], [1.3, 'acid_hiss', .7, 0, .8], [2.2, () => { SND.play('creature_growl_2', .8, 0, .6); SND.play('potion_use', .8, 0, .6); }], [2.9, () => thump(.5)], [3.4, () => thump(.7)], [3.9, () => { thump(1); SND.play('creature_growl_3', 1, 0, .6); SND.play('dungeon_boss_appear_2', .8, 0, .7); }]],
    run(r, p) {
      const u = ss(3.7, 4.3, p); r.amb = mix(.36, AMB, u); r.wake = mix(.7, 1, u); r.torch = mix(.4, 1, u); r.boil = 2; if (p < 2.5) { const k = V.rise(r, p, .9, 2.4, [.5, 1, .2], .5); r.v = .475; r.scale = .46; r.dy *= .8; r.sil = .75; if (p > .9 && Math.random() < .8) burst(.5, .44, 1, [.6, 1, .25], { up: 1, w: 26, v: [40, 220], g: 260 }); if (k > .5) r.eye = .8; } else { const L = [2.9, 3.4, 3.9]; V.walk(r, p, L, .5, .46); V.steps(r, p, L, .5); r.sil = .75 * (1 - u); r.eye = .8 * (1 - .8 * u) + .1; r.dx += Math.sin(p * 2.6) * 14 * (1 - u); }
      r.shake += at(p, 3.9, .6) * .6; if (p > 3.9 && p < 4) burst(.5, .68, 8, [.6, 1, .25], { up: 1 });
    }, stay(r) { fliesOver(r); } },
  // the drums, the torches, the crowd that is not there, and the man himself
  { len: 6.2, amb: 'crowd', cues: [[.3, 'war_drums', 1], [1.5, 'war_drums', 1], [2.7, 'war_drums_2', 1], [3.6, () => { SND.hush('crowd', .1); SND.hush('tension', .1); }], [4.2, () => { SND.mood(1, .1); SND.play('swing_whoosh', 1, 0, .6); }], [4.5, () => { thump(1); SND.play('crowd_roar', 1); SND.play('gong_hit', .8); SND.play('dungeon_boss_appear', 1, 0, .8); }], [5.2, 'epic_horn_fanfare', .7]],
    run(r, p) { const b = at(p, .3, .5) + at(p, 1.5, .5) + at(p, 2.7, .6); r.wake = ss(.3, .45, p) * .3 + ss(1.5, 1.65, p) * .35 + ss(2.7, 2.85, p) * .4; r.lamp = 1 + b * .7; const hush = ss(3.5, 3.8, p) * (1 - ss(4.45, 4.6, p)); r.wake *= 1 - .8 * hush; r.amb = p < 4.45 ? (.1 + .12 * r.wake + b * .08) * (1 - .6 * hush) : AMB; r.torch = p < 4.45 ? .15 : 1; V.drop(r, p, 4.5, .34, 900, 0); r.shake += b * .28; V.body(r, p, 4.5, .35); V.look(r, p, 4.4, 5.6, 1.6); V.flash(r, p, 4.5, [1, .6, .35], .6); V.waves(r, p, [4.5, 4.7], .5, .66); if (p > 4.5 && p < 4.62) burst(.5, .665, 14, [.8, .45, .32], { up: 1, w: 120, v: [160, 520] }); } }
];
function fliesOver(r) { r.front.push(() => { for (let j = 0; j < 14; j++) { const a = T * (2 + nz(j) * 2) + j * 2.4, q = RM.at; dot(q[0] + Math.cos(a) * q[2] * (.2 + .2 * nz(T * .6 + j)), q[1] - q[2] * (.75 - .2 * nz(T * .5 + j * 3)) + Math.sin(a * 1.7) * 20, 1.5, [.05, .05, .03], .9, 0); } }); }
// ---- the beast. It breathes about four times a minute
let up = 0, jaw = 0, snakeT = 5, snake = null; const breath = () => sin(T * .42);
const skull = () => [[.55, .2, .26, 0, -.012 * up - .02 * jaw - .0025 * breath(), 0, 0], [.42, .72, .2, 0, .016 * jaw, 0, 0]];
const EYES = [[.425, .2], [.665, .2]];
const abyss = { box: [0, 0, 3000, 5333], h0: -110, R: 190, mx: 66, my: 116, flow: { d: [.8, .4], v: .26, a: 7, fx: .03, fy: .012, gl: .3, c: [.48, .6, .5] } };
WORLD('training_camp', {
  lift: { 6: 1.13, 7: 1.5 },   // his painting is dark: more light on the map
  bosses, places, way, rooms, omen, abyss,
  bridge: [null, 'The rope bridge', 'The scrap bridge', 'The cellar bridge', 'The mourners’ bridge', 'The cook’s bridge', 'The crow bridge', 'The blind bridge', 'The watch bridge', 'The bridge behind the gate', 'The bridge of teeth'],
  rises: 'is laid', rest: 'The lamps stay lit. Only ash and your sword are left.', loops: ['swamp', 'creak', 'skitter', 'chimes', 'flies', 'crows'], hits: ['caw'], bed: 'swamp', bedVol: .5,
  go: 'Go in', deeper: 'Move on', last: 'Look up', hello: 'Drag to look around. The torch follows your finger.', quiet: 'The camp is empty', listen: 'It breathes in.',
  firstLine: 'The soul runs up the spine. Far ahead something breathes in.', lastLine: 'The camp was never built on a hill.', sinkTo: [.513, .185, 60, .5],
  clear: [.012, .018, .012], deepAmb: [.7, .78, .7], deepNear: .5, deepFog: [.03, .045, .034], deepMist: .55, fogC: [.045, .06, .05], under: [.05, .1, .06], haze: .5, mistC: [.07, .095, .075], mistH: -90, supAmb: [.8, .86, .8], sway: 3.2, lv: [.62, .66, .58, .4, .3], pad: [60, 110, 60, 300], calm: 0,
  birth: { fx: 'planks', ms: 1900, snd: ['footstep_wood', 'wood_splinter', 'footstep_wood_2', 'cloth_rustle', 'footstep_wood_3'], end: 'body_thud', dust: [.5, .42, .3] }, pace: 4,
  look: { vig: .64, gain: [1.02, 1, .95] }, moth: ['own', 'moth'],
  air: [{ n: 34, s: [.7, 1.5], c: [.7, 1.1, .45], a: .5, vx: 4, vy: -3, sway: 26, tw: 1.3, halo: 5 }, { n: 22, s: [.5, 1.1], c: [.8, .8, .7], a: .14, vx: 9, vy: 4, sway: 10 }], airIn: [{ n: 26, s: [.5, 1.3], c: [.85, .75, .55], a: .22, vx: 5, vy: -6, sway: 14, tw: .8 }],
  hide: [[1062, 2170, 1215, 2320]],
  run: [[0, 3], [4, 3], [5, 2], [8, 2], [9, 4]].map((e) => ({ n: e[0], k: e[1], s: [30, 52], z: 17, hop: 15, idle: 'toad', run: ['toad', 'toad1'], fps: 5 })).concat([{ n: 7, k: 5, s: [26, 60], z: 13, idle: 'rat0', run: ['rat1', 'rat2', 'rat3'], sh: 'life' }, { n: 3, k: 6, s: [18, 40], z: 12, idle: 'spider', run: ['spider'], sh: 'life' }]),
  fly: [{ n: 6, k: 6, sit: [[.24, .19], [.8, .19], [.53, .08], [.64, .11], [.36, .3], [.7, .6]], r: [110, 260], h: [90, 200], z: 26, frames: ['crow1', 'crow2', 'crow3', 'crow2'], idle: 'crow', snd: 'caw', fps: 11 }, { n: 4, k: 3, sit: [[.12, .12], [.72, .1], [.58, .12]], r: [110, 240], h: [90, 190], z: 25, frames: ['crow1', 'crow2', 'crow3', 'crow2'], idle: 'crow', snd: 'caw', fps: 11 }, { n: 10, k: 4, sit: [[.45, .09], [.62, .08], [.84, .1], [.14, .44]], r: [200, 380], h: [140, 260], z: 27, frames: ['crow1', 'crow2', 'crow3', 'crow2'], idle: 'crow', snd: 'caw', fps: 11 }, { n: 8, k: 2, sit: [[.2, .11], [.56, .13]], r: [120, 240], h: [90, 190], z: 25, frames: ['crow1', 'crow2', 'crow3', 'crow2'], idle: 'crow', snd: 'caw', fps: 11 }],
  tick(dt) { up += ((won >= 10 ? 1 : 0) - up) * Math.min(1, dt * 1.2); jaw = Math.max(0, jaw - dt * .5); },
  deepRig: (t) => { const b = sin(t * .42), k = 1 + power; return [[.7, .45, .15, .0035 * b * k, 0, 0, 16 * b], [.3, .47, .14, -.0035 * b * k, 0, 0, 14 * b], [.1, .38, .1, sin(t * .31) * .003 * k, sin(t * .5) * .002, sin(t * .37) * .03 * k], [.93, .64, .1, sin(t * .27 + 2) * .003 * k, 0, sin(t * .33 + 1) * .03 * k], [.72, .74, .16, 0, sin(t * .36) * .003 * k, 0], [.4, .92, .14, sin(t * .33 + 1) * .004 * k, 0, 0]]; },
  deep(dt) {
    // the swamp serpent: three arches and a wake
    snakeT -= dt; if (snakeT < 0 && !snake) { const a = rnd(6.28); snake = { x: cam.x + rnd(-220, 220), y: cam.y + rnd(-260, 260), a: rnd() < .5 ? 0 : Math.PI, t: 0 }; snakeT = rnd(8, 15); } if (snake) { snake.t += dt; const L = 5.5, k = snake.t / L, d = Math.cos(snake.a); if (k > 1) snake = null; else for (let i = 0; i < 3; i++) { const q = ss(0, .18, k - i * .07) * (1 - ss(.72, .92, k - i * .04)), x = snake.x + d * (snake.t * 46 - i * 74), y = snake.y + Math.sin(snake.t * 1.3 + i) * 9, p = proj(x, y, -60), h = 62 * (1 - i * .16) * q * (.8 + .2 * Math.sin(snake.t * 3.4 + i * 1.7)); if (q <= 0) continue; ringQ(p[0], p[1], 66 * p[2], 20 * p[2], [.45, .55, .5], .3 * q); spr(own, 'snake', p[0], p[1] + 4 * p[2], h * p[2], { flip: d < 0, c: mul(W.deepAmb, .62) }); } }
  },
  over() { const k = clamp(power * .28 - .06, 0, .35) + up * (.85 + .15 * nz(T * 5)); if (k > .02) EYES.forEach((e) => { const q = GEO.c10, p = proj(q[0] + e[0] * q[2], q[1] + (e[1] - .012 * up) * q[3], heightIn(10, e[0], e[1])); glow(p[0], p[1], 120 * p[2], [1.2, .42, .1], k); glow(p[0], p[1], 44 * p[2], [1.5, .8, .3], k); if (up > .4 && Math.random() < .3) ember(q[0] + e[0] * q[2] + rnd(-20, 20), q[1] + e[1] * q[3], 60, [1, .5, .15], { l: 1.6, vy: rnd(-70, -30) }); }); },
  close() { if (near > .25) { const k = (T * .16) % 3.1; if (k < 1) spr(own, 'crow' + (1 + Math.floor(T * 9 % 3)), mix(-70, VW + 70, k), VH * .16 + Math.sin(k * 7) * 26, 74, { mid: 1, c: [.09, .1, .1], a: .92, r: Math.sin(k * 7) * .1 }); } },
  stir() { SND.play('creature_growl', .3, 0, .4); tween(2400, (k) => { shake = .2 * Math.sin(k * Math.PI); }); },
  async finale(w) { const q = GEO.c10; say('It was built on something that sleeps.', 4200); await w(fly({ x: q[0] + q[2] * .53, y: q[1] + q[3] * .3, z: ZH() * .72, h: 0 }, 2600)); SND.play('dragon_roar', 1, 0, .6); SND.play('gong_hit', .7); jaw = 1; tween(2600, (k) => { shake = .55 * (1 - k); }); dust(60, [.5, .47, .36]); await w(pause(2600)); await w(fly(whole(), 3000)); await w(pause(1200)); }
});
})();
