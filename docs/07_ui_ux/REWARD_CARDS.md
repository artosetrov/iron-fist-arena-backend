# Reward cards (2026-10-22)

Every window that pays the player or ends a fight is a painted card, in the language of
the gate-deck hero cards: a frame, a big illustration, then the numbers.

Code: `Views/Components/RewardCard.swift` (card, frame, illustration, title, rows, stage),
`RewardCardStyle.swift` (families, tiers, art, layout), `RewardCardFrameMetrics.swift`
(generated). Art: `docs/08_prompts/REWARD_CARD_FRAMES_PROMPTS.md`.

## Anatomy

```
        crest              ← frame top cap (where it came from)
  ┌───────┴───────┐
  │  illustration  │       ← family scene + tier light + big subject, fades into the body
  │     TITLE      │       ← on the fade
  │    subtitle    │
  │  ───── ◆ ───── │
  │ [+180 ][ +60 ] │       ← content: reward cells (gold · gems · XP), other rewards one line
  │ [ GOLD][  XP ] │         each (+24 Rating), loot three to a row, progress…
  │  [ CONTINUE ]  │       ← actions
  └───────┬───────┘       ← frame bottom cap
       ornament
```

- **Any height.** Each frame is cut into a top cap, a rail strip and a bottom cap. The strip
  repeats to fill the content's height; the caps cross-fade into it.
- **Fits the screen.** `RewardCardStage` centres the card at `min(screen − 32, 380)` pt. If it
  does not fit, the illustration drops from 0.9 to 0.58 of the window width; if it still does
  not fit, the card is pinned to the screen's height and everything above its buttons — the
  illustration, the title, the rewards — scrolls under the crest (indicator flashed, the last
  lines faded): the buttons never leave the screen. A smaller illustration was tried and
  dropped: under the crest and the title it left a sliver of the subject.
- **The crest never covers the subject.** The frame metrics carry how far each crest hangs into
  the window (`crestBottom`); the illustration keeps its subject's top below it.
- **Text and buttons** stay inside the band the frame metrics are measured in (8 % of the
  width inside the rails), so no corner ornament ever covers them.
- **Losses** keep the family and tier, with `dimmed: true` (frame and illustration
  desaturate) and the title in `danger` red.

## Reward cells — gold, gems, XP (2026-11-03, one panel since 2026-12-17)

Currencies and XP sit in **one quiet panel** (`RewardCells`, `Views/Components/RewardCells.swift`).
Until 2026-12-17 each was its own boxed, bracketed cell; with a first-win pill and a rating plate
around them the arena victory card read as "one mush" (Art). Canvas: "Victory card cleanup".

```
 ┌──────────── (first-win) FIRST WIN ×2 ────────────┐   ← optional tag on the top edge
 │              (rating)  +14                       │   ← optional headline (arena rating)
 │           Arena rating · 1240 → 1254             │
 │ ──────────────────────────────────────────────── │
 │     (coin) +936              (xp) +480           │   ← amounts count up, glow once on landing
 │     Total 12,480         16 ▓▓▓▓▓░ 17            │   ← where it went: balance / bag (muted),
 └──────────────────────────────────────────────────┘     slim level bar, LEVEL UP at its end
```

- **The window drives the count.** Each item carries the window's own tick-up value
  (`shown`, 0 → `amount`); the balance and the bar are read from it. Without `shown` the panel
  counts by itself once `isActive`.
- **XP spills over.** When the count finishes the level, the bar starts the next one, its end
  reads LEVEL UP in gold and a soft glow flashes once. `RewardCellLevel.after(level:xp:gained:)`
  reads the bar from the hero after the reward (server or optimistic).
- **Layout.** Two amounts share a row; with three, gold and gems share the first row and XP takes
  the second. An amount beside one with a balance or a bar keeps the room for it, so lines stay level.
- **Headline and tag.** `RewardCells(items:tag:) { headline }`: the battle card puts the arena
  rating change in the headline (the PvP reward, biggest on the card) and `FIRST WIN ×2` in the tag.
- **Colours.** Gold `goldBright`, gems `purple`, XP `xpRing`, rating `success` / `danger`.
  Panel `spoilsPanelFill` with a 1 px gold hairline; no corner brackets inside a card.
- The battle card shows no balance line: it is about what the fight paid.
- **Rewards still being counted** (`BattleResultConfig.rewardsPending`, 2026-12-17). A dice duel's result can open before `/pvp/match/complete` answers. The panel is then laid out with placeholder amounts (hidden) and the level bar, and "Counting the spoils…" shimmers over it. The real amounts count up when the answer lands, through the same ceremony step (`runRewardsPhase`). The buttons wait at most `rewardsPendingButtonsDelay` (4 s).
- Other rewards (items, stat points) stay one line each (`RewardCardRow`), under the panel.

## Stars

A won fight's stars are one row, a star and a short label each (`RewardCardStars`): `Win · 50%+ HP ·
Crit` on the fight result card, `Win · 50%+ HP · 75%+ HP` in dungeons. A missed HP star shows what the
hero had ("49% HP"). VoiceOver reads the full condition (`StarCondition.spoken`).
A won fight on the arena's frame has none since 2026-12-26 (the spoils card, below): the stars are
counted on the client and pay nothing. A hunt on the world map, which wins on the dungeon's frame, still shows them.

## The spoils card: a won arena fight (2026-12-26)

Art on the victory card: "the stars are extra, and all of it could be cooler". Canvas: "Hexbound: карта победы на арене". The victory emblem has already said VICTORY and shown the rounds, so the card is what the fight paid. Code: `Views/Components/ArenaSpoils.swift`, laid out by `BattleResultCardView.spoilsCardContent`, built in `CombatResultDetailView.spoilsInfo`.

```
        crest
  ┌───────┴───────┐
  │    /‾‾‾‾‾\    │   ← the beaten rival's coffin (`RivalCoffin`): nailed shut, an eight-pointed
  │   │   ☦   │   │     cross on the lid, his name and "Lv 12 · Warlock" on the grave board;
  │    \     /    │     a tap opens their profile. It stands in for the title.
  │  [ Name ]     │
  │ (crest) 1254 ▲+14      ← `SpoilsRatingMedallion`: the tier's crest in a ring, the gain drawn
  │  Silver II · 236 to Silver I     on the ring in green; what is left turns gold when one more
  │ ┌─ First win (×2) ─┐      win like this one takes the rank
  │ │ ̶1̶8̶7̶        ̶1̶5̶0̶   │   ← `SpoilsPanel`: gold and XP on one forged panel, the level bar
  │ │ +374     +300  │     across it; on the first win of the day a torn ribbon and a wax seal
  │ │ 1 ▓▓▓▓░░ 2     │     with the multiplier, and what an ordinary win would have paid, struck out
  │ └────────────────┘
  │  [ Next fight ]  │   ← with what it costs: "2 of 3 free today", else "10 stamina"
  └───────┬───────┘
```

- **When.** Every won fight on the arena's frame: arena, PvP, a challenge, training. A defeat keeps the card with the winner painted big; dungeon fights keep their own cards.
- **The coffin replaces the title and the illustration's subject** (`cardArt` is the scene alone). It stands on the header's bottom edge, over the illustration, under the crest (`ArenaSpoilsLayout`, `RivalCoffinLayout`). On a short card the board drops the class line, then goes, and the name stands under the coffin.
- **Ceremony** (`runSpoilsPhase`): the coffin (`playCoffin`, beats in `CoffinBeat`, 2.2 s to the cross) drops in open with the rival in his shroud → the lid creaks and slams → one hammer drives four nails → the board with his name lands → the cross slams (`stamp_slam`, a shake) → the rating counts → gold and XP count; on a first win they stop at an ordinary win's amounts, the ribbon comes in, the seal is stamped (`wax_stamp`) and both run on. The board, the cross and the seal scale, the stamp pattern, on purpose. Reduce Motion: the coffin stands there shut.
- **The numbers are the server's.** The first win's multipliers come with `/game/init` (`firstWinGoldMult`, `firstWinXpMult`, the live config `first_win_bonus.*`; `AppConstants.firstWinMultiplier` only until the first init). The seal carries a number only when gold and XP are multiplied alike. The struck-out amount is the paid amount divided by its multiplier, rounded down: what the server would have paid without the bonus.
- **"Next fight"** goes back to the opponents. Its second line appears only once the hero has come back from the server after this fight: the free fights used are the server's count, and the one from before the fight would be one too many.
- **Rewards still being counted**: the medallion keeps its room (hidden), and so does the ribbon when the hero's own record says this is the day's first win, so the card does not grow when the answer lands.
- The rival's profile is a tap on the coffin; the message button of the old duel row is on the profile.
- Until 2026-12-28 the rival hung on a bounty notice, crossed out in blood. The notice's paper lives on in the quest board (`QuestBoardDone`).
- Art and prompts: the coffin `docs/08_prompts/ARENA_COFFIN_PROMPTS.md`, `scripts/arena_coffin_assets.py`; the seal and the ribbon `docs/08_prompts/ARENA_SPOILS_PROMPTS.md`, `scripts/arena_spoils_assets.py`.

## Boss victory: the drop first (2026-12-24)

`DungeonVictoryView` does not use `RewardCells` or the loot row. Order: who fell and the stars (one line) · the item, 184 pt (148 / 112 on shorter phones) · name · kind and the worn piece it is compared with · the three biggest stat changes · gold and XP on one line · EQUIP (only for a wearable piece with a higher stat total), then CONTINUE. A tap on the item opens `ItemDetailSheet`, view only until the bag has loaded. No drop: "Victory!" and the gold take the item's place. The rays (`SpinningRaysView(color:)`, the drop's rarity or gold) turn behind the card. **No reward card has rays inside it**: gold amounts drown in gold light (Art, 2026-12-25). Canvas: "Hexbound: карта победы над боссом".

## Families — where the reward came from

| Family | Crest / corners | Scene | Windows |
|---|---|---|---|
| `arena` | crossed swords and shield | `bg-arena` | arena victory and defeat, rank up, the scripted first fight |
| `dungeon` | crowned horned skull, claws | `bg-dungeon` | boss victory, dungeon defeat, the end of a Dungeon Rush run |
| `fortune` | dice and a wheel, coins | `bg-fortune-wheel` | shell game, fortune wheel, Fortune's Table |
| `mine` | pickaxes and a lantern, timber | `bg-gold-mine` | Gold Mine payout and chest |
| `merchant` | scales and a purse, ribbons | `bg-shop` | purchases, contraband, special offers |
| `tribute` | scroll, quill and seal, an hourglass | `bg-tavern` | daily login, quests, mail, referrals |
| `glory` | laurels, a star, banners | `bg-title` | achievements, battle pass, season summary |
| `ascension` | wings around a sun | `bg-forge` | level up |

## Tiers — what it is worth

iron → bronze → silver → gold → mythic, the hero-card ladder. Each window passes its own
reading, and the most valuable thing in the card can lift it (`RewardCardTier.best`): an
epic drop turns any card gold.

| Reading | Rule |
|---|---|
| item rarity | common iron · uncommon bronze · rare silver · epic gold · legendary mythic |
| hero level | 1–9 iron · 10–19 bronze · 20–29 silver · 30–39 gold · 40+ mythic |
| PvP ladder tier | bronze · silver · gold/platinum gold · diamond and above mythic · unranked iron |
| daily login | days 1–2 iron · 3–4 bronze · 5–6 silver · 7 gold |
| battle pass level | 1–19 iron · 20–39 bronze · 40–59 silver · 60–79 gold · 80+ mythic |
| daily quests bonus | silver |
| currency only | gold + 20 × gems + xp / 2: < 150 iron · < 400 bronze · < 1 200 silver · < 5 000 gold · mythic |

The tier is cosmetic — it never changes what the server grants.

## Illustration — what is shown

- **Fights:** the winner (hero portrait; the rival mirrored), sinking into the fade; a won arena fight shows the scene alone under the rival's bounty notice (the spoils card); a boss victory shows the drop in the boss's empty pit.
  A skinless bot gets the same pool portrait as in the arena deck and the fight (`seed`: its id);
  on a scene the class-icon fallback has no plate (`AvatarImageView.showsFallbackPlate`).
- **Heroes:** level up, rank up and the first fight show the player's own hero.
- **Rewards:** `RewardCardArt.headline` picks the most valuable thing in a bundle — a rare or
  better item, then gems (few / heap) or gold (purse < 300 · heap < 2 000 · open chest),
  whichever is worth more (a gem weighs 20 gold), then potions, then the XP medallion.
  Achievements show their own medallion. A lost minigame shows the purse tipped over and empty.
- **Loot** is a row of 72 pt tiles, three to a row, each item's name under its tile in its
  rarity's colour. A fight's combat log is one line on the card that opens the rounds in a sheet.

## Windows

| Window | File | Family | Tier | Art |
|---|---|---|---|---|
| CLAIMED! — daily login | `DailyLoginPopupViewModel` | tribute | streak day | headline |
| CLAIMED! — quests, quest bonus, tutorial quests | `QuestService`, `DailyQuestsViewModel`, `HubView` | tribute | contents (bonus: silver) | headline |
| CLAIMED! — achievements | `AchievementsViewModel` | glory | contents | the achievement's medallion |
| CLAIMED! — battle pass | `BattlePassViewModel` | glory | BP level | headline |
| CLAIMED! — mail, referrals | `InboxViewModel`, `ReferralSectionView` | tribute | contents | headline |
| CLAIMED! — contraband, offers | `BlackMarketViewModel`, `ShopViewModel` | merchant | contents | headline |
| Level up | `LevelUpModalView` | ascension | new level | the hero |
| Rank up | `RankUpCeremonyView` | arena | new rank | the hero |
| Season summary | `SeasonSummaryModalView` | glory | final BP level (+1 with premium) | XP medallion |
| Tutorial victory | `VictoryOverlayView` | arena | iron | the hero |
| Shell game, fortune wheel, Fortune's Table | `MinigameResultModal` (+ the three game views) | fortune | win: the game's reading (wheel ×1.5 bronze, ×2 silver, ×3 gold, ×5 or jackpot mythic; the table's chest rarity) and the gold; loss: iron, dimmed | win: gold by amount; loss: `reward-art-fortune-loss`; the game's own picture on a line under the title |
| Dungeon Rush run end (The Descent) | `DescentResultCard` (over the run screen, 0.9 s after the last blow so its effects play) | dungeon | what came out (gold + XP, item rarities; shards do not count); victory at least gold; a fall or a retreat: dimmed | victory: the matching `rush2-chest-*-open` on `rush2-bg-treasure`; escaped: on `rush2-bg-entrance`; a fall: the hero in the depth's hall |
| Dungeon Rush v1 treasure | `TreasureRewardOverlay` | dungeon | the gold (a buff: at least silver) | the matching `rush2-chest-*-open` on `bg-rush-treasure` — v1 is not reachable since The Descent (no route opens `DungeonRushDetailView`) |
| Gold Mine payout | `MineClaimRewardView` | mine | the payout (the chest: at least gold) | gold / gems art; the chest scene inside the card |
| Purchase reveal | `HoardAltar` (`Views/Shop/Hoard`) | none since 2026-12-23 | the thing itself, on the spot | not a reward card: the shop has its own ceremony |

The Descent's in-run beats (spoils after a fight, an opened chest, an event's loot, the
guardian's relic) stay in its action panel: they are steps of one continuous run, not
windows. Only the end of the run is a card. Wherever the panel shows loot — the spoils,
the guardian's spoils above the relic pick, an opened chest, an event's find — its gold and
XP are reward cells (`DescentLootSummary`): the gold cell reads "Bag 340 → 520" with the red
at-risk dot (`RewardCell.Item.bagBefore` — the gold enters the bag when it is taken), the
XP cell fills the level bar (the server grants the XP on the kill).
