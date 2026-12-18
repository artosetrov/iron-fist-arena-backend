"""UI kit pilot — button plates, three directions (2026-12-18).
Same pipeline as the forged HP bars (docs/08_prompts/HP_BARS_PROMPTS.md): nano_banana_3, the ART_STYLE_GUIDE
template verbatim, the approved iron ribbon as the style anchor (job 69dd6457-e75f-47c8-a42f-8a51b76c3dc9)."""
import json

ANCHOR_RIBBON = ("Image 1 is the STYLE ANCHOR from the same game HUD set (an approved forged iron ribbon): "
  "match its pen-and-ink linework, black outline weight, crosshatching, iron and antique gold materials and lighting exactly; "
  "do NOT copy its shape, its forked ribbon ends or its layout. ")

def tail(key="magenta"):
    name, hexv = {"green": ("bright green", "#00FF00"), "magenta": ("magenta", "#FF00FF")}[key]
    return ("lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, "
            f"isolated on a flat {name} background, centred with margin, one subject only, comic book lineart style, crisp sharp black outlines, "
            "fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles. "
            f"The ENTIRE background is one flat, uniform, solid {name} colour ({hexv}) edge to edge, no pattern, no stripes, no frame, no border.")

def sheet(shape, ends, gold, iron, ghost):
    return (ANCHOR_RIBBON +
      "Pen and ink illustration of a sprite sheet of three separate long horizontal BUTTON PLATES for the interface of a dark fantasy mobile game, "
      "seen perfectly straight on, flat, no perspective, perfectly level, stacked one above the other, with wide empty gutters of background between the plates and above and below them. "
      "All three plates have exactly the same width, the same height and the same silhouette: each runs about four fifths of the image width and is about one seventh of the image height tall. "
      f"The silhouette of every plate: {shape}. "
      "Every plate is a blank button: its face is completely empty, with no text, no letters, no runes, no symbols, no emblem and no gem anywhere on the face, because a caption is typeset on it later. "
      "Between its two ends, the long middle of every plate is plain, straight and identical along its whole length, with the same rim and the same quiet face and no rivets, straps, ornaments or cracks there, so the plate can be stretched longer. "
      f"All the ornament sits on the two ends: {ends}. "
      f"TOP plate, the main call-to-action button: {gold}. "
      f"MIDDLE plate, the secondary button: {iron}. "
      f"BOTTOM plate, the quiet outline button: {ghost}; the ENTIRE inside of this outline is the same flat, solid magenta (#FF00FF) as the background, edge to edge, and nothing at all is painted inside it. "
      "Bold black ink outlines on every element, colored with dark forged iron and gunmetal grey tones and antique gold (#D4A537) accents, "
      "scratched, dented and worn metal with crosshatched shading kept near the rims, big quiet shapes with detail only on the ends, "
      + tail("magenta"))

P = {}
# A — «Плита»: the calm one. Cut corners, like the result chips on the dice table.
P["A-slab"] = sheet(
  "a long rectangle whose four corners are cut off at 45 degrees, like a stretched octagon, with perfectly straight top and bottom edges",
  "at each end, on the rim, two round dome-headed rivets, one above the other, with a few scratches and one small dent beside them",
  "a thick slab of hammered antique gold, a little brighter along its top edge and darker along its bottom edge, set inside a narrow rim of dark forged iron, with one thin engraved dark line between the rim and the gold face",
  "the same plate with a face of dark blued forged iron, and a thin antique gold hairline running just inside its dark iron rim",
  "the same silhouette as a hollow frame: only a narrow band of dark forged iron with a thin antique gold hairline along its inner edge and the same rivets at the ends")
# B — «Скоба»: the forged one. A bar gripped by iron clasps, kin to the hero HP frame.
P["B-clasp"] = sheet(
  "a long straight bar with squared ends, each end gripped by a heavier forged iron end cap that is a little taller than the bar, rising slightly above and below it, with its outer tip cut to a blunt point",
  "each end cap is a forged iron clasp with an antique gold edge and two antique gold dome-headed rivets",
  "between the two clasps, a bar of hammered antique gold with a thin darker gold bevel along its top and bottom edges",
  "between the two clasps, a bar of dark blued forged iron with a thin antique gold edge along its top and bottom",
  "between two smaller clasps of the same design, a hollow frame: only two thin parallel rails of dark forged iron, top and bottom, each with a thin antique gold hairline")
# C — «Клык»: the grim one. Spearhead ends sheathed in bone fangs.
P["C-fang"] = sheet(
  "a long bar whose two ends taper to a point like a spearhead, a stretched hexagon, with perfectly straight top and bottom edges",
  "each pointed tip is sheathed in a short cap of bleached bone carved like a fang, bound to the plate by a dark iron band with two rivets",
  "a face of hammered antique gold inside a double rim: an outer rim of dark forged iron and a thin inner line of darker gold",
  "the same plate with a face of dark blued forged iron and a thin antique gold line just inside its iron rim",
  "the same silhouette as a hollow frame: only a narrow band of dark forged iron with a thin antique gold hairline along its inner edge, with the same bone fang caps on its two tips")

if __name__ == "__main__":
    json.dump(P, open("prompts.json", "w"), indent=1)
    for k, v in P.items():
        print(k, len(v), "chars")
