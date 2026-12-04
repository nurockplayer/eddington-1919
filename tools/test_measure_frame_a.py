import io
import json
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

from PIL import Image, ImageDraw

import measure_frame_a


class FrameAMeasurementTest(unittest.TestCase):
    def test_default_command_measures_boxed_plate_without_tray(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "bench-wide.png"
            image = Image.new("RGB", (1920, 1080))
            draw = ImageDraw.Draw(image)
            draw.rectangle((10, 10, 169, 169), fill=(167, 143, 106))
            draw.rectangle((10, 130, 169, 169), fill=(123, 99, 62))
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
                self.assertIn("| Opal margin | FAIL |", output.getvalue())
                self.assertIn("| Plate field | FAIL |", output.getvalue())
                self.assertIn("| Staging | FAIL |", output.getvalue())
                self.assertIn("| Plate at rest | FAIL |", output.getvalue())
                self.assertIn("| A · Dark stage | PASS |", output.getvalue())
                self.assertIn("| A · Warm lighting | PASS |", output.getvalue())
                self.assertIn("| A · Boxed negative | PASS |", output.getvalue())
                self.assertIn("| A · Box | PASS |", output.getvalue())
                self.assertIn("| A · Oxford carrier | VISUAL |", output.getvalue())
                self.assertNotIn("Empty tray", output.getvalue())

                del data["regions"]["stage"]
                sidecar.write_text(json.dumps(data))
                with self.assertRaisesRegex(KeyError, "stage"):
                    measure_frame_a.main()


if __name__ == "__main__":
    unittest.main()
