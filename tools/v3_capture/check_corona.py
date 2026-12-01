"""Check the corona and cloud edges in the native seed-77 totality frames."""

from pathlib import Path
from statistics import median
import sys

from PIL import Image, ImageFilter, ImageStat


def load_luma(frames, state):
    with Image.open(frames / f"cloud_totality_{state}.png") as image:
        return image.convert("L")


def disc_contrast(luma):
    centre = ImageStat.Stat(luma.crop((1210, 165, 1246, 201))).mean[0]
    nearby_sky = ImageStat.Stat(luma.crop((1150, 50, 1242, 74))).mean[0]
    return abs(nearby_sky - centre)


def axis_jump(luma, clear_sky, centre):
    # Look for a coherent jump along an 80-pixel span. Skip the lunar limb
    # and sample only between rays identified in the clear frame.
    pixels = luma.tobytes()
    clear_pixels = clear_sky.tobytes()
    width, height = luma.size
    cx, cy = centre
    peak = 0.0
    for y in range(0, height - 79, 20):
        dy = cy - max(y, min(cy, y + 79))
        for x in range(width - 8):
            dx = min(abs(x - cx), abs(x + 8 - cx))
            if dx * dx + dy * dy < 70 ** 2:
                continue
            jumps = [
                pixels[i + 8] - pixels[i]
                for i in range(x + y * width, x + (y + 80) * width, width)
                if max(clear_pixels[i], clear_pixels[i + 8]) <= 117
            ]
            if len(jumps) >= 40:
                peak = max(peak, abs(median(jumps)))
    return peak


frames = Path(sys.argv[1])
clear = load_luma(frames, "clear")
thick = load_luma(frames, "thick")

# The entire visible corona fits in this sky crop, between the caption
# and the foreground. Include the fainter ends of the rays in the mask.
bounds = (900, 0, 1560, 350)
clear_sun = clear.crop(bounds)
bright_cutoff = 135
mask = clear_sun.point(lambda value: 255 if value >= bright_cutoff else 0)
clear_bright = mask.histogram()[255]
thick_bright = sum(thick.crop(bounds).histogram(mask)[bright_cutoff:])
share = thick_bright / clear_bright
print(f"Thick-cloud bright corona pixels: {thick_bright}/{clear_bright} ({share:.1%})")
clear_contrast, thick_contrast = disc_contrast(clear), disc_contrast(thick)
contrast_share = thick_contrast / clear_contrast
print(f"Thick-cloud lunar disc contrast: {thick_contrast:.1f}/{clear_contrast:.1f} ({contrast_share:.1%})")

failed = share > 0.25 or contrast_share > 0.25
clear_sky = clear_sun.filter(ImageFilter.MaxFilter(7))
transpose = Image.Transpose.TRANSPOSE
for state in ("thin", "thick"):
    luma = thick if state == "thick" else load_luma(frames, state)
    sky = luma.crop(bounds).filter(ImageFilter.GaussianBlur(2))
    vertical = axis_jump(sky, clear_sky, (328, 184))
    horizontal = axis_jump(sky.transpose(transpose), clear_sky.transpose(transpose), (184, 328))
    print(f"{state.capitalize()}-cloud axis luminance jumps (vertical/horizontal): {vertical:.1f}/{horizontal:.1f}")
    failed |= max(vertical, horizontal) > 12.0

sys.exit(1 if failed else 0)
