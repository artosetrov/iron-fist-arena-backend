// The rules of every game: what you want, how you do it step by step, what counts as won and lost.
// Shown before the first go at a game, and from the book in the corner after that. One step a page: a moving picture
// of it (js/show.js, HX.SHOW, the same order) and the words. A new step here needs its scene there.
(function () {
  const HX = window.HX, { h, img } = HX;
  // goal: one line. steps: [what to do, the detail]. win, lose: one line each.
  const FIGHT = { goal: 'Two fighters, two dice each, until one goes down.', steps: [
    ['Know your dice', 'The dice throw themselves. The enemy\'s two are above, your two below: red strikes, blue guards.'],
    ['The left pair: you strike', 'Your attack against his guard. Different zones: the blow lands. The same zone: it is blocked.'],
    ['The right pair: he strikes', 'His attack against your guard. Guard the zone he strikes, and there is no damage.'],
    ['The head counts double', 'A blow to the chest or the legs takes 200. To the head it is a crit, 400. It works both ways.'],
    ['A bad die? Reroll it', 'Tap a die of yours and it is thrown again for one Focus. You have two for the whole fight.'],
    ['Press "Fight"', 'The plates between the dice already say how the exchange ends. "Fight" plays it out, and you strike first. "Auto" fights for you.']],
    win: 'The enemy is out of health.', lose: 'You are out of yours.' };
  HX.RULES = {
    queens: { goal: 'Place the fighters so that nobody is in anybody\'s way.', steps: [
      ['Tap a cell', 'A tap stands a fighter, another tap takes him off. You can put him anywhere, even where he should not be.'],
      ['One in a row and a column', 'Once a fighter stands, nobody else can be in his row or his column. Those cells go dark.'],
      ['One on every land', 'The field is split into lands, each with its own ground. Exactly one fighter on each, and the rest of that land goes dark.'],
      ['Nobody stands side by side', 'Neighbouring cells are forbidden, even diagonally. If two are in each other\'s way, their cells turn red.'],
      ['Place them all', 'Start with the smallest land: it has the fewest choices. All of them stand and nothing is red, and it is done.']],
      win: 'All of them stand, nothing is red.', lose: 'You cannot lose. You can leave.' },
    zip: { goal: 'Draw the trail through every clearing in one move.', steps: [
      ['Draw with your finger', 'Put your finger on lantern 1 and draw through neighbouring cells. The trail never goes diagonally.'],
      ['Lanterns in order', 'The first, then the second, and so on to the last. The trail will not enter a lantern out of turn.'],
      ['Enter every cell', 'No cell may stay empty, and none can be entered twice. The last lantern lets you in only when everything else is walked.'],
      ['A mistake? Roll back', 'Tap any cell you have passed and the trail returns to it. "Restart" wipes it all.']],
      win: 'Every cell is passed, the trail ends at the last lantern.', lose: 'You cannot lose.' },
    arrows: { goal: 'Pull out every root and do not wake the forest.', steps: [
      ['Tap a root', 'Every root has a bone point. The root crawls the way the point looks and leaves the field.'],
      ['See that the way is clear', 'If another root lies ahead of the point, yours only twitches. That is a noise.'],
      ['Clear the way', 'Pull out the root in the way first. Start with those whose point looks straight off the field.'],
      ['Noises are counted', 'The counter below shows how many you have made and how many you may. All spent: the forest has heard you, and the go is over.']],
      win: 'The burrow is empty.', lose: 'Too much noise.' },
    blocks: { goal: 'Sink rows of slabs.', steps: [
      ['Drag a slab onto the yard', 'Hold a slab below and drag it up. Green cells: it fits. Red: it does not. Let go and it settles.'],
      ['Fill a row', 'A row without a single hole goes to the bottom, and its cells are free again. How many rows you need is shown below.'],
      ['Columns sink too', 'A full column counts just like a row. One slab can sink several at once.'],
      ['Think three ahead', 'Slabs come in threes and cannot be turned. New ones come when all are laid. Keep room for the big ones.']],
      win: 'All the rows you needed went under.', lose: 'None of the slabs has anywhere to go.' },
    merge: { goal: 'Grind the bones into one, the last on the ladder.', steps: [
      ['Swipe across the stone', 'Up, down, left or right. All the bones slide that way at once, as far as they can.'],
      ['Bring two alike together', 'When two of the same bone meet, they stick into one, a step higher.'],
      ['Reach the last one', 'Two of the first make a second, two of the second make a third, and so on. The ladder is above the stone; you need the last bone on it.'],
      ['Save your room and your moves', 'Something new falls after every turn. Turns are counted. Keep your biggest bone in a corner.']],
      win: 'The last bone of the ladder lies on the stone.', lose: 'The moves ran out, or nothing can move.' },
    mines: { goal: 'Search the house and do not touch those who sit.', steps: [
      ['Lift a floorboard', 'A tap opens a cell. The first step is always safe. If nobody is around, the cells beside it open by themselves.'],
      ['Read the number', 'It says how many husks sit in the eight cells around. There are seven in the house.'],
      ['Mark: a cross on a bad cell', 'Turn "Mark" on and tap the cell where a husk sits. The cross keeps you from opening it by accident. Turn it off to open cells again.'],
      ['Never touch two', 'The first husk is a noise. At the second you run, with half of the reward at most.'],
      ['You can leave earlier', '"Claim" gives a share for what you have searched. If the next cell worries you, claim it and leave.']],
      win: 'Everything is open but the husks. Or you left by yourself with what you found.', lose: 'You cannot lose it all: you carry off a share of the find.' },
    dig: { goal: 'Find the pieces under the ground.', steps: [
      ['Strike with the pick', 'One tap, one strike. Strikes are counted: there are not enough for the whole field.'],
      ['Follow the numbers', 'The number in a pit is how many steps lead to the nearest bone. A diagonal step is a step too. The lower, the closer.'],
      ['Know what you look for', 'The claw takes three cells, the bone two, the skull one. How many cells to open is shown below.'],
      ['Found an edge? Strike beside it', 'The pieces lie straight, along or across, never diagonally. Try the cells on its sides.']],
      win: 'Every cell with a bone is open.', lose: 'The strikes ran out.' },
    sort: { goal: 'Sort the load by carts.', steps: [
      ['Pick up and put down', 'A tap on a cart lifts its top piece. A tap on another cart puts it there.'],
      ['Where it goes', 'Onto the same load or into an empty cart. Gold on gold, bone on bone, blue on blue.'],
      ['Where it does not', 'It will not lie on another load. And a cart holds only four: nothing goes into a full one.'],
      ['One kind in each', 'It is done when every cart holds one kind. Save the empty one: everything changes carts through it.']],
      win: 'One kind in every cart.', lose: 'You cannot lose. "Restart" returns the load.' },
    rivets: { goal: 'Take every rivet off the colossus\'s chest.', steps: [
      ['Take off a rivet', 'A tap sends it to the tray under the chest. It does not come back out.'],
      ['Gather them in threes', 'Three rivets of one colour in the tray vanish and free their places.'],
      ['The upper plate is in the way', 'A rivet covered by another plate cannot be taken. Take off what lies on top first.'],
      ['A plate falls by itself', 'Take the last rivet off a plate and it falls. New rivets open under it.'],
      ['Do not fill the tray', 'Fill the tray without three of a kind, and the go is over. Take the colour that is already in the tray.']],
      win: 'Every rivet is off.', lose: 'The tray is full.' },
    rings: { goal: 'Bring the marks of the rings under the pointer.', steps: [
      ['Turn the outer ring', 'A tap on the rim turns a ring one step. The outer drags the middle one along.'],
      ['Turn the middle ring', 'It steps forward, and the inner one goes back at the same time.'],
      ['Turn the inner ring', 'It goes alone and moves nothing else. It is the one to finish with.'],
      ['The order: from outside in', 'Bring the outer mark under the pointer, then the middle, then the inner. The rings do not go back, and the turns are counted.']],
      win: 'All the marks stand under the pointer.', lose: 'The turns ran out.' },
    liar: { goal: 'Find the one who lies.', steps: [
      ['Read the condition', 'It hangs over the speakers and changes every round. It says how many of them lie.'],
      ['Compare their words', 'Look for the one at odds with the others. Ask yourself: if this one lies, does everything fit the condition?'],
      ['Tap the liar', 'Right: the bell rings and the next round begins. If two lie, name both.'],
      ['Mistakes are counted', 'How many you may make in all the rounds is shown below. One too many: the bell is silent, and the go is over.']],
      win: 'All the liars are named.', lose: 'One mistake too many.' },
    faces: { goal: 'Find in the ice those who are looked for.', steps: [
      ['Read the marks', 'The top says who is looking and what the lost one looks like. Remember two or three marks.'],
      ['Find the face in the ice', 'There are twelve faces in the ice. Tap the one that fits every sign. More than one is sought, but one at a time.'],
      ['Do not guess', 'Every mistake takes four seconds.'],
      ['Watch the bar', 'There is one time for all of them. The bar runs out: it is dark.']],
      win: 'Everybody they looked for is found.', lose: 'It got dark first.' },
    sword: { goal: 'Pull the sword three times, in time.', steps: [
      ['Watch the ring', 'The big ring closes on the hilt, then starts again. The small one stays where it is.'],
      ['Press when they meet', 'When the big ring reaches the small one, press "Pull".'],
      ['Early or late: a miss', 'The pull is spent and the sword has not stirred. If you are not sure, let a ring pass: you can wait as long as you like.'],
      ['Three pulls', 'The sword will not come out, nobody has ever pulled it. You are paid for precision: the more true pulls, the more.']],
      win: 'Three pulls are made.', lose: 'You cannot lose.' },
    watch: { goal: 'Sit out the shift and do not miss it.', steps: [
      ['Eyes: strike the bell', 'Eyes light up in the cave, and not for long. Press Ring while they are open.'],
      ['Leave the rest alone', 'A crow flies past, lightning flickers. Do not ring for them.'],
      ['A false alarm', 'Ring when there are no eyes, and you lose a point.'],
      ['Gather points', 'The watch lasts twenty-two seconds, and the eyes open six times. Points are the caught less the false. How many you need is shown below.']],
      win: 'Enough points.', lose: 'Not enough points.' },
    hold: { goal: 'Stand on the edge as long as you can bear.', steps: [
      ['Hold the button', 'Press "Hold" and do not let go: you stand and listen. Let go, and you leave with what you heard.'],
      ['Count the notches', 'There are three, about three seconds each. The first pays 35% of the reward, the second 70%, the third all of it.'],
      ['Cracks: let go', 'The cracks begin, and there is almost no time. Nobody knows when: sometimes before the third notch.'],
      ['Too late: you fell', 'Do not let go in time, and there is no reward. Leave before the first notch, and there is none either.']],
      win: 'You let go after the first notch or later.', lose: 'You did not let go in time. Or you left before the first notch.' },
    tide: { goal: 'Gather from the shallows what shines.', steps: [
      ['Tap the finds', 'Shells, rings, bottles, gold, bones, even a boot: each counts as one.'],
      ['Do not linger', 'A find lies for about a second, then the sand takes it. New ones come all the time.'],
      ['Leave the crab alone', 'Touch a crab, and you lose two seconds.'],
      ['Be faster than the water', 'How many to gather and how many seconds are left is shown below. Gather some to spare, and you are paid in full.']],
      win: 'You gathered enough, or more.', lose: 'You gathered less.' },
    vision: { goal: 'Remember where they struck that night.', steps: [
      ['Look into the pool', 'It shows the blows, one after another. It will not repeat them.'],
      ['Repeat the order', 'Three buttons appear below: head, chest, legs. Press them in the same order. Say the blows aloud, it helps.'],
      ['No mistakes', 'The very first wrong button ends the go.'],
      ['It is the key to a chest', 'The chest on the sunken ship is locked with the same order. Repeat it here, and the first two blows are already set in the lock.']],
      win: 'The order is repeated.', lose: 'The very first mistake.' },
    lantern: { goal: 'Light a torch from the lantern.', steps: [
      ['Press "Light"', 'One button, once a day. Rowan\'s fire has burned forty years without oil, there is enough for your torch.']],
      win: 'The torch burns.', lose: 'You cannot lose.' },
    rock: { goal: 'Find the rock and check the tide.', steps: [
      ['Find the rock', 'Every day it stands at a different place on the shore.'],
      ['Read and remember', 'The rock shows when the water leaves and the trail to the ship opens. Press "Note it".']],
      win: 'The time of low tide is written down.', lose: 'You cannot lose.' },
    bridge: { goal: 'Get past all the guards. Or take yours earlier.', steps: [
      ['Look at his shield', 'All six faces of his die are laid out for you. Count how many times the head, the chest and the legs are there.'],
      ['Strike where it is rare', 'The fewer faces with that zone, the smaller the chance he catches it. Press a button below.'],
      ['He throws the die', 'Another zone comes up: you pass. Yours comes up: he caught it, and the stake stays on the bridge.'],
      ['Take it or go on', 'Decide after every guard. "Claim": the stake is yours. "Next": the stake grows, but you can lose it all.'],
      ['The senior one has two shields', 'He throws two dice. To get past, your zone must be on neither of them.']],
      win: 'You took the stake or got past them all.', lose: 'The shield caught the blow: the stake stays on the bridge.' },
    poker: { goal: 'Make a hand higher than the hunter\'s.', steps: [
      ['Throw five dice', 'The hunter\'s hand lies above, open from the start. Yours has to be higher.'],
      ['Look for matches', 'The same faces of the same colour count. A red head and a blue head are different faces.'],
      ['Keep what you need', 'Tap the dice you want to keep and press Reroll. Rerolls are counted. The hand is good already: press Stand.'],
      ['The low hands', 'A pair: two alike. Two pairs. Three of a kind.'],
      ['The high hands', 'A full house: three and a pair. Four of a kind. Five of a kind beats everything.']],
      win: 'Your hand is higher.', lose: 'His hand is higher. If they are level, part comes back.' },
    lock: { goal: 'Find the blows that lock the chest.', steps: [
      ['Set the faces', 'A tap on a die changes the blow: head, chest, legs. Set them all. Blows may repeat.'],
      ['Press "Check"', 'That is one try. The checked row stays above for you to compare.'],
      ['Read the colours', 'Green: the right blow in the right place. Yellow: there is such a blow, but elsewhere. Grey: it does not belong.'],
      ['Narrow it down', 'Keep the green, move the yellow, replace the grey. Then check again.'],
      ['Tries are counted', 'The Glow Pool gives away the first two blows. They set themselves in the lock, already green.']],
      win: 'All the dice are green.', lose: 'The tries ran out.' },
    lock2: { goal: 'Find the faces of the night shift\'s lock.', steps: [
      ['Set the faces', 'Every die has four faces: head, chest, legs and the Hand. A tap on a die changes the face.'],
      ['Press "Check"', 'That is one try. The row you checked stays above.'],
      ['Read the colours', 'Green: the right face in the right place. Yellow: it is there, but elsewhere. Grey: it does not belong.'],
      ['Read the note', 'If there is one under the door, it says where the Hand stands. Put it there at once. There is only one Hand in the lock.']],
      win: 'All the dice are green.', lose: 'The tries ran out.' },
    fight: FIGHT, duel: FIGHT,
  };

  // The sheet itself. `then` runs when it is closed; `show` plays the shown round again (js/demo.js); `first`: the game
  // has not begun yet. The game's clock is the caller's to stop (ctx.pause in core.js).
  HX.rules = function (s, mode, then, show, first) {
    const hunt = mode !== 'g', g = hunt ? s[mode] : s.g, id = hunt ? 'fight' : g.id, r = HX.RULES[id] || FIGHT, scenes = HX.SHOW[id] || HX.SHOW.fight, D = HX.D;
    // In the game the price and the pay are the server's (HX.SRV), not the prototype's sample numbers.
    const srv = HX.SRV, gold = srv ? srv.gold || 0 : Math.round((hunt ? 1 : g.pay.g) * D.AW / 5) * 5;
    const price = srv
      ? (!srv.pays ? [srv.closed ? 'Nobody is paid here yet: a go is free, with no reward.' : 'This place has paid today already: a go is free, with no reward.']
        : [srv.cost ? srv.cost + ' stamina for a go.' : 'A go is free.', ' Pays once a day' + (gold ? ', up to ' + gold + ' gold.' : '.')])
      : [g.cost ? g.cost + ' stamina for the first go.' : 'The first go is free.', ' Pays once a day' + (gold ? ', up to ' + gold + ' gold.' : '.')];
    const n = r.steps.length, m = document.getElementById('modal'), sfx = HX.sfx;
    let at = 0, stop = null;
    const pic = h('div.rp-pic'), step = h('div.rp-t', { 'aria-live': 'polite' }), dots = h('div.rp-n'), btns = h('div.btns');
    const close = (k) => { if (stop) stop(); m.hidden = true; m.replaceChildren(); sfx('ui_confirm', 0.5); if (k) k(); };
    const go = (k) => { if (k < 0 || k > n || k === at) return; at = k; sfx('scroll_unfurl', 0.3); page(); };
    const btn = (t, cls, fn) => h('button.pl.sm' + (cls ? '.' + cls : ''), { on: { click: fn } }, h('span.in', t));
    function page() {
      if (stop) stop(); stop = null;
      const last = at === n;
      pic.classList.toggle('end', last);
      if (last) {
        pic.replaceChildren(h('div.rp-e', img('slot-seal-claimed'), h('p', h('b.ok', 'Win'), r.win)), h('div.rp-e', img('fk-mark-cross'), h('p', h('b.no', 'Loss'), r.lose)),
          h('div.rp-e', img(gold ? 'reward-art-gold-purse' : 'icon-stamina'), h('p', h('b', 'Price'), price)));
        step.replaceChildren();
      } else {
        stop = HX.show(pic, scenes[at], s.id);
        step.replaceChildren(h('h4', r.steps[at][0]), h('p', r.steps[at][1]));
      }
      dots.replaceChildren(...r.steps.map((x, i) => h('button' + (i === at ? '.on' : ''), { 'aria-label': 'Step ' + (i + 1), 'aria-current': i === at ? 'step' : null, on: { click: () => go(i) } }, h('i', String(i + 1)))),
        h('button' + (last ? '.on' : ''), { 'aria-label': 'The reward', 'aria-current': last ? 'step' : null, on: { click: () => go(n) } }, h('i', img('icon-gold'))));
      btns.replaceChildren(...[last && show ? btn('Show me', 'smoke', () => close(show)) : at ? btn('Back', 'smoke', () => go(at - 1)) : btn(first ? 'Skip' : 'Close', 'smoke', () => close(then)),
        last ? btn(first ? 'Begin' : 'Got it', '', () => close(then)) : btn('Next', '', () => go(at + 1))]);
    }
    const sheet = h('div.parch.rp', h('div.rp-h', img('ic-rules'), h('div', h('h3', hunt ? g.ru : g.name), h('p', r.goal))), pic, step, dots, btns);
    // A swipe turns the page too.
    let x0 = null;
    sheet.addEventListener('pointerdown', (e) => { x0 = e.clientX; });
    sheet.addEventListener('pointerup', (e) => { const dx = x0 == null ? 0 : e.clientX - x0; x0 = null; if (Math.abs(dx) > 48) go(at + (dx < 0 ? 1 : -1)); });
    m.replaceChildren(h('div.rp-w', sheet)); m.hidden = false; page();
  };
})();
