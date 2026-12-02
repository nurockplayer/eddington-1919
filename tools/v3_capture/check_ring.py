"""Check the returning limb in the native seed-77 cloud frames."""

from math import dist
from pathlib import Path
import sys

from PIL import Image


# The contact camera moves during this replay. These are the lunar centres
# in its three native frames, with radius 0.052 * 1080 pixels.
centres = {"c3": (1240.4, 183.6), "c3p05": (1239.0, 183.6), "c3p1": (1236.3, 183.6)}
radius = 56.16
bright = 135
failed = False
for filename in sys.argv[1:]:
    phase, cloud = Path(filename).stem.split("_")[1:]
    cx, cy = centres[phase]
    with Image.open(filename) as frame:
        luma = frame.convert("L")
    interior = sum(
        luma.getpixel((x, y)) >= bright
        for y in range(int(cy - radius), int(cy + radius) + 1)
        for x in range(int(cx - radius), int(cx + radius) + 1)
        if dist((x + 0.5, y + 0.5), (cx, cy)) <= radius - 1
    )
    # Sample the bead core beyond the lunar limb and outside the thin corona rim.
    bead = luma.crop((round(cx + radius + 7), 175, round(cx + radius + 17), 185))
    bead_bright = sum(bead.histogram()[bright:])
    print(f"{phase} {cloud}: {interior} bright disc pixels, {bead_bright} bright bead pixels outside the limb")
    failed |= interior > 0 or (bead_bright > 0 if cloud == "thick" else bead_bright < 10)

sys.exit(int(failed))
