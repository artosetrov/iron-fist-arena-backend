# The Hoard (GET CURRENCY) — art

> **Status**: `canonical`. Screen: `CurrencyPurchaseView`, `Views/Shop/Hoard/`. Assets: `Assets.xcassets/Hoard`.

Made 2026-12-23 on Higgsfield (`nano_banana_3`), after Art's ask for a shop that is "not a template, everything custom".
Cut with `python3 scripts/hoard_assets.py <masters>`; masters are the raw PNGs under the names below.

| Master | Asset | Job | Key |
|---|---|---|---|
| `bg` | `hoard-cabinet` | `30f937f2-98c2-4e2f-9c63-df960b2a3763` (4k, 9:16) | none |
| `starter` | `hoard-starter` | `9e6367a3-da58-47e6-a486-d6a876c09e7b` | green |
| `b1` | `hoard-bundle-1` (1 scroll) | `07340e53-dc0c-4788-be7b-da1cde9ad90e` | green |
| `b2` | `hoard-bundle-2` (3 scrolls, 1 shard) | `fbc75b85-db96-4bf0-88f9-214d4794b5a1` | green |
| `b3` | `hoard-bundle-3` (5 scrolls, 5 shards) | `b5e657cd-872b-4c86-b2af-b6163e8abcec` | green |
| `card` | `hoard-gem-card` (30 studs) | `a4864b79-2bf6-4400-8895-64a92ce2acf7` | green |
| `crown` | `hoard-crown` | `faa2fd4c-fb61-4db3-8a80-f342323fd1fb` | green |
| `tag` | `hoard-tag` | `12fe733b-18cf-44ad-ba8a-7551a2eb139f` | green |
| `gob-sly` | `hoard-goblin` | `891ac531-c15d-4e52-8dfe-e0a75ea82fe8` | magenta |
| `gob-joy` | `hoard-goblin-joy` | `403b32fd-8602-4959-aebd-89e138618f80` | magenta |
| `shop-gems-tier1…5` | `hoard-gems-1…5` | see `scripts/fetch_shop_gems.sh` | green |

References: `bg-shop` for the cabinet and the tag; `shop-gems-tier4`, `icon-gold`, `icon-protection-scroll` and `icon-legendary-shard` for the goods; `npc-merchant` for the goblin.

Rules for a new piece:
- **What is painted is what is sold.** A box shows exactly as many scrolls and shards as the server grants. Change a bundle's contents → repaint the box.
- Every object ends: "lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, isolated, centred with margin, one subject only, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not a 3D render, no blur, no glow, no fog, no text, letters or logos. Flat frontal view. The ENTIRE background is one flat, uniform, solid green (#00FF00), edge to edge."
- The cabinet has four empty shelves of equal height, straight-on. A new cabinet moves the shelves: measure them again into `HoardShelf.base`, and `width ÷ height` of a new object into `HoardOffer.all` (the script prints it).
