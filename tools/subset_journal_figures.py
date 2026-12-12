#!/usr/bin/env python3
"""Build the journal figure font from the bundled IM FELL English face."""

from pathlib import Path

from fontTools import subset
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "slice3d/assets/ledger/IMFeENrm28P.ttf"
OUTPUT = ROOT / "v3/journal/assets/JournalFigures-Regular.ttf"


def main() -> None:
    with TTFont(SOURCE, recalcTimestamp=False) as font:
        # Reuse the face's diagonal stroke to make the two strokes of U+2033.
        slash = font.getBestCmap()[ord("/")]
        pen = TTGlyphPen(font.getGlyphSet())
        pen.addComponent(slash, (0.4, 0, 0, 0.4, 40, 900))
        pen.addComponent(slash, (0.4, 0, 0, 0.4, 370, 900))
        font["glyf"]["uni2033"] = pen.glyph()
        font["glyf"]["uni2033"].recalcBounds(font["glyf"])
        font["hmtx"]["uni2033"] = (820, font["glyf"]["uni2033"].xMin)
        for table in font["cmap"].tables:
            if table.isUnicode():
                table.cmap[0x2033] = "uni2033"

        names = font["name"]
        names.setName("Journal Figures", 1, 3, 1, 0x409)
        names.setName("Journal Figures Regular", 4, 3, 1, 0x409)
        names.setName("JournalFigures-Regular", 6, 3, 1, 0x409)
        options = subset.Options()
        options.name_IDs = [0, 1, 2, 4, 6, 13, 14]
        options.ignore_missing_unicodes = False
        subsetter = subset.Subsetter(options)
        subsetter.populate(text="0123456789.″")
        subsetter.subset(font)
        font.save(OUTPUT)


if __name__ == "__main__":
    main()
