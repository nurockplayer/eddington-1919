#!/usr/bin/env python3
"""Check all authored v2 message IDs against the four shipped PO catalogues."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import i18n


def bbcode(text: str) -> list[str]:
    return [match.group() for match in i18n.TAG_RE.finditer(text)]


def main() -> int:
    used = {msgid: entry for msgid, entry in i18n.collect_msgids().items()
            if i18n.V2_MSGID_RE.fullmatch(msgid)}
    catalogs = {}
    for locale in ("zh_TW", *i18n.LOCALES):
        fuzzy: set[str] = set()
        _, entries = i18n.parse_po(i18n.PO_DIR / f"{locale}.po", fuzzy=fuzzy)
        catalogs[locale] = entries, fuzzy

    failures = 0
    for msgid, entry in sorted(used.items()):
        source = catalogs["zh_TW"][0].get(msgid)
        kinds = entry["kinds"]
        plural = "tn" in kinds or ("t" not in kinds and isinstance(source, list))
        reference = source[0] if isinstance(source, list) and source else source

        for locale, (entries, fuzzy) in catalogs.items():
            value = entries.get(msgid)
            forms = value if isinstance(value, list) else [value]
            problems = []
            if value is None:
                problems.append("missing entry")
            else:
                if msgid in fuzzy:
                    problems.append("fuzzy entry")
                expected_count = i18n.plural_forms(locale) if plural else 1
                if plural != isinstance(value, list) or len(forms) != expected_count:
                    problems.append("incorrect plural forms")
                if any(not form.strip() for form in forms):
                    problems.append("empty translation")
                if isinstance(reference, str) and reference.strip():
                    for form in forms:
                        if i18n.placeholders(reference) != i18n.placeholders(form):
                            problems.append("placeholders differ from zh_TW")
                        if bbcode(reference) != bbcode(form):
                            problems.append("BBCode differs from zh_TW")
            for problem in problems:
                print(f"{locale}: {msgid}: {problem}")
                failures += 1

    print(f"test_v2_i18n: {len(used)} IDs across {len(catalogs)} catalogs, {failures} problems")
    return int(failures != 0)


if __name__ == "__main__":
    sys.exit(main())
