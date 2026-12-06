"""Measure the v45 boxes and compare the accepted #1025 frames."""

from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageStat


def rgb(path):
    return Image.open(path).convert("RGB")


def luma(color):
    return sum(level * weight for level, weight in zip(color, (0.2126, 0.7152, 0.0722)))


def main():
    attempt, baseline, receipt = map(Path, sys.argv[1:])
    boxes = [(820, 884, 60, 14), (60, 860, 160, 30), (1150, 860, 150, 30), (60, 700, 160, 30)]
    lines = [
        "## Contact sky measurements",
        "",
        f"Baseline #1025 at 8b27718f · `{baseline}`",
        "",
        "| Wide | Opening RGB | Left bank RGB | Right bank RGB | Under deck RGB |",
        "| --- | --- | --- | --- | --- |",
    ]
    means = {}
    for time in ("c2--150", "c2--75", "c2--20", "c2--1", "c2-+1", "c2-+3", "c2-+9",
                 "c3--0.2", "c3-+0.2", "c3-+2.0"):
        frame = rgb(attempt / f"contacts-{time}.png")
        means[time] = [ImageStat.Stat(frame.crop((x, y, x + w, y + h))).mean for x, y, w, h in boxes]
        values = [" / ".join(f"{level:.1f}" for level in color) for color in means[time]]
        lines.append("| " + " | ".join([time, *values]) + " |")

    targets = {
        "c2--1": [(57, 54, 48), (26, 27, 31), (26, 27, 31), (18, 20, 23)],
        "c3-+2.0": [(117, 111, 100), (62, 65, 72), (62, 65, 72), (49, 52, 57)],
    }
    checks = {
        f"{time} within 8 RGB levels": all(
            abs(level - goal) <= 8
            for actual, target_box in zip(means[time], target)
            for level, goal in zip(actual, target_box)
        )
        for time, target in targets.items()
    }
    checks["Opening at least 20 luma levels above both banks from C2−20 to C3+2"] = all(
        luma(opening) - max(luma(left), luma(right)) >= 20
        for opening, left, right, _ in list(means.values())[2:]
    )
    checks["C2−1 to C2+1 bank change at most 10 RGB levels"] = all(
        abs(before - after) <= 10
        for first, second in zip(means["c2--1"][1:3], means["c2-+1"][1:3])
        for before, after in zip(first, second)
    )
    reds = [means[time][0][0] for time in ("c2--1", "c2-+1", "c2-+3", "c2-+9")]
    checks["C2−1 to +9 opening red rises without a dip"] = reds == sorted(reds)

    lines += ["", "Storm daylight must match exactly. Totality may differ by one level per channel.",
              "", "| Accepted #1025 frame | Changed pixels | Maximum RGB delta |",
              "| --- | ---: | ---: |"]
    accepted = ["storm-daylight-wide", "c2-wide-+9", "c2-plus-09", "c3-wide--0.2",
                "totality-wide", "totality-glance", "totality-late-wide", "totality-sea"]
    accepted += [f"cloud-{view}-{cloud}" for view in ("wide", "glance") for cloud in ("clear", "thin", "thick")]
    for name in accepted:
        delta = ImageChops.difference(rgb(attempt / f"{name}.png"), rgb(baseline / f"{name}.png"))
        maximum = ImageChops.lighter(ImageChops.lighter(*delta.split()[:2]), delta.getchannel("B"))
        changed = maximum.width * maximum.height - maximum.histogram()[0]
        max_delta = maximum.getextrema()[1]
        limit = 0 if name == "storm-daylight-wide" else 1
        lines.append(f"| {name} | {changed:,} | {max_delta} |")
        checks[f"{name} maximum channel delta ≤ {limit}"] = max_delta <= limit

    lines += ["", *(f"- {'PASS' if passed else 'FAIL'} · {label}" for label, passed in checks.items()), ""]
    for index in (attempt / "index.md", receipt):
        with index.open("a", encoding="utf-8") as file:
            file.write("\n" + "\n".join(lines))
    print(f"Act 3 contact capture: {sum(checks.values())}/{len(checks)} checks passed")
    return 0 if all(checks.values()) else 1


if __name__ == "__main__":
    sys.exit(main())
