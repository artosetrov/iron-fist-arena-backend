// A round shown before the first go: a gauntlet plays the real game on a small board of its own, a line says what it does.
// Art, 2026-12-27: "it is not clear how to play; show a first quick round, so the base of the game is clear".
//
// It is the game itself, not a film of it: HX.games[id] runs on a second ctx (`ctx.demo` is its level), so a change in a
// game changes what is shown. Nothing in it is won, paid or kept: the hero's state is a copy, win and lose go nowhere.
(function () {
  const HX = window.HX, { h, img, sfx } = HX;
  const STOP = {};
  const mid = (el) => { const b = el.getBoundingClientRect(); return [b.left + b.width / 2, b.top + b.height / 2]; };

  // level: what the game reads instead of chance (ctx.demo). L, D, S: pieces of HX.L, HX.D and the hero's state, for the time of
  // the round. play(k): the round. The boards are not the day's boards: nothing here gives an answer away.
  HX.DEMO = {
    queens: { L: { n: 4, lands: [[0, 0, 0, 0], [0, 0, 0, 1], [2, 2, 3, 1], [2, 2, 3, 3]], sol: [1, 3, 0, 2] }, play: async (k) => {
      const c = k.all('.q .cell');
      k.say('Tap a square: a fighter stands there.'); await k.tap(c[1]); 
      k.say('His row, column, land and the squares around him went dark. Nobody else may stand there.'); await k.wait(2300);
      k.say('Put one on the dark: both turn red.'); await k.tap(c[6]); await k.wait(1100);
      k.say('Another tap takes him off.'); await k.tap(c[6]); await k.wait(700);
      k.say('Fill the light squares until everyone stands.'); await k.tap(c[7]); await k.wait(300); await k.tap(c[8]); await k.wait(300); await k.tap(c[14]);
    } },
    zip: { L: { n: 4, path: [[0, 0], [1, 0], [2, 0], [3, 0], [3, 1], [2, 1], [1, 1], [0, 1], [0, 2], [0, 3], [1, 3], [1, 2], [2, 2], [3, 2], [3, 3], [2, 3]], marks: [0, 5, 9, 15] }, play: async (k) => {
      const c = k.all('.zp .cell'), p = k.L.path.map(([r, x]) => c[r * 4 + x]);
      k.say('Put your finger on lantern 1 and draw without lifting.'); await k.to(p[0]); await k.wait(700);
      await k.drag(p.slice(0, 6), 190);
      k.say('Lanterns go in order: 1, 2, 3.'); await k.drag(p.slice(5, 11), 190);
      k.say('Walk every square. None may be left empty.'); await k.drag(p.slice(10, 15), 260);
      k.say('Step on the last lantern last. That is the win.'); await k.wait(900); await k.drag(p.slice(14), 260);
    } },
    arrows: { L: { w: 4, h: 4, roots: [{ d: 'R', cells: [[1, 0], [1, 1]] }, { d: 'U', cells: [[2, 2], [1, 2]] }, { d: 'D', cells: [[2, 0], [3, 0]] }, { d: 'R', cells: [[3, 2], [3, 3]] }] }, play: async (k) => {
      const r = k.all('.root');
      k.say('A root goes where its spike points.'); await k.tap(r[3]); await k.wait(700);
      k.say('Another root blocks this one. That is noise: three and you lose.'); await k.tap(r[0]); await k.wait(1500);
      k.say('First pull the one in the way.'); await k.tap(r[1]); await k.wait(600); await k.tap(r[0]); await k.wait(400); await k.tap(r[2]);
    } },
    blocks: { level: { slabs: [0, 1, 5] }, play: async (k) => {
      const lay = async (n, i, w) => { const c = k.all('.bl .cell'), a = c[i].getBoundingClientRect(), st = c[1].getBoundingClientRect().left - c[0].getBoundingClientRect().left; await k.carry(k.all('.tray .pc')[n], [a.left + w * st / 2, a.top + st + 46]); };
      k.say('Drag a slab from below into the gap.'); await k.wait(400); await lay(0, 7 * 8 + 4, 1);
      k.say('The row is full: it sinks and makes room.'); await k.wait(1500);
      k.say('Columns work the same. You need five.'); await lay(1, 6 * 8 + 3, 2); await k.wait(700);
    } },
    merge: { level: { stone: [4, 3, 2, 2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] }, play: async (k) => {
      const b = k.one('.mg');
      k.say('Swipe sideways: everything slides that way.'); await k.swipe(b, -1); await k.wait(900);
      k.say('Two of a kind fuse into the next one up.'); await k.swipe(b, -1); await k.wait(900); await k.swipe(b, -1); await k.wait(800);
      k.say('Reach the last bone in the top row before the turns run out.'); await k.to(k.one('.steps img:last-child')); await k.wait(1500);
    } },
    mines: { level: { husks: [3, 4, 10, 19, 26, 33, 35] }, play: async (k) => {
      const c = k.all('.mn .cell'), b = k.all('.st-foot button');
      k.say('Tap to open floorboards. The first is always quiet.'); await k.tap(c[36]); await k.wait(900);
      k.say('A number: how many husks sit around that square.'); await k.to(c[31]); await k.wait(1700);
      k.say('Know where one sits? Mark it.'); await k.tap(b[0]); await k.tap(c[26]); await k.wait(500); await k.tap(b[0]);
      k.say('Claim your loot and leave at any time. Touch two and you run with half.'); await k.wait(1500); await k.tap(b[1]);
    } },
    dig: { level: { part: { 14: 't-claw', 15: 't-claw', 16: 't-claw', 26: 't-bone', 32: 't-bone', 5: 't-skull' } }, play: async (k) => {
      const c = k.all('.dg .cell');
      k.say('Strike with the pick. The number is how many steps to the nearest bone.'); await k.tap(c[12]); await k.wait(1500);
      k.say('Two steps. Closer: now one.'); await k.tap(c[13]); await k.wait(1100);
      k.say('Found it. The claw lies in a line, three squares.'); await k.tap(c[14]); await k.wait(500); await k.tap(c[15], 1); await k.tap(c[16], 1); await k.wait(700);
      k.say('Then the bone, two squares, and the skull, one. You have sixteen strikes.'); await k.wait(1400);
    } },
    sort: { L: { cap: 4, carts: [[0, 0, 0, 1], [1, 1, 1, 2], [2, 2, 2, 0], []], best: 4 }, play: async (k) => {
      const c = (i) => k.all('.cartcol')[i], mv = async (a, b) => { await k.tap(c(a)); await k.tap(c(b)); await k.wait(250); };
      k.say('A tap lifts the top piece, a second tap drops it into an empty cart.'); await mv(2, 3); await k.wait(500);
      k.say('Or onto one of its own kind.'); await mv(1, 2); await k.wait(400); await mv(0, 1);
      k.say('Done when every cart holds one kind.'); await mv(3, 0);
    } },
    rivets: { L: { w: 300, h: 330, tray: 5, plates: [{ x: 60, y: 130, w: 180, h: 130, z: 0 }, { x: 80, y: 60, w: 180, h: 110, z: 1 }], rivets: [{ x: 90, y: 230, p: 0, c: 0 }, { x: 210, y: 230, p: 0, c: 1 }, { x: 150, y: 150, p: 0, c: 1 }, { x: 110, y: 85, p: 1, c: 0 }, { x: 230, y: 85, p: 1, c: 0 }, { x: 230, y: 145, p: 1, c: 1 }] }, play: async (k) => {
      const r = k.all('.rv button.rvt');
      k.say('A tap drops a rivet into the tray below.'); await k.tap(r[3]); await k.wait(400); await k.tap(r[4]); await k.wait(500);
      k.say('Three of a colour leave by themselves. Fill the tray and you lose.'); await k.tap(r[0]); await k.wait(1500);
      k.say('Take every rivet off a plate and it falls, baring what is under it.'); await k.tap(r[5]); await k.wait(1100); await k.tap(r[2]); await k.wait(300); await k.tap(r[1]);
    } },
    rings: { play: async (k) => {
      const r = k.all('.rg .r'), rim = (i) => { const b = r[i].getBoundingClientRect(); return [b.left + b.width * (i ? 0.82 : 0.9), b.top + b.height / 2]; };
      k.say('Bring all three marks under the pointer.'); await k.to(k.one('.needle')); await k.wait(1300);
      k.say('Turn the outer ring. The middle one goes with it.'); await k.tap(r[0], 0, rim(0)); await k.wait(300); await k.tap(r[0], 1, rim(0)); await k.wait(800);
      k.say('The middle one turns the inner one back.'); await k.tap(r[1], 0, rim(1)); await k.wait(900);
      k.say('The inner one turns alone. Leave it for last.'); await k.tap(r[2], 0, rim(2)); await k.wait(400);
    } },
    liar: { D: { LIAR: [{ rule: 'Exactly one lies.', say: [['Thorgul', 'npc-mine-face', 'Snirk keeps a shop.'], ['Snirk', 'npc-merchant-face', 'I never sold a thing in my life.'], ['Gretta', 'npc-dungeon-face', 'I bought a rope from Snirk.']], liar: 1, why: 'Two say he trades. He is the liar.' }] }, play: async (k) => {
      const s = k.all('button.say');
      k.say('Read the rule first: how many of them lie.'); await k.wait(1600);
      k.say('These two say the same thing.'); await k.to(s[0]); await k.wait(800); await k.to(s[2]); await k.wait(900);
      k.say('This one argues with both. Tap the liar.'); await k.tap(s[1]); await k.wait(1500);
    } },
    faces: { D: { FACES: [{ i: 9, who: 'Old Umber', face: 'npc-sage-face', ask: 'A knight. Never took the helmet off.' }, { i: 5, who: 'Thorgul', face: 'npc-mine-face', ask: 'A wolf. Snarling.' }, { i: 9, who: 'Thorgul', face: 'npc-mine-face', ask: 'A knight. Never took the helmet off.' }] }, play: async (k) => {
      k.say('Read who is wanted and what he looks like.'); await k.to(k.one('.say')); await k.wait(1600);
      k.say('Only one wears a helmet. Tap him.'); await k.tap(k.one('[data-i="9"]')); await k.wait(700);
      k.say('Three times, before dark. A mistake eats time.'); await k.wait(700); await k.tap(k.one('[data-i="5"]')); await k.wait(600);
    } },
    sword: { play: async (k) => {
      const b = k.one('.st-foot button'), r = k.one('.ringfx');
      k.say('The gold ring closes in on the dotted one.'); await k.to(b); await k.wait(1500);
      k.say('When they meet, press. Three times.');
      for (let n = 0; n < 3; n++) { await k.till(() => Math.abs(parseFloat(r.style.width) - 78) < 6); await k.press(b); await k.wait(500); }
    } },
    watch: { level: { night: [[1700, 'eyes'], [3500, 'crow'], [6000, 'eyes']] }, play: async (k) => {
      const b = k.one('.st-foot button'), eyes = () => k.one('.eyes').classList.contains('on');
      k.say('Watch the cave. When the eyes open, ring the bell at once.'); await k.to(b);
      await k.till(eyes); await k.wait(180); await k.press(b); await k.wait(900);
      k.say('A crow or a flash: leave it alone.'); await k.till(() => k.one('.crow')); await k.wait(1500);
      k.say('Eyes again: ring.'); await k.till(eyes); await k.wait(180); await k.press(b); await k.wait(700);
    } },
    hold: { play: async (k) => {
      const b = k.one('.holdbtn');
      k.say('Press and hold. The longer you stand, the bigger the reward.'); await k.hold(b);
      await k.till(() => k.one('.meter i').offsetWidth > k.one('.meter').offsetWidth * 0.29);
      k.say('Past the first notch. From here it pays.');
      await k.till(() => k.one('.crack.on'));
      k.say('Cracks! Let go at once or you fall.'); await k.wait(350); await k.let(b); await k.wait(1500);
    } },
    tide: { play: async (k) => {
      const seen = new Set(); let next = null, got = 0;
      k.say('Grab everything that glints before the water is back.');
      while (got < 5) {
        await k.till(() => (next = k.all('.glint').find((g) => !seen.has(g)))); seen.add(next);
        if (/crab/.test(next.firstChild.src)) { k.say('Leave the crab: it costs two seconds.'); await k.wait(1500); k.all('.glint').forEach((g) => seen.add(g)); k.say('Go on until the water is back.'); continue; }
        await k.tap(next, 1); got++;
      }
      await k.wait(400);
    } },
    vision: { S: { code: ['head', 'legs', 'chest', 'legs'] }, play: async (k) => {
      k.say('Watch and remember. The pool shows four strikes, once.'); await k.till(() => k.all('.acts button').length);
      const z = k.all('.acts button');
      k.say('Now repeat them in the same order.'); await k.tap(z[0]); await k.wait(200); await k.tap(z[2]); await k.wait(200); await k.tap(z[1]); await k.wait(200); await k.tap(z[2]);
    } },
    bridge: { play: async (k) => {
      k.say('The faces of his shield. Mostly heads, legs only once.'); await k.to(k.one('.faces6')); await k.wait(2300);
      k.say('Strike where the shield comes up least: the legs.'); await k.tap(k.all('.acts button')[2]); await k.wait(1500);
      k.say('Through. Take the pot, or risk it for more.'); await k.wait(1700); await k.tap(k.all('.st-foot button')[0]);
    } },
    poker: { level: { hunter: [0, 0, 1, 2, 4], rolls: [2, 5, 2, 0, 2, 4, 2] }, play: async (k) => {
      const d = () => k.all('.row.five .die'), b = (i) => k.all('.st-foot button')[i];
      k.say('The hunter has a pair. Get more of a kind than that.'); await k.wait(1400); await k.tap(b(0)); await k.wait(1200);
      k.say('Three of a kind. Tap them: they stay.'); await k.tap(d()[0]); await k.tap(d()[2]); await k.tap(d()[4]);
      k.say('Throw the rest again.'); await k.tap(b(0)); await k.wait(1300);
      k.say('Four beat a pair. Enough.'); await k.wait(600); await k.tap(b(1));
    } },
    lock: { S: { code: ['chest', 'head', 'legs', 'head'], codeKnown: 0 }, play: (k) => lock(k, [1, 1, 3, 2], [[0, 1], [3, 2]]) },
    lock2: { S: { code2: ['head', 'hand', 'legs', 'chest', 'head'] }, play: (k) => lock(k, [1, 4, 3, 1, 2], [[3, 1], [4, 3]]) },
  };
  async function lock(k, first, fix) {
    const d = k.all('.st-body>.row .die'), b = k.one('.st-foot button');
    k.say('A tap on a die turns its face. Set them all.');
    for (let i = 0; i < first.length; i++) for (let n = 0; n < first[i]; n++) await k.tap(d[i], n ? 2 : 1);
    await k.tap(b);
    k.say('Green is right. Yellow is in the lock, but elsewhere. Grey is not in it at all.'); await k.to(k.one('.hist .row')); await k.wait(3000);
    k.say('Leave the green, swap the yellow.');
    for (const [i, n] of fix) for (let m = 0; m < n; m++) await k.tap(d[i], m ? 2 : 0);
    await k.tap(b); await k.wait(300);
  }

  // ---------- the show ----------
  const TIP = [0.587, 0.985], HAND = [50, 105];
  HX.demo = function (ctx, id, next) {
    const then = () => { ctx.resume(); next(); };
    const st = document.getElementById('stage'), box = st.getBoundingClientRect(), D = HX.DEMO[id];
    const brief = st.querySelector('.st-brief'), was = [brief, ctx.body, ctx.foot], tall = brief ? brief.offsetHeight : 0;
    const S0 = HX.S, L0 = HX.L[id], D0 = {}; let go = null;
    ctx.pause(); st.classList.add('demo');

    function round() {
      let dead = false; const timers = [];
      const line = h('span', { 'aria-live': 'polite' }), hand = img('guide-gauntlet', 'dm-hand');
      const me = Object.assign(Object.create(ctx), { ti: [], iv: [], off: [], raf: 0, dead: false, over: false, paused: false, notch: 0, demo: JSON.parse(JSON.stringify(D.level || {})),
        body: h('div.st-body'), foot: h('div.st-foot'), infoEl: h('div.info'), acts: h('div.acts'), fx: null, win() { this.over = true; }, lose() { this.over = true; } });
      me.foot.append(me.infoEl, me.acts);
      was.forEach((e) => { if (e) e.style.display = 'none'; });
      const plate = (t, cls, fn) => h('button.pl.sm.dm-ok' + cls, { on: { click: fn } }, h('span.in', t));
      const skip = plate('Skip', '.smoke.dm-skip', () => { end(); then(); });
      const mine = [h('div.st-brief.dm', { style: { minHeight: tall + 'px' } }, h('b.dm-tab', 'How to play'), line), me.body, me.foot, skip, hand]; st.append(...mine);

      // The hero's fingers wait: only the plates under the board and the way out answer him.
      const EV = ['pointerdown', 'pointermove', 'pointerup', 'pointercancel', 'click', 'keydown'];
      const mute = (e) => { if (e.isTrusted && !(e.target.closest && e.target.closest('.dm-ok,.xbtn'))) { e.stopImmediatePropagation(); if (e.cancelable) e.preventDefault(); } };
      EV.forEach((t) => addEventListener(t, mute, true));

      if (D.L) HX.L[id] = D.L;
      for (const key in D.D || {}) { D0[key] = HX.D[key]; HX.D[key] = D.D[key]; }
      HX.S = Object.assign(JSON.parse(JSON.stringify(S0)), D.S);
      function end() {
        if (dead) return; dead = true; go = null;
        me.dead = true; me.ti.forEach((o) => clearTimeout(o.id)); me.iv.forEach(clearInterval); cancelAnimationFrame(me.raf); timers.forEach(clearTimeout);
        me.off.forEach((f) => f()); EV.forEach((t) => removeEventListener(t, mute, true)); mine.forEach((e) => e.remove());
        if (D.L) HX.L[id] = L0; for (const key in D0) HX.D[key] = D0[key]; HX.S = S0;
        was.forEach((e) => { if (e) e.style.display = ''; }); st.classList.remove('demo');
      }
      go = end;

      let at = [box.width / 2, box.height * 0.8];
      const put = (x, y, ms) => { at = [x - box.left, y - box.top]; hand.style.transitionDuration = ms + 'ms'; hand.style.transform = 'translate(' + (at[0] - HAND[0] * TIP[0]) + 'px,' + (at[1] - HAND[1] * TIP[1]) + 'px)'; };
      put(at[0] + box.left, at[1] + box.top, 0);
      const wait = (ms) => new Promise((ok, no) => { timers.push(setTimeout(() => (dead ? no(STOP) : ok()), ms)); });
      const fire = (el, t, x, y) => el.dispatchEvent(new PointerEvent(t, { bubbles: true, cancelable: true, clientX: x, clientY: y, pointerId: 77, isPrimary: true }));
      const ripple = () => { const r = h('i.dm-ring', { style: { left: at[0] + 'px', top: at[1] + 'px' } }); st.append(r); mine.push(r); timers.push(setTimeout(() => r.remove(), 480)); };
      const down = (on) => hand.classList.toggle('down', on);
      const k = {
        L: D.L, wait, one: (s) => k.all(s)[0], all: (s) => [...st.querySelectorAll(s)].filter((e) => me.body.contains(e) || me.foot.contains(e)),
        say(t) { line.textContent = t; line.parentNode.classList.remove('new'); void line.offsetWidth; line.parentNode.classList.add('new'); },
        async to(el, p, ms) { const [x, y] = p || mid(el); ms = ms == null ? 420 : ms; put(x, y, ms); await wait(ms + 40); },
        async press(el) { down(true); ripple(); if (el.classList.contains('glint')) fire(el, 'pointerdown', ...mid(el)); else el.click(); await wait(130); down(false); },
        // quick: 1 for a tap that follows another nearby, 2 for one on the same spot.
        async tap(el, quick, p) { await k.to(el, p, quick === 2 ? 60 : quick ? 210 : 420); if (!quick) await wait(160); await k.press(el); await wait(quick ? 70 : 240); },
        async drag(els, step) {
          const pts = els.map(mid); await k.to(null, pts[0], 60); down(true); fire(els[0], 'pointerdown', ...pts[0]);
          for (const p of pts.slice(1)) { put(p[0], p[1], step); await wait(step); fire(els[0], 'pointermove', ...p); }
          fire(els[0], 'pointerup', ...pts[pts.length - 1]); down(false);
        },
        async carry(el, to) {
          const a = mid(el), N = 24; await k.to(el); down(true); fire(el, 'pointerdown', ...a);
          for (let n = 1; n <= N; n++) { const x = a[0] + (to[0] - a[0]) * n / N, y = a[1] + (to[1] - a[1]) * n / N; put(x, y, 0); fire(st, 'pointermove', x, y); await wait(30); }
          await wait(350); fire(st, 'pointerup', ...to); down(false);
        },
        async swipe(el, dir) {
          const [x, y] = mid(el); await k.to(null, [x - dir * 80, y]); down(true); fire(el, 'pointerdown', x - dir * 80, y); put(x + dir * 80, y, 260); await wait(280); fire(st, 'pointerup', x + dir * 80, y); down(false);
        },
        async hold(el) { await k.to(el); await wait(500); down(true); ripple(); fire(el, 'pointerdown', ...mid(el)); },
        async let(el) { fire(el, 'pointerup', ...mid(el)); down(false); },
        till: (f) => new Promise((ok, no) => { const look = () => { if (dead) return no(STOP); if (f()) return ok(); timers.push(setTimeout(look, 16)); }; look(); }),
      };
      k.say('Watch how it is played.');
      me.stand(id);
      HX.games[id](me);
      (async () => {
        await wait(900); hand.classList.add('on'); await D.play(k); await wait(500);
        hand.classList.remove('on'); sfx('ui_quest_complete', 0.45); k.say('That is all of it. Your turn.');
        skip.remove(); me.acts.replaceChildren(plate('Again', '.smoke', () => { end(); round(); }), plate('Play', '.main.dm-skip', () => { end(); then(); }));
        st.classList.add('demo-done');
      })().catch((e) => { if (e === STOP) return; console.error(e); if (!dead) { end(); then(); } });
      st.classList.remove('demo-done'); st.classList.add('demo');
    }
    ctx.off.push(() => { if (go) go(); });
    round();
  };
})();
