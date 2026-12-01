#!/usr/bin/env python3
"""Check all authored v2 message IDs against the four shipped PO catalogues."""

import sys
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import i18n


def test_blank_v2_translation() -> None:
    with TemporaryDirectory() as folder:
        root = Path(folder)
        scripts = root / "scripts"
        catalogs = root / "locale"
        scripts.mkdir()
        catalogs.mkdir()
        (scripts / "fixture.gd").write_text(
            'func fixture():\n\treturn L.t("v2.fixture")\n', encoding="utf-8")
        for locale in ("zh_TW", *i18n.LOCALES):
            (catalogs / f"{locale}.po").write_text(
                'msgid "v2.fixture"\nmsgstr "Fixture"\n', encoding="utf-8")
        ja = catalogs / "ja.po"
        translated = ja.read_text(encoding="utf-8")
        ja.write_text(translated.replace('msgstr "Fixture"', 'msgstr ""'), encoding="utf-8")

        with patch.multiple(i18n, ROOT=root, SCRIPTS=scripts, PO_DIR=catalogs):
            args = ["check", "--require-translated"]
            output = StringIO()
            with redirect_stdout(output):
                result = i18n.main(args)
            assert result == 1, output.getvalue()
            assert "ja: v2.fixture: empty translation" in output.getvalue(), output.getvalue()

            ja.write_text(translated, encoding="utf-8")
            with redirect_stdout(StringIO()):
                assert i18n.main(args) == 0


def main() -> int:
    test_blank_v2_translation()
    return int(i18n.check_v2_catalogs(i18n.collect_msgids()) != 0)



if __name__ == "__main__":
    sys.exit(main())
