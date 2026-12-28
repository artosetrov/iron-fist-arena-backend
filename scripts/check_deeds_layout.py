#!/usr/bin/env python3
"""Measures the deeds page (Hexbound/Hexbound/Resources/Deeds) on every iPhone size.

    pip install playwright pillow && playwright install chromium
    python3 scripts/check_deeds_layout.py                 # every phone, both languages
    python3 scripts/check_deeds_layout.py --phone 402x778 --lang ru --shots /tmp/deeds
    python3 scripts/check_deeds_layout.py --notch 1,5,10  # the games on those notches of difficulty (js/notches.js)

Every game is opened as the app opens it, and in each this is checked:
  spill   the scene does not run under the desk or the brief; nothing leaves the screen
  cut     no word is wider than the plate or the panel it stands on
  size    plates of one row have one size and one line
  ink     the letters themselves (pixels, not line boxes) stand in the middle of their plate, within 1 pt
Not run in CI: it needs a browser. Fails with exit code 1 when anything is off.
"""
import argparse
import io
import os
import sys
from pathlib import Path

from PIL import Image, ImageChops
from playwright.sync_api import sync_playwright

PAGE = (Path(__file__).resolve().parent.parent / 'Hexbound/Hexbound/Resources/Deeds/index.html').as_uri()
# What the page gets in the app: the screen less the notch and the home bar.
PHONES = {'375x647': 'SE', '375x728': '12/13 mini', '390x763': '14', '393x759': '15/16', '402x778': '16/17 Pro',
          '420x810': 'Air', '428x845': '14 Plus', '430x839': '15 Plus', '440x860': '16/17 Pro Max'}
SCALE = 3
STILL = '.fxl,.dm-hand,.dm-ring{display:none!important}*,*::before,*::after{animation:none!important;transition:none!important;text-shadow:none!important}'
# plate or panel, and whether its words are centred across as well as down
INK = [('.st-foot .pl', True), ('.info .sc', True), ('.st-foot .hint', True), ('.pot', True), ('.dm-tab', True),
       ('.dm-skip', True), ('.legend span', True), ('.say', False), ('#modal .btns .pl', True)]

# Where the face of the art lies off the middle of its picture, in points.
FACE = {'.pot': -2}

MEASURE = """() => {
  const out = [], vis = (e) => { const r = e.getBoundingClientRect(); return r.width && r.height && getComputedStyle(e).visibility !== 'hidden'; };
  const st = document.querySelector('#stage'), body = [...st.querySelectorAll('.st-body')].find(vis), b = body.getBoundingClientRect();
  [...body.children].filter(vis).forEach((e) => { const r = e.getBoundingClientRect(); const d = Math.max(r.bottom - b.bottom, b.top - r.top); if (d > 1.5) out.push('spill ' + e.className + ' ' + d.toFixed(1)); });
  st.querySelectorAll('.pl,.sc,.hint,.say,.pot,.legend,.note,.st-brief,h2,.xbtn,.rbtn,.fr,.die,.cartcol').forEach((e) => { if (!vis(e)) return; const r = e.getBoundingClientRect(); if (r.left < -1 || r.right > innerWidth + 1 || r.bottom > innerHeight + 1) out.push('spill off the screen ' + e.className); });
  st.querySelectorAll('.pl .in,.sc small,.hint,.legend span,.pot').forEach((e) => { if (!vis(e)) return; const p = e.closest('.pl,.sc') || e, q = document.createRange(); q.selectNodeContents(e); const t = q.getBoundingClientRect(), r = p.getBoundingClientRect(); const pad = e.closest('.pl') ? 6 : 3; if (t.width > r.width - 2 * pad || t.height > r.height + 1) out.push('cut "' + e.textContent + '" ' + t.width.toFixed(0) + ' of ' + r.width.toFixed(0)); });
  for (const row of ['.acts .pl', '.info .sc']) { const s = [...st.querySelectorAll(row)].filter(vis).map((e) => { const r = e.getBoundingClientRect(); return [r.top, r.height, row === '.info .sc' || !e.matches('.x') ? r.width : 0].map((v) => v.toFixed(0)).join('/'); }); if (new Set(s).size > 1) out.push('size ' + row + ' ' + s.join(' ')); }
  return out;
}"""


def ink(pg, sel, across):
    """How far the ink of each `sel` is from the middle, in points: [(text, dx, dy)]."""
    found = []
    for el in pg.query_selector_all(sel):
        if not el.is_visible():
            continue
        r = el.bounding_box()
        shot = lambda: Image.open(io.BytesIO(pg.screenshot(clip=r))).convert('RGB')
        with_words = shot()
        el.evaluate("e => { e.dataset.q = 1 }")
        tag = pg.add_style_tag(content='[data-q],[data-q] *{color:transparent!important}[data-q] img{opacity:0!important}')
        without = shot()
        tag.evaluate('e => e.remove()')
        el.evaluate("e => { delete e.dataset.q }")
        diff = ImageChops.difference(with_words, without).convert('L').point(lambda v: 255 * (v > 40))
        box = diff.getbbox()
        if not box:
            continue
        text = el.inner_text().replace('\n', ' ')
        dx = (box[0] + box[2] - diff.width) / 2 / SCALE if across else 0
        dy = (box[1] + box[3] - diff.height) / 2 / SCALE - FACE.get(sel, 0)
        found.append((text, dx, dy))
    return found


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--phone')
    ap.add_argument('--lang')
    ap.add_argument('--game')
    ap.add_argument('--shots')
    ap.add_argument('--notch', default='0', help='0: a go without a notch')
    a = ap.parse_args()
    bad = 0
    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path=os.environ.get('CHROME'), args=['--allow-file-access-from-files'])
        pg = browser.new_page()
        pg.goto(PAGE)
        spots = pg.evaluate("HX.D.SPOTS.filter(s => s.g && s.g.id !== 'duel').map(s => [s.id, s.g.id])")
        pg.close()
        for phone in ([a.phone] if a.phone else PHONES):
            w, h = map(int, phone.split('x'))
            for lang in ([a.lang] if a.lang else ['ru', 'en']):
                off = 0
                for notch, (spot, game) in [(int(n), s) for n in a.notch.split(',') for s in spots]:
                    if a.game and game not in a.game.split(','):
                        continue
                    ctx = browser.new_context(viewport={'width': w, 'height': h}, device_scale_factor=SCALE)
                    pg = ctx.new_page()
                    pg.add_init_script("window.webkit={messageHandlers:{deed:{postMessage(){}}}};window.HX_EMBED={spot:'%s',lang:'%s',server:{pays:true,gold:60,cost:5,notch:%d}};" % (spot, lang, notch))
                    pg.goto(PAGE)
                    pg.add_style_tag(content=STILL)
                    pg.wait_for_timeout(350)

                    def look(where):
                        nonlocal off
                        says = pg.evaluate(MEASURE)
                        # A shown round plays while it is measured: only what stands still in it is.
                        for sel, across in [i for i in INK if where != 'shown' or i[0].startswith('.dm')]:
                            # Under a window the desk is half covered: there the window is what counts.
                            if pg.is_visible('#modal') and not sel.startswith('#modal'):
                                continue
                            # A clock that ticks between the two pictures spoils one measure, not three.
                            for _ in range(3):
                                # A tail (р, у, щ, and Oswald's capital У) or a dot over Ё pulls the box, not the eye.
                                crooked = [(t, x, y) for t, x, y in ink(pg, sel, across)
                                           if abs(x) > 1.01 or abs(y) > (2.4 if any(c in 'рфцщудДЁЙУ,gjpqy(' for c in t) else 1.01)]
                                if not crooked:
                                    break
                            says += [f'ink {sel} "{t[:34]}" {x:+.1f} {y:+.1f}' for t, x, y in crooked]
                        for s in dict.fromkeys(says):
                            off += 1
                            print(f'{phone} {lang} {game}{f" notch {notch}" if notch else ""}/{where}: {s}')
                        if a.shots:
                            Path(a.shots).mkdir(parents=True, exist_ok=True)
                            pg.screenshot(path=f'{a.shots}/{phone}_{lang}_{game}{notch or ""}_{where}.png')

                    skip = pg.query_selector('.dm-skip')
                    if skip:
                        look('shown')
                        pg.click('.dm-skip')
                    else:
                        look('rules')
                        for _ in range(9):  # a place of one button opens on its rules: leaf them to the end
                            if not pg.is_visible('#modal'):
                                break
                            pg.click('#modal .btns .pl:not(.smoke)')
                            pg.wait_for_timeout(120)
                    pg.wait_for_timeout((9000 if notch else 5700) if game == 'vision' else 300)
                    look('play')
                    if game == 'poker':
                        pg.click('.acts button')
                        pg.wait_for_timeout(1300)
                        look('thrown')
                    if game == 'bridge':
                        for _ in range(6):  # until a strike gets past the shield
                            pg.click('.acts button >> nth=2')
                            pg.wait_for_timeout(1700)
                            if pg.is_visible('#modal'):
                                look('lost')
                                break
                            if pg.locator('.acts button').count() == 2:
                                look('past')
                                pg.click('.acts button >> nth=1')
                                pg.wait_for_timeout(300)
                    if game == 'zip':
                        pg.click('.rbtn')
                        pg.wait_for_timeout(300)
                        look('rules')
                    if game == 'lantern':
                        pg.click('.acts button')
                        pg.wait_for_timeout(100)
                        pg.evaluate('HX.reward({gold: 60, xp: 25, purse: 5370, hero: {level: 12, had: 900, need: 1800, to: 12, have: 925, toNeed: 1800}})')
                        pg.wait_for_timeout(700)
                        pg.click('.vic-mark')  # a tap brings the ceremony to its end
                        pg.wait_for_timeout(200)
                        look('won')
                    ctx.close()
                bad += off
                print(f'{phone} ({PHONES.get(phone, "?")}) {lang}: {off or "clean"}', flush=True)
        browser.close()
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
