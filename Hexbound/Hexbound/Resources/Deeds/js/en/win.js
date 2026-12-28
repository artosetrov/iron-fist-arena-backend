// A win is an event (Art, 2026-12-28: "after a mini-game the win is not celebrated as it is after the arena, nor what you
// got and how far you have come"). Swords cross over the place's thing, the word is stamped, and only then the spoils are
// counted out: coins fly into the purse, XP fills the level, the new notch is hammered in, and what still waits today is
// named. A tap anywhere brings it all to its end.
// No trumpets here: the fanfare is for achievements (scripts/check_fanfare.py). This is iron, stone and coins.
(function () {
  const HX = window.HX, { h, img, sfx, $ } = HX;
  const TOP = 10;
  const num = (n) => Math.round(n).toLocaleString(document.documentElement.lang === 'en' ? 'en-US' : 'ru-RU');
  const clamp = (x) => Math.max(0, Math.min(1, x));
  const buzz = (kind) => HX.host({ type: 'haptic', kind });

  // Coins and sparks over everything. The loop sleeps when nothing is in the air.
  function air(root) {
    const cv = h('canvas.vic-air'); root.append(cv);
    const c = cv.getContext('2d'), dpr = Math.min(2, devicePixelRatio || 1), ps = [];
    let raf = 0, last = 0, dead = false;
    const pics = {};
    ['icon-gold', 'icon-xp'].forEach((n) => { const i = new Image(); i.onload = () => { const s = document.createElement('canvas'); s.width = s.height = 64; s.getContext('2d').drawImage(i, 0, 0, 64, 64); pics[n] = s; }; i.src = HX.A(n); });
    const fit = () => { cv.width = cv.clientWidth * dpr; cv.height = cv.clientHeight * dpr; };
    function step(now) {
      const dt = Math.min(0.04, (now - last) / 1000); last = now;
      c.setTransform(dpr, 0, 0, dpr, 0, 0); c.clearRect(0, 0, cv.width, cv.height);
      for (let i = ps.length - 1; i >= 0; i--) {
        const p = ps[i]; p.age += dt;
        if (p.age < 0) continue;
        if (p.age >= p.life) { ps.splice(i, 1); if (p.land) p.land(); continue; }
        const k = p.age / p.life;
        if (p.to) {
          // First thrown up, then drawn in: a bend, not a straight line.
          const e = k * k * (3 - 2 * k), u = 1 - e;
          p.x = u * u * p.from[0] + 2 * u * e * p.via[0] + e * e * p.to[0]; p.y = u * u * p.from[1] + 2 * u * e * p.via[1] + e * e * p.to[1];
        } else { p.vy += p.g * dt; p.x += p.vx * dt; p.y += p.vy * dt; }
        c.globalAlpha = p.to ? 1 : Math.min(1, (1 - k) * 2.4);
        if (p.pic) {
          if (!pics[p.pic]) continue;
          // A coin turns on its edge as it goes.
          c.save(); c.translate(p.x, p.y); c.rotate(p.a + p.w * p.age * 0.3); c.scale(p.pic === 'icon-gold' ? Math.max(0.2, Math.abs(Math.cos(p.w * p.age))) : 1, 1);
          c.drawImage(pics[p.pic], -p.r, -p.r, p.r * 2, p.r * 2); c.restore();
        } else { c.strokeStyle = p.col; c.lineWidth = p.r; c.beginPath(); c.moveTo(p.x, p.y); c.lineTo(p.x - p.vx * 0.03, p.y - p.vy * 0.03); c.stroke(); }
      }
      c.globalAlpha = 1;
      if (ps.length && !dead) raf = requestAnimationFrame(step); else { raf = 0; c.clearRect(0, 0, cv.width, cv.height); }
    }
    const wake = () => { if (!raf && !dead) { fit(); last = performance.now(); raf = requestAnimationFrame(step); } };
    const mid = (el) => { const r = el.getBoundingClientRect(), o = cv.getBoundingClientRect(); return [r.left - o.left + r.width / 2, r.top - o.top + r.height / 2]; };
    return {
      mid, wake,
      sparks(at, n, hot) { for (let i = 0; i < n; i++) { const an = Math.random() * 6.28, sp = 120 + Math.random() * 420; ps.push({ x: at[0], y: at[1], vx: Math.cos(an) * sp, vy: Math.sin(an) * sp - 90, g: 700, r: 1 + Math.random() * 1.8, col: hot || HX.pick(['#FFD75E', '#FFF1B8', '#F0913C']), age: 0, life: 0.45 + Math.random() * 0.6 }); } wake(); },
      fountain(at, n) { for (let i = 0; i < n; i++) ps.push({ pic: 'icon-gold', x: at[0], y: at[1], vx: (Math.random() - 0.5) * 460, vy: -260 - Math.random() * 380, g: 980, r: 8 + Math.random() * 7, a: Math.random() * 6, w: 6 + Math.random() * 9, age: -Math.random() * 0.25, life: 1.5 }); wake(); },
      carry(pic, from, to, n, span, land) { for (let i = 0; i < n; i++) { const a = [from[0] + (Math.random() - 0.5) * 90, from[1] + (Math.random() - 0.5) * 40]; ps.push({ pic, x: a[0], y: a[1], from: a, via: [a[0] + (Math.random() - 0.5) * 220, a[1] - 50 - Math.random() * 70], to, r: 11, a: 0, w: 7 + Math.random() * 6, age: -(span * i) / n, life: 0.55, land: () => land(i) }); } wake(); },
      clear() { ps.length = 0; },
      stop() { dead = true; cancelAnimationFrame(raf); },
    };
  }

  // A bar shows what was there dim and what this win has added bright: a sliver is still a sliver to be seen.
  const bar = (cls, was) => {
    const old = h('i'), add = h('i.add'), b = h('div.vic-bar' + (cls ? '.' + cls : ''), h('div', old, add));
    b.from = (v) => { was = clamp(v); old.style.width = was * 100 + '%'; add.style.left = was * 100 + '%'; b.set(was); };
    b.set = (v) => { const d = clamp(v) - was; add.style.width = d > 0 ? 'max(4px,' + d * 100 + '%)' : '0'; };
    b.from(was); return b;
  };

  // o: { art, title, text, btn, onTake }. Shown the moment the game is won; .pay(r) comes when the server has answered.
  // r: { paid, note, gold, xp, notch, more: [chips], word: what the app said about the hero }
  HX.victory = function (o) {
    const m = $('#modal'), srv = HX.SRV || {}, still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    const timers = new Set(); let quick = still, over = false, came = null, risen = false, finish = [], raf = 0;
    const at = (s, f) => { if (quick) return f(); const t = { f }; t.id = setTimeout(() => { timers.delete(t); f(); }, s * 1000); timers.add(t); };
    const sound = (n, v, rate) => { if (!quick) sfx(n, v, rate); };

    const title = h('h2', { style: { '--n': o.title.length } }, o.title);
    const thing = img(o.art, 'vic-thing');
    const spoils = h('div.vic-spoils', h('p.vic-wait', 'A runner is off to the city for your pay…'));
    const btns = h('div.btns');
    const card = h('div.vic-card.panel', o.text ? h('p.vic-say', o.text) : null, spoils, btns);
    const root = h('div.vic' + (still ? '.now' : ''),
      h('div.vic-rays'), h('i.vic-pen.l'), h('i.vic-pen.r'),
      h('div.vic-top', h('div.vic-mark', h('i.vic-ring'), h('i.vic-sw.l'), h('i.vic-sw.r'), thing), title), card);
    m.replaceChildren(root); m.classList.add('won'); m.hidden = false;
    const fx = air(root);

    function close() {
      if (over) return; over = true;
      timers.forEach((t) => clearTimeout(t.id)); cancelAnimationFrame(raf); fx.stop();
      m.classList.remove('won'); m.hidden = true; m.replaceChildren(); o.onTake();
    }
    // Everything at once, for a player who has seen it: nothing is lost but the wait.
    function hurry() {
      if (quick) return; quick = true;
      const late = [...timers]; timers.clear(); late.forEach((t) => clearTimeout(t.id)); cancelAnimationFrame(raf); fx.clear(); root.classList.add('now');
      const rest = finish; finish = []; rest.forEach((f) => f()); late.forEach((t) => t.f());
    }
    root.addEventListener('click', (e) => { if (!e.target.closest('button')) hurry(); });

    // A run of a number: f(0..1) every frame, f(1) for certain.
    function run(sec, f, then) {
      let done = false; const end = () => { if (done) return; done = true; f(1); then && then(); };
      if (quick) return end();
      finish.push(end);
      const t0 = performance.now();
      const step = () => { if (done || over) return; const k = clamp((performance.now() - t0) / 1000 / sec); if (k >= 1) { finish = finish.filter((x) => x !== end); return end(); } f(1 - Math.pow(1 - k, 2)); raf = requestAnimationFrame(step); };
      step();
    }

    // ---------- the beats of the emblem ----------
    at(0.12, () => sound('swing_whoosh', 0.5));
    at(0.34, () => { sound('combat_block', 0.6); buzz('medium'); if (!quick) fx.sparks(fx.mid(thing), 14); });
    at(0.72, () => {
      sound('stamp_slam', 0.85); sound('gong_hit', 0.45); buzz('stamp');
      if (quick) return;
      root.classList.add('hit'); fx.sparks(fx.mid(title), 46); if (srv.pays || !HX.SRV) fx.fountain(fx.mid(thing), 26);
    });
    at(1.15, rise);

    function rise() { if (risen) return; risen = true; root.classList.add('risen'); sound('ui_slide', 0.4); if (came) at(0.35, count); }

    // ---------- the count ----------
    function count() {
      const r = came, w = r.word || {}, day = srv.day;
      spoils.replaceChildren();
      const row = (el) => { spoils.append(el); return el; };
      const steps = [];

      if (r.gold) {
        const b = h('b', '+0'), sum = h('small'), cell = row(h('div.vic-row.gold', img('icon-gold'), h('span', b, h('em', 'gold')), sum));
        const show = (k) => { b.textContent = '+' + num(r.gold * k); if (w.purse != null) sum.replaceChildren('In your purse ', h('b', num(w.purse - r.gold * (1 - k)))); };
        show(0);
        steps.push((next) => {
          if (!quick) fx.carry('icon-gold', fx.mid(thing), fx.mid(cell.firstChild), Math.min(16, 5 + Math.round(r.gold / 12)), 0.7, (i) => { sound('cart_coin_1', 0.4, 0.9 + i * 0.045); cell.classList.remove('tick'); void cell.offsetWidth; cell.classList.add('tick'); if (i % 3 === 0) buzz('light'); });
          at(0.5, () => run(0.8, show, () => { cell.classList.add('full'); next(); }));
        });
      }

      if (r.xp) {
        const b = h('b', '+0'), sum = h('small'), hero = w.hero, line = hero ? bar('', hero.had / hero.need) : null, cell = row(h('div.vic-row.xp', img('icon-xp'), h('span', b, h('em', 'XP')), sum, line));
        const up = hero && hero.to > hero.level;
        const tell = (lvl, have, need) => sum.replaceChildren('Level ' + lvl + ' ', h('b', num(have) + ' / ' + num(need)));
        if (hero) { tell(hero.level, hero.had, hero.need); }
        steps.push((next) => {
          if (!quick) fx.carry('icon-xp', fx.mid(thing), fx.mid(cell.firstChild), 5, 0.35, () => {});
          sound('magic_shimmer', 0.35);
          const say = (k) => { b.textContent = '+' + num(r.xp * k); };
          if (!hero) return run(0.6, say, next);
          if (!up) return run(0.8, (k) => { say(k); const v = hero.had + (hero.have - hero.had) * k; line.set(v / hero.need); tell(hero.level, v, hero.need); }, next);
          // The bar runs over: the old level fills to the brim, the new one starts.
          run(0.6, (k) => { say(k * 0.7); const v = hero.had + (hero.need - hero.had) * k; line.set(v / hero.need); tell(hero.level, v, hero.need); }, () => {
            cell.classList.add('up'); line.from(0); sound('ui_upgrade_success', 0.7); buzz('stamp'); if (!quick) fx.sparks(fx.mid(cell), 40);
            run(0.5, (k) => { say(0.7 + 0.3 * k); line.set(hero.have * k / hero.toNeed); tell(hero.to, hero.have * k, hero.toNeed); }, () => { cell.append(h('div.vic-up', 'New level: ' + hero.to)); next(); });
          });
        });
      }

      if (r.more && r.more.length) row(h('div.loot', r.more.map((l) => h('span' + (l.cls ? '.' + l.cls : ''), img(l.img), h('b', l.t), l.l ? h('small', l.l) : null))));
      if (r.note) row(h('p.lnote', r.note));

      // The ten notches of the place: where the hero stands, and the one just won.
      if (srv.notch) {
        const top = r.notch || Math.max(srv.top || 0, srv.notch), was = r.notch ? r.notch - 1 : top;
        const pips = Array.from({ length: TOP }, (_, i) => h('i' + (i < was ? '.on' : '') + (i + 1 === srv.notch ? '.me' : ''), String(i + 1)));
        const head = h('div.vic-h', h('b', 'Notches'), h('small', was + ' of ' + TOP)), foot = h('p.vic-next');
        const box = row(h('div.vic-row.notch', head, h('div.vic-pips', pips), foot));
        const promise = r.notch && srv.next && !(w.hero && w.hero.to > w.hero.level) ? 'Tomorrow a clean win here pays: ' + num(srv.next) + ' gold.' : null;
        const say = r.notch ? promise || 'It gets harder from here.' : top >= TOP ? 'All ten are yours.' : srv.climbs ? 'To open a new one, carry off at least half.' : srv.notch < top ? 'The next one opens with a win on notch ' + top + '.' : 'A new one can be opened tomorrow.';
        if (!r.notch) foot.textContent = say;
        steps.push((next) => {
          if (!r.notch) return next();
          const p = pips[r.notch - 1];
          p.classList.add('on', 'new'); sound('anvil_strike', 0.7); buzz('heavy'); if (!quick) fx.sparks(fx.mid(p), 26, '#8FE6FF');
          head.lastChild.textContent = r.notch + ' of ' + TOP; head.firstChild.textContent = 'Notch opened: ' + r.notch; box.classList.add('lit'); foot.textContent = say;
          at(0.45, next);
        });
      }

      // How far today's round has come, and what still lies out there.
      if (day && day.open > 1) {
        const now = Math.min(day.open, day.done + (r.paid && srv.pays ? 1 : 0)), left = Math.max(0, day.left - (r.paid && srv.pays ? day.here : 0));
        const line = bar('thin', day.done / day.open), n = h('small', day.done + ' of ' + day.open);
        row(h('div.vic-row.day', h('div.vic-h', h('b', 'Deeds beyond the wall today'), n), line, h('p.vic-next', now >= day.open ? 'Every place has paid. Tomorrow it starts over.' : left ? 'Gold still lying out there: ' + num(left) + '.' : 'Places left: ' + (day.open - now) + '.')));
        steps.push((next) => { if (now === day.done) return next(); run(0.45, (k) => line.set((day.done + (now - day.done) * k) / day.open), () => { n.textContent = now + ' of ' + day.open; next(); }); });
      }

      [...spoils.children].forEach((el, i) => el.style.setProperty('--d', 0.07 * i + 's'));
      const go = () => {
        const s = steps.shift(); if (s) return s(go);
        btns.replaceChildren(h('button.pl.sm', { on: { click: () => { sfx(r.gold ? 'coins_jingle|coins_jingle_3' : 'ui_confirm', 0.5); buzz('light'); close(); } } }, h('span.in', r.paid ? 'Claim' : 'Next')));
        root.classList.add('done');
      };
      at(0.3, go);
    }

    return { pay(r) { if (came || over) return; came = r; if (risen) count(); }, hurry };
  };
})();
