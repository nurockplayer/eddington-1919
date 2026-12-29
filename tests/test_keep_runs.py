import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / "tools/keep_runs.sh"


class KeepRuns(unittest.TestCase):
    def test_retention(self):
        for campaign in (True, False):
            for setting, keep in [(None, 2), ("3", 3), ("1", 1), ("0", 2),
                                  ("", 2), ("oops", 2)]:
                with self.subTest(campaign=campaign, setting=setting), tempfile.TemporaryDirectory(
                        prefix="fake runs ") as tmp:
                    build = Path(tmp) / "build"
                    parent = build / "campaign" if campaign else build
                    parent.mkdir(parents=True)

                    def run(i):
                        stamp = f"20261223-0000{i:02}"
                        return parent / (stamp if campaign else f"fieldtest-{stamp}-Ab09xZ")

                    runs = [run(i) for i in range(4)]
                    for folder in reversed(runs):
                        folder.mkdir()
                        (folder / "data").touch()
                    for name in ("hero", "canopy", "fieldtest-check-ABC123",
                                 "fieldtest-20261222-123456-abc!23", "20261222-123456-old",
                                 "fieldtest-20261221-123456-ABC123" if campaign else "20261221-123456"):
                        (parent / name).mkdir()
                    (build / "ARCHIVED.txt").touch()
                    run(4).touch()
                    run(5).symlink_to(build / "hero")
                    (build / "hero").mkdir(exist_ok=True)
                    (build / "hero/art").touch()
                    before = set(build.rglob("*"))
                    env = os.environ.copy()
                    env.pop("EDD_KEEP_RUNS", None)
                    if setting is not None:
                        env["EDD_KEEP_RUNS"] = setting
                    # The just-finished run can sort earlier than other runs.
                    current = runs[0] if setting == "1" else runs[-1]
                    result = subprocess.run(["/bin/bash", HELPER, current], env=env,
                                            text=True, capture_output=True)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    removed = [p for p in runs if p != current][:len(runs)-keep]
                    self.assertEqual(before - set(build.rglob("*")),
                                     set(removed + [p / "data" for p in removed]))
                    self.assertEqual(result.stdout, "")
                    for folder in removed:
                        self.assertIn(str(folder), result.stderr)

    def test_failure_stops_before_cleanup(self):
        for script, check, var in [
            ("v3/campaign/package_macos.sh", 'if grep -E \'ERROR:|SCRIPT ERROR|leaked at exit\' "$dest/launch.log" "$dest/export.log"; then exit 1; fi', "dest"),
            ("tools/fieldtest/capture.sh", 'test "$frames" -ge 101', "out"),
        ]:
            with self.subTest(script=script):
                lines = (ROOT / script).read_text().splitlines()
                self.assertIn("set -euo pipefail", lines)
                calls = [line for line in lines if "keep_runs.sh" in line]
                self.assertEqual(calls, [f'/bin/bash tools/keep_runs.sh "${var}"'])
                self.assertGreater(lines.index(calls[0]), lines.index(check))


if __name__ == "__main__":
    unittest.main()
