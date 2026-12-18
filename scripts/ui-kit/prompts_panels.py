"""UI kit — dialog panel + divider rule, one sheet per button direction (2026-12-18).
Same pipeline and style bible as prompts.py; Image 1 = approved iron ribbon (style anchor), Image 2 = that direction's button sheet (kit-mate)."""
import json
from prompts import tail

ANCHORS = ("Image 1 is the STYLE ANCHOR from the same game HUD set (an approved forged iron ribbon): "
  "match its pen-and-ink linework, black outline weight, crosshatching, iron and antique gold materials and lighting exactly; "
  "do NOT copy its shape, its forked ribbon ends or its layout. "
  "Image 2 is the BUTTON SET of the same interface kit: the new pieces must look forged by the same smith as those buttons, "
  "with the same rim profile, the same thin gold hairline and the same end ornaments; do NOT copy the long button shapes or their layout. ")

def sheet(sil, corners, boss):
    return (ANCHORS +
      "Pen and ink illustration of a sprite sheet of two separate interface pieces for a dark fantasy mobile game, "
      "seen perfectly straight on, flat, no perspective, perfectly level, one above the other, with wide empty gutters of background between the two pieces and around them. "
      "TOP piece, a large DIALOG PANEL that fills the upper two thirds of the image: a wide rectangular plate about four fifths of the image width and about half of the image height. "
      f"Its silhouette: {sil}. "
      "It is a frame around a field: a rim of dark forged iron of even thickness, about one twenty-fifth of the panel's width, with a thin antique gold hairline running just inside the rim all the way round, "
      "and inside that one single large plain field of very dark blue-black slate (#15151F), almost perfectly flat and even, with only a faint hammered texture. "
      "The panel is completely blank: no text, no letters, no runes, no symbols, no emblem, no gem, no title bar, no inner boxes and no buttons anywhere on it, because text is typeset on it later. "
      "Between the corners, all four sides of the rim are perfectly straight, plain and identical along their whole length, with no rivets, straps, ornaments, notches, chips or cracks there, so the panel can be stretched wider and taller. "
      f"All the ornament sits in the four corners only, and the four corners are identical mirror images of each other: {corners}. "
      "BOTTOM piece, a thin horizontal DIVIDER RULE about four fifths of the image width, far below the panel: a narrow, perfectly straight, flat bar of dark forged iron with a thin antique gold hairline along its middle, "
      f"the same along its whole length, both of its ends tapering to a sharp point, and in its exact centre {boss}. "
      "Bold black ink outlines on every element, colored with dark forged iron and gunmetal grey tones and antique gold (#D4A537) accents, "
      "scratched, dented and worn metal with crosshatched shading kept near the rims, big quiet shapes with detail only in the corners, "
      + tail("magenta"))

P = {}
P["A-panel"] = sheet(
  "a rectangle whose four corners are cut off at 45 degrees, like an octagon stretched into a rectangle, with perfectly straight sides",
  "on the rim at each cut corner, two round dome-headed iron rivets, a few scratches and one small dent",
  "a small flat diamond-shaped boss of forged iron with one antique gold dome-headed rivet in its middle")
P["B-panel"] = sheet(
  "a rectangle with square corners, each corner gripped by a heavier L-shaped forged iron corner clasp that is a little thicker than the rim and overhangs the panel's outline slightly, with blunt cut tips",
  "each corner clasp has an antique gold edge and three antique gold dome-headed rivets",
  "a small forged iron clasp, a little taller than the bar, with an antique gold edge and two antique gold dome-headed rivets")
P["C-panel"] = sheet(
  "a rectangle whose four corners are cut off at 45 degrees, with perfectly straight sides",
  "each cut corner is sheathed in a short cap of bleached bone carved like a fang that points diagonally outward, away from the panel, bound to the rim by a dark iron band with two rivets",
  "a small dark iron band with two rivets from which two short bleached bone fangs point outward, one to the left and one to the right along the bar")

if __name__ == "__main__":
    json.dump(P, open("prompts_panels.json", "w"), indent=1)
    for k, v in P.items():
        print("=====", k, len(v)); print(v)
