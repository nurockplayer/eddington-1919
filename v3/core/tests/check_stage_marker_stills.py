"""Check S3 on the tall stage stills. Arguments: v52 reference and capture directories."""

from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageFilter, ImageStat


def quartile_cut(histogram, high):
    count = sum(histogram) / 4
    levels = range(255, -1, -1) if high else range(256)
    for level in levels:
        count -= histogram[level]
        if count <= 0:
            return level


def main():
    reference, capture = map(Path, sys.argv[1:])
    passed = True
    for label, filename in (
        ("Eyepiece", "arm_length.png"),
        ("Hour circle", "arm_length_01_hour_circle_focus.png"),
    ):
        baseline = Image.open(reference / filename).convert("RGB")
        still = Image.open(capture / filename).convert("RGB")
        # Use the flat v52 face in the same framing and trim its edge pixels.
        mask = Image.new("L", baseline.size, 255)
        for channel, face_value in zip(baseline.split(), baseline.getpixel((960, 540))):
            mask = ImageChops.multiply(mask, channel.point(lambda level: 255 * (level == face_value)))
        mask = mask.filter(ImageFilter.MinFilter(5))
        red, green, blue = still.split()
        brightness = ImageChops.lighter(ImageChops.lighter(red, green), blue)
        histogram = brightness.histogram(mask=mask)
        high_cut, low_cut = (quartile_cut(histogram, high) for high in (True, False))
        above = ImageChops.multiply(mask, brightness.point(lambda level: 255 * (level > high_cut)))
        cutoff = ImageChops.multiply(mask, brightness.point(lambda level: 255 * (level == high_cut)))
        low = ImageChops.multiply(mask, brightness.point(lambda level: 255 * (level <= low_cut)))
        # Include only enough of the cutoff bin to fill the brightest quarter.
        quarter = sum(histogram) / 4
        high_mean = high_cut + sum(
            (level - high_cut) * histogram[level] for level in range(high_cut + 1, 256)
        ) / quarter
        low_mean = ImageStat.Stat(brightness, low).mean[0]
        cutoff_weight = (quarter - sum(histogram[high_cut + 1:])) / histogram[high_cut]
        above_red, _, above_blue = ImageStat.Stat(still, above).sum
        cutoff_red, _, cutoff_blue = ImageStat.Stat(still, cutoff).sum
        warmth = (above_red - above_blue + cutoff_weight * (cutoff_red - cutoff_blue)) / quarter
        falloff = high_mean - low_mean
        face_passed = 150 <= high_mean <= 215 and warmth >= 20 and falloff >= 30
        print(f"{'PASS' if face_passed else 'FAIL'} · {label} ({filename}): "
              f"brightest quarter {high_mean:.1f} (150–215), R − B {warmth:.1f} (≥20), "
              f"falloff {falloff:.1f} (≥30)")
        passed &= face_passed
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
