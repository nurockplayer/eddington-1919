"""Grade Neon's London v2 JPEG and regenerate the edd-art previews."""

import shutil
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image, ImageChops, ImageStat

BLOCK = 8
PATCH = (606, 527, 614, 535)
CROP = (340, 410, 745, 640)
DIALOGUE_TOP = 684


def outside_changes(before, after, mask):
    diff = ImageChops.difference(before, after)
    outside = ImageChops.composite(diff, Image.new("RGB", diff.size), mask.point(
        lambda value: 0 if value else 255
    ))
    return sum(pixel != (0, 0, 0) for pixel in outside.get_flattened_data())


def cover(image):
    return image.resize((1612, 900), Image.Resampling.LANCZOS).crop((6, 0, 1606, 900))


def main(helper, shipped_path, source_dir, output_dir):
    source_path = source_dir / "london_press_desk_negative_v2.jpg"
    mask_name = "london_plate_strict_mask.png"
    before = Image.open(source_path).convert("RGB")
    mask = Image.open(source_dir / mask_name).convert("L")
    shipped = Image.open(shipped_path).convert("RGB")
    output_dir.mkdir(exist_ok=True)
    final_path = output_dir / "london_press_desk_negative_v3.jpg"

    # The weakest mask pixel bounds the block shift. A block touching any
    # zero-mask pixel keeps all its source coefficients, including at the bevel.
    weights = bytes(
        mask.crop((x, y, x + BLOCK, y + BLOCK)).getextrema()[0]
        for y in range(0, mask.height, BLOCK)
        for x in range(0, mask.width, BLOCK)
    )
    with TemporaryDirectory() as tmp:
        weights_path = Path(tmp) / "weights.bin"
        weights_path.write_bytes(weights)
        subprocess.run([helper, source_path, weights_path, final_path], check=True)

    after = Image.open(final_path).convert("RGB")
    patch_before, patch_after = (
        tuple(round(channel, 1) for channel in ImageStat.Stat(image.crop(PATCH)).mean)
        for image in (before, after)
    )
    changed = outside_changes(before, after, mask)
    inherited = outside_changes(shipped, before, mask)
    print(f"Clean field {PATCH} mean RGB: {patch_before} -> {patch_after}")
    print(f"Outside strict mask: v2 -> v3 {changed} px, shipped -> v3 {inherited} px")
    if changed or any(abs(actual - target) > 3 for actual, target in zip(
        patch_after, (174, 170, 161)
    )):
        sys.exit("Grade missed the mask or clean-field target")

    left, right = (image.crop(CROP).resize((810, 460), Image.Resampling.NEAREST)
                   for image in (before, after))
    comparison = Image.new("RGB", (1620, 460))
    comparison.paste(left, (0, 0))
    comparison.paste(right, (810, 0))
    comparison.save(output_dir / "plate-2x-before-after.png")

    # Reuse Neon's #843 UI composite and apply only the signed background
    # delta above its dialogue overlay.
    sim = Image.open(source_dir / "ingame-sim-1600x900.png").convert("RGB")
    old_bg, new_bg = cover(before), cover(after)
    x0, y0, x1, y1 = ImageChops.difference(old_bg, new_bg).getbbox()
    for y in range(y0, min(y1, DIALOGUE_TOP)):
        for x in range(x0, x1):
            sim.putpixel((x, y), tuple(
                max(0, min(255, shown + new - old))
                for shown, new, old in zip(
                    sim.getpixel((x, y)), new_bg.getpixel((x, y)), old_bg.getpixel((x, y))
                )
            ))
    sim.save(output_dir / "ingame-sim-1600x900.png")
    for name in (mask_name, "london_plate_oa_mask.png"):
        shutil.copyfile(source_dir / name, output_dir / name)


if __name__ == "__main__":
    main(*map(Path, sys.argv[1:]))
