// The rest: rivets and rings, the bell and the ice, and the quick ones that ask for a steady hand.
(function () {
  const HX = window.HX, { h, img, sfx, ZONES } = HX;
  const S = () => HX.S, D = HX.D;

  // ---------- Fallen Colossus: rivets off the chest, like a screw puzzle ----------
  HX.games.rivets = function (ctx) {
    const L = HX.L.rivets, k = Math.min((ctx.body.clientWidth - 52) / L.w, (ctx.body.clientHeight - 16 - HX.FRAME() - 76) / L.h, 1.2);
    const goneP = new Set(), goneR = new Set(); let tray = [];
    const board = h('div.rv', { style: { width: L.w * k + 'px', height: L.h * k + 'px' } });
    const plates = L.plates.map((p, i) => { const el = h('div.plt', { style: { left: p.x * k + 'px', top: p.y * k + 'px', width: p.w * k + 'px', height: p.h * k + 'px', zIndex: p.z * 2 + 1 }, on: { click: () => { el.classList.add('shake'); ctx.after(() => el.classList.remove('shake'), 340); sfx('combat_block', 0.3); } } }); board.append(el); return el; });
    const rivs = L.rivets.map((r, i) => { const el = h('button.rvt.c' + r.c, { 'aria-label': 'Rivet', style: { left: r.x * k + 'px', top: r.y * k + 'px', zIndex: L.plates[r.p].z * 2 + 2 }, on: { click: (e) => { e.stopPropagation(); take(i); } } }); board.append(el); return el; });
    // A rusty one shows no master until it has been scraped: the first tap does that, the second takes it.
    const rusty = new Set(L.rivets.map((r, i) => (r.rust ? i : -1)).filter((i) => i >= 0)); rusty.forEach((i) => rivs[i].classList.add('rust'));
    const trayEl = h('div.rtray' + (L.tray > 5 ? '.long' : ''));
    ctx.body.append(HX.frame(board, 'empty', 'arena-silver'), trayEl);
    const covered = (r) => L.plates.some((q) => q.z > L.plates[r.p].z && !goneP.has(q.z) && q.x - 6 < r.x && r.x < q.x + q.w + 6 && q.y - 6 < r.y && r.y < q.y + q.h + 6);
    function draw() {
      trayEl.replaceChildren(...Array.from({ length: L.tray }, (_, i) => h('i', tray[i] != null ? h('b.rvt.c' + tray[i], { style: { position: 'static', margin: 0, width: '30px', height: '30px' } }) : null)));
      ctx.info('Rivets: ' + (L.rivets.length - goneR.size) + '. In the tray ' + tray.length + ' of ' + L.tray + '. Collect three of a colour.');
    }
    function take(i) {
      const r = L.rivets[i]; if (goneR.has(i) || ctx.over) return;
      if (covered(r)) { rivs[i].classList.add('shake'); ctx.after(() => rivs[i].classList.remove('shake'), 340); return sfx('combat_block_2', 0.35); }
      if (rusty.delete(i)) { rivs[i].classList.remove('rust'); return sfx('armor_clink', 0.4, 0.7); }
      goneR.add(i); rivs[i].classList.add('out'); tray.push(r.c); sfx('armor_clink', 0.5, 0.9 + Math.random() * 0.3);
      if (tray.filter((c) => c === r.c).length === 3) { tray = tray.filter((c) => c !== r.c); sfx('anvil_strike', 0.6); }
      L.plates.forEach((p, pi) => { if (!goneP.has(p.z) && L.rivets.every((q, qi) => q.p !== pi || goneR.has(qi))) { goneP.add(p.z); plates[pi].classList.add('gone'); sfx('boss_land', 0.45); } });
      draw();
      if (goneR.size === L.rivets.length) return ctx.win({ art: 'loot-wail-scroll', title: 'Its chest is open', text: 'The letter is in place. In it is Gyrrax\'s answer: not when he returns, but what he was preparing for. You do not want to read to the end.', loot: [{ img: 'loot-wail-scroll', t: 'the Reckoners\' letter', cls: 'new' }] });
      if (tray.length >= L.tray) ctx.lose({ title: 'The tray is full', art: 'spot-colossus', text: 'Rivets of different masters, all mixed up. The colossus lies as it lay, and the letter with it.' });
    }
    ctx.hintBtn(() => {
      const open = L.rivets.map((r, i) => i).filter((i) => !goneR.has(i) && !covered(L.rivets[i]));
      const best = open.sort((a, b) => tray.filter((c) => c === L.rivets[b].c).length - tray.filter((c) => c === L.rivets[a].c).length)[0];
      if (best == null) return; rivs[best].classList.add('hint'); ctx.after(() => rivs[best].classList.remove('hint'), 1800);
    });
    draw();
  };

  // ---------- Great Wheel: three rings under one needle, like Rotate Rings ----------
  HX.games.rings = function (ctx) {
    const s = Math.max(200, Math.min(ctx.body.clientWidth - 40, ctx.body.clientHeight - 60, 330));
    // Scramble backwards from the answer, so the way home is never longer than the turns given.
    const P = HX.tune(ctx, 'rings'), N = P.links.length, home = ctx.demo ? [2, 1, 1] : P.links.map(() => 1 + HX.rnd(5)), norm = (v) => ((v % 8) + 8) % 8;
    const at = Array(N).fill(0); let left = home.reduce((sum, x) => sum + x, 0) + P.spare;
    home.forEach((x, i) => { at[i] -= x; P.links[i].forEach(([j, d]) => { at[j] -= x * d; }); });
    const ang = at.map((v) => norm(v) * 45), ART = ['fk-seal-gear', 'fk-seal-dial', 'fk-seal-frame', 'fk-seal-dial', 'fk-seal-gear'];
    const SIZE = { 3: [1, 0.66, 0.4], 4: [1, 0.77, 0.55, 0.35], 5: [1, 0.81, 0.63, 0.46, 0.3] }[N];
    const mk = (art, k, i, fn) => { const sz = s * k, el = h('button.r', { 'aria-label': 'Ring', style: { width: sz + 'px', height: sz + 'px', left: (s - sz) / 2 + 'px', top: (s - sz) / 2 + 'px', backgroundImage: 'url(' + HX.A(art) + ')' }, on: { click: fn } }, h('i')); return el; };
    const R = P.links.map((_, i) => mk(ART[i], SIZE[i], i, () => turn(i)));
    const wrap = h('div.rg' + (N > 3 ? '.many' : ''), { style: { '--s': s + 'px', marginTop: '18px' } }, R, h('div.needle'), img('fk-seal-core', null));
    wrap.lastChild.style.cssText = 'position:absolute;left:50%;top:50%;width:' + s * 0.16 + 'px;translate:-50% -50%;pointer-events:none';
    ctx.body.append(wrap);
    function draw() { R.forEach((el, i) => { el.style.transform = 'rotate(' + ang[i] + 'deg)'; }); ctx.info('Turns: ' + left + '. Tap the rings. Start with the outer one.'); }
    function turn(i) {
      if (ctx.over) return;
      [[i, 1]].concat(P.links[i]).forEach(([j, d]) => { at[j] += d; ang[j] += d * 45; });
      left--; sfx('wheel_spin', 0.4, 0.8 + i * 0.25); draw();
      if (at.every((v) => !norm(v))) {
        const add = ['mill', 'skull', 'ice', 'shore', 'bones'].filter((id) => !S().omen.includes(id)).slice(0, 3);
        if (!S().done.wheel) S().omen.push(...add);
        sfx('dungeon_unlock', 0.6);
        return ctx.win({ title: 'The pointer stands', text: 'The wheel has shown where the blood in the air is thickest today. Carry your torch there.', loot: add.length && !S().done.wheel ? [{ img: 't-scrap', t: 'omen: ' + add.length + ' more places', cls: 'new' }] : [] });
      }
      if (!left) sfx('chain_break', 0.5);
      if (!left) ctx.lose({ title: 'It went backwards', art: 'spot-wheel', text: 'The wheel jerked and went the other way. In forty years it has gone forward twice. Both times there was plague in the city.' });
    }
    draw();
  };

  // ---------- Buried Bell: one of three lies ----------
  HX.games.liar = function (ctx) {
    const P = HX.tune(ctx, 'liar'); let round = 0, miss = 0, named = 0;
    // Riddles out of the pile, and those who speak stand in another order. liars: who of them lies, one or two.
    const pile = D[P.pile], asks = ctx.demo ? D.LIAR.map((q) => Object.assign({ liars: [q.liar] }, q)) : HX.deal(P.pile === 'LIAR' ? 'liar' : P.pile, pile.length, P.rounds).map((i) => { const q = pile[i], o = HX.shuffle(q.say.map((_, k) => k)); return { rule: q.rule, why: q.why, say: o.map((k) => q.say[k]), liars: [].concat(q.liar).map((k) => o.indexOf(k)) }; });
    const bell = img('spot-bell', 'bellimg' + (P.pile === 'LIAR' ? '' : '.small')), rule = h('div.pot.ask'), list = h('div.says' + (P.pile === 'LIAR' || P.pile === 'LIAR4' ? '' : '.many'), { style: { display: 'grid', gap: '8px', width: '100%', justifyItems: 'center' } });
    ctx.body.append(bell, rule, list);
    function show() {
      const q = asks[round]; named = 0; rule.textContent = q.rule;
      list.replaceChildren(...q.say.map(([who, face, text], i) => h('button.say', { on: { click: (e) => pick(i, e.currentTarget) } }, img(face), h('div', h('b', who), '"' + text + '"'))));
      ctx.info('Round ' + (round + 1) + ' of ' + asks.length + '. Mistakes: ' + miss + ' of ' + P.miss + '. Tap the one who lies.');
    }
    function pick(i, el) {
      if (ctx.over || el.classList.contains('wrong') || el.classList.contains('right')) return;
      const q = asks[round];
      if (!q.liars.includes(i)) { miss++; el.classList.add('wrong'); sfx('combat_miss', 0.6); ctx.info('The bell is silent. This one told it as it was.'); if (miss > P.miss) ctx.lose({ title: 'The bell is silent', art: 'spot-bell', text: 'It calls liars by name. More than any other it calls the name of Sir Osric. Today it nearly called yours.' }); return; }
      el.classList.add('right'); bell.classList.remove('ring'); void bell.offsetWidth; bell.classList.add('ring'); sfx('gong_hit', 0.6); sfx('seal_stamp', 0.4);
      if (++named < q.liars.length) return ctx.info('The bell rings. One is named. Somebody else lies too.');
      ctx.info(q.why);
      [...list.children].forEach((b) => { b.style.pointerEvents = 'none'; });
      ctx.after(() => { round++; if (round === asks.length) return ctx.win({ text: 'It rang, and every time it was right. The bell was cast to ring when somebody lies to the Rememberer. It has more work now.' }); show(); }, 1900);
    }
    show();
  };

  // ---------- Glacier Edge: find yours in the ice ----------
  HX.games.faces = function (ctx) {
    const P = HX.tune(ctx, 'faces'), T = P.time, asks = ctx.demo ? D.FACES : HX.shuffle(D.FACES).slice(0, P.want); let n = 0, t = T;
    const say = h('div.say'), bar = h('i'), grid = h('div.icegrid', { style: { maxWidth: Math.min(380, (ctx.body.clientHeight - 166) / 3 * 4) + 'px' } });
    const order = HX.shuffle([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
    order.forEach((i) => grid.append(h('button', { 'data-i': i, 'aria-label': 'A face in the ice', on: { click: (e) => pick(i, e.currentTarget) } }, img('ice-' + i))));
    ctx.body.append(say, h('div.timer', bar), grid);
    function show() { const a = asks[n]; say.replaceChildren(img(a.face), h('div', h('b', a.who + ' seeks'), P.dim ? a.dim : a.ask)); ctx.info('Found ' + n + ' of ' + P.want + '. Tap the face that fits.'); }
    function pick(i, el) {
      if (ctx.over) return;
      if (i !== asks[n].i) { t -= 4; el.classList.add('shake'); ctx.after(() => el.classList.remove('shake'), 340); sfx('frost_crackle', 0.5); return; }
      el.classList.add('found'); sfx('enchant_glow', 0.6); n++;
      if (n === P.want) return ctx.win({ art: 'spot-ice', text: 'They stood with their own for a while and left. You cannot take them: Iskarn keeps count. Every spring there are more faces.' });
      show();
    }
    ctx.every(() => { if (ctx.over) return; t -= 0.1; if (t < 8 && Math.floor(t) !== Math.floor(t + 0.1)) { sfx('count_drum', 0.45); bar.parentNode.classList.add('low'); } bar.style.width = Math.max(0, t / T * 100) + '%'; if (t <= 0) ctx.lose({ title: 'It got dark', art: 'spot-ice', text: 'In the dark all the faces in the ice are the same. The townsfolk pretended they were only out for a walk.' }); }, 100);
    show();
  };

  // ---------- Giant's Sword: three pulls on the beat ----------
  HX.games.sword = function (ctx) {
    const sc = h('div.scene'), sw = img('spot-sword', 'c'), ring = h('div.ringfx'), tg = h('div.ringtg');
    sc.append(sw, tg, ring); ctx.body.append(sc);
    const P = HX.tune(ctx, 'sword'); let pulls = 0, good = 0, t0 = performance.now(), r = 240, lift = 0, mark = 74;
    ctx.frame((now) => {
      if (P.drift) { mark = 104 + 46 * Math.sin(now / 900); tg.style.width = tg.style.height = mark * 92 / 74 + 'px'; tg.style.margin = -mark * 46 / 74 + 'px'; }
      const p = ((now - t0) % P.beat) / P.beat; r = 240 - p * 210; ring.style.width = ring.style.height = r + 'px'; ring.style.margin = -r / 2 + 'px'; });
    const b = ctx.btn('Pull', '', () => {
      if (ctx.over) return;
      const d = Math.abs(r - mark); pulls++;
      const q = d < P.clean ? 2 : d < P.wide ? 1 : 0; if (q) { good++; lift += q * 5; sw.style.translate = '-50% ' + -lift + 'px'; sfx(q === 2 ? 'finale_crack' : 'rock_crumble', 0.5); } else sfx('combat_miss', 0.5);
      sw.classList.add('shake'); ctx.after(() => sw.classList.remove('shake'), 340);
      ctx.info(['A miss. It did not even notice.', 'It shook.', 'It moves! No. It only seemed so.'][q] + ' Pulls: ' + pulls + ' of 3.');
      t0 = performance.now();
      if (pulls === 3) { if (!S().done.sword) S().notches += Math.max(1, good); b.remove(); ctx.win({ mult: Math.max(0.34, good / 3), title: 'It stayed in', art: 't-stone', text: 'Nobody has pulled it out, and you are not the first to think you would. There are more notches on the stone now.' + (HX.SRV ? '' : ' Seven days in a row, and the Church will pour you one from its own barrel.'), loot: [{ img: 't-stone', t: 'notch ×' + Math.max(1, good) }] }); }
    });
    ctx.info('Pulls: 0 of 3. Press when the rings meet.');
  };

  // ---------- Watchtower: do not blink ----------
  HX.games.watch = function (ctx) {
    const sc = h('div.scene'), cave = img('world-dragon', 'c'), eyes = h('div.eyes'), fl = h('div.flash');
    cave.style.filter = 'brightness(.42) saturate(.7)'; cave.style.height = '92%';
    sc.append(cave, eyes, fl); ctx.body.append(HX.frame(sc, 'epic', 'dungeon-mythic', true));
    const P = HX.tune(ctx, 'watch'); let caught = 0, wrong = 0, on = false, seen = 0;
    const T = 22000, ev = [];
    if (ctx.demo) ev.push(...ctx.demo.night);
    else for (let i = 0; i < 6; i++) ev.push([1500 + i * 3300 + HX.rnd(1500), 'eyes']);
    if (!ctx.demo) for (let i = 0; i < P.noise; i++) ev.push([2500 + HX.rnd(18000), HX.pick(['crow', 'flash'])]);
    // Somebody else's eyes open between the dragon's, never at the same time as his.
    if (P.fake) HX.shuffle([0, 1, 2, 3, 4]).slice(0, P.fake).forEach((i) => { const a = ev[i][0] + P.open, b = ev[i + 1][0]; ev.push([(a + b - P.open) / 2, 'fake']); });
    ev.forEach(([at, kind]) => ctx.after(() => {
      if (kind === 'eyes') { on = true; seen++; eyes.classList.add('on'); sfx('dragon_breath', 0.3); ctx.after(() => { on = false; eyes.classList.remove('on'); }, P.open); }
      else if (kind === 'fake') { const e = h('div.eyes.fake'); sc.append(e); void e.offsetWidth; e.classList.add('on'); sfx('dragon_breath', 0.3, 1.3); ctx.after(() => e.remove(), P.open); }
      else if (kind === 'crow') { const c = h('div.crow', { style: { top: 20 + HX.rnd(50) + '%' } }); sc.append(c); sfx('cloth_rustle', 0.35); ctx.after(() => c.remove(), 1300); }
      else { fl.classList.remove('on'); void fl.offsetWidth; fl.classList.add('on'); sfx('thunder_rumble', 0.35); }
    }, at));
    const tell = () => ctx.info('Caught: ' + caught + '. False: ' + wrong + '. Needed: ' + P.need + '. Eyes open: ring.');
    const ring = () => {
      if (ctx.over) return;
      if (on) { on = false; eyes.classList.remove('on'); caught++; sfx('gong_hit', 0.6); } else { wrong++; sfx('gong_hit', 0.3, 0.6); }
      tell();
    };
    ctx.btn('Ring', '', ring);
    tell();
    ctx.after(() => { const score = caught - wrong; if (score >= P.need) ctx.win({ art: 'spot-tower', text: 'The watchman came back, looked at the cave, then at you. He said: "He opened his eyes six times. Usually seven." And nothing more.' }); else ctx.lose({ title: 'Missed it', art: 'spot-tower', text: 'Caught ' + caught + ' of 6, false alarms ' + wrong + '. Forty years the watchman never looked away. Now you see why.' }); }, T);
  };

  // ---------- Cracked Shore: stand and listen ----------
  HX.games.hold = function (ctx) {
    const sc = h('div.scene'), art = img('spot-shore', 'c'), crack = h('div.crack'); art.style.height = '70%';
    sc.append(art, crack);
    const bar = h('i'), meter = h('div.meter', bar, h('b', { style: { left: '27%' } }), h('b', { style: { left: '54%' } }), h('b', { style: { left: '82%' } }));
    ctx.body.append(sc, meter);
    const btn = ctx.btn('Hold', '', () => {}), word = btn.querySelector('.in'); btn.classList.add('holdbtn');
    const P = HX.tune(ctx, 'hold'), FALL = ctx.demo ? 5200 : P.fall + HX.rnd(P.more), WARN = P.warn, MAX = 11000; let t0 = 0, t = 0, holding = false, done = false, tr = 0;
    // Cracks that lie: thin, silent, and gone in a moment. Never close to the real ones.
    const thin = h('div.crack.thin'), lies = P.fake ? Array.from({ length: P.fake }, (_, i) => 1500 + (FALL - WARN - 2600) * (i + Math.random()) / P.fake) : []; sc.append(thin);
    const tier = () => (t >= 9000 ? 1 : t >= 6000 ? 0.7 : t >= 3000 ? 0.35 : 0);
    ctx.frame((now) => {
      if (!holding || done) return;
      t = now - t0; bar.style.width = Math.min(100, t / MAX * 100) + '%';
      if (t >= (tr + 1) * 3000 && tr < 3) { tr++; sfx('count_drum', 0.5); if (tr === 2) sfx('dragon_breath', 0.22, 0.6); meter.classList.remove('hit'); void meter.offsetWidth; meter.classList.add('hit'); }
      const k = Math.min(1, t / FALL); sc.style.transform = 'translate(' + (Math.random() - 0.5) * k * 6 + 'px,' + (Math.random() - 0.5) * k * 6 + 'px)';
      if (lies.length && t > lies[0]) { lies.shift(); thin.classList.add('on'); ctx.after(() => thin.classList.remove('on'), 520); }
      if (t > FALL - WARN && !crack.classList.contains('on')) { crack.classList.add('on'); sfx('rock_crumble', 0.7); sfx('finale_crack', 0.5); }
      ctx.info('Notches: ' + tr + ' of 3. ' + (t > FALL - WARN ? 'Cracks! Let go.' : t < 3000 ? 'Only the wind so far.' : t < 6000 ? 'There is something. Far off.' : t < 9000 ? 'It is a voice. One. Very long.' : 'You hear all of it.'));
      if (t >= FALL) { done = true; btn.classList.remove('on'); sfx('body_thud', 0.8); sfx('debris_settle', 0.6); ctx.lose({ title: 'Found by the water', art: 'spot-shore', text: 'The cut is clean, as with a knife. Below there is no surf, no gulls, no echo.', buyout: tier() }); }
    });
    const down = (e) => { e.preventDefault(); if (done || holding) return; holding = true; t0 = performance.now(); btn.classList.add('on'); word.textContent = 'Let go'; sfx('cloth_rustle', 0.5); };
    const up = () => {
      if (!holding || done) return; holding = false; done = true; btn.classList.remove('on'); sc.style.transform = '';
      const m = tier(); sfx('footstep_stone', 0.5);
      if (!m) return ctx.lose({ title: 'Left early', art: 'spot-shore', text: 'You did not stand three breaths. The cliff has nothing to tell you.' });
      ctx.win({ mult: m, title: m === 1 ? 'Heard it out' : 'Left in time', text: m === 1 ? 'He screamed once. You heard it all. You will sleep badly tonight.' : 'The crack ran where you stood. But you were no longer standing there.' });
    };
    btn.addEventListener('pointerdown', down); addEventListener('pointerup', up); addEventListener('pointercancel', up);
    ctx.off.push(() => { removeEventListener('pointerup', up); removeEventListener('pointercancel', up); });
    ctx.info('Notches: 0 of 3. Press and hold. Cracks: let go.');
  };

  // ---------- Shallows: grab what glints before the sea comes back ----------
  HX.games.tide = function (ctx) {
    const sc = h('div.scene.sand'), wave = h('div.wave'); sc.append(wave); ctx.body.append(HX.frame(sc, 'rare', 'fortune-silver', true));
    const P = HX.tune(ctx, 'tide'), T = P.time; let t = T, got = 0, shown = 0;
    const GOOD = ['t-shell', 't-ring', 't-bottle', 't-gold', 't-bone', 't-boot'];
    const spawn = () => {
      if (ctx.over) return;
      const crab = ctx.demo ? ++shown === 3 : Math.random() * 100 < P.crab, art = crab ? 't-crab' : HX.pick(GOOD), el = h('button.glint', { 'aria-label': crab ? 'Crab' : 'Something shiny', style: { left: 12 + HX.rnd(76) + '%', top: 10 + HX.rnd(Math.max(20, 70 - (T - t) * 3)) + '%' } }, img(art));
      el.addEventListener('pointerdown', (e) => { e.stopPropagation(); if (ctx.over) return; el.remove(); if (crab) { t -= 2; sfx('teeth_clatter', 0.6); sfx('veg_splat', 0.4); sc.classList.add('shake'); ctx.after(() => sc.classList.remove('shake'), 340); } else { got++; sfx({ 't-shell': 'shell_shuffle', 't-ring': 'cart_coin_1', 't-bottle': 'potion_use', 't-gold': 'coin_drop', 't-bone': 'veg_bone', 't-boot': 'cloth_rustle' }[art], 0.55); } });
      sc.append(el); ctx.after(() => el.remove(), P.stay);
    };
    ctx.every(spawn, 620);
    ctx.every(() => {
      if (ctx.over) return; t -= 0.1; wave.style.height = Math.min(100, (1 - t / T) * 100) + '%';
      ctx.info('Gathered: ' + got + ' of ' + P.need + '. Seconds: ' + Math.max(0, t).toFixed(0) + '. Gather some to spare, and they pay more.');
      if (t <= 0) { sfx('veg_splat', 0.5); if (got >= P.need) ctx.win({ mult: Math.min(1, got / P.full), title: 'In time', text: 'The sea gave up ' + got + '. The rest it remembers and will hold until the next low tide.' }); else ctx.lose({ title: 'The water came back', art: 'spot-shallows', text: 'Gathered ' + got + ', and you need at least ' + P.need + '. The sea is in no hurry. Neither should you be.' }); }
    }, 100);
  };

  // ---------- Glow Pool: see the night, remember the strikes ----------
  HX.games.vision = function (ctx) {
    const sc = h('div.scene'), vis = h('div.vis.rip'); sc.append(vis); ctx.body.append(HX.frame(sc, 'epic', 'ascension-mythic', true));
    // Another order every go. Repeat it, and that is what the wreck's chest is shut with; fail, and the lock stays as it was.
    const P = HX.tune(ctx, 'vision'), STEP = P.step, code = ctx.demo ? S().code : P.blows === 4 ? HX.newCode(S().code) : HX.anyCode(P.blows), got = h('div.row');
    ctx.body.append(got);
    let k = 0;
    ctx.info('Repeated: 0 of ' + code.length + '. Watch. The water shows it once.');
    sfx('magic_shimmer', 0.6);
    code.forEach((z, i) => ctx.after(() => { const d = HX.die(z, false, { cls: 'visdie' }); sc.append(d); sfx('hit_rogue|hit_physical_2', 0.5); ctx.after(() => d.remove(), STEP * 0.8); }, 1600 + i * STEP));
    ctx.after(() => {
      vis.style.filter = 'brightness(.35) blur(2px)';
      ctx.info('Repeated: 0 of ' + code.length + '. Repeat the strikes in the same order.');
      ctx.zones(tap);
    }, 1600 + code.length * STEP + 300);
    function tap(z) {
      if (ctx.over) return;
      if (z !== code[k]) { sfx('combat_miss', 0.6); return ctx.lose({ title: 'The water lied', art: 'spot-pool', text: 'Or you did. The pool remembers everything but shows it once. Those who drank sleep badly, and you drank for nothing.' }); }
      got.append(HX.die(z, false, { cls: 'sm.ok' })); k++; ctx.info('Repeated: ' + k + ' of ' + code.length + '. Repeat the strikes in the same order.'); sfx('dice_hit_3', 0.6, 0.9 + k * 0.08);
      if (k === code.length) { const first = !S().codeKnown; S().code = code.length === 4 ? code : HX.codeFrom(code); S().codeKnown = 2; ctx.win({ art: 'spot-pool', title: 'Remembered', text: 'Five backs, one huge shadow and an acolyte with a bone in his hands. Now you know whose palm he laid it in. And the first two blows of Edric\'s lock.', loot: first ? [{ img: 'icon-padlock', t: 'two blows of the lock', cls: 'new' }] : [] }); }
    }
  };

  // ---------- Hanged Lantern: light your torch ----------
  HX.games.lantern = function (ctx) {
    const sc = h('div.scene'), art = img('spot-lantern', 'c'), fl = h('div.flame'); sc.append(art, fl); ctx.body.append(sc);
    ctx.info('Forty years without oil. Umber comes here once a year and does not stay long.');
    ctx.btn('Light', '', (b) => { b.remove(); fl.classList.add('on'); sfx('torch_ignite', 0.8); S().torch = true; ctx.win({ art: 'rush2-icon-torch', title: 'It burns', text: 'Rowan\'s fire. He was first on the board before you and went to the door.' + (HX.SRV ? '' : ' Today the torch will show one more cache in the dungeons.'), loot: [{ img: 'rush2-icon-torch', t: '+1 cache today', cls: 'new' }], wait: 900 }); });
  };

  // ---------- Lone Rock: read the tide ----------
  HX.games.rock = function (ctx) {
    const sc = h('div.scene'), art = img('spot-rock', 'c'); sc.append(art); ctx.body.append(sc);
    ctx.body.append(h('div.note', 'The water leaves in 2 h 10 min and returns in 3 h. Then once more, at night. The trail to the ship is open only while the skull on the shallows can be seen.'));
    ctx.info('Today it stands here. Tomorrow look for it elsewhere on the shore.');
    ctx.btn('Note it', '', (b) => { b.remove(); ctx.win({ art: 'spot-rock', title: 'Checked', text: 'Sailors swear it stood on the other bank in winter. What it is, Ulghara knows.', wait: 200 }); }, { snd: 'quill_scratch' });
  };
})();
