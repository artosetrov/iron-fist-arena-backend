// What moves in the air of a place: sparks, snow, ash, rain, the blue motes of the god's blood.
// One small canvas over the scene, behind the game. It stops with the stage.
(function () {
  const HX = window.HX;
  // Which air each point has.
  HX.FXK = { stones: 'motes', sword: 'ash', colossus: 'dust', bones: 'embers', wreck: 'drip', mill: 'dust', camp: 'embers', tower: 'violet',
    pines: 'fire', cart: 'motes', skull: 'embers', rock: 'rain', bell: 'rain', wheel: 'embers', ice: 'snow', graves: 'ghost',
    shallows: 'mist', pool: 'motes', lantern: 'fire', cross: 'embers', shore: 'ash', gallery: 'dust', burrow: 'fire', dry: 'dust' };
  // n: how many; col: colour; r: radius; vx, vy: speed in px/s; life: seconds; from: where they are born.
  const K = {
    embers: { n: 34, col: [255, 150, 60], r: [1, 2.6], vy: [-70, -25], vx: [-12, 12], life: [2.5, 5], from: 'bottom', glow: 1, a: 0.9 },
    snow: { n: 60, col: [235, 240, 255], r: [1, 2.4], vy: [25, 70], vx: [-25, 5], life: [6, 10], from: 'top', a: 0.8 },
    dust: { n: 30, col: [220, 200, 160], r: [0.8, 2], vy: [-8, 8], vx: [-10, 10], life: [5, 9], from: 'any', a: 0.45 },
    ash: { n: 36, col: [170, 165, 160], r: [0.8, 2.2], vy: [12, 40], vx: [30, 80], life: [4, 8], from: 'top', a: 0.55 },
    motes: { n: 26, col: [72, 215, 255], r: [1, 2.4], vy: [-26, -8], vx: [-8, 8], life: [4, 8], from: 'any', glow: 1, a: 0.85 },
    violet: { n: 18, col: [190, 110, 255], r: [1, 2.2], vy: [-18, -6], vx: [-6, 6], life: [5, 9], from: 'any', glow: 1, a: 0.7 },
    fire: { n: 14, col: [255, 200, 90], r: [1.2, 2.4], vy: [-14, 14], vx: [-16, 16], life: [4, 8], from: 'any', glow: 1, wander: 1, a: 0.9 },
    rain: { n: 70, col: [170, 190, 210], r: [0.7, 1.1], vy: [520, 760], vx: [-90, -60], life: [1.2, 2], from: 'top', streak: 0.022, a: 0.4 },
    drip: { n: 22, col: [140, 190, 210], r: [0.9, 1.6], vy: [-6, 6], vx: [-6, 6], life: [5, 9], from: 'any', a: 0.45 },
    ghost: { n: 16, col: [150, 255, 170], r: [1, 2.2], vy: [-16, -5], vx: [-6, 6], life: [5, 9], from: 'any', glow: 1, a: 0.6 },
    mist: { n: 9, col: [200, 210, 215], r: [70, 130], vy: [-2, 2], vx: [6, 16], life: [10, 16], from: 'any', glow: 1, a: 0.06 },
  };
  const rnd = (a, b) => a + Math.random() * (b - a);
  // A soft dot drawn once and stamped for every glowing particle: cheaper than a shadow per particle.
  const sprites = {};
  function sprite(col) {
    const k = col.join();
    if (sprites[k]) return sprites[k];
    const c = document.createElement('canvas'); c.width = c.height = 64;
    const x = c.getContext('2d'), g = x.createRadialGradient(32, 32, 0, 32, 32, 32);
    g.addColorStop(0, 'rgba(' + k + ',1)'); g.addColorStop(0.25, 'rgba(' + k + ',.55)'); g.addColorStop(1, 'rgba(' + k + ',0)');
    x.fillStyle = g; x.fillRect(0, 0, 64, 64);
    return (sprites[k] = c);
  }

  // The game's own music: the dungeon theme while you walk and think, the boss theme when it comes to dice and blood.
  const TRACKS = { world: 's/music-world.mp3', fight: 's/music-fight.mp3' }, els = {}; let want = 'world', fade = 0;
  HX.music = function (k) {
    if (window.HX_EMBED) return;   // the game plays its own music
    want = k || want; const on = HX.S && HX.S.sound;
    if (on && !els[want]) { els[want] = new Audio(TRACKS[want]); els[want].loop = true; els[want].volume = 0; }
    if (on && want === 'fight' && els.fight.paused) els.fight.currentTime = 0;   // the boss theme always comes in from its first bar
    if (on) { const p = els[want].play(); if (p && p.catch) p.catch(() => {}); }
    clearInterval(fade);
    fade = setInterval(() => {
      let busy = false;
      for (const n in els) {
        const e = els[n], to = on && n === want ? 0.3 : 0, v = e.volume + Math.sign(to - e.volume) * Math.min(0.03, Math.abs(to - e.volume));
        e.volume = Math.max(0, Math.min(1, v)); if (Math.abs(to - e.volume) > 0.001) busy = true; else if (!to && !e.paused) e.pause();
      }
      if (!busy) clearInterval(fade);
    }, 40);
  };
  addEventListener('pointerdown', () => HX.music(), { once: true });
  // Dust and ash over the map itself, so the world is never a still picture.
  HX.mapAir = function (cv) { HX.fx({ off: [], frame(f) { const loop = (n) => { f(n); requestAnimationFrame(loop); }; requestAnimationFrame(loop); } }, cv, 'ash'); };

  HX.fx = function (ctx, cv, kind) {
    const api = { burst() {} };
    if (matchMedia('(prefers-reduced-motion: reduce)').matches) return api;
    const P = K[kind] || K.dust, c2 = cv.getContext('2d'), dpr = Math.min(2, devicePixelRatio || 1);
    let W = 0, H = 0, last = performance.now();
    const size = () => { W = cv.clientWidth; H = cv.clientHeight; cv.width = W * dpr; cv.height = H * dpr; };
    size(); addEventListener('resize', size); ctx.off.push(() => removeEventListener('resize', size));
    const born = (p, first) => {
      p.life = rnd(P.life[0], P.life[1]); p.age = first ? rnd(0, p.life) : 0; p.r = rnd(P.r[0], P.r[1]);
      p.vx = rnd(P.vx[0], P.vx[1]); p.vy = rnd(P.vy[0], P.vy[1]); p.x = rnd(-20, W + 20);
      p.y = P.from === 'bottom' ? (first ? rnd(H * 0.3, H) : H + 10) : P.from === 'top' ? (first ? rnd(0, H) : -10) : rnd(0, H);
      p.ph = rnd(0, 6.28); p.col = P.col; p.a = P.a; p.g = 0; p.glow = P.glow; return p;
    };
    const ps = []; for (let i = 0; i < P.n; i++) ps.push(born({}, true));
    const sparks = [];
    // Gold sparks when something goes right.
    api.burst = function () {
      for (let i = 0; i < 46; i++) {
        const an = rnd(0, 6.28), sp = rnd(90, 420);
        sparks.push({ x: W / 2, y: H * 0.42, vx: Math.cos(an) * sp, vy: Math.sin(an) * sp - 120, r: rnd(1.2, 3), age: 0, life: rnd(0.6, 1.3), col: [255, 215, 110], a: 1, g: 620, glow: 1, ph: 0 });
      }
    };
    ctx.frame((now) => {
      const dt = Math.min(0.05, (now - last) / 1000); last = now;
      c2.setTransform(dpr, 0, 0, dpr, 0, 0); c2.clearRect(0, 0, W, H);
      const draw = (p) => {
        const k = Math.sin(Math.PI * Math.min(1, p.age / p.life)), al = p.a * k;
        if (P.streak && !p.g) {
          c2.strokeStyle = 'rgba(' + p.col.join() + ',' + al + ')'; c2.lineWidth = p.r; c2.beginPath(); c2.moveTo(p.x, p.y); c2.lineTo(p.x - p.vx * P.streak, p.y - p.vy * P.streak); c2.stroke();
        } else if (p.glow) { c2.globalAlpha = al; const s = p.r * 7; c2.drawImage(sprite(p.col), p.x - s / 2, p.y - s / 2, s, s); c2.globalAlpha = 1; }
        else { c2.fillStyle = 'rgba(' + p.col.join() + ',' + al + ')'; c2.beginPath(); c2.arc(p.x, p.y, p.r, 0, 6.28); c2.fill(); }
      };
      for (const p of ps) {
        p.age += dt; if (p.age >= p.life || p.y < -30 || p.y > H + 30) born(p);
        const sway = P.wander ? Math.sin(now / 700 + p.ph) * 22 : Math.sin(now / 1300 + p.ph) * 6;
        p.x += (p.vx + sway) * dt; p.y += (p.vy + (P.wander ? Math.cos(now / 900 + p.ph) * 16 : 0)) * dt; draw(p);
      }
      for (let i = sparks.length - 1; i >= 0; i--) {
        const p = sparks[i]; p.age += dt; if (p.age >= p.life) { sparks.splice(i, 1); continue; }
        p.vy += p.g * dt; p.x += p.vx * dt; p.y += p.vy * dt; draw(p);
      }
    });
    return api;
  };
})();
