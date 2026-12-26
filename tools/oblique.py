"""Makes assets/ams-term-oblique.ttf: the letters of OpenMono leaning, for the text that programs ask in italics.

OpenMono has no italic. They lean as much as those of the Rust ams-term: a quarter of their height.
It needs fonttools."""
import os
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import GlyphCoordinates

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
font = TTFont(os.path.join(HERE, "OpenMono-Regular.ttf"))
# Lines and blocks have to touch those of the next cell, so they come from the upright one.
wanted = [c for c in font.getBestCmap() if c < 0x2C00 and not 0x2300 <= c < 0x2C00]
options = subset.Options(layout_features=[], hinting=False, name_IDs=[0, 1, 2, 3, 4, 5, 6, 13, 14], notdef_outline=True)
cut = subset.Subsetter(options)
cut.populate(unicodes=wanted)
cut.subset(font)
glyphs = font["glyf"]
for name in font.getGlyphOrder():
    g = glyphs[name]
    if g.isComposite():
        for part in g.components:
            part.x += round(part.y * 0.25)
    elif g.numberOfContours > 0:
        g.coordinates = GlyphCoordinates([(round(x + y * 0.25), y) for x, y in g.coordinates])
for name in font.getGlyphOrder():
    glyphs[name].recalcBounds(glyphs)
    if hasattr(glyphs[name], "xMin"):
        font["hmtx"][name] = (font["hmtx"][name][0], glyphs[name].xMin)
for record in font["name"].names:
    text = {1: "ams-term Oblique", 2: "Regular", 3: "ams-term Oblique", 4: "ams-term Oblique", 6: "ams-term-Oblique"}.get(record.nameID)
    if text:
        record.string = text
font["post"].italicAngle = -14.0
font.save(os.path.join(HERE, "ams-term-oblique.ttf"))
