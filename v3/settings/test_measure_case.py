import unittest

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


if __name__ == "__main__":
    unittest.main()
