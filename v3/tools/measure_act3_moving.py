"""Measure displayed frame deltas on a common, pre-#1318 cloud-edge mask."""

import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

FRAMES = 20
SCENES = {"storm": "Storm daylight (Wide)", "c2-minus-10": "C2 −10 s (Contact)"}


def frames(directory, scene, pass_name):
    for index in range(FRAMES):
        with Image.open(directory / f"{scene}-{pass_name}-{index:02d}.png") as frame:
            yield frame.convert("L")


def edge_frame(scene, sky, clear):
    cloud_signal = ImageChops.difference(sky, clear)
    gradient = ImageChops.subtract(cloud_signal.filter(ImageFilter.MaxFilter(3)),
                                   cloud_signal.filter(ImageFilter.MinFilter(3)))
    edges = gradient.point(lambda value: 255 if value >= 3 else 0)
    visible = ImageChops.difference(scene, sky).point(lambda value: 255 if value <= 2 else 0)
    return edges, visible.filter(ImageFilter.MinFilter(3))


def measure(before, main, scene):
    paired = zip(frames(before, scene, "scene"), frames(main, scene, "scene"),
                 frames(before, scene, "sky"), frames(before, scene, "clear"), strict=True)
    previous = None
    totals = [0, 0]
    samples = 0
    for frame, (base, current, sky, clear) in enumerate(paired):
        edges, visible = edge_frame(base, sky, clear)
        if previous is not None:
            prev_base, prev_current, prev_edges, prev_visible = previous
            mask = ImageChops.multiply(ImageChops.lighter(edges, prev_edges),
                                       ImageChops.multiply(visible, prev_visible))
            count = mask.histogram()[255]
            if not count:
                raise ValueError(f"{scene}: cloud-edge mask is empty at frame pair {frame - 1}/{frame}")
            samples += count
            for index, (first, second) in enumerate(((prev_base, base), (prev_current, current))):
                changes = ImageChops.difference(first, second).histogram(mask=mask)
                totals[index] += sum(level * count for level, count in enumerate(changes))
            mask.save(before / f"{scene}-mask-{frame - 1:02d}.png")
        previous = base, current, edges, visible
    return totals[0] / samples, totals[1] / samples, samples


def main(output, before, current, before_sha, main_sha):
    report = [
        "# Act 3 moving cloud check",
        "",
        f"- Pre-#1318 (480×270): `{before_sha}` · [{before.name}]({before.relative_to(output)}/)",
        f"- Main (240×135): `{main_sha}` · [{current.name}]({current.relative_to(output)}/)",
        "- 20 consecutive 1920×1080 frames per take at fixed 60 fps and 10°/s yaw. Eclipse time advances 1/60 s per frame.",
        "- Isolated settings: en, text scale 1.0, reduced motion off. Caption layer hidden for measurement.",
        "- From pre-#1318 only: use the 3×3 max-minus-min gradient of the absolute cloudy/clear sky luma difference (≥3 levels). "
        "For each pair, take the union of the two edge masks and keep pixels visible as sky in both frames "
        "(scene and sky luma within 2 levels across the 3×3 neighborhood). Apply that same mask to both builds.",
        "- Means pool absolute consecutive-frame differences over all masked pixel-pairs, in 8-bit luma levels.",
        "",
        "| Scene | Pre-#1318 mean | Main mean | Main / pre | Masked pixel-pairs | Verdict |",
        "| --- | ---: | ---: | ---: | ---: | --- |",
    ]
    failed = False
    for scene, label in SCENES.items():
        base, new, samples = measure(before, current, scene)
        ratio = new / base
        passed = ratio <= 1.5
        failed |= not passed
        report.append(f"| {label} | {base:.6f} | {new:.6f} | {ratio:.4f}× | {samples:,} | "
                      f"{'PASS' if passed else 'FAIL'} |")
    (output / "measures.md").write_text("\n".join(report) + "\n", encoding="utf-8")
    return int(failed)


if __name__ == "__main__":
    sys.exit(main(*(Path(arg) for arg in sys.argv[1:4]), *sys.argv[4:]))
