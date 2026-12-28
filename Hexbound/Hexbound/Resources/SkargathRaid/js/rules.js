// The fight with Skargath, as the page draws it. The server decides it from the
// same dice: backend/src/lib/game/skargath/rules.ts must say the same, and
// backend/tests/lib/skargath-rules.test.ts plays both against each other.
const ZONES = ['head', 'chest', 'legs'];
const FACE = ['head', 'head', 'chest', 'chest', 'legs', 'legs'];
const MAWFACE = ['maw', 'maw', 'head', 'chest', 'legs', 'legs'];
const BONEFACE = ['hand', 'hand', 'head', 'chest', 'chest', 'legs'];
const MULT = { head: 1.6, chest: 1, legs: 0.9 };
const ORDER = ['mage', 'tank', 'warrior', 'rogue'];
const CLS = {
  mage: { name: 'Warlock', hp: 120, ward: 40, hit: 36 },
  tank: { name: 'Guardian', hp: 210, ward: 0, hit: 26 },
  warrior: { name: 'Warrior', hp: 160, ward: 0, hit: 40 },
  rogue: { name: 'Assassin', hp: 130, ward: 0, hit: 32 }
};
const R = {
  HP: 2300, BREATH: 28, BITE: 50, SECOND: 0.6, P2: 0.6, P3: 0.25,
  HUNGER_FROM: 8, HUNGER_STEP: 0.15, LAST: 14,
  FOCUS0: 2, FOCUS_MAX: 5, REROLL: 2, SET: 4,
  CHAIN: 0.2, READ: 1.5, BURN: 0.5, AMBUSH: 1.6,
  BONE_NEED: 8, BONE_MULT: 2.5, TEAR: 0.12
};
const PIECE = { head: 'helmet', chest: 'chest', legs: 'boots' };
// What his answer looks like: Wrath (all four) and Hunger (one seat), by the face.
const FORM = { breath: { head: 'breath', chest: 'runes', legs: 'tail' }, bite: { head: 'bite', chest: 'claws', legs: 'bile' } };

function newFight(rnd) {
  const heroes = {};
  ORDER.forEach((k) => { const c = CLS[k]; heroes[k] = { k, hp: c.hp, max: c.hp, ward: c.ward, focus: R.FOCUS0, down: false, guard: null, off: false, acted: false, roll: null }; });
  const s = { circle: 0, phase: 1, d: { hp: R.HP, max: R.HP, cover: null, broken: false, open: false, maw: false, held: false, omen: [] }, heroes, chain: 0, read: null, bone: 0, tears: [], over: null, rnd };
  return s;
}
const alive = (s) => ORDER.filter((k) => !s.heroes[k].down);
const phaseOf = (s) => (s.d.hp <= s.d.max * R.P3 ? 3 : s.d.hp <= s.d.max * R.P2 ? 2 : 1);
const pick = (s, a) => a[Math.floor(s.rnd() * a.length)];
const hunger = (s) => 1 + Math.max(0, s.circle - R.HUNGER_FROM + 1) * R.HUNGER_STEP;
const boneReady = (s) => s.bone >= R.BONE_NEED || (s.phase === 3 && s.d.hp <= 1);

// 0. Skargath stirs: what he covers and how he will answer.
function beginCircle(s) {
  s.circle++; s.phase = phaseOf(s); s.chain = 0; s.read = null;
  const d = s.d; d.broken = false; d.open = false; d.maw = false; d.held = false;
  d.cover = s.phase === 3 ? pick(s, MAWFACE) : pick(s, FACE);
  const first = s.phase === 1 ? (s.circle % 2 ? 'breath' : 'bite') : 'breath';
  d.omen = [{ type: first, zone: pick(s, FACE), share: 1 }];
  if (s.phase >= 2) d.omen.push({ type: 'bite', zone: pick(s, FACE), share: R.SECOND });
  ORDER.forEach((k) => { const h = s.heroes[k]; h.guard = null; h.acted = false; h.roll = null; });
  return s;
}

// 1. A hero throws: strike die + guard die, or Hexar's Bone in place of the strike die.
function throwDice(s, k, bone) {
  const h = s.heroes[k];
  h.roll = { a: Math.floor(s.rnd() * 6), g: Math.floor(s.rnd() * 6), bone: !!bone };
  return h.roll;
}
const strikeFace = (r) => (r.bone ? BONEFACE[r.a] : FACE[r.a]);
function canAct(s, k, cost) { const h = s.heroes[k]; return !h.acted && h.focus >= cost; }
function reroll(s, k, die) { const h = s.heroes[k]; if (!canAct(s, k, R.REROLL)) return false; h.focus -= R.REROLL; h.acted = true; h.roll[die] = Math.floor(s.rnd() * 6); return true; }
function setFace(s, k, die, face) { const h = s.heroes[k]; if (!canAct(s, k, R.SET)) return false; h.focus -= R.SET; h.acted = true; h.roll[die] = face; return true; }
// The first die index that shows the wanted zone (or 'hand').
function faceFor(r, die, want) { const t = die === 'a' && r.bone ? BONEFACE : FACE; return t.indexOf(want); }

// Would this strike be caught, as things stand?
function caught(s, k, zone) {
  const d = s.d;
  if (k === 'rogue') return false;
  if (d.cover === 'maw') return !d.maw;
  return zone === d.cover && !d.broken && !d.open;
}

function hurt(s, dmg, canKill) {
  const d = s.d; let v = Math.round(dmg);
  if (d.hp - v <= 0 && !canKill) v = d.hp - 1;
  d.hp = Math.max(0, d.hp - v); return v;
}

// 2. The throw lands on him.
function resolveStrike(s, k) {
  const h = s.heroes[k], d = s.d, r = h.roll, c = CLS[k], out = { k, landed: false, dmg: 0, zone: null, notes: [] };
  h.guard = h.off ? null : FACE[r.g];
  const face = strikeFace(r);
  if (r.bone) {
    s.bone = 0;
    if (face === 'hand') {
      d.held = true; d.maw = true; d.broken = true;
      const zone = d.cover === 'maw' ? 'head' : pick(s, ZONES);
      out.hand = true; out.landed = true; out.zone = zone; out.piece = PIECE[zone];
      out.dmg = hurt(s, d.max * R.TEAR * (1 + R.CHAIN * s.chain), true);
      s.tears.push(out.piece); s.chain++; out.chain = s.chain; d.open = false;
      if (d.hp <= 0) s.over = 'win';
      return out;
    }
    out.zone = face; out.landed = true; out.bone = true;
    out.dmg = hurt(s, c.hit * R.BONE_MULT * MULT[face] * (1 + R.CHAIN * s.chain) * (s.read === face ? R.READ : 1), d.held);
    s.chain++; out.chain = s.chain; d.open = face === 'legs';
    if (d.hp <= 0) s.over = 'win';   // the Hand may already hold him
    return out;
  }
  const zone = face; out.zone = zone;
  let mult = MULT[zone];
  const inMaw = d.cover === 'maw' && !d.maw, covered = d.cover !== 'maw' && zone === d.cover && !d.broken && !d.open;
  if (inMaw && k !== 'rogue') { out.notes.push('eaten'); s.chain = 0; d.open = false; out.chain = 0; return out; }
  if (covered) {
    if (k === 'rogue') { mult = R.AMBUSH; out.notes.push('unsmelled'); }
    else if (k === 'warrior') { mult *= R.BURN; d.broken = true; out.notes.push('burn'); }
    else { out.notes.push('caught'); s.chain = 0; d.open = false; out.chain = 0; return out; }
  }
  if (d.maw && mult < MULT.head) mult = MULT.head;
  if (s.read === zone) { mult *= R.READ; out.notes.push('read'); }
  out.crit = mult >= 1.6;
  out.landed = true;
  out.dmg = hurt(s, c.hit * mult * (1 + R.CHAIN * s.chain), d.held);
  s.chain++; out.chain = s.chain; s.bone = Math.min(R.BONE_NEED, s.bone + 1);
  d.open = zone === 'legs'; if (d.open) out.notes.push('sweep');
  if (k === 'mage') { s.read = zone; }
  if (d.hp <= 0) s.over = 'win';
  return out;
}

// 3. He answers.
function dragonAnswer(s) {
  const d = s.d, out = [];
  if (s.over) return out;
  if (d.held) { out.push({ held: true }); return endCircle(s, out); }
  const hg = hunger(s);
  for (const o of d.omen) {
    const live = alive(s); if (!live.length) break;
    const ev = { type: o.type, zone: o.zone, form: FORM[o.type][o.zone], hits: [] };
    const tank = s.heroes.tank;
    if (o.type === 'breath') {
      if (!tank.down && tank.guard === o.zone) ev.catch = true;
      else for (const k of live) ev.hits.push(wound(s, k, R.BREATH * MULT[o.zone] * hg * o.share, o.zone));
    } else {
      let t = !tank.down ? 'tank' : live.filter((k) => k !== 'rogue').sort((a, b) => s.heroes[b].hp - s.heroes[a].hp)[0] || 'rogue';
      ev.target = t;
      ev.hits.push(wound(s, t, R.BITE * MULT[o.zone] * hg * o.share, o.zone));
    }
    out.push(ev);
  }
  return endCircle(s, out);
}
function wound(s, k, dmg, zone) {
  const h = s.heroes[k], r = { k, zone, dmg: 0, block: false, ward: 0 };
  if (h.guard === zone) { r.block = true; return r; }
  let v = Math.round(dmg);
  if (h.ward > 0) { r.ward = Math.min(h.ward, v); h.ward -= r.ward; v -= r.ward; }
  h.hp = Math.max(0, h.hp - v); r.dmg = v;
  r.swept = zone === 'legs';
  if (h.hp <= 0) { h.down = true; r.down = true; }
  return r;
}
function endCircle(s, out) {
  ORDER.forEach((k) => { const h = s.heroes[k]; h.off = false; });
  out.forEach((ev) => (ev.hits || []).forEach((r) => { if (r.swept && !r.block) s.heroes[r.k].off = true; }));
  ORDER.forEach((k) => { const h = s.heroes[k]; if (!h.down) h.focus = Math.min(R.FOCUS_MAX, h.focus + 1); });
  if (!alive(s).length) s.over = 'lose';
  else if (s.circle >= R.LAST && !s.over) s.over = 'fed';
  return out;
}

// What a shade does with its dice. Returns the action it took, if any.
function botAct(s, k) {
  const h = s.heroes[k], r = h.roll, d = s.d;
  if (r.bone) {
    if (strikeFace(r) !== 'hand' && canAct(s, k, R.SET)) { setFace(s, k, 'a', 0); return { type: 'set', die: 'a' }; }
    if (strikeFace(r) !== 'hand' && s.phase === 3 && canAct(s, k, R.REROLL)) { reroll(s, k, 'a'); return { type: 'reroll', die: 'a' }; }
    return null;
  }
  const zone = FACE[r.a], isCaught = caught(s, k, zone) || (k === 'warrior' && d.cover !== 'maw' && zone === d.cover && !d.broken && !d.open && s.chain >= 2);
  const breath = d.omen.find((o) => o.type === 'breath'), bite = d.omen.find((o) => o.type === 'bite');
  const mine = k === 'tank' ? (breath || bite) : breath;
  const saving = s.bone >= R.BONE_NEED - 3 || s.phase === 3;
  if (k === 'tank' && mine && !h.off && FACE[r.g] !== mine.zone) {
    if (canAct(s, k, R.SET) && !saving) { setFace(s, k, 'g', FACE.indexOf(mine.zone)); return { type: 'set', die: 'g' }; }
    if (canAct(s, k, R.REROLL) && h.focus >= 3) { reroll(s, k, 'g'); return { type: 'reroll', die: 'g' }; }
  }
  if (isCaught && d.cover !== 'maw' && canAct(s, k, R.REROLL) && !(saving && h.focus === 4)) { reroll(s, k, 'a'); return { type: 'reroll', die: 'a' }; }
  if (!isCaught && mine && !h.off && FACE[r.g] !== mine.zone && h.hp < h.max * 0.45 && canAct(s, k, R.REROLL) && !saving) { reroll(s, k, 'g'); return { type: 'reroll', die: 'g' }; }
  return null;
}
