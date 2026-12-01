"""Check the bright corona pixels in the native seed-77 totality frames."""

from pathlib import Path
import sys

from PIL import Image, ImageStat


def measure(path):
    with Image.open(path) as image:
        # Native T0+3 sky around the Sun, clear of the caption and foreground.
        luma = image.convert("L")
    bright = sum(luma.crop((980, 15, 1520, 330)).histogram()[199:])
    centre = ImageStat.Stat(luma.crop((1210, 165, 1246, 201))).mean[0]
    nearby_sky = ImageStat.Stat(luma.crop((1150, 50, 1242, 74))).mean[0]
    return bright, abs(nearby_sky - centre)


frames = Path(sys.argv[1])
clear, clear_contrast = measure(frames / "cloud_totality_clear.png")
thick, thick_contrast = measure(frames / "cloud_totality_thick.png")
share = thick / clear
print(f"Thick-cloud bright corona pixels: {thick}/{clear} ({share:.1%})")
contrast_share = thick_contrast / clear_contrast
print(f"Thick-cloud lunar disc contrast: {thick_contrast:.1f}/{clear_contrast:.1f} ({contrast_share:.1%})")
sys.exit(1 if share > 0.25 or contrast_share > 0.25 else 0)
