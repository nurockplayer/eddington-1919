#!/usr/bin/env python3
"""Regenerate the regional Noto Serif CJK game subsets."""

import argparse
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

from i18n import ROOT
from locale_characters import locale_characters


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sources", type=Path, help="Directory with the three upstream region OTFs")
    args = parser.parse_args()

    for locale, region in (("ja", "jp"), ("ko", "kr"), ("zh_TW", "tc")):
        required = set(map(ord, locale_characters(locale)))
        output = ROOT / "assets" / "fonts" / f"NotoSerif{region.upper()}-Game.otf"
        # Retain the existing repertoire for generated readouts and UI text outside the PO.
        with TTFont(output) as previous:
            codepoints = required | previous.getBestCmap().keys()

        with TTFont(args.sources / f"NotoSerifCJK{region}-Regular.otf",
                    recalcTimestamp=False) as source:
            options = subset.Options()
            options.name_IDs = ["*"]
            options.ignore_missing_unicodes = False
            subsetter = subset.Subsetter(options)
            subsetter.populate(unicodes=codepoints)
            subsetter.subset(source)
            source.save(output, reorderTables=True)


if __name__ == "__main__":
    main()
