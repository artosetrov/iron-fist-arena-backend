"""Item slot frames (inventory, shop, equipment, loot, battle pass) and their state pieces, 2026-12-18.
Art: "кастом рамки для предметов в инвенторе и магазе, все состояния для всех предметов".
One frame per rarity with the same materials as the item-card frames (docs/08_prompts/ITEM_CARD_FRAMES_PROMPTS.md):
common oak + black iron, uncommon bronze + emerald, rare silver + sapphire, epic dark gold + amethyst, legendary gold + amber.
Style bible = prompts.tail() verbatim. Image 1 = the approved iron ribbon, Image 2 = the approved A button sheet,
Image 3 = the approved colour plates (crimson, cobalt, amethyst enamel)."""
import json
from prompts import tail, ANCHOR_RIBBON

KIT = ("Image 2 is the APPROVED BUTTON SET of the same interface kit: the new pieces must look forged by the same smith, with the same cut-corner silhouettes, "
       "the same thin hairlines and the same dome-headed rivets; do NOT copy its long plate shapes or its layout. ")
ENAMEL = ("Image 3 shows the APPROVED COLOUR PLATES of the same kit (crimson, cobalt blue and amethyst enamel): match how these matte enamel paints look and how they sit inside a metal rim; "
          "do NOT copy its long plate shapes or its layout. ")
INK_MIXED = ("Bold black ink outlines on every element, every piece colored in its own materials exactly as described, "
             "scratched, dented and worn with crosshatched shading kept near the rims, big quiet shapes, ")
INK = ("Bold black ink outlines on every element, colored with dark forged iron and gunmetal grey tones and antique gold (#D4A537) accents, "
       "scratched, dented and worn metal with crosshatched shading kept near the rims, ")

P = {}

P["item-frames"] = (ANCHOR_RIBBON + KIT + ENAMEL +
  "Pen and ink illustration of a sprite sheet of six separate square ITEM SLOT FRAMES for the inventory screen of a dark fantasy mobile game, "
  "arranged three in the top row and three in the bottom row, each seen perfectly straight on, flat, no perspective, perfectly level, each centred in its own area, "
  "with wide empty gutters of background between all the frames and around them. "
  "All six frames have exactly the same size and the same construction: a perfectly square picture frame whose four corners are cut off at 45 degrees, "
  "made of a flat band about one tenth as wide as the frame, around one large square opening that has the same cut corners. "
  "The opening takes up most of the frame; it shows the same flat, solid magenta (#FF00FF) as the background, and nothing at all is painted inside it. "
  "The band is built of three strips: an outer rim of metal, a narrow channel of coloured enamel that runs all the way round the middle of the band, and an inner lip of metal. "
  "On each of the four cut corners sits a small corner plate that carries one stud. The four straight sides of a frame are plain and quiet; the ornament sits on the corners. "
  "The six frames differ only in material, in the colour of the enamel channel and in the corner ornament, and they go from the plainest to the richest. "
  "TOP LEFT, the COMMON frame: weathered dark oak wood bound with black forged iron; the channel is a dull lead-grey groove; plain black iron corner straps with one iron dome rivet each; no gems and no gold. "
  "TOP MIDDLE, the UNCOMMON frame: aged bronze with a little green verdigris in its recesses; the channel is bright emerald-green enamel; bronze corner plates, each holding one small round emerald. "
  "TOP RIGHT, the RARE frame: polished silver steel; the channel is bright sapphire-blue enamel; engraved silver corner plates, each holding one small faceted sapphire. "
  "BOTTOM LEFT, the EPIC frame: blackened dark gold; the channel is bright violet amethyst enamel; dark gold filigree corner plates, each holding one faceted amethyst, "
  "and from each of the two top corners one short, curved, dark horn tip pokes diagonally outward. "
  "BOTTOM MIDDLE, the LEGENDARY frame: rich polished gold; the channel is fiery amber-orange enamel; ornate gold corner plates, each holding one faceted amber stone; "
  "on the middle of its top side a small pair of golden wings spreads flat to the left and right of one small amber stone, and on the middle of its bottom side sits a tiny golden laurel. "
  "BOTTOM RIGHT, the EMPTY SOCKET frame: the same frame made of dull blackened iron and dark stone, with no enamel, no gold and no gems: its channel is an empty dark groove "
  "and its corner plates carry only an empty rivet hole; lifeless and low in contrast. "
  "No frame carries any text, letters, numbers or emblems. "
  + INK_MIXED + tail("magenta"))

P["item-tabs"] = (ANCHOR_RIBBON + KIT + ENAMEL +
  "Pen and ink illustration of a sprite sheet of seven separate small PIECES that are fastened onto the item slots of the inventory screen of a dark fantasy mobile game, "
  "arranged four in the top row and three in the bottom row, each seen perfectly straight on, flat, no perspective, perfectly level, each centred in its own area, "
  "with wide empty gutters of background between all the pieces and around them. "
  "TOP ROW, left to right. "
  "PIECE 1, the WORN TAG: a small heater-shield-shaped tag of hammered antique gold, a little taller than it is wide, with a flat top edge and a pointed bottom, a narrow dark iron rim and one tiny rivet at the middle of its top; its face is smooth and empty. "
  "PIECE 2, the LEVEL TAB: a small low plate of dark blued iron, twice as wide as it is tall, with a straight top edge and its two bottom corners cut off at 45 degrees, a thin antique gold rim and an empty face. "
  "PIECE 3, the HOT LEVEL TAB: the same tab, the same size and shape, with a face of hot ember-orange enamel that darkens to crimson at the bottom, inside a rim of antique gold; an empty face. "
  "PIECE 4, the COUNT TAB: a small plain plate of dark forged iron, twice as wide as it is tall, with all four corners cut off at 45 degrees, a narrow rim, no gold at all, and an empty face. "
  "BOTTOM ROW, left to right. "
  "PIECE 5, the SALE TAG: a short ribbon tag of deep blood-crimson enamel inside a narrow dark iron rim, three times as wide as it is tall, with a V-shaped swallowtail notch cut into its left end "
  "and a straight right end that carries one small dome-headed rivet; an empty face. "
  "PIECE 6, the PRICE SHELF: a long, low, perfectly straight strip of dark blued iron, six times as wide as it is tall, with square-cut ends, a thin antique gold hairline along its top edge "
  "and a plain face that is the same along its whole length, with no rivets. "
  "PIECE 7, the SLOT BED: a large, flat, perfectly square slab of very dark worn leather, almost black, with its four corners cut off at 45 degrees and no rim at all; "
  "the leather has faint scratches and creases and is a little lighter in the middle than at the edges; nothing lies on it. "
  "No piece carries any text, letters, numbers or emblems: every face is blank, because numbers and letters are typeset on it later. "
  + INK + tail("magenta"))

P["item-marks"] = (ANCHOR_RIBBON + KIT + ENAMEL +
  "Pen and ink illustration of a sprite sheet of six separate small MARKS that are fastened onto the item slots of the inventory screen of a dark fantasy mobile game, "
  "arranged three in the top row and three in the bottom row, each seen perfectly straight on, flat, no perspective, each centred in its own area, "
  "with wide empty gutters of background between all the marks and around them. "
  "TOP LEFT, the BETTER mark: a round stud of dark forged iron with a narrow rim and a thin antique gold hairline, carrying one bold, thick, simple arrowhead that points straight UP, "
  "made of bright emerald-green enamel with a thin dark outline. "
  "TOP MIDDLE, the WORSE mark: the same round iron stud, the same size, carrying one bold, thick, simple arrowhead that points straight DOWN, made of bright blood-red enamel with a thin dark outline. "
  "TOP RIGHT, the LOCKED mark: a round stud of deep blood-crimson enamel inside a narrow ring of dark forged iron, carrying one small, closed padlock of pale worn steel with a dark keyhole. "
  "BOTTOM LEFT, the BROKEN mark: the same round crimson enamel stud in its iron ring, carrying one short sword blade of pale worn steel snapped into two halves that sit slightly apart at an angle. "
  "BOTTOM MIDDLE, the CLAIMED seal: a round wax seal of deep emerald-green wax with an uneven, pressed, slightly lumpy edge, stamped in its middle with one bold check mark that is pressed into the wax. "
  "BOTTOM RIGHT, the SELECTION CORNERS: four separate L-shaped corner brackets of bright hammered antique gold, placed as the four corners of one large square, "
  "with wide empty gaps between them along every side of the square; every bracket has a narrow dark iron rim and one small rivet at its elbow; "
  "the middle of the square and the gaps between the brackets show the same flat magenta as the background. "
  "No mark carries any text, letters or numbers. "
  + INK_MIXED + tail("magenta"))

if __name__ == "__main__":
    json.dump(P, open("prompts_items.json", "w"), indent=1)
    for k, v in P.items():
        print(k, len(v), "chars")
