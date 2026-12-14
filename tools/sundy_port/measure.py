"""Measure the native Sundy contact stills and compare consecutive camera frames."""
import csv
from math import dist
from pathlib import Path
import subprocess
import sys

from PIL import Image, ImageDraw


def measure_still(attempt, tag, name, row):
    moon = (row["moon_x"], row["moon_y"])
    radius = row["radius"]
    cx, cy = moon
    axis = (2.15, -0.15)
    length = dist((0, 0), axis)
    core = (cx + axis[0] / length * (radius + 3), cy + axis[1] / length * (radius + 3))
    with Image.open(attempt / f"{tag}-{name}.png") as image:
        luma = image.convert("L")

    def points(centre, reach):
        x, y = centre
        for py in range(max(0, int(y - reach)), min(luma.height, int(y + reach + 1))):
            for px in range(int(x - reach), int(x + reach + 1)):
                yield px, py

    def distance(point, centre):
        x, y = point
        return dist((x + 0.5, y + 0.5), centre)

    interior = sum(luma.getpixel(p) >= 135 for p in points(moon, radius)
                   if distance(p, moon) <= radius - 1)
    near = [p for p in points(core, 10) if distance(p, moon) > radius - 0.5]
    if tag == "41-gaps":
        # Isolate the bead from the ordinary returning crescent inside the
        # solar disc. Its antialiased edge can cross the luminance threshold.
        sun = (row["sun_x"], row["sun_y"])
        near = [p for p in near if distance(p, sun) >= radius + 1]
    spot = max(near, key=luma.getpixel)
    peak = luma.getpixel(spot)
    # Exclude the halo and rays on the returning side. Use the nearby upper
    # and lower corona outside the bright rim and the returning crescent.
    corona = max(luma.getpixel(p) for p in points(moon, radius + 95)
                 if radius + 4 <= distance(p, moon) <= radius + 95 and p[0] < cx + 24)
    gap = None
    if peak > corona:
        threshold = (peak + corona) / 2
        mask = luma.point(lambda level: 255 if level >= threshold else 0)
        ImageDraw.floodfill(mask, spot, 127)
        gap = round(max(0, min(distance(p, moon) - radius - 0.5
                               for p in near if mask.getpixel(p) == 127)))
    return peak, corona, gap, interior


def measure_clip(path, c3_frame):
    width, height = 128, 72
    worst, blank, cloud_edge, frames = 0.0, 0, 0.0, 0
    previous = None
    with subprocess.Popen(
        ["ffmpeg", "-v", "error", "-threads", "2", "-i", str(path),
         "-filter_threads", "1", "-vf", "scale=128:72:flags=area,format=gray",
         "-f", "rawvideo", "-"],
        stdout=subprocess.PIPE,
    ) as stream:
        while current := stream.stdout.read(width * height):
            assert len(current) == width * height, path
            blank += max(current) - min(current) < 4
            if previous is not None and c3_frame - 60 <= frames <= c3_frame + 600:
                worst = max(worst, sum(abs(a - b) for a, b in zip(current, previous)) / len(current))
            if c3_frame <= frames <= c3_frame + 60:
                # Compare 15-pixel wide luminance cells along rows in the sky
                # above/left of the corona, removing the hatch-scale texture.
                rows = [current[i * width + 50:i * width + 68] for i in range(2, 17)]
                means = [sum(row) / len(row) for row in rows]
                cloud_edge = max(cloud_edge, max(abs(a - b) for a, b in zip(means, means[1:])))
            previous = current
            frames += 1
        assert stream.wait() == 0, path
    return frames, blank, worst, cloud_edge


def main(attempt):
    print("| Seed / trace | Largest mid-layer move / all frames (px) | Lock mid-layer / sun / radius step (px) | Reactions at +1 s |")
    print("| --- | ---: | ---: | ---: |")
    runs = {}
    for path in sorted(attempt.glob("*.csv")):
        with path.open() as file:
            rows = [{k: float(v) for k, v in r.items()} for r in csv.DictReader(file)]
        by_contact = {int(r["c3"]): r for r in rows}

        def step(a, b, x, y):
            return dist((a[x], a[y]), (b[x], b[y]))

        before, lock = by_contact[-1], by_contact[0]
        pan = max(step(a, b, "camera_x", "camera_y") for a, b in zip(rows, rows[1:]))
        lock_pan = step(before, lock, "camera_x", "camera_y")
        lock_sun = step(before, lock, "sun_x", "sun_y")
        lock_radius = abs(lock["radius"] - before["radius"])
        print(f"| {path.stem} | {pan:.3f} | {lock_pan:.3f} / {lock_sun:.3f} / {lock_radius:.3f} | {by_contact[60]['reacted']:.0f} |")
        assert max(lock_pan, lock_sun, lock_radius) < 1, f"{path.stem}: lock jumps by a native pixel"
        runs[path.stem] = by_contact
    print("\n| Seed / trace | Decoded frames | Blank frames | Peak consecutive mean luma change near C3 | Peak adjacent sky-row luma change |")
    print("| --- | ---: | ---: | ---: | ---: |")
    failures = []
    for tag, first, expected, *_ in map(str.split, (attempt / "movie-ranges").read_text().splitlines()):
        frames, blank, temporal, edge = measure_clip(attempt / f"{tag}.mp4", int(runs[tag][0]["frame"]))
        print(f"| {tag} | {frames} | {blank} | {temporal:.2f} | {edge:.2f} |")
        if blank or frames != int(expected):
            failures.append(f"{tag}: blank or missing clip frames")
    print("\n| Seed / trace | Time after C3 | Bead-region peak | Nearby corona peak | Limb gap (px) | Bright disc pixels |")
    print("| --- | ---: | ---: | ---: | ---: | ---: |")
    for tag, rows in runs.items():
        for offset, name in [(15, "c3+0.25"), (30, "c3+0.5"), (60, "c3+1")]:
            peak, corona, gap, interior = measure_still(attempt, tag, name, rows[offset])
            print(f"| {tag} | {offset / 60:g} s | {peak} | {corona} | {gap if gap is not None else '—'} | {interior} |")
            if tag.startswith("41-"):
                if peak >= 135 or rows[60]["reacted"] != 3:
                    failures.append(f"{tag} {name}: bright bead or missing reaction under thick cloud")
            elif gap != 0 or peak <= corona:
                failures.append(f"{tag} {name}: bead fails contrast or limb contact")
            if interior:
                failures.append(f"{tag} {name}: bright disc pixels")
    if failures:
        print("\n" + "\n".join(f"- {failure}" for failure in failures))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1])))
