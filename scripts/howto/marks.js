// What the monk drew over the pictures: the bone hand taps, gold strokes show where a thing goes,
// a red cross says no, a green seal says yes. Page units, over everything.
(function () {
  const NS = 'http://www.w3.org/2000/svg', INK = '#140c07', GOLD = '#ffcf5a', RED = '#ff5a46', GREEN = '#7ddc6a';
  let box, svg;
  const at = (p, dx, dy) => {
    if (Array.isArray(p)) return [p[0] + (dx || 0), p[1] + (dy || 0)];
    const el = typeof p === 'string' ? document.querySelector(p) : p, r = el.getBoundingClientRect();
    return [r.left + r.width / 2 + (dx || 0), r.top + r.height / 2 + (dy || 0)];
  };
  function open() {
    if (box && box.isConnected) return;
    box = document.createElement('div'); box.id = 'an';
    box.style.cssText = 'position:fixed;inset:0;z-index:99999;pointer-events:none';
    svg = document.createElementNS(NS, 'svg'); svg.setAttribute('width', innerWidth); svg.setAttribute('height', innerHeight);
    svg.style.cssText = 'position:absolute;inset:0;overflow:visible';
    // A little unevenness: a pen, not a ruler.
    svg.innerHTML = '<filter id="pen" x="-20%" y="-20%" width="140%" height="140%" filterUnits="objectBoundingBox"><feTurbulence type="fractalNoise" baseFrequency=".045" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="3.2"/></filter>';
    box.append(svg); document.body.append(box);
  }
  const put = (tag, a, to) => { const e = document.createElementNS(NS, tag); for (const k in a) e.setAttribute(k, a[k]); to.append(e); return e; };
  function stroke(d, c, w, head, dash) {
    open();
    const g = put('g', { filter: 'url(#pen)', fill: 'none', 'stroke-linecap': 'round', 'stroke-linejoin': 'round' }, svg);
    put('path', { d, stroke: INK, 'stroke-width': w + 5 }, g);
    if (head) put('path', { d: head, stroke: INK, 'stroke-width': 6, fill: INK }, g);
    put('path', Object.assign({ d, stroke: c, 'stroke-width': w }, dash ? { 'stroke-dasharray': dash } : {}), g);
    if (head) put('path', { d: head, stroke: c, 'stroke-width': 1.5, fill: c }, g);
  }
  const tip = (x, y, a, s) => { const p = (r, t) => (x + r * Math.cos(a + t)).toFixed(1) + ' ' + (y + r * Math.sin(a + t)).toFixed(1); return 'M' + p(s * 0.75, 0) + 'L' + p(s, 2.35) + 'L' + p(s * 0.35, Math.PI) + 'L' + p(s, -2.35) + 'Z'; };
  const col = { gold: GOLD, red: RED, green: GREEN };
  window.AN = {
    at,
    clear() { if (box) box.remove(); box = null; },
    // From one thing to another; bend: how far the stroke bows sideways.
    arrow(a, b, o) {
      o = o || {}; a = at(a); b = at(b); const c = col[o.c || 'gold'], w = o.w || 5, bend = o.bend || 0;
      const mx = (a[0] + b[0]) / 2, my = (a[1] + b[1]) / 2, L = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
      const q = [mx - (b[1] - a[1]) / L * bend, my + (b[0] - a[0]) / L * bend], an = Math.atan2(b[1] - q[1], b[0] - q[0]);
      const e = [b[0] - Math.cos(an) * 8, b[1] - Math.sin(an) * 8];
      stroke('M' + a + 'Q' + q + ' ' + e, c, w, tip(e[0], e[1], an, 11), o.dash);
    },
    // Round a centre, degrees, clockwise when a1 > a0.
    arc(p, r, a0, a1, o) {
      o = o || {}; p = at(p); const c = col[o.c || 'gold'], k = Math.PI / 180, s = Math.sign(a1 - a0), e1 = a1 - s * 400 / r;
      const P = (d) => [p[0] + r * Math.cos(d * k), p[1] + r * Math.sin(d * k)], A = P(a0), B = P(e1);
      stroke('M' + A + 'A' + [r, r, 0, Math.abs(e1 - a0) > 180 ? 1 : 0, s > 0 ? 1 : 0] + ' ' + B, c, o.w || 5, tip(B[0], B[1], (e1 + s * 90) * k, 11));
    },
    line(pts, o) { o = o || {}; stroke('M' + pts.map((p) => at(p)).join('L'), col[o.c || 'gold'], o.w || 5, null, o.dash); },
    ring(p, r, o) { o = o || {}; const el = Array.isArray(p) ? null : typeof p === 'string' ? document.querySelector(p) : p; const c = at(p); r = r || el.getBoundingClientRect().width / 2 + 4;
      stroke('M' + (c[0] - r) + ' ' + c[1] + 'a' + r + ' ' + r + ' 0 1 1 ' + 2 * r + ' 0a' + r + ' ' + r + ' 0 1 1 ' + -2 * r + ' 0', col[o.c || 'gold'], o.w || 4); },
    frame(els, o) { o = o || {}; els = [].concat(els); const R = els.map((e) => (typeof e === 'string' ? document.querySelector(e) : e).getBoundingClientRect()), p = o.pad == null ? 2 : o.pad;
      const x = Math.min(...R.map((r) => r.left)) - p, y = Math.min(...R.map((r) => r.top)) - p, X = Math.max(...R.map((r) => r.right)) + p, Y = Math.max(...R.map((r) => r.bottom)) + p;
      stroke('M' + [x, y] + 'L' + [X, y] + 'L' + [X, Y] + 'L' + [x, Y] + 'Z', col[o.c || 'gold'], o.w || 4, null, o.dash); },
    pic(n, p, w, o) { open(); o = o || {}; const c = at(p), i = document.createElement('img'); i.src = o.src || HX.A(n);
      i.style.cssText = 'position:absolute;width:' + w + 'px;left:' + c[0] + 'px;top:' + c[1] + 'px;translate:' + (o.t || '-50% -50%') + ';rotate:' + (o.a || 0) + 'deg;transform-origin:' + (o.or || '50% 50%') + ';filter:' + (o.f || '') + ' drop-shadow(0 2px 3px #000c)'; box.append(i); },
    hand(p, dx, dy) { this.pic('ic-hand', at(p, dx || 0, dy || 0), 34, { t: '-45% 0', a: -18, or: '45% 0', f: 'drop-shadow(0 0 1.5px #000)' }); },
    // What a stroke ran over and must still be read: a copy of it on top.
    lift(sel) { open(); document.querySelectorAll(sel).forEach((e) => { const r = e.getBoundingClientRect(), k = e.cloneNode(true), c = getComputedStyle(e); for (const n of ['background', 'font', 'color', 'textShadow', 'display', 'placeItems', 'borderRadius']) k.style[n] = c[n]; k.style.cssText += ';position:absolute;margin:0;inset:auto;left:' + r.left + 'px;top:' + r.top + 'px;width:' + r.width + 'px;height:' + r.height + 'px;translate:none;transform:none'; box.append(k); }); },
    ok(p, w) { this.pic('slot-seal-claimed', p, w || 34); },
    no(p, w) { this.pic('fk-mark-cross', p, w || 34, { f: 'sepia(1) hue-rotate(-52deg) saturate(5) brightness(.8)' }); },
    num(p, n, w) { w = w || 26; const c = at(p); this.pic('fk-stud', c, w); const t = document.createElement('b'); t.textContent = n;
      t.style.cssText = 'position:absolute;left:' + c[0] + 'px;top:' + c[1] + 'px;translate:-50% -54%;font:600 ' + w * 0.6 + 'px Oswald,sans-serif;color:#fff3d6;text-shadow:0 1px 2px #000,0 0 3px #000'; box.append(t); },
  };
})();
