// Skargath's lair: the grate and its lock, the table of four, the spoils, the
// burning hand. Drawn at 402 x 874 and scaled to the screen (index.html).
// Moved from the canvas "Hexbound: рейд на Скаргата" on 2026-12-27.
const A = {"party": "a/shades.webp", "dragonAsleep": "a/dragon-asleep.jpg", "dragonAwake": "a/dragon-awake.jpg", "figs": "a/heroes.webp", "dice": "a/dice.jpg", "fx": "a/effects.webp", "hand": "a/hand.webp", "claw": "a/dragon-claw.webp", "head": "a/dragon-head.webp", "tail": "a/dragon-tail.webp"};
const K = {"pl_gold_240x56": [0.0, 590.0, 240.0, 56.0], "pl_gold_186x56": [726.0, 590.0, 186.0, 56.0], "pl_cobalt_186x56": [0.0, 648.0, 186.0, 56.0], "pl_gold_186x44": [522.0, 648.0, 186.0, 44.0], "pl_smoke_186x44": [710.0, 648.0, 186.0, 44.0], "pl_disabled_186x44": [0.0, 706.0, 186.0, 44.0], "pl_disabled_240x56": [242.0, 590.0, 240.0, 56.0], "pl_disabled_186x56": [188.0, 648.0, 186.0, 56.0], "pl_smoke_116x44": [188.0, 706.0, 116.0, 44.0], "pl_crimson_240x56": [484.0, 590.0, 240.0, 56.0], "pl_smoke_150x30": [750.0, 752.0, 150.0, 30.0], "pl_smoke_216x30": [532.0, 752.0, 216.0, 30.0], "pl_smoke_362x30": [168.0, 752.0, 362.0, 30.0], "div300": [0.0, 820.0, 300.0, 12.0], "chain": [0.0, 0.0, 34.0, 400.0], "plate": [266.0, 0.0, 240.0, 265.0], "iconRound": [424.0, 648.0, 48.0, 48.0], "link40": [976.0, 706.0, 40.0, 40.0], "sealFrame": [154.0, 500.0, 64.0, 64.0], "hpBoss": [284.0, 500.0, 272.0, 60.0], "hpBossRage": [558.0, 500.0, 272.0, 60.0], "hpCompact": [644.0, 794.0, 86.0, 18.0], "hpBlood": [62.0, 794.0, 192.0, 20.0], "hpLow": [256.0, 794.0, 192.0, 20.0], "hpEmpty": [450.0, 794.0, 192.0, 20.0], "hpSmall": [302.0, 820.0, 72.0, 11.0], "hpSmallEmpty": [376.0, 820.0, 72.0, 11.0], "hpNotch": [902.0, 752.0, 10.0, 30.0], "focus": [732.0, 794.0, 8.0, 18.0], "focusEmpty": [742.0, 794.0, 8.0, 18.0], "focusBig": [50.0, 794.0, 10.0, 22.0], "stNext": [942.0, 752.0, 24.0, 24.0], "stGuard": [968.0, 752.0, 24.0, 24.0], "stTaunt": [994.0, 752.0, 24.0, 24.0], "stRage": [0.0, 794.0, 24.0, 24.0], "ribbon": [674.0, 706.0, 300.0, 40.0], "chainLink": [752.0, 794.0, 21.0, 14.0], "cross": [26.0, 794.0, 22.0, 22.0], "locked": [914.0, 752.0, 26.0, 26.0], "slotLegend": [90.0, 500.0, 62.0, 66.0], "slotEmpty": [220.0, 500.0, 62.0, 62.0], "slotBig": [810.0, 0.0, 112.0, 119.0], "slotSm": [376.0, 648.0, 46.0, 49.0], "slotSmEmpty": [474.0, 648.0, 46.0, 46.0], "doorL": [36.0, 0.0, 113.0, 296.0], "doorR": [151.0, 0.0, 113.0, 296.0], "sealLocked": [882.0, 402.0, 88.0, 88.0], "sealBroken": [0.0, 500.0, 88.0, 88.0], "victory": [508.0, 0.0, 300.0, 135.0], "medallion": [924.0, 0.0, 96.0, 96.0], "zone0": [306.0, 706.0, 44.0, 44.0], "zone1": [352.0, 706.0, 44.0, 44.0], "zone2": [398.0, 706.0, 44.0, 44.0], "zone3": [444.0, 706.0, 44.0, 44.0], "zone4": [490.0, 706.0, 44.0, 44.0], "zone5": [536.0, 706.0, 44.0, 44.0], "zone6": [582.0, 706.0, 44.0, 44.0], "zone7": [628.0, 706.0, 44.0, 44.0], "class0": [0.0, 752.0, 40.0, 40.0], "class1": [42.0, 752.0, 40.0, 40.0], "class2": [84.0, 752.0, 40.0, 40.0], "class3": [126.0, 752.0, 40.0, 40.0], "hide0": [0.0, 402.0, 96.0, 96.0], "hide1": [98.0, 402.0, 96.0, 96.0], "hide2": [196.0, 402.0, 96.0, 96.0], "hide3": [294.0, 402.0, 96.0, 96.0], "hide4": [392.0, 402.0, 96.0, 96.0], "hide5": [490.0, 402.0, 96.0, 96.0], "hide6": [588.0, 402.0, 96.0, 96.0], "hide7": [686.0, 402.0, 96.0, 96.0], "hide8": [784.0, 402.0, 96.0, 96.0], "_size": [1024.0, 832.0]};
const BOARD = 'a/board.webp';
// The Circle of Four: rules of the Skargath fight (prototype). Pure: no DOM.
const P0 = { x: -19, y: -28, w: 440, h: 782 }, P1 = { x: -34, y: -195, w: 470, h: 835 };   // the door, and his table
const TB = { cx: 201, cy: 470, w: 344, h: 300, th: 16 * Math.PI / 180, d: 900 };
const proj = (mx, my) => { const x = mx - TB.w / 2, y = my - TB.h / 2, k = TB.d / (TB.d - y * Math.sin(TB.th)); return [TB.cx + x * k, TB.cy + y * Math.cos(TB.th) * k, k]; };
const at = (mx, my, size) => { const p = proj(mx, my); return [p[0], p[1], size * p[2]]; };
const COL = [46.6, 130.3, 214.2, 297.8], SY = 203.5, GY = 261.5;
const SLOT = { cover: at(72, 45, 43), s0: at(250.5, 45, 41), s1: at(307, 45, 40), bone: at(172, 122, 27) };
const HIS = { cover: '110,140,255', breath: '190,120,255', bite: '255,170,120' };
const FNAME = { breath: 'Breath', runes: 'Runes', tail: 'Tail', bite: 'Bite', claws: 'Claws', bile: 'Bile' };
const ZONE_OF = { breath: ['head', 0], runes: ['chest', 0], tail: ['legs', 0], bite: ['head', 1], claws: ['chest', 1], bile: ['legs', 1] };   // the face, and which of his two dice
const ATK = { breath: [.55, 1.3], runes: [.8, 1.4], tail: [.5, 1.2], bite: [.46, 1.08], claws: [.4, 1], bile: [.58, 1.2] };   // when it lands, how long it plays
const FXC = 8, TAILPIV = [436, 556], TAIL0 = 98, TAIL1 = 192;   // fx cells in a row; his tail swings round a point behind the table's right edge, degrees
const strikeSlot = (i) => at(COL[i], SY, 43), guardSlot = (i) => at(COL[i], GY, 34);
const HXF = COL.map((c) => proj(c, 300)[0]), FEET = 704;
const MOUTH = [202, 274], ZS = { head: [201, 232], chest: [304, 214], legs: [98, 296] }, ZS2 = [318, 292];
const ROW = { mage: 0, tank: 2, warrior: 4, rogue: 6 }, R_BREATH = 8, R_COVER = 9, R_MAW = 10, R_BONE = 11, R_BITE = 12;
// the grate and the stone lock: how the view goes up to it, and where a bone of the hand lies on the screen then
const LOCK = { x: 201, y: 747, near: 322, k: 2.55 }, lockAt = (bx, by) => [201 + (144.75 + bx * .375 - 201) * LOCK.k, LOCK.near + (672 + by * .375 - LOCK.y) * LOCK.k];
// the ones who went in before you: a round of ten seconds, as in the lair of the game
const PARTY = { warrior: { c: 2, x: 84, y: 610, hx: 96, hy: 498, l: 0 }, tank: { c: 1, x: 178, y: 596, hx: 178, hy: 484, l: 0 }, mage: { c: 0, x: 268, y: 614, hx: 262, hy: 502, l: 1 }, rogue: { c: 3, x: 336, y: 604, hx: 326, hy: 504, l: 1 } };
const VOLLEY = [['warrior', .3, 1.2, 1.55, 202, 372], ['mage', 1.5, 2.4, 2.8, 290, 300], ['rogue', 2.7, 3.6, 3.95, 104, 420], ['tank', 7, 7.9, 8.3, 202, 392], ['warrior', 7.1, 8, 8.35, 150, 350], ['rogue', 7.2, 8.1, 8.45, 262, 350], ['mage', 7.3, 8.2, 8.6, 300, 290]];
const ORI = [[0, 0], [0, Math.PI], [0, -Math.PI / 2], [0, Math.PI / 2], [Math.PI / 2, 0], [-Math.PI / 2, 0]];
const CUBE = [[[0, 0, 1], [1, 0, 0], [0, 1, 0]], [[0, 0, -1], [-1, 0, 0], [0, 1, 0]], [[1, 0, 0], [0, 0, -1], [0, 1, 0]], [[-1, 0, 0], [0, 0, 1], [0, 1, 0]], [[0, 1, 0], [1, 0, 0], [0, 0, -1]], [[0, -1, 0], [1, 0, 0], [0, 0, 1]]];
const DN = { head: 'Skull', chest: 'Hide', legs: 'Claws', maw: 'Maw' };
const NAME = { mage: 'Warlock', tank: 'Guardian', warrior: 'Warrior', rogue: 'Assassin' };
const SHADE = { mage: 'Ilse', tank: 'Varga', warrior: 'Grakk', rogue: 'Fenrik' };
const GLOW = { mage: '190,110,255', tank: '120,190,255', warrior: '255,120,70', rogue: '130,240,110' };
const ROMAN = ['', 'I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII', 'XIII', 'XIV', 'XV'];
const OSW = 'OswaldG, sans-serif';
const CRAFT = {
  mage: 'Reads his scales. Where your strike lands, the rune burns until the circle ends: every strike there is half again as hard.',
  tank: 'Catches. When your guard die shows the place his Wrath falls on, you catch it for all four, as the Hand once caught.',
  warrior: 'Burns it in the strike. Into his cover you still land, at half force, and the cover is gone for the rest of the circle.',
  rogue: 'Does not smell. He never catches your strike. Into his cover it lands as a crit.'
};
const HX = window.HX_RAID || { seat: 'warrior', server: null };
const BONES = [
  { k: 'pinky', name: 'Little finger', bb: [24, 69, 74, 162], said: 'One. The chain takes the weight.', where: 'Little finger. One of Edric\'s crew walked out of the sea with it. He stands in the Drowned Yard, looking for a name.' },
  { k: 'ring', name: 'Ring finger', bb: [73, 44, 122, 136], said: 'Two. Behind the grate something turns its head.', where: 'Ring finger. The night shift sent it up with the quota. Magroth has it, in the Scorched Mines.' },
  { k: 'middle', name: 'Middle finger', bb: [114, 24, 173, 124], said: 'Three. He smells whose hand this is.', where: 'Middle finger. The last man to rent it from Rix went into the Fungal Grotto. Mycora kept them both.' },
  { k: 'index', name: 'Forefinger', bb: [166, 44, 233, 133], said: 'Four. The runes on his hide remember.', where: 'Forefinger. The Rime Scavenger at the Beast Bones swallowed it. Cut it out.' },
  { k: 'thumb', name: 'Thumb', bb: [224, 116, 284, 233], said: 'The hand is whole. So is the bone inside it.', where: HX.server && HX.server.throne ? 'Thumb. Malachar holds his goblet with it, on the Infernal Throne.' : 'Thumb. Malachar paid the dark with it. Nyxul has it, at the bottom of the Shadow Realm.' }
];
const HINT0 = 'Five bones of a hand too big for a mortal. Carry each to its place in the stone.';
// Skargath's Hide, as the catalog has it (backend: brood-sets.ts): five for everybody, then a weapon a class.
const GEAR = [
  { id: 'helmet', name: "Skargath's Skull", line: 'It is still hungry. Keep your hair short.' },
  { id: 'chest', name: "Skargath's Hide", line: 'Cut from him while he slept. He noticed.' },
  { id: 'gloves', name: "Skargath's Grip", line: 'They do not let go of what is theirs.' },
  { id: 'belt', name: "Skargath's Bite", line: 'One fang holds it shut. The others miss it.' },
  { id: 'boots', name: "Skargath's Tread", line: 'The city knows this step. Doors close.' },
  { id: 'weapon_warrior', name: 'The Fang', line: 'Whole. One tooth. He had more.' },
  { id: 'weapon_tank', name: 'Fist of Hunger', line: 'The claw never opened again.' },
  { id: 'weapon_mage', name: 'The Blue Flame', line: 'Cut from a horn. It remembers the oath by heart.' },
  { id: 'weapon_rogue', name: 'The Claws', line: 'A pair. The left one is the polite one.' }];
const gearOf = (catalogId) => GEAR.findIndex((g) => 'brood_skargaths_hide_' + g.id === catalogId);
// What the app says of this hero (SkargathRaidView.swift). With no server the page plays by itself, for nothing.
const native = (m) => { const h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.raid; return h ? h.postMessage(m) : Promise.resolve(null); };
const WINS = 6, COUNT = ['No', 'One', 'Two', 'Three', 'Four', 'Five', 'Six'];
const ASH = ['The little finger went first. It always does.', 'The ring finger. There was no ring. Everybody looked.', 'The middle finger. It burned pointing up.', 'The forefinger. It was pointing at you.', 'The thumb. A hand without one cannot hold, only cover.', 'The palm went last. Blue ash to the wrist.'];
const WEAPON = { warrior: 5, tank: 6, mage: 7, rogue: 8 };
const STAGE = ['', 'He smells you', 'The second eyes', 'The Maw'];
const ss = (a, b, x) => { x = Math.min(1, Math.max(0, (x - a) / (b - a))); return x * x * (3 - 2 * x); };
const spr = (name, size) => { const r = K[name], f = size ? size / r[2] : 1; return { bs: (K._size[0] * f) + 'px ' + (K._size[1] * f) + 'px', bp: (-r[0] * f) + 'px ' + (-r[1] * f) + 'px' }; };
const kp = (name) => (-K[name][0]) + 'px ' + (-K[name][1]) + 'px';
const dtp = (row, col) => (col * 20) + '% ' + (row * 100 / 12) + '%';
const snap = (s) => ({ circle: s.circle, phase: s.phase, chain: s.chain, read: s.read, bone: s.bone, ready: boneReady(s), d: { ...s.d, omen: s.d.omen.map((o) => ({ ...o })) }, heroes: Object.fromEntries(ORDER.map((k) => [k, { ...s.heroes[k], roll: null }])) });

const VS = 'attribute vec2 p;varying vec2 v;void main(){v=vec2(p.x*.5+.5,.5-p.y*.5);gl_Position=vec4(p,0.,1.);}';
const FS = `
precision highp float;
varying vec2 v; uniform sampler2D S,A; uniform float t,eyes,eyes2,front,jaw,lum,flash,roar,hit,dead,spell; uniform vec2 ptr; uniform vec4 cam,pose,limb;
float blob(vec2 u,vec2 c,vec2 r){vec2 d=(u-c)/r;return exp(-dot(d,d)*1.6);}
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float a=.5,s=0.;for(int i=0;i<4;i++){s+=a*n(p);p=p*2.03+7.1;a*=.5;}return s;}
float cage(vec2 u,float x,float w,float y){return smoothstep(w,w*.35,abs(u.x-x))*smoothstep(y,y-.03,u.y);}
// a rigid middle and a soft rim: what is inside turns whole, the rim gives
float part(vec2 u,vec2 c,vec2 r,float k){return 1.-smoothstep(k,1.,length((u-c)/r));}
vec2 turn(vec2 u,vec2 p,float a){vec2 d=(u-p)*vec2(1.,1.78);float c=cos(a),s=sin(a);return p+vec2(c*d.x+s*d.y,c*d.y-s*d.x)/vec2(1.,1.78);}
void main(){
  vec2 px=vec2(v.x*402.,v.y*874.);
  vec2 u=(px-cam.xy)/cam.zw;
  float live=1.-dead;
  float b=sin(t*1.25)*live, hb=sin(t*1.25-.8)*live;
  float B=blob(u,vec2(.56,.38),vec2(.34,.22)), H=blob(u,vec2(.5,.49),vec2(.26,.17)), J=blob(u,vec2(.495,.6),vec2(.12,.06));
  float WL=blob(u,vec2(.08,.3),vec2(.2,.2)), WR=blob(u,vec2(.95,.28),vec2(.2,.2));
  vec2 o=vec2(0.);
  o+=(u-vec2(.56,.46))*vec2(.022,.03)*b*B;
  o+=(u-vec2(.5,.47))*H*(roar*.08+.008*hb);
  o+=H*vec2(ptr.x*.014,ptr.y*.008+.0045*hb+roar*.006-dead*.02);
  // pose: where the head hangs, its turn, how near it comes. limb: wings, jaw, his two paws
  float HW=part(u,vec2(.5,.47),vec2(.42,.29),.42), NW=part(u,vec2(.54,.3),vec2(.24,.2),.2)*(1.-HW);
  vec2 hq=turn(u-pose.xy,vec2(.52,.36),pose.z); hq=vec2(.52,.4)+(hq-vec2(.52,.4))/(1.+pose.w);
  o+=(u-hq)*HW+pose.xy*NW*.55;
  float low=smoothstep(.553,.6,hq.y)*smoothstep(.17,.09,abs(hq.x-.495))*smoothstep(.71,.655,hq.y);
  o.y+=limb.y*low;
  float wl=part(u,vec2(.06,.27),vec2(.24,.25),.35), wr=part(u,vec2(.95,.27),vec2(.2,.25),.35);
  o+=(u-turn(u,vec2(.27,.34),-limb.x))*wl+(u-turn(u,vec2(.74,.32),limb.x))*wr;
  o.y-=limb.z*part(u,vec2(.27,.6),vec2(.17,.12),.3)*(1.-HW)+limb.w*part(u,vec2(.75,.55),vec2(.2,.14),.3)*(1.-HW);
  o.y+=J*(roar*.01+.003*hb); o+=H*hit*vec2(.006*sin(t*60.),-.016);
  o.y-=(WL+WR)*(.007*b+roar*.016-dead*.02); o.x+=(WR-WL)*(.006*b+roar*.012);
  o.x+=cage(u,.306,.075,.33)*u.y*.026*sin(t*.9);
  o.x+=cage(u,.763,.05,.31)*u.y*.018*sin(t*.8+2.);
  o.x+=ptr.x*(.016*smoothstep(.62,1.,u.y)-.01*smoothstep(.45,.1,u.y)*(1.-B));
  vec2 q=clamp(u-o,.001,.999);
  vec3 s=texture2D(S,q).rgb,a=texture2D(A,q).rgb,d=a-s;
  vec2 e1=vec2(.437,.4695),e2=vec2(.557,.4695),e3=vec2(.443,.4355),e4=vec2(.551,.4355),m=vec2(.502,.562);
  float asp=1.78;
  float ds=length((q-vec2(.5,.471))*vec2(1.,asp));
  float E=smoothstep(1.,.5,length((q-e1)/vec2(.052,.02)))+smoothstep(1.,.5,length((q-e2)/vec2(.052,.02)));
  E=min(E,1.); float E2=min(1.,smoothstep(1.,.5,length((q-e3)/vec2(.034,.014)))+smoothstep(1.,.5,length((q-e4)/vec2(.034,.014))));
  float M=smoothstep(1.,.72,length((q-vec2(.495,.585))/vec2(.15,.075)));
  float run=smoothstep(front,front-.16,ds);
  float k=mix(run,jaw,smoothstep(.55,.62,q.y));
  k=mix(k,jaw,M); k=mix(k,eyes,E); k=mix(k,eyes2,E2);
  vec3 c=mix(s,a,k);
  float vi=max(0.,min(d.r,d.b)-d.g*.7);
  float wave=pow(.5+.5*sin(ds*13.-t*2.3),3.);
  c*=lum*(1.+flash*vec3(1.5,1.6,2.1)*(.35+smoothstep(.7,.05,u.y)));
  float gate=max(run*step(q.y,.62),max(max(E*eyes,E2*eyes2),M*jaw));
  c+=vi*k*gate*vec3(.75,.32,1.)*(wave*.9+roar*.55+spell*2.6);
  c+=a*k*max(max(E*eyes,E2*eyes2),run*smoothstep(.12,.5,vi))*(1.-lum)*.95;
  float edge=exp(-pow((ds-front+.05)/.05,2.))*smoothstep(1.35,.9,front)*step(.01,front);
  c+=vi*edge*vec3(1.2,.8,1.6);
  vec2 g=q; float fl=.85+.15*sin(t*7.)+.1*sin(t*11.3);
  float ge=exp(-length((g-e1)*vec2(1.,asp))*26.)+exp(-length((g-e2)*vec2(1.,asp))*26.);
  c+=vec3(.55,.16,.95)*ge*eyes*(.5+roar*.3)*fl;
  c+=vec3(.5,.16,.9)*eyes2*.45*fl*(exp(-length((g-e3)*vec2(1.,asp))*44.)+exp(-length((g-e4)*vec2(1.,asp))*44.));
  c+=vec3(.55,.8,1.)*hit*exp(-length((q-vec2(.5,.5))*vec2(1.,asp))*7.)*.55;
  c+=vec3(.42,.1,.75)*exp(-length((g-m)*vec2(1.,asp))*9.)*jaw*(.3+roar*.9)*fl;
  float f=fbm(vec2(px.x*.011+t*.06,px.y*.014-t*.05)+fbm(px*.008-t*.04));
  c+=vec3(.27,.13,.4)*smoothstep(.45,.95,f)*smoothstep(.45,.9,u.y)*(.25+.35*jaw)*(.4+.6*lum);
  vec2 r=(u-m-pose.xy-vec2(-pose.z*.3,pose.w*.16))*vec2(1.,asp);float ang=atan(r.x,r.y),rr=length(r);
  float cone=smoothstep(.85,.1,abs(ang))*smoothstep(.02,.08,rr)*smoothstep(.75,.1,rr);
  c+=vec3(.6,.22,1.)*cone*roar*smoothstep(.35,.8,fbm(vec2(ang*4.,rr*9.-t*7.)))*.85;
  float vg=length((v-vec2(.5,.38))*vec2(.95,.8)); c*=(smoothstep(1.,.3,vg)*.8+.2)*(1.+.45*lum*smoothstep(.42,.05,u.y));
  c=mix(c,vec3(dot(c,vec3(.3,.55,.15)))*vec3(.5,.56,.72),dead*.85);
  c*=smoothstep(1.,.955,u.y)*step(u.y,1.);
  gl_FragColor=vec4(c,1.);
}`;

class Component extends DCLogic {
  constructor(p) {
    super(p);
    this.state = { stage: 'door', set: {}, lifted: null, whole: false, hauled: false, hint: HINT0, you: HX.seat, called: false, ui: 'wait', pick: false, turn: null, news: '', banner: null, bannerN: 0, info: false, lost: null, loot: 0, gate: 0, live: false, n: 0, team: {}, seat: null, entering: false, left: HX.server ? HX.server.wins : 0, burnt: -1, burning: false, cut: null, has: this.bones(), near: false, got: HX.server ? HX.server.owned.map(gearOf).filter((i) => i >= 0) : [], gateSeen: false };
    this.zoom = 0; this.a = { zoomTo: 0, eyes: 0, eyes2: 0, front: 0, jaw: 0, lum: .42, deadK: 0, cam: 0, camTo: 0, to: { eyes: 0, eyes2: 0, front: 0, jaw: 0, lum: .42, deadK: 0 }, roarAt: -99, roarLen: 1.1, hitAt: -99, flashAt: -99, flashK: 1, shakeAt: -99, shakeK: 0,
      plate: { dropAt: 0, haulAt: 0, kick: -99 }, fly: null, dice: [], fx: [], readAt: 0, castAt: -99, atk: null, h: {} };
    ORDER.forEach((k) => { this.a.h[k] = { in: 1e9, strikeUntil: 0, active: false, dim: false, dark: false, down: false, hurtAt: -99, knockAt: -99, jumpAt: -99 }; });
    this.im = {}; this.snd = {}; this.sparks = []; this.ptr = [0, 0]; this.aim = [0, 0]; this.runId = 0; this.timers = []; this.v = null; this.vis = true;
    this.glRef = (e) => { this.glEl = e; }; this.fxRef = (e) => { this.fxEl = e; }; this.plateRef = (e) => { this.plateEl = e; };
    this.worldRef = (e) => { this.worldEl = e; }; this.partyRef = (e) => { this.partyEl = e; }; this.shakeRef = (e) => { this.shakeEl = e; }; this.sleepRef = (e) => { this.sleepEl = e; }; this.awakeRef = (e) => { this.awakeEl = e; }; this.rootRef = (e) => { this.rootEl = e; };
    // a bone can be carried to the stone by hand; a tap sends it there too
    this.pt = (e) => { const r = this.fxEl.getBoundingClientRect(); return [(e.clientX - r.left) / r.width * 402, (e.clientY - r.top) / r.height * 874]; };
    this.drag0 = (e) => { const st = this.state; if (!this.fxEl || st.stage !== 'door' || !st.near || st.info || this.flying || st.whole) return; const p = this.pt(e), i = Math.floor((p[0] - 30) / 70); if (p[1] < 624 || p[1] > 690 || i < 0 || i > 4 || (p[0] - 30) % 70 > 62 || !this.have(i) || st.set[BONES[i].k]) return; this.held = { i, x: p[0], y: p[1], sx: p[0], sy: p[1], on: false }; };
    this.drag1 = (e) => { const h = this.held; if (!h) return; const p = this.pt(e); h.x = p[0]; h.y = p[1]; if (!h.on && Math.hypot(h.x - h.sx, h.y - h.sy) > 7) { h.on = true; this.setState({ lifted: BONES[h.i].k, hint: 'Find the place it was cut from.' }); } };
    this.drag2 = () => { const h = this.held; this.held = null; if (!h || !h.on) return; this.noTap = this.now(); const b = BONES[h.i], t = lockAt((b.bb[0] + b.bb[2]) / 2, (b.bb[1] + b.bb[3]) / 2);
      if (Math.hypot(h.x - t[0], h.y - 24 - t[1]) < 64) this.put(b, [h.x, h.y - 24]); else { this.setState({ lifted: null, hint: 'Not there. The stone knows whose finger it is.' }); this.play('combat_block', .35); this.a.plate.kick = this.now(); } };
    this.move = (e) => { const r = this.fxEl && this.fxEl.getBoundingClientRect(); if (r && r.width) this.aim = [Math.max(-1, Math.min(1, (e.clientX - r.left) / r.width * 2 - 1)), Math.max(-1, Math.min(1, (e.clientY - r.top) / r.height * 2 - 1))]; };
  }
  bones() { return HX.server ? HX.server.bones.slice() : [1, 1, 1, 1, 1]; }
  nm(k) { const t = this.state.team[k]; return t && t.st === 'in' ? t.n : SHADE[k]; }
  now() { return performance.now() / 1000; }
  still() { return !!(this.mq && this.mq.matches); }
  componentDidMount() {
    this.mq = window.matchMedia('(prefers-reduced-motion: reduce)');
    window.addEventListener('pointermove', this.move); window.addEventListener('pointermove', this.drag1); window.addEventListener('pointerup', this.drag2); window.addEventListener('pointercancel', this.drag2); if (this.rootEl) this.rootEl.addEventListener('pointerdown', this.drag0);
    if (window.IntersectionObserver && this.rootEl) { this.io = new IntersectionObserver((es) => { this.vis = es[0].isIntersecting; }); this.io.observe(this.rootEl); }
    ['figs', 'dice', 'fx', 'hand', 'claw', 'tail', 'head', 'party'].forEach((k) => this.img(A[k]).then((i) => { if (this.dead) return; this.im[k] = i; if (k === 'party') this.im.partyLit = this.tint(i, 'rgba(110,40,190,.86)'); if (k === 'figs') { this.im.figsDim = this.tint(i, 'rgba(6,3,10,.5)'); this.im.figsDark = this.tint(i, 'rgba(8,6,14,.74)'); } }).catch(() => {}));
    if (document.fonts && document.fonts.load) { document.fonts.load('30px Pirata'); document.fonts.load('14px OswaldG'); }
    this.loadGL().then((ok) => { if (this.dead) return; this.ok = ok; this.setState({ live: ok }, () => native({ type: 'ready' })); });

    if (this.rootEl) this.rootEl.__skargath = this;   // a handle for checks
    this.raf = requestAnimationFrame(this.tick);
    this.begin();
  }
  begin() { this.go('door'); }
  componentWillUnmount() { this.dead = true; cancelAnimationFrame(this.raf); window.removeEventListener('pointermove', this.move); window.removeEventListener('pointermove', this.drag1); window.removeEventListener('pointerup', this.drag2); window.removeEventListener('pointercancel', this.drag2); this.timers.forEach(clearTimeout); if (this.io) this.io.disconnect(); }
  img(src) { return new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = src; }); }
  tint(i, col) { const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const x = c.getContext('2d'); x.drawImage(i, 0, 0); x.globalCompositeOperation = 'source-atop'; x.fillStyle = col; x.fillRect(0, 0, c.width, c.height); return c; }
  async loadGL() {
    try {
      const [s, a] = await Promise.all([this.img(A.dragonAsleep), this.img(A.dragonAwake)]);
      const g = this.glEl.getContext('webgl', { antialias: false }); if (!g) return false;
      const sh = (k, src) => { const o = g.createShader(k); g.shaderSource(o, src); g.compileShader(o); if (!g.getShaderParameter(o, g.COMPILE_STATUS)) throw new Error(g.getShaderInfoLog(o)); return o; };
      const pr = g.createProgram(); g.attachShader(pr, sh(g.VERTEX_SHADER, VS)); g.attachShader(pr, sh(g.FRAGMENT_SHADER, FS)); g.linkProgram(pr); g.useProgram(pr);
      g.bindBuffer(g.ARRAY_BUFFER, g.createBuffer()); g.bufferData(g.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), g.STATIC_DRAW);
      const l = g.getAttribLocation(pr, 'p'); g.enableVertexAttribArray(l); g.vertexAttribPointer(l, 2, g.FLOAT, false, 0, 0);
      [s, a].forEach((im, i) => { g.activeTexture(g.TEXTURE0 + i); g.bindTexture(g.TEXTURE_2D, g.createTexture()); g.texImage2D(g.TEXTURE_2D, 0, g.RGB, g.RGB, g.UNSIGNED_BYTE, im); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MIN_FILTER, g.LINEAR); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_WRAP_S, g.CLAMP_TO_EDGE); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_WRAP_T, g.CLAMP_TO_EDGE); });
      this.U = {}; ['S', 'A', 't', 'eyes', 'eyes2', 'hit', 'front', 'jaw', 'lum', 'flash', 'roar', 'ptr', 'dead', 'cam', 'spell', 'pose', 'limb'].forEach((k) => { this.U[k] = g.getUniformLocation(pr, k); });
      g.uniform1i(this.U.S, 0); g.uniform1i(this.U.A, 1); this.g = g; return true;
    } catch (e) { console.error('Skargath stands still:', e); return false; }
  }
  // sound: the app plays its own
  play(k, v) { if (this.vis) native({ type: 'sfx', name: k, level: v == null ? .8 : v }); }
  wait(sec) { return new Promise((res) => { const t = setTimeout(res, sec * 1000 * (this.still() ? .45 : 1)); this.timers.push(t); }); }
  ask() { return new Promise((res) => { this.pending = res; }); }
  reply(v) { const p = this.pending; this.pending = null; if (p) p(v); }
  bump(extra) { this.setState({ ...(extra || {}), n: this.state.n + 1 }); }
  show(extra) { if (this.s) this.v = snap(this.s); this.bump(extra); }
  banner(title, sub, hold) { const id = this.state.bannerN + 1; this.setState({ banner: { title, sub: sub || '' }, bannerN: id }); const t = setTimeout(() => { if (!this.dead && this.state.bannerN === id) this.setState({ banner: null }); }, (hold || 1.3) * 1000); this.timers.push(t); }
  shakeIt(k) { this.a.shakeAt = this.now(); this.a.shakeK = k; }

  // ---------- stages ----------
  go(stage, you, opt) {
    if (stage === 'door' && this.state.left > 0) stage = 'hand';
    const from = this.state.stage; this.runId++; this.pending = null;
    const a = this.a, now = this.now(), awake = { eyes: 1, eyes2: 1, front: 1.5, jaw: 1, lum: 1, deadK: 0 };
    a.dice = []; a.fx = []; a.fly = null; a.atk = null; this.s = null; this.v = null; this.flying = null;
    ORDER.forEach((k) => { Object.assign(a.h[k], { in: 1e9, strikeUntil: 0, active: false, dim: false, dark: false, down: false, knockAt: -99, jumpAt: -99 }); });
    const base = { stage, set: {}, lifted: null, whole: false, hauled: false, hint: HINT0, called: false, ui: 'wait', pick: false, turn: null, news: '', banner: null, info: false, lost: null, gate: 0, you: you || this.state.you, seat: null, entering: false, opening: false, cut: null, burnt: -1, burning: false };
    this.held = null; base.near = stage === 'hand'; a.zoomTo = this.zoom = base.near ? 1 : 0;
    if (stage === 'door') { a.to = { ...awake, lum: .92 }; Object.assign(a, a.to); a.camTo = a.cam = 0; a.plate = { dropAt: 1, haulAt: 0, kick: now + .3 }; a.partyAt = now - .1; a.partyOut = 0; }
    else if (stage === 'hand') {
      const left = base.left = this.state.left;
      a.to = { eyes: 0, eyes2: 0, front: 0, jaw: 0, lum: .42, deadK: 0 }; Object.assign(a, a.to); a.camTo = a.cam = 0; a.plate = { dropAt: 1, haulAt: 0, kick: now + .2 }; a.partyAt = 0; base.whole = true;
      this.timers.push(setTimeout(() => this.play('chain_rattle', .6), 450)); base.burning = !!(opt && opt.burn);
    } else {
      a.plate = { dropAt: 0, haulAt: now - 9, kick: -99 }; a.camTo = 1; if (from !== 'door' || this.still()) a.cam = 1;
      const late = from === 'door' ? 1.1 : .1;
      ORDER.forEach((k, i) => { a.h[k].in = now + late + i * .13; });
      if (stage === 'spoils') { a.to = { eyes: 0, eyes2: 0, front: 0, jaw: 0, lum: .5, deadK: 1 }; base.called = true; }
      else a.to = { ...awake, eyes2: stage === 'fight' ? 0 : 1 };
      Object.assign(a, { eyes: a.to.eyes, eyes2: a.to.eyes2, jaw: a.to.jaw, lum: a.to.lum, deadK: a.to.deadK, front: a.to.front });
      this.setBone();
    }
    if (stage === 'fight') base.called = true;
    if (stage === 'circle' || stage === 'fight') base.team = this.shades(base.you);
    this.setState(base, () => { if (stage === 'fight') this.runFight(); if (stage === 'hand' && base.burning) this.burn(); if (stage === 'spoils') this.award(); });
  }
  have(i) { return this.state.has[i] > 0; }
  look(near) { if (this.flying || this.state.whole) return; this.a.zoomTo = near ? 1 : 0; this.play(near ? 'swing_whoosh' : 'swing_whoosh', .35); this.setState({ near, lifted: null }); }
  put(b, from) {
    const s = this.state, i = BONES.indexOf(b); if (!from && this.now() - (this.noTap || 0) < .35) return;
    if (s.stage !== 'door' || s.set[b.k] || this.flying) return;
    if (!this.have(i)) { this.setState({ hint: b.where }); return; }
    if (HX.server && !HX.server.unlocked) { this.setState({ hint: 'He waits for heroes of level ' + HX.server.level + '.' }); return; }
    const now = this.now(), run = this.runId;
    this.flying = b.k; this.a.fly = { i, t0: now, dur: this.still() ? 0 : from ? .14 : .42, from: from || [30 + i * 70 + 31, 657], held: !!from, to: lockAt((b.bb[0] + b.bb[2]) / 2, (b.bb[1] + b.bb[3]) / 2) };
    this.setState({ lifted: b.k });
    this.timers.push(setTimeout(() => {
      if (this.dead || run !== this.runId) return;
      this.flying = null; this.a.fly = null; this.a.plate.kick = this.now();
      const set = { ...this.state.set, [b.k]: true }, n = Object.keys(set).length, a = this.a;
      this.play('bone_crunch', .7); if (n === 1) this.play('chain_rattle', .5);
      if (n === 3 || n === 5) { a.roarAt = this.now(); a.roarLen = .5; this.play('dragon_breath', .45); }
      this.setState({ set, lifted: null, hint: BONES[n - 1].said });
      if (n === 5) this.openDoor();
    }, this.a.fly.dur * 1000));
  }
  async raise(ok) {   // the view steps back, the grate goes up with the lock on it, and the way in is open
    const a = this.a; a.zoomTo = 0; this.setState({ near: false, opening: true }); await this.wait(.75); if (!ok()) return;
    this.play('chain_rattle', .9); this.play('dungeon_gate_close', .6); this.shakeIt(3); a.plate.haulAt = this.now(); this.setState({ hauled: true });
    await this.wait(.9); if (!ok()) return; this.play('chain_rattle', .7); a.partyOut = this.now(); this.play('magic_shimmer', .4);
    a.to = { eyes: 1, eyes2: 1, front: 1.5, jaw: 1, lum: 1, deadK: 0 }; await this.wait(.7); if (!ok()) return;
    a.roarAt = this.now(); a.roarLen = 1.2; a.flashAt = this.now(); a.flashK = .8; this.play('dragon_roar', .9); this.shakeIt(7);
    this.banner('The way is open', COUNT[this.state.left] + (this.state.left === 1 ? ' win' : ' wins') + ' in the hand.', 2.3);
    await this.wait(2.4);
  }
  async openDoor() {
    const run = this.runId, ok = () => !this.dead && run === this.runId, a = this.a;
    const r = await this.ask4({ type: 'hand' }, ok); if (!ok()) return;
    if (!r) { this.go('door'); return; }
    if (r.bones) this.setState({ has: r.bones });
    this.setState({ left: r.wins_left });
    await this.wait(.35); if (!ok()) return;
    this.setState({ whole: true }); this.play('finale_crack', .7); a.flashAt = this.now(); a.flashK = .5;
    await this.wait(1.1); if (!ok()) return;
    await this.raise(ok); if (!ok()) return;
    this.go('circle');
  }
  // ---------- the server ----------
  // One question to the server, asked again as long as the player wants the answer. null: he gave up, or it said no.
  async ask4(q, ok) {
    if (!HX.server) return q.type === 'hand' ? { wins_left: WINS } : {};
    for (;;) {
      let r = null; try { r = await native(q); } catch (e) {}
      if (!ok()) return null;
      if (r && !r.error) return r;
      const no = !!(r && r.error), go = await new Promise((res) => this.setState({ cut: { title: no ? 'The door says no' : 'No word from the lair', line: no ? r.error : 'The line went quiet. Nothing is lost: ask again.', word: no ? 'Back to the door' : 'Ask again', go: () => res(!no) } }));
      if (!ok()) return null; this.setState({ cut: null }); if (!go) return null;
    }
  }
  // The dice are the server's; it sends them up to the player's next choice. Alone, the page throws its own.
  toss() { if (!HX.server) return Math.random(); if (!this.feed.length) throw new Error('no dice from the server'); return (this.feed.shift() + .5) / 60; }
  async tell(action, ok) {
    const r = await this.ask4({ type: 'act', raid: this.raid, step: this.step, action }, ok); if (!r) return false;
    if (HX.server) { this.step = r.step; this.feed.push(...r.throws); if (r.over) this.end = r; }
    return true;
  }
  // ---------- the four ----------
  shades(you) { return Object.fromEntries(ORDER.filter((k) => k !== you).map((k) => [k, { n: SHADE[k], live: false, st: 'in' }])); }
  sit(k) { this.a.h[k].in = this.now(); this.play('body_thud', .4); this.setState({ you: k, team: this.shades(k), seat: null }); }   // only when nothing is at stake
  async enter() {
    if (this.state.entering) return; const run = this.runId, ok = () => !this.dead && run === this.runId;
    this.setState({ entering: true }); this.play('gong_hit', .6);
    const r = await this.ask4({ type: 'start' }, ok); if (!ok()) return;
    if (!r) { this.setState({ entering: false }); return; }
    if (HX.server) { this.raid = r.raid_id; this.step = r.step; this.feed = r.throws.slice(); this.end = null; this.setState({ left: r.wins_left }); }
    await this.wait(.5); if (ok()) this.go('fight');
  }
  // ---------- six wins, and the hand is ash ----------
  async burn() {
    const run = this.runId, ok = () => !this.dead && run === this.runId, i = WINS - this.state.left, b = BONES[i], P = b ? lockAt((b.bb[0] + b.bb[2]) / 2, (b.bb[1] + b.bb[3]) / 2) : lockAt(150, 270), x = P[0], y = P[1], big = b ? 1.6 : 2.6;
    await this.wait(1.25); if (!ok()) return;
    this.play('acid_hiss', .7); this.play('dragon_breath', .35); this.a.plate.kick = this.now();
    for (let n = 0; n < 15; n++) {
      if (n === 6) this.setState({ burnt: i });
      if (n === 8) this.play('bone_crunch', .7);
      this.fxImg(n % 3 ? 8 : 19, x + (Math.random() * 16 - 8) * big, y + (Math.random() * 20 - 14) * big, 44 * big, 92 * big, .55, true, Math.random() * .5 - .25);
      if (n === 7) this.fxImg(23, x, y, 30 * big, 120 * big, .6, true);
      await this.wait(.09); if (!ok()) return;
    }
    this.fxImg(12, x, y + 14, 24 * big, 86 * big, .9, false, Math.random() * 6);
    const left = this.state.left - 1; this.setState({ left, burning: false });
    if (!left) { this.play('finale_crack', .7); this.shakeIt(4); }
  }
  handNext() {
    if (this.state.burning) return;
    if (this.state.left > 0) { if (this.state.opening) return; const run = this.runId, ok = () => !this.dead && run === this.runId; (async () => { await this.raise(ok); if (ok()) this.go('circle'); })(); return; }
    this.setState({ left: 0, has: HX.server ? this.state.has : this.bones() }, () => this.go('door'));
  }
  award() {   // the server's piece; alone, the page shows one he has not seen yet
    const all = [0, 1, 2, 3, 4, WEAPON[this.state.you]], got = this.state.got, lack = all.filter((i) => !got.includes(i)), from = lack.length ? lack : all;
    const i = this.end && this.end.piece ? gearOf(this.end.piece) : from[Math.floor(Math.random() * from.length)];
    this.setState({ got: got.includes(i) ? got : [...got, i], loot: Math.max(0, i) });
  }
  back() {
    const st = this.state.stage;
    if (st === 'hand' || (st === 'door' && !this.state.near)) { native({ type: 'close' }); return; }
    if (st === 'door') { this.look(false); return; }
    this.go(st === 'circle' ? 'door' : 'circle');
  }

  // ---------- dice on the table ----------
  dieOf(id) { return this.a.dice.find((d) => d.id === id); }
  dropDie(id) { this.a.dice = this.a.dice.filter((d) => d.id !== id); }
  addDie(id, row, face, from, to, dur, arc, spin, extra) { const d = { id, row, face, x0: from[0], y0: from[1], s0: from[2], x1: to[0], y1: to[1], s1: to[2], t0: this.now(), dur, arc, spin, sx: .7 + Math.random() * .6, sy: .7 + Math.random() * .6, ...(extra || {}) }; this.dropDie(id); this.a.dice.push(d); return d; }
  setBone() { const b = SLOT.bone; this.dropDie('bone'); this.a.dice.push({ id: 'bone', row: R_BONE, face: 0, x0: b[0], y0: b[1], s0: b[2], x1: b[0], y1: b[1], s1: b[2], t0: -9, dur: .01, arc: 0, spin: 0, sx: 1, sy: 1, home: true }); }
  diePos(d, now) { const p = this.still() ? 1 : Math.min(1, Math.max(0, (now - d.t0) / d.dur)), e = 1 - (1 - p) * (1 - p); return [d.x0 + (d.x1 - d.x0) * e, d.y0 + (d.y1 - d.y0) * e - Math.sin(Math.PI * p) * d.arc, d.s0 + (d.s1 - d.s0) * e, e]; }
  moveDie(d, to, dur, arc, spin) { const p = this.diePos(d, this.now()); Object.assign(d, { x0: p[0], y0: p[1], s0: p[2], x1: to[0], y1: to[1], s1: to[2], t0: this.now(), dur, arc, spin }); }

  // ---------- the fight ----------
  async runFight() {
    const run = ++this.runId, ok = () => !this.dead && run === this.runId, a = this.a;
    const s = this.s = newFight(() => this.toss()); let phase = 1;
    this.show({ ui: 'wait', turn: null, news: 'He smells the blood in all four', lost: null });
    this.banner('He smells you', 'His Scale die covers one place. His other die is the answer he owes you.', 2.3); await this.wait(2.4);
    while (!s.over && ok()) {
      beginCircle(s);
      a.readAt = 0; ORDER.forEach((q) => { a.h[q].active = false; a.h[q].dim = false; });
      if (s.phase !== phase) { phase = s.phase; a.dice = a.dice.filter((q) => q.id === 'bone'); await this.phaseIntro(phase, ok); if (!ok()) return; }
      this.rollHis(); this.play('dice_shake', .6);
      this.show({ ui: 'wait', turn: null, news: 'Circle ' + ROMAN[s.circle] + '. ' + this.omenLine() });
      await this.wait(.85); if (!ok()) return; this.play('dice_hit', .6);
      await this.wait(.75); if (!ok()) return;
      for (let i = 0; i < 4 && !s.over; i++) { const k = ORDER[i]; if (s.heroes[k].down) continue; await this.turn(k, i, ok); if (!ok()) return; }
      if (s.over) break;
      const pre = snap(s), evs = dragonAnswer(s);
      await this.answer(evs, pre, ok); if (!ok()) return;
    }
    if (!ok()) return;
    ORDER.forEach((q) => { a.h[q].active = false; a.h[q].dim = false; });
    if (this.end && this.end.over !== s.over) s.over = this.end.over;   // the server's word is the last
    if (s.over === 'win') this.fall(ok); else this.show({ ui: 'wait', turn: null, lost: s.over });
  }
  omenLine() { const d = this.s.d; return d.cover === 'maw' ? 'The Maw is shut' : 'He covers his ' + DN[d.cover]; }
  rollHis() {
    const s = this.s, d = s.d, from = [MOUTH[0], MOUTH[1], 12], blind = s.heroes.mage.down;
    this.a.dice = this.a.dice.filter((q) => q.id === 'bone'); if (!this.dieOf('bone')) this.setBone();
    const face = d.cover === 'maw' ? 0 : s.phase === 3 ? { head: 2, chest: 3, legs: 4 }[d.cover] : FACE.indexOf(d.cover);
    this.addDie('cover', s.phase === 3 ? R_MAW : R_COVER, face, from, SLOT.cover, .7, 30, 1, { glow: s.phase === 3 ? '200,90,255' : HIS.cover, glowA: .34 });
    d.omen.forEach((o, j) => this.addDie('s' + j, o.type === 'breath' ? R_BREATH : R_BITE, FACE.indexOf(o.zone), from, SLOT['s' + j], .8 + j * .12, 36, 1, { hidden: blind, glow: HIS[o.type], glowA: .34 }));
    this.a.hitAt = this.now();
  }
  async phaseIntro(p, ok) {
    const a = this.a; a.roarAt = this.now(); a.roarLen = 1.3; this.play('dragon_roar', .9); this.shakeIt(6);
    a.to.eyes2 = 1;
    if (p === 2) { this.banner('The second eyes', 'A second die on his side of the table. From now on he answers twice: Wrath for all four, then Hunger for one.', 2.6); }
    else { a.flashAt = this.now(); a.flashK = .8; this.banner('The Maw', 'He swaps his Scale die for the Maw die. On the Maw he eats strikes. Only the Hand opens him, and only then can he die.', 3.2); }
    this.show({ news: '' });
    await this.wait(p === 2 ? 2.6 : 3.2);
  }
  async turn(k, i, ok) {
    const s = this.s, a = this.a, mine = k === this.state.you;
    ORDER.forEach((q) => { a.h[q].active = q === k; a.h[q].dim = q !== k; });
    let bone = false;
    if (mine) { this.show({ turn: k, ui: boneReady(s) ? 'throwBone' : 'throw', pick: false, news: 'Your throw, ' + NAME[k] }); bone = (await this.ask()) === 'bone'; if (!ok()) return; this.bump({ ui: 'wait' }); if (!(await this.tell({ type: 'throw', bone }, ok))) { if (ok()) this.go('door'); return; } }
    else { this.show({ turn: k, ui: 'wait', news: this.nm(k) + ' the ' + NAME[k] + ' throws' }); await this.wait(.55); if (!ok()) return; bone = boneReady(s); }
    const r = throwDice(s, k, bone), hand = [HXF[i], FEET - 62], off = s.heroes[k].off;
    if (bone) { this.play('gong_hit', .7); this.dropDie('bone'); this.addDie('a_' + k, R_BONE, r.a, SLOT.bone, strikeSlot(i), .8, 46, 1, { glow: '150,190,255' }); this.show({ ui: 'wait', news: (mine ? 'You throw' : this.nm(k) + ' throws') + " Hexar's Bone" }); }
    else { this.addDie('a_' + k, ROW[k], r.a, [hand[0] - 8, hand[1], 14], strikeSlot(i), .75, 40, 1); this.bump({ ui: 'wait' }); }
    this.addDie('g_' + k, ROW[k] + 1, r.g, [hand[0] + 8, hand[1], 12], guardSlot(i), .75, 30, 1, { dim: off, tag: off ? 'swept' : null });
    a.h[k].strikeUntil = this.now() + .35; this.play('dice_shake', .7);
    await this.wait(.8); if (!ok()) return; this.play('dice_hit', .7);
    if (mine) {
      for (;;) {
        this.show({ ui: 'decide', pick: false });
        const act = await this.ask(); if (!ok()) return;
        this.bump({ ui: 'wait', pick: false });
        if (!(await this.tell(act, ok))) { if (ok()) this.go('door'); return; }
        if (act.type === 'strike') break;
        if (act.type === 'reroll' && reroll(s, k, act.die)) await this.rollAgain(k, act.die);
        else if (act.type === 'set' && setFace(s, k, act.die, act.face)) await this.turnFace(k, act.die);
        if (!ok()) return;
      }
    } else {
      await this.wait(.45); if (!ok()) return;
      const act = botAct(s, k);
      if (act) {
        this.show({ news: this.nm(k) + (act.type === 'set' ? ' turns the ' : ' rerolls the ') + (act.die === 'a' ? (bone ? 'Bone' : 'strike die') : 'guard die') });
        if (act.type === 'reroll') await this.rollAgain(k, act.die); else await this.turnFace(k, act.die);
        if (!ok()) return; await this.wait(.3); if (!ok()) return;
      }
    }
    this.bump({ ui: 'wait', pick: false });
    const out = resolveStrike(s, k);
    await this.strike(k, i, out, ok);
  }
  async rollAgain(k, die) { const d = this.dieOf((die === 'a' ? 'a_' : 'g_') + k), r = this.s.heroes[k].roll; if (d) { d.face = r[die]; this.moveDie(d, [d.x1, d.y1, d.s1], .6, 46, 1); } this.play('dice_shake', .6); this.show(); await this.wait(.62); this.play('dice_hit', .6); }
  async turnFace(k, die) { const d = this.dieOf((die === 'a' ? 'a_' : 'g_') + k), r = this.s.heroes[k].roll; if (d) { d.face = r[die]; const to = [d.x1, d.y1, d.s1]; d.s0 = d.s1 * 1.3; this.moveDie(d, to, .34, 8, .28); d.glow = d.glow || '255,215,94'; } this.play('stamp_slam', .6); this.show(); await this.wait(.4); }
  async strike(k, i, out, ok) {
    const a = this.a, d = this.dieOf('a_' + k), home = strikeSlot(i), eaten = out.notes.includes('eaten'), caught = out.notes.includes('caught'), cov = SLOT.cover;
    this.claw = !this.claw;
    const tgt = eaten || caught || !out.zone ? [cov[0], cov[1]] : out.zone === 'legs' ? (this.claw ? ZS2 : ZS.legs) : ZS[out.zone];
    a.h[k].strikeUntil = this.now() + .35;
    if (d) this.moveDie(d, [tgt[0], tgt[1] + (eaten || caught ? cov[2] * .7 : 0), home[2] * (eaten || caught ? .9 : .62)], .24, 12, .6);
    await this.wait(.24); if (!ok()) return;
    this.impact(k, out, tgt);
    const c = this.dieOf('cover');
    if (c) { if (caught || eaten) c.kickAt = this.now(); if (this.s.d.broken || this.s.d.maw) { c.dim = true; c.tag = this.s.d.maw ? 'opened' : 'broken'; } }
    if (d) {
      if (eaten) this.dropDie('a_' + k);
      else { const m = 1 + R.CHAIN * (out.chain - 1); this.moveDie(d, home, .3, 12, .3); d.glow = out.landed ? (out.hand || out.crit ? '255,215,94' : GLOW[k]) : null; d.dim = !out.landed; d.miss = !out.landed; d.tag = out.landed && m > 1.05 ? '×' + m.toFixed(1) : null; }
    }
    this.show({ news: this.strikeLine(k, out) });
    await this.wait(out.hand ? 2.3 : .9);
  }
  strikeLine(k, out) {
    const mine = k === this.state.you, who = mine ? 'You' : this.nm(k), z = DN[out.zone] || 'Skull';
    if (out.hand) return 'The Hand tears his ' + z + ' off';
    if (out.bone) return "Hexar's Bone on the " + z + ': ' + out.dmg;
    if (out.notes.includes('eaten')) return 'The Maw eats ' + (mine ? 'your' : this.nm(k) + "'s") + ' strike';
    if (out.notes.includes('caught')) return who + (mine ? ' are' : ' is') + ' caught on the ' + z;
    if (out.notes.includes('burn')) return who + (mine ? ' burn' : ' burns') + ' the cover: ' + out.dmg;
    if (out.notes.includes('unsmelled')) return 'Not smelled. Into the cover: ' + out.dmg;
    return who + ': ' + z + ', ' + out.dmg + (out.notes.includes('read') ? ', on the rune' : out.notes.includes('sweep') ? '. He is open' : '');
  }
  fxImg(cell, x, y, s0, s1, dur, add, rot) { this.a.fx.push({ k: 'img', cell, x, y, s0, s1, t0: this.now(), dur, add: !!add, rot: rot || 0 }); }
  fxTxt(s, x, y, size, col, dur, font) { this.a.fx.push({ k: 'txt', s, x, y, size, col, t0: this.now(), dur: dur || 1.1, font }); }
  impact(k, out, tgt) {
    const a = this.a, now = this.now(), x = tgt[0], y = tgt[1];
    if (out.hand) {
      a.flashAt = now; a.flashK = 1.3; a.hitAt = now; a.roarAt = now + .15; a.roarLen = .9; this.shakeIt(9);
      this.fxImg(5, x, y, 120, 260, 1.2, false); this.fxImg(7, x, y, 90, 230, .9, false); this.fxImg(3, x, y, 80, 300, .7, true);
      this.fxTxt('-' + out.dmg, x, y - 10, 44, '#FFE08A', 1.6);
      this.play('finale_crack', .9); this.play('bone_crunch', .8); this.timers.push(setTimeout(() => this.play('dragon_roar', .8), 200));
      this.banner('The Hand', 'It holds his answer and tears a piece off him.', 2);
      return;
    }
    if (!out.landed) {
      if (out.notes.includes('eaten')) { a.hitAt = now; this.fxTxt('EATEN', x, y - 34, 24, '#D9A6FF', 1.1); this.play('bone_crunch', .7); }
      else { this.fxImg(4, x, y, 40, 96, .5, true); this.fxTxt('CAUGHT', x, y - 34, 24, '#BFD9FF', 1.1); this.play('combat_block', .8); }
      return;
    }
    const big = out.crit || out.bone;
    if (out.zone === 'head') a.hitAt = now;
    this.fxImg(k === 'mage' ? 1 : 0, x, y, big ? 70 : 50, big ? 170 : 120, .55, false, Math.random() * 6);
    if (big) { this.fxImg(3, x, y, 60, 200, .45, true); this.shakeIt(out.bone ? 6 : 3.5); }
    this.fxTxt('-' + out.dmg, x + (Math.random() * 30 - 15), y - 6, big ? 38 : 30, big ? '#FFE08A' : '#FFFFFF', 1.2);
    const tag = out.notes.includes('burn') ? 'BURNS THROUGH' : out.notes.includes('unsmelled') ? 'NOT SMELLED' : out.notes.includes('read') ? 'ON THE RUNE' : out.crit ? 'CRIT' : '';
    if (tag) this.fxTxt(tag, x, y + 26, 15, '#FFD75E', 1.2, OSW);
    if (k === 'mage') a.readAt = now;
    this.play(k === 'mage' ? 'hit_magical' : k === 'rogue' ? 'hit_rogue' : out.notes.includes('burn') ? 'hit_true' : 'hit_physical', .8); if (big) this.play('hit_critical', .6);
  }
  async answer(evs, pre, ok) {
    const a = this.a; let view = pre;
    ORDER.forEach((q) => { a.h[q].active = false; a.h[q].dim = false; });
    if (evs[0] && evs[0].held) { this.show({ turn: null, news: 'The Hand holds him. No answer' }); await this.wait(1.4); return; }
    for (let j = 0; j < evs.length; j++) {
      const ev = evs[j], sd = this.dieOf('s' + j); if (!ok()) return;
      if (sd) { sd.hidden = false; sd.glowA = .85; this.moveDie(sd, [sd.x1, sd.y1, sd.s1], .4, 18, .4); }
      this.bump({ turn: null, news: this.answerLine(ev) });
      await this.wait(.4); if (!ok()) return;
      await this.attack(ev, ok); if (!ok()) return;
      if (sd) sd.glowA = .34;
      view = { ...view, heroes: { ...view.heroes } };
      (ev.hits || []).forEach((r) => { const h = { ...view.heroes[r.k] }; h.hp = Math.max(0, h.hp - r.dmg); h.ward = Math.max(0, h.ward - r.ward); if (r.down) h.down = true; view.heroes[r.k] = h; });
      this.v = view; this.bump();
      await this.wait(.4);
    }
    this.show();
    await this.wait(.25);
  }
  answerLine(ev) { const who = ev.target ? (ev.target === this.state.you ? 'you' : this.nm(ev.target)) : ''; return { breath: 'Blue fire on every head', runes: 'His runes strike every chest', tail: 'His tail takes every leg', bite: 'He bites ' + who + ': head', claws: 'He rakes ' + who + ': chest', bile: 'He spits on ' + who + ': legs' }[ev.form]; }

  // ---------- his body: six answers ----------
  until(t) { return this.wait(Math.max(0, t - this.now())); }
  tailAngle(p) { return (TAIL0 + (TAIL1 - TAIL0) * p * p * (3 - 2 * p)) * Math.PI / 180; }
  tailTime(i) {   // the share of the swing at which the tail crosses a seat
    const want = Math.atan2(FEET - 22 - TAILPIV[1], HXF[i] - TAILPIV[0]); let lo = 0, hi = 1;
    for (let n = 0; n < 16; n++) { const m = (lo + hi) / 2; if (this.tailAngle(m) < want) lo = m; else hi = m; }
    return lo;
  }
  async attack(ev, ok) {
    const a = this.a, form = ev.form, T = ATK[form], t0 = this.now(), hits = ev.hits || [], by = {};
    hits.forEach((r) => { by[r.k] = r; });
    a.atk = { form, t0, hit: T[0], len: T[1], seats: ev.target ? [ev.target] : ORDER.filter((k) => !a.h[k].down), ti: ev.target ? ORDER.indexOf(ev.target) : -1, catch: !!ev.catch, block: Object.fromEntries(hits.map((r) => [r.k, !!r.block])), seed: Math.random() * 99 };
    if (form === 'breath') { a.roarAt = t0; a.roarLen = .9; this.play('dragon_breath', .9); this.shakeIt(3); }
    if (form === 'runes') { a.castAt = t0; this.play('magic_shimmer', .8); this.timers.push(setTimeout(() => this.play('bolt_zap', .8), 500)); }
    if (form === 'tail') this.play('swing_whoosh', .9);
    if (form === 'bite') { a.hitAt = t0; this.play('dragon_roar', .45); }
    if (form === 'claws') this.play('swing_whoosh', .9);
    if (form === 'bile') { a.roarAt = t0; a.roarLen = .25; this.play('acid_hiss', .8); }
    if (ev.catch) { await this.until(t0 + T[0] - .24); if (!ok()) return; this.caughtAll(); await this.until(t0 + T[1]); return; }
    if (form === 'tail') { for (let i = 3; i >= 0; i--) { const r = by[ORDER[i]]; if (!r) continue; await this.until(t0 + .1 + .52 * this.tailTime(i)); if (!ok()) return; this.hurt(r, form); } }
    else { await this.until(t0 + T[0]); if (!ok()) return; hits.forEach((r) => this.hurt(r, form)); if (form === 'bite' || form === 'claws') this.shakeIt(7); }
    await this.until(t0 + T[1]);
  }
  caughtAll() {
    const g = this.dieOf('g_tank'); if (g) { g.glow = '150,200,255'; g.kickAt = this.now(); }
    this.a.fx.push({ k: 'dome', t0: this.now(), dur: 1.05 }); this.fxTxt('CAUGHT FOR ALL', 201, FEET - 96, 24, '#EAF4FF', 1.3); this.play('combat_shield', .9); this.play('gong_hit', .5);
    this.bump({ news: (this.state.you === 'tank' ? 'You catch' : this.nm('tank') + ' catches') + ' it for all four' });
  }
  hurt(r, form) {
    const a = this.a, i = ORDER.indexOf(r.k), gd = this.dieOf('g_' + r.k), now = this.now(), x = HXF[i], y = FEET - 50, h = a.h[r.k];
    if (r.block) { this.fxImg(15, x, y - 2, 96, 138, .6, false); this.fxImg(3, x, y - 2, 30, 84, .4, true); this.fxTxt('BLOCK', x, y - 48, 16, '#BFD9FF', 1, OSW); if (gd) { gd.kickAt = now; gd.glow = '150,200,255'; } if (form === 'tail') h.jumpAt = now; this.play('combat_block', .6); return; }
    h.hurtAt = now;
    if (form === 'tail') { h.knockAt = now; this.fxImg(12, x, FEET - 8, 40, 100, .6, false); this.play('body_thud', .5); }
    else if (form === 'bite') { this.fxImg(7, x, y, 60, 150, .6, false, Math.random() * 6); this.play('bone_crunch', .9); }
    else if (form === 'claws') { for (let n = 0; n < 3; n++) this.fxImg(11, x - 14 + n * 14, y + 2 - n * 3, 54, 108, .34 + n * .05, false, -.5); this.fxImg(0, x, y, 30, 90, .45, false, Math.random() * 6); this.play('hit_physical', .8); }
    else if (form === 'bile') { this.fxImg(14, x, FEET - 18, 40, 112, .7, false, Math.random() * 6); a.fx.push({ k: 'goo', i, t0: now, dur: 3.4 }); this.play('veg_splat', .9); }
    else if (form === 'runes') { this.fxImg(10, x, y, 40, 108, .5, true, Math.random() * 6); this.play('hit_magical', .6); }
    else { this.fxImg(23, x, y, 40, 104, .5, true, Math.random() * 6); this.play('hit_physical', .4); }
    if (r.dmg) this.fxTxt('-' + r.dmg, x, y - 40, 24, '#FF8A7A', 1.1); else if (r.ward) this.fxTxt('WARD', x, y - 40, 16, '#D9A6FF', 1, OSW);
    if (r.down) { h.down = true; this.play('body_thud', .9); }
  }
  bolt(x, x0, y0, x1, y1, al, seed) {
    const n = 8, dx = x1 - x0, dy = y1 - y0, L = Math.hypot(dx, dy) || 1, nx = -dy / L, ny = dx / L, pts = [];
    for (let j = 0; j <= n; j++) { const u = j / n, r = Math.sin((seed + j) * 127.1) * 43758.5453, o = j && j < n ? (r - Math.floor(r) - .5) * 34 : 0; pts.push([x0 + dx * u + nx * o, y0 + dy * u + ny * o]); }
    x.save(); x.globalCompositeOperation = 'lighter'; x.lineCap = 'round'; x.lineJoin = 'round';
    [[10, 'rgba(140,70,255,' + (.35 * al) + ')'], [4.5, 'rgba(190,140,255,' + (.7 * al) + ')'], [1.7, 'rgba(245,235,255,' + al + ')']].forEach(([w, c]) => { x.lineWidth = w; x.strokeStyle = c; x.beginPath(); pts.forEach((p, j) => (j ? x.lineTo(p[0], p[1]) : x.moveTo(p[0], p[1]))); x.stroke(); });
    x.restore();
  }
  drawAttack(x, now) {   // nothing of him reaches below the seats' plates
    const k = this.a.atk; if (!k) return; const t = now - k.t0; if (t > k.len) { this.a.atk = null; return; } if (t < 0) return;
    x.save(); x.beginPath(); x.rect(0, 0, 402, 758); x.clip(); this.attackBody(x, now, k, t); x.restore();
  }
  attackBody(x, now, k, t) {
    const im = this.im, S = Math.sin, cl = (q) => Math.min(1, Math.max(0, q)), mix = (p, q, e) => p + (q - p) * e, ease = (p) => p * p * (3 - 2 * p), M = MOUTH, out = cl((k.len - t) / .22);
    const cell = (c, px, py, sz, al, rot, add) => { if (!im.fx || al <= 0) return; x.save(); x.translate(px, py); if (rot) x.rotate(rot); x.globalAlpha = Math.min(1, al); if (add) x.globalCompositeOperation = 'lighter'; x.drawImage(im.fx, (c % FXC) * 256, (c >> 3) * 256, 256, 256, -sz / 2, -sz / 2, sz, sz); x.restore(); };
    if (k.form === 'breath') {   // blue fire pours from his mouth down the table
      const stop = k.catch ? FEET - 132 : FEET - 26, front = mix(M[1], stop, ease(cl((t - .18) / .3))), al = cl((t - .16) / .12) * cl((k.len - .12 - t) / .3), hw = (yy) => 12 + (yy - M[1]) / (FEET - M[1]) * 196;
      if (al <= 0) return;
      x.save(); x.globalCompositeOperation = 'lighter';
      [[1, .15], [.68, .2], [.4, .26], [.18, .34]].forEach(([wf, af]) => {   // a plume, brighter to the middle
        const g = x.createLinearGradient(0, M[1], 0, front), w0 = 4 + 9 * wf, w1 = hw(front) * wf, my = (M[1] + front) / 2; g.addColorStop(0, 'rgba(228,218,255,' + Math.min(1, af * 1.7 * al) + ')'); g.addColorStop(.5, 'rgba(122,102,255,' + (af * al) + ')'); g.addColorStop(1, 'rgba(70,60,220,0)');
        x.fillStyle = g; x.beginPath(); x.moveTo(M[0] - w0, M[1]); x.lineTo(M[0] + w0, M[1]); x.quadraticCurveTo(M[0] + w1 * .36, my, M[0] + w1, front); x.lineTo(M[0] - w1, front); x.quadraticCurveTo(M[0] - w1 * .36, my, M[0] - w0, M[1]); x.closePath(); x.fill();
      });
      x.restore();
      for (let n = 0; n < 36; n++) { const u = (t * 1.9 + n * .618 + k.seed) % 1, yy = mix(M[1], front, u), xx = M[0] + (((n * 7.13 + k.seed) % 1) * 2 - 1) * hw(yy) * (.3 + .5 * u) + S(t * 9 + n) * 5; cell(n % 3 ? 8 : 19, xx, yy, 36 + u * 118, al * (.3 + .55 * S(Math.PI * u)), S(n * 1.7) * .6, true); }
      cell(23, M[0], M[1] + 4, 64 + 10 * S(t * 30), al * .9, t * 3, true);
    } else if (k.form === 'runes') {   // the runes leave his hide, hang, and strike down
      const SIG = [[92, 214], [150, 150], [252, 150], [310, 214]], GL = [6, 20, 22, 6];
      k.seats.forEach((key) => {
        const i = ORDER.indexOf(key), s = SIG[i], ap = cl((t - i * .05) / .22); if (ap <= 0) return; const sc = 1.35 - .35 * ap;
        cell(18, s[0], s[1], 66 * sc, .85 * ap * out, t * 1.5 + i, true); cell(GL[i], s[0], s[1], 46 * sc, ap * out, 0, true);
        const bt = t - (.52 + i * .05); if (bt > 0 && bt < .36) this.bolt(x, s[0], s[1], HXF[i], k.catch ? FEET - 124 : FEET - 54, 1 - bt / .36, i * 17 + Math.floor(now * 28));
      });
    } else if (k.form === 'tail') {   // the tail swings round from behind the table's right edge, across every leg
      if (!im.tail) return; const tw = 548, th = tw * im.tail.height / im.tail.width; let p = cl((t - .1) / .52); if (k.catch && p > .3) p = Math.max(0, .3 - (p - .3) * .6);
      const al = cl(t / .1) * out, moving = p > 0 && p < 1;
      for (let n = moving ? 3 : 0; n >= 0; n--) { x.save(); x.translate(TAILPIV[0], TAILPIV[1]); x.rotate(this.tailAngle(cl(p - n * .04)) - Math.PI); x.globalAlpha = al * (n ? .2 / n : 1); x.drawImage(im.tail, -tw, -th * .46, tw, th); x.restore(); }
    } else if (k.form === 'bite') {   // the head comes at you over the table
      if (!im.head) return; const H0 = 367, W0 = H0 * im.head.width / im.head.height, top = -5, aim = Math.atan2(HXF[k.ti] - 201, FEET - 60 - top);
      const wind = S(Math.PI * cl(t / .2) * .5), go = cl((t - .2) / (k.hit - .2)), back = ease(cl((t - k.hit - .1) / .42)), snap = t > k.hit && t < k.hit + .12 ? 1 - (t - k.hit) / .12 : 0;
      const sc = mix(mix(1 - .07 * wind, 2.3, go * go), 1, back), rot = -aim * go * go * (1 - back), al = cl(t / .08) * cl((k.len - t) / .16);
      x.save(); x.translate(201, top); x.rotate(rot); x.scale(sc, sc * (1 - .09 * snap)); x.globalAlpha = al; x.drawImage(im.head, -W0 / 2, 0, W0, H0);
      x.globalCompositeOperation = 'lighter'; this.light(x, 0, H0 * .77, 58, 'rgba(180,90,255,1)', .45); x.restore();
    } else if (k.form === 'claws') {   // a forelimb rakes across one seat
      if (!im.claw) return; const side = k.ti < 2 ? -1 : 1, px = 201 + side * 112, py = 196, L = 474, W = L * im.claw.width / im.claw.height, aim = Math.atan2(HXF[k.ti] - px, FEET - 40 - py);
      const sw = cl((t - .14) / .36), ang = (q) => -(aim + side * (.6 - 1.02 * ease(q))), al = cl(t / .1) * cl((k.len - t) / .3), sc = mix(.82, 1, cl(t / .3)) * mix(1, .84, cl((t - .56) / .4)), moving = sw > 0 && sw < 1;
      for (let n = moving ? 2 : 0; n >= 0; n--) { x.save(); x.translate(px, py); x.rotate(ang(cl(sw - n * .09))); x.scale(-side * sc, sc); x.globalAlpha = al * (n ? .16 : 1); x.drawImage(im.claw, -W * .45, -L * .05, W, L); x.restore(); }
    } else if (k.form === 'bile') {   // he spits what he drank
      const tx = HXF[k.ti], ty = k.block[ORDER[k.ti]] ? FEET - 56 : FEET - 20, p = cl((t - .22) / (k.hit - .22)), at = (q) => [mix(M[0], tx, q), mix(M[1], ty, q) - S(Math.PI * q) * 76];
      if (t < .22) { x.save(); x.globalCompositeOperation = 'lighter'; this.light(x, M[0], M[1], 50, 'rgba(170,225,60,1)', .75 * cl(t / .2)); x.restore(); }
      else if (p < 1) for (let n = 4; n >= 0; n--) { const q = at(cl(p - n * .06)); cell(13, q[0], q[1], mix(46, 84, p) * (1 - n * .17), n ? .34 / n : 1, t * 9 + n, false); }
    }
  }
  async fall(ok) {
    const a = this.a, s = this.s;
    a.to = { eyes: 0, eyes2: 0, front: 0, jaw: 0, lum: .5, deadK: 1 }; a.roarAt = this.now(); a.roarLen = 1.6; this.play('dragon_roar', .9); this.shakeIt(10);
    a.dice = a.dice.filter((q) => q.id.charAt(1) === '_');
    ORDER.forEach((q) => { if (!a.h[q].down) a.h[q].strikeUntil = this.now() + .6; });
    this.banner('He lies down', 'Forty years on that mound. Now you can see what is behind it.', 2.6);
    this.show({ ui: 'wait', turn: null, news: '' });
    await this.wait(2.7); if (!ok()) return;
    this.play('victory_horn', .8);
    this.setState({ stage: 'spoils' }); this.award();
  }
  async toGate() {
    const run = ++this.runId, ok = () => !this.dead && run === this.runId;
    this.setState({ stage: 'gate', gate: 0, gateSeen: true });
    await this.wait(.9); if (!ok()) return; this.play('boss_seal_burst', .8); this.setState({ gate: 1 });
    await this.wait(.9); if (!ok()) return; this.play('dungeon_gate_close', .8); this.setState({ gate: 2 });
    await this.wait(1.5); if (!ok()) return; this.setState({ gate: 3 });
  }

  // ---------- drawing ----------
  tick = () => {
    if (this.dead) return;
    this.raf = requestAnimationFrame(this.tick);
    if (!this.vis || document.hidden) return;
    const now = this.now(), still = this.still(), a = this.a, dt = Math.min(.05, now - (this.last || now)); this.last = now;
    const k = still ? 1 : 1 - Math.exp(-dt * 5);
    ['eyes', 'eyes2', 'jaw', 'lum', 'deadK'].forEach((n) => { a[n] += (a.to[n] - a[n]) * k; });
    a.front += (a.to.front - a.front) * (still ? 1 : 1 - Math.exp(-dt * (a.to.front > a.front ? 1.4 : 4)));
    a.cam += (a.camTo - a.cam) * (still ? 1 : 1 - Math.exp(-dt * 2.6));
    for (let i = 0; i < 2; i++) this.ptr[i] += ((still ? 0 : this.aim[i]) - this.ptr[i]) * .06;
    const c = a.cam, cs = c * c * (3 - 2 * c), P = { x: P0.x + (P1.x - P0.x) * cs, y: P0.y + (P1.y - P0.y) * cs, w: P0.w + (P1.w - P0.w) * cs, h: P0.h + (P1.h - P0.h) * cs }; this.P = P;
    const ra = now - a.roarAt, roar = still || ra < 0 ? 0 : ss(0, .16, ra) * (1 - ss(a.roarLen, a.roarLen + 1, ra));
    const ha = now - a.hitAt, hit = still || ha < 0 || ha > .4 ? 0 : Math.exp(-ha * 9);
    const fa = now - a.flashAt, flash = still || fa < 0 || fa > .7 ? 0 : a.flashK * Math.exp(-fa * 8);
    const ca = now - a.castAt, cast = still || ca < 0 || ca > 1.1 ? 0 : Math.sin(Math.PI * ca / 1.1);
    const bl = now % 5.3, blink = !still && a.eyes > .9 && bl < .16 ? Math.abs(bl - .08) / .08 : 1;
    if (this.ok) {
      const g = this.g, U = this.U; g.viewport(0, 0, 804, 1748);
      g.uniform1f(U.t, still ? 1 : now % 1000); g.uniform1f(U.eyes, a.eyes * blink); g.uniform1f(U.eyes2, a.eyes2 * (!still && a.eyes2 > .9 && (now + 2.1) % 4.1 < .16 ? 0 : 1)); g.uniform1f(U.hit, hit); g.uniform1f(U.front, a.front);
      g.uniform1f(U.jaw, a.jaw); g.uniform1f(U.lum, a.lum); g.uniform1f(U.flash, flash); g.uniform1f(U.roar, roar); g.uniform1f(U.dead, a.deadK); g.uniform1f(U.spell, cast); g.uniform2f(U.ptr, this.ptr[0], this.ptr[1]); g.uniform4f(U.cam, P.x, P.y, P.w, P.h);
      const b = this.body(now, still, roar, hit, dt); g.uniform4f(U.pose, b[0], b[1], b[2], b[3]); g.uniform4f(U.limb, b[4], b[5], b[6], b[7]);
      g.drawArrays(g.TRIANGLES, 0, 3);
    } else if (this.awakeEl && this.sleepEl) {
      const w = Math.max(a.eyes, a.jaw, Math.min(1, a.front / 1.5)) * (1 - a.deadK), br = 'brightness(' + (.3 + .7 * a.lum + flash * .5).toFixed(3) + ')' + (a.deadK > .01 ? ' grayscale(' + a.deadK.toFixed(2) + ')' : '');
      [this.sleepEl, this.awakeEl].forEach((e) => { e.style.left = P.x.toFixed(1) + 'px'; e.style.top = P.y.toFixed(1) + 'px'; e.style.width = P.w.toFixed(1) + 'px'; e.style.height = P.h.toFixed(1) + 'px'; e.style.filter = br; });
      this.awakeEl.style.opacity = w.toFixed(3);
    }
    if (this.shakeEl) { const sa = now - a.shakeAt, kk = still || sa < 0 || sa > .7 ? roar * 2.5 : a.shakeK * Math.exp(-sa * 5) + roar * 2.5; this.shakeEl.style.transform = kk > .05 ? 'translate(' + (Math.sin(now * 61) * kk).toFixed(1) + 'px,' + (Math.cos(now * 53) * kk).toFixed(1) + 'px) scale(1.02)' : 'none'; }
    if (this.plateEl) {
      const p = a.plate, kx = now - p.kick; let y = 0, sx = still ? 0 : (kx >= 0 && kx < 1.2 ? 2.2 * Math.exp(-kx * 4) * Math.sin(kx * 42) : 0) + roar * 1.6 * Math.sin(now * 47);
      if (p.haulAt) { const hh = still ? 1 : Math.min(1, (now - p.haulAt) / 2.1), e = hh * hh * (3 - 2 * hh); y = -920 * e; sx += hh < 1 ? Math.sin(now * 39) * 1.3 : 0; if (!still && hh > .02 && hh < .9) y += Math.abs(Math.sin(hh * 26)) * 5; }
      this.plateEl.style.transform = 'translate(' + sx.toFixed(2) + 'px,' + y.toFixed(1) + 'px)';
    }
    if (this.worldEl) {
      this.zoom += (a.zoomTo - this.zoom) * (still ? 1 : 1 - Math.exp(-dt * 6.5)); if (Math.abs(a.zoomTo - this.zoom) < .001) this.zoom = a.zoomTo;
      const z = this.zoom, k = 1 + (LOCK.k - 1) * z; this.worldEl.style.transform = z ? 'translate(' + (201 - 201 * k).toFixed(2) + 'px,' + (LOCK.y + (LOCK.near - LOCK.y) * z - LOCK.y * k).toFixed(2) + 'px) scale(' + k.toFixed(4) + ')' : 'none';
    }
    if (this.partyEl && (this.state.stage === 'door' || this.state.stage === 'hand')) this.party(this.partyEl.getContext('2d'), now, still, roar);
    const x = this.fxEl && this.fxEl.getContext('2d'); if (x) this.scene(x, now, still, roar, dt);
  };
  // How he holds himself: head aside and down, its turn, how near; wings, jaw, left paw, right paw.
  body(now, still, roar, hit, dt) {
    const a = this.a, S = Math.sin, q = this.pose || (this.pose = [0, 0, 0, 0, 0, 0, 0, 0]), alive = still ? 0 : Math.min(1, a.eyes) * (1 - a.deadK);
    let w = [0, 0, 0, 0, 0, 0, 0, 0], quick = 5;
    if (still) return w;
    const bump = (t, t0, len) => t > t0 && t < t0 + len ? S(Math.PI * (t - t0) / len) : 0, slow = .25 + .75 * alive, add = (v) => { w = w.map((n, i) => n + (v[i] || 0)); };
    // he is never still: the head hunts from side to side, the wings row, the jaw works
    add([(.03 * S(now * .83) + .014 * S(now * 1.9 + 1)) * slow, (.011 * S(now * 1.31 + .6) + .005 * S(now * 2.7)) * slow, (.075 * S(now * .83 + .5) + .03 * S(now * 1.7 + 2)) * slow, .025 * S(now * 1.05) * slow,
      (.085 * S(now * 1.5) + .03 * S(now * 3.1)) * slow, (.006 + .008 * S(now * 1.7 + 1)) * alive, 0, 0]);
    const door = (this.state.stage === 'door' || this.state.stage === 'hand') && a.partyAt && !a.partyOut;
    if (door) {
      const b = (now - a.partyAt) % 10, look = (x) => (x - 201) / 402 * .19;
      // whoever threw last has his attention; then his jaws, his fire, his paw
      const at = b < 1.2 ? 0 : b < 2.6 ? 84 : b < 3.7 ? 268 : b < 4.7 ? 336 : 0; if (at) add([look(at), .004, -look(at) * 1.6]);
      const bite = bump(b, 3.95, .72); if (bite) { add([.055 * bite, .026 * bite, -.09 * bite, .2 * bite, .16 * bite, b < 4.32 ? .034 : -.012]); quick = 16; }
      const fill = bump(b, 4.35, .7); add([0, -.026 * fill, 0, -.05 * fill, -.3 * fill]);
      if (b > 4.75 && b < 6.7) { w[0] *= .35; w[2] = .05 * S(now * 7); add([0, -.034, 0, -.03, .22 + .05 * S(now * 17), .004]); quick = 10; }
      const up = b > 8.5 && b < 9.25 ? Math.min(1, (b - 8.5) / .5) : 0; if (up) { add([-.03, -.012, .08, .03, -.12, .012, .062 * up]); quick = 9; }
      if (b >= 9.25 && b < 9.5) { add([-.045, .02, .1, .06, .2, .026, -.012]); quick = 26; if (a.slam !== Math.floor((now - a.partyAt) / 10)) { a.slam = Math.floor((now - a.partyAt) / 10); a.slamAt = now; if (!this.state.near) { this.shakeIt(4); this.play('body_thud', .45); } } }
      const right = bump(b, 6.75, .6); add([0, 0, 0, 0, 0, 0, 0, .045 * right]);
    } else if (this.state.stage === 'fight') {
      // at the table his paws drum when he is bored, and he leans over whoever throws
      const i = this.state.turn ? ORDER.indexOf(this.state.turn) : -1; if (i >= 0) add([(i - 1.5) * .026, .006, -(i - 1.5) * .045]);
      const c = now % 7.3; add([0, 0, 0, 0, 0, 0, .03 * bump(c, 1.2, .5) + .02 * bump(c, 1.75, .35), .034 * bump(c, 4.4, .55)]);
      if (a.atk) { w = w.map((n) => n * .3); w[4] += .2 * S(now * 9); }
    }
    add([0, -.02 * hit, (now % 2 > 1 ? 1 : -1) * .07 * hit, -.05 * hit, .12 * hit, .02 * hit]); if (hit > .3) quick = 22;
    add([0, .012 * roar, .03 * S(now * 31) * roar, .1 * roar, .18 * roar, .03 * roar]); if (roar > .2) quick = Math.max(quick, 12);
    const k = 1 - Math.exp(-dt * quick); for (let i = 0; i < 8; i++) q[i] += (w[i] - q[i]) * k; q[5] = Math.max(-.018, Math.min(.02, q[5])); return q;
  }
  // where his mouth is now, on the screen
  maw() { const P = this.P, q = this.pose || [0, 0, 0, 0]; return [P.x + (.502 + q[0] - q[2] * .3) * P.w, P.y + (.575 + q[1] + q[3] * .16) * P.h]; }
  party(x, now, still, roar) {   // the fight behind the grate
    const a = this.a, im = this.im; x.setTransform(2, 0, 0, 2, 0, 0); x.clearRect(0, 0, 402, 874);
    if (!a.partyAt || !im.party) return; const out = a.partyOut ? Math.min(1, (now - a.partyOut) / 1.3) : 0; if (out >= 1) return;
    const b = still ? -1 : (now - a.partyAt) % 10, S = Math.sin, lunge = (k) => { for (const v of VOLLEY) { const q = b - v[2] + .1; if (v[0] === k && q >= 0 && q < .5) return S(Math.PI * q / .5); } return 0; }, up = (k) => VOLLEY.some((v) => v[0] === k && b >= v[1] && b < v[2]);
    const breath = b > 4.7 && b < 6.7, brace = breath ? Math.min(1, (b - 4.7) / .3, (6.7 - b) / .3) : 0;
    if (breath && now - a.roarAt > 5 && !this.state.whole) { a.roarAt = now; a.roarLen = 1.1; this.play('dragon_breath', .3); }
    x.globalAlpha = 1 - out; const g = x.createRadialGradient(201, 0, 40, 201, 0, 230); g.addColorStop(0, 'rgba(5,3,8,.78)'); g.addColorStop(.6, 'rgba(5,3,8,.5)'); g.addColorStop(1, 'rgba(5,3,8,0)'); x.save(); x.translate(0, 570); x.scale(1, .42); x.fillStyle = g; x.fillRect(-30, -230, 462, 460); x.restore();
    const bump = (t0, len) => b > t0 && b < t0 + len ? S(Math.PI * (b - t0) / len) : 0, [mx, my] = this.maw(), mx0 = this.P.x + .502 * this.P.w, my0 = this.P.y + .575 * this.P.h, fire = brace * (.75 + .25 * S(now * 23));
    ['mage', 'warrior', 'rogue', 'tank'].forEach((k, i) => {
      const p = PARTY[k], l = lunge(k), dir = p.l ? -1 : 1, hit = k === 'tank' ? brace > .3 || l > 0 || up(k) : l > 0 || up(k), foot = still ? 0 : now * 1.35 + i * 1.7;
      // each has his own way to stay alive: the Warrior springs back from the jaws, the Assassin from the paw
      const jump = k === 'rogue' ? bump(4.15, .6) : k === 'warrior' ? bump(9.05, .65) : 0, back = k === 'mage' ? bump(4.2, .5) * 10 : 0, walk = still || hit ? 0 : S(foot) * (k === 'tank' ? 3 : 7), step = still || hit ? 0 : Math.abs(S(foot * 2.2)) * 2.4;
      const px = p.x + dir * l * 28 + walk + (k === 'tank' ? S(now * 38) * brace * 1.2 : (182 - p.x) * .3 * brace) + (k === 'rogue' ? 24 : -20) * jump + back, py = p.y - l * 32 - step - jump * 30 + (k === 'tank' ? brace * 4 : 0), go = out * out;
      const gx = px + (px < 201 ? -1 : 1) * go * 190, gy = py + go * 34 - Math.abs(S(out * 14)) * 7 * (out > 0 ? 1 : 0), al = 1 - ss(.55, 1, out);
      x.globalAlpha = al; const sh = x.createRadialGradient(0, 0, 4, 0, 0, 40); sh.addColorStop(0, 'rgba(0,0,0,.8)'); sh.addColorStop(1, 'rgba(0,0,0,0)'); x.save(); x.translate(gx, p.y + go * 34 - 2); x.scale(1 - .3 * jump, .26); x.fillStyle = sh; x.fillRect(-44, -44, 88, 88); x.restore();
      const run = out > 0 ? (px < 201 ? -1 : 1) : dir, br = still ? 0 : S(now * 2.6 + i * 1.3) * .012, tilt = l * .2 * (k === 'tank' || k === 'mage' ? 0 : 1) + (still ? 0 : S(foot) * .03) - jump * .22 + out * .12 - (k === 'tank' ? brace * .05 : 0);
      const put = (im2, o2, add) => { x.save(); x.translate(gx, gy); x.scale(run * (1 - br), 1 + br); x.rotate(tilt); x.globalAlpha = o2 * al; if (add) x.globalCompositeOperation = 'lighter'; x.drawImage(im2, p.c * 408, hit ? 360 : 0, 408, 360, -72, -124.6, 144, 127); x.restore(); };
      put(im.party, 1); if (im.partyLit) put(im.partyLit, still ? .1 : .05 + .5 * fire + .16 * l, true);
    });
    if (brace > 0) {   // his fire splits on the Guardian's shield
      x.save(); x.globalCompositeOperation = 'lighter'; const hw = (y) => 8 + (y - my) * .32, run = 518 - my;
      if (im.fx) for (let n = 0; n < 22; n++) { const u = (now * 1.9 + n * .618) % 1, yy = my + u * run, z = 34 + u * 84; x.globalAlpha = brace * .6 * S(Math.PI * u) * (1 - out); x.drawImage(im.fx, 0, 256, 256, 256, mx + (178 - mx) * u + (((n * 7.13) % 1) * 2 - 1) * hw(yy) - z / 2, yy - z / 2, z, z); }
      for (let r = 0; r < 3; r++) { x.globalAlpha = brace * (.8 - r * .22) * (1 - out); x.strokeStyle = r ? '#8A5BFF' : '#E8F0FF'; x.lineWidth = r ? 5 + r * 3 : 2.2; x.lineCap = 'round'; x.beginPath(); x.arc(176, 564, 84 + r * 3 + S(now * 50 + r) * 1.5, Math.PI * 1.12, Math.PI * 1.88); x.stroke(); }
      this.light(x, 172, 498, 90, 'rgba(120,120,255,1)', brace * .4); x.restore();
    }
    const sl = now - (a.slamAt || -9); if (!still && sl < .7 && im.fx) for (let n = 0; n < 9; n++) { const u = sl / .7, an = Math.PI * (1.08 + n * .105), r = 14 + 58 * (1 - (1 - u) * (1 - u)); x.globalAlpha = (1 - u) * .55 * (1 - out); x.fillStyle = '#6E6259'; x.beginPath(); x.arc(92 + Math.cos(an) * r, 480 + Math.sin(an) * r * .5 + u * u * 26, 3.4 - u * 2, 0, 7); x.fill(); }
    x.globalAlpha = 1;
    VOLLEY.forEach((v, n) => {
      const near = Math.abs(v[4] - 202) < 70, tx = v[4] + (near ? mx - mx0 : 0), ty = v[5] + (near ? my - my0 : 0), p = PARTY[v[0]], q = b; if (q < v[1] || q > v[3] + .6 || !im.dice) return; const col = 'rgba(' + GLOW[v[0]] + ',1)', al = 1 - out;
      if (q < v[3]) {
        const r = Math.min(1, (q - v[1]) / (v[2] - v[1])), f = q < v[2] ? 0 : (q - v[2]) / (v[3] - v[2]), cx = p.hx + (tx - p.hx) * f, cy = p.hy + 18 * (1 - r) + (ty - p.hy) * f - S(Math.PI * f) * 34, sp = r * r * 9 + f * 9, sz = (34 * Math.min(1, r * 3)) * (1 - .3 * f);
        x.save(); x.globalCompositeOperation = 'lighter'; this.light(x, cx, cy, 30 + 26 * r, col, (.3 + .5 * r) * al); x.restore(); this.die(x, ROW[v[0]], cx, cy, sz, .6 + sp, n + sp * 1.3, .2, al, 0);
      } else if (im.fx) {
        const u = (q - v[3]) / .6, z = 40 + 74 * (1 - (1 - u) * (1 - u)); x.save(); x.globalAlpha = (1 - u * u) * al; x.drawImage(im.fx, (v[0] === 'mage' ? 1 : 0) * 256, 0, 256, 256, tx - z / 2, ty - z / 2, z, z); x.globalCompositeOperation = 'lighter'; this.light(x, tx, ty, 54, col, .8 * (1 - u)); x.restore(); if (u < .1) a.hitAt = now;
      }
    });
    x.globalAlpha = 1;
  }
  bone(x, i, cx, cy, sc, rot) { const b = BONES[i], bw = b.bb[2] - b.bb[0], bh = b.bb[3] - b.bb[1]; x.save(); x.translate(cx, cy); x.rotate(rot); x.shadowColor = 'rgba(120,170,255,.9)'; x.shadowBlur = 16; x.drawImage(this.im.hand, 300 * (i + 1) + b.bb[0], b.bb[1], bw, bh, -bw * sc / 2, -bh * sc / 2, bw * sc, bh * sc); x.restore(); }
  scene(x, now, still, roar, dt) {
    const a = this.a, st = this.state.stage, table = st !== 'door' && st !== 'gate' && st !== 'hand';
    x.setTransform(2, 0, 0, 2, 0, 0); x.clearRect(0, 0, 402, 874);
    if (st === 'gate') return;
    this.motes(x, now, roar, still, dt);
    if (st === 'door' && !this.state.near && !this.state.opening) { x.save(); x.globalCompositeOperation = 'lighter'; this.light(x, 197, 752, 96, 'rgba(110,160,255,1)', still ? .3 : .24 + .16 * Math.sin(now * 3)); x.restore(); }
    const full = .375 * LOCK.k;
    if (a.fly && this.im.hand) { const f = a.fly, p = f.dur ? Math.min(1, (now - f.t0) / f.dur) : 1, e = 1 - (1 - p) * (1 - p); this.bone(x, f.i, f.from[0] + (f.to[0] - f.from[0]) * e, f.from[1] + (f.to[1] - f.from[1]) * e - Math.sin(Math.PI * p) * (f.held ? 0 : 60), f.held ? full : .6 + (full - .6) * e, f.held ? 0 : (1 - e) * 1.2); }
    if (this.held && this.held.on && this.im.hand) {
      const h = this.held, b = BONES[h.i], t = lockAt((b.bb[0] + b.bb[2]) / 2, (b.bb[1] + b.bb[3]) / 2), near = Math.hypot(h.x - t[0], h.y - 24 - t[1]) < 64;
      x.save(); x.globalCompositeOperation = 'lighter'; this.light(x, t[0], t[1], near ? 70 : 52, 'rgba(120,170,255,1)', near ? .7 : .34 + .14 * Math.sin(now * 6)); x.restore(); this.bone(x, h.i, h.x, h.y - 24, full, 0);
    }
    if (!table) { this.effects(x, now, still); return; }
    const tv = still ? 1 : ss(.55, 1, a.cam);   // the table comes up as the view sinks to it
    if (tv <= 0) return;
    const v = st === 'fight' ? this.v : null, ready = v ? v.ready : false, charge = v ? v.bone / R.BONE_NEED : 0;
    if (v) { x.globalAlpha = tv; this.rune(x, now, still); }
    // the Bone's charge: eight sparks on the rim of the Hand's hollow
    for (let i = 0; i < 8 && v; i++) {
      const an = Math.PI * (1.1 + i * .8 / 7), p = proj(172.3 + 41 * Math.cos(an), 113.5 + 41 * Math.sin(an)), on = ready || i < v.bone;
      if (on) { x.save(); x.globalCompositeOperation = 'lighter'; x.globalAlpha = tv; this.light(x, p[0], p[1], 9, 'rgba(120,170,255,1)', .8); x.restore(); }
      x.globalAlpha = tv; x.fillStyle = on ? '#E6F0FF' : 'rgba(8,10,22,.9)'; x.beginPath(); x.arc(p[0], p[1], on ? 2.6 : 2.3, 0, 7); x.fill();
      if (!on) { x.strokeStyle = 'rgba(170,180,220,.5)'; x.lineWidth = 1; x.stroke(); }
    }
    // dice, far ones first
    const dice = a.dice.slice().sort((p, q) => p.y1 - q.y1);
    for (const d of dice) {
      const p = this.diePos(d, now), o = ORI[d.face], w = (1 - p[3]) * d.spin, kx = d.kickAt ? now - d.kickAt : 9, ox = !still && kx < .4 ? Math.sin(kx * 50) * 4 * (1 - kx / .4) : 0, rest = w < .05;
      let al = 1, glow = d.glow;
      if (d.home) glow = ready ? '150,190,255' : null;
      if (d.id === 'cover' && v && v.d.open && !d.dim) al = still ? .6 : .55 + .35 * Math.sin(now * 14);
      if (rest && d.dim) al = .38; if (rest && d.hidden) al = .22;
      x.globalAlpha = tv * .5; x.fillStyle = '#000'; x.beginPath(); x.ellipse(p[0], d.y1 + d.s1 * .56, p[2] * .5, p[2] * .15, 0, 0, 7); x.fill();
      x.globalAlpha = tv;
      if (glow && !d.dim) { x.save(); x.globalCompositeOperation = 'lighter'; this.light(x, p[0], p[1], p[2] * (d.home && !still ? 1.5 + .25 * Math.sin(now * 4) : 1.45), 'rgba(' + glow + ',1)', d.glowA || .6); x.restore(); }
      this.die(x, d.row, p[0] + ox, p[1], p[2], o[0] + w * 6.3 * d.sx, o[1] + w * 5.1 * d.sy, w * 2.2, tv * al, .3 * (1 - Math.min(1, w * 3)));
      if (rest && d.hidden) this.txt(x, '?', p[0], p[1] + 1, p[2] * .72, '#D9A6FF', tv);
      if (rest && d.miss) { x.globalAlpha = tv * .95; this.cross(x, p[0], p[1], p[2] * .26); }
      if (rest && d.tag) this.txt(x, d.tag, p[0], d.id.charAt(1) === '_' ? p[1] + p[2] * .6 : p[1] - p[2] * .74, d.tag.length > 4 ? 11 : 14, d.tag.length > 4 ? '#FF9C8C' : '#FFD75E', tv, OSW);
    }
    x.globalAlpha = 1;
    // the four
    if (this.im.figs) ORDER.forEach((k, i) => this.fig(x, k, i, now, still, tv));
    if (still) a.atk = null; else this.drawAttack(x, now);
    this.effects(x, now, still);
  }
  effects(x, now, still) {
    const a = this.a;
    a.fx = a.fx.filter((f) => {
      const p = still ? 1 : (now - f.t0) / f.dur; if (p >= 1) return false; if (p < 0) return true;
      if (f.k === 'img' && this.im.fx) { const sz = f.s0 + (f.s1 - f.s0) * (1 - (1 - p) * (1 - p)); x.save(); x.translate(f.x, f.y); x.rotate(f.rot); x.globalAlpha = 1 - p * p; if (f.add) x.globalCompositeOperation = 'lighter'; x.drawImage(this.im.fx, (f.cell % FXC) * 256, (f.cell >> 3) * 256, 256, 256, -sz / 2, -sz / 2, sz, sz); x.restore(); }
      else if (f.k === 'txt') this.txt(x, f.s, f.x, f.y - p * 18, f.size * (p < .12 ? .6 + p / .12 * .4 : 1), f.col, p > .7 ? 1 - (p - .7) / .3 : 1, f.font);
      else if (f.k === 'dome' && this.im.fx) { const al = Math.sin(Math.PI * Math.min(1, p * 1.04)), w = 418, hg = 178 * (.9 + .1 * al); x.save(); x.globalAlpha = .6 * al; x.drawImage(this.im.fx, 0, 512, 256, 256, 201 - w / 2, FEET + 14 - hg, w, hg); x.globalCompositeOperation = 'lighter'; this.light(x, 201, FEET - 60, 210, 'rgba(90,200,255,1)', .22); x.restore(); }
      else if (f.k === 'goo' && this.im.fx) { const al = p > .85 ? (1 - p) / .15 : Math.min(1, p * 14), gx = HXF[f.i]; x.save(); x.globalAlpha = .95 * al; x.drawImage(this.im.fx, 5 * 256, 256, 256, 256, gx - 28, FEET - 64, 56, 56); for (let m = 0; m < 2; m++) { x.save(); x.translate(gx + (m ? 20 : -22), FEET - 2 + m * 3); x.scale((m ? -1 : 1) * (1 + .16 * Math.sin(now * 13 + m * 2)), 1); x.drawImage(this.im.fx, 5 * 256, 512, 256, 256, -22, -22, 44, 44); x.restore(); } x.restore(); }
      return true;
    });
    x.globalAlpha = 1; x.globalCompositeOperation = 'source-over';
  }
  cross(x, cx, cy, r) { x.save(); x.strokeStyle = '#FF9C8C'; x.lineWidth = Math.max(2, r * .34); x.lineCap = 'round'; x.beginPath(); x.moveTo(cx - r, cy - r); x.lineTo(cx + r, cy + r); x.moveTo(cx + r, cy - r); x.lineTo(cx - r, cy + r); x.stroke(); x.restore(); }
  fig(x, k, i, now, still, tv) {
    const h = this.a.h[k], cw = 208, ch = 288, S = .31, e = (still ? (h.in < 1e8 ? 1 : 0) : ss(0, 1, (now - h.in) / .45)) * tv; if (e <= 0) return;
    const hop = !still && now < h.strikeUntil ? Math.sin(Math.PI * Math.min(1, Math.max(0, 1 - (h.strikeUntil - now) / .35))) : 0;
    const kq = still ? 9 : (now - h.knockAt) / .8, kn = kq >= 0 && kq < 1 ? Math.pow(Math.sin(Math.PI * kq), .7) : 0, jq = still ? 9 : (now - h.jumpAt) / .42, jm = jq >= 0 && jq < 1 ? Math.sin(Math.PI * jq) : 0;   // swept by the tail, or over it
    const fx = HXF[i], y = FEET - (1 - e) * 46 - (h.active && !h.down ? 5 : 0) - hop * 12 - jm * 28 - kn * 10;
    const sheet = h.down || h.dark ? this.im.figsDark : h.dim ? this.im.figsDim : this.im.figs;
    x.globalAlpha = .55 * e; x.fillStyle = '#000'; x.beginPath(); x.ellipse(fx, FEET - 2, 30, 7, 0, 0, 7); x.fill(); x.globalAlpha = 1;
    if (h.active && !h.down) { x.save(); x.globalCompositeOperation = 'lighter'; x.translate(fx, FEET - 4); x.scale(1, .32); this.light(x, 0, 0, 56, 'rgba(' + GLOW[k] + ',1)', .6 + (still ? 0 : .2 * Math.sin(now * 5))); x.restore(); }
    x.save(); x.translate(fx, y); x.globalAlpha = e;
    if (h.down) { x.translate(10, -8); x.rotate(1.36); } else if (kn > 0) { x.translate(-8 * kn, 0); x.rotate(-1.2 * kn); }
    x.drawImage(sheet, i * cw, 0, cw, ch, -cw * S / 2, -ch * S + 5, cw * S, ch * S);
    const hu = now - h.hurtAt; if (!still && hu >= 0 && hu < .3 && !h.down) { x.globalCompositeOperation = 'lighter'; x.globalAlpha = (1 - hu / .3) * .7; x.drawImage(this.im.figs, i * cw, 0, cw, ch, -cw * S / 2, -ch * S + 5, cw * S, ch * S); }
    x.restore();
  }
  rune(x, now, still) {   // where the Warlock read him, the rune burns on his scales
    const v = this.v; if (!v.read || !this.im.fx) return;
    const p = ZS[v.read], q = still ? 1 : ss(0, 1, (now - this.a.readAt) / .3), rz = (v.read === 'legs' ? 58 : 76) * (.7 + .3 * q) + (still ? 0 : 4 * Math.sin(now * 5));
    x.save(); x.globalCompositeOperation = 'lighter'; x.globalAlpha *= .9 * q; x.drawImage(this.im.fx, 6 * 256, 0, 256, 256, p[0] - rz / 2, p[1] - rz / 2, rz, rz); x.restore();
  }
  light(x, px, py, R0, col, al) { if (al <= 0) return; const g = x.createRadialGradient(px, py, 0, px, py, R0); g.addColorStop(0, col); g.addColorStop(1, 'rgba(0,0,0,0)'); const o = x.globalAlpha; x.globalAlpha = o * al; x.fillStyle = g; x.fillRect(px - R0, py - R0, R0 * 2, R0 * 2); x.globalAlpha = o; }
  txt(x, s, px, py, size, col, alpha, font) { x.save(); x.globalAlpha = Math.max(0, alpha); x.font = '400 ' + size.toFixed(1) + 'px ' + (font || 'Pirata, serif'); x.textAlign = 'center'; x.textBaseline = 'middle'; x.lineJoin = 'round'; x.lineWidth = Math.max(3, size * .18); x.strokeStyle = 'rgba(10,6,14,.92)'; x.strokeText(s, px, py); x.fillStyle = col; x.fillText(s, px, py); x.restore(); }
  die(x, row, cx, cy, size, ax, ay, az, alpha, tilt) {
    if (size < 2 || !this.im.dice) return; const s = size / 2, C = Math.cos, S = Math.sin, ct = C(tilt || 0), st = S(tilt || 0);
    const Rr = ([p, b, d]) => { let y = b * C(ax) - d * S(ax), z = b * S(ax) + d * C(ax), u = p * C(ay) + z * S(ay); z = z * C(ay) - p * S(ay); const X = u * C(az) - y * S(az), Y = u * S(az) + y * C(az); return [X, Y * ct - z * st, Y * st + z * ct]; };
    CUBE.forEach((f, i) => {
      const n = Rr(f[0]); if (n[2] <= .02) return; const u = Rr(f[1]), v = Rr(f[2]);
      x.save(); x.globalAlpha = alpha;
      x.transform(u[0] * s / 64, u[1] * s / 64, v[0] * s / 64, v[1] * s / 64, cx + (n[0] - u[0] - v[0]) * s, cy + (n[1] - u[1] - v[1]) * s);
      x.drawImage(this.im.dice, i * 128, row * 128, 128, 128, 0, 0, 128, 128);
      const L = Math.max(0, -.45 * n[0] - .65 * n[1] + .62 * n[2]); x.globalAlpha = alpha * Math.max(0, .5 - L * .72); x.fillStyle = '#07040c'; x.fillRect(0, 0, 128, 128); x.restore();
    });
  }
  motes(x, now, roar, still, dt) {
    if (still) return; const S = this.sparks, Rn = Math.random, awake = this.a.jaw > .5 && this.a.deadK < .5 && this.zoom < .3, P = this.P || P0, mx = P.x + .502 * P.w, my = P.y + .562 * P.h;
    if (S.length < 40 && Rn() < .4) S.push({ x: Rn() * 402, y: -8, vx: -8 + Rn() * 16, vy: 14 + Rn() * 22, r: .8 + Rn() * 1.8, l: 0, m: 9 + Rn() * 9, k: 0, a: Rn() * 6 });
    if (awake) for (let i = 0; i < (roar > .3 ? 3 : Rn() < .25 ? 1 : 0); i++) { const an = (Rn() - .5) * 2.3, v = roar > .3 ? 160 + Rn() * 520 : 14 + Rn() * 26; S.push({ x: mx + Math.sin(an) * 34, y: my + (roar > .3 ? 1 : -1) * Math.cos(an) * 28, vx: Math.sin(an) * v, vy: (roar > .3 ? 1 : -1) * Math.cos(an) * v, r: 1 + Rn() * 2.2, l: 0, m: .4 + Rn() * 1.1, k: 1, a: 0 }); }
    this.sparks = S.filter((p) => {
      p.l += dt; if (p.l > p.m || p.y > 890) return false; p.x += (p.vx + (p.k ? 0 : 10 * Math.sin(p.a + p.l))) * dt; p.y += p.vy * dt; if (p.k) { p.vx *= .97; p.vy = p.vy * .97 - 22 * dt; }
      const f = p.k ? (1 - p.l / p.m) * Math.min(1, p.l * 7) : Math.min(1, p.l) * .45;
      if (p.k) { const v = Math.hypot(p.vx, p.vy), nn = Math.max(3, v * .04) / (v || 1); x.globalCompositeOperation = 'lighter'; x.lineCap = 'round'; x.globalAlpha = f * .3; x.strokeStyle = '#8A2BE2'; x.lineWidth = p.r * 3; x.beginPath(); x.moveTo(p.x, p.y); x.lineTo(p.x - p.vx * nn, p.y - p.vy * nn); x.stroke(); x.globalAlpha = f * .9; x.strokeStyle = '#E3BBFF'; x.lineWidth = p.r * .7; x.stroke(); x.globalCompositeOperation = 'source-over'; return true; }
      x.globalAlpha = f; x.fillStyle = '#B8AD9C'; x.beginPath(); x.arc(p.x, p.y, p.r, 0, 7); x.fill(); return true;
    }); x.globalAlpha = 1;
  }

  // ---------- what the markup reads ----------
  seatOf(k, mine, st) {
    const free = st === 'circle' && !HX.server;   // on trial any seat can be tried
    if (mine) return { who: 'You', whoCol: '#FFD75E', kind: '', kindCol: '#FFD75E', tapV: 'hidden', plus: 0, seatAlt: 'Your seat' };
    return { who: SHADE[k], whoCol: '#E4DFD0', kind: st === 'circle' ? 'Shade' : '', kindCol: '#C3B2F2', tapV: free ? 'visible' : 'hidden', plus: 0, seatAlt: NAME[k] + ': ' + SHADE[k] };
  }
  seatRows(k) {
    const name = 'class' + ORDER.indexOf(k), r = K[name], z = spr(name, 32), h = r[3] * 32 / r[2];
    return [{ iw: 32, ih: h, il: 7, it: 23 - h / 2, bs: z.bs, bp: z.bp, o: 1, name: 'You', col: '#FFD75E', note: CRAFT[k], can: true, word: 'Sit', alt: 'Sit here yourself', go: () => this.sit(k) }];
  }
  renderVals() {
    const s = this.state, v = this.v, st = s.stage, you = s.you, n = Object.keys(s.set).length, fight = st === 'fight' && !!v, me = fight ? v.heroes[you] : null, roll = this.s && this.s.heroes[you].roll;
    const title = { door: "The Dragon's Lair", hand: "The Dragon's Lair", circle: 'The Circle of Four', fight: 'Skargath', spoils: '', gate: '' }[st];
    const fingers = BONES.map((b, i) => ({ bp: (-(i + 1) * 112.5) + 'px 0', on: (st === 'hand' ? i >= WINS - s.left && i !== s.burnt : s.set[b.k]) ? 1 : 0 }));
    const pouch = BONES.map((b, i) => { const bw = b.bb[2] - b.bb[0], bh = b.bb[3] - b.bb[1], f = Math.min(38 / bw, 46 / bh), have = this.have(i), gone = !!s.set[b.k] || s.lifted === b.k;
      return { put: () => this.put(b), label: gone ? b.name + ', set in the stone' : have ? 'Set the ' + b.name.toLowerCase() + ' in the stone' : b.name + ', not found yet', slot: kp(have && !gone ? 'slotLegend' : 'slotEmpty'), w: bw * f, h: bh * f, l: 31 - bw * f / 2, t: 33 - bh * f / 2, bs: (2100 * f) + 'px ' + (399 * f) + 'px', bp: (-(300 * (i + 1) + b.bb[0]) * f) + 'px ' + (-b.bb[1] * f) + 'px', show: have && !gone ? 1 : 0, lock: have ? 0 : 1 }; });
    const plates = ORDER.map((k, i) => {
      const h = v ? v.heroes[k] : null, mine = k === you;
      return { left: Math.round(HXF[i] - 47), name: NAME[k], col: mine ? '#FFD75E' : '#E4DFD0', o: h && h.down ? .5 : 1, ...this.seatOf(k, mine, st),
        hp: h ? (h.down ? 'Down' : h.hp + (h.ward > 0 ? ' +' + h.ward : '')) : '', hpw: h ? Math.round(70 * h.hp / h.max) : 70,
        focus: [0, 1, 2, 3, 4].map((i2) => kp(h && i2 < h.focus ? 'focus' : 'focusEmpty')), open: () => { if (!s.entering) this.setState({ seat: k }); } };
    });
    const d = v ? v.d : null, mageUp = v ? !v.heroes.mage.down : true, ph = v ? v.phase : 1;
    const hisDice = fight && d ? d.omen.map((o, j) => ({ x: j ? 276 : 220, name: mageUp ? FNAME[FORM[o.type][o.zone]] : 'Unread', zone: mageUp ? o.zone : '?' })) : [];
    const acted = me ? me.acted : false, canR = me && !acted && me.focus >= R.REROLL, canS = me && !acted && me.focus >= R.SET, bone = !!(roll && roll.bone);
    const myRow = bone ? R_BONE : ROW[you], pickA = (bone ? [['hand', 0], ['head', 2], ['chest', 3], ['legs', 5]] : [['head', 0], ['chest', 2], ['legs', 4]]).map(([z, f]) => ({ bp: dtp(myRow, f), alt: 'Strike: ' + (z === 'hand' ? 'the Hand' : DN[z]), go: () => this.reply({ type: 'set', die: 'a', face: f }) }));
    const pickG = [['head', 0], ['chest', 2], ['legs', 4]].map(([z, f]) => ({ bp: dtp(ROW[you] + 1, f), alt: 'Guard: ' + z, go: () => this.reply({ type: 'set', die: 'g', face: f }) }));
    const ui = fight ? s.ui : 'none', loot = GEAR[s.loot], li = spr('hide' + s.loot, 84), own = Object.fromEntries(s.got.map((i) => [i, 1]));
    const setRow = [0, 1, 2, 3, 4, WEAPON[you]].map((i) => { const z = spr('hide' + i, 34); return { frame: kp(own[i] ? 'slotSm' : 'slotSmEmpty'), bs: z.bs, bp: z.bp, o: own[i] ? 1 : .32, f: own[i] ? 'none' : 'grayscale(1) brightness(.7)' }; });
    const seatK = s.seat, rows = seatK ? this.seatRows(seatK) : [];
    const pip = (on) => spr(on ? 'focus' : 'focusEmpty', 13), hl = s.left, burnt = WINS - hl;
    const g = s.gate, table = st === 'circle' || st === 'fight' || st === 'spoils';
    return {
      rootRef: this.rootRef, glRef: this.glRef, fxRef: this.fxRef, plateRef: this.plateRef, shakeRef: this.shakeRef, sleepRef: this.sleepRef, awakeRef: this.awakeRef,
      glV: s.live ? 'visible' : 'hidden', title, backV: s.opening || s.burning || st === 'spoils' || st === 'gate' ? 'hidden' : 'visible', headV: st === 'gate' ? 'hidden' : 'visible',
      back: () => this.back(), openInfo: () => { this.setState({ info: true }); }, closeInfo: () => this.setState({ info: false }), info: s.info, infoDoor: s.info && (st === 'door' || st === 'hand'), infoFight: s.info && st !== 'door' && st !== 'hand',
      isDoor: st === 'door' && s.near && !s.opening, isFar: st === 'door' && !s.near && !s.opening, lookIn: () => this.look(true), lockSays: HX.server && !HX.server.unlocked ? 'He waits for level ' + HX.server.level : n ? n + ' of 5 bones in the lock' : 'The lock wants a hand', lowO: (st === 'door' || st === 'hand') && !s.hauled ? 0 : 1, trayO: (st === 'door' || st === 'hand') && s.near ? 1 : 0, worldRef: this.worldRef, partyRef: this.partyRef, plateV: st === 'door' || st === 'hand' ? 'visible' : 'hidden', hint: s.hint,
      palmO: st === 'hand' && (!hl || s.burnt === 5) ? 0 : 1, fingT: st === 'hand' ? '.8s' : '.2s',
      isHand: st === 'hand' && !s.opening, pips: [0, 1, 2, 3, 4, 5].map((i) => pip(i < hl)), pipsAlt: hl + ' of 6 wins left in the hand', handTitle: hl ? COUNT[hl] + (hl === 1 ? ' win left' : ' wins left') : 'The hand is ash',
      handLine: s.burning ? 'He is dead under the mound, and growing. The hand pays for it.' : !hl ? ASH[5] + ' The way is shut until somebody brings another.' : burnt ? ASH[burnt - 1] + (hl === 1 ? ' One more, and the palm goes too.' : ' A defeat burns nothing.') : 'Each win burns a piece of it. A defeat burns nothing.',
      handGo: !s.burning, handWord: hl ? 'Raise the grate' : 'Find another hand', handNext: () => this.handNext(),
      hasSeat: !!seatK, seatTitle: seatK ? 'Seat of the ' + NAME[seatK] : '', seatRows: rows, seatTop: 300, closeSeat: () => this.setState({ seat: null }),
      entering: s.entering, enterWord: s.entering ? 'They sit down' : 'Enter with shades', enterLine: 'They throw left to right, each into a column of his table. Then he answers.',
      isCut: !!s.cut, cutTitle: s.cut ? s.cut.title : '', cutLine: s.cut ? s.cut.line : '', cutWord: s.cut ? s.cut.word : '', cutGo: () => s.cut && s.cut.go(),
      setN: s.got.length, spoilsNext: () => { if (s.gateSeen) this.go('hand', null, { burn: true }); else this.toGate(); }, spoilsWord: s.gateSeen ? 'Back to the door' : 'What was behind him', spoilsSize: s.gateSeen ? 19 : 17, toHand: () => { this.go('hand', null, { burn: true }); }, fingers, pouch,
      palmTone: s.whole ? 'none' : 'grayscale(1) brightness(.62)', handGlow: s.whole && !(st === 'hand' && !hl) ? 'drop-shadow(0 0 10px rgba(120,170,255,.95))' : 'none', handAlt: n === 5 ? 'The whole hand, set in the stone' : 'A stone palm, ' + n + ' of five fingers set', boneO: s.whole && !(st === 'hand' && (!hl || s.burnt === 5)) ? 1 : 0, boneT: s.whole ? 'scale(1) rotate(-8deg)' : 'scale(.3) rotate(40deg)',
      boardSrc: BOARD, tableO: table ? 1 : 0, tableV: table ? 'visible' : 'hidden', matGlow: fight && !(this.s && this.s.over === 'win') ? [0, .12, .45, .8][ph] : .12, matTint: ph === 3 ? 'rgba(190,70,255,.6)' : 'rgba(110,120,255,.55)',
      hisDice, hisO: fight ? 1 : 0, coverName: ph === 3 ? 'Maw' : 'Scale', coverZone: d && d.cover ? (d.cover === 'maw' ? (d.maw ? 'opened' : 'shut') : DN[d.cover]) : '', lockII: (fight && d && d.omen.length > 1) ? 0 : .6,
      isCircle: st === 'circle', showPlates: st === 'circle' || fight, inFight: fight, inCircle: st === 'circle',
      plates, craftName: NAME[you], craftLine: CRAFT[you],
      enter: () => this.enter(),
      isFight: fight, bossW: d ? Math.max(0, Math.round(192 * d.hp / d.max)) : 192,  bossFill: kp(d && d.hp <= d.max * R.P3 ? 'hpLow' : 'hpBlood'), bossFrame: kp(ph === 3 ? 'hpBossRage' : 'hpBoss'), bossHp: d ? Math.max(0, d.hp) + ' / ' + d.max : '', bossAlt: d ? 'Skargath: ' + Math.max(0, d.hp) + ' of ' + d.max : 'Skargath',
      phaseName: v ? 'Stage ' + ROMAN[ph] + ' of III · ' + STAGE[ph] : '',
      news: s.news, newsO: s.news ? 1 : 0,
      uiThrow: ui === 'throw', uiThrowBone: ui === 'throwBone', uiDecide: ui === 'decide' && !s.pick, uiPick: ui === 'decide' && s.pick, uiWait: ui === 'wait' && !s.lost,
      doThrow: () => { this.reply('throw'); }, doBone: () => { this.reply('bone'); }, doStrike: () => this.reply({ type: 'strike' }),
      rerollA: () => this.reply({ type: 'reroll', die: 'a' }), rerollG: () => this.reply({ type: 'reroll', die: 'g' }), openPick: () => this.setState({ pick: true }), closePick: () => this.setState({ pick: false }),
      noReroll: !canR, noSet: !canS, plReroll: kp(canR ? 'pl_smoke_186x44' : 'pl_disabled_186x44'), inkReroll: canR ? '#E4DFD0' : '#26262E', plSet: kp(canS ? 'pl_smoke_186x44' : 'pl_disabled_186x44'), inkSet: canS ? '#E4DFD0' : '#26262E', fcR: canR ? 1 : .5, fcS: canS ? 1 : .5,
      strikeWord: bone ? 'Throw it' : 'Strike', rerollAWord: bone ? 'Reroll the Bone' : 'Reroll strike', pickA, pickG,
      waitLine: fight && s.turn && s.turn !== you ? 'The circle turns. Your throw is ' + ['first', 'second', 'third', 'last'][ORDER.indexOf(you)] + '.' : '',
      hasBanner: !!s.banner, banner: s.banner || { title: '', sub: '' }, banAnim: s.bannerN % 2 ? 'banA' : 'banB',
      isLost: !!s.lost, lostTitle: s.lost === 'fed' ? 'He has eaten enough' : 'The circle is broken', lostLine: s.lost === 'fed' ? 'Fourteen circles. He is fed, and he lies back down. The hand is untouched: only a win burns it.' : 'All four are down. He goes back to sleep on what is left of you. The hand is untouched: only a win burns it.', again: () => this.go('circle'),
      isSpoils: st === 'spoils', lootName: loot.name, lootLine: loot.line, lootBs: li.bs, lootBp: li.bp, setRow,
      isGate: st === 'gate', doorLT: g >= 2 ? 'perspective(700px) rotateY(-104deg)' : 'none', doorRT: g >= 2 ? 'perspective(700px) rotateY(104deg)' : 'none', sealPos: kp(g >= 1 ? 'sealBroken' : 'sealLocked'), sealO: g >= 2 ? 0 : 1, sealT: g >= 2 ? 'translateY(60px) scale(.8) rotate(14deg)' : g === 1 ? 'scale(1.08)' : 'none', gateText: g >= 3
    };
  }
}
