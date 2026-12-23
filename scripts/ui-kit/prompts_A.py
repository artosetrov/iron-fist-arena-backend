"""UI kit, direction A «Плита» (approved 2026-12-18): states, colour families, progress bar, small controls.
Style bible = prompts.tail() verbatim. Edits take the approved sheet as Image 1 ("change only X")."""
import json
from prompts import tail, ANCHOR_RIBBON

SHAPE = "a long rectangle whose four corners are cut off at 45 degrees, like a stretched octagon, with perfectly straight top and bottom edges"
INK = ("Bold black ink outlines on every element, colored with dark forged iron and gunmetal grey tones and antique gold (#D4A537) accents, "
       "scratched, dented and worn metal with crosshatched shading kept near the rims, big quiet shapes with detail only on the ends, ")
KIT = ("Image 2 is the APPROVED BUTTON SET of the same interface kit: the new pieces must look forged by the same smith, with the same cut-corner silhouette, "
       "the same narrow dark iron rim, the same thin gold hairline and the same dome-headed rivets; do NOT copy its layout. ")

def edit_buttons(what, change):
    return ("Image 1 is the APPROVED BUTTON SHEET of this game: three long blank button plates stacked one above the other on magenta "
      "(top: hammered antique gold, middle: dark blued iron, bottom: a hollow outline frame). "
      f"Redraw this exact sheet as its {what} state. Keep everything else the same: the same three plates in the same positions and at the same sizes, "
      "the same silhouettes with cut corners, the same rims, the same rivets, the same scratches and dents, the same pen-and-ink linework and black outline weight, and the same flat magenta background. "
      f"{change} "
      "The inside of the bottom outline plate stays the same flat, solid magenta (#FF00FF) as the background, with nothing painted inside it. "
      "Every face stays completely blank: no text, no letters, no runes, no symbols and no emblems, because a caption is typeset on it later. "
      + INK + tail("magenta"))

def edit_icons(what, change):
    return ("Image 1 is the APPROVED ICON BUTTON SHEET of this game: three blank icon-button plates side by side on magenta "
      "(left: a square dark iron plate with cut corners and a thin gold hairline, middle: the same square plate in hammered antique gold, right: a round iron stud with a gold ring). "
      f"Redraw this exact sheet as its {what} state. Keep everything else the same: the same three plates in the same positions and at the same sizes, "
      "the same silhouettes, rims, rivets, scratches and dents, the same pen-and-ink linework and black outline weight, and the same flat magenta background. "
      f"{change} "
      "Every face stays completely blank: no text, no letters, no runes, no symbols and no emblems, because an icon is placed on it later. "
      + INK + tail("magenta"))

PRESSED = ("Change only the faces, so that each button looks pushed in: the gold face becomes a darker, duller bronze-gold and the iron face a darker gunmetal, "
  "and on each face a dark inner shadow line runs along the top inside edge and a thin lighter line along the bottom inside edge, as if the face had sunk slightly below its rim; "
  "the gold hairlines become a darker bronze.")
DISABLED = ("Change only the materials, so that each button looks disabled and inert: all the antique gold (the gold face, every gold hairline, every gold rivet and ring) is replaced by dull, unpolished lead-grey iron; "
  "the faces become flat dark slate-grey with almost no highlights and low contrast; the rivets become dull dark grey; the black outlines stay, but nothing shines.")

P = {}
P["A-pressed"] = edit_buttons("PRESSED", PRESSED)
P["A-disabled"] = edit_buttons("DISABLED", DISABLED)
P["icons-pressed"] = edit_icons("PRESSED", PRESSED)
P["icons-disabled"] = edit_icons("DISABLED", DISABLED)

P["A-families"] = (ANCHOR_RIBBON + KIT.replace("do NOT copy its layout. ", "copy its plate exactly and change only the colour of the faces. ") +
  "Pen and ink illustration of a sprite sheet of three separate long horizontal BUTTON PLATES for the interface of a dark fantasy mobile game, "
  "seen perfectly straight on, flat, no perspective, perfectly level, stacked one above the other, with wide empty gutters of background between the plates and above and below them. "
  "All three plates have exactly the same width, the same height and the same silhouette: each runs about four fifths of the image width and is about one seventh of the image height tall. "
  f"The silhouette of every plate: {SHAPE}. "
  "Every plate is a blank button: its face is completely empty, with no text, no letters, no runes, no symbols, no emblem and no gem anywhere on the face, because a caption is typeset on it later. "
  "Between its two ends, the long middle of every plate is plain, straight and identical along its whole length, with the same rim and the same quiet face and no rivets, straps, ornaments or cracks there, so the plate can be stretched longer. "
  "All the ornament sits on the two ends: at each end, on the rim, two round dome-headed rivets, one above the other, with a few scratches and one small dent beside them. "
  "TOP plate, the danger button: a thick slab of deep blood-crimson enamel, a little brighter along its top edge and darker along its bottom edge, set inside a narrow rim of dark forged iron, with one thin engraved dark line between the rim and the crimson face. "
  "MIDDLE plate, the guard button: the same plate with a face of deep cobalt-blue enamel. "
  "BOTTOM plate, the premium button: the same plate with a face of dark royal amethyst-purple enamel. "
  "The enamel is matte and worn like old painted metal, with the same scratches and dents as the gold button, no gloss and no shine. "
  "Bold black ink outlines on every element, colored with dark forged iron and gunmetal grey rims, the three enamel face colours, and antique gold (#D4A537) only on the rivets, "
  "scratched, dented and worn metal with crosshatched shading kept near the rims, big quiet shapes with detail only on the ends, " + tail("magenta"))

P["A-bars"] = (ANCHOR_RIBBON + KIT +
  "Pen and ink illustration of a sprite sheet of three separate long horizontal pieces of a PROGRESS BAR for the interface of a dark fantasy mobile game, "
  "seen perfectly straight on, flat, no perspective, perfectly level, stacked one above the other, with wide empty gutters of background between the pieces and above and below them. "
  "All three pieces have the same width, about four fifths of the image width. "
  f"TOP piece, the empty BAR FRAME: a long, slim, hollow frame about one twelfth of the image height tall, whose silhouette is {SHAPE}; "
  "it is only a narrow rim of dark forged iron with a thin antique gold hairline along its inner edge and two small dome-headed rivets on the rim at each end; "
  "the long middle of the frame is plain, straight and identical along its whole length; the ENTIRE inside of the frame is the same flat, solid magenta (#FF00FF) as the background, edge to edge, and nothing at all is painted inside it. "
  "MIDDLE piece, the FILL: a plain, long, perfectly straight strip with square-cut ends and no rim, about one sixteenth of the image height tall, of molten antique gold, "
  "brighter and hotter along its top edge and deeper amber along its bottom edge, with a few small bubbles and hammer marks, the same along its whole length. "
  "BOTTOM piece, the BED that lies under the fill: a plain, long, perfectly straight strip with square-cut ends and no rim, the same size as the fill, of very dark recessed iron, almost black, with faint scratches, the same along its whole length. "
  "No piece carries any text, letters, runes, symbols or emblems. " + INK + tail("magenta"))

P["A-controls"] = (ANCHOR_RIBBON + KIT +
  "Pen and ink illustration of a sprite sheet of six separate small interface pieces for a dark fantasy mobile game, "
  "seen perfectly straight on, flat, no perspective, perfectly level, arranged in two rows of three, with wide empty gutters of background between all the pieces and around them. "
  "TOP ROW, left: a SWITCH TRACK in its off state: a short hollow frame about three times as wide as it is tall, with cut corners, a narrow rim of dark forged iron and a thin antique gold hairline inside the rim, and inside it a flat bed of very dark recessed iron, almost black. "
  "TOP ROW, middle: the same SWITCH TRACK in its on state: identical in size and shape, but the bed inside it is hammered antique gold. "
  "TOP ROW, right: a round NOTIFICATION STUD: a small low dome of deep blood-crimson enamel set in a narrow ring of dark forged iron. "
  "BOTTOM ROW, left: a bold CHECK MARK cut from a flat bar of antique gold with bevelled edges. "
  "BOTTOM ROW, middle: a bold CROSS MARK, two crossed flat bars of antique gold with bevelled edges, like the letter X in shape only. "
  "BOTTOM ROW, right: a bold PLUS MARK, two crossed flat bars of antique gold with bevelled edges. "
  "The three marks are the same height, about one fifth of the image height, thick and simple so they read at a very small size. "
  "No piece carries any text, letters, runes or emblems. " + INK + tail("magenta"))

REFS = {"A-pressed": ["86ed312a-b4bd-44ea-8bc1-0fe6c7a3bea6"], "A-disabled": ["86ed312a-b4bd-44ea-8bc1-0fe6c7a3bea6"],
        "icons-pressed": ["02b3245f-9c78-4a3c-8022-8faab3490bfa"], "icons-disabled": ["02b3245f-9c78-4a3c-8022-8faab3490bfa"],
        "A-families": ["69dd6457-e75f-47c8-a42f-8a51b76c3dc9", "86ed312a-b4bd-44ea-8bc1-0fe6c7a3bea6"],
        "A-bars": ["69dd6457-e75f-47c8-a42f-8a51b76c3dc9", "86ed312a-b4bd-44ea-8bc1-0fe6c7a3bea6"],
        "A-controls": ["69dd6457-e75f-47c8-a42f-8a51b76c3dc9", "86ed312a-b4bd-44ea-8bc1-0fe6c7a3bea6"]}
ASPECT = {"icons-pressed": "16:9", "icons-disabled": "16:9"}
if __name__ == "__main__":
    json.dump({"prompts": P, "refs": REFS, "aspect": ASPECT}, open("prompts_A.json", "w"), indent=1)
    reqs = []
    for i, (k, v) in enumerate(P.items()):
        reqs.append({"index": i, "params": {"model": "nano_banana_3", "aspect_ratio": ASPECT.get(k, "1:1"), "resolution": "4k", "thinking_level": "high", "output_format": "png", "use_case": "info_ui",
                     "medias": [{"role": "image_references", "value": r} for r in REFS[k]], "prompt": v}})
        print(i, k, len(v))
    open("/tmp/reqs_A.json", "w").write(json.dumps(reqs, ensure_ascii=False))
    print(open("/tmp/reqs_A.json").read())
