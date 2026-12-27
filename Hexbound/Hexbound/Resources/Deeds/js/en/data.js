// What stands where beyond the wall, and what there is to do there.
// Points are world units over the painted map (1500 x 2000), the same as WorldMap.swift.
// Texts are drafts for approval; numbers are samples. Rewards are fractions of one arena win (AW),
// so they follow the live reward table whatever it says for the hero's level.
window.HX_DATA = (function () {
  // One arena win at the sample level: every reward is counted in these.
  const AW = 240, XW = 90;

  const SPOTS = [
    { id: 'stones', ru: 'Standing Stones', en: 'Standing Stones', art: 'spot-stones', icon: 'spot-icon-stones', x: 525, y: 325, lvl: 1,
      lore: 'Five stones, one for each people, and a sixth, fallen. For four hundred years the best were led out here for the Harvest.',
      g: { id: 'queens', name: 'The Five', kind: 'Puzzle', ref: 'Queens', cost: 5, pay: { g: .3, x: .3 },
        brief: 'That night five came out at once, against the rite. Put one in every row, every column and every land. Never side by side: they cannot stand each other as it is.' } },
    { id: 'sword', ru: 'The Giant\'s Sword', en: "The Giant's Sword", art: 'spot-sword', icon: 'spot-icon-sword', x: 918, y: 312, lvl: 1,
      lore: 'Nobody has pulled it out. The Church shows it to pilgrims as the sword of the Remembering. The Remembering had no sword.',
      g: { id: 'sword', name: 'Pull', kind: 'Reflex', ref: 'timing', cost: 0, pay: { g: .1, x: .2 }, noScrap: true,
        brief: 'Three pulls. Press when the ring meets the hilt. The sword will not come out. The notch will stay.' } },
    { id: 'colossus', ru: 'The Fallen Colossus', en: 'The Fallen Colossus', art: 'spot-colossus', icon: 'spot-icon-colossus', x: 742, y: 486, lvl: 10,
      lore: 'The Reckoners sent it to the city with a letter. It walked nine days and fell on the tenth. The letter is in its chest, behind the rivets.',
      g: { id: 'rivets', name: 'Rivets', kind: 'Puzzle', ref: 'Screw Jam', cost: 5, pay: { g: .4, x: .3 },
        brief: 'Take the rivets off the plates. Three by one smith in the tray leave by themselves. The tray holds five: fill it, and the chest stays shut.' } },
    { id: 'bones', ru: 'Beast Bones', en: 'Beast Bones', art: 'spot-bones', icon: 'spot-icon-bones', x: 1000, y: 662, lvl: 4,
      lore: 'The frame of one of the First. Beasts can smell whose ribs these are and keep away, so hunters sleep inside in peace.',
      g: { id: 'poker', name: 'Dice by the Fire', kind: 'Dice', ref: 'dice poker', cost: 5, pay: { g: .5, x: .3 },
        brief: 'The hunter has thrown already. You have five dice and two rerolls. Make a hand higher than his.' },
      hunt: { id: 'rime', ru: 'The Rime Scavenger', en: 'The Rime Scavenger', art: 'boss-rime-scavenger-full', lvl: 42, hp: 7, cost: 20, drop: 'Frost weapon, 20%',
        line: 'It picks up what the ice spat out. It takes you for the next.' },
      rare: { id: 'six', ru: 'Six-Fingers', art: 'c-sixfinger', hp: 6, cost: 20, drop: 'The index finger',
        line: 'The thing that swallowed the index finger. The hunters have waited for it three years.' } },
    { id: 'wreck', ru: 'The Wreck', en: 'The Wreck', art: 'rush-ui-treasure-chest', icon: 'spot-icon-chest', x: 522, y: 1246, lvl: 4,
      lore: 'A ship of men that the sea gave back after twenty years. A chest in the hold, the captain beside it. He is still telling how he tore the Remembering apart.',
      g: { id: 'lock', name: 'The Bone Lock', kind: 'Code lock', ref: 'Wordle', cost: 0, pay: { g: 1, x: .6 }, big: true,
        brief: 'Four dice, five tries. Green: the blow is in its place. Yellow: there is such a blow, but not here.' } },
    { id: 'mill', ru: 'The Old Mill', en: 'The Old Mill', art: 'spot-mill', icon: 'spot-icon-mill', x: 1452, y: 912, lvl: 20,
      lore: 'The grain ran out long ago. Now it grinds bones: whatever comes is pounded, pressed and stamped with the forge\'s crooked brand.',
      g: { id: 'merge', name: 'Millstones', kind: 'Puzzle', ref: '2048', cost: 5, pay: { g: .4, x: .3 },
        brief: 'Slide. Like sticks to like: dust into chips, chips into a knuckle. Make a bone with the crooked brand before the stone stops.' } },
    { id: 'camp', ru: 'The Bridge Camp', en: 'The Bridge Camp', art: 'spot-camp', icon: 'spot-icon-camp', x: 868, y: 1590, lvl: 20,
      lore: 'The arena\'s post beyond the wall. One throw, one blow. Hit, and you pass. Miss, and you walk back and leave your stake.',
      g: { id: 'bridge', name: 'One Throw', kind: 'Dice', ref: 'push your luck', cost: 10, pay: { g: 1.6, x: .5 }, noScrap: true,
        brief: 'Three guards. Each has his own shield die, its faces in plain sight. Choose where to strike. After each you may take what is yours and leave.' } },
    { id: 'tower', ru: 'The Watchtower', en: 'The Watchtower', art: 'spot-tower', icon: 'spot-icon-tower', x: 1392, y: 1470, lvl: 45,
      lore: 'One watchman, one bell, one way to look: the cave. Forty years he has looked only there and never rung once.',
      g: { id: 'watch', name: 'Don\'t Blink', kind: 'Reflex', ref: 'attention', cost: 5, pay: { g: .3, x: .3 },
        brief: 'The watchman has to step away. Watch the cave. Eyes open: strike the bell. Crows and heat lightning do not count.' } },
    { id: 'pines', ru: 'Pine Trail', en: 'Pine Trail', art: 'spot-pines', icon: 'spot-icon-pines', x: 92, y: 392, lvl: 1,
      lore: 'The pines were planted to hide the road to the door from fools and heroes. The road moved. It is found by whoever smells strong enough.',
      g: { id: 'zip', name: 'The Trail', kind: 'Puzzle', ref: 'Zip', cost: 5, pay: { g: .3, x: .3 },
        brief: 'Draw with your finger from the first lantern to the last, in order. You must cross every clearing, and only once.' } },
    { id: 'cart', ru: 'The Lost Cart', en: 'The Lost Cart', art: 'spot-cart', icon: 'spot-icon-cart', x: 1172, y: 880, lvl: 6,
      lore: 'Every morning it rolls out by itself, heaped. There is nobody below to load it. Thorgul takes the gold, Rix the rest.',
      g: { id: 'sort', name: 'Sort the Load', kind: 'Puzzle', ref: 'Sort', cost: 0, pay: { g: .3, x: .2 },
        brief: 'Gold to Thorgul, bones to the mill, the blue to Rix. Take the top piece and move it: onto the same kind or into an empty cart.' } },
    { id: 'skull', ru: 'Horned Skull', en: 'Horned Skull', art: 'spot-skull', icon: 'spot-icon-skull', x: 905, y: 948, lvl: 20,
      lore: 'Too small for a dragon, too big for anything else. The first of Skargath\'s brood. The name on the bone was scraped off with a claw, in one pass.',
      g: { id: 'dig', name: 'The Dig', kind: 'Search', ref: 'Dig Out', cost: 5, pay: { g: .3, x: .3 },
        brief: 'Three pieces lie under the ground. The number in a pit says how many steps to the nearest. Sixteen strikes.' } },
    { id: 'rock', ru: 'The Lone Rock', en: 'The Lone Rock', art: 'spot-rock', icon: 'spot-icon-rock', x: 570, y: 1382, lvl: 4,
      lore: 'Sailors swear it stood on the other bank last winter. Everyone bound for the shallows sets their time by it.',
      g: { id: 'rock', name: 'Check the Tide', kind: 'Place', ref: 'daily find', cost: 0, pay: { g: .1, x: .1 }, noScrap: true,
        brief: 'Every day it stands at a different place on the shore. Find it: you know when the water leaves.' } },
    { id: 'bell', ru: 'Buried Bell', en: 'Buried Bell', art: 'spot-bell', icon: 'spot-icon-bell', x: 66, y: 1492, lvl: 45,
      lore: 'It was cast for the temple, to ring when somebody lied to the Remembering. Now it lies in the ground and calls liars by name.',
      g: { id: 'liar', name: 'Who Lies', kind: 'Riddle', ref: 'deduction of the day', cost: 5, pay: { g: .3, x: .3 },
        brief: 'Three speak. One lies. Point at him: the bell will confirm. You may be wrong once.' } },
    { id: 'wheel', ru: 'The Great Wheel', en: 'The Great Wheel', art: 'spot-wheel', icon: 'spot-icon-wheel', x: 96, y: 1836, lvl: 42,
      lore: 'Gyrrax\'s pointer, set outside the wall so the city can see whether the dragon dozes or rises. When there is much blood in the air, it runs backwards.',
      g: { id: 'rings', name: 'The Pointer', kind: 'Puzzle', ref: 'Rotate Rings', cost: 0, pay: { g: .2, x: .2 }, omen: true,
        brief: 'Three rings. The outer drags the middle one, the middle turns the inner one back. Bring every mark under the pointer.' } },
    { id: 'ice', ru: 'Glacier Edge', en: 'Glacier Edge', art: 'spot-ice', icon: 'spot-icon-ice', x: 716, y: 640, lvl: 10,
      lore: 'Here the king sent those who refused to bleed. Not as punishment: as stock. Townsfolk come to look for their own and pretend to be out for a walk.',
      g: { id: 'faces', name: 'Find Your Own', kind: 'Search', ref: 'Hidden Object', cost: 5, pay: { g: .3, x: .3 },
        brief: 'Three townsfolk are looking for their own in the ice. Find them by their marks before dark. A mistake costs time.' },
      hunt: { id: 'face', ru: 'The Face in the Ice', en: 'The Face in the Ice', art: 'boss-face-in-the-ice-full', lvl: 40, hp: 7, cost: 20, drop: 'Frost armour, 40%',
        line: 'What the ice became when it was trusted with too many.' } },
    { id: 'graves', ru: 'The Drowned Yard', en: 'The Drowned Yard', art: 'spot-graves', icon: 'spot-icon-graves', x: 1372, y: 440, lvl: 10,
      lore: 'The graves of the fourth people flooded first, and the water in them is blue. No room left to lie, no leave to die.',
      g: { id: 'blocks', name: 'Lay the Slabs', kind: 'Puzzle', ref: 'Block Blast', cost: 5, pay: { g: .3, x: .3 },
        brief: 'Lay slabs on the water. A full row or column goes to the bottom with whoever is under it. Lay five rows.' },
      hunt: { id: 'drowned', ru: 'The Nameless Drowned', en: 'The Nameless Drowned', art: 'boss-nameless-drowned-full', lvl: 50, hp: 8, cost: 25, drop: 'Eclipse weapon, 20%',
        line: 'The humans had their names taken. This one lost his face too.' } },
    { id: 'shallows', ru: 'The Shallows', en: 'The Shallows', art: 'spot-shallows', icon: 'spot-icon-shallows', x: 812, y: 1905, lvl: 4,
      lore: 'Twice a day the sea forgets to hide. Then the trail to the ship opens, and you see how much it never gave back.',
      g: { id: 'tide', name: 'Low Tide', kind: 'Gathering', ref: 'grab it in time', cost: 0, pay: { g: .2, x: .2 }, noScrap: true,
        brief: 'The water has left for a short while. Grab what shines. Leave the crab alone: it has been here longer than you.' } },
    { id: 'pool', ru: 'Glow Pool', en: 'Glow Pool', art: 'spot-pool', icon: 'spot-icon-pool', x: 398, y: 1034, lvl: 30,
      lore: 'Water from the grotto runs down here, and it remembers. Drink, and you will see not the bottom but the stones. Those who drank sleep badly.',
      g: { id: 'vision', name: 'A Sip', kind: 'Memory', ref: 'watch and repeat', cost: 10, pay: { g: .2, x: .4 },
        brief: 'The pool will show four blows of that night. Remember the order and repeat it. The chest on the ship is locked with the same order.' },
      hunt: { id: 'keeper', ru: 'The Pool Keeper', en: 'The Pool Keeper', art: 'boss-pool-keeper-full', lvl: 32, hp: 6, cost: 20, drop: 'Rot weapon, 20%',
        line: 'He drank from here for forty years. Now he remembers for everyone and lets nobody go.' } },
    { id: 'lantern', ru: 'The Hanged Lantern', en: 'The Hanged Lantern', art: 'spot-lantern', icon: 'spot-icon-lantern', x: 72, y: 846, lvl: 1,
      lore: 'It was left by the fighter who was first on the board before you and went to the door. Forty years it has burned without oil.',
      g: { id: 'lantern', name: 'Light the Torch', kind: 'Place', ref: 'buff of the day', cost: 0, pay: { g: 0, x: .1 }, noScrap: true,
        brief: 'Light a torch from its fire.' + (window.HX_EMBED ? '' : ' Today it will show one more cache in the dungeons.') },
      hunt: { id: 'snuffer', ru: 'The Snuffer', en: 'The Snuffer', art: 'boss-snuffer-full', lvl: 50, hp: 8, cost: 25, drop: 'Eclipse armour, 40%',
        line: 'Forty years he has come to this fire. Forty years he has failed to blow it out.' } },
    { id: 'cross', ru: 'The Crossroads', en: 'The Crossroads', art: 'spot-dice', icon: 'spot-icon-dice', x: 1062, y: 1128, lvl: 10,
      lore: 'Scores are settled here with no steward. The king hangs for it: blood spilled outside the arena is stolen from the city. Once a day somebody waits here.',
      g: { id: 'duel', name: 'The One Who Waits', kind: 'Fight', ref: 'duel of the day', cost: 10, pay: { g: .8, x: .8 }, noScrap: true,
        brief: 'Another hero, a real one, built by another player. No rating here. No witnesses either.' } },
    { id: 'shore', ru: 'Cracked Shore', en: 'Cracked Shore', art: 'spot-shore', icon: 'spot-icon-shore', x: 1172, y: 1420, lvl: 20,
      lore: 'The shore that broke off when he screamed. Stand long enough and you hear him screaming still. Those who checked are usually found by the water.',
      g: { id: 'hold', name: 'Stand and Listen', kind: 'Risk', ref: 'hold to the last', cost: 5, pay: { g: .5, x: .4 },
        brief: 'Hold your finger down: you are standing on the edge. The longer, the more you hear. Cracks run: leave. Too late: found by the water.' } },
    { id: 'gallery', ru: 'The Old Gallery', en: 'The Old Gallery', art: 'spot-gallery', icon: 'spot-icon-gallery', x: 1152, y: 778, lvl: 35,
      lore: 'The orcs hid the ring finger here and set the night shift to guard it. The shift locked itself in. It still meets its quota.',
      g: { id: 'lock2', name: 'The Night Shift\'s Lock', kind: 'Code lock', ref: 'Wordle', cost: 0, pay: { g: 1.2, x: .7 }, big: true,
        brief: 'Five dice, six tries, and one face is the Hand. A note has been pushed under the door.' } },
    { id: 'burrow', ru: 'Root Burrow', en: 'Root Burrow', art: 'spot-burrow', icon: 'spot-icon-burrow', x: 292, y: 1112, lvl: 4,
      lore: 'The forest the beastfolk lost to the Remembering forgave nothing and listens to the ground. The roots grow toward footsteps.',
      g: { id: 'arrows', name: 'Keep Quiet', kind: 'Puzzle', ref: 'Arrows', cost: 5, pay: { g: .3, x: .3 },
        brief: 'Pull the roots out one by one: each leaves the way its point looks. If another root is in the way, it twitches, and the forest hears.' },
      hunt: { id: 'root', ru: 'The Rootmother', en: 'The Rootmother', art: 'boss-rootmother-full', lvl: 30, hp: 6, cost: 20, drop: 'Rot armour, 40%',
        line: 'She does not attack. She takes root.' } },
    { id: 'dry', ru: 'The Dry City', en: 'The Dry City', art: 't-husk', icon: 't-husk', x: 318, y: 742, lvl: 20, hidden: true,
      lore: 'Skargath did not burn it. He drank it in one night. Dishes on the tables, people sitting where they sat: light as wasps\' nests. Touch one and it crumbles.',
      g: { id: 'mines', name: 'Looting', kind: 'Puzzle', ref: 'Minesweeper', cost: 10, pay: { g: .6, x: .5 },
        brief: 'The number says how many husks sit around. Do not touch the husks. Touch two: you run with half.' } }
  ];

  const DOOR = { id: 'door', ru: 'The Dragon\'s Door', en: "The Dragon's Lair", x: 1232, y: 1900,
    lore: 'Pressed into the slab is the print of a right hand, too big for a mortal. Lay the whole hand in it, all five fingers, and the slab will rise.' };

  // The dungeons are only signs here: this prototype is about what lies between them.
  const PLACES = [
    ['Training Camp', 300, 530], ['Desecrated Catacombs', 1212, 508], ['Volcanic Forge', 838, 1322], ['Fungal Grotto', 188, 1042],
    ['Scorched Mines', 1318, 938], ['Frozen Abyss', 612, 925], ['Realm of Light', 212, 1458], ['Shadow Realm', 1322, 1362],
    ['Clockwork Citadel', 262, 1832], ['Infernal Throne', 718, 1888]
  ];

  // Six scraps make a scroll. The first three are written; the rest wait for the Book.
  const SCROLLS = [
    { t: 'Treasure Map', body: 'The ink is brown. "From the lantern down the stream, to where no smoke comes from the chimneys. The city is whole. The doors are open. Touch nothing with your hands. Nothing."', open: 'dry',
      note: 'A new point is on the map: the Dry City.' },
    { t: 'The Receipt', body: '"Taken aboard: one little finger, warm. The cargo is locked on four dice. The order is known to me and to the water. Edric." Below, in another hand: "The water will tell first."',
      note: 'The Wreck is marked in the Book: the little finger is there.' },
    { t: 'A Scrap of a Page', body: '"…he held out his palm for the bone. The acolyte laid it in the other one. The one that was closer. Then for forty years he said he had made a mistake."',
      note: 'A new entry is open in the Book: "The acolyte made no mistake".' }
  ];

  const LIAR = [
    { rule: 'Exactly one lies.',
      say: [['Rix', 'npc-scavenger-face', 'Snirk took the finger from the shop. I saw it.'], ['Snirk', 'npc-merchant-face', 'I took nothing.'], ['Gretta', 'npc-dungeon-face', 'Snirk is lying.']],
      liar: 1, why: 'If Snirk took nothing, two are lying at once. So he took it.' },
    { rule: 'Two tell it as it was. One reads from a paper.',
      say: [['Grotmund', 'npc-tavern-face', 'Forty Harvests I washed his fists. The water in the basin was red. Not his.'], ['Old Umber', 'npc-sage-face', 'He had no sword. He made do with his hands, while there were two.'], ['Kazzar', 'npc-arena-face', 'I read as I am told: he is dead, and the blue under the skin is grace.']],
      liar: 2, why: 'He is not dead. You drank him this morning.' },
    { rule: 'Exactly one lies.',
      say: [['Orc hunter', 'npc-mine-face', 'The thing swallowed the finger by the Ribs.'], ['Bald hunter', 'npc-smith-face', 'The orc lies. It was by the Pool.'], ['Old huntress', 'npc-dungeon-face', 'I was not there. But the bald one lies.']],
      liar: 1, why: 'If the orc lies, the old woman lies too. The bell does not name two.' }
  ];

  const FACES = [
    { i: 1, who: 'Thorgul', face: 'npc-mine-face', ask: 'An orc. One tusk broken, a ring in the ear. Owes me three shifts.' },
    { i: 3, who: 'Hargrim', face: 'npc-smith-face', ask: 'A beard, a patch over one eye. My father. He said he would bear it.' },
    { i: 6, who: 'Gretta', face: 'npc-dungeon-face', ask: 'A boy in a cap, freckles. He was told it would not be for long.' },
    { i: 11, who: 'Rix', face: 'npc-scavenger-face', ask: 'A fox with a pipe. They left him the pipe. Out of kindness.' },
    { i: 12, who: 'Grotmund', face: 'npc-tavern-face', ask: 'A cook, a moustache. He refused to bleed: the soup was getting cold.' },
    { i: 8, who: 'Velmor', face: 'npc-chronicler-face', ask: 'Bald, a scar across the face. One of the Quiet. He keeps silent there too.' },
    { i: 10, who: 'Snirk', face: 'npc-merchant-face', ask: 'Ram\'s horns, beads. The beads are mine. The rest is hers.' }
  ];

  // The plan in the pocket: shown in the journal, so the rules travel with the prototype.
  const RULES = [
    ['What is spent', [
      'Stamina. It is the tribute too: beyond the wall you pay it just as in the arena.',
      'A puzzle 5, the duel and the bridge 10, a hunt 20–25, like the way into a dungeon.',
      'Six places are free once a day: the sword, the cart, the wheel, the lantern, the rock, the shallows. A reason to drop by.',
      'Locks open for free, one go per low tide.']],
    ['What is given', [
      'Gold and XP: a paid puzzle gives 0.3 of an arena win for 5 stamina. An arena fight brings 0.67 of a win for 10 on average (a loss pays a third). The map never pays better than a fight, even when everything works out.',
      'Each place pays once a day. A second visit the same day is for the soul.',
      'Scraps: only at the places of the omen, six a day. Six scraps make a scroll. One scroll a day.',
      'Scrolls: lore, new points on the map, hints for the locks. They give no power.',
      'Potions: a small health one 12%, Focus 6%. A stamina potion only from the weekly chest.',
      'Gear: from the six monsters (the brood\'s sets, as now) and from the two locked chests, once a week.',
      'First time at each place: 2 gems, once per account. 48 in all.',
      'Collection: all the places of a region give a dice skin. The rival sees the skin.']],
    ['What is paid for', [
      'Stamina ran out halfway round: a full bar for gems, as now (50, 80, 140, 240, up to four a day).',
      'It did not work out: one more try for 5 stamina, a second for 15 gems. No more than two a day per place.',
      'Fell from the cliff or the bridge: buy your way out for 20 gems and carry off what you had. Once a day.',
      'A hint: for gold. This is a sink, not income: 150 at level 10, 600 at 50.',
      'Season: deeds beyond the wall count toward the king\'s quota. The paid row of the pass gives a second scrap.']],
    ['What cannot be bought', [
      'The fingers of the hand, pages, a win over a monster, set gear.',
      'Nothing that hits harder in the arena.']]
  ];

  return { AW, XW, SPOTS, DOOR, PLACES, SCROLLS, LIAR, FACES, RULES };
})();
