import io
import json
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from tools import measure_frame_a


class FrameAMeasurementTest(unittest.TestCase):
    def test_new_opening_capture_keeps_ledger_color_and_mean_brightness_gate(self):
        page = [[10, 10], [50, 10], [50, 50], [10, 50]]
        regions = dict.fromkeys((
            "plate_field", "ledger_page", "lit_wood", "falloff_wood", "lamp_enamel",
            "lamp_arm", "lamp_stem", "lamp_foot", "left_page", "right_page",
            "drum", "lever", "box_front",
        ), page)
        data = {
            "regions": regions, "lamp_pool_edge": [[10, 30], [50, 30]],
            "machine": [10, 10, 50, 50], "shade": [10, 10, 50, 50], "pitch": 31,
            "dust": 0, "lamp_left_rear": True, "plate_at_rest": True,
            "stage_empty": True, "plate_box": [10, 10, 30, 50],
        }
        for color, expected in (((151, 156, 170), False), ((150, 138, 120), False),
                                ((171, 157, 140), True)):
            with self.subTest(color=color), patch.object(measure_frame_a, "opening_stage_rows", return_value=[]):
                image = Image.new("RGB", (64, 64), color)
                self.assertTrue(measure_frame_a.ledger_row(image, regions, "A", None)[1])
                rows = measure_frame_a.opening_rows(image, data, None)
                outcomes = {label: passed for label, passed, _ in rows}
                self.assertIn("Ledger pages", outcomes)
                self.assertEqual(outcomes["Ledger pages"], expected)

    def test_broad_peak_rejects_a_bright_patch_hidden_by_the_surface_median(self):
        gray = Image.new("L", (200, 200), 140)
        draw = ImageDraw.Draw(gray)
        draw.rectangle((35, 10, 64, 39), fill=174)
        draw.rectangle((75, 10, 79, 39), fill=255)
        ledger = measure_frame_a.polygon_mask(gray.size, [[10, 5], [95, 5], [95, 45], [10, 45]])
        self.assertEqual(measure_frame_a.broad_peak(gray, ledger, 400), 174)

    def test_broad_surface_values_ignore_small_regions_and_reflection_peaks(self):
        gray = Image.new("L", (100, 100))
        draw = ImageDraw.Draw(gray)
        draw.rectangle((0, 0, 9, 10), fill=180)
        draw.line((0, 0, 9, 0), fill=255)
        draw.rectangle((20, 0, 29, 9), fill=250)
        regions = {
            "ledger": [[0, 0], [9, 0], [9, 10], [0, 10]],
            "silver stripe": [[20, 0], [29, 0], [29, 9], [20, 9]],
        }
        self.assertEqual(measure_frame_a.broad_surface_values(gray, regions), {"ledger": 180})

    def test_drum_liner_excludes_antialiased_rim_pixels(self):
        image = Image.new("RGB", (100, 100), (170, 170, 170))
        image.putpixel((19, 20), (236, 236, 236))
        seated = {
            "plate_top": [[20, 45], [60, 45], [60, 65], [20, 65]],
            "objective": [[5, 40], [10, 40], [10, 50], [5, 50]],
            "opal_margin": [[20, 66], [60, 66], [60, 70], [20, 70]],
            "light_box": [[18, 43], [62, 43], [62, 71], [18, 71]],
            "drum": [0, 35, 70, 75],
            "liner": [[10, 5], [50, 5], [50, 30], [10, 30]],
            "bulb": [40, 15],
            "bulb_diameter": 4,
            "rolled_rim": [[[20, 20], [30, 20], [30, 22]]],
        }
        with patch.object(measure_frame_a, "lit_plate_rows", return_value=[]):
            rows = measure_frame_a.seated_stage_rows(image, seated)
        self.assertIn(("B · Liner", True, "peak 170 beyond one bulb diameter (4 px)"), rows)

    def test_drum_light_hierarchy_rejects_cool_pixels_outside_the_drum_and_plate(self):
        image = Image.new("RGB", (100, 100), (170, 170, 170))
        ImageDraw.Draw(image).rectangle((20, 45, 60, 65), fill=(195, 200, 205))
        seated = {
            "plate_top": [[20, 45], [60, 45], [60, 65], [20, 65]],
            "objective": [[5, 40], [10, 40], [10, 50], [5, 50]],
            "opal_margin": [[20, 66], [60, 66], [60, 70], [20, 70]],
            "light_box": [[18, 43], [62, 43], [62, 71], [18, 71]],
            "drum": [10, 75, 70, 95],
            "liner": [[10, 5], [50, 5], [50, 30], [10, 30]],
            "bulb": [40, 15],
            "bulb_diameter": 4,
            "rolled_rim": [],
            "broad_surfaces": {"comparator drum": [[10, 75], [70, 75], [70, 95], [10, 95]]},
            "light_sources": {"lamp": [1, 0.8, 0.6]},
        }
        image.putpixel((20, 80), (180, 190, 255))
        with patch.object(measure_frame_a, "lit_plate_rows", return_value=[]):
            rows = measure_frame_a.seated_stage_rows(image, seated)
            self.assertTrue(next(passed for label, passed, _ in rows if label == "B · Light hierarchy"))
            image.putpixel((80, 30), (180, 190, 255))
            rows = measure_frame_a.seated_stage_rows(image, seated)
            self.assertFalse(next(passed for label, passed, _ in rows if label == "B · Light hierarchy"))

    def test_default_command_measures_boxed_plate_without_tray(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "bench-wide.png"
            image = Image.new("RGB", (1920, 1080))
            draw = ImageDraw.Draw(image)
            draw.rectangle((10, 10, 169, 169), fill=(167, 143, 106))
            draw.rectangle((10, 130, 169, 169), fill=(123, 99, 62))
            draw.ellipse((50, 40, 80, 65), fill=(175, 151, 114))
            draw.rectangle((180, 10, 339, 169), fill=(135, 112, 90))
            draw.ellipse((239, 69, 280, 110), fill=(30, 20, 10))
            draw.rectangle((350, 10, 509, 169), fill=(185, 175, 150))
            image.save(path)
            data = {
                "size": [1920, 1080],
                "regions": {
                    "stage": [[10, 10], [170, 10], [170, 170], [10, 170]],
                    "plate_top": [[180, 10], [340, 10], [340, 170], [180, 170]],
                    "plate_near_edge": [[180, 168], [340, 168], [340, 170], [180, 170]],
                    "ledger_page": [[350, 10], [509, 10], [509, 169], [350, 169]],
                },
                "stage_empty": True,
                "box_wall_cm": 2.4,
                "lid_degrees": 105,
                "oxford_edge": [10, 200, 100, 210],
                "oxford_label": [20, 220, 60, 230],
                "bench_occluders": [],
                "other_regions": {},
                "lamp_pool_edge": [[360, 50], [550, 50]],
                "opal_back_edge": [[180, 40], [339, 40]],
                "machine": [560, 10, 1360, 400],
                "shade": [350, 10, 509, 169],
                "plate_box": [170, 10, 350, 600],
                "plate_at_rest": False,
                "dust": 0,
                "lamp_left_rear": True,
                "pitch": 10,
            }
            regions = data["regions"]
            regions["plate_field"] = regions["plate_top"]
            for name in ("bench_top", "lit_wood", "falloff_wood", "opal_margin", "moon", "left_page",
                         "right_page", "lamp_enamel", "lamp_arm", "lamp_stem", "lamp_foot", "drum", "lever"):
                regions[name] = regions["ledger_page"]
            sidecar = path.with_suffix(".regions.json")
            sidecar.write_text(json.dumps(data))
            output = io.StringIO()
            with patch("sys.argv", ["measure_frame_a.py", str(path)]), redirect_stdout(output):
                self.assertEqual(measure_frame_a.main(), 1)
                self.assertNotIn("| Opal margin |", output.getvalue())
                self.assertNotIn("| Plate field |", output.getvalue())
                self.assertIn("| Staging | FAIL |", output.getvalue())
                self.assertIn("| Plate at rest | FAIL |", output.getvalue())
                self.assertIn("| A · Dark stage | PASS |", output.getvalue())
                self.assertIn("| A · Warm lighting | PASS |", output.getvalue())
                self.assertIn("| A · Boxed negative | PASS |", output.getvalue())
                self.assertIn("| A · Box | PASS |", output.getvalue())
                self.assertIn("| A · Oxford carrier | VISUAL |", output.getvalue())
                self.assertNotIn("Empty tray", output.getvalue())

                regions["stage_edge"] = regions["stage"]
                sidecar.write_text(json.dumps(data))
                self.assertEqual(measure_frame_a.main(), 1)
                self.assertIn("| A · Stage reflection and glass edge | FAIL | missing bench-stage-diffuse.png |",
                              output.getvalue())
                del regions["stage_edge"]

                del data["regions"]["stage"]
                sidecar.write_text(json.dumps(data))
                with self.assertRaisesRegex(KeyError, "stage"):
                    measure_frame_a.main()

            regions["stage"] = [[10, 10], [170, 10], [170, 170], [10, 170]]
            for name, bounds, fill in (
                ("no stage reflection", (50, 40, 80, 65), (167, 143, 106)),
                ("stage brighter than ledger", (350, 10, 509, 169), (135, 125, 100)),
            ):
                with self.subTest(name=name):
                    altered = image.copy()
                    ImageDraw.Draw(altered).rectangle(bounds, fill=fill)
                    label, passed, measured = measure_frame_a.opening_stage_rows(altered, data)[0]
                    self.assertEqual(label, "A · Dark stage")
                    self.assertFalse(passed, measured)

    def test_drum_command_measures_seated_plate_and_requires_regions(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "drum-plate.png"
            image = Image.new("RGB", (1920, 1080))
            draw = ImageDraw.Draw(image)
            draw.rectangle((840, 420, 1080, 660), fill=(199, 202, 205))
            draw.rectangle((840, 661, 1080, 677), fill=(236, 236, 236))
            image.save(path)
            data = {
                "size": [1920, 1080],
                "plate_top": [[840, 420], [1080, 420], [1080, 660], [840, 660]],
                "objective": [[770, 420], [820, 420], [820, 470], [770, 470]],
                "opal_margin": [[850, 664], [1070, 664], [1070, 675], [850, 675]],
                "drum": [730, 365, 1130, 720],
                "liner": [[730, 480], [810, 480], [810, 600], [730, 600]],
                "bulb": [770, 540],
                "bulb_diameter": 12,
                "rolled_rim": [],
                "light_box": [[830, 410], [1090, 410], [1090, 680], [830, 680]],
                "shade": [[710, 380], [750, 380], [750, 410], [710, 410]],
            }
            sidecar = path.with_suffix(".regions.json")
            sidecar.write_text(json.dumps(data))
            output = io.StringIO()
            with patch("sys.argv", ["measure_frame_a.py", "--drum", str(path)]), redirect_stdout(output):
                self.assertEqual(measure_frame_a.main(), 1)
                labels = [line.split(" | ")[0][2:] for line in output.getvalue().splitlines()[2:]]
                self.assertEqual(labels, [
                    "B · Framing", "B · Lit negative", "B · Light hierarchy", "B · Liner",
                    "Opal margin", "Plate field", "Moon disc", "Corona", "Plate field variation",
                    "Plate rebate", "Glass edge", "Plate reflection", "Plate glow",
                    "Plate value order and contrast",
                ])
                self.assertIn("| B · Light hierarchy | FAIL | broad_surfaces unavailable |", output.getvalue())

                data["broad_surfaces"] = {"comparator drum": [[0, 0], [300, 0], [300, 200], [0, 200]]}
                sidecar.write_text(json.dumps(data))
                self.assertEqual(measure_frame_a.main(), 1)
                self.assertIn("| Plate value order and contrast | FAIL | missing drum-surfaces.png |",
                              output.getvalue())

                del data["opal_margin"]
                sidecar.write_text(json.dumps(data))
                with self.assertRaisesRegex(KeyError, "opal_margin"):
                    measure_frame_a.main()


if __name__ == "__main__":
    unittest.main()
