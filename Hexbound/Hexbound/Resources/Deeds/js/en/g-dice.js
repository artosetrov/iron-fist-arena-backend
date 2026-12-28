// Games played on the dice of the arena: two dice a fighter, three zones a die, no pips anywhere.
(function () {
  const HX = window.HX, { h, img, sfx, ZONES, ZRU, S: _ } = HX;
  const S = () => HX.S;
  const rz = () => HX.pick(ZONES);
  const dmg = (z) => (z === 'head' ? 2 : 1);

  // Spin a die for a while, then land it on a face.
  function spin(ctx, d, zone, ms, kit, pool) {
    d.classList.add('roll');
    const iv = ctx.every(() => HX.face(d, HX.pick(pool || ZONES), kit), 80);
    ctx.after(() => { clearInterval(iv); d.classList.remove('roll'); HX.face(d, zone, kit); sfx('dice_hit|dice_hit_2|dice_hit_3', 0.5); }, ms);
  }
  HX.spin = spin;

  // HP is shown in the game's own scale: one plain hit is 200.
  const U = 200;
  const bar = (cls) => { const i = h('i'), b = h('b'); const el = h('div.hpb' + (cls ? '.' + cls : ''), i, b); el.set = (v, m) => { i.style.width = Math.max(0, v) / m * 100 + '%'; b.textContent = Math.max(0, v) * U + ' / ' + m * U; }; return el; };

  // ---------- a fight, laid out as the game's dice duel ----------
  // Their two dice on top, yours below. Left lane: your strike against their guard. Right lane: their strike against yours.
  // Between the dice of a lane sits the verdict on a kit plate, with the coin of who strikes first. A tap on your own die rerolls it for one Focus.
  function fight(ctx, foe) {
    foe = foe || ctx.g;
    const me = { hp: 7, max: 7 }, en = { hp: foe.hp, max: foe.hp };
    let focus = 2, roll = null, busy = true, auto = false;
    const mon = img(foe.art, 'mon', foe.ru), fx = img('fx-slash', 'fx'), blood = img('fx-blood-burst', 'fx');
    const box = h('div.foe', mon, fx, blood), hpE = bar(), hpM = bar('me');
    const dEg = HX.die(null, true, { kit: 'tank' }), dEa = HX.die(null, false, { kit: 'rogue' }), dA = HX.die(null, false), dG = HX.die(null, true);
    dA.classList.add('mine'); dG.classList.add('mine');
    const v1 = h('div.vd'), v2 = h('div.vd'), fc = h('div.focus');
    const drawFocus = () => fc.replaceChildren('Focus ', ...[0, 1].map((i) => img(i < focus ? 'focus-crystal' : 'focus-crystal-empty')));
    ctx.body.append(hpE, box,
      HX.frame(h('div.tbl', h('div.ln', dEg, v1, dA, h('div.lb', 'Attack')), h('div.ln', dEa, v2, dG, h('div.lb', 'Guard'))), 'common', foe.art === 'c-waiter' ? 'arena-gold' : 'dungeon-gold'),
      h('div.row', hpM, fc));
    hpE.set(en.hp, en.max); hpM.set(me.hp, me.max); drawFocus();
    ctx.info(foe.line || 'Two fighters, two dice each, until one goes down.');
    sfx(foe.art === 'c-waiter' ? 'armor_clink' : 'creature_growl|creature_growl_3', 0.5); sfx('battle_start', 0.35);

    const put = (el, n, cls, t) => { el.className = 'vd ' + cls; el.replaceChildren(h('i.coin', n), h('span', t)); void el.offsetWidth; el.classList.add('flare'); };
    const verdict = () => {
      const hit = roll.a !== roll.eg, got = roll.ea !== roll.g;
      if (hit) put(v1, 1, roll.a === 'head' ? 'ember' : 'gold', (roll.a === 'head' ? 'Crit ' : 'Hit ') + dmg(roll.a) * U); else put(v1, 1, 'iron', 'Blocked');
      if (got) put(v2, 2, 'crimson', (roll.ea === 'head' ? 'Crit ' : 'Hit ') + dmg(roll.ea) * U); else put(v2, 2, 'cobalt', 'You blocked');
      dA.classList.toggle('can', focus > 0); dG.classList.toggle('can', focus > 0);
      ctx.info(focus > 0 ? 'Don\'t like the throw? Tap your die: a reroll for one Focus.' : 'No Focus left. All that is left is to strike.');
    };
    const buttons = () => {
      ctx.clear();
      ctx.btn('Auto', auto ? 'gold' : 'smoke', () => { auto = !auto; buttons(); if (auto && !busy && roll) resolve(); }, { snd: 'ui_toggle' });
      ctx.btn('Fight', '', resolve, { snd: 'swing_whoosh' }).disabled = busy || !roll;
    };
    function round() {
      if (ctx.over) return;
      busy = true; roll = { a: rz(), g: rz(), ea: rz(), eg: rz() }; v1.className = v2.className = 'vd'; sfx('dice_shake|dice_shake_2', 0.7);
      spin(ctx, dEg, roll.eg, 600, 'tank'); spin(ctx, dEa, roll.ea, 700, 'rogue'); spin(ctx, dA, roll.a, 800); spin(ctx, dG, roll.g, 900);
      buttons();
      ctx.after(() => { busy = false; verdict(); buttons(); if (auto) ctx.after(resolve, 700); }, 950);
    }
    function again(k, d) {
      if (!busy && roll && !focus && !ctx.over) sfx('focus_empty', 0.5);
      if (busy || !focus || !roll || ctx.over) return; busy = true; focus--; drawFocus(); sfx('combat_special', 0.3); sfx('dice_shake|dice_shake_2', 0.7); buttons();
      roll[k] = rz(); spin(ctx, d, roll[k], 500);
      ctx.after(() => { busy = false; verdict(); buttons(); }, 560);
    }
    dA.onclick = () => again('a', dA); dG.onclick = () => again('g', dG);
    function resolve() {
      if (busy || !roll || ctx.over) return; busy = true; buttons();
      dA.classList.remove('can'); dG.classList.remove('can');
      const hit = roll.a !== roll.eg, got = roll.ea !== roll.g;
      if (hit) { en.hp -= dmg(roll.a); fx.classList.remove('go'); void fx.offsetWidth; fx.classList.add('go'); mon.classList.add('shake'); sfx(roll.a === 'head' ? 'hit_critical|hit_critical_3' : 'hit_physical|hit_physical_2', 0.7); box.classList.toggle('crit', roll.a === 'head'); }
      else sfx('combat_block|combat_block_2', 0.6);
      hpE.set(en.hp, en.max);
      ctx.after(() => {
        mon.classList.remove('shake');
        if (en.hp <= 0) sfx('combat_death', 0.6);
        if (en.hp <= 0) return ctx.win({ text: foe.win || 'The winner is not honoured here. They count how much ran out.', sfx: 'battle_victory' });
        if (got) { me.hp -= dmg(roll.ea); blood.classList.remove('go'); void blood.offsetWidth; blood.classList.add('go'); ctx.body.classList.add('shake'); sfx('hit_rogue', 0.7); sfx('body_thud', 0.5); }
        else sfx('combat_shield', 0.45);
        hpM.set(me.hp, me.max);
        ctx.after(() => {
          ctx.body.classList.remove('shake');
          if (me.hp <= 0) return ctx.lose({ title: 'You went down', art: foe.art, text: foe.lose || 'She will not let you die. She needs you to come out tomorrow.', sfx: 'battle_defeat' });
          round();
        }, 480);
      }, 520);
    }
    buttons(); ctx.after(round, 500);
  }
  HX.games.fight = (ctx) => fight(ctx);
  HX.games.duel = (ctx) => fight(ctx, { ru: 'The One Who Waits', art: 'c-waiter', hp: 6, line: 'He sat here before you. His name on the board is one above yours.',
    win: 'He nodded and left. The blood went into the ground. The city will come up short today.', lose: 'He took what was his and said: "Tomorrow another will be here. He is worse."' });

  // ---------- the Bridge: one throw, one strike, three guards ----------
  HX.games.bridge = function (ctx) {
    // Who stands there and what his shield die has on it is the notch's (js/notches.js); what he says goes by that shield.
    const P = HX.tune(ctx, 'bridge'), Z = { H: 'head', C: 'chest', L: 'legs' }, NAME = ['First guard', 'Second guard', 'Third guard', 'Fourth guard'];
    const SAY = { HHHCCC: 'I leave the legs open. Who strikes there?', HHHCCL: 'I hold the shield high. A habit.', CCCHHL: 'They always go for the belly. I have learned.', LLLCCH: 'The last one went for the knee. Never again.', HHCCLL: 'I cover everything evenly. I do not care where.' };
    const last = P.guards.length - 1;
    const G = P.guards.map((dice, k) => ({ name: k === last ? 'The senior one' : NAME[k], pot: P.pots[k], hide: k === last ? P.hide || 0 : 0,
      dice: dice.map((d) => [...d].map((c) => Z[c])), say: dice.length > 1 ? 'I have two shields. The second I took off one like you.' : SAY[dice[0]] }));
    let i = 0, pot = 0, busy = false;
    // The whole bridge: in the game what the server pays for it (nothing at a place that has paid), else the sample.
    // The pot is counted in fives, as it is paid.
    const pay = HX.SRV ? (HX.SRV.pays ? HX.SRV.gold || 0 : 0) : ctx.g.pay.g * HX.D.AW;
    const inPot = () => Math.round(pot * pay / 5) * 5;
    const say = h('div.say', img('c-guard'), h('div')), faces = h('div'), big = h('div.row');
    const tell = (t) => ctx.info('Past: ' + i + ' of ' + G.length + '. At stake: ' + inPot() + '. ' + t);
    let zb = [];
    const art = img('c-guard', 'bigart'), GA = G.map((_, k) => (k === last ? 'c-guard3' : k % 2 ? 'c-guard2' : 'c-guard'));
    ctx.body.append(art, say, faces, big);
    function show() {
      const g = G[i]; busy = false; if (i) sfx('armor_clink', 0.4);
      say.lastChild.replaceChildren(h('b', g.name), g.say);
      art.src = say.firstChild.src = HX.A(GA[i]); art.classList.remove('in'); void art.offsetWidth; art.classList.add('in');
      faces.replaceChildren(...g.dice.map((d) => h('div.faces6', { style: { margin: '3px 0' } }, shown(d, g.hide).map((z) => (z ? HX.die(z, true, { cls: 'xs', kit: 'tank' }) : h('div.die.xs.g.shut', '?'))))));
      big.replaceChildren(...g.dice.map(() => HX.die(null, true, { kit: 'tank' })));
      zb = ctx.zones(strike);
      tell('Strike where the shield has least.');
    }
    // The covered faces are any of them: what is left says something, not all.
    function shown(d, hide) { const off = HX.shuffle(d.map((_, k) => k)).slice(0, hide || 0); return d.map((z, k) => (off.includes(k) ? null : z)); }
    function strike(z) {
      if (busy) return; busy = true; sfx('dice_shake|dice_shake_2', 0.7);
      const g = G[i], res = ctx.demo ? ['head'] : g.dice.map((d) => HX.pick(d));
      [...big.children].forEach((d, k) => HX.spin(ctx, d, res[k], 700 + k * 250, 'tank', g.dice[k]));
      zb.forEach((b, k) => { b.classList.toggle('gold', ZONES[k] === z); b.classList.toggle('iron', ZONES[k] !== z); });
      ctx.after(() => {
        if (res.includes(z)) {
          sfx('combat_shield', 0.55);
          return ctx.lose({ title: 'Caught', art: GA[i], text: 'The shield came up right there. The stake stays on the bridge, you walk back.', buyout: pot || 0 });
        }
        sfx('hit_physical|hit_physical_2', 0.7); pot = g.pot; i++;
        if (i === G.length) return ctx.win({ mult: 1, title: 'The bridge is yours', text: 'They all stepped aside. The elder says you could not do that in the arena. He is right: there they watch.' });
        tell('Claim it, or risk it for more.');
        ctx.clear();
        ctx.btn('Claim', 'gold', () => ctx.win({ mult: pot, title: 'Took your own', text: 'The clever one leaves the bridge on his own feet.' }), { snd: 'pouch_drop' });
        ctx.btn('Next', '', show, { snd: 'footstep_wood' });
      }, 700 + g.dice.length * 250 + 150);
    }
    show();
  };

  // ---------- Bones by the fire: poker on arena dice ----------
  HX.games.poker = function (ctx) {
    const F = [['head', 0], ['chest', 0], ['legs', 0], ['head', 1], ['chest', 1], ['legs', 1]];
    const NAMES = ['Nothing', 'Pair', 'Two pairs', 'Three of a kind', 'Full house', 'Four of a kind', 'Five of a kind'];
    const rank = (a) => { const c = {}; a.forEach((v) => { c[v] = (c[v] || 0) + 1; }); const s = Object.values(c).sort((x, y) => y - x).join(''); return { 5: 6, 41: 5, 32: 4, 311: 3, 221: 2, 2111: 1, 11111: 0 }[s]; };
    const rollN = () => HX.rnd(6);
    // The hunter throws once and keeps his best pair or better.
    const P = HX.tune(ctx, 'poker');
    const hand = () => {
      let a = [0, 0, 0, 0, 0].map(rollN);
      const cnt = {}; a.forEach((v) => { cnt[v] = (cnt[v] || 0) + 1; });
      const best = +Object.keys(cnt).sort((x, y) => cnt[y] - cnt[x])[0];
      for (let k = 0; k < P.again; k++) a = a.map((v) => (v === best ? v : rollN()));
      return a;
    };
    // Two of them: the better hand is the one to beat, and it lies on top.
    const hands = (ctx.demo ? [ctx.demo.hunter] : Array.from({ length: P.hunters }, hand)).sort((a, b) => rank(b) - rank(a)), hr = rank(hands[0]);
    const mk = (v, cls) => HX.die(F[v][0], !!F[v][1], { cls });
    let mine = [null, null, null, null, null], held = [0, 0, 0, 0, 0], left = P.throws, busy = false;
    const row = h('div.row.five'), title = h('div.pot');
    ctx.body.append(img('spot-bones', 'bigart'),
      ...hands.map((hn, k) => h('div.say', img(k ? 'npc-smith-face' : 'npc-mine-face'), h('div', h('b', (k ? 'Second: ' : 'Hunter: ') + NAMES[rank(hn)]), h('div.faces6', { style: { justifyContent: 'flex-start', marginTop: '4px' } }, hn.map((v) => mk(v, 'xs')))))),
      title, row);
    const dice = mine.map((_, i) => { const d = h('div.die.empty'); d.onclick = () => { if (mine[i] == null || !left || busy || left === P.throws) return; held[i] = !held[i]; d.classList.toggle('sel', !!held[i]); sfx(held[i] ? 'ui_equip' : 'ui_unequip', 0.4); }; row.append(d); return d; });
    function draw() {
      title.textContent = mine[0] == null ? 'Your hand' : 'You have: ' + NAMES[rank(mine)];
      ctx.clear();
      if (left) ctx.btn(left === P.throws ? 'Throw' : 'Reroll', '', throwIt);
      if (left < P.throws) ctx.btn('Stand', left ? 'smoke' : '', done, { snd: 'seal_stamp' });
      ctx.info('Throws: ' + left + '. ' + (left === P.throws ? 'Match as many faces as you can.' : left ? 'Tap the dice you keep.' : 'Nothing left to throw.'));
    }
    function throwIt() {
      if (busy) return; busy = true; sfx('dice_shake|dice_shake_2', 0.7); left--;
      dice.forEach((d, i) => {
        if (held[i]) return;
        mine[i] = ctx.demo ? ctx.demo.rolls.shift() : rollN(); d.className = 'die roll';
        const iv = ctx.every(() => { const v = rollN(); d.classList.toggle('g', !!F[v][1]); HX.face(d, F[v][0]); }, 80);
        ctx.after(() => { clearInterval(iv); d.className = 'die' + (F[mine[i]][1] ? ' g' : ''); HX.face(d, F[mine[i]][0]); sfx('dice_hit|dice_hit_2|dice_hit_3', 0.35); }, 500 + i * 90);
      });
      ctx.after(() => { busy = false; draw(); if (!left) ctx.after(done, 500); }, 1000);
    }
    function done() {
      const r = rank(mine);
      if (r > hr) ctx.win({ title: NAMES[r], text: 'The hunter looked at the dice, then at you. Then he made room by the fire.' });
      else if (r === hr) ctx.win({ mult: 0.2, title: 'Even', text: 'Hand to hand. The hunter shrugged and gave the stake back. Nearly all of it.' });
      else ctx.lose({ title: 'His hand is higher', text: 'He has ' + NAMES[hr].toLowerCase() + ', you have ' + NAMES[r].toLowerCase() + '. They have waited here for the thing three years. They had plenty of time to practise.' });
    }
    draw();
  };

  // ---------- the bone lock: a chest that opens to the right strikes ----------
  function lock(ctx, o) {
    const code = o.code, N = code.length, faces = o.faces;
    let tries = o.tries, cur = code.map((z, i) => (i < o.known ? z : null));
    const hist = h('div.hist'), row = h('div.row' + (N > 4 ? '.five' : '') + (N > 5 ? '.six' : ''));
    ctx.body.append(...[h('div.say', img(o.face), h('div', h('b', o.who), o.line)), o.note ? h('div.note', o.note) : null, hist, row].filter(Boolean));
    const slots = cur.map((z, i) => {
      const d = z ? HX.die(z, false) : h('div.die.empty');
      if (i < o.known) d.classList.add('ok');
      else d.onclick = () => { const k = faces.indexOf(cur[i]); cur[i] = faces[(k + 1) % faces.length]; d.className = 'die'; HX.face(d, cur[i]); sfx('dice_hit_3', 0.5, 0.85 + faces.indexOf(cur[i]) * 0.12); check.disabled = cur.includes(null); };
      row.append(d); return d;
    });
    const check = ctx.btn('Check', '', () => {
      const res = cur.map((z, i) => (z === code[i] ? 'ok' : null)), pool = {};
      code.forEach((z, i) => { if (res[i] !== 'ok') pool[z] = (pool[z] || 0) + 1; });
      cur.forEach((z, i) => { if (res[i]) return; if (pool[z]) { res[i] = 'mid'; pool[z]--; } else res[i] = 'no'; });
      hist.append(h('div.row', cur.map((z, i) => HX.die(z, false, { cls: 'sm.' + res[i] }))));
      while (hist.children.length > 4) hist.firstChild.remove();
      tries--; sfx('chain_rattle', 0.6);
      if (res.every((r) => r === 'ok')) { sfx(o.open || 'chest_open', 0.8); return ctx.win({ title: o.winTitle, text: o.winText, loot: o.loot(), wait: 700 }); }
      if (!tries) sfx('dungeon_gate_close', 0.6);
      if (!tries) return ctx.lose({ title: 'The lock held', art: 'icon-padlock', text: o.loseText });
      draw();
    });
    check.disabled = true;
    function draw() { ctx.info('Tries: ' + tries + '. Tap a die to change its face.'); }
    draw();
  }
  HX.games.lock = function (ctx) {
    // The fifth die of a high notch is kept like the rest of the order: the same until the chest opens.
    const P = HX.tune(ctx, 'lock'), s = S(), code = P.dice === 4 ? s.code : s.code.concat(s.codeFive = s.codeFive || HX.pick(ZONES)), n = code.filter((z) => z === 'head').length;
    lock(ctx, { code, faces: ZONES, tries: P.tries, known: s.codeKnown, who: 'Edric the Proud', face: 'c-edric',
      line: (!P.clue ? 'Remember it yourself. Forty years I have been telling it, and nobody wrote it down.' : n ? 'I hit him in the head ' + ['', 'once', 'twice', 'three times', 'four times', 'five times'][n] + '. Write that down. The others will tell you it was them.' : 'I never struck him in the head. Up there it was all settled anyway.') + (s.codeKnown ? ' I see the pool has already blabbed the start to you.' : ''),
      winTitle: 'The chest is open', winText: 'Inside is the little finger. Warm. Edric goes on telling how he tore its owner apart.',
      loseText: 'Edric says locks were more honest in his day. The sea will give the trail back at the next low tide.',
      // Opened: it is shut again with another order, and the pool is asked anew.
      loot: () => { s.fingers.pinky = 1; s.code = HX.newCode(s.code); s.codeKnown = 0; s.codeFive = null; return [{ img: 'crest-hand-base', t: 'the little finger', cls: 'new' }, { img: 'loot-arcane-scroll', t: 'the receipt' }]; } });
  };
  HX.games.lock2 = function (ctx) {
    const P = HX.tune(ctx, 'lock2'), s = S(), own = s.codes2 = s.codes2 || {};
    const code = P.dice === 5 ? s.code2 : (own[P.dice] = own[P.dice] || HX.nightCode(P.dice)), k = code.indexOf('hand') + 1;
    lock(ctx, { code, faces: ['head', 'chest', 'legs', 'hand'], tries: P.tries, known: 0, open: 'dungeon_door_open', who: 'The night shift', face: 'npc-mine-face',
      line: 'Knocking comes from behind the door. Steady, as by the quota.', note: P.note && '"The quota is met. The Hand stands ' + ['', 'first', 'second', 'third', 'fourth', 'fifth', 'sixth'][k] + '. Do not knock. Do not open. Gormag."',
      winTitle: 'The gallery is open', winText: 'The shift is in place. Working. The finger lies on a crate, the ring is gone from it already. So is Gormag.',
      loseText: 'The knocking behind the door stopped. Then it began again. The shift does not like its count broken.',
      loot: () => { s.fingers.ring = 1; if (P.dice === 5) s.code2 = HX.newCode2(s.code2); else delete own[P.dice]; return [{ img: 'crest-hand-base', t: 'the ring finger', cls: 'new' }]; } });
  };
})();
