// Start, and keep the hero's state across a republish of the page.
(function () {
  const hot = window.claude && window.claude.hot;
  if (hot && hot.snapshot) hot.snapshot(() => ({ S: window.HX.S }));
  const go = (d) => window.HX.start(d || {});
  if (hot && hot.ready) hot.ready(go); else go((hot && hot.data) || {});
})();

// The forged loader stays until the painted map has arrived.
(function () {
  const b = document.getElementById('boot'), m = document.getElementById('mapimg'), off = () => b && b.remove();
  if (m && m.complete) off(); else { m && m.addEventListener('load', off); setTimeout(off, 8000); }
})();

window.HX.mapAir(document.getElementById('mapfx'));
