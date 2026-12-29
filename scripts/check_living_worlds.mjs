#!/usr/bin/env node
// Plays every living dungeon from the first boss to the last without a screen: all ten entrances, the
// lunge into the fight, the fall, the way on, the last scene, and the rooms of slain and unmet bosses. Then a second time in any order, as a dungeon walked again.
// Fails when a script throws, writes a number that is not one, never reaches the next step, or asks for a
// picture or a sound the app does not have.
//
//   node scripts/check_living_worlds.mjs [dungeon_id ...]
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import vm from 'node:vm';

const APP = new URL('../Hexbound/Hexbound/', import.meta.url);
const HOME = new URL('Resources/LivingWorlds/', APP);
const read = (name) => readFileSync(new URL(name, HOME), 'utf8');
const asked = process.argv.slice(2);
const worlds = asked.length ? asked : readdirSync(new URL('worlds/', HOME)).filter((f) => f.endsWith('.js')).map((f) => f.slice(0, -3));
const settle = () => new Promise((done) => setImmediate(done));

// The files behind the names, as LivingArt and LivingSound look for them.
const effects = new Set(readdirSync(new URL('Resources/Audio/SFX/', APP)).map((f) => f.replace(/\.\w+$/, '')));
const shared = new Set([...readFileSync(new URL('Views/Dungeon/Living/LivingSound.swift', APP), 'utf8').matchAll(/"(\w+)": \("amb_/g)].map((m) => m[1]));
const isArt = (home, name) => existsSync(new URL(`Resources/Assets.xcassets/LivingWorlds/${home}/lw-${home}-${name}.dataset/Contents.json`, APP));

function missing(world, kind, name) {
  // the hero's own piece from three sides comes from Assets.xcassets/Figurines, the plain hood stands in for all three
  if (kind === 'shared' && name.startsWith('hero')) return isArt('shared', 'hero') ? [] : ['shared hero'];
  if (kind === 'shared') return isArt('shared', name) ? [] : [`shared ${name}`];
  if (/^g\d+$/.test(name)) return isArt(world, name) ? [] : [name];
  const wanted = kind === 'boss' ? [name, 'bm'] : kind === 'picture' ? [name] : [name, `${name}-d`];
  return wanted.filter((n) => !isArt(world, n));
}

const FINDS = ['coins', 'note', 'coins', 'purse', 'coins', 'gem', 'coins', 'purse', 'coins', 'journal'];
const nothingFails = () => false;
async function play(id, fails = nothingFails) {
  const faults = [], told = [], lost = new Set(), world = id.replaceAll('_', '-');
  let handle = 10;
  const heights = new Uint8Array(96 * 96).fill(128), alpha = new Uint8Array(64 * 64);
  for (let y = 6; y < 62; y++) for (let x = 10; x < 54; x++) alpha[y * 64 + x] = 255;
  const NATIVE = {
    load(n, kind, name) {
      missing(world, kind, name).forEach((file) => lost.add(file));
      setImmediate(() => run(fails(name) ? `answer(${n}, null, 'no picture ${name}')` : `answer(${n}, __give())`));
    },
    play(name) {
      if (!effects.has(name) && !isArt(world, `a-${name}`)) lost.add(`sound ${name}`);
    },
    loop(name) {
      if (!shared.has(name) && !isArt(world, `a-${name}`)) lost.add(`loop ${name}`);
    },
    warm(names) {
      for (const name of names) this.play(name);
    },
    drop() {}, tidy() {}, thud() {},
    tell(name, text, number) {
      if (name === 'error' || name === 'broken') faults.push(`${name}: ${text}`);
      told.push([name, text, number]);
    }
  };
  const context = vm.createContext({ NATIVE, __give: () => ({ C: handle++, D: handle++, M: handle++, dep: heights, n: 96, m: 96, w: 1024, h: 512, alpha }) });
  const run = (code) => vm.runInContext(code, context);
  for (const name of ['host.js', 'core.js', 'rooms.js', 'game.js', `worlds/${id}.js`]) vm.runInContext(read(name), context, { filename: name });

  const frame = () => {
    run('frame(1 / 30)');
    const bad = run('(() => { for (let i = 0; i < cn; i++) if (!Number.isFinite(CMD[i])) return i; for (let i = 0; i < qn * 16; i++) if (!Number.isFinite(SPR[i])) return -1 - i; return null; })()');
    if (bad !== null) throw new Error(`not a number at ${bad} on the screen ${run('screen')}`);
  };
  const until = async (test, what, seconds = 60) => {
    for (let i = 0; i < seconds * 30; i++) {
      frame();
      await settle();
      if (faults.length) throw new Error(faults.join('\n'));
      if (run(test)) return;
    }
    throw new Error(`never came to: ${what} (screen ${run('screen')}, slain ${run('won')})`);
  };
  const wait = (seconds) => { const end = run('T') + seconds; return until(`T >= ${end}`, 'time', seconds * 2 + 5); };

  // A picture that will not load must never leave the player on a screen without a way out.
  if (fails !== nothingFails) {
    context.__open = { id, won: 0, still: false, film: false, line: '', data: read(`worlds/${id}.json`), common: read('shared.json'), finds: FINDS };
    run('resize(402, 874); start(__open)');
    const pass = async (seconds) => { for (let i = 0; i < seconds * 30; i++) { run('frame(1 / 30)'); await settle(); } };
    await pass(12);
    if (told.some((e) => e[0] === 'broken')) return;
    run('go()');
    await pass(12);
    if (!['map', 'meet'].includes(run('screen')) || run('blackout') > 0.01) throw new Error(`stuck on the screen "${run('screen')}"`);
    return;
  }

  context.__open = { id, won: 0, still: false, film: true, line: 'line', data: read(`worlds/${id}.json`), common: read('shared.json'), finds: FINDS };
  run('resize(402, 874); start(__open)');
  for (let i = 0; i < 400 && !run('ready'); i++) await settle();
  await until("screen === 'map'", 'the map after the first flight', 90);
  // A closed place, then its dark room.
  // The torch shows what lies hidden at the first place, not before; a tap takes it; behind the next boss nothing is shown.
  run('fly(home(1), 100)'); await wait(0.5);
  if (run('findUnder(FINDS[1].x, FINDS[1].y)') !== 0) throw new Error('a hidden thing is seen without the torch');
  for (const place of [1, 2]) {
    run(`fly(home(${place}), 100)`); await wait(0.5);
    const [x, y] = run(`(() => { const s = inPlace(${place}, SPOTS[${place}]), p = proj(s[0], s[1], heightIn(${place}, ...SPOTS[${place}])); return [p[0], p[1] - 12]; })()`);
    run(`touch(0, 9, ${x}, ${y + 96}, 0)`); await wait(0.8); run(`touch(3, 9, ${x}, ${y + 96}, 800)`);
    const before = told.length;
    if (place === 1) {
      if (x < 0 || x > 402 || y < 90 || y > 780) throw new Error(`the hidden thing lies off the screen: ${x}, ${y}`);
      run(`touch(0, 9, ${x}, ${y}, 1000); touch(2, 9, ${x}, ${y}, 1060)`); await wait(0.8);
    }
    const found = told.slice(before).some((e) => e[0] === 'find' && e[2] === place);
    if (found !== (place === 1)) throw new Error(`place ${place}: ${found ? 'found too early' : 'not found'}`);
  }
  run('holdTorch(1)'); await wait(0.3); run('holdTorch(0)');
  run("hide([null, 'coins'])"); if (run('FINDS[1]')) throw new Error('taken, and still there');
  // His portrait opens a card for anybody, also for the one the hero stands before; from there straight to him.
  for (const place of [9, 3, 1]) { run(`look(${place})`); await wait(0.6); if (run('screen') !== 'card' || run('sel') !== place) throw new Error(`no card for the portrait ${place}`); }
  run('visit()'); await until("screen === 'meet'", 'the first boss from his card'); run('back()'); await until("screen === 'map'", 'back from his card');
  run('fly(home(5), 100)'); await wait(0.5);
  run('choose(5)'); await wait(0.5); run('visit()'); await until("screen === 'dark'", 'a dark room'); await wait(1);
  run('back()'); await until("screen === 'map'", 'back on the map');
  for (let boss = 1; boss <= 10; boss++) {
    run('go()'); await until("screen === 'meet'", `boss ${boss} stands`); await wait(1.5);
    if (boss === 2) { run('strike()'); await wait(1.2); run('lost()'); await wait(0.6); run('stay()'); await wait(0.6); }
    run('strike()'); await wait(1.4);
    if (boss === 3) {
      // An older server says nothing about the room.
      run('fell()'); await until("screen === 'won'", `boss ${boss} falls`);
    } else {
      const things = boss === 6 ? ['grave', 'chest', 'sack', 'gem'] : boss % 2 ? ['grave', 'chest', 'sack'] : ['grave', 'chest'];
      run(`fell(${JSON.stringify(things)})`); await until("screen === 'loot'", `boss ${boss} falls`); await wait(0.3);
      for (const [width, height] of [[375, 667], [440, 956], [402, 874]]) {
        run(`resize(${width}, ${height})`); await wait(0.2);
        // Every thing lies on the screen, clear of the title and of the words below, and a finger on its middle means it.
        for (const thing of things) {
          const [x, y, w, h, meant] = run(`(() => { const e = RM.loot.find((l) => l.k === '${thing}'), m = lootAt(e.x, e.y); return [e.x, e.y, e.w, e.h, m && m.k]; })()`);
          if (x - w * 0.35 < 0 || x + w * 0.35 > width || y - h / 2 < height * 0.12 || y > height * 0.86) throw new Error(`room ${boss}, ${width}x${height}: ${thing} at ${Math.round(x)}, ${Math.round(y)} is off the screen`);
          if (meant !== thing) throw new Error(`room ${boss}, ${width}x${height}: a finger on ${thing} takes ${meant}`);
        }
      }
      for (const thing of things) {
        const at = run(`(() => { const e = RM.loot.find((l) => l.k === '${thing}'); return [e.x, e.y]; })()`), before = told.length;
        run(`touch(0, 1, ${at}, 0); touch(2, 1, ${at}, 60)`);
        await wait(0.8);
        if (!told.slice(before).some((e) => e[0] === 'loot' && e[1] === thing)) throw new Error(`room ${boss}: ${thing} does not open`);
      }
    }
    run('deeper()'); await until("screen === 'map'", `the way on from boss ${boss}`, 90);
    if (run('won') !== boss) throw new Error(`slain ${run('won')} after boss ${boss}`);
  }
  if (!told.some((e) => e[0] === 'cleared')) throw new Error('the last scene never ended');
  await wait(2);
  run('choose(3)'); await wait(0.5); run('visit()'); await until("screen === 'calm'", 'the room of a slain one'); await wait(1);
  run('back()'); await until("screen === 'map'", 'back on the map'); run('world()'); await wait(2);
  // It wakes: everyone stands again, and the second lap begins with the first boss.
  run('fly(home(5), 100)'); await wait(0.5);
  run('wake()'); await until("screen === 'map' && won === 0", 'the dungeon awake', 60); await wait(1);
  run('go()'); await until("screen === 'meet'", 'the first boss again'); run('back()'); await until("screen === 'map'", 'back on the map');
  run('jump(10)'); await wait(1); run('wake(); skip()'); await until("screen === 'map' && won === 0", 'awake, skipped', 30);
  // Free: whoever is alive can be picked, the slain stay slain, and any of the ten may fall last.
  run('fly(home(7), 100)'); await wait(0.5);
  run('choose(7)'); await wait(0.5); if (run('screen') !== 'card') throw new Error('the seventh has no card');
  const order = [7, 10, 1, 4, 2, 3, 5, 6, 9, 8];
  for (const [k, boss] of order.entries()) {
    run(`fly(home(${boss}), 100)`); await wait(0.5);
    run(`choose(${boss})`); await wait(0.3); if (run('screen') === 'card') run('visit()');
    await until("screen === 'meet'", `boss ${boss} picked`);
    if (run('RM.i') !== boss) throw new Error(`picked ${boss}, met ${run('RM.i')}`);
    if (k === 1) { run('back()'); await until("screen === 'map'", 'back from the picked one'); if (run('cur()') !== boss) throw new Error('the hero did not stay with him'); run('go()'); await until("screen === 'meet'", 'again'); }
    run('strike()'); await wait(1.4); run('fell()'); await until("screen === 'won'", `picked boss ${boss} falls`);
    run('deeper()'); await until("screen === 'map'", `the map after the picked boss ${boss}`, 90);
    if (run('won') !== k + 1 || !run(`isSlain(${boss})`)) throw new Error(`slain ${run('won')} after ${k + 1} picked`);
    const at = told.filter((e) => e[0] === 'here').at(-1)[2];
    if (k < 9 && (run(`isSlain(${at})`) || at !== run('cur()'))) throw new Error(`the hero stands at ${at}`);
    if (k === 0) { run('fly(home(7), 100)'); await wait(0.5); run('choose(7)'); await wait(0.3); run('visit()'); await until("screen === 'calm'", 'the room of a picked one'); run('back()'); await until("screen === 'map'", 'back'); }
  }
  run('wake()'); await until("screen === 'map' && won === 0", 'awake again', 60);
  // Some left alive at midnight: only the slain stand up.
  run('jump(0, [3, 9])'); await wait(2); if (run('won') !== 2 || !run('isSlain(9)')) throw new Error('another phone is not heard');
  run('wake()'); await until("screen === 'map' && won === 0", 'the two awake', 60);
  run('jump(4)'); await wait(2);
  if (lost.size) throw new Error(`not in the app: ${[...lost].join(', ')}`);
}

let failed = 0;
for (const id of worlds) {
  try {
    await play(id);
    for (const lost of ['life', 'abyss', 'c0', 'r1', 'loot', 'light', 'g1']) await play(id, (name) => name === lost);
    console.log(`ok      ${id}`);
  } catch (error) {
    failed++;
    console.log(`FAILED  ${id}: ${error.stack || error}`);
  }
}
process.exit(failed ? 1 : 0);
