# Hexbound iOS — SwiftUI Rules

> Parent rules: see root `CLAUDE.md` for architecture, enums, tokens, deploy, git.

## Painted kit «Плита» first (CRITICAL)

Since 2026-12-18 interface chrome is **painted** (Art: "every interface element custom and painted, not only buttons"): the «Плита» kit — `Theme/ForgedKit.swift`, `Views/Components/ForgedSeal.swift`, `Assets.xcassets/ForgedKit` (see *Forged kit* under UI Components). Buttons, tabs, modal and card panels, dividers, progress bars, switches and the loader are kit pieces. Do not hand-roll a new button, panel or bar from shapes.
Other painted families (Art's sign-off each): reward card frames, item card frames, item slots (`Assets.xcassets/ItemSlots`, see *ItemCardView*), portrait frames + the iron round ribbon, forged HP bars (`Assets.xcassets/HPBars`), the talent tree's node frames, lane banners and vault backdrop (`Assets.xcassets/TalentTree`), the notification ribbon and its pieces (`Assets.xcassets/Herald`, see *Notifications*), the effects of a blow (`Assets.xcassets/FX`, see *Duel strike effects*).

## Ornamental Design System

The pure-SwiftUI ornamental system (primitives in `OrnamentalStyles.swift`) draws what has no painted piece yet: hand-rolled modals, HUD cards, rings, rarity cards. It is being replaced screen by screen — when you touch such a surface, move it to the kit (`.modalOverlay()`, `.panelCard()`, a shared button style) rather than adding ornaments.

**Components:**
- `RadialGlowBackground` — replaces flat `bgSecondary` fill. Always use for panels.
- `BarFillHighlight` — top-edge shine. **All code-drawn progress bars** (XP, Stamina, progress) via `.overlay(BarFillHighlight(cornerRadius:))`. HP bars are the painted forged bars (below).
- `DiamondDividerMotif` — center motif for dividers
- `CornerBracketOverlay`, `CornerDiamondOverlay`, `SideDiamondOverlay` — corner/edge accents
- `InnerBorderOverlay` — inset gradient stroke
- `SurfaceLightingOverlay` — top-bright/bottom-dark convex effect
- `DoubleBorderOverlay`, `ScrollworkDivider`, `FiligreeLine`, `EtchedGroove` — structural

**Convenience extensions (prefer these):**
- `.cornerBrackets()`, `.cornerDiamonds()`, `.sideDiamonds()`
- `.innerBorder()`, `.surfaceLighting()`
- `.doubleBorder()`, `.etchedGroove()`, `.premiumFrame()`
- `.ornamentalFrame()` — combo of all

**Standard panel pattern:**
- `RadialGlowBackground(baseColor: .bgSecondary, glowColor: .bgTertiary, glowIntensity: 0.4, cornerRadius: LayoutConstants.cardRadius)`
- `.surfaceLighting(cornerRadius: cardRadius, topHighlight: 0.08, bottomShadow: 0.12)`
- `.innerBorder(cornerRadius: cardRadius - 2, inset: 2, color: borderMedium.opacity(0.15))`
- `.cornerBrackets(color: accent.opacity(0.3), length: 14, thickness: 1.5)`
- `.shadow(color: bgAbyss.opacity(0.4), radius: 6, y: 3)`

**Standard modal pattern:** Same as panel but: `modalRadius`, topHighlight 0.10, bottomShadow 0.16, brackets length 18 + cornerDiamonds, dual shadow (accent glow + bgAbyss).

**Exceptions:**
- Circle shapes (XP rings, stat rings): use `RadialGradient` directly
- Flat `bgSecondary`: HubView background, ScreenCatalogView (dev)
- `Color.white`/`.black`: ONLY in ornamental overlays at 0.06–0.08 opacity

**Press state:** `.brightness(-0.06)` not `.opacity(0.85)` on code-drawn surfaces. Kit buttons swap to their painted pressed plate instead.
**Shadows:** Always dual — type-colored glow + dark `bgAbyss`. Never single flat shadow.

## GPU Performance (CRITICAL)

- **`.compositingGroup()`** MANDATORY after 2+ ornamental overlays. `CardStyles` and `ornamentalFrame()`/`premiumFrame()` include it. Custom stacks — add it yourself.
- **`.drawingGroup()`** for heavy Path/Canvas views (FortuneWheelView).
- **`.repeatForever` animations** MUST stop on `.onDisappear` — NavigationStack keeps views in memory.
- **Damage popups** capped at 5 concurrent.
- **The city is unpacked by `CityArt.prewarm()`** (textures and pipelines, off the main thread) while a ceremony or the splash plays. New way into the hub = call it there too. The buildings' portraits (`building-*`, for the locked card, the unlock ceremony and the level-up window): at most 900 / 600 / 300 px for @3x / @2x / @1x — run `python3 scripts/hub_building_sizes.py` (2026-12-22).
- **Waits are measured by `PerfTrace`** (launch, openForge, forge, forgeToHub, gateToHub, fightOpen): `begin` at the tap, `arrive` when the screen is there. Console line `[perf] …` gives the time and the longest frame.
- **Cache-first pattern:** Show cached data → loading only if empty → fetch background → update UI. TTLs: quests 60s, achievements/battlepass 120s, shop 300s, opponents 30s.

## Radius Scale (CRITICAL)

All `cornerRadius` MUST use `LayoutConstants` tokens. Never hardcode.

- `radiusXS` (3), `radiusSM` (6), `radiusMD` (8), `radiusLG` (12), `radiusXL` (16), `radius2XL` (22)
- Aliases: `cardRadius` (12), `panelRadius` (8), `modalRadius` (16), `buttonRadius` (8), `heroCardRadius` (12), `widgetRadius` (12), `arenaCardRadius` (16)
- Exception: circle skeletons use `width/2`

## Shadow System

Always use dual shadows: accent glow + dark depth. Never single flat shadow.

**Presets** (in `OrnamentalStyles.swift`):
- `ShadowDepth.text` — radius 2, y 1 (stat rows, labels)
- `ShadowDepth.panel` — radius 4, y 2 (light panels)
- `ShadowDepth.card` — radius 6, y 3 (standard cards) ← **most common**
- `ShadowDepth.elevated` — radius 8, y 4 (elevated surfaces)
- `ShadowDepth.modal` — radius 32, y 8 (heavy modals)

**Convenience modifiers:**
- `.cardShadow()` — bgAbyss card depth (replaces inline `.shadow(color: bgAbyss.opacity(0.4), radius: 6, y: 3)`)
- `.subtleShadow()` — bgAbyss text depth
- `.dualShadow(glowColor:glowRadius:depth:)` — accent glow + depth in one call
- `.depthShadow(.card)` — depth-only (no glow)
- `.badgeCapsule(color:)` — padded capsule with tinted fill + stroke

## Icon Size Scale

| Token | Value | Use |
|-------|-------|-----|
| `iconXS` | 12 | Micro icons, status dots |
| `iconSM` | 16 | Pill icons, badge icons |
| `iconMD` | 20 | List row icons, nav icons |
| `iconLG` | 24 | Action icons, toolbar |
| `iconXL` | 32 | Empty state, fallback |
| `icon2XL` | 48 | Hero icons, celebration |

## Opacity Scale

| Token | Value | Use |
|-------|-------|-----|
| `opacityMicro` | 0.04 | Very subtle backgrounds |
| `opacitySoft` | 0.08 | Shimmer, highlights |
| `opacityLight` | 0.12 | Pill backgrounds |
| `opacityMild` | 0.15 | Border accents |
| `opacityMedium` | 0.25 | Rarity glows |
| `opacityStrong` | 0.40 | Glow shadows |
| `opacityHeavy` | 0.60 | Strong overlays |
| `opacityDense` | 0.75 | Modal backgrounds |
| `opacityOpaque` | 0.85 | Heavy backdrops |

## Motion System (CRITICAL)

**Always use the unified Motion System** for animations, haptics, and micro-interactions. Never hardcode animation durations or haptic calls.

- **Timing**: `MotionConstants` (`Theme/MotionConstants.swift`) — 5 speed tiers (instant/fast/normal/reward/epic), easing presets, shake/progress/reveal constants
- **Ceremony phases**: `navigationDelay` (0.15), `ceremonyPhase1` (0.3) → `ceremonyPhase5` (1.6), `ceremonyButton` (1.8), `ceremonySlow` (2.5)
- **Haptics**: `HapticManager` (`Theme/HapticManager.swift`) — `@MainActor enum`, static methods. Compound patterns: `.victory()`, `.defeat()`, `.legendaryReveal()`, `.rankUp()`, `.shake()`, `.coinCascade(count:)`
- **Modifiers**: `.staggeredAppear(index:)`, `.glowPulse(color:intensity:isActive:)`, `.breathing(scale:isActive:)`, `.shimmer(color:duration:)`
- **Components**: `NumberTickUpText` (animated counters), `RewardBurstView` (particle burst with `BurstStyle` enum), `SeasonSummaryModalView`, `EventBannerView`
- **Combat events**: `CombatViewModel.CombatEventType` enum → `CombatDetailView.handleCombatEvent()` for differentiated shake + haptics + crit flash
- **Modal queue**: `AppState.enqueueModal()` / `.presentNextModal()` / `.dismissXxxModal()` — prevents overlapping modals
- **Slam overlay pattern**: For dramatic text reveals (VS, BOSS FIGHT), use: `scaleEffect(from→to)` + opacity + dimmed background + `DispatchQueue.main.asyncAfter` phase chain. Always pair with `HapticManager.heavy()`.
- **Gate ENTER (hero select → hub)**: the hero select stands before the shut city gate (`GateScene` in `GateArrivalBackdrop.swift`, layers `CityGate/citygate-*` laid out by `CityGateLayout`; 2026-12-26, Art: "не каменная стена, а решётка ворот… или ворота": it replaced the crypt wall and the rift with its two full-screen shaders). ENTER first **loads behind the shut gate** (2026-12-27, Art: the avatar must not fly off "until everything has loaded properly"): `CharacterSelectionViewModel.beginLoading` / `waitForWorld` take `game/init`, `CityArt` and `GateArt`, 8 s at most; the hero keeps his seat, the portcullis jumps on its lock (`strainAtGate`), a ribbon says so. Only then the gate opens (`GateRift` timings, `CharacterSelectionView.openGate`): the card fades from its seat (it never flies into the gate: **the hero has one flight, city → medallion**), the portcullis is hauled up in four heaves, the door leaves behind it swing in on the arrival's own square (`bg-arrival-city`: **the hub's own places**, the eight-sided arena, the red fountain, the shop, the dead god; 2026-12-28, Art: "не наша арена, а какой-то Колизей"; no city that is not on the hub), crows burst out, the camera goes in. No shader, no per-frame body: each beat flips a value of `GateMotion` inside `withAnimation`, from one task that is cancelled if the entry fails. It ends on its flash at 1.88 s, and the picture **stands on that flash until the hub is mounted and the main thread is free** (2026-12-25; before that the hub was built while the hero spun in the air and he hung there); everything ENTER shows is unpacked on the gate screen by `GateArt.prewarm()` and `CityArt.prewarm()` — new art in the ceremony goes into `GateArt.names` (the gate's own layers are on the screen from the start); then `GateArrivalOverlay` (root-owned, `AppState.gateArrival`, its beats counted from `GateRift.flash`) — portal P2, 2026-12-19, on the square past the gate, with no second arch to walk through: the hero in his frame (`HeroDollPortrait`) flies out of the light, lands with `fx-ring` / `fx-dust` / `fx-sparks` and a kick, and flies into the hub medallion (`AppState.heroMedallionFrame`, reported by `UnifiedHeroWidget` on the hub). No title text. Daily Login waits until it has landed. Exceptions to the no-scale rule, on purpose (Art approved the prototype): the camera goes through the arch, the crows grow as they pass. Reduce Motion: the gate stays shut, the still framed hero on the flash. On a simulator without a Mac: scene `gate` of `.github/workflows/duel-pictures.yml`; `scripts/film_frames.py` prints ENTER frame by frame into the job's log. Layers, prompts and jobs: `scripts/gate_portcullis_assets.py`, `docs/08_prompts/GATE_SLOT_PROMPTS.md`.
- **Duel stage** (`Views/Combat/Dice/DuelStage.swift`, 2026-12-20, Art: "so the win or the loss is really felt"): an arena duel on the 3D table opens behind a painted curtain (`DuelCurtainIntro`, `DuelStage/duel-curtain` + `duel-curtain-right` mirrored, `duel-valance`: rotten, burnt through and bloody since 2026-12-25) with both hero cards (`DuelStageCard` = the gate / arena-deck card); it parts at 1.15 s and the cards fly into the portraits (`vm.portraitFrames`) and are swapped for them in one frame by the end of the flight itself, never by a timer (two portraits were seen at once); no per-frame body — each beat flips a state in `withAnimation`, cards and VS are pre-rendered images with baked shadows, the drapes carry no live shadow (it stuttered on device); the 2D lanes keep the VS slam. Every fight ends with `DuelFinaleOverlay` (a felled boss too, over his pit: `BossFinale`): the loser's portrait flies out as its card, cracks, is torn apart in real 3D (`DuelShatter3D.swift`: the card rendered to a texture and cut along an impact fracture inside the frame's painted outline, `CardOutline` — never a rectangle, the frames have wings and transparent margins — into solid slabs with glowing broken edges; bullet time, a few pieces pass the camera, `DuelBlast.motion` is the one clock for pieces, fire and sparks) by the **winner's class** (`DuelElement`, shader `DuelExplosion.metal`, Art 2026-12-23: warrior fire, assassin poison gas with bubbles, warlock arcane vortex with rune circles, guardian storm), and the loser's race hangs in the air after (`DuelRemains`: souls, blood, embers). No sprites in the blast; behind it, for a boss only since 2026-12-25, the stands (`DuelCrowd.swift`, painted regulars `DuelCrowd/crowd-<who>-cheer|boo`; an arena duel has its own people at the sides, `DuelStands`): they peek, duck from the blast, then cheer until the horn, with `crowd_cheer`; the flat Canvas shards are the fallback). **A win ends under the emblem** (`VictoryEmblem.swift`, 2026-12-26, Art: "it has to be like a coat of arms"; arena and boss alike, it replaced the VICTORY banner and the SLAIN stamp): the horn, crossed swords, He Who Remembers, the banner with VICTORY painted on it, three pennants with the rounds / dealt / taken, the player's own two dice of the match, and the townsfolk of `DuelStands` cheering in three rows along the lower edge (`VictoryCrowd`, Art 2026-12-27; it replaced the five peoples on their knees). One `Canvas`, a pure function of the time; its beats are the beats of `victory_horn.caf`, so `battle_victory` stays silent on the table. Prompts: `docs/08_prompts/VICTORY_EMBLEM_PROMPTS.md`. **A loss ends under its own emblem and in the coffin** (`DefeatEmblem.swift`, 2026-12-31, Art: "the same great ending as when I win, only a bad one; now it is just a modal"; it replaced the dropping banner with a typeset word, `DuelBannerDrop`): the victory's arms on the same beats with everything coming down. The horn sags, the swords fall points down, He Who Remembers rises all the same, the burnt banner with DEFEAT painted on it drops on its chain and hangs crooked, burnt pennants with the same three numbers, the player's own two dice split, ash, crows, the townsfolk in their boo throwing tomatoes at the eyes; then the world goes away, the coffin's walls come up round the screen (`DefeatCoffin`, `defeat-coffin-inside`), six lean over the rim, the lid comes down and four nails put the light out. One `Canvas`, a pure function of the time; its beats are the beats of `defeat_knell.caf` (one file from the knell to the last nail, mixed from the game's own takes by `scripts/sfx/defeat_knell.py`: change the beats and the mix together), so `battle_defeat` stays silent on the table and the result card after it says nothing (`AudioManager.defeatHasJustSounded`: **one loss, one knell**). Prompts: `docs/08_prompts/DEFEAT_EMBLEM_PROMPTS.md`. `DiceBattleViewModel.emblemDuration` (5.9 s, a win and a loss alike; `finaleDuration`, 4.4 s, is the lair's) holds the screen, then the result opens; when the loser has last words (`Finale.lastWords`, see *Heroes shout*) his card stands whole in the middle until he has said them, the clock of the finale stands with it, and the screen is held so much longer (`DuelFinaleOverlay.wait`). Leaving an arena duel = defeat: the iron flag button left of AUTO → `DuelLeaveConfirm` → `vm.forfeit()` → `POST /api/pvp/match/forfeit`, the same finale with "You left the fight". Reduce Motion: no curtain, no shards, the still emblem fades in (a lost one without its coffin, with `battle_defeat` for the knell). Prompts: `docs/08_prompts/DUEL_STAGE_PROMPTS.md`.
- **Live duels** (`docs/06_game_systems/LIVE_DUELS.md`, 2026-12-29, Art: "in real time when the player is online; the call comes up as a widget under the hero's widget; there has to be a screen where you wait for the rival"): a challenge or a friend's duel is fought by both players when the one called is in the game. No socket: the app says "I am here" every few seconds (`LiveDuelCenter`, the root's `LivePresenceClock`) and asks about the table while it waits. **Shut until the server's `live_duel` flag opens it for both players** (`backend/src/lib/game/live-flag.ts`): the app has no switch of its own and must not grow one, it does what the answers say (`defenderOnline`, `online`, `live`, `calls`, `every_ms`).
  - **The call** is the first banner under the hero's widget (`LiveCallBanner`: the challenge banner's own strip with a fuse, `LiveFuse`; the LIVE tag stands by the fuse, the two lines of words have the whole width); away from the hub it comes down on the ribbon. Fight sits the hero down, Not Now tells a waiting table at once.
  - **The wait is the hall** (`LiveDuelHall` over the duel's shut curtain, the same day, Art: "the waiting hall before the fight, with He Who Remembers"): a cellar, the player's piece on its stone and the rival's shadow on the other; when he comes the wall bursts and He Who Remembers spits him onto his stone; both say Ready (a torch each), whoever keeps silent is taken and his shadow fights; 3, 2, 1, the hall goes and the curtain parts as before. The model holds the stage (`HallStage`, `showsHall`, `sayReady`), the view plays scenes and owns no rule, `LiveHallStage` is the painting (stage of 402 x 874 points; `LiveHallLayout`; what flies is one `Canvas` that runs only while something does). A scene's length is the model's (`hallBreakIn`, `hallTaken`): change the two together. The titan's face layers share one box with `scripts/live_hall/build_assets.py` (`FACE`). An app without the hall on either side: the server begins the fight as he sits down, and the hall only waits. A screen comes to a live duel by opening it (`challengeId` / `friendCode`: the server says whether a chair is kept), by `LiveDuelEntry.join` (a table that waits) or by `.call` (a challenge I sent).
  - **The duel is `DiceBattleViewModel`** with three calls swapped (`isLive`): `/pvp/live/act`, `/pvp/live/lock`, then `/pvp/live/round` until both have said FIGHT. A change stays hidden from the rival until the clash. Who waits for whom is a tag by the rival's Focus, READY / CHOOSING (`rivalSign` in `DiceBattleView`): the round's ribbon drops its phase on a phone, so a sign that lives only there is never seen. Do not build a second duel screen for it.
  - **Nobody waits for somebody who is gone**: a chair not taken, a round let run out twice, a fighter who gets up: the server's hand ("his shadow") fights on. The far seat leaves without a defeat (`vm.sitsAtFarSeat`); the table's owner leaves as from any duel.
  - The same match, the same stakes and pay as the duel fought alone: never count anything of it in the app.
  - Pictures without a server: `DUEL_PREVIEW=live` (the hall's stops too; `LiveDuelHall.previewHoldsAt` holds a scene at one beat for its picture).
- **Stands beside the table** (`Views/Combat/Dice/DuelStands.swift`, 2026-12-25, Art's canvas): arena duels only (`vm.stands`, nil in dungeons and with Reduce Motion). One solid block of the five races behind a rail on each side, a third past the edge (40 pt show), people drawn over the rail, in one `Canvas`; faces are cut from `DuelStands/stands-<race>` (10 people × calm / roar / boo) once, off the main thread. `react(from:landed:crit:)` on every blow: your race cheers you, the rival's him (one race for both: left stand yours, right his), the other three roar at hits and boo blocks. **Greens fly only after a crit**, about 2.5 s, (`vm.pelt`), at whoever let it through, never from his own race; the thrower leans out lit gold, the rest dim. Splats stay until the next throw. The fight's news and the throw hint lie on a ribbon in the middle of the mat (`DuelNewsRibbon`, `DiceThrowCue(says:)`), never in a fighter's column. The mat is framed by the columns (`matTop` / `matBottom`), the portraits reach over it.
- **Life at the gate** (`GateLife.swift`, directed by `CharacterSelectionView.liveAtGate`, 2026-12-30, Art): over the still hero select a rat runs along the bottom edge under the buttons; somebody breaks in from the city side, twice three blows, the second time harder (`wall_knock`, grit falls); a goblin lamplighter flees with a torch along the bottom edge behind the buttons (face and torch over them, feet under them) and the gate shows out of the dark only where his fire is, and a beast gallops after him in the dark, a dim shape in its own faint blue light, eyes and blood burning (one take, panned along with them: `gate_chase_right/left`, `scripts/sfx/gate_chase.py`, faded out by ENTER) (`GateRunner`, `GateBeast`, `GateLifeScene.torchbearer`); 4–7 s of rest. No onlookers from the edges (Art did not like them). Behind the cards, no touches, no haptics; a clock runs only while something moves. The knock and the chase are heard three times a visit, then only seen. Off with Reduce Motion or Weather off, under another page, and from the tap on ENTER. Frames: `scripts/gate_rat_frames.py`, `scripts/gate_runner_frames.py`, `scripts/gate_beast_frames.py`.
- **Title scene** (`Views/Auth/Title`, 2026-12-27, Art's canvas "Hexbound: новый вход"): `TitleScene` is a pure function of the time that lays about a hundred layers (`TitleDraw`), `TitleRenderer` + `TitleScene.metal` draw them into one Metal layer, `TitleStage` owns the clock, the camera (`shot`) and where he looks. Positions are points of a stage 393 wide; a screen shorter than 780 of them lifts the door and the five (`lift`). `TitleBackdrop` is the way to put it under a screen. Every state of the sheet is `TitleSignIn.Face` / `SignInNotice`; pictures: `DUEL_PREVIEW=title`. Reduce Motion: one drawn moment. Touched, he roars: `titanRoar` (`scripts/sfx/titan_roar.py`), the theme ducked for `.roar`. Art and job ids: `docs/08_prompts/TITLE_SCENE_PROMPTS.md`.
- **Title crest** (`HexboundCrest`, `WelcomeView`; 2026-12-19, Art: "lots of animation, everything moves, made of different assets"): after it assembles the crest idles on one `TimelineView` clock — the motto ribbon waves (`CrestRibbon`, Metal `ribbonWave` / `ribbonShade` in `HexboundCrest.metal`), the rigged bony hands drum and grip (`CrestHands`, pieces from `scripts/crest_hand_rig.py`), and every 9 s a paid hero skin presses out of the slate behind the wordmark, cracks it and sinks back (`CrestSoul`). The motto is typeset (`DarkFantasyTheme.crestMotto`), never painted. The soul's skins are a fixed list in `CrestSoul.order` — keep it to bundled `PremiumAvatars`. Reduce Motion: assembles with fades, then holds still. Numbers and job ids: `docs/08_prompts/CREST_LAYERS_PROMPTS.md`.
- **Boss flow** (2026-12-20, canvas boards Б1–Б6; Art: "a cool animation like the hero forge, not just circles", "not a crossed-out boss"): `BossIntroOverlay` (Б3, before a fight: the silhouette rises and takes its colour, the name slams onto a gold plate, FIGHT!, ~2.9 s), the boss's finale (`BossShatterOverlay.swift`, after the killing blow in the dice duel; Art, 2026-12-24: "he should blow up like in the arena, his card, and the same cheering crowd"): the duel's `DuelFinaleOverlay` with a `BossFinale` — his own card (`BossFinaleCard`: the level's frame, his pit, the figure), the same 3D burst by the winner's class, the stands, then the victory emblem like any won duel), `BossAwakeningOverlay` (Б5, replaces the unlock ring when the victory card's CONTINUE closes it: redone 2026-12-24, Art: "scarier and nastier", no stock cracks, stars or rings — the boss rams its seal from behind, a chain snaps with each blow, the seal bursts into oil and wax whose hollow core flies over the camera, eyes in the dark, it lands and the ground breaks, 3.65 s to FIGHT NOW / LATER; it then breathes, an exception to the no-scale rule on purpose; pieces `fx-boss-*` from `scripts/boss_awakening_cut.py`, sounds from `scripts/sfx/boss_awakening.py`; a real boss reached without a victory card awakens on the first tap for his dossier, and LATER opens it: `openDossier`, `hasPlayed(for:)`; the old "NEW CHALLENGER" overlay is gone since 2026-12-27, and in a living dungeon the dossier plays nothing, he has already burst into his room). Each runs on one `TimelineView` clock with the `Cine` helpers (`Views/Dungeon/BossCinematics.swift`): every piece reads its state off the time, a tap skips, Reduce Motion shows the last frame, cues (haptics, SFX) run on one task cancelled on disappear. The dungeon screen and the dossier stand the boss in its pit (`BossPitBackdrop`: `bg-pit-<dungeon id, hyphens>`, one per dungeon; a dungeon added without one falls back to its trail lair). The victory card (`DungeonVictoryView`, 2026-12-24, Art: "it should be clear what matters: the thing you got") puts the drop first: the item large on rays of its rarity over the empty pit, its name, what it changes against the worn piece, EQUIP when it is better, and a tap opens its `ItemDetailSheet`; gold and XP are one slim line, and progress and the next boss are not repeated there. Prompts: `docs/08_prompts/BOSS_FLOW_PROMPTS.md`.
- **Rules**: Haptic = special moments only (never on scroll/passive). No persistent particles (exceptions, where nothing is read through them: `AmbientStormView`, the ambient storm on the title screen; `HexboundCrest`'s embers, drawn behind the wordmark and the motto; `ForgeBackdropView`, the origin scene behind the Hero Forge, with the race's own heroes around the card on the Origin step (`ForgeRaceCrowdView`: six bundled looks on three parallax layers, `ForgeCrowdCast` lists them, positions assume the avatar grid); the gate's `GateForgeCard`, its forge embers; `GateAmbience` in `TutorialView`, the Gate of Trials backdrop, embers and fog behind the seals; the arena's living pit (`Views/Arena/Pit`), behind and below the deck; `ShaftMotes` in `DungeonShaftView`, in front of the paintings and gone before the dock). No shimmer on prices. Respect `MotionConstants` speed tiers.

## Animation Rules (CRITICAL)

### NO SCALE ANIMATIONS
Never use `.scaleEffect()` for press feedback, pulsing, breathing, bounce, or appear/reveal. Use `.opacity(isPressed ? 0.85 : 1)` instead. Static `.scaleEffect(0.8)` for sizing and `.scaleEffect(x: -1)` for mirroring are OK. Particle effects (RewardBurst, CoinFly, VFX) are exempt.

### SwiftUI Looping Animations
When using `.repeatForever()` on value-driven animations (offset, rotation, opacity, scale):
- **Back-and-forth effects** (shimmer sweep, breathing glow, pulsing scale): ALWAYS use `autoreverses: true`. With `autoreverses: false` the value snaps back causing a visible jump.
- **Continuous rotation** (spinning icons, border glow angle): use `autoreverses: false` — rotation 0→360 wraps naturally.
- **Rule of thumb**: if start ≠ end creates a visual discontinuity (e.g. offset -1.2 → 1.5), you MUST autoreverse.
- Never use `.delay()` with `.repeatForever(autoreverses: false)` on position/offset — the delay fires only once, then the snap repeats every cycle.

### Fight Button Style
`FightButtonStyle` — the ember plate, **no animation**. The press is the painted pressed plate and the light under it. No shine overlays, `scaleEffect`, breathing, or `.animation()` modifiers.

### Glow Effects
Tap-only, not idle. Default `opacity: 0`, `shadowRadius: 0`. Only glow on `.isPressed`.

## SFX Sound System (CRITICAL)

**Always use `SFXManager` for sound effects.** Never use `AVAudioPlayer` directly for SFX — only `AudioManager` handles BGM.

- **Manager**: `SFXManager.shared` (`Persistence/SFXManager.swift`) — `@MainActor` singleton, pooled `AVAudioPlayer` instances (polyphonic), auto-caching, respects `sfxVolume` and `isMuted` from `SettingsManager`
- **Catalog**: `SFX` enum (same file) — all available sound effect keys. If a WAV file is missing from bundle, playback is silently skipped (no crash)
- **Audio files**: `Resources/Audio/SFX/*.wav` — 16-bit 44.1kHz WAV, dark fantasy style
- **Combat mapping**: `SFX.from(vfxType:)` maps `VFXEffectType` → `SFX` enum case. Always call SFX alongside VFX triggers in `CombatViewModel.animateTurn()`
- **UI sounds**: every shared button style already triggers its SFX on press (`ForgedButtonChrome` in `ButtonStyles.swift`). `TabSwitcher` triggers on tap and swipe.
- **Adding new SFX**: (1) Add `.wav` to `Resources/Audio/SFX/`, (2) add case to `SFX` enum, (3) add to `project.pbxproj` (PBXBuildFile + PBXFileReference + PBXGroup + PBXResourcesBuildPhase), (4) call `SFXManager.shared.play(.newCase)` at trigger point
- **Preloading**: `SFXManager.shared.preload([...])` on screen appear for latency-critical sounds (combat preloads all hit/block/miss)
- **The victory fanfare** (Art, three times by 2026-12-26: "trumpets where nothing is happening"): `battle_victory`, `epic_horn_fanfare`, `seal_stamp` and `ui_level_up` are **one file**, four seconds of brass. Whatever the name says, playing any of them is playing the trumpets. They are for a win and nothing else: an achievement claimed, a level, a rank, prestige, a run or a dungeon finished. For a stamp use `.stampSlam` / `.waxStamp`, for a button `.uiConfirm`, for a step or a right answer a sound of that thing. **One win, one fanfare**: a won fight on the table sounds once, with the emblem's horn (`victory_horn`, `DuelFinaleOverlay`); the cards that open after it (the arena's result, a boss's spoils) ask `AudioManager.shared.playVictorySting()` / `victoryHasJustSounded` and stay quiet. The deeds page (`Resources/Deeds/s`) has its own copies of the game's sounds: its `seal_stamp.mp3` is the wax stamp and its `battle_victory.mp3` the page's win chime, not the fanfare; keep them so when the prototype is copied in again. Gate: `python3 scripts/check_fanfare.py` (CI job "Victory Fanfare Only Where Something Is Won") holds the list of places; `--report` prints it.
- **Rules**: SFX on meaningful interactions only (never scroll/passive; the one passive exception is weather — `.thunderRumble` with the lightning of the hub storm, of the open world's storm and of `AmbientStormView`). Pair with `HapticManager`, not replace. Keep files short (< 1s UI, < 0.7s hits). Respect `isMuted`.

## Stat Colors — Unified Gold Palette

All stat UI uses gold palette — never per-stat rainbow.
- `statBoosted` (goldBright), `statBase` (goldDim), `statBarFill` (gold)
- `statBarColor(value:base:)`, `statBarGradient(value:base:)`, `statColor(for:)`
- Legacy `statSTR`/`statAGI`/etc. are `@available(*, deprecated)`

## Art Style

- Style: pen and ink, bold outlines, muted earth tones, grimdark dark fantasy
- Start: `Pen and ink illustration of...`
- End: `isolated on white background, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, no blur, no glow, no fog, no text`
- Full guide: `Hexbound/ART_STYLE_GUIDE.md`

## Asset File Naming (CRITICAL)

**No spaces, colons, or special characters in asset filenames.** macOS silently allows them, but they cause issues with Xcode, git, and CI.

- **Images**: lowercase with hyphens: `hub-bg-3.png`, `boss-arena-warden.png`
- **Audio**: lowercase with hyphens: `stray-city.mp3`, `arena-pvp.mp3`
- **Never**: `Hub bg 3.png`, `Arena : PvP.mp3`, `image 12.png`
- After renaming, update ALL references: `project.pbxproj`, Swift string literals (`AudioManager.shared.playBGM("...")`)
- Every `icon-*` asset is pen-and-ink since 2026-11-15 (the casual/cartoon set, `icon-gold-mine` included, was redrawn) — see `docs/08_prompts/ICON_SET_PEN_INK_2026-11-15.md` for the prompt and ingest settings

## Asset Images: xcassets Imageset (CRITICAL)

When adding a new image to the iOS app:
1. Create an `.imageset` folder inside `Resources/Assets.xcassets/` (e.g. `shopkeeper.imageset/`)
2. Copy the image file into the imageset folder
3. Create a `Contents.json` with the correct `filename`, `idiom: "universal"`, and scale entries
4. Reference in code as `Image("shopkeeper")` — the name matches the folder name (without `.imageset`)
5. Use `UIImage(named:) != nil` guard for safe fallback

Do NOT place raw images in random project folders and reference them by path — they won't load at runtime.

## Swift Concurrency

- Types accessing `@MainActor`-isolated properties MUST be `@MainActor`
- `L10n` enum is `@MainActor`
- `[weak self]` ONLY in classes (ViewModels, Services). SwiftUI Views are structs — no capture list needed.

## UI Components

### UnifiedHeroWidget
Character summary display. Contexts: `.hub`, `.arena`, `.dungeon`, `.hero`, `.world`. Never create inline character displays.
- `.world` (2026-12-26, Art: "the hero's widget with all his resources on top of Adventures, as on the hub") is the hub's layout over the open world: gold, gems and stamina, no fade of its own (`OpenWorldView.scrims` is behind it). There the widget is also where a deed's spoils land: the gold and gems counters are the screen's wallet (`MedallionChipIcon` reports `wallet-gold` / `wallet-gems` and hops with every coin, the numbers wait for `CurrencyFlightCenter.offset`), the medallion is `FlightAnchors.hero` and swells when something lands on it. On the hero's screen it is the wallet too (`.hero`), and the bag has no currency row of its own. The hub's widget is not a wallet: coins there still go to a screen's own `HeroPurse`.
- Gold / gems / stamina are counters on the kit's smoke plate (`medallionChip`, 2026-12-26, Art: "в стиле игры"; the code-drawn capsules are gone, do not bring them back): they stand in one row over the HP bar, right of the medallion (`MedallionCounter`, 2026-12-27; no words on them, VoiceOver says the names). Keep the plate at 30 pt.
- Deprecated: `HubCharacterCard.swift`, `HubCharacterCardWrapper`

### HeroIntegratedCard
Equipment-first layout on the Hero page (HERO tab) and on another player's profile: the slots around the big hero, no card under them.
- Component: `Views/Components/IntegratedCharacterCard.swift` (generic: your hero, and someone else's on a profile)
- A guest sees `GuestOathBanner` above the card (2026-12-23, Art: "компактнее и заметнее"): one 64 pt parchment strip (`scroll-parchment`), the unstamped wax seal (`guest-oath-seal`, cut from the oath scroll, Higgsfield `5ab0e3d8…`), two lines in ink and a gold "Sign Up" plate; the whole strip is the button and opens `AppRoute.upgradeGuest`.
- The card's hall painting is taller than the card and `.clipped()` does not clip touches: a `scaledToFill` background takes `.allowsHitTesting(false)`, or it eats the taps of its neighbours.
- STATUS tab (the armory, 2026-12-19, canvas boards Ст1 / Ст2): stat points → grouped stats → prestige → respec / buy points → ARENA → DERIVED → GEAR BONUSES → session stats. Section headers are `StatGroupHeader` (kit rail + `ForgedTag`). Each stat is a forged plate (`HeroStatsTab.statCell`): the stat's sign in the round socket (`ForgedIconPlate(.round)`), name (tap = what it does), class MAIN tag, the total, `ForgedProgressBar(base:)` (base dim, gear bright, one scale for every plate), base + gear and its effect; while points are being spent a row under it holds − / what a point gives / +. ARENA: tier crest, tier + streak tag, rating, the bar to the next tier with its crest, wins / losses / win rate plaques. DERIVED: one ledger on a forged panel. GEAR BONUSES: `ForgedTag`s with stat signs.
- Sticky tabs above ScrollView; unspent points show as "+N" on the kit's red stud (`fk-stud`) over the STATUS tab. Header: no nav bar and no title (Art, 2026-12-27) — the hub's own `UnifiedHeroWidget` (`context: .hero`), its medallion showing the place it leads back to (`HeroPlace`, City or Map). Open the hero only with `appState.openHero(from:)` and leave with `leaveHero()`; Settings is a circle in the hub's right rail
- **EQUIPMENT tab**: the hero stands big behind the slots (`HeroStage`, as on the Appearance screen; `IntegratedCharacterCard(stage:)` drops its card and its framed portrait), the other tabs keep `ScreenBackdrop(image: "bg-armory")`. A tap on a slot filters the bag to it (`pickedSlot`, `HeroFilterBar`, `InventoryViewModel.shelf(for:)`: worn, strongest, not wearable yet); an empty slot with nothing for it opens the Shop. A slot the bag can better glows green with `ItemSlotMark(.better)` (`betterSlots`, the same `totalPower` rule as the bag's arrows). Putting a thing on: `putOn` flies it into its slot (`HeroGearFlight`) and the hero shows what it gave (`HeroGain`), so no "Equipped" toast
- Universal slots: `amulet` accepts amulet OR necklace; `relic` accepts relic OR accessory OR weapon off-hand

### Appearance (the wardrobe)
`Views/Profile/AppearanceEditorDetailView.swift` + `AppearanceStage.swift` (2026-12-23, Art: "the hero is the main thing here, not a small avatar on the left"; canvas "Appearance, герой в центре"). **The hero is the screen**; LOOKS, FRAMES and HALLS dress one stage.
- **Stage:** `AppearanceRoom` (`HeroClassScene`: the hall tried on or worn, else the class room, lit in the look's rarity except on HALLS) behind the whole screen; `AppearanceHero` bare and wider than the screen, or on FRAMES whole in the frame tried on. A swipe over him = the next thing in the strip.
- **Name plate** over his chest: `ForgedTag` (rarity, or where it comes from), the name in title case; body type and dice beside it on LOOKS only. Race bonuses are not shown: they belong to the race, not to a look.
- **Strip** (`AppearanceStrip`): one row of painted item slots, owned first, then the shop by rarity; price on the shelf, gold E while worn, padlock on trophies and level halls. No filter tabs — do not bring them back. The order holds while the player buys and equips. Frames and halls take a slot rarity from their price (`ItemRarity.forPrice`).
- **One button:** Buy for (gems on amethyst, gold on gold) / Equip / Equipped / how to earn it. Every purchase (look, frame, hall) is asked about on a forged card (`AppearancePurchaseCard`), never in a `.sheet` and never on one tap; equipping keeps the player on the screen.
- New thing to try on = an `AppearanceItem`; no new gallery view.
- **The framed hero of the gate's cards** (2026-12-18, `HeroDollPortrait`): a 2×3 cell holding the painted portrait frame the hero wears (`display.portraitFrameKey` → `PortraitFrameArt.worn`, the standard arch when null), the whole figure in its window, the level on the gold seal (`hero-level-seal`, upper right), the class crest on the kit's round stud (upper left), the name on the iron ribbon across the frame's foot (`HeroNameRibbon`), the class line, then the `portraitInfo` slot. Low HP reddens the window and pulses the frame's glow. Sizes are fractions of the cell: `LayoutConstants.heroFrame*`. Do not bring back the full-bleed avatar, the glow border or the shimmer.
- `portraitInfo`: `CharacterPortraitXPInfo` (your hero: the kit's `ForgedProgressBar` + "XP n / m") or `CharacterPortraitRankInfo` (a rival: tier crest, tier, rating).
- The hero himself is not in the card: he stands big behind the whole screen (`HeroStage`, any `CharacterDisplay`), the card's middle is his name, class and `portraitInfo` on his chest (`HeroStagePlate`). Yours carries XP (HP is in the widget on top), a rival's his HP; more lines push the name onto his chin. `HeroDollPortrait`, the framed one, is left to the gate's cards
- **Slots** are painted (`ItemCardView(.equipment(...))`, see below): no E tag in the doll, durability is the bar along the bottom of the opening, an empty socket shows its slot icon and — with `onTapEmptySlot` — the painted plus that leads to the Shop
- Layout tokens: `LayoutConstants.hero*` for card/slot sizing and bar heights
- Stance is separate `StanceDisplayView` below the card

### StanceDisplayView
Two-slot layout: Attack (red) | Divider | Defense (blue). Use `isInteractive: true` for tap-to-edit.
- Zone colors: `zoneHead` (red), `zoneChest` (blue), `zoneLegs` (green)
- Zone icons: `icon-helmet`, `icon-chest`, `icon-legs`

### ItemCardView
Single source of truth for item cells. Contexts: `.inventory()`, `.shop()`, `.equipment()`, `.loot`, `.preview`, `.offerReward()`, `.battlePass()`.
- **A cell is a painted slot** (2026-12-18, Art: "custom frames for items … all states"): a forged frame per rarity (`slot-frame-<rarity>`, the empty socket `slot-frame-empty`) over a leather bed lit in the rarity's colour; the item lies over the frame's inner lip. The pieces live in `Views/Inventory/ItemSlotFrame.swift`; only `ItemCardView` puts them together. Never draw a rarity stroke, corner brackets or a glow shadow round a cell again.
- **States are painted pieces, code writes the characters**: worn = gold shield + E (not in the doll or a profile, where everything is worn) · better / worse / locked = round studs top-left · broken = stud top-right + crack + grey art · +N = iron tab (+1…+5) or ember tab (+6…+10, a light runs over +10) at the bottom · stack = "x10" tab bottom-right, "2H" tab top-left · price = the shelf with `CurrencyDisplay(.mini)` (red when the hero can't pay), sale = crimson tag + struck old price · buying = the kit's two cogs · battle pass: locked 50 %, claimable gold corners, claimed green seal.
- **Durability is a bar** along the bottom of the opening (`DarkFantasyTheme.durabilityColor`), hidden at 100 %. The contour ring (`DurabilityRingOverlay`) is gone.
- **Nothing covers a frame.** Crests rise above a cell (horns, wings: 9 % of a side) and tabs hang below it, so rows of slots are `LayoutConstants.inventoryRowGap` (12) apart, never 8, and a cell gets no opaque background of its own.
- The shop's "beats what you wear" stud: `.betterMark(vm.isUpgrade(item) == true)` — the slot draws it, do not overlay your own arrow.
- The shop's level lock: `.needsLevel(vm.meetsLevel(item) ? nil : item.requiredLevel)` — "LV 24" on an iron tab across the dimmed art, beside the padlock stud. Battle-pass "claimable" corners breathe (`ItemSlotCorners(breathes:)`).
- Empty bag / stash cells: `ItemSlotEmptyView()`. Press: `ItemSlotPressStyle` (darker, 1 pt down).
- Tab lettering is `DarkFantasyTheme.itemSlotTab` (Oswald 16); tabs keep one height at every cell size.
- Price: `CurrencyDisplay` with `.mini` (never SF Symbols)
- Art and geometry: masters → `python3 scripts/item_slot_assets.py <masters>` writes `Assets.xcassets/ItemSlots` and `Theme/ItemSlotMetrics.swift` (never edit by hand). Prompts and jobs: `docs/08_prompts/ITEM_SLOT_FRAMES_PROMPTS.md`.
- A thing of the bag's grid that takes more than one cell is `BagItemTile` (see *The bag as a grid*); it asks the card for its state (`tileState`).
- Deprecated: `ShopItemCardView.swift`

### Reward cards (every victory / reward window)
Every window that pays the player or ends a fight is a painted card: `RewardCard` in `RewardCardStage` (`Views/Components/RewardCard.swift`, `RewardCardStyle.swift`). Never build a reward modal from a plain panel.
- **Family = where it came from** (crest + corners + backdrop): `.arena`, `.dungeon`, `.fortune`, `.mine`, `.merchant`, `.tribute`, `.glory`, `.ascension`.
- **Tier = what it is worth** (metal + stones, the hero-card ladder): pass the window's own reading (`RewardCardTier(level:)`, `(rankKey:)`, a streak day, a BP level) and lift it with `RewardCardTier.best([...])` over the loot rarities. `RewardCardTier(gold:gems:xp:)` only when nothing better is known.
- **Art**: `.figure(boss-full)` for bosses, `.hero(skinKey:characterClass:)` for heroes and opponents (`mirrored: true` for enemies), `.object(asset)` for rewards; `RewardCardArt.headline(...)` picks the most valuable thing in a bundle.
- **A won arena fight is the spoils card** (`ArenaSpoils.swift`, 2026-12-26, Art: "the stars are extra, and all of it could be cooler"; canvas "Hexbound: карта победы на арене"): the beaten rival's coffin in place of the title (`RivalCoffin`, 2026-12-28, Art: "the coffin closes, gets nailed shut and a cross appears, an Orthodox one"; it replaced the bounty notice with the crossed-out rival; a tap opens their profile), `SpoilsRatingMedallion`, `SpoilsPanel` (gold, XP, the level bar; the first win's ribbon and seal), "Next fight". No stars, no hero portrait. Pass `BattleResultConfig.spoils`; do not build a second victory layout. The seal's multiplier and the struck-out amounts come from the server's config (`cache.gameConfig.firstWinGoldMult` / `firstWinXpMult`), never a client constant. The grave board, the cross and the seal slam with scale, the stamp pattern, on purpose. Before the card the crowd under the victory emblem carries him in the same coffin and throws him over the top (`VictoryToss` in `VictoryEmblem.swift`, 2026-12-29): change the coffin's layout in `RivalCoffinLayout` and both follow. The coffin's clock and sounds belong to the card (`playCoffin`), not to `RivalCoffin`: the stage may swap that view while it plays. The cross is eight-pointed, its low bar higher on the viewer's left: never mirror it. A defeat still shows the winner, the rival (Art, 2026-12-24). Full description: `docs/07_ui_ux/REWARD_CARDS.md`, *The spoils card*.
- Losses: same family and tier, `dimmed: true`, title in `DarkFantasyTheme.danger`.
- The card is as tall as its content (the frame repeats its rail strip). Lay content out from the start and reveal it with opacity, so the stage does not jump between full and compact sizes mid-ceremony.
- Too tall for the screen, `RewardCardStage` shrinks the illustration, then pins the card to the screen and scrolls everything above its buttons — the buttons always stay on screen. Never wrap a reward card in your own `ScrollView`; never make it grow in place (a combat log, a details list) — open a sheet instead.
- CLAIMED! sources pass `family:` / `tier:` / `art:` on `ClaimRewardConfig`; shop builders use `ClaimRewardConfig.fromOfferContents(…, family:)`.
- New frames or regenerated art: `docs/08_prompts/REWARD_CARD_FRAMES_PROMPTS.md`, then `python3 scripts/reward_card_frames.py <dir>` (regenerates `RewardCardFrameMetrics.swift` — never edit it by hand).

### Item cards (every item detail)
Every item opens as a painted card: `ItemDetailSheet` fills `ItemModalCard` (`Views/Inventory/ItemModalCard.swift`; content in `ItemDetailSections.swift`, actions in `ItemDetailActions.swift`). Never build an item detail from a plain panel or `GameModal`.
- **Frame = rarity**: `ItemCardFrames/item-frame-<rarity>` (oak and iron, bronze and emerald, silver and sapphire, dark gold with horns, gold with wings), drawn for a 370 pt card and stretched with `Image.resizable(capInsets:)` — only rails and plain bars stretch. The crest rises above the card (`ItemModalCardStyle.crestRise`), the bottom ornament hangs below; content keeps `bottomClearance` above the ornament. Cap insets come out of `scripts/item_card_frames.py` — never edit them by hand.
- **Face and art**: `item-card-face` (arcane circle centred behind the art), rarity glow, slow light rays (stop on disappear, off with Reduce Motion), the item art large with no tile. Broken or failed art is `.drained`, level-locked `.dimmed`.
- **No scroll, no table** (2026-12-27, Art: "the library button is not seen at once, too many template elements", "split it into widgets"): every fact is on its own forged plate (`ItemCardWidgets.swift`: `ItemCardLine`, `ItemCardFact`, `ItemCardBar`). The text takes what it needs and the art gets the rest (`artSize(in:)`); it scrolls only on the smallest phone. Say only what helps now: wear shows from 30 % down, an upgrade when there is one.
- **Potions** (2026-12-27, Art: the empty space under the bottle looks odd, show the count better): a consumable's card ends where its content ends (`hugsContent`). The bar shows what the potion does to this hero, the gain brighter; his stock is a plate with the bottles themselves and the number (`ItemCardStock`), no corner mark.
- **Around the art**: one mark on the left (`ItemCardMark`: better / worse / even / locked / broken, the +N tab when worn, the chest) and the tale's book on the right, the same size, height and white word. The level is the wax seal on the top-left corner (`ItemLevelSeal`, red while the hero is below it), the cross is its twin on the right. In the blacksmith nothing covers the item: `+n → +n+1` as its own level tabs under the art (`ItemForgeLevelTabs`), the verdict as its own +N tab dropping there (`ItemForgeMark`). A broken thing is grey with a crack across it; no stamps.
- **Stats**: large numbers under painted signs with the change beside them (`ItemDelta`, painted arrows `item-delta-up/down` — never ▲▼ of the font). Up to three large, four closer, more in two rows. Then the max HP bar with the part lost or gained.
- **An open card is a true modal** (Art, 2026-12-27): nothing else can be pressed. The backdrop swallows taps, the cross is the only way out, and every screen that shows it puts `.steppedAside(isCovered)` on its header buttons and passes nil to `.contextualHint`.
- **Actions**: one gold button, the next thing to do, and up to three small plates with a picture (`ItemPlateButton`: Upgrade, To Chest, Sell, Take Off, Repair). Rare and up ask on the card before a sale. Numbers on a plate go through `Text.plate(_:)`: Pirata's zero reads as an eight.
- **A Brood set** (`SetCardPlate.swift`, `Models/BroodSet.swift`): the rank's land behind the art, its sign and colour in the kind line, the six pieces with the working ones lit and what the next one gives; a tap opens the set's page (`Views/Sets`). Another thing that would break a worn set says so ("Breaks set"). Numbers come from `GET /api/sets` (`SetBookStore`); `SetRank` only picks pictures and colours. In a cell a set piece is lit in its rank's colour with the rank's sign (`ItemCardView.setRank`).
- **Blacksmith**: UPGRADE keeps the card open — `InventoryViewModel.isUpgrading` shows STRIKING…, then `upgradeOutcome` lands with DONE / TRY AGAIN. Closed meanwhile → the old toast. The hammer is animated on the art (2026-12-23, Art: "плоско" → a real hammer; `ItemForgeFX.swift`, `ItemModalCard(forge:)`, one `TimelineView` clock): the painted `fx-forge-hammer` (Higgsfield `8b7518da…`) swings from the upper left around its grip and lands on the item every 0.5 s (`anvilStrike` + light haptic in step) — the item is knocked back in depth (`rotation3DEffect`), jolts, flashes, a white star and a spray of hot spark streaks (Canvas, fixed seeds, gravity) come off the point of impact, and the metal warms. The verdict is one heavier last blow — success: gold `fx-ring`, a bloom behind the item, heat climbs the metal and cools, embers rise, a gold glint, then the +N tab drops; protected: cold ring, cold sparks; fail: `fx-chip` pieces fly and fall, the item shudders and greys, `fx-dust` (a lost level still cracks the art). No scale on the item; Reduce Motion skips it.
- New frames or face: `docs/08_prompts/ITEM_CARD_FRAMES_PROMPTS.md`, then `python3 scripts/item_card_frames.py <dir>`.

### The shared chest
One per account, bought for gold in four sizes (`STASH_CHESTS` in the backend's balance.ts); a bigger one costs the difference. `ChestStore` holds the tier, the places and the offers; `ChestSection` is the chest itself, the same in the tavern (`StashDetailView`) and beside the hero's bag (`HeroShelf`: Bag / Chest / Sets); `ChestShop` sells. "To Chest" goes through `InventoryViewModel.sendToChest`: with no chest or no room the shop opens and the thing goes in right after the purchase. Say "chest", never "stash", to the player.

### The bag as a grid
`Views/Inventory/BagGridView.swift` + `BagNoRoomWindow.swift` (2026-12-31, Art: "things take a different number of slots, as in Diablo … so that they buy slots"; canvas "Сумка-сетка: вещи разного размера"). Shown instead of the plain bag **only where the server sends `bag`** with the inventory (its flag `bag_grid`; the app has no switch of its own and must not grow one). Whole description: `docs/02_product_and_features/BAG_GRID.md`.
- **The server decides, the app draws.** Where a thing stands and how many cells it takes (`Item.bagSpot`), rows, the price of the next one and what found no room (`BagGrid`) all come with `GET /api/inventory?grid=1`. Never count room, sizes or prices in the app. `BagBoard` exists for two things only: the green or red light under a dragged thing, and a cell for a thing just taken off the hero until the server answers.
- **Touches**: a tap opens the thing's card; a held finger (0.2 s) lifts it and the hero's screen stops scrolling under it (`vm.isBagLifting`); it is dropped on the cell under its top-left corner. A refused drop goes back at once. No scale on the lifted thing: light and a shadow.
- **A tile**: one cell is `ItemCardView` itself. Bigger is `BagItemTile`, the second and last place that puts slot pieces together: the same bed, studs and tabs round a longer frame (`bag-frame-<rarity>-<w>x<h>`), its state taken from the card (`ItemCardView.tileState`), never decided twice. A long picture (a sword lies from corner to corner) stands upright in a column one cell wide and along the diagonal of a wider tile: `BagGridMetrics.lies`.
- **Cells stand two points apart**, so a crest or a +N tab lies over the neighbour's rail. This board is the one place where slots are not `inventoryRowGap` apart.
- **"No Room"** (`BagNoRoomWindow`, hung on the hero screen's root): a true modal like an item's card. What it offers is the server's word (`BagGrid.Loose`): Repack and Take, or Buy a Row and Sell N Commons, and always To the Chest and Leave It for a Shard (pressed twice). The cross puts it off: the thing waits in the strip "At your feet" over the board.
- **A row** is bought on the dim cells under the board; its price flies from the wallet to that plate (`FlightAnchors.inventoryExpand`).
- **Frames and the table of long things**: `python3 scripts/bag_grid_assets.py` cuts `Assets.xcassets/BagGrid` from the one-cell slot frames and writes `Theme/BagGridMetrics.swift` (never edit by hand). Run it again after the slot frames change **and after new item art lands** (it measures how each long picture lies). A new size needs its line in `SHAPES` there and in `footprintOf` on the server.
- Pictures without a server: `DUEL_PREVIEW=bag`.

### CurrencyDisplay
For prices, rewards and sums in a sentence. **What the hero has is `HeroPurse`** (`WalletCounter.swift`; 2026-12-28, Art: "money and resources are shown as on the hero's widget"): the header's own counters (`MedallionCounter`, smoke plate, 28.7K), on every screen without the header. No capsule, no panel behind it. The tavern and the mine show stamina too (`staminaOf`, Art: "all three"); beside a GET MORE button there is no room for it. A tap on the header's counters and on a purse with `opensShop: true` leads to buying (`SoldCounter`): gold and gems open The Hoard at their shelf, stamina the shop's potions (no link on the Hoard itself, over loot or in a game). Below 15 % the stamina plate blinks crimson, on the header too (`MedallionCounter.isLow`). Sizes: `.standard` (36px), `.compact` (14px), `.mini` (12px).
- Types: `.both`, `.gold`, `.gems`. Never use SF Symbols for currency.

### Notifications (the ribbon, the wallet)
Since 2026-12-18 there is no card at the bottom (Art: "a system of custom notifications for every activity … not a dull widget"). One event, one channel — picked by what changed:
- **Flow** — something went up or down, so it flies to where it lives. `appState.currencyFlights.gain(.gold, amount:, from: anchor)` sends coins from a place on screen into the wallet (each lands with `coin_drop`, the counter catches up coin by coin, "+75" over it, `coins_jingle` at the end); `.spend(_, amount:, to:)` sends the price out of the wallet; `.repair(bills)` does it for mended gear, item by item, and the smith's hammer (`RepairStrikeView`) lands on each with `anvil_strike`. No words. Call it in the same turn as the balance change and before the source view goes; on a server rollback call `.settle(_:)`. All three return `false` when this screen has no wallet (or nowhere to fly) — then use the ribbon.
- **Refusal** — the hero can't pay: `appState.currencyFlights.refuse(.gold, missing:)` — the wallet shakes, turns red, a crimson tag under it says "NEED 320 MORE", `ui_error`. Only where the way out (GET MORE) sits beside the wallet; otherwise the ribbon with an `actionLabel`.
- **Ribbon** — everything with no place on this screen: `appState.showToast(_ title:, subtitle:, type:, actionLabel:, action:)` (first arg positional). The forged iron ribbon drops from under the header (`HeraldRibbonView`, held by `ToastOverlayView`): a medallion with the type's mark (`ToastType.heraldAsset`), the title in capitals, an optional second line, one action on a kit plate. `showCelebration` goes out on it too.
- **The wallet** is the `HeroPurse` the screen pays from, marked `isWallet: true` — one per screen (the shop, the mine, the Hoard). Views say where coins fly from and to with `.flightAnchor(id)` (`FlightAnchors.inventoryCell(id)`, `.shopTile(id)`). Over the open world the wallet is the hero's header (`UnifiedHeroWidget`, `.world`).
- **Spoils** — what the hero won that has no counter (XP, a potion, a scrap) flies to his medallion: `appState.currencyFlights.carry([FlightSpoil(picture:, pieces:)], from: anchor)`, kind after kind, the medallion answers every piece. Returns `false` where no hero's header is a landing place (only `.world` is one). A reward is written to the balance in the same turn as its coins leave (`applyAuthoritativeRewardState`, then `gain`), so the counter never shows the new sum before they land.
- Types: `.achievement`, `.levelUp`, `.rankUp`, `.quest`, `.reward`, `.success`, `.info`, `.error` (prefer `.reward` for anything that gave the player something)
- Dead-end rule: a ribbon that blocks an action (no stamina, active dungeon run, not enough gems) MUST carry an `actionLabel` that resolves it — `Refill`, `Abandon`, `Shop`. See `CharacterService.showOutOfStamina`.
- Error ribbons: always include `actionLabel: "Retry"` + retry closure
- 401 → `SessionExpiredModalView` (blocking modal, NOT a ribbon)
- Not in code yet: the **Seal** channel (rare big moments) — level, rank and rewards keep their own ceremonies.
- Art and geometry: `python3 scripts/herald_assets.py <masters>` → `Assets.xcassets/Herald` + `Theme/HeraldMetrics.swift` (never edit by hand); dust, ring, sparks, chips → `python3 scripts/fx_assets.py <cut pieces>` → `Assets.xcassets/FX`. Sources and jobs: `docs/08_prompts/NOTIFICATIONS_FX_ASSETS.md`.

### Forged kit «Плита»
The painted interface kit (2026-12-18, Art's pick A of the UI kit canvas): slabs of forged metal with cut corners and rivets. AI paints, code rules — the sprites carry no text, glow or shadow.
- **Plates** — `ForgedPlate(family:state:)`. Families: `.gold` (the main action), `.iron` (second), `.smoke` (the quiet outline), `.crimson` (danger), `.amethyst` (premium), `.ember` (fight), `.cobalt` (guard). States `.normal` / `.pressed` / `.disabled`, each its own painted plate (one grey plate for every disabled fill). Two end caps over a tiled middle: any width, any height (drawn for 56 pt), nothing stretches. Narrower than 1.45 × its height it becomes the square plate (`ForgedIconPlate`). Caption colour: `family.ink`.
- **Buttons** — only through the shared styles in `Theme/ButtonStyles.swift`; they all run on `ForgedButtonChrome`. `.primary` gold · `.secondary`, `.neutral`, `.navGrid`, `.combatControl` iron · `.ghost`, `.dangerOutline`, `.compactOutline`, `.getMore` outline · `.danger`, `.dangerCompact` crimson · `.fight`, `.compactFight` ember · `.premium` amethyst · toggles gold when on. Press = the pressed plate, the caption sinks 1 pt, the plate lights up (glow + depth); at rest depth only. Apple / Google sign-in stay brand-standard: `SocialSignInButtons` (`Views/Auth/`) on every auth screen — Apple's own `ASAuthorizationAppleIDButton` in white (black is for light backgrounds), Google's light button with the SDK's colour "G" (`google-g-logo`), full width, stacked. Never paint them or put a kit frame round them: Apple rejects altered Sign in with Apple buttons.
- **Busy button** — `.buttonLoading(isBusy)` on the button: the caption stays, a cog turns at each end of the plate (a meshed pair in the middle of a compact button), taps are ignored. Do not swap the caption for a loader. `ForgedCogLoader` is for old spots that still do.
- **Panels** — `ForgedPanel` / `.forgedPanel(small:glow:)`, a 9-slice (30 pt corners, 22 pt `small`). `.modalOverlay(accent:)` (so `GameModal`), `.panelCard(highlight:)` and `.infoPanel()` are this panel; the accent is the light around it.
- **Divider** — `ForgedDivider` (`GoldDivider` = rail + gold boss, `OrnamentalDivider` = the bare rail).
- **Progress** — `ForgedProgressBar(fraction:height:tint:)`: bed, fill, forged frame; the fill is uncovered, never stretched; `tint` recolours the grey fill. HP keeps its own forged bars.
- **Icon buttons** — `.buttonStyle(.forgedIcon(.iron | .gold | .round, size:))`: a glyph on the square or round plate, painted pressed state, touch area ≥ 48. **Back** is the exception: `ForgedBackArrow()` (`ui-back-gold`, the painted gold arrow, 34×30) with `.buttonStyle(.forgedBack)` — no plate under it (2026-12-19, Art: the thin arrow on the iron plate was hard to see); ink drop + dark halo, pressed = dims and sinks 1 pt.
- **Screen backdrop** — `ScreenBackdrop(image:scrim:)` (`Views/Components/ScreenLayout.swift`): a painted room behind the whole screen, fixed while content scrolls, scrim open at the top and dark under the lists, `DescentVignette` on the corners. `.text` scrim for free text on the scene, `.open` for a short list over a scene worth seeing (the mail). Rooms: `bg-hall-of-champions` (leaderboard), `bg-pigeon-loft` (the mail and a conversation; the raven post before 2026-12-26), `bg-armory` (hero), `bg-wardrobe` (appearance), `bg-quest-board` (daily quests). Prompts: `docs/08_prompts/SCREEN_BACKDROPS_PROMPTS.md`, the loft in `DAILY_TRIBUTE_PIGEON_POST_ART_2026-12-26.md`. **Counter badge** — `fk-stud`, the red stud (cut from the small-controls sheet `ctl-A-stud`, exported by hand at 26 pt; `ui_kit_assets.py` does not write it).
- **Switch** — `.toggleStyle(.forged)`. **Tabs** — `TabSwitcher`: a gold plate sliding in the outline trough.
- **Loader** — `ForgedSeal(size:)`: the gear ticks behind the hex frame, the dial turns like a lock, the stone breathes light, the rivets run. No scale. `HexPulseLoader` wraps it at the old sizes; Reduce Motion stops the turning.
- **Art and geometry** — masters → `python3 scripts/ui_kit_assets.py <masters>` writes `Assets.xcassets/ForgedKit` and `Theme/ForgedKitMetrics.swift` (never edit by hand). A family joins `FAMILIES` in that script when code starts to draw it. Prompts, jobs and the cutting pipeline: `docs/08_prompts/UI_KIT_PROMPTS.md`, `scripts/ui-kit/`.

### Duel strike effects
What a blow looks like when it lands on a duel portrait is painted (2026-12-18, Art: "not only blood but ice or fire … the force of the blow"): `Views/Combat/Dice/DiceImpactFX.swift`, sprites in `Assets.xcassets/FX`.
- **One order, always**: the swing's streak → hit-stop (60 ms, 90 on a crit) → the element's burst with white sparks (ring and dust on a crit or a block) → the portrait shakes, the table jerks → shards fly out and fall → a mark stays → the number comes last. `DiceImpactView` plays it from the clock; `flyStrike` sleeps through the hit-stop.
- **Element** (`DiceStrikeElement`: blood, fire, ice, poison, bolt, shadow, arcane, stone, life) is the power of the rune the blow sets off — `DiceBattleViewModel.strikeElement(at:in:)`. Never pick an element in the view.
- **To show something on a portrait**: `land(Splat(side:damage:crit:element:kind:))` in the view model — `.hit`, `.blocked`, `.status` (frozen, stunned), `.tick` (lasting damage), `.answer` (thrown back by a rune), `.mend` (HP given back, a green number). Do not draw a new burst from shapes.
- **A rune that fires is its spirit** (2026-12-30, Art: "there has to be an effect when a rune strikes or protects"; `RuneSpiritFX.swift`, `RuneFX/rune-fx-<slug>`, 36 of them): it flies in the die's place, steps out in front of the shield, answers, or rises as the dice land; its name stands at the portrait's foot. Who fired comes from the events (`RunesInBlow`), motion is `RunePose`, a pure function of the time. No popup may say what the spirit shows. **A new rune needs its picture and its line in `RuneSpirit`** (`docs/08_prompts/RUNE_FX_PROMPTS.md`), or it falls back to words like a set or a trait. Not in the flat lanes, not in a lair. Description: `docs/06_game_systems/DICE_3D_THROW.md`, *Rune spirits*.
- **Heroes shout** (2026-12-30, Art: "the heroes also have to shout all sorts of foul lines, with black humour, depending on who strikes and who is winning"). `HeroShouts` holds the words, 146 lines in both languages, by race and moment (`ShoutMoment`). **A threat, a body, a grim last word**: the first set told its horrors as shopkeepers' jokes and Art turned it down ("boring, too positive, too soft, it has to be more brutal"). Each race hates in its own way: spite, weight, cold, a hangman's pleasure, hunger. **Not over every blow** (Art: "only when there are crits or runes and so on"): `HeroShouter` lets a plain hit and a plain block pass in silence; a shout comes with a crit, with a rune that fires, when somebody is almost gone or far ahead for the first time, and at the end; about four or five in ten rounds. **The end has one voice**: the winner's over the last blow, or the loser's on his card before it breaks. Monsters have none, nor is there one in the guided lesson. The fight never waits for a shout. **Every choice is seeded by the duel's id, the round and the blow and made by roles** (who struck, who was struck): both phones of a live duel hear the same, so no `random()` there and no "mine" and "theirs".
  - **The look** (`HeroCryBubble`): the NPCs' panel, small; his words in capitals of 16 pt (Art, of 22: "very big, caps may stay, but smaller"), hammered in one by one with the voice, the last cry red, the blow's blood on the corner (none when the guard held). Words, panel and portrait shake as loud as he is: `VoiceTrack`, read off the recording. Reduce Motion: they stand still.
  - **A new line**: 40 letters at most, two or three short cries, the worst last; foul words yes, obscene ones no; no church, no word of our own time, in Russian no sex of either fighter; `flesh: true` when it needs skin or guts (a skeleton and a monster do not hear it). Then record it: `python3 scripts/npc_voice/hero_shouts.py` says what has no recording (`scripts/npc_voice/README.md`; CI asks too). Pictures: `DUEL_PREVIEW=shouts`.
- **Marks** (`vm.strikeMarks`, the last three per side, one crack) sit at the portrait's sides, cut to its arch — keep the face and the name clear. Blood has six paintings (`fx-blood-mark-1…6`, `DiceStrikeElement.markVariants`): a new mark takes one the portrait isn't showing, mirrored or not, sized and turned a little at random; the other elements have one each.
- **Stains on the table** (`DiceBloodSplat`, drawn in code: six big splats, eight drops) are cut out by `opacityThreshold` — a see-through PBR plane still shows its highlight and reflection, so never rely on opacity alone for decals.
- **What else a blow leaves on the table** (2026-12-21, `DiceBoardScars` + `DiceTableScene.boardHit`): every blow that goes through knocks wood chips off the board (charred after fire / lightning), a crit that draws blood knocks out teeth; they bounce and stay lying with the stains (capped). Element blows scar the felt under the portrait — scorch (fire, with a hot rim that cools), scorch + burnt cracks (bolt), frost needles (ice), eaten pits (poison). The scars are **unlit** soft-edged planes under the blood: no highlight, so opacity alone is fine there.
- **Sounds of a blow** (`DiceBattleViewModel.flyStrike` / `playBoardHitSounds`): `swingWhoosh` as the strike die leaves, then over the hit sound `bodyThud` + `woodSplinter` + the element's bite (`scorchSizzle`, `boltZap`, `frostCrackle`, `acidHiss`; `boneCrunch` on a bloody crit), and a beat later `teethClatter` / `debrisSettle`. Generated with Higgsfield Mirelo, encoded with `scripts/encode_audio_alac.py`.
- **Hearing the blow**: `SFX.gain` lifts the blow sounds over the effects slider and `duckBGM(for: .blow)` pulls the track down for the length of a strike. Warm long sound lists with `SFXManager.preloadData`, not `preload` (each prepared player holds an audio queue).
- **Music in the duel**: `DiceBattleView` sets its own zone (`ambientZone(for:)`: arena fights `.arenaFight`, rush `.dungeon`, Descent `.dungeonDeep`, bosses `.dungeonBoss`). A screen that pushes a fight must not hand the sound to the hub in `onDisappear` — only when it is popped (`mainPath.count < stackDepth`).
- **A lasting status lights the portrait** (`DiceStatusTintView`, from `vm.match?.p / .o`). The HP bar already shows the same status on its rails; this is the portrait's share.
- **Sounds of the dice** (2026-12-24, Art: "corks or bottles, not dice"): `dice_hit`, `dice_shake`, `focus_empty` are cut from Mirelo foley in `scripts/sfx/src` by `scripts/sfx/dice_foley.py`. Loudness follows the impact (`SFXManager.play(_:level:)`).
- **Sounds of the finale** (2026-12-23, `DuelFinaleOverlay`): `finaleCrack` as the loser's card splits, `finaleBurst` as it bursts, the track ducked for the whole beat. Both are mixed from our own takes by `scripts/sfx/finale_shatter.py`.
- Timings: `MotionConstants`, *Duel strike*. New or regenerated sprites: `python3 scripts/fx_assets.py <cut pieces>`. Full description: `docs/06_game_systems/DICE_3D_THROW.md`, *Painted impact*.

### Duel board (lettering on the 3D table)
Kit pieces only (2026-12-19, Art's duel board canvas, pick A), in `Views/Combat/Dice/DiceForgedLabels.swift`, placed by `DiceTable3DView.labels()`:
- **One verdict per lane** (`DiceVerdictPlate`) between the dice. Its metal says what the blow means for the player, not which die it is:

  | Lane | Gold | Ember | Iron | Cobalt | Crimson | Smoke |
  |---|---|---|---|---|---|---|
  | `.attack` (your strike, `vm.chipP`) | hit, pierce | crit | BLOCKED | — | — | miss, wait |
  | `.defense` (their strike, `vm.chipO`) | — | — | — | YOU BLOCK | hit, pierce, crit | miss, wait |

  Never one colour for both lanes' blocks: one is bad for the player, the other good. Detail (SWEEP, 40% MISS) goes on an iron tab under the plate.
- **Order**: 1 / 2 on the kit's round stud at the verdict's end, from `vm.playerStrikesFirst`.
- **ATTACK / GUARD**: smoke plates under the player's two dice only, the die sheet's names for them. The opponent's dice get no labels; the painted arrows (`ui-arrow-up` / `-down`, `DiceLaneArrow`) show where each blow goes.
- No per-die ribbons and no code-drawn plaques on this table. The compact `DiceChipView` is for the 2D lanes and the Descent only.
- **The round's choice** (`DiceChoiceModal`, rebuilt 2026-12-25; canvas "Hexbound: выбор зоны на теле", page "Твоё слева, его справа"; Art: "my dice always on one side, the enemy's on the other"): `MotionConstants.choiceBeat` after the dice land it opens over the table (AUTO never opens it) and FIGHT closes it. Two lanes: your strike on top, your guard below. **Your die is always on the left, theirs on the right.**
  - **No words for what the picture says.** Crossed swords behind a die = it strikes, a shield = it guards, a split shield = the guard is broken (`RoundSign`). Between the dice one fighter in two halves (`RoundFighterHalf`): your race and class on the left, theirs on the right; the struck half stands in the light. Paint marks the zones for both sides (`RoundStroke`): red strikes, blue guards, a zone in two colours is a block. Chalk rings what can be tapped and paid for (`RoundChalk`); do not go back to gold frames ("templated"). Pieces: `RoundChoiceArt.swift`; zone lines shared by all twenty fighters: `RoundZone`.
  - **What can't be pressed isn't shown**, and with nothing to press the window stays closed and the round is fought after `choiceSkipped` (`vm.offersChoice`). Never in the guided lesson, never in a guardian's lair.
  - A tap on a body part is a pick (`vm.pick`, Set face, paid on FIGHT), Reroll is paid at once; one change a round (the server's rule), so a pick on one die takes back the other. A zone splits in two when its faces carry different runes. The enraged boss's second blow has its own arrow, die and plate (`preview.o2`). `vm.choiceLock` closes a lane when Focus would be thrown away.
  - **The dice fly** from the table into the window (`ChoiceDie`, from `DiceStage.dieFrame`); the signs, the paint and the chalk come out when they have landed.
  - **The goblin** (`RoundGoblinDie`, Art: "let him dangle, and when I tap him he jerks and snorts") hangs on a broken guard die, on the table and in the window; `goblin_snort`.
  - **The clock** (Art, 2026-12-25): fifteen seconds (`choiceClock`) against another player's hero only (`opponentType == .pvp`), silent until the last three, which come as painted digits with a drum (`RoundCountdown`, `count_drum`, `turn_over`); then the round is fought with what stands. Bosses, monsters and training bots have none, nor has the guided lesson, nor VoiceOver. AUTO keeps its own short one as a safety net.
  - **Not enough Focus** (Art, 2026-12-24: a red caption is "unclear and boring") is told in crystals: `vm.refuseFocus` → `focus_empty`, the Focus row shakes and the sockets you lack burn red, the zone's chalk burns under a `FocusPriceTag`, and what the Focus still buys, Reroll, lights up. No sentence. **Focus potion** (2026-12-24): dungeon boss fights only, `vm.focusPotion` puts it beside your HP with its gold price; a tap always asks (`forgedDialog`), the server sells it (`/pvp/dice/focus-potion`). Art: `focus-potion`, Higgsfield `6fb1dbf6-1639-4e72-8bf6-119fefccf2f2`. Never in PvP.
  - **Monsters have no half of their own yet**: a dark figure stands in (`RoundFighterLook.isShade`). Drawing the dungeon bosses' halves is a task Art set for later.
  - Pictures without a server: `DuelPreviewView`, `.github/workflows/duel-pictures.yml`. Art and jobs: `docs/08_prompts/ROUND_CHOICE_PROMPTS.md`, `scripts/round_choice_assets.py`, `scripts/sfx/round_choice.py`.
  - It replaced the die sheet — do not bring the six faces back.
- **What he strikes with** (2026-12-29, Art: "show the real weapon he wears"; `StrikeWeaponFX.swift`): the worn weapon (the better of two) comes out over the striker's portrait with its name on a ribbon at the portrait's foot (`DuelNamePlate`; over the table it covered the rival's die on the smallest phone) and swings with the strike die, point first (item art lies on the diagonal, grip at the lower left; a picture that points elsewhere goes into `WeaponTip`, or it hits with its handle); a mage holds his up and a bolt of the blow's element flies from his portrait (`StrikeBoltLayer`). Nothing worn, monsters: only the die, as before.
- **Focus won** (2026-12-29, Art: "it should fall into the crystals, not fly out of the avatar"): `FocusPipsView` drops every new crystal into its socket by itself (`FallingCrystal`), a full row flares (`vm.focusBrims`). Stance has no words over the portrait: both dice light up, the crystal falls, `armorClink`.
- **Portraits in the duel** carry no green / red line inside the painted frame (Art, 2026-12-29).
- **Beside a portrait** (2026-12-23), top to bottom: name, Focus crystals (`FocusPipsView`), statuses (`DuelStatusRow`: painted coin + `ForgedTag`; a boss's NEXT and +1 STRIKE come first), the HP bar. Fixed rows: a status never moves the column. Your status row also carries the one-line news (`vm.hint`). Under a quarter HP blood closes in on the portrait (`DuelLowHPTint`), beaten = grey.

### Forged HP bars
Every HP bar is painted (2026-12-18, Art: "custom, not AI-looking, all states"): `ForgedHPBar` in `Views/Components/HPBarView.swift`; `HPBarView` keeps the old call sites (`.compact` → the slim bar + number beside it, `.widget` / `.large` → the hero bar).
- **Styles** (`ForgedHPBarStyle`): `.hero` (you: blued iron, gold edge, heart ruby), `.foe` (PvP opponents and monsters: blackened iron, barbed spearhead; `mirrored: true` grows from the right), `.boss` (horned crowned skull; `hp-frame-boss-enraged` when enraged), `.compact` (16 pt, lists and under portraits). Geometry (`art`: caps, window, rails) comes from `scripts/hp_bar_assets.py` — regenerate it with the art, never hand-tune.
- **Drawing**: frame `resizable(capInsets:)` (caps never stretch); in the window: trough → painted blood cropped by width (never stretched, so it doesn't slide) → chunks → ink edge → cracks; effect strips sit on the rails, so the window stays clear for the number (Oswald 16, bone, ink outline; never scaled below 16 — `scale` shrinks the art only).
- **States, all code over the sprites**: hit (bone trail holds 0.35 s, drains 0.6 s, frame shakes), heal (pale chunk, blood grows into it), shield (`hp-fill-steel` past the blood), DoT (`HPBarEffects.dots`: what poison / burn / bleed take next round, tinted `hp-fill-neutral`, + ooze / flames / drips on the rails), frozen (frost strips + frost over the blood), low < 25 % (`hp-fill-blood-low`, cracks, red pulse), boss enrage (`enrageAt` fang on the rails, `enraged` roaring skull + pulse), 0 HP (frame greyed). Reduce Motion: no trail, no shake, no drips, the glow holds still.
- **Effects** come from the fight: `HPBarEffects(dice: vm.match?.p / .o)` reads the dice duel's `dots`, `frozen`, `stunned`. `DuelStatusRow` shows them over the bar as coins with a tag (`hp-status-*`, DoT with rounds left).
- **Layout**: `hugsRails: true` makes the bar take only its rails (+2 pt) — the end caps hang over the neighbours (the duel columns, `HPBarView` large). Without it the bar takes the art's full height.
- **Hero header** (`UnifiedHeroWidget`): the `.hero` bar under the row of counters at full height, no name over it (2026-12-27), and `HeroPotionButton` at its end while he is wounded and has a potion (one tap drinks it); the number only while wounded (`showsNumber: isInjured`), no separate HP line.
- New art or regenerated frames: `docs/08_prompts/HP_BARS_PROMPTS.md`, then `python3 scripts/hp_bar_assets.py <masters>` and paste the printed geometry into `ForgedHPBarStyle.art`.

### Talent tree (Hero → TALENTS)
The forged tree (2026-12-18, Art's "Talent tree" canvas) in `Views/Hero/Talents/`:
- **Tab**: `TalentsTabView` is rendered by `HeroDetailView.talentsTab(_:)` *outside* the hero ScrollView — it owns the space under the tabs. Points strip (`TalentsSummaryCard`) pinned on top, the tree scrolls over `talent-vault-bg`, and the node card (`TalentDetailSheet`), the staged dock (UNDO · APPLY), the TALENTS FORGED toast and the BUILD / ? sheets (`TalentBuildSheet`, `TalentHelpSheet`) sit over it, pinned to the bottom. Never put the tree back inside a ScrollView: the APPLY bar went below the fold that way.
- **Layout** (`TalentTreeLayout`): kinds from the node key (`rune` / `found` / `key` / `ult` / lane group), lanes = columns of talents ordered by the foundation stats that feed them, keystones under their lanes, ultimates under their keystone. Lane names, banners and colours: `TalentLaneCatalog` (by the lane's top node key). A new class or lane → add its row there and its banner (`talent-banner-<class>-<lane>`).
- **Card**: values from the node's bonus per rank (rank r = `bonusValue × r`, `build-stats.ts`) via `TalentStat`; rune lines from `node.rune` (the rune engine), not from the catalog `description`. Cooldown reduction is labelled as doing nothing in dice fights. A locked node shows the cheapest path (`PassiveTreeViewModel.pathTo`) and STAGE PATH; when the card opens the tree parks the node just above it (`park-<id>` markers).
- **Card, dock and sheets are kit pieces** (2026-12-23, Art: "templated"): `.talentPanel(glow:maxHeight:bottomInset:)` (forged panel clasped by the divider's boss, hugs its content), `.forgedWell`, `ForgedTag`, `StatGroupHeader`. Ranks are one `TalentRankTrack` (a forged socket per rank on a rail: molten = learned, pale gold = staged, breathing = next, SP on the tag under it); neighbours and path steps are `TalentNodeChip`s with the node's own medallion. Say a thing once: no "+1% → +2%" line beside the track. One main button at a time: when changes wait and the node has nothing left to press, the footer itself is Apply (the strip on top goes away); short of points, the button says "Need 2 More SP · Level 4". That grey button still takes the press (2026-12-27, Art: "I tap and nothing happens"): `vm.refusePoints` shakes it and the points strip, the price burns red and the card says "Rank 2 costs 2 SP, you have 1". Never `.disabled` a button the player lacks points for. A locked node shrinks its ranks to one line so the path fits. A short screen drops the flavor line first, then scrolls (`TalentPanelScroll`).
- **Staging**: LEARN only stages (`pendingRanks`); APPLY → `commitPending()` (BFS first unlocks, then rank-ups one call each). The active-skill loadout, potion loadout and 4th-slot purchase are gone from this tab — dice fights don't read them.
- **Respec**: free once a week — `/passives/character` sends `free_respec_available` / `next_free_respec_at`; a free respec answers `gemsRemaining: 0`, so only the paid path updates gems.
- **Art**: `python3 scripts/talent_tree_assets.py <masters>` cuts frames, banners and the backdrop (prompts and job ids: `docs/08_prompts/TALENT_TREE_PROMPTS.md`); glows, veins and the forge flash are code.

### The dice (Hero → DICE)
`Views/Hero/Dice/` (2026-12-28, Art: the tutorial on top belongs in the Book, and it must be seen that a rune is set).
- **No rules on the tab**: one ribbon, "How Dice Work" (`WorldBookLink`), opens the Library on the Arena's page at the runes (`LoreHowTo.runesStep`). The sockets' line under each die stays: it says what to do next.
- **A set rune is seen at once**: the stone falls on the face (`DiceTabViewModel.drop`), strikes with a ring and sparks, and the face stays lit in the rune's colour while a rune is in it. It lands on the tap when the server is sure to take it (`fits`, the same rules as `/api/dice/socket`), otherwise after the answer.
- **What a rune does to its face** (`DiceRunePower.swift`, the same day, Art: "the face could glow, depending on the rune, and in a fight it should be seen at once"): nine powers (ember, blood, venom, shadow, arcane, frost, stone, life, storm). Painted veins (`rune-veins-<power>`, white masks) grow over the frame from the stone's corner, code gives them colour and light, a Great rune takes the opposite corner too. The same recipe in 2D (`DiceDieView`) and on the 3D faces (`DiceFaceArt.light`, the emissive map). On the table the top face breathes, throws its colour on the felt (`DiceTableScene.updateRuneLight`) and flares when it comes up. The stones themselves are bright gems of their power (the same day, Art: "the rune gets lost, very dark, let's make the runes themselves cooler"): lesser = a raw crystal, path = a cut gem in bronze, great = horns, claws and a skull; the sigil pale, on pale stones dark. They take 0.52 of the face (`stoneShare`) with a dark edge round them, and glow on the 3D dice. Sheets: `scripts/rune_stones_assets.py`, `docs/08_prompts/RUNE_STONES_PROMPTS.md`. **A new rune needs its row in `DiceRuneSign`** and its spirit (see *Duel strike effects*). Looks only, both fighters' dice alike.
- Pictures without a server: `DUEL_PREVIEW=dice`, `runes`, `runes-great`, `runes-window`. Masks: `scripts/rune_veins_assets.py`, `docs/08_prompts/RUNE_VEINS_PROMPTS.md`.

### Guided tutorial (за ручку)
`GuideManager` + `GuideOverlayView` (`Tutorial/`, 2026-12-21, Art's canvas "Hexbound — Туториал за ручку"). Chapter I walks a new hero (no fights yet) hub → Arena → round 1 of the dice duel → shop. The overlay is a root layer (`HexboundApp`, over the ribbon, under the blocking overlays) and hides itself while a ceremony, a loader or the gate arrival is up.
- **Anchors**: mark what a step lights with `.guideAnchor(GuideAnchorID.x)` (reports its global frame). Ids live in `GuideAnchorID`; a new step adds its anchor there. Put anchors on laid-out frames (not `offset`). An anchor that is also a `scrollTo` target is placed with spacers, never `.padding`: the scroll centres the padded box and misses. Anchors go outside `drawingGroup()` (the hub map's arena mark sits in an overlay over the flattened map).
- **Steps** (`GuideScript.chapterOne`): screen anchor (must be up), optional hole anchor, optional painted scene, speaker (`NPCSpeaker`), `.hard` (touches pass through the hole only, even-odd hit shape) or `.soft` (dims, blocks nothing, SKIP TIPS), and how it moves on: `.tap`, `.appears(anchor)`, `.event(GuideEvent)` fired by the game (`GuideManager.shared.fire(.rerolled)`). Duel lines read `GuideBattleContext` from `DiceBattleViewModel.guideContext` (the server's preview), so they always match the roll; the reroll lesson skips itself when your guard already holds. After the throw the lesson lights the choice modal's lanes, not the table.
- **Progress** per hero in UserDefaults (`guide.chapter1.*`); a killed app resumes at "go to the Arena" inside the fight, at the shop after it. A hole less than half on screen for 3 s is skipped and the veil lifts (`isHoleReachable`). Analytics: `onboarding_step` with `action` shown / done / skip / anchor_missing.
- **Again, from Settings** (Game → "Replay tutorial", 2026-12-29, Art: for those who skipped it at the start): `GuideManager.replay` plays `GuideScript.chapterOneAgain`, the same steps all `.soft` with SKIP TIPS, its own arena line and a step to the shop. The fight is a real one. Nothing is saved, walking out to the city ends it (`backInCity`), its analytics steps start with `again.`. Skipped trials come back too (`TutorialManager.restoreTrials`). A new step in `chapterOne` must make sense there as well.
- While it runs the old tooltips (`TutorialManager.tryShow`) stay quiet and the Gate of Trials doesn't auto-open before the first seal.
- Art: `Assets.xcassets/Guide` via `scripts/guide_assets.py`; prompts and jobs `docs/08_prompts/GUIDE_KIT_PROMPTS.md`.

### What NPCs say: one bubble
2026-12-27, canvas "Hexbound: как говорят NPC" (Art: "the answers have to be typed in a bubble everywhere … bring all NPCs to one standard"; fifteen places said it in five fonts and four sizes). `Views/Components/NPCSpeech.swift` is the only way an NPC's words get on a screen: never a bare `Text`, a plate or a frame of your own.
- **Pieces**: `NPCLine` (the words, what the voice is asked for, `turn` to say the same again, `key` for a line with a running clock) · `NPCSpokenLine` + `NPCTyping` (the letters) · `.npcBubble(name:tail:…)` (the kit's small panel, the tail `npc-bubble-tail` cut from its own rail, the name on the gold tab).
- **Three uses**: a talk, 22 pt (`NPCTalkPanel`: a resident on the hub, a keeper over his house) · a remark beside a host in his scene, 20 pt (`NPCRemark`; `NPCSpeechBubble` = his round face + a remark) · a coach with one button, 22 pt (`NPCGuideWidget`, in `NPCGuideOverlay`; the guided tutorial's box, 20 pt). `note`, 18 pt, only on the Gate of Trials. A hero who shouts in the duel is no NPC: his words are hammered into the same panel by `HeroCryBubble` (see *Heroes shout*).
- **A quest is marked** (2026-12-28, Art: "mark the quest talk apart from the ordinary"): `QuestSeal`, wax with a face and burning eyes, over the giver's head, on the crimson plate of the question that moves the quest on (`CityTalk.Topic.isQuest`), on the bubble while it is spoken of, and large when it is taken (`QuestTakenStamp`, sounds `.stampSlam` + `.waxStamp`). Ordinary questions stay on smoke. A quest question already heard turns ordinary, so one seal shows one next step: elsewhere it only marks where a quest leads (*Bubbles to the quests*). First quest: the door with a face (`FaceDoorQuest`, server `face-door.ts`); pictures: `face-door-pictures.yml`.
- **Typing** goes in the time of the recording that is playing (`NPCVoice.seconds(ofPlaying:)`), 30 ms a letter without one. Start the voice in the same turn as the line. The line has its full room from the first letter. A tap finishes it, the next tap goes on. Reduce Motion and VoiceOver: at once.
- **What may be pressed waits** for the last letter, dim and in its place: nothing jumps.
- **The narrator** (places, skies, things) is slanted, paler and has no tail. **People always speak for themselves, from the first line** (2026-12-28, Art: "why in the third person and not in his own name"): a greeting is "I …", never "He …".
- **Names**: `NPCSpeaker.name`, one person, one name. "Arena Master" and the like stay in the hint catalogue only, because the voices are filed under them.
- **A talk takes the screen**: `CityStage.isTalking` sends the hub's HUD away.
- **The hub's quest is a talk too** (`QuestTalk`, 2026-12-27, Art on the forged sheet it was: "what is this modal inside a modal"): Grotmund over his bubble, the quest's row under it. Never put a bubble or a framed row inside another framed panel.
- Not moved yet: the hosts' lines on the deeds page (`Resources/Deeds`, `.say`).
- The repeat-visit `ContextualHintBar` is a reminder, not speech.

## Screen Layouts

### Arena
Sticky title + tabs (OPPONENTS / REVENGE / HISTORY). OPPONENTS is a fixed screen, not a ScrollView: one airy header row `ArenaRankMedallion` (painted tier crest `ArenaCrests/arena-crest-<tierKey>` in a progress ring, rating, rank + points to next, quest as `ActiveQuestBanner(style: .seal)`, win-streak flame; tap → leaderboard; no panel behind it), then `ArenaOpponentDeck` — a swipe deck of every opponent the server sent (painted `HeroCardTier` frame by the opponent's level, glow by difficulty, win chance from `ArenaOdds`). Card face (2026-12-18, Art's pick A): `HeroCardFace` (`Views/Components/HeroCardFace.swift`) — the class's painted room behind the portrait (`HeroClassScene`, `ClassScenes/class-scene-<class>`, 2026-12-22; a hall the opponent wears — `HeroHall.worn` — replaces it; the dice mat only when neither art exists; the hero select gate card and the duel stage card use it too; prompts `docs/08_prompts/CLASS_SCENES_PROMPTS.md`), the bust filling the window's height on its bottom edge (heads never cut), name as the player typed it + class word, no capitals; the win chance is `HeroCardOddsRing` on the frame's top-right corner opposite the level socket (ring and number in the difficulty colour, no FAVORED/EVEN/RISKY word on screen). Rating and win rate are in the STATS drawer, not on the card. `ArenaDeckPager`, and at the bottom a light HP row (`arenaReadiness`, no capsule) over the STATS + FIGHT bar. FIGHT attacks the middle card (`vm.deckOpponent`). STATS or a tap on the middle card slides up `ArenaVersusPanel` (no separate comparison sheet). Refresh = trailing toolbar button, fetches a fresh set. REVENGE / HISTORY keep the ScrollView with the hero widget. A row there, and the rival's face in the STATS drawer, opens his profile (starter bots, `npc_…`, have none); on a REVENGE row the Revenge plate is the fight, the rest is the profile.

**The living pit** (2026-12-24, prototype "Живая арена", Art: "the most common screen and the most boring"; `Views/Arena/Pit/`). Behind every tab of the arena, dimmed and still under REVENGE / HISTORY; the title sits in the navigation bar to give the stands the height.
- `ArenaPitScene` is the model (no views, no Metal), `ArenaPitRenderer` draws it, `ArenaPitStage` owns the clock (30 fps, 60 while something flies or the finger moves) and two layers: the painting and the crowd behind the deck, the heap and all that flies in front of it. SwiftUI never redraws for it: the deck tells the stage its scroll offset and the card's frame.
- The skull's eyes stay just above the middle card on every phone (`ArenaPitScene.painting`). Eyes, moon, shake and roar follow the win chance (`expect(page:chance:)`, once the card has come to rest).
- Cards fly out of the skull's mouth (`ArenaOpponentDeck.isOut`), refresh swallows them.
- FIGHT plays `ArenaFightOpening` (cards slam, VS, collide, the duel's curtain falls shut on them), then the duel is pushed with no slide (`fight(isCut:)`) and opens on **the same closed curtain** (`DuelDrapes`, `AppState.duelCurtainIsShut`): it only parts, the fighters already stand in their corners, no cards and no VS again. One curtain per fight, and it is **the rival's race's** (`FighterProfile.race`; human velvet, orc hides, undead shrouds, demon wings, beast pelts: `duel-curtain[-right]-<race>`, `duel-valance-<race>`, no suffix = human). A new race needs its three. The collision throws `arena-blood-splash` at the glass under it (Art, 2026-12-25; the blood drawn in code is gone, do not bring it back). `ArenaFightClock` is the one clock for the cards, the scene and the blood. In full once a day per hero (`ArenaOpeningLog`), about 1.5 s after that; a tap skips; not in the guided first fight, not with Reduce Motion. `vm.refusesFight()` is asked before it.
- Art and jobs: `docs/08_prompts/ARENA_PIT_PROMPTS.md`.

### The gate (hero select)
`CharacterSelectionView` (`Views/Auth/`). Under the skull crest the caption hangs on the painted iron ribbon (`HeroNameRibbon`, tucked under the crest's plaque; 2026-12-26, Art: the plain line "looks like a system one"). Under the deck of cards the heroes stand as wooden pieces on a stone shelf: `GateRosterShelf` (2026-12-26, in place of the round faces on a smoked plate; Art: "everything is stuck together, the plus is not custom, the faces are small", then "the figurines are cool; the name on a plate, the level in a circle like a notification").
- A piece is `Character.figurineAsset`; the chosen one is bigger and lit, the rest stand in the shade. Under each, on the shelf's edge (`slot-shelf`), a kit plate with the name (smoke; gold for the chosen one; `DarkFantasyTheme.gatePieceName`) and the level on the red stud at the plate's corner (`fk-stud`).
- The way to the forge is the hooded piece (`Character.plainFigurine`) in the dark under the painted plus, on a "New Hero" plate. With five heroes it is gone.
- **A name is never shrunk to fit** (Art, the same day, on five squeezed plates with names of three sizes: "let it scroll, since the plates are narrow"). A plate is at least as wide as its name (`GateShelfRow`). While the pieces fit the phone they share its width; a longer shelf is dragged sideways, runs to the glass and brings the chosen piece to the middle. Do not put `minimumScaleFactor` back.
- Sizes are `GateRosterMetrics`: five short names still fit the narrowest phone; a short screen takes the smaller pieces. A slot is the same width whoever is chosen. The pieces rise into the deck's float padding, so the card keeps its size.
- Nothing on the shelf moves by itself. No round faces, no dashed plus, no single plate under the row: do not bring them back.
- Pictures without a server: `DUEL_PREVIEW=roster` (`DuelPreviewView`, `.github/workflows/duel-pictures.yml`).

### The Hero Forge (creation)
`OnboardingDetailView` (`Views/Auth/`): Origin → Class → Name on one stage. 2026-12-29, Art on the card with tiles inside it and a table under it: "очень маленькая аватарка", "не совсем нравится экран со статами"; canvas "Создание героя: крупная карта и статы".
- **The card is the hero** (`ForgeHeroCard`): the gate deck's iron frame, up to 340 pt wide, the art over the whole window. A cutout on the avatar grid stands `ForgeHeroCard.lean` (1.18) of the window's height, so his head comes over the top rail; it is drawn under the frame and again over it, masked to the top band, and the level socket goes back on top. No tiles and no status line inside the card: do not bring them back.
- **What a choice gives is medals** (`ForgeMedalRow`, in `ForgeOriginPanel.swift`): a round iron plate with the stat's sign, "+3" on the gold seal or "−1" on the red one, the name and what a point buys. They hang on the card's lower rail (`ForgeMedalRow.hang`), on the open scene, no panel behind them. A class adds the skull with one to three studs: "Easy to play", "Takes practice", "Hard to master". No tables.
- **Every number is on the card's back** (`ForgeHeroSheet`), turned by the round button on the corner: eight stats (gold above ten, red under it) and Max HP, Strike, Armor, Resist. Those four are the server's (`CreationOptions.preview`, `creation-preview.ts`): never count them in the app. It turns from 280 pt wide; Reduce Motion cross-fades.
- The screen owns the turn (`sheetUp`): a new race deals a new card and the sheet stays up. The crowd of the race fades out before the medals (`ForgeRaceCrowdView.fade`).
- Pictures without a server: `DUEL_PREVIEW=forge`.

### Get Currency (The Hoard)
2026-12-23, prototype "Hexbound goblin shop" (Art: "not a template, everything custom, animated, so you want to buy it all"). `CurrencyPurchaseView` is the business (StoreKit, retries, what the goblin says); the scene is `Views/Shop/Hoard/`. No tabs, no cards: do not bring them back.
- **Shelves** (`HoardShelves.swift`): the goblin behind the counter, the Starter Bundle on it, `hoard-cabinet` with four shelves. A product = one row in `HoardOffer.all` (shelf, x, height, light, his line), measured on a 393-wide canvas and scaled by `HoardLayout.u`. Prices hang on `HoardPriceTag`s, StoreKit's `displayPrice` only; all tags swing on one `ShaftPendulum` clock.
- **Altar** (`HoardAltar.swift`): a tap flies the thing off its shelf, its contents jump out, a swipe leafs on. It is also the purchase ceremony (slam, burst, his joy); the coins into the wallet are `currencyFlights.gain` from `HoardAltar.anchor`. Premium only leads to `PremiumPurchaseView`, which carries the subscription's terms and links.
- **He tells the truth**: a comparison ("same price as the 550 gems, 50 more") only when StoreKit confirms both prices; the Gem Card's figures are the server's; no timers, no struck prices, no MOST POPULAR.
- Exceptions to the motion rules, on purpose (Art approved the prototype): glints, swinging tags and a hop now and then run while the shelves are up; the flight and the slam scale the object. Reduce Motion: everything stands still.
- Art and prompts: `docs/08_prompts/GOBLIN_SHOP_PROMPTS.md`, `scripts/hoard_assets.py`.

### The Gold Mine (the living mine)
`GoldMineDetailView` + `Views/Minigames/Mine/` (2026-12-26, Art on the old list of cards: "very overloaded, nothing is clear, I want it cool like the dungeons, something to explore"; then "closer to the hub", then "grimmer, dirtier, more disgusting, with the lore"). One painted cut through the mountain; do not bring the cards, the signboard or the ladder back.
- **On top only**: the wallet, the quest seal, the finds counter, the foreman and one button with what matters now (haul up, else send, else his line). Everything else is behind a tap on its place: `MineTunnelPanel`, `MineVaultPanel`, `MineFindPanel`. The ride's terms, chest odds and history: `MineTunnelSheet` ("Details and chest odds").
- **Files**: `MineMap` what stands where (mine units, 1000 × 1791.7, y down) · `MineScene` camera, carts, cage, light, no views and no Metal · `MineRenderer` + `LivingMine.metal` · `MineStage` the bridge, the canvas and its fingers · `MinePanels` words · `MineFinds` stories, EN and RU · `MineAtlas` generated by `scripts/living_mine_assets.py`.
- **A new painting** needs `mine-world`, `mine-mask` (R burns, G water, B crystals and blue veins), the numbers in `MineMap`, the lamps, drips and flies in `MineScene`, the wheel's hub in the shader.
- **Money**: the rules stay in `GoldMineViewModel`. A haul is a scene first and a payment when the cage is up (`onArrived`): leaving halfway loses nothing. A tap jumps to the end. Coins fly by `currencyFlights` from the cage (`mine-cage`) to the wallet.
- **Tunnels**: a hero starts with one; the other caves stand boarded up and open in order. A tunnel beyond the third (an old allowance) hangs its tag by the lake.
- **Finds** pay nothing and promise nothing. They are kept on the device (`mine.finds`).
- **Lore**: the mine's gold buys the king water with no blue in it; the blue is in the rock and the lake. Before adding a find, read the Book's `gold-mine`, `scorched-mines`, `the-old-gallery`.
- Exceptions to the motion rules, on purpose: the picture never stops. Reduce Motion: it stands still, no haul scene. 60 fps under a finger or in a scene, 30 at rest.
- Pictures without a Mac: `MINE_PREVIEW=1`, `.github/workflows/mine-pictures.yml`. Prompts: `docs/08_prompts/LIVING_MINE_PROMPTS.md`.

### The Runaway Cart (the mine's bonus ride)
`Views/Minigames/CartRide/` (2026-12-24, Art: "a deep background that moves too … hold a balance, or not take everything"). Rules only in `CartRideEngine` (numbers: `CartTuning`), sound, sparks and HUD in `CartRideStage`, layout of the road in `CartRideScene`, drawing in `CartRideRenderer` + `CartRide.metal`; payout, caps and chest odds are the server's (`runaway-cart.ts`).
- The tunnel is code (relief, bends, lamp light) over two seamless paintings, `cart-wall` and `cart-track`; everything standing in it is a picture from `cart-atlas`. New art = `scripts/cart_ride_assets.py`, which also writes `CartAtlas.swift`; prompts `docs/08_prompts/CART_RIDE_PROMPTS.md`.
- Touches go to the Metal view, not to SwiftUI gestures: a tap counts as the finger lands. What lies over the tunnel takes `.allowsHitTesting(false)` unless it is a button.
- The HUD reads published values that change only when they change (`publish()`); nothing in SwiftUI redraws per frame except the balance beam.
- The cart stands at `CartTuning.cartZ`, about 41% of the screen's width (2026-12-26, Art: it took up half the screen). To resize it move `cartZ`, not `cartWidth`: the width is what keeps the painted wheels on the painted rails.
- The result (`CartRideResultView`, 2026-12-26) is a `RewardCard(family: .mine)` with the cart on it: full, tipped or empty (`reward-art-cart-*`). `RewardCells` counts the gold; the old pile of falling coins had its own clock and could stop it at 0.
- `CartTuning.legSeconds` and `RIDE_LEG_SECONDS` must match, or the server refuses honest rides.

### Black Market
`BlackMarketStage` (2026-12-24): the crate comes down its chain with the timer; knocks play the server's `knock_hints` about the crate that will really open. Under it the counter and `ContrabandWidget`.

### Leaderboard (the hall of champions)
2026-12-19, canvas "кит v2 и экраны" board Л1 (Art: the list was "super boring and templated"). `LeaderboardDetailView` + pieces in `Views/Leaderboard/LeaderboardRowView.swift`:
- `ScreenBackdrop(image: "bg-hall-of-champions")` behind everything; title in the bar, the search lens on the round plate (`.forgedIcon(.round)`) opens the field in a forged trough under it.
- **Podium** (`LeaderboardPodium`): 2nd · 1st (raised) · 3rd — the hero in the standard arch (`portraitFrame(.standard, tile:)`), the place on its seal (`LadderPlaceSeal`: `hero-level-seal` / `ladder-seal-silver` / `ladder-seal-bronze`), name, value with its glyph (`LadderValueIcon`: rank crest on Rating, `icon-xp` on Level, `icon-gold` on Gold).
- **Rows** (`LeaderboardRowView`) on `ForgedPanel(small:)`, 64 pt: place, the hero in a small gilt arch (`ArchPortrait`), name + class · level, glyph, value in gold. Search results use the same row without a place.
- **Your row** is pinned at the bottom (`safeAreaInset`) with a gold light and the YOU tag; a tap scrolls the list to you; off the board it shows your hero with "—".

### Daily quests
2026-12-28 (Art): the day's quests are a sheet of the quest book, `QuestTodayPage` ("Today"): picture, task, pay, and a red ribbon where something can be taken, otherwise the bar and the way there; the day's chest under them. `DailyQuestsDetailView` is the Library itself as a pushed screen (`AppRoute.dailyQuests` opens the book at that sheet, `.library` leaves it on the table), so toasts, level-ups and the claim's card come up over it. Do not lay it over the hub as a cover. Taking the chest puts up the paid board (`QuestBoardDone`) once. While the flag `story_quests` is shut the book holds this one sheet. The server's names are English; `Quest.dayName / dayTask` hold the Russian ones, a new quest type needs its line there and a `dayRoute`. The forged cards of 2026-12-20 are gone.
- **All paid** (`QuestBoardDone`, 2026-12-28, on Art's word about the old "All Done!" with a sword): the painted board is the screen. The day's notices (`reward-bounty-notice` with the quest's banner) under `slot-seal-claimed`, rewards glyph over number so three stand in one row, the chest on the shelf waxed shut with `lore-seal`, the haul of the day, one gold plate to the Arena. Header: the hero's widget with `questsPlace`; open the quests only with `appState.openQuests(from:)`. Claiming the chest opens no reward card: the board plays once (`vm.boardPlays`), seals, chest, coins into the wallet (`CurrencyFlightCenter.withhold` / `release` keep the counter back until then), and `boardOver()` lets a waiting level-up through. Everything is placed in the painting's own points (`BoardLayout`). A new `QuestType` needs a banner and a line in `Quest.epitaph`. Pictures: branch `feat/quest-board*` runs `quest-board-pictures.yml`.

### Guild Hall (Social Hub)
3 tabs: ALLIES / SCROLLS / DUELS. Route: `AppRoute.guildHall`.
- Models: `Social.swift`, `Challenge.swift`, `Message.swift`
- Services: `SocialService`, `ChallengeService`, `MessageService` (all singletons)
- Any player can message any player (not restricted to friends)
- Deep-link: `AppRoute.guildHallMessage(characterId:characterName:)`
- **A conversation happens in the pigeon loft** (2026-12-19 as the raven post, canvas boards С1 / С2; the loft since 2026-12-26, the same room as Messages): `ScreenBackdrop(image: "bg-pigeon-loft", scrim: .text)`, no bars of its own. Header: back, the name in gold + class, the rival in `ArchPortrait` (opens the profile). Status row: `ForgedTag`s (friendship, head-to-head W – L) and a DUEL plate (`.compactFight`, `vm.challengeThreadPartner()`, SENT while a duel to them is pending). Their letters on `ForgedPanel(small:)`, yours on the painted parchment (`scroll-parchment`, 9-slice, 14 pt caps) with the red wax stud (`fk-stud`) once delivered; the time under each in Oswald. A duel they sent you is a card at the end of the thread (ACCEPT / DECLINE). Quick replies `.compactOutline`, the field on the smoke plate, send `.forgedIcon(.gold)`. Empty: `empty-scrolls`.
- **The fights the two had lie in the conversation** (2026-12-31, Art: "in the chat I do not see that we fought, nor how it ended"; `GuildHallThreadFights.swift`): the server sends them with the letters (`fights` of `/social/messages?with=`), `threadEntries` lays letters and fights in one line of time with a tag before each new day (`ThreadClock.day`: Today, Yesterday, Dec 29; never a fixed "Today"). A fight is nobody's letter: `fightNote` lies across the thread on `.forgedWell` in the verdict's colour, the cup or the broken shield and Victory / Defeat, the reader's rating on a `ForgedTag`, who came at whom, the gold he took, the time under it. Rating and gold are the server's and only the reader's own: never count them, never show the other side's pay. A thread with fights and no letters is not empty. Pictures: `DUEL_PREVIEW=scrolls`.

### Hub Building System
Config: `CityBuildingConfig.swift` → `defaultCityBuildings` (name, route, portrait). `route: nil` = no screen yet, the hub leaves it out. Where a place stands on the painting: `CityMap`.
- Badges come from `badgeFor()` — arena (FREE N), achievements (N), battlepass (N), gold-mine (READY), guild-hall (N) — and are painted things on the hanging sign (2026-12-23, `CityBuildingLabel`, `Assets.xcassets/HubBadges`): `.info` = a red pennant swaying on its rod under the plank ("2" over "free", or the bare count; Art's pick of eight), `.critical` = a red wax seal on the plank's corner (the count; a coin for READY), a quest = a brass medal with "!". No capsules. Art: `hub-badge-*` cut from Higgsfield `e5bc0dda-897f-481f-80e9-efb4fdcc0a2c` (seal, medal) and `16a44d52-5c82-44dc-9706-653687081a6a` (pennant), magenta key, same references as the «Плита» kit.

### The Living City (the hub)
`LivingCityView` (`Views/Hub/City/`, 2026-12-23, Art: "the hub in the same style, animated, with relief; the mine is a quarry, the market is a square with a fountain; keep the castle wall, the moon and the clouds in parallax; different weather; dark, nasty, cool"; canvas "Hexbound — живой город"). One painting over the whole screen, HUD on top. It replaced `CityMapView` (a flat ground with ten sprites, their positions from the server) and the Hub Map Editor. Do not bring them back: the server's `hub_layout` is read only by older builds.
- **What stands where**: `CityMap`, in city units (2000 × 857, y down): signs, buildings, spots, fires, chimneys, the gate. The signs are the game's `CityBuildingLabel`; badges as before. **The gate has a sign too, "Adventures"** (`CityMap.gateSign`, 2026-12-27, Art could not find the way out once the button was gone). `CityMap.home` is chosen so that it stands whole on the screen when the hub opens, with the Arena's sign clear of the circles; keep both when moving either.
- **Drawing**: `CityRenderer` + `City.metal`, back to front: sky, what floats in it, the city, what lives in it. Data sets in `Assets.xcassets/LivingCity`, packed by `scripts/city_assets.py`: `city-map`, `city-mask` (R water, G fire, B toxic), `city-relief` (R height, G opaque, B waterfalls), `city-atlas` (moon, clouds, people), `city-horizon`. **A new painting needs all of them and the numbers in `CityMap`.**
- **Loading the paintings** (city and open world): only `WorldRenderer.texture`, where the CPU writes the pixels. Not `MTKTextureLoader` with private storage: a dropped GPU command leaves the texture empty without an error (2026-12-24: a hub with signs and fires but no city after the tutorial).
- **Weather**: `CityWeather`, five skies, three minutes each by the clock, the same for everybody, every second one clear. A tap on the moon turns to the next. **One sky with the open world** (2026-12-26, Art: "weather as on the hub, in the open world"; "the weather can be chosen in Settings"): both ask `WeatherClock.shared` once a frame, nobody keeps a weather of his own. Settings → Graphics → Sky keeps one sky (`GraphicsLoad.Choice.sky`, nil = by the hour); while one is kept the moon only tells its name.
- **People and spots**: seven walkers (`CityLife`) and five painted things (`CityMap.spots`); a tap tells a line. **Whoever tells it is shown over the words** (2026-12-26, Art: "where is the fountain when you tap it"): a place under its own picture, `city-spot-<id>` (a new spot needs one; `isCutBelow` when the picture runs off its lower edge), a resident under `npc-city-<id>`. `TalkPortrait` melts a figure drawn to the waist at its foot (`waistFade`; Art: "where is the fade"): a portrait's straight lower cut is never shown bare, in the city's talk or on a keeper's sheet. Residents and keepers share `NPCTalkPanel` (*What NPCs say*). **A keeper talks over his own room, not on a black sheet** (`.keeperTalkCover`, 2026-12-27, Art: "no dark ground behind the NPC"): the same shade as in the city, `TalkShade`; a touch outside ends the talk. Never a `.sheet`: iOS 26 lays pale glass under a clear one. A place stands still, only people breathe and nod. **No rewards and no promise of one**: gold for them has to come from the server with a daily limit. Pictures without a phone: `CityPreviewView` (`CITY_PREVIEW=1`), `.github/workflows/city-pictures.yml`.
- **Nobody slides** (2026-12-31, Art: "they are flat now, more projections"): a walker is no longer one picture that slides and is mirrored. Each has four painted steps from the side and from the front, and the thief, the only one whose road leads away from us, from behind (`CityAtlas.steps`, `CityStep`; the rat has its run from the side only). `CityWalker.side`: his profile across the picture, his front down it and while he stands, his back up it; he turns at 45 degrees with a short wait, so a bend does not flip him. The legs go by the road covered, never slower than a shuffle. A step hangs by the body's middle and the soles (`CityStep.middle`, `.foot`), which `scripts/city_walker_frames.py` finds when it cuts the strips. No hop and no rocking on the way; Reduce Motion: he stands, facing us. **A new walker needs his strips, or he is not drawn**; a road that climbs steeper than 45 degrees needs his back. Prompts and jobs: `docs/08_prompts/LIVING_CITY_PROMPTS.md`, *The walkers' steps*.
- **Closed places** stand in mist with a dark sign and their level; a tap opens the locked card. After the unlock ceremony the mist blows away.
- **Doors**: a tap leans the camera in, the screen goes dark and the next one is simply there (0.25 s, no slide). Reduce Motion: the plain push, still city, no lightning.
- **Tutorial**: the frame of the arena (or the shop) comes from `CityStage.guideFrame` while `GuideManager.hubFocus` is set.
- 60 fps under a finger or in flight, 30 at rest, nothing while another screen lies over the hub.
- Prompts and job ids: `docs/08_prompts/LIVING_CITY_PROMPTS.md`.

### The map of the whole world
`WorldAtlasView` (`Views/Dungeon/OpenWorld/`, 2026-12-27, Art: "a tap opens a map of the whole world, only the hub and the adventures are open, at least four more places are closed"; "fouler, more horrible, true to the lore"; "the circles and the widget on every page, the big map too"). A layer, not a screen: `HubView` and `OpenWorldView` each own an `AtlasStage` and lay the view **under** their header and circles, which stay where they are. The map circle opens it, glows with a cross while it is up and closes it.
- **What is on it**: `WorldAtlas` / `AtlasLand`. The City and Adventures can be gone to: the hero's figure walks the road, the camera goes down, the screen changes in the dark. Fallen Sky, The Spine, Dry Cities, Listening Wood, The Scream: a card with the land's line, its page in the Book and "No road yet"; no date and no promise. The hand at the top is `hand`: no plate, no "No road yet", its page is `the-map-nobody-drew`. Every closed land has a page of its own in the Book (`AtlasLand.page`, volume 5), never a neighbour's; a new land needs its page on the site first. Names and lines are in English and Russian (`name(in:)`, `line(in:)`), the Russian name is the page's title.
- **Lore**: it is the skin of one of the First and he still screams. Never say it in the game; the Book only hints.
- **Where it stands**: `AtlasLayout`. The hide fits between the header's lower edge and the foot of the screen; the plates keep clear of the circles (`rail`, measured by the host). The common circles step away when a card would meet them.
- **Drawing**: `AtlasRenderer` + `WorldAtlas.metal`: height, sea, blood, eyes that blink, the mouth that opens when the hand squeezes, then snow, smoke, crows, rain, flies in one call. Read when it opens, given back when it closes; the city and the land underneath stand still meanwhile. 30 fps at rest. Reduce Motion: one still picture.
- Prompts, jobs, packing: `docs/08_prompts/WORLD_ATLAS_PROMPTS.md`. Pictures without a phone: the atlas stops of `WorldPreviewView`.

### The Open World (the way into every dungeon)
`OpenWorldView` (`Views/Dungeon/OpenWorld/`, 2026-12-23, Art on the shaft: "scrolling from dungeon to dungeon is boring", he asked for a real map of several screens; canvas "Hexbound — открытый мир") is the one dungeon list: a painted land you drag in every direction, the second half of the hub. It replaced `DungeonShaftView`; before that came the card list, the overland `DungeonMapView` inside the hub and `DungeonUnlockCeremony`. Do not bring them back.
- **Way in**: `AppRoute.dungeonMap`, pushed by the hub's Adventures button, the city's gate (its sign says the same), the map of the world, the first-dungeon quest and the daily quest. **Way out**: the painted gate, or the map of the world (first circle at the side), which empties `mainPath`. Pinched out, a second circle leads back to the hero.
- **Header and circles** (2026-12-27): the hero's widget as on the hub (`UnifiedHeroWidget`, `.world`; a tap opens the hero) and nothing under it, no back arrow and no title. The first circle at the side is the map of the world (`WorldAtlasView`, below), then what the hub's rail has too (`HudCommonCircles`: Tribute, the Library, Letters, Settings; `HudCircle` in `Views/Components/HudCircles.swift`). The Library's circle took the place of Quests (Art, 2026-12-28): its one number is the rewards to take (`AppState.dayRewards`) plus the pages not read (`LibraryNews`); with a reward waiting it opens the quest book at "Today". **One badge**: `CountStud`, the red `fk-stud`, top right, on the circles, the spines, the quest book, its ribbon and the quest keeper; no orange, no green, no number on a ribbon. A card that would reach them on this phone sends the common four away until it is down (`WorldLayout.fits(circles:over:)`; on the smallest phone "back to the hero" goes too). `heroBottom` / `navTop` / `headerBottom` are the measures. The hub keeps its gold **Adventures button** at the foot of the screen (2026-12-28: it was taken away with the circles and Art asked for it back; do not remove it): the map of the world and the painted gate with its sign lead out too. Nor a sound button (Art, 2026-12-27): "All sound" is in Settings.
- **What stands where**: `WorldMap`, in world units (1500 × 2000, y down). Dungeons, their mist, the dragon, the roads the hero walks, the spots. `WorldMap.sorted` orders any dungeon list; use it wherever "the next dungeon" matters. A dungeon the server sends and `WorldMap` does not know gets no pin: add its place with the dungeon.
- **The hero's pawn** is a wooden figurine of his race and class (`Character.figurineAsset`, `Assets.xcassets/Figurines`, 2026-12-25), here and on the Descent's map. **It turns on its base as it walks** (Art, 2026-12-29: "from the front, from behind and from the side, everywhere they are"): `FigurinePiece(figurine:turn:)`, up the map its back, across its side, down and at rest its face; the living dungeons do the same in `core.js` (`turnHero`). A piece that walks is never a bare `Image(figurineAsset)`; standing ones (the gate, the login, the round button) show the face. A new race or class needs its figurines, all three sides: `docs/08_prompts/FIGURINES_PROMPTS.md`.
- **Markers** (2026-12-24, Art: "it is not clear what can be tapped"; canvas "Hexbound: панель точки на карте"): a dungeon's name is a forged plate-button (`DungeonPlate`: ember with the boss's face for the next one, smoke with the seal for the rest; from afar only the name; 60 pt near, its two lines set by ink, see *Lettering on a fixed-height piece*). Spots, 23 painted things with a story, are gold studs from afar and at the screen's edge and open into a hexagon with their own picture up close (`SpotMarker`, `WorldStage.nearSpots`). No circles: Art turned those down. Room for events and mini-games later. Never write "not yet" there.
- **Bubbles to the quests** (`QuestBeacons.swift`, 2026-12-31, Art: "every quest of the journal marked with such bubbles, so that it is clear where to go and what to do"): the bubble that led to the next boss leads to every place the quest book sends to, here and in the city. `QuestGoal.all` reads the book (story, the door, the day's jobs; jobs at one place are one bubble; a job done anywhere, a potion or an upgrade, has none), `BeaconLayout` spreads up to six along the edge of the clear area, `BeaconBubble` draws picture, tip, name with progress, and the wax for story and errands. A tap rides to the place and the ribbon says the task (`tellJobs`); a house in the city is entered through the gate, a land from the city through the gate too. **In sight the bubble stands on the place itself and is still the button** (`QuestMarks`, the same evening, Art: "it vanishes and there is nothing to tap"): on the ground of the map, the tip down at it, with the progress; over a house's sign, in a dungeon's doorway, over a marker, in the gate for what lies beyond it. `signposted` on both stages says which ones are at the edge, so a goal never has two or none. Words of any length: the layout goes by `captionWidth`. On the map of the whole world each open land has its quests (`AtlasQuests`): Adventures in a row under its plate, the city at both hands of the hero. Settings → Game → "Quest marks" (`SettingsManager.marksQuests`) turns all of it off. A new `QuestType` needs a line in `QuestGoal.place(of:)`, a new story quest works by its `ways`.
- **The card** (`WorldPointCard`): a `ForgedPanel` with a window into the place and a figure on its sill that sticks out of the frame. Open dungeon: the next boss, a tap in the row calls another (`WorldBossRow`: a green check, `BeatenCheck`, on everyone ever beaten, it stays when the dungeon refills; grey lies now, in colour he can be fought, unmet dark; no red cross, Art, 2026-12-29); closed: the last boss in chains, its lore, what opens it, a button to the current one; spot: the thing itself; dragon: head and claws. No empty card without a figure: a new spot needs `spot-<art>`, `spot-icon-<art>` and `spot-window-<art>` (`scripts/world_spot_windows.py`), a new dungeon `world-window-<id>` and a `worldTint` (`scripts/world_point_assets.py`). The way into the Book is `WorldBookLink` (2026-12-26, Art: "the link is hard to see, make it an asset"): the Library's ribbon in the colour of the page's volume (Places pale, Trials & Beasts brown) pulled out of the painted Book (`lore-book`); not a line of text with an SF Symbol. The breathing figure and its sparks are exceptions to the motion rules, on purpose; they stop when the card is down. It closes by the X on its corner, a pull down, a tap or a drag on the map, or a second tap on the same place. Art in the window must stay `.allowsHitTesting(false)`: SwiftUI clips what is seen, not what is tapped. The last boss's `boss-*-full` carries no On-Demand tag: every hero sees it here from level 1, long before the dungeon's art pack is fetched (`BossArtPacks`).
- **A place's card** (`WorldPlaceCard.swift`; 2026-12-27, Art: "the hero on the chain, and do it so for all of them"; canvas "Hexbound: карточка Watchtower"): the window is the place itself, painted **without** its thing (`WorldPlaceWindow`); the thing stands on the left, what goes on there is on the right third. A place whose task is closed by level has a chain across the sill (`WorldLevelChain`): red-hot as far as the hero has come, his face walks there every time the card comes up, the level he needs is on the iron at its end; the thing is colder, the watchtower's torch is out (`spot-tower-cold`). Under the lore the task by name, its rule in one line and the server's pay (`WorldDeedPlate`; a new deed needs a line in `WorldDeed.tasks`), then one row (`WorldPlaceAction`): what it takes or what stands in the way, and **one button with one word** (Go, Start, Fight, Again). Go never dies: it leads to the nearest open place that still pays today. Without the deeds (Release) the card is the thing, its lore and the Book. Dungeons keep their own chains: they open by a boss, not by a level.
- **Landmarks**: `clockwork_citadel` and `infernal_throne` are painted but switched off on the server: "No road leads here yet." They turn into dungeons by themselves when the server sends them.
- **Drawing**: `WorldRenderer` + `OpenWorld.metal`, one draw for the painting (water, lava, crystals, cloud shadows, mist, relief) and one for everything small (snow, spores, embers, smoke, crows). Its data are `open-world-map` (the painting), `open-world-mask` (R water, G lava, B purple) and `open-world-relief` (R height, G waterfalls): **a new painting needs all three, and the numbers in `WorldMap` and `WorldLife.fires`.**
- **Moving**: a system `UIScrollView` in `WorldStageController`; the pins are SwiftUI inside its zoomed content. The painting draws in the same transaction as the scroll, that is what keeps the pins glued to it. The land always covers the screen (Art: no black behind the map): no bounce, no zoom out past its height; only under an open card does it climb higher, and it slides back when the card closes. 60 fps or better under a finger or in flight, 30 fps at rest.
- **Music of the card** (Art, 2026-12-30): while a dungeon's card is up the map plays that dungeon's theme (`lw-<dungeon>-a-theme`), and the map's own track is back where it was when the card closes. `AudioManager.playDungeonTheme`, asked by `OpenWorldView` from `cardDungeon`. The themes carry no On-Demand tag: a closed dungeon's pack is not on the phone yet.
- **Weather**: the city's sky lies on the land too (`WeatherClock`, see The Living City): its light, rain with lightning (a limb from over the screen down to a place on the land, `.thunderRumble` through `WorldStage.onStrike`), bone ash, the sparks of a blood moon, hex fog in the low lands with green lights. `WorldRenderer` turns a `CitySky` into the four weather numbers of `WorldFrame`; **a clear night must leave the painting exactly as it was painted** (every weather term is 0 or 1 there), and so does weather switched off in Settings. Rain, ash and sparks fall over the screen; splashes, lights and the lightning are in world units and ride in the one sprite draw (`WorldSprite.angle`, `.squash`). No rain loop yet, here or in the city: `SFX.rainAmbient` has no file and `AmbientZone.hubRain` is never set. Pictures without a phone: `WeatherPreviewView` (`WEATHER_PREVIEW=1`) and `.github/workflows/weather-pictures.yml`.
- **The omen** (`Omen` in `CityWeather.swift`; 2026-12-26, Art: "very rarely the lord of this world looks out, in the worst weather, with lightning", then "sew a secret into the omen"): in a storm one strike in forty (`Omen.odds`, no sooner than `Omen.rest` after the last) is his. On the land the lightning lights everything but the shadow of He Who Remembers: `open-world-shadow`, a stencil sampled by `worldGroundFragment`, laid over all that is seen and glued to the land for the second the strike lasts (three beats of light instead of one). On the hub the sockets on the horizon blaze cold. Thunder as always, a heavy haptic, **no words on screen and no reward**: it is a thing seen. **The secret is in the shadow**: his right arm is a stump, his left hand is whole, so the left hand the Night Feeders keep is not his. A witness of the land's shadow hears the rumour `Omen.rumour`; it opens a question at the cultist, whose answer opens one at Old Umber (`CityTalk`, keepers' questions now mind `needs` too). A new stencil must keep the stump and the hand, or the city's talk lies. To look at him: Settings → Developer → "He looks at every strike" (Debug builds), or `OMEN_TEST=1`. The stencil: `python3 scripts/world_shadow_asset.py <master>`, jobs in `docs/08_prompts/OPEN_WORLD_PROMPTS.md`.
- **Unlocking**: a cleared dungeon queues `AppState.pendingDungeonUnlocks`; the hero walks the road there and the mist lifts. A tap skips it, Reduce Motion goes straight there.
- **The dragon's lair** is a cave in the far corner of the land, not a dungeon; its card opens `DragonLairView` (below).
- **Whoever walks there** (`WorldFolk`, 2026-12-28, Art: "scattered over the open world… some mobs walking as in the hub… you poke a snag, it opens, a coin drops… from afar they are not seen, when you come closer they appear… living their own life"; prototype: the artifact "Hexbound — живность за стеной"). Fourteen kinds of walkers, ten kinds of finds, three painted things and the lamps. **Files**: `WorldFolkKinds` who they are, their roads, lines in both languages and the page's table · `WorldFolk` the life (roads, tricks, what they are to one another, the finger, the picture) · `WorldFolkCard` the card, the portrait, the journal. **How near**: walkers show from 0.76–1.0 pt per unit (the everyday view is 1.07), finds from 1.25–1.55, before that only their glint; the names pale at 1.4–1.9; the pinch ends at `maxZoom` 2.5. **Nobody walks sideways** (Art): each has a front, a back and a side strip, and since 2026-12-31 (Art: "in the open world too") every walker has the two three-quarter strips the king's barrel had alone, `-df` towards us and `-db` away, both going to the right: between his profile and his front or back he shows those (`WorldFolk.slanted`, the borders are in `turn`). A three-quarter strip is one plain cycle; a trick (the open mouth, the block of ice, a pilgrim's bow) is painted from the side only. How tall a three-quarter view stands is `slantSize`, the same numbers as `SLANT` in `scripts/world_folk_add_strips.py`, which adds strips to the page without packing it anew. Drawn by `WorldRenderer` in one call between the land and the small sprites, `worldFolkVertex/Fragment`; the page `world-folk` keeps its holes (`texture(holes:)`). A finger goes to them first, on a building's ground too (`WorldPins.onFolk`); names and markers win over them. **What a find holds is the server's** (`/api/world/finds`, `world-finds.ts`, ECONOMY_RULES R23): the app shows what was dealt, opens it under the finger and asks; while the `world_finds` flag is shut nothing lies about, and a debug build lays one of each for show and pays nothing. A new walker needs his three strips, a portrait and lines in both languages; new finds also a line in `FIND_KINDS`. Art: `python3 scripts/world_folk_assets.py`, then `python3 scripts/world_folk_anchors.py`: it finds the body in every frame (`WorldFolkArt.anchors`), or it jumps sideways with each step. Whoever goes in a file (`files`) stands on the leader's trail by distance, never on its nearest recorded point: from point to point he twitched (2026-12-28).
- **Deeds** (in every build since 1.0.6, `WorldDeed`): a spot's own mini-game is still the web prototype in `Resources/Deeds`, opened by "Take it on". It speaks the game's language (`HX_EMBED.lang`; English is `js/en`, written by `python3 scripts/deeds_english.py` from `scripts/deeds_english.json`: run it after any change to the page's Russian). **The first go is shown** (`js/demo.js`, Art, 2026-12-27: "it is not clear how to play"): a gauntlet plays a small board of the real game; a new game gets its entry in `HX.DEMO`. **A plate is pressed by the lifted finger** (`quick()` in `js/core.js`): WebKit sends no click while the scene keeps changing, so in a running game the way out and the rules did not answer. **The purse is the server's** (`/api/world/deeds`, `world-deeds.ts`, ECONOMY_RULES R20): the button shows the go's stamina and the line under it what the place pays today (`WorldDeedOffer`); "Take it on" asks `/start` first (stamina is taken there), the page's result goes to `/finish`, the page shows only what the server paid (`HX.reward`), and that flies from the card's figure (`WorldCardMetrics.figureAnchor`) into the hero's header with the real numbers (`OpenWorldView.bringHome`). Gold and XP only, once per place a day; the page sells nothing. While the server keeps the `world_deeds` flag shut the deed is played for nothing and says so. **Ten notches of difficulty** (Art, 2026-12-27): the card's row `WorldNotchRow` picks an open one, the server says which are open and opens the next after a win (`WorldDeedOffer.notchOpen`, `WorldDeedGo.climbs`), the page reads `HX_EMBED.server.notch` (`js/notches.js`: a new game needs its row there); the rules on the page and `WorldDeed.tasks` name no number a notch changes. **A win is an event** (`js/win.js`, Art, 2026-12-28): every game ends through `ctx.win`, which celebrates and counts out gold, XP, notches and today's round; do not show a win in a plain `modal`. `docs/02_product_and_features/WORLD_DEEDS_PROTOTYPE.md`.
- **Every fight is the arena's dice duel** (Art, 2026-12-26: "everywhere in the game the fights are only that fight"; the dragon and the bosses for one or two heroes get a board of their own in a later release). So a place that is a fight is never played on the page: the Crossroads' go names who waits (`WorldDeedGo.rival`) and `OpenWorldView.fight` pushes `AppRoute.interactiveBattle(…, opponentType: .pvp, deedSessionId:)`. The same duel as the arena's, without the stands; the server settles the go with the fight and answers `source: "deed"`, which the result screen reads as a duel with no rating whose Continue leads back to the map. A new place that is a fight joins `WorldDeed.duels` (and `duel: true` on the server); do not build a fight screen of its own, in the page or in Swift. **Your Outline** (Art, 2026-12-28) is one too, though he walks (`WorldDeed.outline`, `WorldFolkCard.offer`): the hero against his own copy, drawn dark (`FighterProfile.isOutline`, `.inShadow`). The rest of the walkers have a line and at most a coin.
- Exceptions to the motion rules, on purpose: the land lives all the time, and entering leans the camera into the gate.
- Pictures without a Mac: `WORLD_PREVIEW=1` (`WorldPreviewView`: every state of a name plate, every kind of card, a Pro and the smallest phone), `.github/workflows/world-pictures.yml`.
- Prompts and job ids: `docs/08_prompts/OPEN_WORLD_PROMPTS.md`.

### The Dragon's Lair
`DragonLairView` (`Views/Dungeon/DragonLair/`, 2026-12-23, Art: "super baroque, super scary; for now only graphics and a Coming Soon sign"; canvas "Hexbound — логово дракона"). Route `AppRoute.dragonLair`, from his cave on the open world. A picture, not a feature: no server call, no reward, no way to fight.
- **One clock**: `LairScript` holds every time (he wakes, the party runs in, the ten-second fight, the sign). The painting, the party and the sign are pure functions of it.
- **The painting**: `lair-dragon` is one picture with the scene twice, asleep on the left half and awake on the right, because a SwiftUI shader takes one image. `DragonLair.metal` goes from one to the other zone by zone; the light of the runes is the difference of the two. A new painting must keep both halves pixel-aligned, and the eye and mouth points in the shader must follow it.
- **The party**: `DragonLairParty` draws in the canvas's 402 × 874 points. One hero of each class; the dice are real cubes with the game's skins (`dice-skin-*`) and the class runes (`lair-mark-*`). No loose dice on the ground: Art had them removed.
- **The «i»**: lore, "The final trial" (four players, one of each class), when it opens. "Coming Soon" is Art's own wording for the sign and this panel.
- Exceptions to the motion rules, on purpose: the whole screen runs all the time (nothing is read through it), and entering leans the camera into the cave. Reduce Motion: he is awake and still, no sounds.
- Prompts and job ids: `docs/08_prompts/DRAGON_LAIR_PROMPTS.md`.

**The raid** (`SkargathRaidView`, `Resources/SkargathRaid`, 2026-12-27; canvas "Hexbound: рейд на Скаргата"). `AppRoute.dragonLair` opens `SkargathLairView`: the raid in debug builds, the picture above in the store build. This is the dragon's own board, the one exception to "every fight is the arena's dice duel".
- **The way in** (Art): the fight goes on behind a grate; a tap on the stone in it brings it near, the five bones go in, the grate goes up. The four behind it are flesh and in their own colours (Art, 2026-12-28: "I don't like the heroes being like shades"); when it goes up they run.
- **He never stands still** (Art, the same day: "the dragon hardly moves"): `body()` in `js/raid.js` writes his pose every frame (head, its turn, wings, jaw, paws) and the shader bends the painting by it; he looks at whoever throws, bites, breathes, brings a paw down. A shader that does not compile leaves a still picture without a word: `skargath-page.test.ts` guards the names, the console says `Skargath stands still`.
- **The server decides** (`/api/world/skargath`, ECONOMY_RULES R24). It sends dice, not results: the page plays them through its own copy of the rules. `js/rules.js` and `backend/src/lib/game/skargath/rules.ts` change together; `skargath-rules.test.ts` plays 400 fights through both. While the lair is shut the page plays alone: all five bones, any seat, nothing kept.
- **The page** is served from `hexbound-raid://` (`SkargathFiles`): from `file://` WebKit lets no picture into WebGL. It talks through one channel that answers (`raid`); its sounds are the app's own (`SFX` by raw name), so `seal_stamp`, the fanfare, is never one of them.
- **Five bosses hold the bones** (Art, 2026-12-28; `skargath/fingers.ts`): Mycora, Magroth, the Rime Scavenger, the Nameless Drowned, Malachar (Nyxul while the Throne is shut). `HandFinger.swift`: the finger on a boss's card and the scene where it drops (`bone_won`). The same five stand in the Book, on the lock (`raid.js`), in the tavern's receipt (`TavernFinger`) and in `LoreTrail`: change them together.
- `js/view.js` reads the markup in `index.html` ({{value}}, `sc-if`, `sc-for`) into React; the drawing is 402 × 874 and is scaled whole.

### The Library (the Book)

`Views/Achievements/Library` (2026-12-26, replaced the list): eleven volumes on two shelves, one flies to the table and opens, pages turn by swipe, a candle lights the shelves. The same room stands on the site (`wiki.html` in hexbound-landing); the text always comes from there.

- **Files**: `LoreBook` text and its rules · `LoreTrail` where a page leads · `LoreLibraryModel` state and the timing of every move · `LoreLibraryView` room, shelves, table · `LoreLibraryPages` contents, page, scrolls · `LoreLibraryMenu` the menu of the whole Book, bookmarks · `LoreLibraryLife` candle and vermin.
- **Leads** (Art: "what matters in the lore must stand out, and be a link to the place"): `LoreClue.all` holds the sentences, word for word in both languages. They are written in red on a wash of light, and the place hangs under the paragraph on a wax seal; a page about a place carries its seal at the top. A tap goes through `AppState.travel(to:)`: a building opens, or the world map rides to the point (`worldGoal`) and shows its card. A building not yet open names its level. After the Book's text changes run `python3 scripts/check_lore_clues.py`.
- **The eye over a rival** (Art, 2026-12-29): `RivalEye` is drowned on a bot, open on a real player who is in the game, shut on one who is away; no eye when `isBot` is nil, nor on the player himself. Who is away is grey too (`greyWhenAway`: arena, ladder, profile), but never in the duel, where grey is the dead. A tap on either opens the page, `the-drowned-eye`, through `AppState.openEyePage()` (the cover hangs on `MainRouterView`). Alone it is `RivalEyeButton`; inside a row that is a button, `eyeSpot()` + `opensEyePage(_:)`; in the duel it is only a sign.
- **The way back**: every card on the world map has "In the Book". A small place is learnt on sight, a dungeon's or the dragon's page by asking there.
- **Getting about** (2026-12-27, Art: one button below, the arrow and the title above, no candle on a page, and a quick way out): on a page the arrow leads to the shelves, the one plate below is "Contents 20 / 31" (the page's number lives on it), the cross top right closes the Library at once, back to the item, the map or the city it was opened from. From the contents the arrow leads back to the page they were opened from, or to the shelves. The candle lights the shelves only.
- **The menu of the Book** (2026-12-27, Art: a menu by theme and by bookmark over the whole Book): the contents of a volume lie under a small shelf of all eight, a tap opens another; the second leaf holds the reader's bookmarks and the page he stopped at (`LoreMarks`, on the device). The one plate there marks the page the menu was opened from (`pageBehind`). A sheet follows the finger, the edge of the next shows under it; while it is held (`isHeld`) nothing on it is pressed.
- **How it is played** (2026-12-27, Art: "explain every game step by step, with pictures: what moves where, the stages, how to win"): the page of a place that has a game carries its rules under the story (`LoreHowTo.swift`), and a link down to them under the seal. Words and pictures: `Resources/HowTo` (the dice duel on the Arena's page, the Runaway Cart) and `Resources/Deeds/howto` (the 22 deeds). `the-crossroads` shows the arena's duel. The pictures are never drawn by hand: `python3 scripts/howto_pictures.py [name…]` plays the real games in a browser to the right moment and puts the marks on (`scripts/howto/marks.js`: the bone hand taps, gold = where it goes, red = no, green = yes). The boards there are examples, not the game's own boards: do not give the answers away. **Change a deed's rules, numbers or look → take its pictures again and read its text again.** `python3 scripts/check_howto.py` holds the two together. Under the duel's rules stand all 36 runes, a class at a time (`LoreRuneList`, `Resources/HowTo/runes.json`): **a rune whose words change in `runes.ts` needs its Russian read again in `scripts/howto_runes.py`, then run it** (CI checks).
- **Beyond the Wall** (2026-12-28, Art, with the prototype's journal: "do we have this in the library?"): the first page of volume VI (`LoreDeedsPage.swift`, `Page.deeds`) lists every spot with a deed: not done today, done today, too early. Price, pay and level are the server's (`/api/world/deeds`), names the Book's; the deed and its kind are `LoreDeedWords` (a new spot needs its line, `scripts/check_howto.py`). A row opens the place's page at its rules, and there the arrow leads back to the list (`isFromDeeds`), not to the shelves.
- **New ink**: `LoreRead` keeps what was read, on the device; the first visit counts only what the hero came by in the world.
- Exceptions to the motion rules, on purpose (Art approved the prototype): the volume scales up off the shelf, the candle and the vermin never stop. Reduce Motion: all still, a volume is simply open.
- **Art**: `python3 scripts/lore_library_assets.py <hexbound-landing>` writes `Assets.xcassets/LoreLibrary` from the site's files. Pictures of it: `LIBRARY_PREVIEW=1`, `.github/workflows/library-pictures.yml`.
- **The quest book** (2026-12-28, approved by Art): the fighter's own diary, "The Path", lies on the table among 13 things, each with one line of lore. It is there only when `/api/quests/story` answers `open` (flag `story_quests`); otherwise the two dice lie there. `StoryBook` store and what was read · `QuestPage` the words in both languages (first person, no gendered word), acts, things · `QuestBookModel` state and the timing · `QuestBookView` sheets and the table · `QuestActCard` title cards and the well. The ids and their order are the server's (`story-quests.ts`): a new quest needs both sides. A finished quest writes its outcome once, then the wax falls (`.waxStamp`, never the fanfare). Whatever leaves no trace on the server is told by `.storyHears(_:)` or `StoryStore.hear`. Pictures: `LIBRARY_PREVIEW=quests`; art: `scripts/quest_book_assets.py`, `docs/08_prompts/QUEST_BOOK_PROMPTS.md`.

### The Living Dungeons
`LivingDungeonView` (`Views/Dungeon/Living/`, 2026-12-24, Art: "the dungeon pages are boring, uniform and pixelated; every dungeon a separate living world, every boss his own location, better than the new hub"; prototype: the artifact "Hexbound — живые подземелья"). One screen for a whole dungeon: the painted land with ten places, the way between them, each boss's own room. It stands behind `AppRoute.dungeonTrail` (`DungeonEntranceView`).
- **Two worlds of code.** What happens on the picture is JavaScript, `Resources/LivingWorlds`: `core.js` (places, camera, small life), `rooms.js` (boss rooms, the tricks of the entrances), `game.js` (order of events), `worlds/<dungeon_id>.js` (one dungeon: its story, hosts, a hundred lines per entrance) with its numbers in `.json`. They came from the approved prototype word for word and run in JavaScriptCore (0.7 ms a frame without a compiler). Do not rewrite them in Swift. Swift does the heavy part: `LivingRenderer` + `LivingWorld.metal` draw, `LivingArt` unpacks, `LivingSound` plays, `LivingScript` is the bridge.
- **The frame is a list of numbers.** `host.js` writes blocks, `LivingRenderer` hands them to the shaders as they are. The structs in `LivingWorld.metal` are that format: change `host.js`, the structs and `LivingRenderer.Format` together.
- **Who decides what.** Scripts: picture, camera, sounds, when a scene ends. App: every word and button (`LivingPanels`), energy, health, progress, rewards (`DungeonRoomViewModel`, the same as the old screens). The script says which screen it is (`tell('screen', …)` → `LivingStage.Screen`), the app calls the functions marked `app:` in `game.js`.
- **The fight is on the dice table** (Art, 2026-12-24: "do not forget that the boss fight is on the dice table, as in the arena; we show the boss bursting in, or the field of victory; delete nothing"). In his room he bursts in, then FIGHT: he comes at the camera, it goes dark, the table is simply there (no slide, `opensTableInTheDark`). Back from it he burns to ash in his room, `DungeonVictoryView(onward:)` hangs over it, its button sends the hero down the next way. A second try gets only the last second and a half of the entrance.
- **What he leaves** (2026-12-25, Art: "every boss his own grave, it opens like a chest; behind him chests, gold, a crystal; opened by a tap on the thing itself, not on a button"): after his fall the room holds his grave (`lw-<dungeon>-g<n>`: shut on the left half, open on the right), a chest, a sack (first win only) and sometimes a crystal (`lw-shared-loot`; it glints, or it is lost among the room's own crystals). `rooms.js` draws them and knows what the finger meant (`lootAt`), `LivingLoot` shows what comes out: gold as a number, one or two items to be taken one by one. No "take all", and the button on appears only when the room is empty. Everything is in the bag from the moment of victory (`dungeon.room` in `/pvp/match/complete`). Where a default spot is bad, a room of `worlds/<id>.js` says `loot: { chest | sack | gem: [u, v] }`. `DungeonVictoryView(onward:)` is what an older server gets.
- **The torch** (2026-12-25, Art: "when you drag a finger there is a light; it needs a burning torch"): `drawTorch` in `core.js`, on the map and in the rooms. The fire is `FLAME` points above the finger and the light comes from there. Painted pale, coloured by the world's `touch.halo`; the Realm of Light (no halo) burns black. Sheet `lw-shared-light`, `scripts/living_light_sheet.py`.
- **Hidden things** (Art: "hide small things: crystals, coins, scrolls with lore"): one at each place, `finds` in `worlds/<id>.json` says where. Unseen until the torch comes near (a short glint now and then gives it away), then a tap takes it. What lies there, what it gives and the pages' texts are the server's (`dungeon-finds.ts`, `/dungeons/find`); an older server hides nothing. A finger held still for 0.4 s only lights, it does not open the place.
- **The dungeon's page** (`DungeonInfoSheet`, redone 2026-12-26, Art: "cooler and more epic, the cards are templated, no link to the lore"): a card per boss, two in a row, in the item card's frame (`BossLairCard`, Art, 2026-12-27; the next one in gold), a tap opens his lair over the page, `BossLair`: the boss's own room (`lw-<dungeon>-r<n>`, the pit while the pack is not here) from edge to edge, he at full height, the room's name and line, what he keeps, the ribbon into the Book (a keeper has his page, the others open the dungeon's). Names and lines come from the worlds: after changing `place` or `lore` run `python3 scripts/living_places.py`. The banner is the land itself: `python3 scripts/dungeon_banners.py`. Since 2026-12-27 it is low (248 pt), with everything in one group on it, as things and not lines of words: `DungeonToken` (shield = level, crystal = energy, chest = upgrades, a tap opens who keeps one) and `DungeonHeads` (all bosses on a chain, a tap opens the lair); no tabs: the lore is the Book in the left corner (`WorldBookLink`, the dungeon's page).
- **What stands on his door comes from the server** (2026-12-29): what a boss pays and what the hero's level weighs against him are `BossInfo.door` (`BossDoor`: `gold`, `xp`, `levelGap`), sent by `/dungeons/list` (`doors`) and, for a beast, by `/world/beasts`. Show them (`LootPreview.bossGold(boss)`, `LevelGapLine.line`: "4 levels above you · your blows −15%, his +15%", in `danger`); never count a boss's pay or the level rule in the app. Before the list has come the card shows the least any boss of that floor pays, with its plus.
- **One button, one place** (2026-12-29, Art: "three identical buttons open the same screen"): before a boss the thing he drops opens its own card (`WorldDropRow` → `.dropCard`), the scroll top right opens the dungeon's page with every boss, the Book beside FIGHT (`lore-book`) opens his page in the Library (`BossInfo.askBook`), the dungeon's page stands in the same volume. "Loot & lore" stays only on the world map's card, where nothing else leads to the page. While the Book lies over the room the world sleeps (`openBook` / `closedBook`).
- **An item opens on the shop's card everywhere.** A drop is `LootPreviewSheet`, the spoils of a fight `SpoilsCard`: both are `ItemDetailSheet(dropMode:)`. Never build another item window.
- **Laps**: a cleared dungeon sleeps; it wakes by itself on the next UTC day or at once for gold or gems (`LivingWakeSheet`, ECONOMY_RULES R6.6). The world map says who stands again (`DungeonSelectViewModel.risen(in:)`: "9 stand again" on the plate, the row, the card), never "Cleared" over them. `DungeonLap.slain` is this lap's count, `dungeonProgress` the furthest boss ever: what opens other dungeons reads the second.
- **The old screens stay**: `DungeonTrailView` + `DungeonRoomDetailView` serve every dungeon without a world, and take over by themselves when a world cannot run (no Metal, a script that keeps failing). Switch for debug builds: the screen catalog.
- **Art**: data sets `lw-<dungeon-id>-*` in `Assets.xcassets/LivingWorlds/<dungeon-id>`, put there by `scripts/living_worlds_art.py` from the prototype's folder. `-d` = data sheet, six grey maps: slope across, slope down, height / burns, flows, hangs. Training Camp is in the app; the others are On-Demand Resources, tag `world-<dungeon-id>`. `LivingPacks` fetches them ahead of time (the dungeon the hero is in, and after six bosses the next one: hub, world map, on the way); `LivingDoorView` is the wait at a door that is not open yet, and without a network the old screens take over. Debug builds carry all of them.
- **Sound**: `LivingSound`, its own AVAudioEngine (two takes of the music that cross-fade, loops of places, effects with side and pitch). Effects are the game's `.caf` files by name. `AudioManager` is ducked for `.world` while it sounds.
- **Tests**: `node scripts/check_living_worlds.mjs` plays every world from the first boss to the last without a screen (CI runs it). `.github/workflows/living-worlds.yml` lets the app walk through a dungeon on a simulator (`LivingPreviewView`, `LIVING_PREVIEW=<id>`) and keeps pictures and a film. `LIVING_HAND=1` leaves the preview to a finger: win, lose, fps, next dungeon. On a phone (debug build): three taps on the dungeon's name show fps, script and GPU time.
- 60 fps under a finger and in scenes, 30 at rest, nothing while another screen lies over it; the picture gets softer by itself on a phone that cannot keep up.
- Exceptions to the motion rules, on purpose: the world lives all the time, and a boss's name slams in.
- Scripts are formatted: `npx prettier@3 --config scripts/living_worlds.prettierrc.json --write "Hexbound/Hexbound/Resources/LivingWorlds/**/*.js"`.
- Prompts, job ids and the art pipeline: `docs/08_prompts/LIVING_DUNGEONS_PROMPTS.md`.

### Another player's profile
`CharacterProfileView` + `RivalStatus.swift` (2026-12-24, Art: "use the ready elements from my own profile"; a first version with the hall behind the whole screen was turned down the same day: too bright, the controls got lost). Pushed as `AppRoute.characterProfile`, own header, no navigation bar.
- **The hero screen's pieces**: `TabSwitcher` HERO / STATUS. HERO = the big rival in his hall (`HeroStage`, Art, 2026-12-27; its shade keeps the top and everything under the slots dark, which the hall of 2026-12-24 did not) behind `IntegratedCharacterCard` (gear, HP; his rank stands under the slots; a worn item opens `ItemDetailSheet(viewMode:)`), his hall and frame named on `ForgedTag`s, Report. STATUS = over `ScreenBackdrop(image: "bg-armory")`, the arena's own `ArenaVersusPanel` (any `ArenaRival`) with every stat in `details`, then `PvPStatsWidget(.compact)`. A number is one line, `VersusBar`: your bar to the left, his to the right, the name between them. A rival's number never stands without yours.
- Always pass `seed: id` to a rival's portrait: seeded bots carry skin keys the game has no art for, and without a seed they show the class icon.
- **Dock** under the thumb: ally (square plate), Message, Challenge.
- **Profile and conversation link to each other**: pass `fromThread` / `fromProfile`, the button then pops back instead of pushing a copy. Never push one over the other without the flag.
- **Dialogs hang on the screen's root**, never on a view inside a `ScrollView`: `.forgedDialog` is an overlay of the view it is on, and the next blocks draw over it.

### Settings (the alchemical machine)
`SettingsDetailView` (2026-12-26, Art's canvas v4: "a mechanism from the Middle Ages, magic, alchemy"). Own header, no navigation bar; opens on `mainPath` and at the gate on `authPath`, so routes go through `SettingsViewModel` (`saveProgress`, `switchHero`, `newHero`).
- **The machine** (`SettingsMachine`): one 402 pt board scaled to the screen's width; the live hero in the ring, four orbs. Choosing an orb springs the hand, the dial and the gears; the swelling orb is Art's exception to the no-scale rule. Under it the iron plate stretches by its cap insets.
- **Pieces** (`SettingsPieces`, `Assets.xcassets/SettingsMachine`): rows on iron keys with porthole icons, levers, valve-and-tube volumes, brass / enamel plates, lit keys for choices. A new setting is a `SettingsLeverRow` or `SettingsLinkRow` on its page in `SettingsPages`. Every text has both languages: `language("…", "…")`.
- **Letters** (2026-12-26, Art: "I don't like the serif font in Settings"): rows and small print are Oswald in both languages (`language.machineText` 20, `language.machineNote` 16), like the orbs' labels; headings and plates stay Pirata / Ruslan. No Fell or Old Standard here: those are the Library's. A row is 70 pt at least: a title and a note in Oswald need 69.4 by their line boxes, and a row without a note stands as tall. The lines keep their boxes because a row may wrap; no negative spacing.
- **Silence keeps the level**: `SettingsManager.bgmLevel` / `sfxLevel` are what the player set, `bgmVolume` / `sfxVolume` what is heard. Never write 0 to mute.
- **Graphics**: `GraphicsLoad` is the one place renderers ask for pixels a point, frames, weather, the kept sky and shake. A new Metal scene, camera shake or full-screen particle layer must read it. "Ease off when hot" lives there: 30 frames when hot or in Low Power Mode, softer picture when hot. "Arena crowd" (Art, 2026-12-31) is there too: off, the next duel has no `DuelStands`, neither faces nor their shouts and throws; the presets leave it alone.
- **Notifications**: `PushNotificationService.setNotifications(on:)`; off drops the local reminders and the server's token. The two kinds under it gate the local reminders only: server pushes know no kinds yet.

## Asset & Icon Rules (CRITICAL)

### Combat Zone Icons — Assets, Not Emoji
**Never use emoji (⚔️, 🛡️, 🎯, 🦿) for attack/defense zone indicators.** Always use asset images:
- `head` → `Image("icon-helmet")`, `chest` → `Image("icon-chest")`, `legs` → `Image("icon-legs")`
- **Canonical mapping**: `StanceSelectorViewModel.zoneAsset(for:)` — use everywhere, never hardcode.
- **Sizes**: 32×32 in zone selector buttons, 18×18 in inline labels, 16×16 in compact rows.
- **WidgetPill**: Use `imageAsset:` parameter (not emoji `icon:`) for zone icons.

### Card Icons — Assets, Not Emoji
**Never use emoji (🎯, 🎁, ❓) as icons in HUD cards, banners, or WidgetPills.** Always use asset images from `Assets.xcassets`. For WidgetPill, use `imageAsset:` parameter.
- `FirstWinBonusCard` → `Image("reward-first-win")`
- `QuestRewardWidget` → `Image("arena-quest-scroll")` on the gold stud (`ForgedIconPlate(.gold)`); compact banners (quest reward, battle invite, low HP, inbox error) share one painted strip, `ForgedBannerStrip(tint:)`; no connection = a crimson `ForgedPlate`; shop offers = `.forgedPanel`
- `DailyLoginCard` → `Image("hud-gift")`

### HUD Cards Over Map — Opaque Backgrounds
Any card/banner/widget floating over the map **must use `DarkFantasyTheme.bgSecondary`** as background fill — NOT translucent tints like `color.opacity(0.08)`. Translucent cards become invisible against dark map artwork.
- Background: `RoundedRectangle(...).fill(DarkFantasyTheme.bgSecondary)`
- Stroke: at least `opacity(0.5)` and `lineWidth: 1.5` for visibility
- If interactive, wrap in `Button` with `.buttonStyle(.plain)`, add `chevron.right`, SFX + haptics on tap

### Enemy Avatar Mirroring
In combat, VS, and comparison views, **mirror the enemy avatar horizontally** with `.scaleEffect(x: -1, y: 1)`. Player faces right (default), enemy faces left (mirrored). Applies to: `CombatDetailView`, `ArenaDeckCard`, `ArenaVersusPanel`.

### Hero Avatars — One Grid
Every skin portrait in `Assets.xcassets/PremiumAvatars` sits on one square grid (2026-12-19): eye line 0.375, chin 0.525, head centre 0.5 of the canvas, bust running off the bottom edge. Views can therefore crop and scale every skin the same way. New or redrawn skins go through `python3 scripts/avatar_grid.py` with measured eye/chin/centre (entries in `scripts/avatar_grid.json`), never through the bbox ingest. Prompts, the grid and the fix for cut-off generations: `docs/08_prompts/PREMIUM_AVATARS_PROMPTS.md`. Race `dogfolk` is shown as **Beastfolk** (`CharacterOrigin.displayName`); keep the raw value.

### Assets vs Emojis
Replace emojis with game assets when available. Add `assetIcon` computed property to models.

### SF Symbols — Prefer Project Assets (CRITICAL)
**Always prefer `Image("asset-name")` over `Image(systemName:)` when a matching asset exists in `Assets.xcassets`.** SF Symbols break the dark-fantasy art style — they look like iOS system UI, not a game.

Known mappings (add to this list when new ones are found):
- `envelope.fill`, `envelope.badge.fill` → `Image("hud-inbox")`
- `lock.fill` → `Image("icon-padlock")`
- `bubble.left.fill`, `message.fill` → `Image("hud-inbox")`
- `gift.fill` → `Image("hud-gift")`
- `bell.fill`, `bell.badge.fill` → `Image("hud-inbox")` (or a dedicated bell asset if added)
- `chevron.left`, `arrow.left` → `Image("ui-arrow-left")`
- `chevron.right`, `arrow.right` → `Image("ui-arrow-right")` (only for standalone nav arrows — row disclosure `chevron.right` is fine)
- `chevron.up`, `arrow.up` → `Image("ui-arrow-up")`
- `chevron.down`, `arrow.down` → `Image("ui-arrow-down")`
- `speaker.wave.2.fill` → `Image("hud-sound-on")`
- `speaker.slash.fill` → `Image("hud-sound-off")`
- `die.face.5.fill`, `dice.fill` → `Image("ui-dice")`
- `gearshape.fill`, `gear` → `Image("icon-settings")`
- `cart.fill`, `bag.fill` → `Image("icon-shop")`
- `trophy.fill` → `Image("icon-pvp-rating")` or `Image("icon-leaderboard")` (pick by context); `GameGlyph("trophy.fill")` falls back to the `icon-wins` cup
- `flag.fill`, `scroll.fill` → `Image("hud-quests")` / `Image("hud-daily-quests")`
- `person.fill`, `person.2.fill` → use the class weapon `CharacterClass.iconAsset` (`class-arms-*`) or the race face `CharacterOrigin.iconAsset` (`race-face-*`), always through `iconAsset`; `icon-fights` means a fight, not the Warrior
- `sparkles`, `star.fill` (XP) → `Image("icon-xp")`; anywhere else `sparkles` means magic or a special effect and `GameGlyph` draws `icon-magic`
- `chart.line.uptrend.xyaxis` (rating) → `Image("icon-pvp-rating")`; rating up/down → `reward-rating-up` / `reward-rating-down`
- victory → `Image("icon-wins")`; `xmark.shield.fill` (defeat) → `Image("icon-losses")`
- `megaphone.fill` (announcement) → `Image("hud-quests")`
- Empty-state glyphs (`tray`, `shield.slash`, `bell.slash`, …) → an illustration from `Assets.xcassets/EmptyStates` via `EmptyStateScene`

**When it's OK to keep SF Symbols:**
- Standard chrome no player notices: `xmark` (close buttons — `.closeButton` style), `eye` / `eye.slash` (password visibility toggle), row disclosure `chevron.right`, `checkmark`
- Temporary placeholders explicitly marked `// TODO: replace with asset`
- Dev/admin screens (ScreenCatalogView, DevPanel)

**Every icon goes through `GameGlyph`** (`Theme/GameIcon.swift`), never `Image(systemName:)` or `systemImage:` (Art, 2026-12-28, over "Failed to Load": "all icons are custom"). `GameGlyph("xmark")` looks the art up in `GameIcon.painted`; size it with `.font(...)` like a symbol, or `.resizable()` + a frame. Two kinds of art, `Assets.xcassets/GameGlyphs`:
- `mark-…`: signs cut from bone (close, plus, check, chevrons, arrows, stars). Templates: `.foregroundStyle` colours them.
- Pictures (`icon-…` and other assets) keep their own colours; `.foregroundStyle` does nothing to them.
- A new icon: look in the catalogue first, then cut a new one (`scripts/game_glyph_assets.py`, `docs/08_prompts/GAME_GLYPHS_PROMPTS.md`) and add the pair to `GameIcon.painted`. `scripts/check_painted_icons.py` (CI) fails on a system symbol and on a name without art.
- One symbol, two meanings: pass the asset (`GameIcon.stamina`, `.poison`, `.shard`). Ranks are the painted crests (`PvPRank.icon`), races and classes their `iconAsset`. A row of the system's menu takes `GameIcon.menuIcon("icon-trash")`.

## Sizing Rules

### Minimum Font Size (CRITICAL)
**Minimum font size is 16px.** No text in the app should be smaller than 16px — including SF Symbol icons, price labels, captions, badges.
- `LayoutConstants.textBadge`, `textCaption`, `textLabel` are all set to **16**. Do NOT lower them.
- Only exception: emoji glyphs where the size controls the glyph, not readable text.

### Spacing in new interface (CRITICAL, Art's standing rule, 2026-12-28)
Holds for every new or changed screen, card, row, button, tag, bubble and toast, and for HTML prototypes of them (same numbers in px). Measured on the painted art: a small panel's rim takes 7 pt, the big one's 8.

| Where | At least |
|---|---|
| Words inside `.forgedWell()` / `.forgedPanel(small: true)` | 12 pt on every side (`spaceMS`) |
| Words inside `.forgedPanel()` | 16 pt (`spaceMD`), 24 (`spaceLG`) where lines reach the iron corners |
| A one-line fact plate (`itemCardPlate`) | 8 pt above and below, 12 at the sides |
| Between the lines of one block | 2 to 4 pt (`space2XS`, `spaceXS`), never negative |
| Between two lines set by their ink (`.inkLine`) | 7 to 10 pt |
| From the last baseline to a rim | 7 pt on a panel, 4 on a plate or button |

- **Two lines on a button**: `PlateTwoLines`. **Two lines on any fixed height**: `.inkLine` on both, see below.
- **A line that can grow** (a name, a number, a server's or translated text) shrinks before it is cut: `.lineLimit(1)` comes with `.minimumScaleFactor(0.75)`, or the text wraps. "Achieve…" is a bug.
- **A highlighted word keeps the font of its line**: colour and weight only, never a size of its own.
- **Before a PR**: `python3 scripts/check_plate_lettering.py`, then look at the piece in a picture on the smallest phone (iPhone SE) with the longest words it can get. The script does not see widths.

### Lettering on a fixed-height piece (CRITICAL)
Words over a painted plate, tab or box of a fixed height are not clipped and not warned about: when they need more room than the piece has, they are drawn over its rim (2026-12-26, the dungeon plate on the world map: two lines in 52 pt, the level stood on the bottom edge).
- **A line box is not the letters.** Oswald's box is 1.48 × its size, its capitals 0.81; Pirata's 1.29 and 0.79. Two lines never fit a plate by their boxes, and a negative `spacing` to squeeze them is how this bug is made.
- **A kit plate's face is 76.5 % of its height** (`ForgedKitMetrics.plateFaceTop / plateFaceBottom`). Leave 5 pt of it free around the ink, top and bottom together, or more.
- **Two lines on a plate are set by their ink**: `.inkLine(size × cap height)` on each (`Theme/ForgedKit.swift`; `DarkFantasyTheme.displayCapHeight` 0.793 for Pirata, `numeralCapHeight` 0.81 for Oswald, `bodyCapHeight` 0.727 for Inter) in a `VStack` with a real, positive spacing. See `DungeonPlate` in `WorldPins.swift`. A kit button of two lines (a deed and its price) takes `PlateTwoLines`, never a `VStack` of two `Text`s.
- **A kit button keeps its own height** (56, compact 36): `.frame(height:)` after `.buttonStyle(.primary)` does not resize the plate, it only makes it hang out of its slot. Pick another style or give it the room.
- **The phone's Text Size does not reach the game**: the root pins `.dynamicTypeSize(.large)` (`HexboundApp`), and so does every `UIHostingController` of our own (`WorldStageController`, `CityStageController`). `Font.custom(_:size:)` grows with that setting, and every plate here has a fixed height. A new hosting controller pins it too.
- **Gate**: `python3 scripts/check_plate_lettering.py` (CI job "Lettering Fits Its Plates") adds up every fixed height, and every panel with two lines or more, against its content with the font files' own metrics, and finds lines that are cut without shrinking first. `--report` lists all it measured, tightest first. It reads only what is written as a number: a new plate still gets looked at in a picture.

### Section Spacing — `sectionGap` Token
**Use `LayoutConstants.sectionGap` (16pt)** for the main `ScrollView` → `VStack(spacing:)` on every content screen.
- **`sectionGap` (16pt)** — gap between major blocks. Use for main `VStack(spacing:)`.
- **`spaceLG` (24pt)** — reserved for dramatic separation inside modals, empty states, auth screens.
- **Do NOT use `spaceLG` for main screen content VStacks** — too much gap, especially with component padding.

### TabSwitcher Padding
Every `TabSwitcher` must use:
```swift
.padding(.horizontal, LayoutConstants.screenPadding)
.padding(.vertical, LayoutConstants.tabSwitcherPaddingV)
```
Token: `tabSwitcherPaddingV = 8`. Do NOT use raw `spaceSM` or skip vertical padding.

### Close/Dismiss Buttons
Always use `.buttonStyle(.closeButton)` (`CloseButtonStyle`). The label is just `Image(systemName: "xmark")` — it keeps the layout and the accessibility; the style draws the kit's round iron stud with a forged cross over it (32×32, painted pressed state).

## CodingKeys vs convertFromSnakeCase (CRITICAL)

`APIClient` uses `.convertFromSnakeCase` globally. Rules:
1. Backend sends **camelCase** (default Next.js) → **do NOT add CodingKeys** — decoder handles it
2. Backend sends **snake_case** → CodingKeys raw values must be **camelCase** (what decoder produces)
3. **Only explicit mapping** for Swift keywords: `case characterClass = "class"`

Silent decode failures have caused: nil socialStatus (no Guild Hall badge), broken dungeon combat (no UI shown).

## SwiftUI Code Patterns (CRITICAL)

### Optional VM + NavigationStack
All `@State var vm: VM?` screens MUST add `.transaction { $0.animation = nil }` on root content inside `if let vm`. WARNING: this overrides `withAnimation()` — use `.animation(_, value:)` on specific views instead.

### Key Rules
- `stride(from:to:by:)` → wrap in `Array()` for `ForEach`
- `.stroke()` has no `dash:` — use `StrokeStyle(lineWidth:dash:)`
- Never ternary between different `ButtonStyle` types — use `if/else` with full `Button` in each branch
- `SFX` cases: `.uiTap`, `.uiConfirm`, `.uiError`, `.uiPurchase`, `.uiLevelUp`, `.uiRewardClaim` — there is NO `.uiSuccess` / `.tap` / `.confirm`; verify in `Persistence/SFXCatalog.swift`
- `APIError.serverError` has 2 values: `(statusCode: Int, message: String)` — always destructure both
- Complex `body` → break into sub-methods with `: some View` return type

### API Endpoints
- Every backend route lives under `/api/…`; the base URL carries no prefix. `APIClient` asserts `hasPrefix("/api/")` in DEBUG. Add constants to `Network/APIEndpoints.swift`, never inline strings.

### APIClient Signatures
`APIClient` is an `actor`; it exposes only typed calls — there is **no** `getRaw`/`postRaw` (removed; the names still appear in old docs):
- `get(_:params:)` — positional first arg, `params: [String: String]` (NOT `endpoint:`, NOT `queryItems:`), returns `T: Decodable`
- `post(_:body:)` / `patch(_:body:)` — body is `Encodable?`. **Never pass `[String: Any]`** — write a small `Encodable` struct (bodies are encoded with `.convertToSnakeCase`)
- `delete(_:)`
- Decode a tiny response struct even for fire-and-forget calls (e.g. `ClientEventAck`)

### Model Properties
- Character has `.avatar`, NOT `.skinKey`
- `PvPRank` has NO `.displayName` — use `.rawValue`
- `LeaderboardEntry`: `characterClass` is String, convert with `CharacterClass(rawValue:) ?? .warrior`

### Property Access
Before accessing a model property — **verify it exists** in the struct/class definition. Do NOT assume computed properties like `resolvedImageKey` exist. Different models (`Item`, `ShopItem`, `LootPreview`, `EquippedItem`) have **different property sets**. Always check the specific type definition.

### Manually Constructed Items
When creating `Item(...)` manually (not from JSON), **pass ALL display-relevant fields** — especially `imageKey`, `catalogId`, `consumableType`. The `ConsumableInventory` table does NOT store `imageKey` — must be mapped client-side via `InventoryService.consumableImageKeys`. If you add a new consumable type, add mapping to both `consumableDisplayNames` AND `consumableImageKeys` in `InventoryService.swift`.

### Force Unwrap Policy
Zero force unwraps. Use `if let`/`guard let`/`?? default`. Only exception: hardcoded URL literals with `swiftlint:disable`.

### Optimistic UI Updates
All mutating actions MUST update UI immediately. Pattern: update local → toast + haptic → API in background → on error, revert.

Toolkit (latency pass 2026-10-15 — `qa-reports/LATENCY_AUDIT_2026-10-15.md`):
- **Currency/XP:** `appState.creditRewardOptimistically(gold:gems:xp:)` (rewards) / `applyOptimisticCurrencyDelta` (signed, purchases) → keep the returned `RewardCredit`; on failure `appState.revertRewardCredit(credit)`. Never restore a gold/gems snapshot — it clobbers concurrent changes.
- **Claim modals:** build `ClaimRewardConfig` from data the client already has (quest/achievement/BP/login/mail/mine amounts) and show it on the tap. Per-screen modal → `appState.holdLevelUpForCeremony()` + release in `onDismiss`; root modal → `appState.claimRewardConfig = cfg`, on failure `appState.withdrawClaimReward(cfg)`. Quest claims from widgets → `QuestService.claimQuestOptimistically`.
- **Refresh vs. optimistic state:** a list refresh must re-apply in-flight/just-made claims (see `withInFlightClaims`, `QuestService.recentClaims`) — never let a pre-claim snapshot resurrect a CLAIM button.
- **Sequenced mutations:** rapid taps on the same list (equip) use a sequence number; only the latest response is applied (`InventoryViewModel.beginMutation/endMutation`).
- **Navigation never waits on the network:** push first, show the screen's loading state, inject data when it lands (`ArenaViewModel.pushCombatScreen`). No `asyncAfter`/`Task.sleep` before a push — except a deliberate ceremony (boss slam, run start fired in parallel) or a short delay so a pop finishes before the next push.
- **Cache reads for display:** `cache.staleX()` (any age) + background revalidate; `cachedX()` (TTL) only decides whether to refetch.
- **Main thread:** no file/audio/image decode in `body`/`onAppear`/tap handlers — `SFXManager`, `AudioManager`, `AmbientManager` load on background queues; `AssetManager` cache is untracked by Observation.

## Navigation Rules (CRITICAL)

### dismiss() vs mainPath
**Never use `@Environment(\.dismiss)`** for screens in the programmatic `NavigationStack(path: $appState.mainPath)`. It can desync the path binding and cause navigation loops.
- Use `appState.mainPath.removeLast()` instead.
- `HubLogoButton` already implements this pattern — always use it for back navigation (the painted gold arrow `ui-back-gold`, no plate, `.forgedBack`, since 2026-12-19).
- **Bar items go without iOS 26's glass platter:** end every `ToolbarItem(placement: .navigationBarLeading / .navigationBarTrailing)` with `.noGlassPlatter()` (`ScreenLayout.swift`). iOS 26 sets bar items on a shared Liquid Glass platter — the dark rounded square Art saw behind the back arrow (2026-12-19); our bar items are painted controls. The keeper's talk button (`.keeperTalk(id)`) is his face in a round gold rim, `CityTalk.Keeper.face`, never a chat glyph (Art, 2026-12-26).
- `dismiss()` is only safe for sheets (`.sheet`, `.fullScreenCover`) and non-path-based navigation.
- **Do NOT use the hexbound-logo for back navigation.**

### dismiss() in Multi-Context Views
Views appearing in **multiple NavigationStack contexts** (e.g. `DungeonRoomDetailView` in both `mainPath` and `dungeonPath`) **must use `@Environment(\.dismiss)`** — NOT `appState.mainPath.removeLast()`. `dismiss()` works regardless of which NavigationStack the view is inside.
- **Exception**: `HubLogoButton` is only used in `mainPath` context, so it can keep using `appState.mainPath.removeLast()`

## Code Safety Rules (CRITICAL)

### Enum Switch Exhaustiveness
When adding a new case to ANY Swift enum with computed properties using `switch self`:
1. **Search all `switch` statements** on that enum — every one must handle the new case.
2. `BurstStyle` has **5 computed properties** with switches: `colors`, `defaultCount`, `duration`, `radiusRange`, `sizeRange`. Adding a case requires updating ALL 5.
3. Same for `VFXEffectType`, `ItemRarity`, `ModalType`, etc.
4. Don't just add `default:` to silence the compiler — give correct values.

### ViewModifier Parameter Changes
When adding a new parameter to a `ViewModifier` struct:
1. **Search ALL callers** — not just the `View` extension, but direct struct initializers too.
2. Direct initializers do NOT get default values from the extension function.
3. **Prefer using the extension** (`.shimmer(...)`) everywhere.
4. Always add default values to struct properties OR ensure the extension is the only entry point.

### Color Shorthand Extensions
When using DarkFantasyTheme colors as `.bgAbyss`, `.textPrimary` (shorthand without prefix), these must be registered as static properties on both `Color` and `ShapeStyle` in `DarkFantasyTheme.swift`.
- **Currently registered**: `bgAbyss`, `bgPrimary`, `bgBackdropLight`, `textPrimary`
- **Preferred**: Always use full `DarkFantasyTheme.xxx` prefix. Only use shorthand when already registered.

### Progress Bar Frame Guards
All GeometryReader-based progress bars MUST clamp width fraction to `[0, 1]`:
```swift
.frame(width: geo.size.width * max(0, min(1, fraction)))
```
Pattern: see `UnifiedHeroWidget` for correct `max(0.02, min(1, ...))` (the forged HP bar clamps in `HPSpan`).

### Async Closures in Sync Parameters
`ErrorStateView` and similar components expect `() -> Void` closures. When calling async functions inside, ALWAYS wrap in `Task {}`:
```swift
// ✅ CORRECT
ErrorStateView.loadFailed { Task { await vm.loadData() } }
```

### pbxproj: Scan ALL .swift Files
After any build failure with "Cannot find X in scope", check if file exists on disk but is missing from `project.pbxproj`:
```bash
find Hexbound/Hexbound -name "*.swift" | while read f; do
  base=$(basename "$f")
  count=$(grep -c "$base" Hexbound/Hexbound.xcodeproj/project.pbxproj)
  [ "$count" -lt 3 ] && echo "MISSING: $f ($count refs)"
done
```

## File Hygiene

Never leave `.bak`/`.backup`/`.tmp` files in `.xcodeproj` bundle. Verify after pbxproj edits:
```bash
ls Hexbound/Hexbound.xcodeproj/ | grep -E '\.(bak|backup|tmp)$'
```

## Replacing / Refactoring Code

1. Delete old code first — no duplicate symbols
2. Search file for old name before finishing
3. Search all callers and update signatures

## Animated Overlays — Extract to Separate Files

When an overlay/modal needs local `@State` for animation (scale bounce, count-up, multi-phase choreography, skip logic):
- **Extract to a standalone View file** — `@ViewBuilder` methods cannot own `@State`
- Pass data + `onDismiss` closure, keep animation state internal
- Before writing custom animation — check existing toolkit: `RewardBurstView`, `NumberTickUpView`, `HapticManager.coinCascade`, `MotionConstants.springBouncy`

## Root-Level Overlays — Survive `currentScreen` Transitions

If an overlay must stay visible while `appState.currentScreen` changes (loading while destination view mounts, cross-fade between onboarding steps, daily login over any screen), it **must live at app root** in `HexboundApp.swift` and be driven by an `AppState` flag.

**Do NOT** mount a `.loading`/`.forging`/`.celebration` overlay inside a screen that is the *source* of a `currentScreen` transition. When `currentScreen` changes, `HexboundApp` cross-fades the old view out (with `.animation(.easeInOut(0.3), value: currentScreen)`) and the overlay goes with it — the destination view then synchronously decodes its backdrop assets on the main thread, leaving the user staring at near-black `bgAbyss` for 1–3 seconds with no loading UI.

**Pattern (BUG-53 Daily Login, BUG-08 Hero Forge):**
1. Add a `Bool` flag on `AppState` — e.g. `var isForgingHero = false`
2. Create a reusable `XxxOverlayView` under `Views/Auth/` or `Views/Components/` (never inline in `HexboundApp`)
3. Mount at root: `.overlay { if appState.isXxx { XxxOverlayView().transition(.opacity).zIndex(N) } }`
4. Add `.animation(.easeInOut(duration: 0.3), value: appState.isXxx)` next to the existing `currentScreen` animation
5. ViewModel raises the flag **before** the API call, lowers it **after** `Task.sleep(for: .milliseconds(~350))` so the destination screen gets time to paint its first frame under the overlay
6. Wrap the VM state with `defer { isCreating = false }` — never rely on view unmount to clean up `isLoading`/`isCreating`/`isSubmitting` flags, SwiftUI View structs have no deinit guarantee and the success path typically routes away from the View

zIndex layers currently in use (keep ordered): Loading 100, LevelUp 120, DailyLogin 150, HeroForge 200, SessionExpired 250.

**Reference root overlays** (`HexboundApp.swift`): `OfflineBanner`, `NotificationLayersView` (`CurrencyFlightOverlay`, coins in flight, under `ToastOverlayView`, the ribbon), `LoadingOverlay`, `LevelUpModalView`, Daily Login popup, `SessionExpiredModalView`, `HeroForgeOverlayView`. All follow this pattern.

**The root chain is cut into `let` steps** in `HexboundApp.body` (`screens` → `layered` → the app's wiring). As one expression it was past what the type checker takes: one more bare `.overlay { }` failed the build with "unable to type-check this expression in reasonable time" (CI, 2026-12-18, twice). A new root layer joins the step it belongs to, with `alignment:` spelled out on its `.overlay`; if the error comes back, cut that step in two.

## UI/UX Design Rules

- **3-second rule** — player understands screen instantly
- **One goal per screen** — one primary CTA
- **No dead ends** — every state has a next action
- Min touch: 48pt, primary buttons 56pt+. Thumb zone bottom 60%. Max 4-6 visible actions.
- Loading: skeletons > spinners > blank
- Read design system files before any design work. Check existing components in `Views/Components/`.

## Two languages (2026-12-31)

Art: "a full Russian translation, not only the voices but everything." The game is whole in English and in Russian; the player picks in Settings (`GameLanguage`), until then the phone decides.

- **A word a player reads is written twice, where it stands**: `tr("Shop", "Лавка")`. In a view that already watches the choice (`@AppStorage(GameLanguage.storageKey) private var language`), `language("Shop", "Лавка")` is the same thing. No bare `Text("Shop")`, no bare `title: "Shop"`. `tr` reads `GameTongue` (observed): a body that calls it is drawn again when the language changes. A `static let` keeps the language it was first read in until the game is opened again, so prefer a computed property for a table of words.
- **A name that is also a key stays English in the data** (a boss, a dungeon, a place, a thing, a keeper's title, a rune, an enum's raw value: the Book's page, the portrait, the voice and the server find it by that name) **and is translated where it is shown**: `boss.name.tr`, `Text(spot.name.tr)`. `.tr` looks in the city's talk and then in `WorldRussian` (`Localization/WorldRussian.swift`, written by `python3 scripts/l10n/world_russian.py` from `scripts/l10n/world_russian.json`; CI runs it with `--check`). A new thing in the catalog, a new boss or place needs its line in that JSON.
- **Do not compare with a translated word.** `badge.text == "READY"` breaks the day the badge is made with `tr`. Keep the mark English and translate at the `Text`, or compare with the same `tr(…)`.
- **Russian has no "5 fights"**: write the number after a colon (`"Побед: \(n)"`), or `ruPlural(n, "бой", "боя", "боёв")` when `n` is an integer. Do not write a hero's or a rival's deed in the past tense: their sex is not known ("Бой покинут", not "Ты вышел").
- **Names of buttons in a hint are the Russian ones** («В БОЙ», «Перебросить», «СТАТУС»). A Russian line that changes loses its recording until it is recorded again (`scripts/npc_voice/README.md`).
- **The display face has Cyrillic**: `displayFace` is `SkargathDisplay-Regular`, Pirata One with the Cyrillic of Oswald 500 at nine tenths of Pirata's capitals (`python3 scripts/l10n/build_display_font.py`). Pirata's outlines, widths and line are untouched, so every display token serves both languages and `check_plate_lettering.py` measures it as before. The Book, Settings and the world's plates keep Ruslan Display (`titleCyrillic` and its kin). Russian words run longer: a one-line label gets `.minimumScaleFactor(0.75)`.
- Still English: VoiceOver labels, and the sentences the server writes itself (talent nodes, achievements, weekly challenges, letters).

## Headline type and forged blocks (2026-12-21)

- **Headlines are Pirata One** (`DarkFantasyTheme.displayFace`, the file `SkargathDisplay-Regular.ttf`: Pirata with Russian letters, see *Two languages*): `title`, `section`, `cardTitle`, `cinematicTitle`, `buttonLabel(Compact)` and the other display tokens. Title case, never caps — no `.uppercased()`, no `.textCase(.uppercase)`, tracking ≤ 0.5 on these tokens. Art: "капс уродкий", Oswald headlines were "шаблонный".
- **Numbers stay Oswald**: counters with `.monospacedDigit()` use `numeral` / `numeralLarge` / `numeralHuge`, not a Pirata token.
- **No system dialogs**: `.forgedDialog(title, isPresented:, medal:, message:, field:, actions:)` (in `GameModal.swift`) replaces `.alert` / `.confirmationDialog`. Medals: `.skull` (irreversible loss), `.flag` (give up / skip / report), `.key` (access, purchase), `.scroll` (choice, notice), `.padlock` (session).
- **No flat rounded rectangles with a 1 pt stroke for blocks inside a card**: `.forgedWell(tint:)` (ForgedKit) — the small iron panel, tinted from below when the block means something (danger for a loss, rarity for a drop). Counters on the HUD sit on `ForgedPlate`.
- **Shop signboard** is the painted `shop-signboard` (job `6129bb37`, hub-sign `e1966cf1` as anchor), words set in code on the plank.
- **Duel shield** (2026-12-29, Art: "different shields for different classes, and bigger") is the defender's class's own: `duel-shield-<class>`, measures in `GuardShieldArt` (warrior: spiked round, tank: tower, mage: violet ward, rogue: crossed daggers, buckler and cloak; `docs/08_prompts/CLASS_SHIELDS_PROMPTS.md`). On it stands **what really covers the zone** (`GuardCover`, 2026-12-29, Art): the worn helmet / chest / legs (else boots) from `match/start` `worn`, nothing worn = `bare-<race>[-female]-<zone>` (`BareParts`), monsters and bots without a hero = the class's emblem. The plain blue `duel-shield` (job `7ae8a861`) stays in the choice window and on the dungeon card. Block: slam, sparks, ring, a star of cracks that stays. Break: cracks flare, the shield is cut radially into shards that fly and fall (`DiceShieldShatter`, Canvas, ~1.1 s; Reduce Motion drops them straight down).
- **Descent run screen**: the room is full-bleed — under the HUD (no HUD bar, a top darkening instead) and past the panel's top, fading into it; dust and embers drift (`DescentAmbientDust`).
- **Dice brackets**: a die changed this round is framed by four gold corner brackets (`DiceTapReticle`, centred `centerDrop` 0.1 die below the slot point); your dice are changed in the choice modal, not by a tap on the table. Never draw a flat ring or outline over a 3D die — it reads as a squashed disc on top of it. Boss powers use the same brackets tinted, the icon on a round forged stud. Status tags are `ForgedTag`s.
- **Hero cards on a busy backdrop** (forge, arena deck) sit in a pool of shade (`.cardShade()`), never a coloured halo. Choice tiles (origin, class): the icon in the forged tile, the name under it in Pirata.
