#!/usr/bin/env python3
"""Exercise launcher arguments, engine phases and artifact checks without Godot."""

import contextlib
import io
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

import windowed_capture as capture


ARTIFACTS = ("bench-wide.png", "drum-plate.png", "eyepiece-star-a.png", "perf.json")
FOCUS_STILLS = ("eyepiece-before-pull.png", "eyepiece-first-view.png", "eyepiece-after-blink.png")
COMPLETED_LOG = (
    "CAPTURE staging\n"
    "CAPTURE draw expected\n"
    "CAPTURE first frame saved\n"
    "CAPTURE done\n"
)


class RealtimeCaptureTest(unittest.TestCase):
    def invoke(self, mode, script=(), empty=None, window_output=None):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "accept"
            argv = ["tools/windowed_capture.py", "--project", ".", *mode,
                    "--wall-seconds", "150", "--first-frame-seconds", "10"]
            for name in ARTIFACTS:
                argv.extend(["--expect", f"1:{name}"])
            argv.extend([str(output), *script])
            phases = {}
            read_phase = capture.run_phase

            def run_phase(label, command, env, deadline, first_frame_seconds, interrupted, log):
                phases[label] = command
                self.assertEqual(first_frame_seconds, 10)
                if label == "windowed run":
                    attempt = Path(env["EDD_CAPTURE_DIR"])
                    self.assertEqual(attempt.parent, output.resolve())
                    self.assertEqual(Path(env["EDD_SETTINGS_PATH"]), attempt / "settings.cfg")
                    for name in ARTIFACTS + FOCUS_STILLS:
                        (attempt / name).write_bytes(b"" if name == empty else b"artifact")
                    if window_output is not None:
                        read_phase(label, [sys.executable, "-c", f"print({window_output!r}, end='')"],
                                   env, deadline, first_frame_seconds, interrupted, log)

            stderr = io.StringIO()
            with patch.object(sys, "argv", argv), patch.object(capture, "run_phase", run_phase), \
                    patch.object(capture.signal, "signal"), contextlib.redirect_stderr(stderr), \
                    contextlib.redirect_stdout(io.StringIO()):
                status = capture.main()
            return status, phases, stderr.getvalue()

    def test_short_command_selects_slice_and_native_realtime_flags(self):
        status, phases, _ = self.invoke(["--realtime-1080p"])
        self.assertEqual(status, 0)
        script = "res://slice3d/tests/capture.gd"
        self.assertEqual(phases["import"][3:], ["--headless", "--import"])
        self.assertEqual(phases["check-only"][3:], ["--headless", "--check-only", "--script", script])
        self.assertEqual(phases["windowed run"][3:], [
            "--windowed", "--resolution", "1920x1080", "--disable-vsync",
            "--max-fps", "0", "--delta-smoothing", "disable", "--script", script, "--",
        ])

    def test_realtime_checks_for_nonempty_performance_summary(self):
        status, _, log = self.invoke(["--realtime-1080p"], empty="perf.json")
        self.assertEqual(status, 1)
        self.assertIn("expected 1 nonempty outputs matching perf.json, found 0", log)

    def test_slice_requires_all_focus_pull_stills(self):
        for name in FOCUS_STILLS:
            status, _, log = self.invoke(["--realtime-1080p"], empty=name)
            self.assertEqual(status, 1)
            self.assertIn(f"expected 1 nonempty outputs matching {name}, found 0", log)

    def test_legacy_arguments_keep_the_fixed_rate_window(self):
        status, phases, _ = self.invoke([], ["res://legacy.gd", "--", "legacy-arg"])
        self.assertEqual(status, 0)
        self.assertEqual(phases["windowed run"][3:], [
            "--windowed", "--resolution", "1280x720", "--fixed-fps", "60", "--always-on-top",
            "--script", "res://legacy.gd", "--", "legacy-arg",
        ])

    def test_fixed_rate_window_uses_only_the_explicit_resolution(self):
        status, phases, _ = self.invoke(
            ["--engine-arg=--resolution", "--engine-arg=1920x1080"], ["res://journey.gd"],
        )
        self.assertEqual(status, 0)
        self.assertEqual(phases["windowed run"][3:], [
            "--windowed", "--fixed-fps", "60", "--always-on-top", "--resolution", "1920x1080",
            "--script", "res://journey.gd", "--",
        ])

    def test_clean_completed_capture_succeeds(self):
        status, _, _ = self.invoke([], ["res://legacy.gd"], window_output=COMPLETED_LOG)
        self.assertEqual(status, 0)

    def test_shutdown_leaks_fail_completed_capture(self):
        for diagnostic in (
            "ERROR: 1 resource still in use at exit (run with --verbose for details).",
            "ERROR: 2 RID allocations of type 'Texture' were leaked at exit.",
            'WARNING: 2 RIDs of type "Pipeline" were leaked.',
        ):
            with self.subTest(diagnostic=diagnostic):
                status, _, log = self.invoke(
                    [], ["res://legacy.gd"], window_output=COMPLETED_LOG + diagnostic + "\n",
                )
                self.assertEqual(status, 1)
                self.assertIn(f"CAPTURE FAILED: windowed run: {diagnostic}", log)


if __name__ == "__main__":
    unittest.main()
