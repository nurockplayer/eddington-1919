"""Collect printable characters in every translated PO form."""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from i18n import LOCALES, PO_DIR, parse_po


def locale_characters(locale: str) -> str:
    _, entries = parse_po(PO_DIR / f"{locale}.po")
    return "".join(sorted({
        character
        for value in entries.values()
        for form in (value if isinstance(value, list) else [value])
        for character in form
        if ord(character) >= 32
    }))


if __name__ == "__main__":
    print(json.dumps({locale: locale_characters(locale) for locale in ("zh_TW", *LOCALES)}))
