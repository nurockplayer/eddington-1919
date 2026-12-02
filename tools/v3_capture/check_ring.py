"""Check the returning limb in the native seed-77 cloud frames."""

from math import dist
from pathlib import Path
import sys

from PIL import Image, ImageDraw


# The contact camera moves during this replay. These are the lunar centres
# in its three native frames, with radius 0.052 * 1080 pixels.
centres = {"c3": (1240.4, 183.6), "c3p05": (1239.0, 183.6), "c3p1": (1236.3, 183.6)}
expected = {"c3": (5, 8), "c3p05": (7, 11), "c3p1": (10, 14)}
diameters = {"clear": [], "thin": []}
profile_origin = (1254, 140)
radius = 56.16
bright = 135
failed = False
for filename in sys.argv[1:]:
    frame_path = Path(filename)
    phase, cloud = frame_path.stem.split("_")[1:]
    cx, cy = centres[phase]
    with Image.open(filename) as frame:
        luma = frame.convert("L")
    interior = sum(
        luma.getpixel((x, y)) >= bright
        for y in range(int(cy - radius), int(cy + radius) + 1)
        for x in range(int(cx - radius), int(cx + radius) + 1)
        if dist((x + 0.5, y + 0.5), (cx, cy)) <= radius - 1
    )
    with Image.open(frame_path.with_name(f"bead-light_{phase}_{cloud}.png")) as frame:
        profile = frame.convert("L")
    peak = profile.getextrema()[1]
    failed |= interior > 0
    if cloud == "thick":
        print(f"{phase} {cloud}: {interior} bright disc pixels, core hidden (bead light peak {peak})")
        failed |= peak >= bright
        continue

    # Measure only the half-maximum pixels connected to the bead's peak.
    # The emerging crescent can light separate pixels at the limb at C3+1.
    # The nearest qualifying pixel's outer-edge distance is rounded to the nearest pixel.
    core = profile.point(lambda value: 255 if value >= peak / 2 else 0)
    row, column = divmod(profile.tobytes().index(peak), profile.width)
    ImageDraw.floodfill(core, (column, row), 127)
    core = core.point(lambda value: 255 if value == 127 else 0)
    left, top, right, bottom = core.getbbox()
    diameter = bottom - top
    px, py = profile_origin
    gap = round(max(0.0, min(
        dist((px + x + 0.5, py + y + 0.5), (cx, cy)) - radius - 0.5
        for y in range(top, bottom)
        for x in range(left, right)
        if core.getpixel((x, y))
    )))
    visible_peak = max(luma.getpixel((px + x, py + y)) for y in range(top, bottom)
                       for x in range(left, right) if core.getpixel((x, y)))
    print(f"{phase} {cloud}: {interior} bright disc pixels, core diameter {diameter} px, "
          f"limb gap {gap} px, bead light peak {peak}, composited core peak {visible_peak}")
    diameters[cloud].append(diameter)
    low, high = expected[phase]
    failed |= not low <= diameter <= high or gap != 0 or visible_peak < bright

for cloud, (early, middle, late) in diameters.items():
    if not early < middle < late:
        print(f"{cloud} core did not grow across C3: {early}, {middle}, {late} px")
        failed = True

sys.exit(int(failed))
