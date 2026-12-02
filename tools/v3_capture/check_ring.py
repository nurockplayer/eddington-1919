"""Check the returning limb in the native seed-77 cloud frames."""

from math import cos, dist, radians, sin
from pathlib import Path
from statistics import median
import sys

from PIL import Image, ImageDraw


# The contact camera moves during this replay. These are the lunar centres
# in its three native frames, with radius 0.052 * 1080 pixels.
centres = {"c3": (1240.4, 183.6), "c3p05": (1239.0, 183.6), "c3p1": (1236.3, 183.6)}
expected = {"c3": (5, 8), "c3p05": (7, 11), "c3p1": (10, 14)}
diameters = {"clear": [], "thin": []}
halos = {"clear": [], "thin": []}
spikes = {"clear": [], "thin": []}
peaks = {"clear": [], "thin": []}
profile_box = (1140, 24, 1460, 344)
radius = 56.16
bright = 135


def save_native_grid(frames):
    # Each cell is a 440×320 native crop. Keep a common screen-space origin.
    grid = Image.new("RGB", (1760, 960))
    for row, cloud in enumerate(("clear", "thin", "thick")):
        for column, phase in enumerate(("totality", *centres)):
            with Image.open(frames / f"cloud_{phase}_{cloud}.png") as frame:
                grid.paste(frame.crop((1020, 24, 1460, 344)), (440 * column, 320 * row))
    grid.save(frames / "cloud-sun-grid-native.png")


frames = Path(sys.argv[1])
save_native_grid(frames)
failed = False
for frame_path in (frames / f"cloud_{phase}_{cloud}.png"
                   for phase in centres for cloud in ("clear", "thin", "thick")):
    phase, cloud = frame_path.stem.split("_")[1:]
    cx, cy = centres[phase]
    with Image.open(frame_path) as frame:
        luma = frame.convert("L")
    interior = sum(
        luma.getpixel((x, y)) >= bright
        for y in range(int(cy - radius), int(cy + radius) + 1)
        for x in range(int(cx - radius), int(cx + radius) + 1)
        if dist((x + 0.5, y + 0.5), (cx, cy)) <= radius - 1
    )
    with Image.open(frame_path.with_name(f"bead-light_{phase}_{cloud}.png")) as frame:
        profile, corona, halo = frame.convert("RGB").split()
    px, py = profile_box[:2]
    # Sample the lunar limb itself, above the foreground in the bottom rows.
    bx, by = round(cx + radius + 4) - px, round(cy - 4) - py
    bead = profile.crop((bx - 14, by - 14, bx + 15, by + 15))
    peak = bead.getextrema()[1]
    failed |= interior > 0
    if cloud == "thick":
        print(f"{phase} {cloud}: {interior} bright disc pixels, core hidden (bead light peak {peak})")
        failed |= peak != 0
        continue

    # Measure only the half-maximum pixels connected to the bead's peak.
    # The nearest qualifying pixel's outer-edge distance is rounded to the nearest pixel.
    core = profile.point(lambda value: 255 if value >= peak / 2 else 0)
    row, column = divmod(bead.tobytes().index(peak), bead.width)
    column += bx - 14
    row += by - 14
    ImageDraw.floodfill(core, (column, row), 127)
    core = core.point(lambda value: 255 if value == 127 else 0)
    left, top, right, bottom = core.getbbox()
    diameter = bottom - top
    gap = round(max(0.0, min(
        dist((px + x + 0.5, py + y + 0.5), (cx, cy)) - radius - 0.5
        for y in range(top, bottom)
        for x in range(left, right)
        if core.getpixel((x, y))
    )))
    visible = luma.crop(profile_box)
    visible_peak = max(visible.getpixel((x, y)) for y in range(top, bottom)
                       for x in range(left, right) if core.getpixel((x, y)))
    # The corona channel retains the local dimming and excludes the stars and bead.
    # Ignore the lunar rim and narrow returning crescent.
    sky_pixels = [
        ((x, y), dist((column, row), (x, y)))
        for y in range(profile.height) for x in range(profile.width)
        if dist((column, row), (x, y)) <= 150
        and dist((px + x + 0.5, py + y + 0.5), (cx, cy)) > radius + 2
    ]
    corona_peak = max(corona.getpixel(pixel) for pixel, _ in sky_pixels)

    # Use the outward half of the halo. The lunar disc clips its inner side.
    directions = [(cos(radians(a)), sin(radians(a))) for a in range(-70, 71, 10)]
    levels = {
        r: median(halo.getpixel((round(column + r * dx), round(row + r * dy)))
                  for dx, dy in directions)
        for r in range(12, 151)
    }
    halo_radius = max((r for r, level in levels.items() if level > corona_peak), default=0)
    # Count a spike where the composite still rises by 12 levels above the halo.
    spike = round(max((d for pixel, d in sky_pixels if d > diameter
                       and visible.getpixel(pixel) >= max(corona_peak + 1, halo.getpixel(pixel) + 12)), default=0))
    print(f"{phase} {cloud}: {interior} bright disc pixels, core diameter {diameter} px, "
          f"limb gap {gap} px, core peak {visible_peak}, halo at 12 px {levels[12]}, "
          f"halo radius {halo_radius} px, longest spike {spike} px, nearby corona peak {corona_peak}")
    diameters[cloud].append(diameter)
    halos[cloud].append(halo_radius)
    spikes[cloud].append(spike)
    peaks[cloud].append(visible_peak)
    low, high = expected[phase]
    failed |= not low <= diameter <= high or gap != 0
    failed |= visible_peak <= corona_peak or levels[12] <= corona_peak or not 30 <= spike <= 80
    if cloud == "clear":
        failed |= visible_peak < 250 or (phase == "c3p05" and not 40 <= halo_radius <= 60)

for name, widths in (("core", diameters), ("halo", halos), ("spikes", spikes)):
    for cloud, (early, middle, late) in widths.items():
        if not early < middle < late:
            print(f"{cloud} {name} did not grow across C3: {early}, {middle}, {late} px")
            failed = True

for phase, clear_halo, thin_halo, clear_peak, thin_peak in zip(
    centres, halos["clear"], halos["thin"], peaks["clear"], peaks["thin"]
):
    if thin_halo <= clear_halo or thin_peak >= clear_peak:
        print(f"{phase}: thin cloud should widen the halo and lower the core peak")
        failed = True

sys.exit(int(failed))
