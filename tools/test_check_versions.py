import contextlib
import io
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import check_versions


class CheckVersionsTest(unittest.TestCase):
    def test_empty_export_preset_version_fails_and_names_field(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "project.godot").write_text('config/version="2.0.0"\n', encoding="utf-8")
            (root / "export_presets.cfg").write_text(
                '[preset.0]\napplication/version=""\n', encoding="utf-8"
            )
            output = io.StringIO()
            with patch.object(check_versions, "ROOT", root), contextlib.redirect_stdout(output):
                with self.assertRaises(SystemExit) as result:
                    check_versions.main()

        self.assertNotEqual(result.exception.code, 0)
        self.assertIn("application/version", output.getvalue())


if __name__ == "__main__":
    unittest.main()
