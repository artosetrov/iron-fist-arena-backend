"""UI kit, direction A «Плита» — the battle (dice duel) screen pieces that are still drawn in code (2026-12-18):
outcome plaques, the block shield (chip, portrait shield, its shards), the first-strike seal, focus pips, damage
bursts, the throw chevron, the AUTO arrow. And the loading seal as separate rotating layers.
Style bible = prompts.tail() verbatim. Image 1 = the approved iron ribbon, Image 2 = the approved A button sheet,
Image 3 (where enamel is used) = the approved colour plates (crimson, cobalt, amethyst)."""
import json
from prompts import tail, ANCHOR_RIBBON

KIT = ("Image 2 is the APPROVED BUTTON SET of the same interface kit: the new pieces must look forged by the same smith, with the same dark iron, "
       "the same thin gold hairline and the same dome-headed rivets; do NOT copy its long plate shapes or its layout. ")
ENAMEL = ("Image 3 shows the APPROVED COLOUR PLATES of the same kit (crimson, cobalt blue and amethyst enamel): match these enamel paints and how they sit inside the iron rim; "
          "do NOT copy its long plate shapes or its layout. ")
INK = ("Bold black ink outlines on every element, colored with dark forged iron and gunmetal grey tones and antique gold (#D4A537) accents, "
       "scratched, dented and worn metal with crosshatched shading kept near the rims, ")
BLANK = "No piece carries any text, letters, numbers, runes or emblems: every face is blank, because numbers and icons are placed on it later. "

P = {}

P["A-seal-parts"] = (ANCHOR_RIBBON + KIT +
  "Pen and ink illustration of a sprite sheet of five separate round machine parts of one LOADING SEAL for the interface of a dark fantasy mobile game, drawn as an exploded view: "
  "the five parts lie apart, three in the top row and two in the bottom row, each seen perfectly straight on, flat, no perspective, each centred in its own area, with wide empty gutters of background between all the parts and around them. "
  "Every part is perfectly symmetrical around its own centre and evenly made all the way round, because each one spins around its centre. "
  "PART 1, top left, the FRAME: a thick regular hexagon plate of dark forged iron standing on a point, with one corner at the top and one at the bottom, a narrow rim, a thin antique gold hairline just inside the rim and one dome-headed rivet at each of its six corners; in its middle a large, perfectly round hole about two thirds as wide as the plate, edged with a thin antique gold ring; the hole shows the flat magenta background. "
  "PART 2, top middle, the RUNE RING: a flat, perfectly round ring of antique gold with a wide hole in its middle, engraved all the way round with twelve evenly spaced angular rune marks cut as dark grooves, with a thin dark line along its inner and outer edges; the hole shows the flat magenta background. "
  "PART 3, top right, the GEAR: a perfectly round ring-shaped cogwheel of dark forged iron with twenty-four identical square teeth evenly spaced around its outer edge, a thin antique gold hairline along its inner edge and six small rivets evenly spaced on its face; the hole in its middle shows the flat magenta background. "
  "PART 4, bottom left, the STAR DISC: a solid, perfectly round disc of dark blued iron, inlaid with a six-pointed star drawn in thin antique gold lines whose points touch a thin antique gold circle near the disc's edge, with fine crosshatching between the star's arms. "
  "PART 5, bottom right, the CORE: a perfectly round faceted amber gemstone, rose-cut with a regular pattern of triangular facets, set in a narrow antique gold bezel with six tiny evenly spaced claws. "
  "No part carries any text, letters, numbers or emblems. "
  + INK + tail("magenta"))

P["combat-plaques"] = (ANCHOR_RIBBON + KIT + ENAMEL +
  "Pen and ink illustration of a sprite sheet of four separate OUTCOME PLAQUES for the dice-duel screen of a dark fantasy mobile game, "
  "arranged two in the top row and two in the bottom row, each seen perfectly straight on, flat, no perspective, perfectly level, with wide empty gutters of background between the plaques and around them. "
  "All four plaques have the same body: a thick rectangular plate, one and a half times as wide as it is tall, whose four corners are cut off at 45 degrees, with a narrow rim, a thin hairline just inside the rim, "
  "one dome-headed rivet at each of the four cut corners, and a large, quiet, empty face. They differ in material and in what breaks their silhouette. "
  "TOP LEFT, the HIT plaque: a face of deep blood-crimson enamel, darker toward the bottom, inside a rim of dark forged iron with an antique gold hairline; a plain cut-corner silhouette. "
  "TOP RIGHT, the CRITICAL HIT plaque: a face of hot ember-orange enamel that darkens to crimson at the bottom, inside a rim of hammered antique gold; from each of its four cut corners a short, sharp forged-iron fang juts diagonally outward, "
  "and three shorter iron fangs rise from the middle of its top edge like a crown, so its silhouette is spiked and aggressive. "
  "BOTTOM LEFT, the PIERCING HIT plaque: a face of deep teal-green enamel, darker toward the bottom, inside a rim of dark forged iron with an antique gold hairline; a small sharp V-shaped notch is cut into the middle of its top edge and another into the middle of its bottom edge, as if a blade had gone through the plate. "
  "BOTTOM RIGHT, the MISS plaque: no enamel and no gold at all, a face of dull blackened iron with a rim of the same dull iron, lifeless and low in contrast, with one long thin crack running in from its upper right corner. "
  + BLANK + INK + tail("magenta"))

P["combat-shields"] = (ANCHOR_RIBBON + KIT + ENAMEL +
  "Pen and ink illustration of a sprite sheet of three separate HEATER SHIELDS for the dice-duel screen of a dark fantasy mobile game, side by side in one row, "
  "each seen perfectly straight on, flat, no perspective, upright, with wide empty gutters of background between them and around them. "
  "All three are the same make: a rim of dark forged steel with a thin antique gold hairline just inside it, dome-headed rivets spaced along the rim, and a field of deep cobalt-blue enamel that is darker toward the bottom. "
  "LEFT, the TALL SHIELD: a classic heater shield a little taller than it is wide, with a flat top edge, straight sides and a bottom that curves in to a point; its blue field is completely empty. "
  "MIDDLE, the WIDE SHIELD: the same shield made wide and low, one and a half times as wide as it is tall, with a flat top edge, short straight sides and a bottom edge that slopes from both sides down to one shallow point in the middle; its blue field is completely empty. "
  "RIGHT, the BROKEN SHIELD: the same tall heater shield shattered by a blow into exactly four large jagged shards; the four shards are pulled slightly apart, so that a clear gap of the flat magenta background, "
  "about as wide as the rim, separates every shard from the others; each shard keeps its piece of the steel rim and of the blue enamel, with thin cracks near its broken edges. "
  + BLANK + INK + tail("magenta"))

P["combat-bits"] = (ANCHOR_RIBBON + KIT +
  "Pen and ink illustration of a sprite sheet of eight separate small PIECES for the dice-duel screen of a dark fantasy mobile game, arranged four in the top row and four in the bottom row, "
  "each seen perfectly straight on, flat, no perspective, each centred in its own area, with wide empty gutters of background between all the pieces and around them. "
  "TOP ROW, left to right. "
  "PIECE 1, the SEAL: a round medallion of hammered antique gold with a scalloped edge of sixteen small even lobes, like a seal struck in metal, a thin dark engraved ring inside the edge and a plain, smooth, empty round centre. "
  "PIECE 2, the EMPTY PIP: a small square socket of dark forged iron turned 45 degrees to stand on its corner like a diamond, with a narrow rim and a dark, empty, sunken centre. "
  "PIECE 3, the LIT PIP: the same diamond-shaped iron socket holding a faceted bright amber-gold gemstone that fills its centre. "
  "PIECE 4, the CHEVRON: a thick, upward-pointing chevron, an open arrowhead made of one bent bar of hammered antique gold with a narrow dark iron rim and one rivet at its tip. "
  "BOTTOM ROW, left to right. "
  "PIECE 5, the HIT BURST: a flat, jagged starburst with about eighteen uneven sharp points, like a comic-book impact, painted deep blood-crimson that is brighter in the middle, with a plain empty centre. "
  "PIECE 6, the CRITICAL BURST: a larger jagged starburst with about twenty-four uneven sharp points and a second, smaller ring of points inside it, painted hot gold in the middle and ember-orange at the tips, with a plain empty centre. "
  "PIECE 7, the CYCLE ARROW: a thick arrow bent into three quarters of a circle, running clockwise and ending in a broad arrowhead, forged of dark iron with a thin antique gold hairline along its middle; the inside of the circle shows the flat magenta background. "
  "PIECE 8, the TAG: a short, flat ribbon tag of hammered antique gold, three times as wide as it is tall, with a V-shaped swallowtail notch cut into each of its two ends and a completely empty face. "
  + BLANK + INK + tail("magenta"))

# The first ring came back engraved with real runes (Elder Futhark, among them two zigzag "sig" marks side by side) —
# not something to ship. Redrawn as a dial of diamonds and tally strokes: 1:1, 4k, Image 2 = the parts sheet.
P["A-seal-dial"] = (ANCHOR_RIBBON +
  "Image 2 is the APPROVED SHEET OF PARTS of this game's loading seal: redraw ONLY its flat gold ring (the top middle part), alone and large, with the same hammered antique gold, "
  "the same bevels, the same thin dark lines along its inner and outer edges and the same proportions (the round hole is a little more than half as wide as the ring); do NOT draw the other parts. "
  "Pen and ink illustration of one single machine part of a LOADING SEAL for the interface of a dark fantasy mobile game: a flat, perfectly round ring of hammered antique gold with a wide, "
  "perfectly round hole in its middle, seen perfectly straight on, flat, no perspective, centred, filling about three quarters of the image. "
  "The ring is perfectly symmetrical around its centre and evenly made all the way round, because it spins around its centre. "
  "Change only the engraving: instead of the old marks, the band is engraved all the way round with a dial of simple geometric marks cut as dark grooves, evenly spaced: twelve small diamonds "
  "(squares standing on a corner), and between every two diamonds a group of three short, straight tally strokes that point toward the centre, the middle stroke a little longer than the other two. "
  "Nothing else is engraved: no letters, no runes, no script, no symbols of any alphabet, no zigzags, no lightning bolts. The hole shows the flat magenta background. "
  + INK + tail("magenta"))

if __name__ == "__main__":
    json.dump(P, open("prompts_combat.json", "w"), indent=1)
    for k, v in P.items():
        print(k, len(v), "chars")
