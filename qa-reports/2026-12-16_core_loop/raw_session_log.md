# QA log Wed Dec 16 18:05:42 EST 2026
## 01 Welcome
- Cold launch under debugger: black screen ~50s in background capture, content appeared after interaction. UNVERIFIED (may be capture artifact).
- PLAY = guest, but nothing says progress is tied to device / not saved. 
- Ghost buttons (Sign up email / Log in) low contrast; particles over footer legal text.
- AX: visible "ALREADY HAVE AN ACCOUNT? LOG IN" vs AX "LOG IN TO EXISTING ACCOUNT"; PLAY button AX label not exposed (AX press resolved to heading).
- Custom navy Sign in with Apple style — check HIG (Apple button must be black/white/outline).
- PLAY → "LOADING" spinner over dimmed welcome ~3-5s, then Hero Forge.
## 02 Forge: Origin (step 1/3)
- "MALE HUMAN" eyebrow + "HUMAN" title redundant.
- Large dead gap between title and stat chips.
- Arrows flank MALE/FEMALE toggle but actually cycle "Look 1 of 12" (label below) — wrong grouping.
- Stat chips (Wisdom +1, Charisma +2) without explanation of what stats do.
- Top-right icon meaning unclear (randomize?). Step dashes have no labels.
- Top-right icon = RANDOMIZE (verified: jumped to Skeleton, Look 10/12). No label/hint.
- Switching origin resets look to 1/12 (ok). Negative stat (Orc Intellect -1) red chip – good.
## 03 Forge: Class (step 2/3)
- Good: tagline, Playstyle / Scales with / Difficulty panel. Origin step has no equivalent → inconsistent depth.
- Difficulty = 3 bars, no scale/label (3 of 3? 3 of 5?).
- Portrait doesn't reflect class (same origin art).
## 04 Forge: Name (step 3/3)
- Name field not auto-focused (keyboard not up) on final step.
- Two identical die icons: top-right = randomize whole hero, next to field = random name. Same glyph, different scope.
- Large empty gap between title and input block (same on all 3 steps).
- Disabled FORGE HERO until valid name — good; helper copy explains rules.
- Validation error "Too short" appears after the FIRST typed char (premature, red state while still typing).
- (Test-env note: Mac RU layout → typed "ф"; not a game bug.)
- Random name die → "Bloodheart"; availability check "Asking the scribes…" took ~3–6 s before FORGE enabled (slow).
- Once name typed, class title (WARRIOR) replaced by name → class no longer visible on final step.
- Live name preview in header — good. Success copy "Bloodheart is free. The Arena awaits." good.
## 05 Forging → Hero Forged reveal
- "FORGING / The anvil rings…" ~2–3 s, then reveal. Good ceremony & payoff.
- Stats 13/12/12 shown without context (what's good? which came from origin/class). Only 3 of N stats; Skeleton Agility +1 not visible.
- "— Grothmund" quote: NPC not introduced yet.
- Note: no Combat cold open / tutorial fight before forge in this build (inventory lists CombatColdOpenView/TutorialFight).
## 06 Intro comic reel (after forge)
- 3 pages (Welcome to Hexbound / Blood & Glory / Your Turn), ~8 CONTINUE taps. No progress indicator → player doesn't know length.
- CONTINUE = reveal next panel (not next page) — label mismatch; separate "tap to reveal" hint duplicates it.
- Typewriter captions very slow (~4–6 s per line); each line replaces previous → can't re-read.
- Panels fill top ~55% of frame; empty black area inside frame below art.
- Story placement: lore comes AFTER class/origin choice — player chooses build before knowing the world/Arena premise.
- SKIP present — good.
## 07 First entry → Daily Tribute + system push prompt
- ENTER HEXBOUND → "ENTERING…" ~8–10 s with no progress (button spinner only).
- First thing after entering: Daily Tribute full-screen modal AND iOS notification permission alert stacked on top. Player hasn't seen the hub yet.
- Push permission asked cold, no pre-permission explainer, at the worst moment (before any value) → high deny rate. HIG: ask in context.
- Tribute: "DAY 1 OF 7", "Open today's chest to start a streak", 7-day strip with rewards — clear. Two instructions ("TAP THE CHEST" label + OPEN THE CHEST button) = same action twice.
## 08 Tribute claimed
- Reward card with count-up (+150 gold, total 500→650). Clear, satisfying. Good.
## 09 Tribute after claim
- Claim flow = 4 taps to reach hub (Open chest → Claimed card CONTINUE → back to tribute → TO THE CASTLE). Extra return-to-tribute step.
- Naming drift: "Enter the city" (forge) / "Enter Hexbound" (reel) / "To the castle" (tribute) for the same hub.
- Two close affordances: X top-right and TO THE CASTLE.
## 10 Tutorial objectives (3rd consecutive full-screen layer before hub)
- After Tribute → Tutorial screen. Hub still not seen: Forge → reel → (8s load) → Tribute + push → claim → tutorial. ~5 layers before the main screen.
- NPC dialog truncated with "…" ("Even a loss teaches…") – no expand. VERIFIED visually.
- Objective card: tiny icon in large empty grey rect (placeholder look).
- "LEVEL: 1" bar with no XP numbers.
- Grothmund introduced here, but quoted earlier on forge screen.
- Primary GO TO ARENA clear. SKIP TUTORIAL is a full-width button nearly as prominent.
## 11 Arena + Arena Master coach mark
- Coach mark typewriter (~4 s). Message: "free fights daily" – no count; "Keep HP above 10%" – a rule the player can't see on this screen.
- BUG (visual): stat strip label "RATING" wraps as "RATIN / G" (line-break mid-word) behind overlay.
- Coach overlay dims entire screen; Arena Master art covers the opponent card being explained.
- Closing tip #1 immediately opens tip #2 ("Pick an opponent and fight to climb the ranks") – stacked coach marks, 2 taps to dismiss.
## 12 Arena (opponents)
- BUG: "RATIN/G" mid-word wrap in stat strip (iPhone 17 Pro width!). 
- New player: RATE "0%" in red for 0/0 — data-less state styled as failure; should be "—".
- Player's own HP / stamina NOT shown on Arena, though coach says "Keep HP above 10%".
- "FIGHT FREE" — remaining free fights count not shown.
- Opponent card icons unexplained: "1" badge, swords "1000", trophy "0%". Difficulty "MEDIUM" + "WIN CHANCE 59%" duplicate the same signal.
- Top-right refresh: cost/limit unknown before tap.
- No bottom tab bar here (Hub/Arena/Hero); only back arrow.
## 13 Arena STATS comparison sheet
- Clear side-by-side bars + "Estimated win chance 59%". Good.
- SUSPECTED BUG: my avatar thumbnail shows a green goblin-like portrait, not my Skeleton Warrior art (verify in hub/hero).
- My Defense = 0 at start (no armor?) — red "0" with no hint how to fix (equip armor / shop).
- "Win rate 0% vs 0%" row is noise for new players.
- STATS toggle label/arrow flips (↑/↓) – ok; sheet covers opponent card entirely.
## 14 Dice battle — start
- FIGHT tap → ~5–6 s with NO pressed/loading feedback on Arena, then battle appears. (Verified at +2s and +4s: unchanged.)
- BUG (verified): player portrait "BLOODHEART Lv.1 Warrior" shows a goblin/zombie face, not the Skeleton look chosen in Forge (same wrong art in Arena compare sheet).
- BUG (verified): opponent HP 136/136 in battle vs 128 in Arena compare sheet (stat preview mismatch).
- Opponent dice sit on top of "ROUND 1 / YOUR THROW" banners (overlap).
- Mechanic intro = one small grey line "Hold your dice, shake them and flick…". 4 empty slots on table unexplained. Pips under HP (◆◆◇◇◇) unexplained.
- FIGHT disabled until throw (ok) but no hint why.
## 15 Dice battle — round flow
- Round 1 (Omen: "no blocks this round — every strike crits") AUTO-RESOLVED ~3 s after the throw while FIGHT looked enabled; player never pressed FIGHT. Damage numbers on screen ~1 s. Feels like the game played itself. (Verified: HP 136→89 / 176→148 without input.)
- Round 2: waits for input (verified 4.5 s) with hint "Tap a die to change it, or FIGHT." – good hint; should exist from round 1.
- Matchup layout (Their guard / Enemy strike / Your strike / Your guard) readable; "1ST" initiative badge unexplained. Pips ◆◆◆◇◇ under HP grow each round — meaning never explained.
- Tapping my strike die did NOT open a change UI — round resolved immediately (CLASH, −49). Unclear if tap = commit or timer expired. UNVERIFIED cause; either way "Tap a die to change it" didn't work as described in my test.
- Preview "47 CRIT" → actual −49 (preview≠result, minor).
- Enemy actions announced only in the small grey hint line ("Shadowstep rerolls the guard die!") – easy to miss.
- Contextual hints are good: "Blocked. Tap your attack die to change it.", "Crit incoming. Tap your guard die to block it."
- FIGHT taps while dice still settling are silently ignored (disabled look is subtle).
- 5 rounds, ~90 s. "+1 ◆ Stance" popup near portrait – unexplained.
## 16 Victory result
- Strong card: 3-star goals, FIRST WIN BONUS x2, +374 gold, +300 XP with level bar 300/480.
- Rating gain ("+14 Rating") rendered at ~15% opacity, squeezed between cards and CONTINUE – the core PvP reward is nearly invisible. VERIFIED.
- Dark rectangular panel behind skull emblem looks like a missing image slot.
- Star "Keep 50% HP" missed at 87/176 (49%) – no number shown why.
## 17 Hub — first visit, Guide tour
- After victory CONTINUE → lands on Hub (first time ever seeing it) with a GUIDE coach tour overlaying.
- BUG confirmed again: hub hero avatar = goblin with red mohawk, not my Skeleton.
- Red "5" badge on avatar – unexplained (stat points?). 
- HP 87/176 persists after fight; red HP bar – no regen info.
- Guide has "Skip all" + "Continue" – good.
- No "First battle complete / tutorial step 1/3" celebration after the win (tutorial progress not surfaced).
## 18 Hub tours (two chained)
- Guide tour (3 tips: hero card / buildings / daily rewards) THEN a second "Welcome" tour starts.
- Order inverted: "WELCOME, ADVENTURER! This is your Hub" appears as 4th tip, after the hub was already explained.
- BUG (verified): Welcome-tour body text stuck — titles change (WELCOME, ADVENTURER! → EXPLORE THE CITY → EARN & REWARD) but body stays "This is your Hub — the center of your journey." on every step.
- Coach marks never spotlight the element they describe (whole screen dimmed, NPC art covers the hub).
- Second tour has no "Skip all".
## 19 Hub (clean)
- Only Arena visible; rest of the city off-screen with no scroll affordance except clipped edges.
- Right-side floating round icon buttons (chest, scroll, book, portal) – no labels; overlap and clip building labels behind them ("…ERN", "…ACH" visible as fragments). VERIFIED.
- "RANKS LV 8" locked card clipped at left edge.
- Quest card "WARRIOR'S GEAR … 0/1 GO" eats ~25% of screen; GO is a ghost button (weak CTA for the one thing the game wants you to do).
- Currencies: gold 1,024 / gems 0 / orange bolt 180 – no labels; stamina vs energy unclear.
- "ADVENTURES ↓" giant primary button — destination unclear from label/icon.
- "ARENA FREE 2" on map = remaining free fights; Arena screen itself doesn't show this.
- No bottom tab bar on hub in this build.
## 20 Hub — Adventures (lower map)
- ADVENTURES = scroll map down to PvE zone (Training Camp, Scorched Mines, Infernal Throne LV35); button flips to "↑ CASTLE". Toggle = 2-section map; label didn't predict it.
- Floating side buttons sit on top of Training Camp art/label (occlusion). Locked buildings show "LV 35" only – no "what's inside".
## 21 Shop — Merchant coach marks
- Quest GO → Shop. Two more coach tips immediately.
- Tip #1 talks about GEMS (player has 0 gems; quest is about buying armor with gold) – wrong first message.
- BUG (verified): tip #2 body truncated "…Upgrade your gear for better sta…" (3-line limit), no way to read rest. Same truncation pattern as Grothmund tutorial card.
- Tip #1 has Skip all/Continue; tip #2 only X – inconsistent controls.
- Tip #3: "Looking for a new weapon? The swords in row two are popular with warriors." – quest says DEFENSE is lacking; Weapons section has 1 item (a club/staff), no swords; row two = armor. Copy contradicts quest and content. VERIFIED.
- 3 merchant tips back-to-back on first Shop visit.
## 22 Shop (clean)
- Header art + title + quote + currency bar ≈ 45% of screen before first item.
- Item tiles show only icon + price: no name, slot, stat, rarity color, or "better than equipped" marker. To find armor for the quest, player must open items one by one.
- Quest that sent you here ("defense lacking") is not reflected (no highlight/badge on armor).
- Weapons section has a single item.
## 23 Shop item detail (Cloth Robe, 120g)
- Name "Cloth Robe" but icon is a metal breastplate (art/name mismatch).
- Stats: Vitality +2, Wisdom +1 — NO Defense/Armor value, though the quest that sent us here says "defense is lacking". Player can't tell what fixes Defense 0.
- No comparison vs equipped item / current stats (no ▲▼ deltas).
- UPGRADE +0/+10 bar shown pre-purchase — noise in shop context.
- Wisdom on a Warrior item without "not your main stat" hint.
## 24 Purchase feedback
- BUY → instant, gold 1,024→904, item disappears from grid, toast "Cloth Robe purchased!" at bottom (overlaps grid). Good basic feedback.
- No "EQUIP NOW" in the toast/sheet — player must leave Shop → Hero → find item → equip. Quest (defense) loop not closed in place.
- No purchase confirm for gold (fine); no undo.
## 25 Back to hub — quest complete + Dungeon Guide tip
- Quest "Warrior's Gear" marked 1/1 by BUYING an item with no Defense stat (not by equipping armor). Quest logic ≠ quest copy.
- Another coach (DUNGEON GUIDE) auto-pops on return because map was on Adventures; body truncated "…they already…" again; has a FIGHT action inside the tip.
- Coach count by now: Arena 2 + Hub guide 3 + Welcome tour 3 + Merchant 3 + Dungeon 1 = 12 coach tips in first ~8 minutes, plus Tribute + Tutorial modals.
## 26 Quest claimed
- Claimed card shows EMPTY body ~2–3 s before "+200 GOLD" + CONTINUE appear (verified frame at +2 s empty). Feels broken/loading.
- No "Total" line (Tribute card had one) – inconsistent reward card.
- BUG (verified, cause unknown): CONTINUE on quest Claimed card ignored 3 taps over ~10 s; 4th tap worked. Possible hit-test blocked by running animation/particle layer.
- Next quest auto-appears: "BATTLE HARDENED – Win 3 more arena fights" – good chaining.
## 27 Hero → Inventory tab
- BUG (verified, Critical for identity): hero card portrait = purple-haired zombie/punk. Forge choice was Skeleton (Look 10/12). The chosen appearance is not persisted/used anywhere after creation.
- All 10 equipment slots empty (ghost icons) — yet quest said "You have a weapon". Purchased Cloth Robe not auto-equipped and not visible above the fold.
- "+5" badge on STATUS tab (unspent stat points) – good, but the hub showed red "5" on avatar without meaning.
- Tabs: INVENTORY / STATUS / TALENTS / DICE — 4 tabs + DICE & RUNES card duplicates the DICE tab.
- "Health is low — use potion — HEAL" contextual card: good.
## 28 Hero inventory — bag (below the fold)
- Bag starts ~below 2 screens' worth of content: HP bar, Dice&Runes card, Health-low card, Blacksmith quest strip, currencies, then grid.
- Starting sword is in the BAG, not equipped → first PvP fight was fought unarmed? (quest "You have a weapon" + Attack 24). Starter kit should be pre-equipped.
- Purchased Cloth Robe sits in bag; no "new"/"equippable" badge, no "Equip best" action.
- Gold/stamina repeated here (also in hub header).
## 29 Hero → Status tab
- Tab switch keeps inventory scroll offset → Status opens mid-list (Defensive section), not at top. VERIFIED.
- BUG (verified): stat names truncated: "STREN…", "ENDUR…", plus a second badge "W…" (likely WARRIOR main-stat tag) — on iPhone 17 Pro width.
- BUG/consistency (verified): Status shows BASE stats only. After equipping Rusty Sword (+3 STR, +1 AGI) and Cloth Robe (+2 VIT, +1 WIS): Strength still 13, Agility 11, Vitality 12 "HP 176", while header HP shows 87/186. Player can't see gear effect.
- Status shows "Armor 30" (Endurance) while Arena compare showed "Defense 0" — two numbers / two names for defense.
- Good: "Stat Points: 5" banner, per-stat preview of +1 effect ("+1.5 Dmg +0.5 Armor").
- Equip actions give toast only; no stat delta animation on equip.
- Allocation pending state: −/+ , RESET / SAVE STATS bar. Good pattern.
- Tab badge still "+5" while banner shows "Stat Points: 4" during pending.
- Preview "+1.5 Dmg" → Damage 21→23 (+2) — preview vs result rounding mismatch.
- BUG (verified): leaving Hero with pending stat allocation (STR 13→14 unsaved) discards it silently — no "Save changes?" prompt. Re-opened: STR 13, points 5.
## 31 Hero after equip + heal
- Equipped items now shown with "E" badge; weapon slot is bottom-row #2 (unconventional; slot ghosts don't name the slot).
- HEAL: potion used instantly, HP 87→133/186, toast "Healed! HP: 133/186", low-HP card disappears. Good. No confirm (fine for consumable), potion count change not visible on screen.
