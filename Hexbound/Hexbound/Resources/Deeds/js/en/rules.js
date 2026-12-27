// The rules of every game, on one sheet: what you want, how you do it, what counts as won and lost.
// Shown before the first go at a game, and from the book in the corner after that.
(function () {
  const HX = window.HX, { h, img } = HX;
  // goal: one line. steps: [picture, text]. win, lose: one line each.
  const FIGHT = { goal: 'Two fighters, two dice each, until one goes down.', steps: [
    ['dice-emblem-warrior-head', 'The dice throw themselves. The enemy\'s dice on top, yours below: red strikes, blue guards. Three zones: head, chest, legs.'],
    ['dice-emblem-tank-chest', 'On the left your attack against his shield, on the right his blow against your guard. Same zone: the blow is blocked. To the head: a crit, twice the pain.'],
    ['focus-crystal', 'The plate between the dice says how the exchange will end. Don\'t like it: tap your die, a reroll for one Focus. You have two a fight.'],
    ['icon-stamina', '"Fight" plays the exchange: you strike first. "Auto" fights for you.']],
    win: 'The enemy is out of health.', lose: 'You are out of yours.' };
  const R = HX.RULES = {
    queens: { goal: 'Place the five so that nobody is in anybody\'s way.', steps: [
      ['p-0', 'Tap a square to stand a fighter on it. Tap again to take him off.'],
      ['land-3', 'Every row, every column and every land holds exactly one.'],
      ['fk-mark-cross', 'Two side by side, even at a corner: not allowed. Ground where nobody may stand goes dark. If two are in each other\'s way, they turn red.']],
      win: 'All five stand, no red.', lose: 'You cannot lose. You can leave.' },
    zip: { goal: 'Draw the trail through every clearing in one move.', steps: [
      ['spot-lantern', 'Draw with your finger from the first lantern. Pass the lanterns in the order of their numbers.'],
      ['g-path', 'Step on every square, and only once. The last lantern lets you in when all the others are walked.'],
      ['icon-map', 'A mistake: tap a cell you passed, the trail rolls back to it.']],
      win: 'Every cell is passed, the trail ends at the last lantern.', lose: 'You cannot lose. "Restart" wipes the trail.' },
    arrows: { goal: 'Pull out every root and do not wake the forest.', steps: [
      ['spot-burrow', 'A tap on a root: it leaves the way its point looks.'],
      ['t-bone', 'If another root lies in the way, it only twitches. That is a noise.'],
      ['fk-mark-cross', 'Three noises, and the forest has heard.']],
      win: 'The burrow is empty.', lose: 'Three noises.' },
    blocks: { goal: 'Lay five rows of slabs on the water.', steps: [
      ['g-slab', 'Drag slabs from below onto the yard.'],
      ['g-water', 'A full row or column goes to the bottom and frees the room.'],
      ['t-skull', 'Slabs come in threes. Think where the next will lie.']],
      win: 'Five rows have gone under.', lose: 'None of the slabs has anywhere to go.' },
    merge: { goal: 'Grind the bones into one, with the crooked brand.', steps: [
      ['b-1', 'A swipe moves everything on the stone one way.'],
      ['b-3', 'Two alike stick into the next: dust, chips, bone and on.'],
      ['b-6', 'You need the sixth step. Forty-two turns.']],
      win: 'A branded bone lies on the stone.', lose: 'The turns ran out, or nothing can move.' },
    mines: { goal: 'Search the house and do not touch those who sit.', steps: [
      ['g-dust', 'A tap lifts a floorboard. The first step is always quiet.'],
      ['g-floor', 'The number says how many husks sit around this cell.'],
      ['t-husk', '"Mark" puts a cross where a husk sits. Touch two: you run with half.']],
      win: 'Everything is open but the husks. Or you left by yourself with what you found.', lose: 'You cannot lose it all: you carry off a share of the find.' },
    dig: { goal: 'Find three pieces under the ground.', steps: [
      ['g-dirt', 'A tap: a strike of the pick. Sixteen strikes.'],
      ['g-pit', 'The number in a pit: how many steps to the nearest bone. A diagonal step is a step too.'],
      ['t-claw', 'The pieces lie in a line: the claw takes three cells, the bone two, the skull one.']],
      win: 'All six cells with bones are open.', lose: 'The strikes ran out.' },
    sort: { goal: 'Sort the load by carts.', steps: [
      ['mine-cart-side-full', 'A tap on a cart takes the top piece. A second tap puts it down.'],
      ['t-gold', 'You can put it on the same kind or into an empty cart. A cart holds four.'],
      ['t-crystal', 'Done when each holds one thing: gold, bones or the blue.']],
      win: 'Three full carts, one empty.', lose: 'You cannot lose. "Reset" returns the load.' },
    rivets: { goal: 'Take every rivet off the colossus\'s chest.', steps: [
      ['spot-colossus', 'A tap takes a rivet into the tray. A rivet under a plate cannot be reached.'],
      ['fk-stud', 'Three of one colour in the tray leave by themselves.'],
      ['icon-padlock', 'The tray holds five. A plate with no rivets falls and uncovers the ones below.']],
      win: 'Every rivet is off.', lose: 'The tray is full.' },
    rings: { goal: 'Bring the marks of three rings under the pointer.', steps: [
      ['fk-seal-gear', 'A tap on a ring\'s rim turns it one step.'],
      ['fk-seal-dial', 'The outer drags the middle one. The middle turns the inner one back.'],
      ['fk-seal-core', 'Start with the outer one. The rings do not go back.']],
      win: 'Three marks stand under the pointer.', lose: 'The turns ran out.' },
    liar: { goal: 'Find the one who lies.', steps: [
      ['spot-bell', 'A condition hangs over the three. Read it first.'],
      ['npc-merchant-face', 'Point at the liar. The bell rings if you are right.'],
      ['fk-mark-cross', 'You may be wrong once in all three rounds.']],
      win: 'Three liars are named.', lose: 'A second mistake.' },
    faces: { goal: 'Find in the ice those who are looked for.', steps: [
      ['npc-tavern-face', 'The top says who is looking and by what marks.'],
      ['ice-3', 'Tap the right face. Three times.'],
      ['ic-glass', 'Time is short. A mistake takes four more seconds.']],
      win: 'Three are found.', lose: 'It got dark first.' },
    sword: { goal: 'Pull the sword three times, in time.', steps: [
      ['spot-sword', 'The golden ring closes on the hilt.'],
      ['fk-seal-dial', 'Press "Pull" when it meets the dotted line.'],
      ['t-stone', 'The sword will not come out. Each true pull leaves a notch.']],
      win: 'Three pulls are made. You are paid for precision.', lose: 'You cannot lose.' },
    watch: { goal: 'Sit out the shift and do not miss it.', steps: [
      ['world-dragon-face', 'Eyes open in the cave. Strike the bell at once.'],
      ['spot-bell', 'Crows and heat lightning do not count. A false alarm counts against you.'],
      ['ic-glass', 'The shift lasts twenty-two seconds. The eyes will open six times.']],
      win: 'At least four more caught than there were false alarms.', lose: 'Fewer than four.' },
    hold: { goal: 'Stand on the edge as long as you can bear.', steps: [
      ['spot-shore', 'Press the button and hold. Let go: you leave with what you heard.'],
      ['ic-glass', 'Three notches on the bar. Each one raises the reward.'],
      ['fk-mark-cross', 'Cracks run: you have less than a second to let go.']],
      win: 'You let go after the first notch or later.', lose: 'You did not let go in time. Or you left before the first notch.' },
    tide: { goal: 'Gather from the shallows what shines.', steps: [
      ['t-shell', 'A tap on a find takes it.'],
      ['t-crab', 'Leave the crab alone: minus two seconds.'],
      ['ic-glass', 'Sixteen seconds, then the water comes back.']],
      win: 'Six finds or more.', lose: 'Fewer than six.' },
    vision: { goal: 'Remember where they struck that night.', steps: [
      ['spot-pool', 'The pool will show four blows. Once.'],
      ['dice-emblem-warrior-head', 'Repeat the order: head, chest, legs.'],
      ['icon-padlock', 'The chest on the ship is locked with the same order.']],
      win: 'The order is repeated.', lose: 'The very first mistake.' },
    lantern: { goal: 'Light a torch from the lantern.', steps: [
      ['spot-lantern', 'One button. Once a day.']]
      // The torch's extra cache is the prototype's own; the game promises nothing it does not keep.
      .concat(window.HX_EMBED ? [] : [['rush2-icon-torch', 'Today the torch will show one more cache in the dungeons.']]),
      win: 'The torch burns.', lose: 'You cannot lose.' },
    rock: { goal: 'Find the rock and check the tide.', steps: [
      ['spot-rock', 'Every day the rock stands at a different place on the shore.'],
      ['rush-ui-treasure-chest', 'It tells when the trail to the ship opens.']],
      win: 'The time of low tide is written down.', lose: 'You cannot lose.' },
    bridge: { goal: 'Get past three guards. Or take yours earlier.', steps: [
      ['c-guard', 'A guard has a shield die. All its faces are shown above him.'],
      ['dice-emblem-warrior-legs', 'Strike the zone his die has fewer of. He throws: your zone comes up, so he caught it.'],
      ['icon-gold', 'After each you can take the stake and leave. The senior one has two shields.']],
      win: 'You took the stake or got past all three.', lose: 'The shield caught the blow: the stake stays on the bridge.' },
    poker: { goal: 'Make a hand higher than the hunter\'s.', steps: [
      ['dice-emblem-warrior-chest', 'You throw five dice. Matching faces count, red and blue apart.'],
      ['dice-emblem-tank-head', 'Tap the dice you keep. Reroll the rest, up to twice.'],
      ['npc-mine-face', 'From low to high: a pair, two pairs, three of a kind, a full house, four of a kind, five of a kind.']],
      win: 'Your hand is higher.', lose: 'His hand is higher. If they are level, part comes back.' },
    lock: { goal: 'Find the four blows that lock the chest.', steps: [
      ['dice-emblem-warrior-head', 'A tap on a die changes its face. Set four and press "Check".'],
      ['icon-padlock', 'Green frame: the blow is in place. Yellow: there is one, but not here. Grey die: there is none.'],
      ['spot-pool', 'Five tries. The pool gives away the first two blows.']],
      win: 'All four green.', lose: 'The tries ran out.' },
    lock2: { goal: 'Find the five faces of the night shift\'s lock.', steps: [
      ['dice-emblem-warrior-chest', 'As on the ship, but five dice and four faces: the Hand has joined.'],
      ['crest-hand-base', 'The note under the door says which place the Hand stands in.'],
      ['icon-padlock', 'Six tries. Green is in place, yellow is not here, grey is not there at all.']],
      win: 'All five green.', lose: 'The tries ran out.' },
    fight: FIGHT, duel: FIGHT,
  };

  // The sheet itself. `then` runs when it is closed; `show` plays the shown round again (js/demo.js).
  HX.rules = function (s, mode, then, show) {
    const hunt = mode !== 'g', g = hunt ? s[mode] : s.g, r = R[hunt ? 'fight' : g.id] || FIGHT, D = HX.D;
    // In the game the price and the pay are the server's (HX.SRV), not the prototype's sample numbers.
    const srv = HX.SRV, gold = srv ? srv.gold || 0 : Math.round((hunt ? 1 : g.pay.g) * D.AW / 5) * 5;
    const price = srv
      ? (!srv.pays ? [srv.closed ? 'Nobody is paid here yet: a go is free, with no reward.' : 'This place has paid today already: a go is free, with no reward.']
        : [srv.cost ? srv.cost + ' stamina for a go.' : 'A go is free.', ' Pays once a day' + (gold ? ', up to ' + gold + ' gold.' : '.')])
      : [g.cost ? g.cost + ' stamina for the first go.' : 'The first go is free.', ' Pays once a day' + (gold ? ', up to ' + gold + ' gold.' : '.')];
    HX.modal({ parch: true, title: 'Rules',
      text: h('div.rl',
        h('div.rl-h', img('ic-rules'), h('div', h('b', hunt ? g.ru : g.name), h('span', r.goal))),
        h('ol', r.steps.map(([art, t]) => h('li', img(art), h('span', t)))),
        h('div.rl-f', h('p', h('b.ok', 'Win. '), r.win), h('p', h('b.no', 'Loss. '), r.lose),
          h('p', h('b', 'Price. '), price))),
      btns: [{ t: 'Got it', snd: 'seal_stamp', fn: then }].concat(show ? [{ t: 'Show me', cls: 'smoke', fn: show }] : []) });
  };
})();
