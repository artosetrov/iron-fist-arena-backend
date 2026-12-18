"""Battle FX (2026-12-18, Art: "not only blood but ice or fire ... everything shakes and cracks, feel the force of the hit").
One sheet per element: a burst, a great burst (crit), six pieces of debris, the mark it leaves. Plus one shared sheet
(cracks, steel sparks, dust, stone chips, shock ring). Flat comic shapes with ink outlines; glow, blur, motion and the
numbers are code. Style bible = prompts.tail() verbatim. Image 1 = the approved iron ribbon; Image 2 = the approved
HP-bar effect sheet of the same element (frost / poison / bleed-burn / badges), so the paint matches what is in the game."""
import json
from prompts import tail, ANCHOR_RIBBON

def anchor2(what):
    return (f"Image 2 is an APPROVED EFFECT SHEET from the same game ({what}): match its colours, its flat comic cel shading and its ink outlines; "
            "do NOT copy its long strip shapes or its layout. ")
RULES = ("Every piece is a flat comic-book effect: a bold black ink outline and two or three flat tones of colour with hard-edged cel shading, no soft gradients. "
         "No piece carries any text, letters or numbers. The middle of each burst is a plain, lighter, empty area, because a number is placed on it later. ")
def sheet(name, burst, great, debris, mark):
    return ("Pen and ink illustration of a sprite sheet of nine separate IMPACT EFFECT pieces, " + name + ", for the battle screen of a dark fantasy mobile game, "
      "each seen perfectly straight on, flat, each centred in its own area, with wide empty gutters of background between all the pieces and around them. "
      "TOP ROW, two large pieces side by side. "
      f"PIECE 1, the BURST: {burst}. "
      f"PIECE 2, the GREAT BURST for a critical hit, one and a half times as large as piece 1: {great}. "
      "BOTTOM ROW, seven small pieces in a line, left to right. "
      f"PIECES 3 to 8, six different pieces of DEBRIS that fly out of the burst: {debris}. "
      f"PIECE 9, the MARK the hit leaves behind: {mark}. "
      + RULES + "Bold black ink outlines on every element, " + tail("magenta"))

P = {}
P["fx-blood"] = ANCHOR_RIBBON + anchor2("blood drips and flames for the health bars") + sheet("the BLOOD of a physical hit",
  "a violent, jagged impact splash like a comic-book hit: a ragged star of about fourteen long and short spikes thrown outward from the centre, the spikes uneven and slightly curved as if flung, with small separate droplets flying off between the spikes; deep blood-crimson with a brighter red middle and dark maroon tips",
  "the same splash, bigger and wilder, with a second ragged ring of shorter spikes inside the first and two long claw-like slash marks cutting across behind it",
  "blood drops and spatters of different sizes: teardrop drops with tails, a three-lobed spatter, a long thin streak, a small round drop",
  "a ragged smear of dark dried blood with three drips running down from its lower edge")
P["fx-fire"] = ANCHOR_RIBBON + anchor2("blood drips and flames for the health bars") + sheet("the FIRE of a burning hit",
  "a blast of flame: a ring of about twelve curling flame tongues licking outward from the centre, uneven in length, with a few separate sparks between them; hot pale gold in the middle, ember orange in the tongues and dark red at the tips",
  "the same blast, bigger, with a second inner ring of shorter flames and a wide ragged outer ring of dark red flame tips",
  "three curled flame tongues of different sizes, two glowing embers shaped like small angular coals, and one spark with a short tail",
  "a scorch mark: an irregular patch of black char and soot with a few ember-orange cracks in it")
P["fx-ice"] = ANCHOR_RIBBON + anchor2("frost and icicles for the health bars") + sheet("the ICE of a freezing hit",
  "a burst of ice: a crown of about twelve sharp, straight, faceted ice crystals of different lengths shooting outward from the centre like a frozen explosion, with a few small separate ice chips between them; pale icy white in the middle, light cyan on the facets and deep cold blue in the shadows",
  "the same burst, bigger, with a second inner ring of shorter crystals and four extra-long crystal spears",
  "ice shards of different sizes and shapes: two long splinters, a chunky faceted block, two triangular chips and a small sliver",
  "a patch of frost: a ragged, feathery rime of frost crystals spreading outward like frost on a window pane, pale cyan-white")
P["fx-poison"] = ANCHOR_RIBBON + anchor2("poison ooze for the health bars") + sheet("the POISON of a venomous hit",
  "a splat of thick poison: a ragged, rounded splash with about ten fat lobes and drooping drips, a few bubbles on it and small separate blobs flying off; toxic acid green with a bright yellow-green middle and dark olive-green edges",
  "the same splat, bigger, with a second ring of lobes and three long ropes of slime flung outward",
  "blobs and drops of the same slime of different sizes, two of them carrying a bubble",
  "a dripping stain of slime with three long drips running down from it")
P["fx-bolt"] = ANCHOR_RIBBON + anchor2("round status badges for the health bars") + sheet("the LIGHTNING of a stunning hit",
  "a crack of lightning: a jagged star of about ten forked lightning bolts branching outward from the centre, each bolt angular with one or two forks, with a few small separate sparks between them; white-hot pale yellow in the middle and bright electric yellow in the bolts, with thin cold steel-blue edges",
  "the same crack of lightning, bigger, with a second inner ring of short bolts and four long branching bolts",
  "sparks of different sizes: three small four-pointed stars and three short forked bolts",
  "a lightning scar: a small black scorch with thin branching cracks spreading from it like a fern")
P["fx-shared"] = (ANCHOR_RIBBON +
  "Image 2 is the APPROVED BUTTON SET of the same interface kit: match its dark forged iron, its antique gold and its ink linework; do NOT copy its long plate shapes or its layout. "
  "Pen and ink illustration of a sprite sheet of twelve separate IMPACT EFFECT pieces for the battle screen of a dark fantasy mobile game, arranged in three rows of four, "
  "each seen perfectly straight on, flat, each centred in its own area, with wide empty gutters of background between all the pieces and around them. "
  "TOP ROW, left to right. PIECE 1, the GREAT CRACK: a web of thin black ink cracks radiating from one impact point and branching, with a few short cross cracks; drawn as black lines only, with nothing between the lines, so the flat magenta background shows between the cracks. "
  "PIECE 2, the SMALL CRACK: a simpler black ink crack with three main branches, drawn the same way, lines only. "
  "PIECE 3, the STEEL SPARKS: a sharp starburst of about sixteen thin, straight sparks of different lengths, like steel striking steel; white-hot in the middle and pale gold along the sparks. "
  "PIECE 4, the SHOCK RING: a thin flat ring, a circle drawn as a narrow band of pale bone-white broken by five gaps, with short speed lines pointing outward all around it; the inside of the ring shows the flat magenta background. "
  "MIDDLE ROW, left to right. PIECES 5, 6 and 7, three DUST PUFFS of different sizes: rounded, lumpy cloud shapes of warm grey-beige dust with a darker underside. "
  "PIECE 8, the SLASH: one long, curved, tapering slash mark like the cut of a blade, pale bone-white with a thin dark edge. "
  "BOTTOM ROW, left to right. PIECES 9 to 12, four different STONE AND IRON CHIPS: angular broken chips of grey stone and dark iron of different sizes and shapes. "
  "Every piece is a flat comic-book effect: a bold black ink outline and two or three flat tones of colour with hard-edged cel shading, no soft gradients. No piece carries any text, letters or numbers. "
  "Bold black ink outlines on every element, " + tail("magenta"))
if __name__ == "__main__":
    json.dump(P, open("prompts_fx.json", "w"), indent=1)
    A2 = {"fx-blood": "ea1c7f21-a1ab-4d55-931a-d12e30ef3376", "fx-fire": "ea1c7f21-a1ab-4d55-931a-d12e30ef3376", "fx-ice": "3ee5b66a-f285-40a0-b283-e4d2ae3c5fb7",
          "fx-poison": "eadfd04c-6474-4603-9826-22c0aca903c6", "fx-bolt": "15ef095d-7df7-4ee7-836c-e10467f7c3f9", "fx-shared": "86ed312a-b4bd-44ea-8bc1-0fe6c7a3bea6"}
    reqs = [{"index": i, "params": {"model": "nano_banana_3", "aspect_ratio": "3:2", "resolution": "4k", "thinking_level": "high", "output_format": "png", "use_case": "info_ui",
             "medias": [{"role": "image_references", "value": "69dd6457-e75f-47c8-a42f-8a51b76c3dc9"}, {"role": "image_references", "value": A2[k]}], "prompt": P[k]}} for i, k in enumerate(P)]
    json.dump(reqs, open("/tmp/fx_reqs.json", "w"), ensure_ascii=False)
    for k, v in P.items(): print(k, len(v), "chars")
