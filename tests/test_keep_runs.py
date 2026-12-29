import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / "tools/keep_runs.sh"
SCRATCH = "/private/tmp" if sys.platform == "darwin" else None


class KeepRuns(unittest.TestCase):
    def test_symlink_warning(self):
        for link in ("build", "build/campaign"):
            with self.subTest(link=link), tempfile.TemporaryDirectory(dir=SCRATCH) as tmp:
                root = Path(tmp)
                target = root / "real"
                target.mkdir()
                path = root / link
                path.parent.mkdir(exist_ok=True)
                path.symlink_to(target)
                parent = root / "build/campaign"
                parent.mkdir(exist_ok=True)
                old, current = [parent / f"20261223-00000{i}" for i in range(2)]
                old.mkdir()
                current.mkdir()
                result = subprocess.run(["/bin/bash", HELPER, current], check=True,
                                        env=dict(os.environ, EDD_KEEP_RUNS="1"),
                                        text=True, capture_output=True)
                self.assertTrue(old.exists())
                self.assertIn(str(path), result.stderr)
                self.assertIn("symlink", result.stderr)

    def test_archive_validation(self):
        with tempfile.TemporaryDirectory(dir=SCRATCH) as tmp:
            root = Path(tmp)
            old = root / "build/campaign/20261223-000000"
            current = old.with_name("20261223-000001")
            app = old / "Fake.app"
            resources = app / "Contents/Resources"
            resources.mkdir(parents=True)
            (resources / "Eddington1919.pck").write_text("fake")
            current.mkdir()
            # Finish another package during signature verification, then kill validation.
            stub = root / "codesign"
            stub.write_text('#!/bin/bash\n/bin/bash "$HELPER" "$CURRENT" || exit 2\nkill -KILL "$PPID"\n')
            stub.chmod(0o700)
            env = dict(os.environ, PATH=f"{root}:{os.environ['PATH']}", EDD_KEEP_RUNS="1",
                       HELPER=str(HELPER), CURRENT=str(current))
            result = subprocess.run(["/bin/bash", ROOT / "tools/fieldtest/archive.sh", app],
                                    env=env, capture_output=True)
            self.assertEqual(result.returncode, -9, result.stderr)
            self.assertTrue(app.exists())
            subprocess.run(["/bin/bash", HELPER, current], env=env, check=True, capture_output=True)
            self.assertFalse(old.exists())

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
