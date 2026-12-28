import unittest
import json
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

from measure_case import brass_levels


class BrassWindowTests(unittest.TestCase):
    def test_empty_sample_window_is_named_without_losing_other_measures(self):
        image = Image.new("RGB", (8, 8), (180, 180, 180))
        pixels = [(x, y) for y in range(1, 7) for x in range(1, 7)]
        base, peak, clipped, lobes, empty = brass_levels(
            image, pixels, [[(3, 3)], [(30, 30)]]
        )
        self.assertEqual((base, peak, clipped), (180, 180, 0))
        self.assertIsNone(lobes)
        self.assertEqual(empty, ["side strip 2"])

    def test_script_reports_empty_window_and_strict_mode(self):
        with tempfile.TemporaryDirectory() as temp:
            attempt = Path(temp) / "attempt"
            review = Path(temp) / "review"
            attempt.mkdir()
            image = Image.new("RGB", (40, 40))
            mask = Image.new("RGB", (40, 40))

            def paint_part(part, points):
                color = (64 * (part % 4), 64 * ((part // 4) % 4), 64 * (part // 16))
                for point in points:
                    mask.putpixel(point, color)

            plates = []
            for i in range(6):
                x, y = 2 + i * 6, 5
                points = [(px, py) for px in range(x, x + 4) for py in range(y, y + 4)]
                paint_part(i + 1, points)
                for px, py in points:
                    image.putpixel((px, py), (180, 180, 180))
                plates.append({"name": f"Plate {i + 1}", "outline": points, "labels": [],
                               "strips": [[(x + 1, y + 1)], [(100, 100) if i == 0 else (x + 2, y + 2)]]})
            paint_part(7, [(1, 1), (2, 1)])
            for part in range(15, 23):
                paint_part(part, [(2 + part % 6, 20), (3 + part % 6, 20)])
            paint_part(23, [(2, 25), (3, 26), (4, 25)])
            paint_part(24, [(8, 25), (9, 26), (10, 25)])
            image.save(attempt / "settings-case-test.png")
            mask.save(attempt / "mask-test.png")
            geometry = {"settings-case-test.png": {
                "pitch": 50, "label_order": [], "plates": plates,
                "levers": [[[2, 25], [4, 25]], [[8, 25], [10, 25]]],
            }}
            (attempt / "geometry.json").write_text(json.dumps(geometry), encoding="utf-8")
            (attempt / "index.md").write_text("synthetic", encoding="utf-8")
            script = Path(__file__).with_name("measure_case.py")

            def run(*args):
                return subprocess.run([sys.executable, str(script), *args, str(attempt), str(review)],
                                      capture_output=True, text=True)

            normal = run()
            self.assertEqual(normal.returncode, 0, normal.stderr)
            report = (attempt / "measures.md").read_text(encoding="utf-8")
            self.assertIn(
                "| Plate 1 reflection / pixels at 255 | 1 band / 0 px | "
                "Unmeasurable — side strip 2 window is empty / 0 |",
                report,
            )
            self.assertIn("Plate 2 brass base / peak", report)
            strict = run("--strict")
            self.assertEqual(strict.returncode, 1)


if __name__ == "__main__":
    unittest.main()
