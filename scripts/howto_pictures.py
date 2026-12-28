#!/usr/bin/env python3
"""Takes the pictures of the Book's "How it is played" pages (`LoreHowTo.swift`).

They are the real games (Resources/Deeds), opened in a browser, brought to the moment a step
talks about, with the monk's marks drawn over them (`scripts/howto/marks.js`): the bone hand
taps, gold strokes show where a thing goes, red says no, green says yes.

The boards are examples, never the board of the game itself: the Book teaches, it does not
give the answer away.

    python3 scripts/howto_pictures.py               all of them
    python3 scripts/howto_pictures.py zip-1 rings   some, by the start of the name

The Runaway Cart and the dice duel are the app's own: their pictures are laid out from the app's art
and go to Resources/HowTo, which the store build carries too.

Writes Resources/Deeds/howto/<name>.webp; a picture with words in it is taken twice,
<name>-en.webp and <name>-ru.webp. The texts are in howto.json beside them.
Needs playwright (chromium), numpy, scipy and Pillow.
"""
import base64
import io
import json
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageFilter
from playwright.sync_api import sync_playwright
from scipy.ndimage import gaussian_filter, zoom

ROOT = Path(__file__).resolve().parent.parent
DEEDS = ROOT / 'Hexbound/Hexbound/Resources/Deeds'
OUT = DEEDS / 'howto'
MARKS = (ROOT / 'scripts/howto/marks.js').read_text()
SCENES = []


def scene(name, spot, words=False, pre='', clock=False, clip=None):
    """One picture. `pre` runs before the game starts, the function after; `clip` is what to keep."""
    def wrap(f):
        SCENES.append(dict(name=name, spot=spot, words=words, pre=pre, clock=clock, clip=clip, do=f))
        return f
    return wrap


# ---------- example boards ----------
def queens_board(n=5):
    """A board with one answer, other than the game's."""
    rng = random.Random(11)
    def answers(lands):
        found = []
        def go(r, cols, used):
            if r == n:
                found.append(cols); return
            for c in range(n):
                if c in cols or lands[r][c] in used or (cols and abs(cols[-1] - c) <= 1): continue
                go(r + 1, cols + [c], used | {lands[r][c]})
        go(0, [], set())
        return found
    while True:
        cols = list(range(n)); rng.shuffle(cols)
        if any(abs(a - b) <= 1 for a, b in zip(cols, cols[1:])): continue
        lands = [[-1] * n for _ in range(n)]
        for r, c in enumerate(cols): lands[r][c] = r
        while any(-1 in row for row in lands):
            r, c = rng.randrange(n), rng.randrange(n)
            if lands[r][c] < 0: continue
            y, x = rng.choice([(r - 1, c), (r + 1, c), (r, c - 1), (r, c + 1)])
            if 0 <= y < n and 0 <= x < n and lands[y][x] < 0: lands[y][x] = lands[r][c]
        if answers(lands) == [cols] and cols != [3, 0, 2, 4, 1]: return dict(n=n, lands=lands, sol=cols)


def zip_board(n=5):
    rng = random.Random(5)
    def go(path):
        if len(path) == n * n: return path
        r, c = path[-1]
        near = [(r - 1, c), (r + 1, c), (r, c - 1), (r, c + 1)]; rng.shuffle(near)
        for p in near:
            if 0 <= p[0] < n and 0 <= p[1] < n and p not in path:
                done = go(path + [p])
                if done: return done
    return dict(n=n, path=[list(p) for p in go([(0, 0)])], marks=[0, 6, 12, 18, 24])


LEVELS = json.loads((DEEDS / 'js/levels.js').read_text().split('=', 1)[1].rstrip().rstrip(';'))
# Ten notches of difficulty since 2026-12-27: the pictures are laid out on the first.
LEVELS = {k: v[0] if isinstance(v, list) else v for k, v in LEVELS.items()}
QUEENS, ZIP = queens_board(), zip_board()
W = LEVELS['arrows']['w']
ARROWS = dict(LEVELS['arrows'], roots=[dict(d={'L': 'R', 'R': 'L'}.get(r['d'], r['d']), cells=[[y, W - 1 - x] for y, x in r['cells']]) for r in LEVELS['arrows']['roots']])
RIVETS = dict(LEVELS['rivets'], plates=[dict(p, x=300 - p['x'] - p['w']) for p in LEVELS['rivets']['plates']],
              rivets=[dict(r, x=300 - r['x'], c=(r['c'] + 1) % 3) for r in LEVELS['rivets']['rivets']])
lv = lambda **k: ''.join('HX.L.%s=%s;' % (n, json.dumps(v)) for n, v in k.items())
# What the dice and the bags give out, in order; then chance again.
rig = lambda *q: 'const Q=%s,R0=HX.rnd;HX.rnd=(n)=>Q.length?Q.shift():R0(n);' % json.dumps(list(q))

JS = """
window.$1=(s)=>document.querySelector(s);window.$A=(s)=>[...document.querySelectorAll(s)];
window.cell=(i)=>$A('.st-body .cell')[i];
"""
BOARD = ['.st-body .fr']


# ---------- Standing Stones ----------
def q(r, c): return r * 5 + c
def fighter(pg, r, c):
    pg.evaluate('i=>cell(i).click()', q(r, c))
S = QUEENS['sol']
@scene('queens-1', 'stones', pre=lv(queens=QUEENS), clip=BOARD)
def _(pg):
    pg.evaluate("i=>{AN.pic('p-'+HX.L.queens.lands[2][i%5],AN.at(cell(i)),40);AN.ring(cell(i));AN.hand(cell(i),10,14)}", q(2, S[2]))

@scene('queens-2', 'stones', pre=lv(queens=QUEENS), clip=BOARD)
def _(pg):
    r = 2; c = S[2]; fighter(pg, r, c)
    pg.evaluate('''([i,r,c])=>{const a=cell(i);for(const [y,x] of [[r,0],[r,4],[0,c],[4,c]]){const t=cell(y*5+x);if(t!==a&&(Math.abs(y-r)>1||Math.abs(x-c)>1))AN.arrow(AN.at(a,(x-c)*13,(y-r)*13),AN.at(t))}}''', [q(r, c), r, c])

@scene('queens-3', 'stones', pre=lv(queens=QUEENS), clip=BOARD)
def _(pg):
    r = 2; c = S[2]; d = c + 1 if c < 4 else c - 1
    fighter(pg, r, c); fighter(pg, r + 1, d)
    pg.evaluate('([a,b])=>{AN.frame([cell(a),cell(b)],{c:"red"});AN.no([ (AN.at(cell(a))[0]+AN.at(cell(b))[0])/2,(AN.at(cell(a))[1]+AN.at(cell(b))[1])/2],40)}', [q(r, c), q(r + 1, d)])

@scene('queens-4', 'stones', pre=lv(queens=QUEENS), clip=BOARD)
def _(pg):
    for r in range(5): fighter(pg, r, S[r])
    pg.evaluate("AN.ok(AN.at('.st-body .fr',120,118),58)")


# ---------- Pine Trail ----------
P = [r * 5 + c for r, c in ZIP['path']]
def walk(pg, cells):
    for k, i in enumerate(cells):
        b = pg.locator('.zp .cell').nth(i).bounding_box(); pg.mouse.move(b['x'] + b['width'] / 2, b['y'] + b['height'] / 2, steps=4)
        if not k: pg.mouse.down()
    pg.mouse.up()

@scene('zip-1', 'pines', pre=lv(zip=ZIP), clip=BOARD)
def _(pg):
    walk(pg, P[:7]); pg.evaluate("([a,b])=>{AN.num(AN.at(cell(a),-20,-20),1);AN.hand(cell(b),4,8)}", [P[0], P[6]])

@scene('zip-2', 'pines', pre=lv(zip=ZIP), clip=BOARD)
def _(pg):
    walk(pg, P[:13]); pg.evaluate("p=>{AN.line(p.slice(12).map(cell),{dash:'2 11',w:4});AN.arrow(cell(p[23]),AN.at(cell(p[24]),0,20),{w:4});AN.lift('.zp .mk')}", P)

@scene('zip-3', 'pines', pre=lv(zip=ZIP), clip=BOARD)
def _(pg):
    walk(pg, P[:13]); pg.evaluate("p=>{AN.line(p.map(cell),{c:'red',dash:'2 11',w:5});AN.ring(cell(p[p.length-1]),27);AN.hand(cell(p[p.length-1]),6,8);AN.no(AN.at(cell(p[0]),0,30),30);AN.lift('.zp .mk')}", P[12:5:-1])

@scene('zip-4', 'pines', pre=lv(zip=ZIP), clip=BOARD)
def _(pg):
    walk(pg, P); pg.evaluate("i=>AN.ok(AN.at(cell(i),18,18),50)", P[24])


# ---------- Root Burrow ----------
ROOTS = """window.RT=HX.L.arrows.roots;window.gone=new Set();
window.free=(i)=>{const D={U:[-1,0],D:[1,0],L:[0,-1],R:[0,1]},r=RT[i];let [y,x]=r.cells[r.cells.length-1];const p=[];for(;;){y+=D[r.d][0];x+=D[r.d][1];if(y<0||x<0||y>=HX.L.arrows.h||x>=HX.L.arrows.w)return {ok:true,p};const j=RT.findIndex((q,k)=>!gone.has(k)&&q.cells.some((c)=>c[0]===y&&c[1]===x));if(j>=0)return {ok:false,j};p.push([y,x])}};
window.G=()=>$A('.root');window.xy=(y,x)=>{const b=$1('.arf').getBoundingClientRect(),c=b.width/HX.L.arrows.w;return [b.left+(x+.5)*c,b.top+(y+.5)*c]};
window.leave=(i,o)=>{const r=RT[i],D={U:[-1,0],D:[1,0],L:[0,-1],R:[0,1]}[r.d],h=r.cells[r.cells.length-1],e=h.slice();while(e[0]>=0&&e[1]>=0&&e[0]<HX.L.arrows.h&&e[1]<HX.L.arrows.w){e[0]+=D[0];e[1]+=D[1]}AN.arrow(xy(h[0]+D[0]*.5,h[1]+D[1]*.5),xy(e[0]+D[0]*.25,e[1]+D[1]*.25),o)};"""
BURROW = ['.st-body .fr', '.st-foot .score']

@scene('arrows-1', 'burrow', pre=lv(arrows=ARROWS), clip=BOARD)
def _(pg):
    pg.evaluate(ROOTS + "const i=RT.map((_,k)=>k).filter(k=>free(k).ok).sort((a,b)=>free(b).p.length-free(a).p.length)[0];AN.frame(G()[i]);leave(i);const h=RT[i].cells[0];AN.hand(xy(...h),4,8)")

@scene('arrows-2', 'burrow', words=True, pre=lv(arrows=ARROWS), clip=BURROW)
def _(pg):
    pg.evaluate(ROOTS + "const i=RT.map((_,k)=>k).filter(k=>!free(k).ok&&RT[free(k).j].cells.length>1).sort((a,b)=>RT[b].cells.length-RT[a].cells.length)[0],j=free(i).j;G()[i].click();setTimeout(()=>{AN.frame(G()[i]);AN.frame(G()[j],{c:'red'});AN.no(G()[j],38);AN.frame($A('.st-foot .sc')[1],{c:'red'})},600)")
    pg.wait_for_timeout(800)

@scene('arrows-3', 'burrow', pre=lv(arrows=ARROWS), clip=BOARD)
def _(pg):
    pg.evaluate(ROOTS + "let n=0;RT.forEach((_,k)=>{if(free(k).ok&&n<9){n++;leave(k,{w:4});AN.num(xy(...RT[k].cells[0]),n,24)}})")


# ---------- The Drowned Yard ----------
def drag(pg, k, row, col, w, hh, drop):
    b = pg.locator('.tray .pc').nth(k).bounding_box(); c = pg.locator('.bl .cell').first.bounding_box(); s = c['width'] + 3
    pg.mouse.move(b['x'] + b['width'] / 2, b['y'] + b['height'] / 2); pg.mouse.down()
    pg.mouse.move(c['x'] + col * s + w * s / 2, c['y'] + row * s + hh * s + 46, steps=6)
    if drop: pg.mouse.up()
YARD = ['.st-body .fr', '.st-body .tray']

@scene('blocks-1', 'graves', pre=rig(9, 7, 3), clip=YARD)
def _(pg):
    b = pg.evaluate("AN.at($A('.tray .pc')[0])"); drag(pg, 0, 6, 3, 2, 2, False)
    pg.evaluate("p=>{const g=AN.at('.pc.drag');AN.arrow([p[0],p[1]-6],[g[0]-6,g[1]+30],{bend:-30});AN.frame('.pc.drag');AN.hand(p,2,6)}", b)

@scene('blocks-2', 'graves', pre=rig(9, 7, 3), clip=BOARD)
def _(pg):
    drag(pg, 0, 6, 3, 2, 2, False)
    pg.evaluate("$A('.pc.drag').forEach(e=>e.style.opacity=1);AN.frame($A('.bl .cell').slice(48,56),{c:'green',pad:1});AN.frame($A('.bl .cell').slice(56,64),{c:'green',pad:1});AN.num(AN.at(cell(48),-15),1,24);AN.num(AN.at(cell(56),-15),2,24);AN.arrow(AN.at(cell(43),18,-8),AN.at(cell(59),18,4))")

@scene('blocks-3', 'graves', pre=rig(15, 7, 3), clip=YARD)
def _(pg):
    drag(pg, 0, 5, 4, 3, 2, False)
    pg.evaluate("AN.no('.pc.drag',54)")

@scene('blocks-4', 'graves', pre=rig(11, 12, 15), clip=YARD)
def _(pg):
    pg.evaluate("const c=$A('.bl .cell');AN.frame([c[36],c[46-8]].concat(c[20]),{c:'gold',dash:'2 10'});AN.num($A('.tray .pc')[2],1);AN.num($A('.tray .pc')[0],2);AN.num($A('.tray .pc')[1],2);AN.arrow(AN.at($A('.tray .pc')[2],0,-26),AN.at(c[28],20,30),{bend:26})")


# ---------- The Old Mill ----------
# Each piece takes a place out of those still empty: 12 13 14 15, then 8 10.
MILL = rig(12, 12, 12, 12, 8, 9)
@scene('merge-1', 'mill', pre=MILL, clip=BOARD)
def _(pg):
    pg.evaluate("AN.arrow(AN.at(cell(5),52),AN.at(cell(4),-4),{w:8});AN.hand(cell(5),58,4);AN.frame([cell(14),cell(15)]);AN.frame([cell(8),cell(10)])")

@scene('merge-2', 'mill', pre=MILL + 'Q.push(3);', clip=BOARD)
def _(pg):
    pg.evaluate("Math.random=()=>.5;HX._slide('L')"); pg.wait_for_timeout(350)
    pg.evaluate("AN.ring(cell(14));AN.ring(cell(8));AN.num(AN.at(cell(14),26,-26),'2→1'.length>9?1:1,24);AN.num(AN.at(cell(8),26,-26),1,24);const n=$A('.mg .cell').findIndex(c=>c.classList.contains('new'));AN.ring(cell(n),0,{c:'green'});AN.num(AN.at(cell(n),26,-26),2,24)")

@scene('merge-3', 'mill', pre=MILL, clip=['#ladder'])
def _(pg):
    pg.evaluate("""const f=HX.h('div',{id:'ladder',style:{position:'fixed',left:'6px',right:'6px',top:'240px',height:'190px',background:'url('+HX.A('g-mill')+') center/cover',zIndex:9999,boxShadow:'inset 0 0 0 200px #0e0a08b8'}});document.body.append(f);
      const P=[[60,50],[165,50],[270,50],[335,135],[215,135],[80,135]];P.forEach((p,k)=>{AN.pic('b-'+(k+1),[p[0]+6,p[1]+240],k===5?84:62)});P.slice(0,5).forEach((p,k)=>{const n=P[k+1],a=Math.atan2(n[1]-p[1],n[0]-p[0]);AN.arrow([p[0]+6+Math.cos(a)*36,p[1]+240+Math.sin(a)*36],[n[0]+6-Math.cos(a)*(k===4?46:36),n[1]+240-Math.sin(a)*36])});AN.ring([86,375],48)""")

@scene('merge-4', 'mill', pre=MILL, clip=BOARD)
def _(pg):
    pg.evaluate("AN.ring(cell(12));AN.arrow(AN.at(cell(6),30,-30),AN.at(cell(4),0,-30),{w:7});AN.arrow(AN.at(cell(3),-10,-20),AN.at(cell(11),-10,20),{w:7});AN.no(AN.at(cell(1)),46);AN.arrow(AN.at(cell(1),34),AN.at(cell(1),-34),{c:'red'});")


# ---------- Horned Skull ----------
# The claw lies along row 1, the vertebra stands in column 4, the skull is at 4:1.
DIG = """const dig=HX.games.dig,R0=HX.rnd,M0=Math.random;HX.games.dig=(ctx)=>{const T=[.1,.9,.1],Q=[1,1,3,4,4,1];
  Math.random=()=>T.length?T.shift():M0();HX.rnd=(n)=>Q.length?Q.shift():R0(n);dig(ctx);Math.random=M0;HX.rnd=R0}"""
at = lambda r, c: r * 6 + c
def hit(pg, *cells):
    for r, c in cells: pg.evaluate('i=>cell(i).click()', at(r, c))
    pg.wait_for_timeout(200)

@scene('dig-1', 'skull', pre=DIG, clip=BOARD)
def _(pg):
    hit(pg, (1, 5))
    pg.evaluate("a=>{AN.frame(a.map(cell));AN.hand(cell(11),2,10)}", [at(0, 3), at(3, 5)])

@scene('dig-2', 'skull', pre=DIG, clip=BOARD)
def _(pg):
    hit(pg, (1, 5), (0, 4))
    pg.evaluate("([a,b,g])=>{AN.frame(a.map(cell),{dash:'2 10'});AN.frame(b.map(cell));AN.ring(cell(g),0,{c:'green'})}", [[at(0, 3), at(3, 5)], [at(0, 3), at(1, 5)], at(1, 3)])

@scene('dig-3', 'skull', pre=DIG, clip=BOARD)
def _(pg):
    hit(pg, (1, 5), (0, 4), (1, 3), (1, 2))
    pg.evaluate("([a,b])=>{AN.arrow(AN.at(cell(a),18),AN.at(cell(b)));AN.hand(cell(b),2,12)}", [at(1, 3), at(1, 1)])

@scene('dig-4', 'skull', pre=DIG, clip=BOARD)
def _(pg):
    hit(pg, (1, 5), (0, 4), (1, 3), (1, 2), (1, 1), (4, 1), (3, 4), (4, 4))
    pg.evaluate("p=>{p.forEach((c,k)=>AN.frame(c.map(cell),{c:'green'}));AN.ok(AN.at(cell(35)),46)}", [[at(1, 1), at(1, 3)], [at(3, 4), at(4, 4)], [at(4, 1)]])


# ---------- The Lost Cart ----------
SORT = dict(cap=4, best=11, carts=[[0, 1, 2, 0], [1, 1, 2], [2, 0, 1, 0], [2]])
SORT_END = dict(cap=4, best=11, carts=[[0, 0, 0], [1, 1, 1, 1], [2, 2, 2, 2], [0]])
CARTS = ['.st-body .carts']
top = "const top=(i)=>{const c=$A('.cartcol')[i],m=c.querySelectorAll('img');return m.length?m[m.length-1]:c};const spot=(i)=>AN.at(top(i),0,-34);"
@scene('sort-1', 'cart', pre=lv(sort=dict(SORT, carts=[[0, 1, 2, 0], [1, 0], [2, 0, 1, 1], [2, 2, 1]])), clip=CARTS)
def _(pg):
    pg.evaluate("$A('.cartcol')[0].click()"); pg.wait_for_timeout(300)
    pg.evaluate(top + "AN.arrow(AN.at(top(0),8,-16),spot(1),{bend:-34});AN.num(AN.at(top(0),-26),1,24);AN.num(AN.at(top(1),30,-30),2,24);AN.hand(top(1),2,8)")

@scene('sort-2', 'cart', pre=lv(sort=dict(SORT, carts=[[0, 1, 2, 0], [1, 1, 2], [2, 0, 1, 0], []])), clip=CARTS)
def _(pg):
    pg.evaluate(top + "const e=AN.at($A('.cartcol')[3],0,78);AN.arrow(AN.at(top(2),18,-10),[e[0],e[1]-6],{bend:-40});AN.arrow(AN.at(top(0),6,-22),AN.at(top(1),-4,-22),{c:'red',bend:-18});AN.no(AN.at(top(1),0,-46),32);AN.ok([e[0],e[1]+34],34)")

@scene('sort-3', 'cart', pre=lv(sort=SORT_END), clip=CARTS)
def _(pg):
    pg.evaluate(top + "AN.arrow(AN.at(top(3),-4,-18),spot(0),{bend:70});AN.ok(AN.at($A('.cartcol')[1],0,92),36);AN.ok(AN.at($A('.cartcol')[2],0,92),36)")


# ---------- The Fallen Colossus ----------
RIV = """window.L=HX.L.rivets;window.out=new Set();window.K=()=>$A('.rv .rvt');window.falls=(z)=>L.rivets.every((q,i)=>L.plates[q.p].z!==z||out.has(i));
window.cov=(i)=>{const r=L.rivets[i];return L.plates.find((q)=>q.z>L.plates[r.p].z&&!falls(q.z)&&q.x-6<r.x&&r.x<q.x+q.w+6&&q.y-6<r.y&&r.y<q.y+q.h+6)};
window.pull=(i)=>{out.add(i);K()[i].click()};window.opened=()=>L.rivets.map((_,i)=>i).filter(i=>!out.has(i)&&!cov(i));"""
CHEST = ['.st-body .fr', '.st-body .rtray']
@scene('rivets-1', 'colossus', pre=lv(rivets=RIVETS), clip=CHEST)
def _(pg):
    pg.evaluate(RIV + "const i=opened().sort((a,b)=>L.rivets[b].y-L.rivets[a].y)[0];AN.ring(K()[i]);AN.arrow(AN.at(K()[i],0,18),AN.at($A('.rtray i')[0],0,-14),{bend:-20});AN.hand(K()[i],4,8)")

@scene('rivets-2', 'colossus', pre=lv(rivets=RIVETS), clip=BOARD)
def _(pg):
    pg.evaluate(RIV + "const i=L.rivets.map((_,i)=>i).filter(i=>cov(i)&&L.rivets[i].p>0).sort((a,b)=>L.rivets[b].p-L.rivets[a].p)[0],z=cov(i);AN.frame($A('.plt')[L.plates.indexOf(z)],{c:'red'});AN.no(K()[i],36);L.rivets.forEach((r,k)=>{if(L.plates[r.p]===z)AN.ring(K()[k])})")

@scene('rivets-3', 'colossus', pre=lv(rivets=RIVETS), clip=CHEST)
def _(pg):
    # Two of a kind in the tray, the third in reach.
    ok = pg.evaluate(RIV + """(()=>{for(const c of [0,1,2]){const o=opened().filter(i=>L.rivets[i].c===c);if(o.length>=3){pull(o[0]);pull(o[1]);window.third=o[2];return true}}return false})()""")
    assert ok; pg.wait_for_timeout(500)
    pg.evaluate("AN.ring(K()[third]);AN.arrow(AN.at(K()[third],0,18),AN.at($A('.rtray i')[2],0,-14),{bend:24});AN.frame($A('.rtray i').slice(0,3),{c:'green',pad:3})")

@scene('rivets-4', 'colossus', pre=lv(rivets=RIVETS), clip=['.st-body .rtray'])
def _(pg):
    pg.evaluate("$1('.rtray').replaceChildren(...[0,1,0,2,1].map(c=>HX.h('i',HX.h('b.rvt.c'+c,{style:{position:'static',margin:0,width:'30px',height:'30px'}}))));AN.frame($A('.rtray i'),{c:'red',pad:4});AN.no(AN.at('.rtray',92,-20),36)")


# ---------- The Great Wheel ----------
WHEEL = rig(1, 0, 1)
needle = "const w=$1('.rg'),R=$A('.rg .r'),C=AN.at(w),s=w.getBoundingClientRect().width/2;"
@scene('rings-1', 'wheel', pre=WHEEL, clip=['.st-body .rg', '.needle'])
def _(pg):
    pg.evaluate(needle + "$A('.rg .r i').forEach((m,k)=>{AN.ring(m,17);AN.num(AN.at(m,(AN.at(m)[0]<C[0]?-1:1)*26,-6),k+1,22)});AN.ring('.needle',22,{c:'green'})")

@scene('rings-2', 'wheel', pre=WHEEL, clip=['.st-body .rg', '.needle'])
def _(pg):
    pg.evaluate(needle + "AN.arc(C,s*.82,100,190);AN.arc(C,s*.54,100,190);AN.hand([C[0]+s*.62,C[1]+s*.55],0,0);AN.num([C[0]+s*.86,C[1]+s*.3],1,26)")

@scene('rings-3', 'wheel', pre=WHEEL, clip=['.st-body .rg', '.needle'])
def _(pg):
    pg.evaluate("$A('.rg .r')[0].click();$A('.rg .r')[0].click()"); pg.wait_for_timeout(600)
    pg.evaluate(needle + "AN.arc(C,s*.54,20,120);AN.arc(C,s*.33,160,60,{c:'red'});AN.hand([C[0]-s*.46,C[1]+s*.3],0,0);AN.num([C[0]-s*.62,C[1]+s*.1],2,26);AN.ok([C[0]+s*.24,C[1]-s*.86],28)")

@scene('rings-4', 'wheel', pre=WHEEL, clip=['.st-body .rg', '.needle'])
def _(pg):
    pg.evaluate("for(const k of [0,0,1,2,2])$A('.rg .r')[k].click()"); pg.wait_for_timeout(450)
    pg.evaluate(needle + "AN.frame($A('.rg .r i'),{c:'green',pad:5});AN.ok([C[0]+s*.4,C[1]-s*.62],44)")


# ---------- Buried Bell ----------
LIAR = {'en': ['Exactly one lies.', ['Thorgul', 'The cart came up empty today.'], ['Rix', 'Thorgul is telling the truth.'], ['Gretta', 'The cart came up full.']],
        'ru': ['Лжёт ровно один.', ['Торгул', 'Сегодня вагонетка пришла пустой.'], ['Рикс', 'Торгул говорит правду.'], ['Гретта', 'Вагонетка пришла полной.']]}
BELL = 'const X=%s[document.documentElement.lang==="en"?"en":"ru"];HX.D.LIAR=[1,2,3].map(()=>({rule:X[0],say:[[X[1][0],"npc-mine-face",X[1][1]],[X[2][0],"npc-scavenger-face",X[2][1]],[X[3][0],"npc-dungeon-face",X[3][1]]],liar:2,why:""}));' % json.dumps(LIAR, ensure_ascii=False)
VOICES = ['.st-body .pot', '.st-body .say:last-child']
@scene('liar-1', 'bell', words=True, pre=BELL, clip=VOICES)
def _(pg):
    pg.evaluate("AN.frame('.st-body .pot',{pad:3});AN.num(AN.at('.st-body .pot',-112),1);$A('.st-body .say').forEach(e=>AN.num(AN.at(e,170,-20),2,24))")

@scene('liar-2', 'bell', words=True, pre=BELL, clip=VOICES)
def _(pg):
    pg.evaluate("const s=$A('.st-body .say');AN.frame([s[0],s[1]],{c:'green'});AN.arrow(AN.at(s[1],130,-8),AN.at(s[0],130,14),{c:'green'});AN.frame(s[2],{c:'red'});AN.no(AN.at(s[2],140),36)")

@scene('liar-3', 'bell', words=True, pre=BELL, clip=['.st-body .bellimg', '.st-body .say:last-child'])
def _(pg):
    pg.evaluate("$A('.st-body .say')[2].click()"); pg.wait_for_timeout(300)
    pg.evaluate("AN.hand($A('.st-body .say')[2],96,4);AN.arc('.st-body .bellimg',62,200,250,{});AN.arc('.st-body .bellimg',62,-20,-70,{});AN.ok(AN.at($A('.st-body .say')[2],152,-14),34)")


# ---------- Glacier Edge ----------
ICE = 'HX.shuffle=(a)=>a.length===7?[a[1],a[3],a[6],a[0],a[2],a[4],a[5]]:[4,9,12,2,6,3,7,11,5,1,8,10];'
@scene('faces-1', 'ice', words=True, pre=ICE, clip=['.st-body .say', '.st-body .icegrid'])
def _(pg):
    pg.evaluate("AN.frame('.st-body .say div',{pad:4});const t=$1('[data-i=\"3\"]');AN.arrow(AN.at('.st-body .say',60,26),AN.at(t,16,-34),{bend:-20});AN.ring(t,0,{c:'green'});AN.hand(t,4,10)")

@scene('faces-2', 'ice', words=True, pre=ICE, clip=['.st-body .say', '.st-body .icegrid'])
def _(pg):
    pg.evaluate("$1('[data-i=\"5\"]').click();$1('[data-i=\"8\"]').click()"); pg.wait_for_timeout(500)
    pg.evaluate("AN.no('[data-i=\"8\"]',44);const b=AN.at('.st-body .timer');AN.frame('.st-body .timer',{c:'red',pad:3});AN.arrow([b[0]+120,b[1]],[b[0]+20,b[1]],{c:'red'})")


# ---------- The Giant's Sword ----------
SWORD = ['.st-body .scene']
@scene('sword-1', 'sword', clock=True, clip=SWORD)
def _(pg):
    pg.clock.run_for(330)
    pg.evaluate("const c=AN.at('.ringtg');[45,135,225,315].forEach(a=>{const k=a*Math.PI/180;AN.arrow([c[0]+92*Math.cos(k),c[1]+92*Math.sin(k)],[c[0]+50*Math.cos(k),c[1]+50*Math.sin(k)])});AN.no([c[0]+128,c[1]-100],40)")

@scene('sword-2', 'sword', words=True, clock=True, clip=['.st-body .scene', '.st-foot button'])
def _(pg):
    pg.clock.run_for(1010)
    pg.evaluate("const c=AN.at('.ringtg');AN.ring(c,46,{c:'green'});AN.ok([c[0]+76,c[1]-56],42);AN.hand('.st-foot button',30,0)")


# ---------- The Watchtower ----------
CAVE = ['.st-body .fr', '.st-foot button']
@scene('watch-1', 'tower', words=True, clock=True, clip=CAVE)
def _(pg):
    pg.evaluate("$1('.eyes').classList.add('on')"); pg.wait_for_timeout(400)
    pg.evaluate("AN.ring('.eyes',74);AN.arrow(AN.at('.eyes',60,56),AN.at('.st-foot button',40,-30),{bend:-40});AN.hand('.st-foot button',34,0)")

@scene('watch-2', 'tower', clock=True, clip=BOARD)
def _(pg):
    pg.evaluate("const s=$1('.st-body .scene');[[22,30],[64,18],[48,34]].forEach(([l,t])=>{const c=HX.h('div.crow',{style:{left:l+'%',top:t+'%',animation:'none',scale:'1.7'}});s.append(c);AN.no(AN.at(c,0,26),28)});const f=AN.at('.st-body .scene');AN.no([f[0],f[1]+100],58);$1('.flash').style.cssText+=';animation:none;opacity:.28;background:#cfd8ff'")


# ---------- Cracked Shore ----------
EDGE = ['.st-body .scene', '.st-body .meter', '.holdbtn']
@scene('hold-1', 'shore', words=True, clock=True, clip=EDGE)
def _(pg):
    pg.evaluate("AN.frame('.holdbtn',{pad:5});AN.hand('.holdbtn',34,2)")

@scene('hold-2', 'shore', clock=True, clip=['.st-body .meter', '#pay'])
def _(pg):
    pg.evaluate("""$1('.meter i').style.width='58%';const m=$1('.meter').getBoundingClientRect(),y=m.bottom;$1('.st-foot').style.visibility='hidden';
      const box=HX.h('div',{id:'pay',style:{position:'fixed',left:'14px',right:'14px',top:m.top-46+'px',height:'150px'}});document.body.append(box);
      $A('.meter b').forEach((b,k)=>{const p=AN.at(b);AN.num([p[0],p[1]-28],k+1,28);AN.arrow([p[0],y+34],[p[0],y+6]);const t=HX.h('b',{style:{position:'fixed',left:p[0]+'px',top:y+38+'px',translate:'-50% 0',font:'600 26px Oswald',color:'#ffcf5a',textShadow:'0 2px 3px #000,0 0 6px #000',zIndex:99999}},['35%','70%','100%'][k]);document.body.append(t)})""")

@scene('hold-3', 'shore', words=True, clock=True, clip=EDGE)
def _(pg):
    pg.evaluate("$1('.crack').classList.add('on');$1('.meter i').style.width='58%';const b=$1('.holdbtn');b.classList.add('on');b.querySelector('.in').textContent=document.documentElement.lang==='en'?'Let go':'Отпускай'"); pg.wait_for_timeout(400)
    pg.evaluate("AN.frame('.st-body .scene img.c',{c:'red'});AN.arrow(AN.at('.holdbtn',50,0),AN.at('.holdbtn',112,-4));AN.hand('.holdbtn',122,-14)")


# ---------- The Shallows ----------
SAND = "const s=$1('.st-body .scene');$A('.glint').forEach(e=>e.remove());window.lay=(a,x,y)=>{const e=HX.h('button.glint',{style:{left:x+'%',top:y+'%',animation:'none'}},HX.img(a));s.append(e);return e};"
@scene('tide-1', 'shallows', clock=True, clip=BOARD)
def _(pg):
    pg.evaluate(SAND + "const a=lay('t-shell',28,24),b=lay('t-ring',70,18),c=lay('t-bottle',44,52),d=lay('t-crab',76,56);AN.hand(a,4,10);[a,b,c].forEach((e,k)=>AN.ok(AN.at(e,28,-24),28));AN.ring(d,34,{c:'red'});AN.no(AN.at(d,30,-28),32)")

@scene('tide-2', 'shallows', clock=True, clip=BOARD)
def _(pg):
    pg.evaluate(SAND + "$1('.wave').style.height='58%';const a=lay('t-gold',34,16),b=lay('t-boot',68,26),f=AN.at('.st-body .scene');[-110,0,110].forEach(x=>AN.arrow([f[0]+x,f[1]+150],[f[0]+x,f[1]+40],{c:'red',w:6}));AN.ring(a,34);AN.ring(b,34)")


# ---------- Glow Pool ----------
POOL = "HX.S.code=['chest','head','legs','head'];"
@scene('vision-1', 'pool', pre=POOL, clip=BOARD)
def _(pg):
    pg.wait_for_selector('.visdie', timeout=6000); pg.wait_for_timeout(330)
    pg.evaluate("$1('.visdie').style.visibility='visible';AN.ring('.visdie',48);AN.num(AN.at('.visdie',44,-40),1,30)")

@scene('vision-2', 'pool', words=True, pre=POOL, clip=['.st-body .row', '.acts'])
def _(pg):
    pg.wait_for_selector('.acts button', timeout=12000)
    pg.evaluate("$A('.acts button')[1].click();$A('.acts button')[0].click()"); pg.wait_for_timeout(250)
    pg.evaluate("const b=$A('.acts button');AN.hand(b[2],4,8);AN.num(AN.at(b[1],-28,-28),1,24);AN.num(AN.at(b[0],-28,-28),2,24);AN.num(AN.at(b[2],-28,-28),3,24)")


# ---------- The Hanged Lantern, the Lone Rock ----------
@scene('lantern-1', 'lantern', words=True, clip=['.st-body .scene', '.st-foot button'])
def _(pg): pg.evaluate("AN.hand('.st-foot button',30,0)")

@scene('rock-1', 'rock', words=True, clip=['.st-body .scene', '.st-body .note'])
def _(pg): pg.evaluate("AN.frame('.st-body .note',{pad:0})")


# ---------- The Bridge Camp ----------
GUARD = ['.st-body .say', '.acts']
def through(pg):
    """Past the guard: Claim and Next stand where the three zones were."""
    pg.wait_for_function("$A('.acts button').length===2", timeout=6000)

@scene('bridge-1', 'camp', words=True, clip=GUARD)
def _(pg):
    pg.evaluate("const f=$A('.faces6 .die'),b=$A('.acts button');AN.frame(f.slice(0,3),{c:'red'});AN.ring(f[5],20,{c:'green'});AN.arrow(AN.at(f[5],0,20),AN.at(b[2],8,-34),{c:'green',bend:-18});AN.hand(b[2],4,10)")

@scene('bridge-2', 'camp', words=True, pre=rig(0), clip=['.st-body .say', '.st-foot'])
def _(pg):
    pg.evaluate("$A('.acts button')[2].click()"); through(pg); pg.wait_for_timeout(300)
    pg.evaluate("AN.ring('.st-body .row .die',34,{c:'green'});const b=$A('.acts button');AN.num(AN.at(b[0],-56,-22),1,24);AN.num(AN.at(b[1],56,-22),2,24)")

@scene('bridge-3', 'camp', words=True, pre=rig(0, 0), clip=GUARD)
def _(pg):
    for zone in (2, 2):
        pg.evaluate("z=>$A('.acts button')[z].click()", zone); through(pg)
        pg.evaluate("Q.length=0;Q.push(0);$A('.acts button')[1].click()"); pg.wait_for_timeout(700)
    pg.evaluate("const f=$A('.faces6 .die'),b=$A('.acts button');AN.frame(f.slice(9,12),{c:'red'});[f[0],f[1],f[6]].forEach(d=>AN.ring(d,19,{c:'green',w:3}));AN.hand(b[0],4,10)")


# ---------- Beast Bones ----------
FIRE = ['.st-body .say', '.st-body .row.five']
HUNTER = [0, 0, 1, 2, 4, 1, 2, 4]
@scene('poker-1', 'bones', words=True, pre=rig(*HUNTER), clip=FIRE)
def _(pg):
    pg.evaluate("Q.length=0;Q.push(2,1,2,3,4);$1('.st-foot button').click()"); pg.wait_for_timeout(1300)
    pg.evaluate("const d=$A('.row.five .die');d[0].click();d[2].click()"); pg.wait_for_timeout(250)
    pg.evaluate("const d=$A('.row.five .die');AN.ok(AN.at(d[0],16,-24),26);AN.ok(AN.at(d[2],16,-24),26);AN.hand(d[2],4,12);AN.frame('.say .faces6',{pad:3})")

@scene('poker-2', 'bones', words=True, pre=rig(*HUNTER), clip=['.st-body .pot', '.st-body .row.five', '.st-foot button'])
def _(pg):
    pg.evaluate("Q.length=0;Q.push(2,1,2,3,4);$1('.st-foot button').click()"); pg.wait_for_timeout(1300)
    pg.evaluate("const d=$A('.row.five .die');d[0].click();d[2].click()"); pg.wait_for_timeout(250)
    pg.evaluate("const d=$A('.row.five .die');[1,3,4].forEach(k=>AN.arc(d[k],34,200,470));AN.hand('.st-foot button',30,0)")

@scene('poker-3', 'bones', words=True, clip=['#hands'])
def _(pg):
    pg.evaluate("""const en=document.documentElement.lang==='en',N=en?['Pair','Two pairs','Three of a kind','Full house','Four of a kind','Five of a kind']:['Пара','Две пары','Тройка','Фул-хаус','Каре','Пятёрка'];
      const F=[['head',0],['chest',0],['legs',0],['head',1],['chest',1],['legs',1]],H=[[0,0,1,2,4],[0,0,4,4,2],[1,1,1,3,5],[1,1,1,3,3],[5,5,5,5,0],[0,0,0,0,0]];
      const box=HX.h('div',{id:'hands',style:{position:'fixed',left:'10px',right:'10px',top:'150px',zIndex:9999,background:'linear-gradient(#0e0a08c0,#0e0a08c0),url('+HX.A('bg-bones')+') center/cover',padding:'14px 14px 14px 34px',display:'grid',gap:'9px'}},
        H.map((h,k)=>HX.h('div',{style:{display:'flex',alignItems:'center',gap:'5px',justifyContent:'space-between'}},HX.h('b',{style:{font:'500 19px Oswald',color:'#ffe2a0',textShadow:'0 1px 2px #000'}},N[k]),HX.h('div',{style:{display:'flex',gap:'5px'}},h.map(v=>HX.die(F[v][0],!!F[v][1],{cls:'sm'}))))));
      document.body.append(box);const r=box.getBoundingClientRect();AN.arrow([r.left+16,r.top+20],[r.left+16,r.bottom-14],{w:6})""")
    pg.wait_for_timeout(300)


# ---------- The Wreck, the Old Gallery ----------
def try_code(pg, faces, order):
    """Taps every die round to its face, then Check."""
    pg.evaluate("""([want,order])=>{const d=$A('.st-body>.row .die');want.forEach((z,i)=>{for(let k=0;k<5&&d[i].dataset.z!==z;k++)d[i].click()});$1('.st-foot button').click()}""", [faces, order])
    pg.wait_for_timeout(250)
Z3, Z4 = ['head', 'chest', 'legs'], ['head', 'chest', 'legs', 'hand']
LOCK = "HX.S.code=['chest','head','legs','chest'];HX.S.codeKnown=0;"
@scene('lock-1', 'wreck', pre=LOCK, clip=['#faces', '.st-body>.row'])
def _(pg):
    pg.evaluate("""const d=$A('.st-body>.row .die');['head','head','chest'].forEach((z,i)=>{for(let k=0;k<5&&d[i].dataset.z!==z;k++)d[i].click()});
      const p=AN.at(d[1]);const b=HX.h('div',{id:'faces',style:{position:'fixed',left:'60px',right:'60px',top:p[1]-128+'px',height:'66px',display:'flex',justifyContent:'space-around',alignItems:'center'}},['head','chest','legs'].map(z=>HX.die(z,false)));document.body.append(b);$1('.st-body>.say').style.visibility='hidden';
      const f=[...b.children];AN.arrow(AN.at(f[0],30),AN.at(f[1],-30));AN.arrow(AN.at(f[1],30),AN.at(f[2],-30));AN.arrow(AN.at(f[2],0,30),AN.at(f[0],0,30),{bend:26});AN.hand(d[1],4,10)""")

@scene('lock-2', 'wreck', pre=LOCK, clip=['.st-body>.hist', '.st-body>.row'])
def _(pg):
    try_code(pg, ['chest', 'chest', 'head', 'head'], Z3)
    pg.evaluate("$1('.hist').style.scale='1.45';$1('.hist').style.margin='22px 0 26px'"); pg.wait_for_timeout(100)
    pg.evaluate("$A('.hist .die').forEach((d,k)=>AN.num(AN.at(d,0,-34),[1,2,2,3][k],22))")

@scene('lock-3', 'wreck', pre=LOCK, clip=['.st-body>.hist', '.st-body>.row'])
def _(pg):
    try_code(pg, ['chest', 'chest', 'head', 'head'], Z3)
    pg.evaluate("""const d=$A('.st-body>.row .die');['chest','head','legs','chest'].forEach((z,i)=>{for(let k=0;k<5&&d[i].dataset.z!==z;k++)d[i].click()});$1('.hist').style.scale='1.2';$1('.hist').style.margin='14px 0 34px'"""); pg.wait_for_timeout(100)
    pg.evaluate("const a=$A('.hist .die'),b=$A('.st-body>.row .die');AN.arrow(AN.at(a[0],0,20),AN.at(b[0],0,-28),{c:'green'});AN.arrow(AN.at(a[2],-4,20),AN.at(b[1],8,-28));AN.arrow(AN.at(a[1],8,20),AN.at(b[3],-10,-28))")

LOCK2 = "HX.S.code2=['head','legs','hand','legs','chest'];"
@scene('lock2-1', 'gallery', words=True, pre=LOCK2, clip=['.st-body .note', '.st-body>.row'])
def _(pg):
    pg.evaluate("$1('.st-body>.row').style.marginTop='22px';const d=$A('.st-body>.row .die');for(let k=0;k<5&&d[2].dataset.z!=='hand';k++)d[2].click();AN.arrow(AN.at('.st-body .note',0,27),AN.at(d[2],0,-27),{w:6});AN.ring(d[2],0,{c:'green'})")

@scene('lock2-2', 'gallery', pre=LOCK2, clip=['.st-body>.hist', '.st-body>.row'])
def _(pg):
    try_code(pg, ['head', 'chest', 'hand', 'legs', 'head'], Z4)
    pg.evaluate("$1('.hist').style.scale='1.3';$1('.hist').style.margin='16px 0 24px'"); pg.wait_for_timeout(100)
    pg.evaluate("AN.ring($A('.hist .die')[2],28);const a=$A('.hist .die')[1],b=$A('.st-body>.row .die');AN.arrow(AN.at(a,4,20),AN.at(b[4],-14,-26))")


# ---------- the app's own games: put together from their art ----------
# No browser can play these, so they are laid out here from the pictures the app itself draws.
ASSETS = ROOT / 'Hexbound/Hexbound/Resources/Assets.xcassets'
NATIVE_OUT = ROOT / 'Hexbound/Hexbound/Resources/HowTo'
NATIVE = []
ATLAS = dict(arch=(20, 20, 920, 895), cart=(960, 20, 700, 659), wall=(20, 935, 400, 399), keg=(1160, 935, 237, 380), boulder=(1417, 935, 380, 380),
             nugget=(20, 1354, 380, 340), chest=(420, 1354, 340, 319), bat=(780, 1354, 400, 302), bars=(1200, 1354, 400, 297), coin=(1860, 1354, 144, 144))


def native(name, height):
    def wrap(f):
        NATIVE.append(dict(name=name, height=height, do=f)); return f
    return wrap


def art(name):
    """An imageset's sharpest file, as an address."""
    files = sorted((next(ASSETS.rglob(name + '.imageset'))).glob('*.*g'), key=lambda f: f.stat().st_size)
    return 'file://%s' % files[-1]


def sprite(name):
    x, y, w, h = ATLAS[name]
    ride = ASSETS / 'CartRide'
    im = Image.open(ride / 'cart-atlas.dataset/cart-atlas.jpg').convert('RGB'); im.putalpha(Image.open(ride / 'cart-atlas-mask.dataset/cart-atlas-mask.png').convert('L'))
    b = io.BytesIO(); im.crop((x, y, x + w, y + h)).save(b, 'PNG')
    return 'data:image/png;base64,' + base64.b64encode(b.getvalue()).decode()


STAGE = """
window.HX={A:(n)=>'%s/a/'+n+'.webp'};window.ART=%s;
window.put=(n,x,y,w,css)=>{const i=document.createElement('img');i.src=ART[n];i.style.cssText='position:absolute;width:'+w+'px;left:'+x+'px;top:'+y+'px;translate:-50%% -50%%;filter:drop-shadow(0 4px 5px #000a);'+(css||'');document.body.append(i);return i};
window.box=(x,y,w,h,css)=>{const i=document.createElement('div');i.style.cssText='position:absolute;left:'+x+'px;top:'+y+'px;width:'+w+'px;height:'+h+'px;'+css;document.body.append(i);return i};
window.tunnel=()=>{box(0,0,402,520,'background:#0b0708');
  box(-140,150,682,900,'transform:perspective(300px) rotateX(64deg);transform-origin:50%% 0;background:url('+ART.track+') 50%% 0/682px;');
  box(0,0,402,520,'background:radial-gradient(circle at 50%% 32%%,#0b0708 12%%,#0b070800 60%%)');put('arch',201,150,250,'opacity:.75')};
window.cart=(tilt,l,r)=>{const g=box(101,270,200,190,'transform-origin:'+(tilt<0?'25%%':'75%%')+' 96%%;rotate:'+tilt+'deg');const add=(n,x,y,w,a)=>{const i=document.createElement('img');i.src=ART[n];i.style.cssText='position:absolute;width:'+w+'px;left:'+x+'px;top:'+y+'px;translate:-50%% -50%%;rotate:'+a+'deg';g.append(i)};
  l.forEach((n,k)=>add(n,72-(k%%3)*24,12-Math.floor(k/3)*20+(k%%2)*6,n==='coin'?30:n==='nugget'?46:56,k*23%%50-25));r.forEach((n,k)=>add(n,128+(k%%3)*24,12-Math.floor(k/3)*20+(k%%2)*6,n==='coin'?30:n==='nugget'?46:56,k*31%%50-25));
  const c=document.createElement('img');c.src=ART.cart;c.style.cssText='position:absolute;left:0;top:0;width:200px;clip-path:inset(17%% 0 0 0)';const b=c.cloneNode();b.style.clipPath='inset(0 0 60%% 0)';g.prepend(b);g.append(c);return g};
// The choice window's own way to say it: my die on the left, his on the right, one fighter in two halves between them.
window.mat=(h)=>{box(0,0,402,h,'background:linear-gradient(#0a0605b8,#0a0605b8),url('+ART.mat+') center/cover')};
window.die=(x,y,z,guard,mine,w)=>{w=w||66;put(guard?'faceG':'faceA',x,y,w);put((mine?'warrior':'rogue')+z,x,y,w*.66,'filter:none')};
window.body=(x,y,h,me,him)=>{const w=h*56/190;put(me||'me',x-w/2,y,w,'scale:-1 1');put(him||'him',x+w/2,y,w)};
window.zone=(z)=>({head:[0,.232],chest:[.242,.384],legs:[.637,.363]})[z];
window.paint=(x,y,h,z,strike,side,wide)=>{const b=zone(z),H=h*b[1]*.8,W=wide||h*.9,cy=y-h/2+h*(b[0]+b[1]/2);const i=put(strike?'strike':'guard',x+(side||0)*W/4,cy,W,'height:'+H+'px;'+(side>0?'scale:-1 1;':''));if(side)i.style.clipPath='inset(0 50%% 0 0)',i.style.left=x+'px';return i};
window.zy=(y,h,z)=>{const b=zone(z);return y-h/2+h*(b[0]+b[1]/2)};
0
"""


def lit_veins(power, colour):
    """A rune's veins in its light, as the game lays them over a face (`DiceRunePower.swift`)."""
    side = 256
    mask = Image.open(ASSETS / f'RuneVeins/rune-veins-{power}.imageset/rune-veins-{power}.png').getchannel('A').resize((side, side))
    out = Image.new('RGBA', (side, side))
    layers = [((20, 6, 6), mask.point(lambda v: v * .75)), (colour, mask.filter(ImageFilter.GaussianBlur(9)).point(lambda v: min(255, v * 1.3)))]
    for ink, alpha in layers + [(tuple(int(c + (255 - c) * .3) for c in colour), mask)]:
        out.alpha_composite(Image.merge('RGBA', [Image.new('L', (side, side), c) for c in ink] + [alpha.convert('L')]))
    # Only on the metal: the tile's corners are round and it does not fill its square.
    tile = Image.open(art('dice-face-attack')[7:]).convert('RGBA').getchannel('A').resize((side, side))
    out.putalpha(ImageChops.multiply(out.getchannel('A'), tile))
    b = io.BytesIO(); out.save(b, 'PNG')
    return 'data:image/png;base64,' + base64.b64encode(b.getvalue()).decode()


def native_art():
    d = {k: sprite(k) for k in ATLAS}
    d['track'] = 'file://%s' % (ASSETS / 'CartRide/cart-track.dataset/cart-track.jpg')
    d.update(cartFull=art('reward-art-cart-full'), cartTip=art('reward-art-cart-tip'), mat=art('dice-mat-arena'), faceA=art('dice-face-attack'), faceG=art('dice-face-guard'),
             me=art('round-fighter-human-warrior'), him=art('round-fighter-orc-rogue'), swords=art('round-swords'), shield=art('round-shield'), broken=art('round-shield-broken'),
             strike=art('round-stroke-strike'), guard=art('round-stroke-guard'), chalk=art('round-chalk'), goblin=art('round-goblin'), gold=art('icon-gold'))
    d.update(rune=art('rune-warrior-blade'), rune2=art('rune-warrior-wrath'), rune3=art('rune-warrior-frenzy'), socket=art('rune-socket-empty'), node=art('talent-frame-talent'), veins=lit_veins('blood', (255, 26, 33)))
    d['great'] = art('rune-warrior-beast')
    # One stone for each power (`DiceRunePower.swift`).
    for power, stone in dict(ember='warrior-wrath', blood='warrior-blade', venom='rogue-venom', shadow='rogue-smoke', arcane='mage-mana',
                             frost='mage-frost', stone='tank-stone', life='warrior-endurance', storm='mage-spark').items():
        d['gem-' + power] = art('rune-' + stone)
    for c in ('warrior', 'rogue'):
        for z in ('head', 'chest', 'legs'): d[c + z] = art('dice-emblem-%s-%s' % (c, z))
    return d


@native('cart-1', 440)
def _(pg): pg.evaluate("tunnel();cart(0,['coin'],['coin']);put('nugget',66,150,74);put('coin',338,206,46);put('coin',300,140,30);AN.arrow([74,196],[150,262],{bend:-16});AN.arrow([330,232],[256,266],{bend:16});AN.hand([66,156],6,4)")

@native('cart-2', 440)
def _(pg): pg.evaluate("tunnel();cart(-15,['bars','nugget','nugget','coin'],['coin']);put('nugget',336,156,74);AN.arrow([326,200],[250,262],{bend:20});AN.ring([336,156],46,{c:'green'});AN.arc([196,340],138,200,168,{c:'red',w:6});AN.no([70,216],40)")

@native('cart-3', 200)
def _(pg): pg.evaluate("box(0,0,402,200,'background:#15100d');[['coin',70,58,1],['nugget',201,86,3],['bars',330,104,6]].forEach(([n,x,w,k])=>{put(n,x,84,w);AN.num([x,158],k,40)})")

@native('cart-4', 440)
def _(pg): pg.evaluate("tunnel();cart(-13,['nugget','bars','nugget'],['coin','coin']);const g=put('nugget',44,250,62,'rotate:-24deg');AN.arrow([118,262],[70,236],{bend:-24,c:'red'});AN.hand([140,352],0,0)")

@native('cart-5', 300)
def _(pg): pg.evaluate("box(0,0,402,300,'background:#15100d');put('keg',62,86,74);put('boulder',201,86,112);put('bat',338,80,116);put('wall',201,220,118);AN.no([62,92],56);AN.num([252,42],3,30);AN.hand([210,92],0,0);AN.num([382,42],1,30);AN.hand([344,84],0,0);AN.num([252,190],6,30);AN.hand([208,226],0,0);AN.pic('mine-chest-closed',[330,232],80);AN.arrow([262,232],[288,232])")

@native('cart-6', 230)
def _(pg): pg.evaluate("box(0,0,402,230,'background:#15100d');put('cartFull',108,104,176);put('cartTip',300,110,176);AN.ok([176,36],44);AN.no([366,36],44);const t=(x,s,c)=>{const b=box(x,186,120,30,'translate:-50% 0;text-align:center;font:600 26px Oswald;color:'+c+';text-shadow:0 2px 3px #000');b.textContent=s};t(108,'100%','#ffcf5a');t(300,'50%','#ff7a66')")

@native('duel-1', 440)
def _(pg): pg.evaluate("""mat(440);const h=176;put('swords',70,116,104);put('shield',332,116,100);body(201,116,h);die(70,116,'head',0,1);die(332,116,'chest',1,0);AN.arrow([116,116],[282,116]);
  put('shield',70,326,100);put('swords',332,326,104);body(201,326,h);die(70,326,'legs',1,1);die(332,326,'chest',0,0);AN.arrow([286,326],[120,326],{c:'red'});AN.num([22,50],1,30);AN.num([22,260],2,30);box(20,220,362,2,'background:#ffcf5a55')""")

@native('duel-2', 330)
def _(pg): pg.evaluate("""mat(330);const h=190,y=150;
  paint(104,y,h,'chest',1,-1,150);paint(104,y,h,'chest',0,1,150);body(104,y,h);die(30,zy(y,h,'chest'),'chest',0,1,52);die(178,zy(y,h,'chest'),'chest',1,0,52);put('shield',104,284,62);
  paint(300,y,h,'head',1,0,150);paint(300,y,h,'legs',0,0,150);body(300,y,h);die(226,zy(y,h,'head')+8,'head',0,1,52);die(374,zy(y,h,'legs'),'legs',1,0,52);AN.pic('fx-blood-burst',[300,zy(y,h,'head')],70);AN.pic('fx-blood-burst',[300,286],76);box(201,24,2,280,'background:#ffcf5a55')""")

@native('duel-3', 360)
def _(pg): pg.evaluate("""mat(360);const h=300,y=182,x=122;['head','chest','legs'].forEach((z)=>paint(x,y,h,z,1,0,200));body(x,y,h);
  const Y=['head','chest','legs'].map(z=>zy(y,h,z));AN.arrow([222,Y[0]],[276,Y[0]]);AN.arrow([222,Y[1]],[276,Y[1]]);AN.arrow([222,Y[2]],[276,Y[2]]);AN.pic('fx-blood-burst',[330,Y[0]+4],104);AN.pic('fx-blood-burst',[330,Y[1]],62);put('broken',330,Y[2],84);put('goblin',330,Y[2]-16,60)""")

@native('duel-4', 330)
def _(pg): pg.evaluate("""mat(330);const c=(n,x,y)=>{for(let k=0;k<n;k++)AN.pic('focus-crystal',[x+k*24,y],24)};
  c(2,42,92);AN.arrow([92,92],[134,92]);die(196,92,'legs',0,1,72);AN.arc([196,92],56,-150,130);AN.arrow([264,92],[304,92]);die(350,92,'head',0,1,64);AN.num([366-352+8,50],1,28);
  box(20,164,362,2,'background:#ffcf5a55');c(4,34,246);AN.arrow([134,246],[176,246]);const h=140,y=246;body(236,y,h);const z=zone('head');put('chalk',236,zy(y,h,'head'),86,'height:44px');AN.hand([240,zy(y,h,'head')],6,2);AN.arrow([284,246],[312,246]);die(350,246,'head',0,1,64);AN.num([22,200],2,28)""")

# A face with its rune in the corner, lit like the one on the hero's Dice tab.
RUNED = "const lit=(x,y,z,w,r,g)=>{const f=put('faceA',x,y,w,g?'filter:drop-shadow(0 0 9px #ff2a30) drop-shadow(0 0 4px #ff2a30)':'');if(g)put('veins',x,y,w,'filter:none');put('warrior'+z,x,y,w*.66,g?'filter:drop-shadow(0 0 4px #ff2a30)':'filter:none');if(r)put(r,x+w*.27,y+w*.24,w*.44)};"

@native('duel-5', 300)
def _(pg): pg.evaluate(RUNED + """mat(300);
  lit(74,96,'head',92);put('socket',104,124,30);AN.hand([78,100],0,0);AN.num([28,46],1,30);
  put('rune',201,96,60);put('rune2',282,96,46,'opacity:.55');put('rune3',346,96,46,'opacity:.55');AN.ring([201,96],42);AN.arrow([128,96],[154,96]);AN.num([172,46],2,30);
  AN.arrow([201,144],[201,170]);lit(201,232,'head',104,'rune',1);AN.num([132,192],3,30);AN.ok([286,232],44)""")

@native('duel-6', 300)
def _(pg): pg.evaluate(RUNED + """mat(300);
  put('node',86,82,112);put('rune',86,82,46);AN.arrow([152,82],[222,82]);lit(286,82,'head',92,'rune',1);AN.num([24,36],1,30);
  box(20,150,362,2,'background:#ffcf5a55');lit(106,226,'head',92);put('socket',136,254,30);AN.arrow([166,226],[232,226]);lit(296,226,'legs',92,'rune',1);AN.num([24,180],2,30)""")


@native('duel-7', 300)
def _(pg): pg.evaluate("""mat(300);
  ['ember','blood','venom','shadow','arcane','frost','stone','life','storm'].forEach((k,i)=>put('gem-'+k,82+i%3*119,54+(i/3|0)*96,{blood:56,arcane:62,life:66,storm:62}[k]||76))""")

@native('duel-8', 300)
def _(pg): pg.evaluate("""mat(300);
  put('gem-blood',78,150,78);put('rune3',201,150,104);put('great',326,150,108);
  AN.num([78,60],1,30);AN.num([201,60],2,30);AN.num([326,60],3,30)""")


def take_native(browser, s, pictures):
    pg = browser.new_page(viewport={'width': 402, 'height': s['height']}, device_scale_factor=2)
    page = ROOT / 'scripts/howto/stage.html'; pg.goto('file://%s' % page)
    pg.evaluate(MARKS); pg.evaluate(STAGE % ('file://%s' % DEEDS, json.dumps(pictures)))
    s['do'](pg); pg.evaluate("document.fonts.load('600 20px Oswald')")
    pg.evaluate("Promise.all([...document.images].map(i=>i.complete||new Promise(r=>{i.onload=r;i.onerror=()=>{throw new Error(i.src)}})))")
    pg.wait_for_timeout(300)
    torn(pg.screenshot(), sum(map(ord, s['name']))).save(NATIVE_OUT / (s['name'] + '.webp'), quality=80, method=6); pg.close()
    return s['name']


# ---------- the picture as it lies in the Book ----------
def torn(png, seed):
    """Edges like a sheet torn out by hand and a little burnt."""
    im = np.asarray(Image.open(io.BytesIO(png)).convert('RGB')).astype(np.float32)
    h, w = im.shape[:2]; rng = np.random.default_rng(seed)
    noise = lambda s: zoom(rng.standard_normal((h // s + 3, w // s + 3)).astype(np.float32), s, order=1)[:h, :w]
    n = gaussian_filter(noise(26), 6) * 9 + noise(7) * 1.6
    y, x = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)) + n - 9
    burn = np.clip(edge / 13, 0, 1)[..., None]
    out = im * (0.18 + 0.82 * burn) + np.array([34, 17, 6], np.float32) * (1 - burn) * 0.8
    a = np.clip(edge * 0.8, 0, 1) * 255
    return Image.fromarray(np.dstack([np.clip(out, 0, 255), a]).astype(np.uint8), 'RGBA')


def take(browser, s, lang):
    pg = browser.new_page(viewport={'width': 402, 'height': 778}, device_scale_factor=2)
    errors = []; pg.on('pageerror', lambda e: errors.append(str(e)))
    if s['clock']: pg.clock.install()
    pg.add_init_script("window.HX_EMBED={spot:'%s',lang:'%s',server:{pays:true,cost:5,gold:80,xp:30}}" % (s['spot'], lang))
    # A hero who has seen every shown round and every rules sheet: the game opens at once.
    pg.add_init_script("try{localStorage.setItem('hx-wall-1',JSON.stringify({code:['head','chest','legs','head'],done:{},first:{},tries:{},omen:[],"
                       "rs:Object.fromEntries('queens zip arrows blocks merge mines dig sort rivets rings liar faces sword watch hold tide vision lantern rock bridge poker lock lock2 duel fight'.split(' ').map(k=>[k,1])),"
                       "dm:Object.fromEntries('queens zip arrows blocks merge mines dig sort rivets rings liar faces sword watch hold tide vision lantern rock bridge poker lock lock2 duel fight'.split(' ').map(k=>[k,1]))}))}catch(e){}")
    pg.goto('file://%s/index.html' % DEEDS)
    pg.wait_for_function("window.HX&&HX.play&&document.querySelector('.st-body')")
    pg.evaluate("document.fonts.ready"); pg.evaluate(MARKS); pg.evaluate(JS)
    if s['clock']: pg.clock.pause_at(pg.evaluate('Date.now()') + 100)
    # Classic script, so that what `pre` declares can be read by the scene. Silent: a sound picked at random would use up the
    # rigged throws. The game opens in the same breath: the sparks of the one behind it draw on chance too.
    pg.add_script_tag(content="HX.S.sound=false;%s;HX.play(HX.spot('%s'),'g');" % (s['pre'], s['spot']))
    pg.add_style_tag(content='#modal,#toast{display:none!important}#stage .fxl{opacity:.35}')
    pg.wait_for_timeout(450)
    s['do'](pg); pg.wait_for_timeout(120)
    pg.evaluate("Promise.all([...document.images].map(i=>i.complete||new Promise(r=>{i.onload=i.onerror=r})).concat([...document.images].map(i=>i.decode().catch(()=>0))))")
    pg.wait_for_load_state('networkidle'); pg.wait_for_timeout(250)
    boxes = pg.evaluate("c=>c.map(s=>document.querySelector(s).getBoundingClientRect()).map(r=>[r.left,r.top,r.right,r.bottom])", s['clip'])
    x0, y0, x1, y1 = min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes)
    pad = 14; x0, y0, x1, y1 = max(0, x0 - pad), max(0, y0 - pad - 6), min(402, x1 + pad), min(778, y1 + pad)
    png = pg.screenshot(clip=dict(x=x0, y=y0, width=x1 - x0, height=y1 - y0)); pg.close()
    assert not errors, (s['name'], errors)
    name = s['name'] + ('-' + lang if s['words'] else '')
    torn(png, sum(map(ord, s['name']))).save(OUT / (name + '.webp'), quality=80, method=6)
    return name


if __name__ == '__main__':
    OUT.mkdir(exist_ok=True)
    want = sys.argv[1:]
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--allow-file-access-from-files'])
        for s in SCENES:
            if want and not any(s['name'].startswith(w) for w in want): continue
            for lang in (['en', 'ru'] if s['words'] else ['en']):
                try: print(take(b, s, lang), flush=True)
                except Exception as e: print('FAILED', s['name'], lang, str(e)[:400], flush=True)
        pictures = native_art(); NATIVE_OUT.mkdir(exist_ok=True)
        for s in NATIVE:
            if want and not any(s['name'].startswith(w) for w in want): continue
            print(take_native(b, s, pictures), flush=True)
        b.close()
