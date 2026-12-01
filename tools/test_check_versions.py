import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


class CheckVersionsTest(unittest.TestCase):
    def test_empty_export_preset_version_fails_and_names_field(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            tools = root / "tools"
            tools.mkdir()
            checker = tools / "check_versions.py"
            shutil.copyfile(Path(__file__).with_name(checker.name), checker)
            (root / "project.godot").write_text('config/version="2.0.0"\n', encoding="utf-8")
            (root / "export_presets.cfg").write_text(
                '[preset.0.options]\napplication/short_version="2.0.0"\napplication/version=""\n',
                encoding="utf-8",
            )
            result = subprocess.run(
                [sys.executable, "-I", str(checker)], capture_output=True, text=True
            )

        self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("application/version=''", result.stdout)


if __name__ == "__main__":
    unittest.main()
