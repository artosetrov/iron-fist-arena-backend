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
    const trayEl = h('div.rtray');
    ctx.body.append(HX.frame(board, 'empty', 'arena-silver'), trayEl);
    const covered = (r) => L.plates.some((q) => q.z > L.plates[r.p].z && !goneP.has(q.z) && q.x - 6 < r.x && r.x < q.x + q.w + 6 && q.y - 6 < r.y && r.y < q.y + q.h + 6);
    function draw() {
      trayEl.replaceChildren(...[0, 1, 2, 3, 4].map((i) => h('i', tray[i] != null ? h('b.rvt.c' + tray[i], { style: { position: 'static', margin: 0, width: '30px', height: '30px' } }) : null)));
      ctx.info('Rivets: ' + (L.rivets.length - goneR.size) + '. In the tray ' + tray.length + ' of ' + L.tray + '. Collect three of a colour.');
    }
    function take(i) {
      const r = L.rivets[i]; if (goneR.has(i) || ctx.over) return;
      if (covered(r)) { rivs[i].classList.add('shake'); ctx.after(() => rivs[i].classList.remove('shake'), 340); return sfx('combat_block_2', 0.35); }
      goneR.add(i); rivs[i].classList.add('out'); tray.push(r.c); sfx('armor_clink', 0.5, 0.9 + Math.random() * 0.3);
      if (tray.filter((c) => c === r.c).length === 3) { tray = tray.filter((c) => c !== r.c); sfx('anvil_strike', 0.6); }
      L.plates.forEach((p, pi) => { if (!goneP.has(p.z) && L.rivets.every((q, qi) => q.p !== pi || goneR.has(qi))) { goneP.add(p.z); plates[pi].classList.add('gone'); sfx('boss_land', 0.45); } });
      draw();
      if (goneR.size === L.rivets.length) return ctx.win({ art: 'loot-wail-scroll', title: 'Its chest is open', text: 'The letter is in place. In it is Gyrrax\'s answer: not when he returns, but what he was preparing for. You do not want to read to the end.', loot: [{ img: 'loot-wail-scroll', t: 'the Reckoners\' letter', cls: 'new' }] });
      if (tray.length >= L.tray) ctx.lose({ title: 'The tray is full', art: 'spot-colossus', text: 'The rivets of three smiths, all mixed. The colossus lies as it lay, and the letter with it.' });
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
    const [X, Y, Z] = ctx.demo ? [2, 1, 1] : [1 + HX.rnd(5), 1 + HX.rnd(5), 1 + HX.rnd(5)], m8 = (v) => ((v % 8) + 8) % 8;
    let a = m8(-X), b = m8(-X - Y), c = m8(Y - Z), left = X + Y + Z + 8;
    const ang = [a * 45, b * 45, c * 45];
    const mk = (art, k, i, fn) => { const sz = s * k, el = h('button.r', { 'aria-label': 'Ring', style: { width: sz + 'px', height: sz + 'px', left: (s - sz) / 2 + 'px', top: (s - sz) / 2 + 'px', backgroundImage: 'url(' + HX.A(art) + ')' }, on: { click: fn } }, h('i')); return el; };
    const R = [mk('fk-seal-gear', 1, 0, () => turn(0)), mk('fk-seal-dial', 0.66, 1, () => turn(1)), mk('fk-seal-frame', 0.4, 2, () => turn(2))];
    const wrap = h('div.rg', { style: { '--s': s + 'px', marginTop: '18px' } }, R, h('div.needle'), img('fk-seal-core', null));
    wrap.lastChild.style.cssText = 'position:absolute;left:50%;top:50%;width:' + s * 0.16 + 'px;translate:-50% -50%;pointer-events:none';
    ctx.body.append(wrap);
    const norm = (v) => ((v % 8) + 8) % 8;
    function draw() { R.forEach((el, i) => { el.style.transform = 'rotate(' + ang[i] + 'deg)'; }); ctx.info('Turns: ' + left + '. Tap the rings. Start with the outer one.'); }
    function turn(i) {
      if (ctx.over) return;
      if (i === 0) { a++; b++; ang[0] += 45; ang[1] += 45; } else if (i === 1) { b++; c--; ang[1] += 45; ang[2] -= 45; } else { c++; ang[2] += 45; }
      left--; sfx('wheel_spin', 0.4, [0.8, 1, 1.3][i]); draw();
      if (!norm(a) && !norm(b) && !norm(c)) {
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
    let round = 0, miss = 0;
    // Three riddles out of the pile, and the three who speak stand in another order.
    const asks = ctx.demo ? D.LIAR : HX.deal('liar', D.LIAR.length, 3).map((i) => { const q = D.LIAR[i], o = HX.shuffle([0, 1, 2]); return { rule: q.rule, why: q.why, say: o.map((k) => q.say[k]), liar: o.indexOf(q.liar) }; });
    const bell = img('spot-bell', 'bellimg'), rule = h('div.pot.ask'), list = h('div', { style: { display: 'grid', gap: '8px', width: '100%', justifyItems: 'center' } });
    ctx.body.append(bell, rule, list);
    function show() {
      const q = asks[round]; rule.textContent = q.rule;
      list.replaceChildren(...q.say.map(([who, face, text], i) => h('button.say', { on: { click: (e) => pick(i, e.currentTarget) } }, img(face), h('div', h('b', who), '"' + text + '"'))));
      ctx.info('Round ' + (round + 1) + ' of ' + asks.length + '. Mistakes: ' + miss + ' of 1. Tap the one who lies.');
    }
    function pick(i, el) {
      if (ctx.over || el.classList.contains('wrong')) return;
      const q = asks[round];
      if (i !== q.liar) { miss++; el.classList.add('wrong'); sfx('combat_miss', 0.6); ctx.info('The bell is silent. This one told it as it was.'); if (miss > 1) ctx.lose({ title: 'The bell is silent', art: 'spot-bell', text: 'It calls liars by name. More than any other it calls the name of Sir Osric. Today it nearly called yours.' }); return; }
      el.classList.add('right'); bell.classList.remove('ring'); void bell.offsetWidth; bell.classList.add('ring'); sfx('gong_hit', 0.6); sfx('seal_stamp', 0.4);
      ctx.info(q.why);
      [...list.children].forEach((b) => { b.style.pointerEvents = 'none'; });
      ctx.after(() => { round++; if (round === asks.length) return ctx.win({ text: 'Three rings, and three for cause. The bell was cast to ring when the Remembering is lied to. It has more work now.' }); show(); }, 1900);
    }
    show();
  };

  // ---------- Glacier Edge: find yours in the ice ----------
  HX.games.faces = function (ctx) {
    const asks = ctx.demo ? D.FACES : HX.shuffle(D.FACES).slice(0, 3); let n = 0, t = 34, T = 34;
    const say = h('div.say'), bar = h('i'), grid = h('div.icegrid', { style: { maxWidth: Math.min(380, (ctx.body.clientHeight - 166) / 3 * 4) + 'px' } });
    const order = HX.shuffle([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
    order.forEach((i) => grid.append(h('button', { 'data-i': i, 'aria-label': 'A face in the ice', on: { click: (e) => pick(i, e.currentTarget) } }, img('ice-' + i))));
    ctx.body.append(say, h('div.timer', bar), grid);
    function show() { const a = asks[n]; say.replaceChildren(img(a.face), h('div', h('b', a.who + ' seeks'), a.ask)); ctx.info('Found ' + n + ' of 3. Tap the face that fits.'); }
    function pick(i, el) {
      if (ctx.over) return;
      if (i !== asks[n].i) { t -= 4; el.classList.add('shake'); ctx.after(() => el.classList.remove('shake'), 340); sfx('frost_crackle', 0.5); return; }
      el.classList.add('found'); sfx('enchant_glow', 0.6); n++;
      if (n === 3) return ctx.win({ art: 'spot-ice', text: 'The three stood by their own and left. They cannot be taken: Iskarn keeps count. Every spring there are more faces.' });
      show();
    }
    ctx.every(() => { if (ctx.over) return; t -= 0.1; if (t < 8 && Math.floor(t) !== Math.floor(t + 0.1)) { sfx('count_drum', 0.45); bar.parentNode.classList.add('low'); } bar.style.width = Math.max(0, t / T * 100) + '%'; if (t <= 0) ctx.lose({ title: 'It got dark', art: 'spot-ice', text: 'In the dark all the faces in the ice are the same. The townsfolk pretended they were only out for a walk.' }); }, 100);
    show();
  };

  // ---------- Giant's Sword: three pulls on the beat ----------
  HX.games.sword = function (ctx) {
    const sc = h('div.scene'), sw = img('spot-sword', 'c'), ring = h('div.ringfx'), tg = h('div.ringtg');
    sc.append(sw, tg, ring); ctx.body.append(sc);
    let pulls = 0, good = 0, t0 = performance.now(), r = 240, lift = 0;
    ctx.frame((now) => { const p = ((now - t0) % 1300) / 1300; r = 240 - p * 210; ring.style.width = ring.style.height = r + 'px'; ring.style.margin = -r / 2 + 'px'; });
    const b = ctx.btn('Pull', '', () => {
      if (ctx.over) return;
      const d = Math.abs(r - 74); pulls++;
      const q = d < 12 ? 2 : d < 28 ? 1 : 0; if (q) { good++; lift += q * 5; sw.style.translate = '-50% ' + -lift + 'px'; sfx(q === 2 ? 'finale_crack' : 'rock_crumble', 0.5); } else sfx('combat_miss', 0.5);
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
    let caught = 0, wrong = 0, on = false, seen = 0;
    const T = 22000, ev = [];
    if (ctx.demo) ev.push(...ctx.demo.night);
    else for (let i = 0; i < 6; i++) ev.push([1500 + i * 3300 + HX.rnd(1500), 'eyes']);
    if (!ctx.demo) for (let i = 0; i < 5; i++) ev.push([2500 + HX.rnd(18000), HX.pick(['crow', 'flash'])]);
    ev.forEach(([at, kind]) => ctx.after(() => {
      if (kind === 'eyes') { on = true; seen++; eyes.classList.add('on'); sfx('dragon_breath', 0.3); ctx.after(() => { on = false; eyes.classList.remove('on'); }, 950); }
      else if (kind === 'crow') { const c = h('div.crow', { style: { top: 20 + HX.rnd(50) + '%' } }); sc.append(c); sfx('cloth_rustle', 0.35); ctx.after(() => c.remove(), 1300); }
      else { fl.classList.remove('on'); void fl.offsetWidth; fl.classList.add('on'); sfx('thunder_rumble', 0.35); }
    }, at));
    const ring = () => {
      if (ctx.over) return;
      if (on) { on = false; eyes.classList.remove('on'); caught++; sfx('gong_hit', 0.6); } else { wrong++; sfx('gong_hit', 0.3, 0.6); }
      ctx.info('Caught: ' + caught + '. False alarms: ' + wrong + '. Eyes open: ring.');
    };
    ctx.btn('Ring', '', ring);
    ctx.info('Caught: 0. False alarms: 0. Eyes open: ring.');
    ctx.after(() => { const score = caught - wrong; if (score >= 4) ctx.win({ art: 'spot-tower', text: 'The watchman came back, looked at the cave, then at you. He said: "He opened his eyes six times. Usually seven." And nothing more.' }); else ctx.lose({ title: 'Missed it', art: 'spot-tower', text: 'Caught ' + caught + ' of 6, false alarms ' + wrong + '. Forty years the watchman never looked away. Now you see why.' }); }, T);
  };

  // ---------- Cracked Shore: stand and listen ----------
  HX.games.hold = function (ctx) {
    const sc = h('div.scene'), art = img('spot-shore', 'c'), crack = h('div.crack'); art.style.height = '70%';
    sc.append(art, crack);
    const bar = h('i'), meter = h('div.meter', bar, h('b', { style: { left: '27%' } }), h('b', { style: { left: '54%' } }), h('b', { style: { left: '82%' } }));
    ctx.body.append(sc, meter);
    const btn = ctx.btn('Hold', '', () => {}), word = btn.querySelector('.in'); btn.classList.add('holdbtn');
    const FALL = ctx.demo ? 5200 : 5200 + HX.rnd(5600), MAX = 11000; let t0 = 0, t = 0, holding = false, done = false, tr = 0;
    const tier = () => (t >= 9000 ? 1 : t >= 6000 ? 0.7 : t >= 3000 ? 0.35 : 0);
    ctx.frame((now) => {
      if (!holding || done) return;
      t = now - t0; bar.style.width = Math.min(100, t / MAX * 100) + '%';
      if (t >= (tr + 1) * 3000 && tr < 3) { tr++; sfx('count_drum', 0.5); if (tr === 2) sfx('dragon_breath', 0.22, 0.6); meter.classList.remove('hit'); void meter.offsetWidth; meter.classList.add('hit'); }
      const k = Math.min(1, t / FALL); sc.style.transform = 'translate(' + (Math.random() - 0.5) * k * 6 + 'px,' + (Math.random() - 0.5) * k * 6 + 'px)';
      if (t > FALL - 900 && !crack.classList.contains('on')) { crack.classList.add('on'); sfx('rock_crumble', 0.7); sfx('finale_crack', 0.5); }
      ctx.info('Notches: ' + tr + ' of 3. ' + (t > FALL - 900 ? 'Cracks! Let go.' : t < 3000 ? 'Only the wind so far.' : t < 6000 ? 'There is something. Far off.' : t < 9000 ? 'It is a voice. One. Very long.' : 'You hear all of it.'));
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
    const T = 16; let t = T, got = 0, shown = 0;
    const GOOD = ['t-shell', 't-ring', 't-bottle', 't-gold', 't-bone', 't-boot'];
    const spawn = () => {
      if (ctx.over) return;
      const crab = ctx.demo ? ++shown === 3 : Math.random() < 0.22, art = crab ? 't-crab' : HX.pick(GOOD), el = h('button.glint', { 'aria-label': crab ? 'Crab' : 'Something shiny', style: { left: 12 + HX.rnd(76) + '%', top: 10 + HX.rnd(Math.max(20, 70 - (T - t) * 3)) + '%' } }, img(art));
      el.addEventListener('pointerdown', (e) => { e.stopPropagation(); if (ctx.over) return; el.remove(); if (crab) { t -= 2; sfx('teeth_clatter', 0.6); sfx('veg_splat', 0.4); sc.classList.add('shake'); ctx.after(() => sc.classList.remove('shake'), 340); } else { got++; sfx({ 't-shell': 'shell_shuffle', 't-ring': 'cart_coin_1', 't-bottle': 'potion_use', 't-gold': 'coin_drop', 't-bone': 'veg_bone', 't-boot': 'cloth_rustle' }[art], 0.55); } });
      sc.append(el); ctx.after(() => el.remove(), 1250);
    };
    ctx.every(spawn, 620);
    ctx.every(() => {
      if (ctx.over) return; t -= 0.1; wave.style.height = Math.min(100, (1 - t / T) * 100) + '%';
      ctx.info('Gathered: ' + got + '. Seconds: ' + Math.max(0, t).toFixed(0) + '. Grab six or more.');
      if (t <= 0) { sfx('veg_splat', 0.5); if (got >= 6) ctx.win({ mult: Math.min(1, got / 10), title: 'In time', text: 'The sea gave up ' + got + '. The rest it remembers and will hold until the next low tide.' }); else ctx.lose({ title: 'The water came back', art: 'spot-shallows', text: 'Gathered ' + got + ', and you need at least six. The sea does not hurry. You did, for nothing.' }); }
    }, 100);
  };

  // ---------- Glow Pool: see the night, remember the strikes ----------
  HX.games.vision = function (ctx) {
    const sc = h('div.scene'), vis = h('div.vis.rip'); sc.append(vis); ctx.body.append(HX.frame(sc, 'epic', 'ascension-mythic', true));
    // Another order every go. Repeat it, and that is what the wreck's chest is shut with; fail, and the lock stays as it was.
    const code = ctx.demo ? S().code : HX.newCode(S().code), got = h('div.row');
    ctx.body.append(got);
    let k = 0;
    ctx.info('Repeated: 0 of ' + code.length + '. Watch. The water shows it once.');
    sfx('magic_shimmer', 0.6);
    code.forEach((z, i) => ctx.after(() => { const d = HX.die(z, false, { cls: 'visdie' }); sc.append(d); sfx('hit_rogue|hit_physical_2', 0.5); ctx.after(() => d.remove(), 800); }, 1600 + i * 1000));
    ctx.after(() => {
      vis.style.filter = 'brightness(.35) blur(2px)';
      ctx.info('Repeated: 0 of ' + code.length + '. Repeat the strikes in the same order.');
      ctx.zones(tap);
    }, 1600 + code.length * 1000 + 300);
    function tap(z) {
      if (ctx.over) return;
      if (z !== code[k]) { sfx('combat_miss', 0.6); return ctx.lose({ title: 'The water lied', art: 'spot-pool', text: 'Or you did. The pool remembers everything but shows it once. Those who drank sleep badly, and you drank for nothing.' }); }
      got.append(HX.die(z, false, { cls: 'sm.ok' })); k++; ctx.info('Repeated: ' + k + ' of ' + code.length + '. Repeat the strikes in the same order.'); sfx('dice_hit_3', 0.6, 0.9 + k * 0.08);
      if (k === code.length) { const first = !S().codeKnown; S().code = code; S().codeKnown = 2; ctx.win({ art: 'spot-pool', title: 'Remembered', text: 'Five backs, one huge shadow and an acolyte with a bone in his hands. Now you know whose palm he laid it in. And the first two blows of Edric\'s lock.', loot: first ? [{ img: 'icon-padlock', t: 'two blows of the lock', cls: 'new' }] : [] }); }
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
