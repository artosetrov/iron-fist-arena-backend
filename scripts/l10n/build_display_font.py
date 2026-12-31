#!/usr/bin/env python3
"""
build_display_font.py — the game's display face with Russian letters in it.

Pirata One, the face of every headline and button, has no Cyrillic: Russian words set in it fell
back to the system font. This writes Resources/Fonts/SkargathDisplay-Regular.ttf: Pirata One as it
is (outlines, widths and line metrics untouched, so English does not move by a point), plus the
Cyrillic of Oswald at weight 500, its capitals nine tenths as tall as Pirata's: Oswald is the wider
of the two and Russian words are the longer, so at full height they crowded the plates.

Both are under the SIL Open Font License; a changed font may not keep a reserved name ("Pirata"),
hence its own.

  pip install fonttools
  python3 scripts/l10n/build_display_font.py
"""
import os
import tempfile

from fontTools import subset
from fontTools.merge import Merger
from fontTools.pens.boundsPen import BoundsPen
from fontTools.ttLib import TTFont
from fontTools.ttLib.scaleUpem import scale_upem
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONTS = os.path.join(ROOT, 'Hexbound', 'Hexbound', 'Resources', 'Fonts')
LATIN = os.path.join(FONTS, 'PirataOne-Regular.ttf')
CYRILLIC = os.path.join(FONTS, 'Oswald-Regular.ttf')
OUT = os.path.join(FONTS, 'SkargathDisplay-Regular.ttf')
WEIGHT = 500
# Oswald's capitals against Pirata's.
HEIGHT = 0.9
NAME = 'Skargath Display'
POSTSCRIPT = 'SkargathDisplay-Regular'


def cap_height(font, letter):
    glyphs = font.getGlyphSet()
    pen = BoundsPen(glyphs)
    glyphs[font.getBestCmap()[ord(letter)]].draw(pen)
    return pen.bounds[3] / font['head'].unitsPerEm


def main():
    latin = TTFont(LATIN)
    have = set(latin.getBestCmap())

    cyrillic = instantiateVariableFont(TTFont(CYRILLIC), {'wght': WEIGHT})
    wanted = [c for c in list(range(0x0400, 0x0460)) + [0x0490, 0x0491, 0x2116] if c in cyrillic.getBestCmap() and c not in have]
    options = subset.Options()
    options.layout_features = ['kern']
    options.name_IDs = []
    options.notdef_outline = False
    options.glyph_names = False
    picker = subset.Subsetter(options)
    picker.populate(unicodes=wanted)
    picker.subset(cyrillic)

    # In Pirata's own units.
    share = cap_height(latin, 'H') / cap_height(cyrillic, 'Н') * HEIGHT
    units = latin['head'].unitsPerEm
    scale_upem(cyrillic, round(cyrillic['head'].unitsPerEm * share))
    cyrillic['head'].unitsPerEm = units

    with tempfile.TemporaryDirectory() as folder:
        part = os.path.join(folder, 'cyrillic.ttf')
        cyrillic.save(part)
        merged = Merger().merge([LATIN, part])

    # The line stays Pirata's: a merge takes the tallest of the two.
    for table, fields in (('hhea', ('ascent', 'descent', 'lineGap')),
                          ('OS/2', ('sTypoAscender', 'sTypoDescender', 'sTypoLineGap', 'usWinAscent', 'usWinDescent',
                                    'sCapHeight', 'sxHeight', 'xAvgCharWidth'))):
        for field in fields:
            if hasattr(latin[table], field):
                setattr(merged[table], field, getattr(latin[table], field))

    for record in merged['name'].names:
        if record.nameID in (1, 16):
            record.string = NAME
        elif record.nameID == 3:
            record.string = f'{NAME}: Pirata One with the Cyrillic of Oswald'
        elif record.nameID == 4:
            record.string = f'{NAME} Regular'
        elif record.nameID == 6:
            record.string = POSTSCRIPT
    merged.save(OUT)

    check = TTFont(OUT)
    letters = check.getBestCmap()
    assert all(c in letters for c in range(0x0410, 0x0450)) and 0x0401 in letters and 0x0451 in letters
    print(f'{os.path.basename(OUT)}: {len(letters)} letters, Cyrillic at {share:.3f} of Oswald {WEIGHT}, '
          f'{os.path.getsize(OUT) // 1024} KB')


if __name__ == '__main__':
    main()
