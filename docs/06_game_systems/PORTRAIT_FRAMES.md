# Portrait frames

*Source of truth: `backend/src/lib/game/portrait-frames.ts` (catalog, prices, grants) + `Hexbound/Hexbound/Views/Components/PortraitFrameArt.swift` (art geometry). Added 2026-12-17.*

A portrait frame is a painted arch the hero wears around their portrait in the dice duel. Cosmetic only: no stats.

## Standard frame

Every hero, bot and boss wears a painted frame in the duel. Without one of their own it is the **standard** arch (`portrait-frame-standard`: worn dark oak bound with iron straps, 2026-12-18, Art: "должна быть стандартная рамка у всех, но кастомная"). It is client-only — not in the server catalog, never bought, `portrait_frame = null` on the server. Wood was picked over plain iron and stone so every shop frame (metal) reads as an upgrade.

## Catalog

| Key | Name | How to get it |
|---|---|---|
| `iron-warden` | Iron Warden | Shop, 2,500 gold |
| `bone-carver` | Bone Carver | Shop, 8,000 gold |
| `dragon-hoard` | Dragon Hoard | Shop, 400 gems |
| `fungal-grotto` | Fungal Grotto | Full clear of Fungal Grotto |
| `frozen-abyss` | Frozen Abyss | Full clear of Frozen Abyss |
| `infernal-throne` | Infernal Throne | Full clear of Infernal Throne |
| `arena-gold` | Gilded Laurel | Reach Gold in the arena |
| `arena-diamond` | Diamond Edge | Reach Diamond |
| `arena-grandmaster` | Crowned Skull | Reach Grandmaster |

Prices sit on the skin ladder (`prisma/seed-appearances.ts`): uncommon 2,500 gold, rare 8,000 gold, epic 400 gems.

## Data

- Ownership is per account: `cosmetics` row, `type = frame`, `ref_id = <key>` (the same table battle pass and achievement frames already write to).
- The worn frame is per hero: `characters.portrait_frame` (nullable; null = the **standard** frame). Migration `20261217_portrait_frames`.
- Rank frames read the hero's peak rating (`highest_pvp_rank`), so dropping a tier never takes a frame back.

## Grants

- Dungeon frames: granted inside the clear transaction in `/api/dungeons/fight`, `/api/dungeons/run/[id]/fight` and the dungeon path of `/api/pvp/match/complete`. `dungeon_progress.completed` is overwritten by the next run, so ownership is never derived from it at read time except for the catch-up below.
- Rank frames: post-commit in `/api/pvp/match/complete` when the rating went up (best-effort).
- Catch-up: `syncEarnedFrames` runs in `/api/game/init` (best-effort) and in both frame endpoints — covers heroes who earned a frame before frames shipped and any path without a hook.

## API

- `GET /api/characters/:id/frame` → `{ equipped, frames: [{ key, name, owned, source: { kind, currency, price, dungeon_name, tier_name } }], wallet }`
- `PATCH /api/characters/:id/frame` `{ frame: key | null }` → wears it. A shop frame the account doesn't own is bought in the same call under the user row lock (Serializable); dungeon / rank frames answer 400 `This frame is not earned yet` until earned. → `{ equipped, purchased, wallet }`
- `/api/pvp/match/start` carries `frame` on `attacker` and `defender` (null for bots and bosses).

## Client

- Picker: Hero → tap the portrait → Appearance → FRAMES tab (`AppearanceStage.swift`, `PortraitFramesViewModel`). The hero stands large in the frame tried on; the strip under him starts with Standard (free, wearing it = null). A tap or a swipe tries a frame on; one button equips it, buys it (coins fly from the wallet) or says how it is earned.
- Battle: `DuelFighterCard` (arched duel tiles) → `DuelPortraitRim`. Arched tiles always wear a frame (`PortraitFrameArt.worn`: their own, else standard): the portrait is cut to the frame's window mask and the art is drawn over it, spilling past the tile; a thin green / red line inside the window keeps YOU / ENEMY readable. Non-arched tiles keep the old ring.
- Portrait fit (`HeadroomPortrait`, `AvatarImageView(standsInFrame:)`, 2026-12-18, redone 2026-12-24): a cutout is enlarged up to 1.34× the window's width until its own top nears the arch (measured from alpha, `UIImage.portraitFit`, cached) and stands on the bottom edge, so heads, horns and hats are never cut and small figures fill the window. It paints nothing behind itself. A portrait with its own painted backdrop is fitted to the width, with its top-edge colour as headroom. No blur (Art).
- Bosses and mobs are off the heroes' avatar grid (art to the picture's edges, heads off centre), so `HeadroomPortrait(underArch: true)` seats them by their outline: the largest size that clears the arch, stepped aside at most 16 % of the width, sunk 3 % behind the sill; a side where the art was chopped flat at its canvas edge fades out (2026-12-24).
- Room behind the portrait (2026-12-24): duel portraits show the worn hall, else the class's room (`HeroClassScene`); bosses their pit (`bg-pit-<dungeon>`), Descent and Rush mobs a hall of theirs. `POST /pvp/match/start` sends `hero_hall` on both fighters. The frame picker shows the hero's room.
- **What a hero wears is seen by everyone** (Art, 2026-12-24: "why else would they buy it"): `heroHall` and `portraitFrame` come with `/pvp/match/start`, `/pvp/opponents`, `/characters/:id/profile` and `/leaderboard` (podium). A new place that shows another player's framed portrait must take both.
- Assets: `Assets.xcassets/PortraitFrames/portrait-frame-<key>` + `-mask` (same canvas). Window rects are in `PortraitFrameArt.all`; every window is 1.14 tall per unit of width, the duel arch.
- Round ribbons (`DiceForgedRibbon`: ROUND / FATIGUE / phase / FLICK / NEXT) use the painted `DiceSkins/dice-ribbon-iron` with cap insets (54 pt ends never stretch). The code-drawn strike / guard slot ribbons are gone since 2026-12-19: the table's lettering is kit plates (`DICE_3D_THROW.md`, *Board lettering*). Approved exception to "no PNG for UI chrome", like the reward card frames.

## Art

Generated 2026-12-17 (Higgsfield `nano_banana_3`, style bible verbatim, anchor `achievement-rank-grandmaster`), keyed, then a band cut from each frame's straight sides so the window fits the 1.14 arch. Job ids and the process: project doc `HERO_FRAMES_RIBBONS_2026-12-17.md`; full-res sources and `frames.json` in `User/Frames/` on the Mac.

## Not done

- Frames on the arena deck, profile sheet and leaderboard (only the duel and the picker show them).
- Bots and bosses wear the standard frame (none of the catalog frames).
- Admin: granting a frame by hand (a `cosmetics` row works today).
