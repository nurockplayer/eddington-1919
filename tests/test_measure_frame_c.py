import math
import sys
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from tools.measure_frame_c import SIZE, ocular_rows


class BrassHighlightTest(unittest.TestCase):
    def test_dim_warm_protrusion_exceeds_edge_spread_limit(self):
        center = (960, 540)
        rim = Image.new("RGB", SIZE)
        draw = ImageDraw.Draw(rim)
        draw.ellipse((493, 73, 1427, 1007), fill=(125, 83, 40))
        draw.pieslice((493, 73, 1427, 1007), 168, 192, fill=(170, 125, 62))
        draw.ellipse((520, 100, 1400, 980), fill=(0, 0, 0))
        _, passed, detail = ocular_rows(rim, center, 378)[1]
        self.assertTrue(passed, detail)

        for name, spoke in (("clear", 9), ("lever", 29)):
            with self.subTest(spoke=name):
                image = rim.copy()
                for quarter_degree in range(-8, 9):
                    angle = math.radians(5 * spoke + quarter_degree / 4)
                    for radius in range(467, 480):
                        image.putpixel((round(center[0] + radius * math.cos(angle)),
                                        round(center[1] + radius * math.sin(angle))), (75, 48, 25))
                _, passed, detail = ocular_rows(image, center, 378)[1]
                self.assertFalse(passed, f"Brass highlight PASS: {detail}")


if __name__ == "__main__":
    unittest.main()
