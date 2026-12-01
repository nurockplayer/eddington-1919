"""Check the corona and cloud edges in the native seed-77 totality frames."""

from pathlib import Path
import sys

from PIL import Image, ImageFilter, ImageStat


def load_luma(frames, state):
    with Image.open(frames / f"cloud_totality_{state}.png") as image:
        return image.convert("L")


def disc_contrast(luma):
    centre = ImageStat.Stat(luma.crop((1210, 165, 1246, 201))).mean[0]
    nearby_sky = ImageStat.Stat(luma.crop((1150, 50, 1242, 74))).mean[0]
    return abs(nearby_sky - centre)


def axis_jump(luma):
    # Compare luminance eight pixels apart along an 80-pixel edge. Blurring
    # removes the engraved hatch and the signed mean rejects individual rays.
    columns = list(luma.tobytes())
    width, height = luma.size
    peak = 0.0
    for y in range(0, height - 79, 20):
        strip = [sum(columns[x + y * width:x + (y + 80) * width:width]) for x in range(width)]
        peak = max(peak, max(abs(a - b) for a, b in zip(strip, strip[8:])) / 80)
    return peak


frames = Path(sys.argv[1])
clear = load_luma(frames, "clear")
thick = load_luma(frames, "thick")

# Bound the full shader corona (5.3 solar radii) in the visible native frame.
# Exclude the opaque caption, which ends at x=884 and never intersects a ray.
bounds = (780, 0, 1680, 635)
clear_sun = clear.copy()
clear_sun.paste(0, (780, 78, 885, 220))
mask = clear_sun.crop(bounds).point(lambda value: 255 if value >= 199 else 0)
clear_bright = mask.histogram()[255]
thick_bright = sum(thick.crop(bounds).histogram(mask)[199:])
share = thick_bright / clear_bright
print(f"Thick-cloud bright corona pixels: {thick_bright}/{clear_bright} ({share:.1%})")
clear_contrast, thick_contrast = disc_contrast(clear), disc_contrast(thick)
contrast_share = thick_contrast / clear_contrast
print(f"Thick-cloud lunar disc contrast: {thick_contrast:.1f}/{clear_contrast:.1f} ({contrast_share:.1%})")

failed = share > 0.25 or contrast_share > 0.25
for state in ("thin", "thick"):
    luma = thick if state == "thick" else load_luma(frames, state)
    sky = luma.crop((900, 0, 1660, 330)).filter(ImageFilter.GaussianBlur(3))
    vertical = axis_jump(sky)
    horizontal = axis_jump(sky.transpose(Image.Transpose.TRANSPOSE))
    print(f"{state.capitalize()}-cloud axis luminance jumps (vertical/horizontal): {vertical:.1f}/{horizontal:.1f}")
    failed |= max(vertical, horizontal) > 8.0

sys.exit(1 if failed else 0)
