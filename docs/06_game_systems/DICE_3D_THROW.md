# 3D dice throw — design and implementation

> Status: **implemented on iOS, not built in Xcode yet** (2026-11-15). Rules of the duel are unchanged: `DICE_RUNES_DESIGN.md`.
> Prototype (web, same physics): artifact "Hexbound — 3D-бросок костей (прототип)".

## 0. What changed for the player

- The dice lanes are a 3D table (RealityKit). At round start you **hold your dice, shake them and flick them up the table**; the enemy throws from the far end a beat later. Dice bounce off the edges of the mat and each other, settle, then slide into the same four slots as before (your strike vs their guard, their strike vs your guard). Each lane's verdict sits between its dice on a kit plate (`HIT 72` gold, `BLOCKED` iron, `YOU BLOCK` cobalt, `CRIT 70` crimson; see *Board lettering*).
- AUTO throws for you; after 7 idle seconds the table throws by itself (PvP pacing).
- Focus actions are physical: **reroll** = the die jumps and tumbles again (it starts on tap, before the server answers); **set face** = the die lifts and turns over.
- Strikes: the attack die lunges at the guard die; block = a clang and a small wobble, hit = a hard knock.
- Runes: when a rune fires, the face on top flashes.
- Portraits grow into whatever height the table doesn't need (130 → up to 176 pt).
- The table under the dice is the **defender's** (§7).
- Reduce Motion: the 2D lanes, unchanged.

## 1. The server still decides every face

The client never picks a face. A throw is a **baked clip** (§3): recorded poses of all four dice. While a die spins in the air, the visual cube turns *inside its physics box* by one of the 24 rotations that map a cube onto itself, so that the server's face is the one on top when the recorded body settles:

```
q_visual(t) = q_body(t) · slerp(C₀, C, s(t))
```

- `C₀ = q_body(0)⁻¹ · q_now` — the die looks exactly as it did when thrown (in the hand, in the tray).
- `C` — the cube symmetry that maps the server face onto the face the clip lands on; of the four that work, the one whose art reads most upright for the player (`DiceCube.correction`).
- `s(t)` goes 0 → 1 between launch and just before the first impact (0.1–0.45 s). `C` is a cube symmetry, so from the first bounce on the visual box and the physics box coincide again — nothing sinks into the felt.

Checked offline over the whole library, mirrored clips included: 912 / 912 corrections land the requested face (`scripts/dice-throws` + an independent decoder).

Reroll latency: the hop starts on tap with an unknown face; when `/pvp/dice/act` answers, the correction is fixed for the rest of the airtime. If the answer is later than ~0.1 s before the first bounce, the clip waits in the air until it arrives.

## 2. Server face ↔ cube face

Server faces are `0,1 head · 2,3 chest · 4,5 legs`. On the cube (`DiceCube.geoFace`): `+X head, −X chest, +Y chest, −Y legs, +Z legs, −Z head` — a zone never sits opposite itself. Face art = the existing tile (`dice-face-attack` / `dice-face-guard`) + zone emblem + rune stone, flattened per face (`DiceFaceArt`).

## 3. Baked throws

RealityKit can't run a simulation ahead of time, so it ran once, offline, with the same physics as the web prototype:

```
cd scripts/dice-throws && npm install && npm run generate
```

- Output: `Hexbound/Hexbound/Resources/Assets.xcassets/dice-throws.dataset/dice-throws.bin` (≈ 660 KB), read via `NSDataAsset("dice-throws")`.
- Set 0: 108 round throws of all four dice — flick angle 0–35° × speed 5–12.5 × 3 variants. Negative angles = the clip mirrored (x → −x, your attack/guard swap tracks). Every throw settles within 2.5 s, every die flat, inside the felt, not stacked.
- Set 1: 24 reroll hops (one die, starting at rest, drifts ≤ 0.6).
- The client picks the clip nearest to the flick (`DiceThrowLibrary.pickThrow`) and blends the hand position into it over 0.2 s.
- Format (little endian) is documented at the top of `generate.mjs`. Change the table size, die size, tray or hand positions there **and** in `DiceTableScene` together.

## 4. Files

| | |
|---|---|
| `Views/Combat/Dice/Table3D/DiceCube.swift` | face layout, 24 rotations, correction, upright pose |
| `.../DiceThrowLibrary.swift` | dataset parser, clip pick, mirror |
| `.../DiceFaceArt.swift` | face textures from the existing tile / emblem / rune assets |
| `.../DiceTableMat.swift` | table keys, tints, client fallback of the server rule |
| `.../DiceTableScene.swift` | ARView (non-AR), felt, dice, lights, camera fit, playback, hold/flick, hop, set face, lunge, strikes into the portraits, camera jolt, rune flash |
| `.../DiceTable3DView.swift` | SwiftUI host, touch layer, labels / chips / status tags / throw cue, VoiceOver actions |
| `DiceBattleViewModel.swift` | drives the table: `throwOnTable`, hop on reroll, enemy act, lunge, pulse, `tableMat` |
| `DiceBattleView.swift` | 3D vs 2D, layout (table ≈ width × 1.3, portraits take the rest), `DiceEndCard` |
| `Views/Combat/Dice/DiceStrikeFX.swift` | duel: arched portrait shape, shield over a portrait, the overlay over a portrait, throw cue, AUTO icon (§9) |
| `Views/Combat/Dice/DiceImpactFX.swift` | what a blow looks like when it lands: `DiceStrikeElement`, `DiceImpactView`, the marks that stay, the light of a status (§9, *Painted impact*) |
| `Views/Combat/Dice/RuneSpiritFX.swift` | what a rune looks like when it fires: `RuneSpirit` (the 36), `RunePose` (their motion), `RuneFlightLayer`, `RuneMomentView` (§9, *Rune spirits*) |
| `Views/Combat/Dice/HeroShouts.swift`, `HeroShouter.swift`, `HeroCryBubble.swift` | what heroes shout, who and when, the bubble beside the portrait (§9, *Shouts*) |
| `Persistence/SFXCatalog.swift` + `Audio/SFX/dice_hit*.wav`, `dice_shake*.wav` | dice sounds cut from generated foley by `scripts/sfx/dice_foley.py` (2026-12-24; the synthesised set sounded like corks) |
| backend `lib/game/dice-tables.ts` | `dice_table` in `/pvp/match/start` |

iOS 17 target → `ARView(cameraMode: .nonAR)`; move to `RealityView` when the target is 18+. SceneKit was soft-deprecated at WWDC25, so it isn't used.

## 5. Not verified yet (no Xcode in the session that wrote it)

- **Build in Xcode.** Syntax checked with a Swift parser; RealityKit/SwiftUI calls checked by hand against the iOS 17 SDK. Expect a couple of fixes on first build.
- **Lighting and materials on device**: key / fill / rim / candle intensities, die metalness, felt tints.
- **Camera framing**: converges over the first frames; a cover hides it until done.
- **Feel**: throw speed mapping (`touchEnded`), idle auto-throw (7 s), lunge timing vs VFX.
- **Performance on an older iPhone**; ARView memory released when the battle screen closes.
- Synthesised SFX — replace with recorded takes if they sound thin.

## 6. QA checklist

1. PvP and bot fight: throw by flick, by AUTO, and by waiting 7 s; the faces on top match the chips and the server log.
2. Reroll (2 Focus) and set face (4 Focus): die hops / turns; network error → the die lands back on its old face.
3. Enemy act events (reroll / set) animate on their dice.
4. Boss phase 2: the second attack die drops in beside the first and lunges.
5. Rune fire flashes the face; status tags (OPEN, FROZEN, STUNNED) sit over the right dice.
6. Reduce Motion on → the 2D lanes.
7. Leave the battle mid-throw → no hang, no leak.
8. iPhone SE, standard, Pro Max: portraits and table sizes.

## 7. Tables (play mats)

The duel is fought on the **defender's** table. The server sends `dice_table` in `/pvp/match/start`; the client falls back to the same rule (`DiceTableMat.resolve`).

Pick order (`backend/src/lib/game/dice-tables.ts`): equipped cosmetic (not built) → dungeon boss / rush miniboss `dragon`, rush room `dungeon` → defender class `warrior` / `rogue` / `mage` / `tank` → `tavern`. `arena`, `frost`, `royal` are kept for cosmetics, seasons and the top league.

Art: `Assets.xcassets/DiceMats/dice-mat-<key>.imageset` (1x 384, 2x 768, 3x 1152 px wide, ≈ 5 MB total). Higgsfield `nano_banana_2_1`, 2K, 2:3, template:

```
Pen and ink illustration of a game table surface: <THEME>, bold black ink outlines on every element, colored with <PALETTE>, sparse ink hatching. Seen from directly above, perfectly flat orthographic top-down view of the whole surface, no perspective, the surface fills the entire frame edge to edge, a decorative border runs along all four edges, a large calm centre area with low detail where game pieces will be placed, nothing lying on the surface, symmetrical layout, mid-dark values, flat even lighting with no cast shadows. Comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles, no dice, no cards, no coins, no hands, no people.
```

Themes and palettes per key: project doc `DICE_3D_THROW_2026-11-15.md` §7. The dice nests (§ Duel halls) and vignette are drawn by code over the mat; pale mats (`tank`, `arena`, `frost`) are dimmed by `DiceTableMat.tint`.

## 8. The table around the mat (2026-12-10)

Art's review of the first build: the black around the table and the 75 pt portraits looked unfinished, the wooden frame round the board was ugly, the labels looked like template UI. Prototype with the variants (A table · B duel · C scene): artifact "Hexbound — 3D-бросок костей (прототип)"; Art picked **A**.

**Duel screen (`DiceBattleView.duelTableScreen`).** The `ARView` fills the screen (`fullBleed`). The header (portraits with name and level on the tile — `DuelFighterCard(nameInside:)`) and the hint + AUTO / FIGHT block sit over it on fades into `bgAbyss`; their heights are measured and passed to the scene as `frameInsets`, and the camera frames the mat **between them, edge to edge** (left/right inset −2). The ROUND / phase ribbons hang over the mat's far border, clear of the tray. Portrait edge = what the mat leaves (`duelPortraitSize`, 84–176; ≈130 pt on a Pro Max). Boss fights use the same duel screen (Art, 2026-12-17: the boss on top, the hero at the bottom, like the arena): the boss's portrait over its lair backdrop (`topShade`), its HP with the enrage mark, its two powers and Focus beside it (`bossColumnHeight` sets the top zone when it runs taller than the portrait); the subtitle reads "BOSS · LV N" and the arch glows red once it enrages. Only Reduce Motion keeps the flat boss stage, with the hero's strip moved down by the controls.

**Scene (`DiceTableScene`).** No rims: the mat is a thin dark leather sheet (`lip` 0.025) on a dark wooden board (`boardRim` 0.09, `boardThickness` 0.24) with a soft shade under it. Camera tilt 0.26 (was 0.38). The view is see-through: past the board stand the duel halls, so nothing in the scene may be drawn there (blood, chips and scars are kept on the board, `onBoard` / `isOverBoard`; what flies past the edge falls out of sight). Dice still bounce off invisible walls at the mat's edge (the baked throws are unchanged). `stageWhenReady` loads the mat's own picture through RealityKit's loader and shows the table when it is in.

**Duel halls (2026-12-27, Art: "the background behind the table and the heroes is black, let's make something cool and custom").** The painted tabletops are gone. `DuelHallsView` (`Views/Combat/Dice/DuelHalls.swift`) fills the screen behind the board: the rival's hall behind the far half, yours behind the near one, a torn edge where they meet under the board. A hero's hall is the one he wears (`hero_hall`), else his class's room; a dungeon boss and a beast stand in their dungeon's hall, a Descent foe in `ribs`. The striker's hall flares on a hit; the winner's fills the screen at the end while the board fades.

- **Pictures**: `DuelHalls/duel-hall-<key>.dataset` (webp 1206×2145, one layout for all: far wall with a slab for the name, floor, near wall with a slab). `DuelHallLayout` stretches the bands so the slabs land under the two columns. Rules for a new one (Art): no niche or arch behind a hero (he hangs in his own frame), slabs empty, nothing painted where the board lies that matters.
- **Delivery**: the 4 class rooms, `training-camp` and `desecrated-catacombs` are in the app; every other hall is an On-Demand Resources pack `duel-hall-<key>` (~350 KB). Until it lands (or offline) the class room, or the catacombs for a boss, stands in.
- **Nests**: `DuelHalls/duel-nest-<key>.dataset` (webp 378×378, open middle), all in the app. `feltImage` draws yours round your two dice and theirs round theirs: the nest a hero laid down (`dice_nest`, both fighters see both), else his hall's. Since 2026-12-28 they are a cosmetic of their own (Appearance → NESTS, `DiceNests.swift`; catalog, prices, lore and drops in `backend/src/lib/game/dice-nests.ts`): sold for gold or gems, or dropped by seven bosses at 10 % a win, +5 % for every win without it, once per account (`NestDropView` over the end of the fight). A hall that is yours brings its nest.
- **Air and light** per hall: the `DuelHall.light` table (colour, particles, where the fires burn). A new hall needs a row there, both datasets, a room for the card (`HeroHalls/hall-<key>`, or `bg-pit-<key>` for a dungeon) and an entry in `backend/src/lib/game/hero-halls.ts`.
- Reduce Motion plays the flat lanes: no board, no halls.

**Board lettering (`DiceForgedLabels.swift`, 2026-12-19, Art's duel board canvas, pick A).** Every piece on the 3D table comes from the «Плита» kit:
- **Verdict per lane** (`DiceVerdictPlate`, 136 × 40 pt, at `.chipMine` / `.chipTheirs`), between the dice. The plate's metal says what the blow means for the player: your lane — gold hit or pierce, ember crit, iron BLOCKED, smoke miss; their lane — cobalt YOU BLOCK, crimson hit, pierce or crit, smoke miss. A crit keeps a glow (warm on yours, red on theirs); a change of verdict throws a short flare (off with Reduce Motion). The words follow the action sheet. Numbers drop the tilde; a resolved blow shows `−28`. The detail (`SWEEP`, `40% MISS`, `CUT`) hangs under the plate on an iron tab.
- **Order** — the kit's round stud with 1 or 2 on the verdict's outer end, from `vm.playerStrikesFirst`. It replaced the `1ST` seal.
- **ATTACK / GUARD** (`DiceLaneLabel`, smoke plate 128 × 32), under your two dice only, at `.yourStrike` / `.yourGuard`. The opponent's dice carry no label.
- **Arrows** (`DiceLaneArrow`, `ui-arrow-up` / `ui-arrow-down`) between each verdict and the opponent's die above it, sized to that gap (`.theirFront`), left out under 22 pt.
- The four slot ribbons (THEIR GUARD, ENEMY STRIKE, YOUR STRIKE, YOUR GUARD) and the big code-drawn table chips are gone. Round, phase, fatigue, the throw cue and the boss's NEXT use the painted iron ribbon. The 2D lanes and the Descent panels keep the compact code-drawn chip (`DiceChipView`). Fonts: `DarkFantasyTheme.diceVerdict*`, `diceLaneLabel`, `diceOrderCoin`.

## 9. Hearthstone layout and strikes into the portraits (2026-12-14)

> **2026-12-23:** the columns beside the portraits now read name · Focus crystals · statuses (`DuelStatusRow`) · HP bar, top to bottom; only the ROUND ribbon (with the phase when it fits, and fatigue as "+15%") sits under theirs, and the hint shares your status row. Once the dice lie, `DiceChoiceModal` covers the table and your corner until FIGHT; the portraits stay laid out, so `portraitFrames` holds. See `DICE_RUNES_DESIGN.md`, *Модалка выбора*.

Art's review of PR #35 on his phone: the result plaques covered the dice, and he wanted the heroes the way Hearthstone has them — his at the bottom, the enemy's at the top — with the strikes flying across the board. Prototype first (same artifact, variant **H1 · Портрет слева**), then this.

**Duel screen (`DiceBattleView.duelTableScreen`).** Their portrait top-left, yours bottom-left (`duelEdge` 14 pt). Beside theirs: HP (widget bar in a gold rim), Focus pips, then ROUND · FATIGUE · phase ribbons (one row when they fit, else stacked). Beside yours: HP, Focus, the hint (16 pt, two lines, fixed height; a long rune text shrinks to 14 at most), down to the portrait's foot. Since 2026-12-19 (Art: "mine should climb onto the table like the opponent's … the controls the full width … the health bars a bit shorter") both portraits run 22 pt over the mat — theirs over the far border, yours over the near one — AUTO / FIGHT run the width of the screen under your row (`duelControls`, 12 pt below it), the column starts 26 pt from the tile (the painted frame hangs ~13 pt past it) and the HP bar with its Focus row takes 86 % of the column (`barShare`). The edge comes from the height the screen-wide mat and the controls leave (`duelPortraitSize`, 84 … min(150, 36 % of the width)); the camera is framed from the same numbers (no measured heights). Portraits are arched (`DuelFighterCard(arched: true, tileAspect: 1.14, showsHPBar: false)`, shape `DicePortraitArchShape`): side-coloured edge, gold ring, dark ring, no YOU / ENEMY ribbon.

**AUTO** is icon only: a die (`ui-dice`) in a turning arrow (`DiceAutoIcon`, `DiceCycleArrowShape`), 56 × 56 beside FIGHT, VoiceOver "Auto battle, On/Off". `CombatToggleButtonStyle` takes a `height`.

**Plaques.** Slot rows moved out to z = ±1.22 (`DiceTableScene.slotRow`, was 1.08; the boss's second attack die to (1.66, −1.76)). On the table the plaque shows the number on top and its caption under it — "HIT · SWEEP" on one line when short, the detail on a second line otherwise; a block is a low steel shield with the detail inside. Plaques are never scaled below 1 (16 pt floor). Plaques and slot names hide when FIGHT is pressed.

**Strikes (`DiceBattleViewModel.flyStrike`, `DiceTableScene.raiseGuard / throwStrike / returnHome / shake`).** Per strike event, same server outcome as before:
1. the defender's guard die arcs (0.34 s, one turn) onto their portrait and disappears behind it; a heater shield with the class emblem for the guarded zone drops onto the portrait (`DiceShieldFXView`, `.combatShield`);
2. the strike die winds up (0.15 s) and flies end over end (0.43 s, 2¼ turns) into the portrait — its lower part for the enemy, the upper part for you;
3. block: the shield rings (keyframe wobble) and "Blocked" pops; miss: the shield fades, "Missed!"; hit: the shield flies apart, the portrait flashes and shakes, the blow bursts on the portrait with its damage (see *Painted impact* below) and the camera jolts — the same sounds and haptics as before;
4. the guard die drops out of the portrait and both dice hop home.

Portrait frames are published in window coordinates (`portraitFrames`); the scene ray-casts them onto the table. With no frames (boss fights, the 2D lanes) the attack die lunges at the guard die as before. The shield comes in with offset + opacity.

**Painted impact (2026-12-18, `DiceImpactFX.swift`).** Art: "rethink every effect of the fight … not only blood but ice or fire … the hits of the dice should carry the physics and the force of the blow". The code-drawn starburst (`DiceSplatView`) is gone. A blow is built the same way every time, from painted sprites (`Assets.xcassets/FX`), and the element only swaps the set:

1. the streak of the swing (`fx-slash`) is on the portrait when the die arrives;
2. hit-stop: everything holds for 60 ms (90 ms on a crit) — `flyStrike` sleeps, the burst waits;
3. the element's burst springs open (`fx-<element>-burst`, `-great` on a crit) with white sparks over it (screen blend); a crit and a block add the shock ring and two puffs of dust;
4. the portrait shakes (as before) and the table jerks on every blow that goes through (`table.shake`: 0.22, crit 0.45, block 0.16);
5. six shards of the element fly out fast and fall with weight (ten with stone chips on a crit; stone only on a block);
6. a mark stays at the portrait's side until the fight is over (the last three; a crit also leaves one crack), cut to the portrait's arch, clear of the face and the name;
7. the number comes last and outlives the burst: Oswald 64 (`diceStrikeNumber`) in bone, a crit 84 in gold with CRIT over it (`diceStrikeNumberCrit`, `diceStrikeCrit`), on a thick ink edge (`DiceStrikeNumberLabel`, eight offset copies) — Art, 2026-12-19: "much bigger and more visible". Wider than the portrait, it spills past the screen-side edge only by `leadingRoom` and grows inward.

- **Element** (`DiceStrikeElement`): a blow takes the power of the rune it sets off (`DiceRunePower`; since 2026-12-30 shadow, arcane, stone and life have bursts of their own). A set or a weapon's trait shows only in the event after the strike, so `strikeElement(at:in:)` looks ahead: `bleed` blood, `burn` fire, `poison` poison, `stun` lightning; a blow that sets off nothing draws blood. `freeze` shows frost on the fighter who froze, `stun` lightning on the one stunned (`.status`, smaller, no number); a tick of lasting damage at the top of a round is a small burst of its element (`.tick`).
- **A status lights the portrait while it lasts** (`DiceStatusTintView`, from `vm.match?.p / .o`): frost on a frozen fighter holds still, fire and poison breathe, lightning flickers on a stunned one. Reduce Motion: the light holds still.
- Everything is driven by the clock (`TimelineView`): a `Splat` knows when it landed and its shards' courses come from its seed, so a redraw never reshuffles them. `vm.splats` holds what is landing now (each drops itself after 1.5 s), `vm.strikeMarks` what stays.
- On the 3D duel the classic screens' image effect (`CombatFXImageOverlay`) no longer plays over the painted burst; the particle VFX and the sound that goes with it do. The lunge path (boss fights, the 2D lanes, Reduce Motion) is unchanged.
- Timings: `MotionConstants`, *Duel strike*. Sprites: `python3 scripts/fx_assets.py <cut pieces>` (the six effect sheets, `docs/08_prompts/UI_KIT_PROMPTS.md`). Canvas, six live scenes: https://claude.ai/artifact/DiQfTKSUgYUMN5DLGzB5xZ, row 4.
- Not seen on a device (2026-12-18): compiled in CI, composed from the exported sprites with the same numbers; the timings are the canvas's and will want tuning.

**Rune spirits (2026-12-30, `RuneSpiritFX.swift`).** Art: "there has to be an effect when a rune strikes or when a rune protects; look at what effects they have and make the assets". Before that a rune that fired was words: "+1 ◆ Mana", "−31 Riposte". Each of the 36 has a painted spirit (`rune-fx-<slug>`, `docs/08_prompts/RUNE_FX_PROMPTS.md`).

- **Which rune fired** is read off the server's events, nothing new is asked of it (`RunesInBlow`). `strike.runes` names the runes that shaped the blow; Wrath, Bloodletting, Venom, Flame, Earthshatter, Thorns and Frost speak only in the `rune` events after it. Smoke and Vanish are named even when they failed: they show themselves on a miss and on a block only. On a block the guard's rune is whatever lies on that face, so a wall that only held stands up too.
- **It strikes**: the spirit swells out of the die, the die hides (`throwStrike(hidesDie:)`), and it flies in its place on the die's own clock with a trail of its light; a warlock's comes out of his portrait instead of the plain bolt. Hurled things turn end over end, blades and bolts fly point first, maws snap. It sticks for 0.34 s; a shield throws it off; a miss lets it past. The white star and the swing's streak stay out of its way and the number comes 0.14 s later.
- **It protects**: 0.22 s before the blow the spirit steps out in front of the shield, takes it with a jolt and gives way if the blow came through. One with something to give waits for it: Riposte's rapier flies back point first, Mirror, Bastion, Thorns and Frost throw a pack of shards, and the number (or the frost) lands when they do; Endurance's heart, Fortify's anvil and Bulwark's wall stand until the HP is back.
- **It fires as the dice land** (Mana, Flow, Time): the spirit rises over its owner, the crystals fall into their sockets.
- **Words**: the rune's name on a ribbon at the portrait's foot (`DuelNamePlate`), the weapon's in the same place; with both runes in one blow the striker's is above. No "+N ◆", HP comes back as a green number (`Splat.Kind.mend`). Statuses, sets, traits, belts and shields still speak in words.
- **The clock**: a spirit's landing is expected at 0.58 s after the throw and confirmed by the table (`landSpirits`); on a slow phone it waits at the mark.
- Not in the flat lanes of Reduce Motion and not in a guardian's lair: there the words stay.
- Pictures without a phone: `duel-pictures.yml`, scenes `spirits-one,spirits-two`; `film_frames.py` cuts the film by the app's own clock (`[beat]` lines).

**Shouts (2026-12-30, `HeroShouts.swift`, `HeroShouter.swift`, `HeroCryBubble.swift`).** Art: "the heroes also have to shout all sorts of foul lines, with black humour, depending on who strikes and who is winning".

- **What**: 28 to 31 lines a race, in English and Russian: five for a blow, three or four for each of the rest: a crit, struck, the guard held, far ahead, almost gone, won, fallen. A threat, a body, a grim last word, with foul words and without obscene ones. The first set told its horrors as jokes over a counter (a robber, a butcher, an undertaker, a doctor, a cook); it was recorded, heard and turned down the same day: "boring, too positive, too soft, it has to be more brutal". The human hates you, the orc crushes, the skeleton is sick of the living, the demon enjoys it, the beastfolk is hungry.
- **Who hears what**: 37 lines are about skin, guts and blood (`needsFlesh`). A skeleton does not hear them, nor does a monster, which may be of iron, fire or bone. Every moment keeps at least two lines fit for both.
- **When** (`HeroShouter.listen`; Art, of a film with a shout over every blow: "cool, but not every blow, only when there are crits or runes and so on"): a crit 80 %; a blow with a rune in it 50 %, the striker's when it bites, the guard's when it holds; a blow to the head that the guard has stopped 30 %; the first time somebody falls under 35 % of his HP 60 %, the first time somebody leads by a quarter of it 50 %. The first of these in a fight always; in the round after a shout three times in ten of that, in the same round one in eight. A plain hit and a plain block never, unless they are such news. Of the two the striker 60 %.
- **How often**, listened to by 9,000 fights of the server's engine (about ten rounds, twenty blows): 3.9 shouts and an ending without runes, 4.6 with a rune on every third face, 5.1 with one on four of five; against a monster 3.6 to 4.6. Half of the crits, a third of the runes and one plain blow in fourteen are shouted over. The same line of one hero comes back after six or seven fights at the median and seldom before three; lines of the last fights wait their turn (`recent`), but not in a live duel.
- **The same on both phones**: every draw comes from the duel's id, the round and the blow (`StageRNG`) and speaks of roles. Checked on the same 88,000 rounds seen from both seats: no difference.
- **The end has one voice**: the winner's as the last blow lands (the screen lets him finish, two seconds at most), or the loser's on his card: it flies in, he says it, the bubble goes, then it cracks (0.2 s later: the first pieces hold the screen up).
- **Who has a voice**: a hero whose race is known, from his skin if need be. Monsters, the guided lesson and the lair have none.
- **On the screen**: the rival's bubble hangs under his HP bar over the round's ribbon, yours stands over your name on the bare end of the mat; it goes 0.45 s after the last word. Two rows of capitals, Oswald 16, broken after a cry; every line fits so on the smallest phone. The words drop in one by one in 82 % of the voice's time (`ShoutPage.dues`), the last cry is red, a painted blood mark lies on the corner: large after a crit, none when the guard held. The words, the panel and the portrait shake as loud as he is, thirty levels a second read off the recording (`VoiceTrack`); without a recording every word is a blow of its own. The words are one `Canvas`, the panel with its shadow is drawn once. Reduce Motion: all of it stands at once and still; in the flat lanes it hangs under the header, and there the loser has no last words.
- **The voice** starts with the blow and is read off the main thread while the dice fly (`NPCVoice.prepare`). One throat at a time: a later shout waits a second at most, or is not said; the winner lets nobody finish.
- Recordings, cast and the check: `scripts/npc_voice/README.md`, *What heroes shout*. Pictures without a phone: `duel-pictures.yml`, scene `shouts` (the simulator's film has no sound).

**Blood on the board (2026-12-17, prototype 2026-12-16).** Every hit (`hit`, `pierce`, `crit`) sprays blood from the struck portrait back across the board (`DiceTableScene.bloodSpray(at:crit:)`, called from `flyStrike` and from the lunge path when the portrait frame is known): 24 drops (44 on a crit) fly under gravity, and each one that lands leaves a stain; a big splat lands under the portrait. Stains stay for the whole fight (oldest go past 110) and are cleared in `teardown`. Splats are drawn once in code (`DiceBloodSplat`: the prototype's seeded ellipses in three passes, a colour texture plus a grey mask used as the material's opacity), 3 big and 4 small; past the board they fall out of sight.

**Bigger table (2026-12-25).** The mat is framed by the fighters' columns, not by their portraits: it slides under both portraits and stops 14 pt short of the screen's sides. The dice wait right of the portraits (`trayPosition` x 0 / 1, z 2.1 and −1.6); the baked clips still start from the old trays and `Playback.startOffset` eases the die over in 0.2 s. On the table the cue is the ribbon "Hold, shake, flick up" with the chevrons under it, in the middle of the mat.

**Throw cue (`DiceThrowCue`).** Three gold chevrons (52 × 26, 8 pt stroke, dark edge + gold glow) that stay in place while a light wave runs up them, bottom first (1.3 s), and the stack bobs ±6 pt — both continuous, so nothing snaps at the loop seam (the prototype's first version jumped 26 pt each cycle). Under them a FLICK ribbon; the cue's bottom edge sits on the cue point above your tray.

**Type.** Dice fonts lifted to the 16 pt floor: `diceRibbon`, `diceChipTag` 16 (the strike numbers are `diceStrikeNumber` 64 / `diceStrikeNumberCrit` 84 since 2026-12-19). New colours `diceSplatHot`, `diceCritEmber`.

## 10. No waiting at either end of a duel (2026-12-17)

Art: "a long pause before the fight while it loads, and at the end before the modal". The server half is PR #65: the functions moved next to the database (`pdx1`), and `/pvp/match/complete` answers before quests, battle pass and achievements, which now run after the response. The client half:

- **Opening.** The battle screen paints both portraits from cached data on the first frame, as before.
  - **VS slam.** For arena fights (pvp and bot), VS slams onto the table (`DiceVersusSlam`) with `battleStart` and a heavy haptic.
  - **Dice are live at once.** Round 1's dice can be picked up and shaken while `/pvp/match/start` is still in flight (`DiceTableScene.armEarly`, `DiceBattleViewModel.armTableEarly`).
  - **Early flick.** A flick before the roll arrives is queued (`queuedFlick`). The dice keep rattling in the fist (`updateHold`) until `throwRound` brings the faces, then fly with that flick. `throwRound` doesn't call `collect()` while the dice are in the hand.
  - **Connecting pill.** The "Connecting · rolling the dice" pill shows only when the answer is more than 1.2 s late (`showsConnecting`). Reduce Motion (no table) keeps the old flow apart from that delay.
- **Closing.** For arena fights the result screen no longer waits for `/pvp/match/complete`.
  - **At the killing blow**, `finish` puts a provisional `CombatData` on `appState`: winner, final HP, and a one-line-per-side log, so the stars and the near-miss line read right. It also sets `combatSettlingMatchId` and starts the settlement on its own task (`settle`), which leaving the screen can't cancel.
  - **After the 0.8 s KO beat**, `handleTerminal` opens the result screen.
  - **Fast answer.** If the answer came during the beat (the usual case), the screen opens on real data.
  - **Slow answer.** The card opens with `rewardsPending`: the rewards panel is laid out with placeholder values, hidden, under "Counting the spoils…". The real amounts count up when the answer lands (`BattleResultCardView.runRewardsPhase`), and the reward goes on the hero then (`CombatResultDetailView.settleRewards`).
  - **Buttons.** They come in at most 4 s after the rewards were due (`MotionConstants.rewardsPendingButtonsDelay`), answer or not.
  - **Failure.** The card keeps the provisional result and an error toast offers Retry. A 409 means the match was settled already, so the hero is just reloaded.
- **Loot fix.** Dice fights now hand their loot to the result screen (`appState.pendingLoot` from the answer). Before, a dice fight's loot never showed, and a classic fight's old loot could linger.
- **Bosses and Rush** keep their flows: the boss kill overlay already covers the settlement, and the Rush screen applies its own result.
