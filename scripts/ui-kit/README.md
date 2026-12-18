# UI kit «Плита» — art pipeline

How the painted interface kit (2026-12-18) gets from a Higgsfield sheet to `Assets.xcassets/ForgedKit`.
Prompts, job ids and what each sheet holds: `docs/08_prompts/UI_KIT_PROMPTS.md`.

Run everything from one working folder that holds `gen/` (the raw 4k sheets, named as in the prompts doc),
with `work/` and `out/` beside it:

1. **Prompts** — `prompts.py` (the three button directions and the style bible `tail()`), `prompts_panels.py`,
   `prompts_A.py` (states, colour plates, bars, controls), `prompts_combat.py` (seal parts, duel plaques, shields,
   small pieces), `prompts_fx.py` (battle effects). Each prints / dumps its prompts; the generation call is
   nano_banana_3, 4k, the references named in the doc.
2. **Key** — `python3 key.py <sheet> …` : `gen/<sheet>.png` → `work/<sheet>.png` (magenta out; the steps of
   `scripts/ingest_generated_sprite.py`). Purple enamel does not survive the magenta key: `rekey.py` puts the raw
   paint back inside the outline of such plates.
3. **Cut** — `analyze.py` + `parts.py` (the three base plates: caps with an alpha fade, a seamless tile),
   `ghost_fill.py` (the outline plate's dark fill), `cut_A.py` (states, colour plates, bar, controls, icon plates),
   `panel_measure.py` + `panel_cut.py` (the 9-slice atlas, the divider), `seal_cut.py` + `seal_measure.py` +
   `seal_export.py` + `seal_dial.py` (the seal's layers, each centred on its own axis), `combat_cut.py`
   (plaques, shields and shards, duel pieces). Parts land in `out/`.
4. **Masters** — `collect_masters.py` copies the parts to `masters/` under the names the exporter reads.
5. **Export** — from the repo root: `python3 scripts/ui_kit_assets.py <working folder>/masters`
   (needs `pip install imagequant`). Writes the imagesets and `Theme/ForgedKitMetrics.swift`.

**Item slots** (2026-12-18, `docs/08_prompts/ITEM_SLOT_FRAMES_PROMPTS.md`): `prompts_items.py` (frames, tabs, marks) →
`item_cut.py` (key with the violet restored, cut by the opening; writes `out/item_meta.json`) → `collect_item_masters.py`
(`masters_items/` + `item_slots.json`) → from the repo root `python3 scripts/item_slot_assets.py <working folder>/masters_items`.

**Battle effects**: `prompts_fx.py` → `fx_cut.py` (a piece is a cluster of blobs — the big bursts reach down between the
small shards, so the sheets are not cut with straight lines; writes `out/fx-*.png` and `out/fx_meta.json`).

**Notifications** (2026-12-18, `docs/08_prompts/NOTIFICATIONS_FX_ASSETS.md`): no sheet of their own — the ribbon's master keyed and
cropped, `masters/mark-check.png` and `masters_items/tag-sale.png` (as `need-tag.png`) go to `masters_herald/`, then from the repo
root `python3 scripts/herald_assets.py <working folder>/masters_herald`; the effect pieces: `python3 scripts/fx_assets.py
<working folder>/out --only impact`.

These are the session's working scripts, kept so a sheet can be redone the same way; they expect the sheet
layouts described in the prompts and are not general tools.
