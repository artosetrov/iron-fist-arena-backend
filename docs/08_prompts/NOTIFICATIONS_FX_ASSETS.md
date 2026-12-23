# Notifications and effect pieces — assets and pipeline (2026-12-18)

Art, with a screenshot of the "Sold for 75 gold" card at the bottom of the bag: "когда что-то продаёшь, должен быть звук монет и
летящие монетки в аватарку или в кошелёк … давай разработаем систему кастомных нотификаций под все активности в игре, чтобы было
круто и не шаблонно".

Canvas (four live scenes, the map of every event → channel): https://claude.ai/artifact/DiQfTKSUgYUMN5DLGzB5xZ, row 4
Code: `Views/Components/CurrencyFlight.swift` (the model), `CurrencyFlightOverlay.swift`, `WalletCounter.swift`, `FlightAnchors.swift`,
`HeraldRibbonView.swift`, `ToastOverlayView.swift` · rules: `Hexbound/CLAUDE.md` → *Notifications*, `DESIGN_SYSTEM.md` 9.16.

## No new art was generated

Every piece is cut from a sheet that already exists:

| Asset | From | Exporter |
|---|---|---|
| `Herald/herald-ribbon` (315 × 60 pt) | the iron ribbon's master, job `69dd6457-e75f-47c8-a42f-8a51b76c3dc9` — the same one `dice-ribbon-iron` was cut from, here 1.5× larger so it is sharp at this size | `scripts/herald_assets.py` |
| `Herald/herald-mark-check` | the kit's gold check (`ctl-A-check`, `scripts/ui-kit/cut_A.py`) | `scripts/herald_assets.py` |
| `Herald/herald-need-tag` | the item slots' crimson swallowtail (`tag-sale`, `scripts/ui-kit/item_cut.py`), mirrored: rivet left, notch right | `scripts/herald_assets.py` |
| `FX/fx-dust-1…3`, `fx-ring`, `fx-sparks`, `fx-chip-1…4` | the shared effect sheet, job `4136f9cd-5d34-4f4f-b918-c0df0dd07763` (`scripts/ui-kit/fx_cut.py`) | `scripts/fx_assets.py --only impact` |
| `FX/fx-slash`, `fx-crack-great` (the duel) | the same shared sheet | `scripts/fx_assets.py --only strike` |
| `FX/fx-<blood\|fire\|ice\|poison\|bolt>-burst`, `-great`, `-mark`, `-bit-1…6` (the duel) | the five element sheets, jobs in `UI_KIT_PROMPTS.md` | `scripts/fx_assets.py --only <element>` |
| flying coin, gem | `rush2-fx-coin` (the Descent's coin), `icon-gems` | already in the catalogue |
| medallion | the kit's round stud `fk-icon-round`; marks: `hud-quests`, `hud-gift`, `icon-wins`, `icon-fortune-x3`, `reward-level-up`, `fk-mark-cross` | already in the catalogue |

## Pipeline

1. Ribbon: download the job's PNG, key the magenta with the steps of `scripts/ingest_generated_sprite.py` (`key_out` → `unmix_key_haze`
   → `bleed`; 0 px of key residue), crop to the outline → `masters_herald/ribbon.png`. Copy `mark-check.png` from the kit masters and
   `tag-sale.png` from the item-slot masters as `need-tag.png`.
2. `python3 scripts/herald_assets.py <masters_herald>` (needs `pip install imagequant`). The script measures the ribbon itself —
   where the flat plate ends, how wide a tail is, how far the curls under the plate's ends reach — and the tag's ends, and writes them
   to `Theme/HeraldMetrics.swift` (never edit it by hand). Measured: plate 43.9 of 60 pt (its iron face is 5.3…38.3 pt), tails 37.8 pt,
   caps 67 pt.
3. Effect pieces: `python3 scripts/fx_assets.py <fx_cut.py's out folder>` → `Assets.xcassets/FX` (56 imagesets, about 3.2 MB of PNG;
   `--only <group>` for one group). A piece is exported at the largest size the game draws it; the two largest sprites (a burst,
   a crit's burst) a little under that, to keep the bundle small. How the duel plays them: `docs/06_game_systems/DICE_3D_THROW.md`,
   *Painted impact*.

## What code adds

Motion, light and sound are code: the coins' fan and arc (`CurrencyFlight.state(of:at:)`), the counter's roll, the ribbon's drop and
the pass of light over it, the wallet's shake. The sprites carry no glow, shadow or text.

## Not checked on a device

As of 2026-12-18 this compiled in CI and the layout was drawn out from the same numbers with the exported assets; nobody has seen it
move on a phone, and the sounds were not heard in place. The timings in `MotionConstants` (*Notifications*) are the canvas's, a
little tighter; expect to tune them.
