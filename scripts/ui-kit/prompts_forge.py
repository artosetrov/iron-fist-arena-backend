"""Hero Forge name scroll and Gate of Hexbound seals, 2026-12-19.
Art (name step): "это тетрадка разлинованная, а должен быть свиток, старая бумага".
Art (gate): "нужны кастомные иконки в стиле игры, все плашки тоже должны быть кастомные из ассетов".
Style bible = prompts.tail() verbatim. Image 1 = the approved iron ribbon (ANCHOR_RIBBON)."""
import json
from prompts import tail, ANCHOR_RIBBON

INK_MIXED = ("Bold black ink outlines on every element, every piece colored in its own materials exactly as described, "
             "worn and aged with crosshatched shading kept near the edges, big quiet shapes, ")

P = {}

P["forge-scroll"] = (ANCHOR_RIBBON +
  "Pen and ink illustration of one long horizontal OPEN PARCHMENT SCROLL for the interface of a dark fantasy mobile game, "
  "seen perfectly straight on, flat, no perspective, perfectly level, centred, about nine tenths of the image width and one quarter of the image height. "
  "At its left end and at its right end the paper is rolled round a vertical dark oak roller; each roller is a little taller than the paper "
  "and ends top and bottom in a small knob of blackened iron. "
  "Between the two rollers the open sheet is old yellowed parchment, a warm bone and tan colour, a little darker and browner along its top and bottom edges, "
  "with a few small torn nicks in those edges, faint creases and a few pale stains. "
  "The middle of the sheet is EMPTY and EVEN: no lines, no ruling, no margin line, no writing, no pictures and no seal; its texture is the same all the way along, "
  "so any stretch of the middle looks like any other. "
  + INK_MIXED + tail("magenta"))

P["gate-seals"] = (ANCHOR_RIBBON +
  "Pen and ink illustration of a sprite sheet of three separate round WAX AND METAL SEALS for the gate screen of a dark fantasy mobile game, "
  "arranged side by side in one row, each seen perfectly straight on, flat, no perspective, each centred in its own area, all three exactly the same size, "
  "with wide empty gutters of background between them and around them. "
  "LEFT, the OPEN SEAL: a thick round disc of hammered antique gold with a raised rim and a ring of small dome rivets, "
  "pressed in its middle with a heater shield emblem in dark iron. "
  "MIDDLE, the LOCKED SEAL: the same disc in dull blackened iron, darker and quieter, pressed in its middle with a heavy closed padlock emblem in grey iron. "
  "RIGHT, the BROKEN SEAL: the same disc in deep blood-red wax, cracked right across into two halves with a jagged split, small chips missing along the crack. "
  "No seal carries any text, letters or numbers. "
  + INK_MIXED + tail("magenta"))

if __name__ == "__main__":
    print(json.dumps(P, indent=1))
