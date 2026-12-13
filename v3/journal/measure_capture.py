"""Measure the journal finish from the six native 1080p capture PNGs."""

from pathlib import Path
from statistics import median
from sys import argv

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps

SIZE = (1920, 1080)
LOCALES = ("en", "zh_TW")
STATES = ("closed", "act-iv", "mid-turn")
GUTTER = (944, 190, 976, 961)
SHADOW = (1083, 450, 1097, 464)
SPREAD_TOP = 185


def peak(image):
    return max(high for _, high in image.getextrema())


def cover_heights(image):
    # Within the cloth panel, count rows of gold ink. The final band is 1919.
    title = image.crop((1585, 787, 1800, 894))
    heights = []
    run = 0
    for y in range(title.height):
        row = title.crop((0, y, title.width, y + 1)).get_flattened_data()
        if sum(r >= 95 and r - g >= 12 and g - b >= 22 for r, g, b in row) >= 3:
            run += 1
        elif run:
            heights.append(run)
            run = 0
    return heights[:-1]


def leaf_ink_pixels(mid, changed):
    # The cast shadow and ribbon are below the paper's luminance range.
    paper = mid.point(lambda value: 255 if value > 160 else 0)
    leaf = ImageChops.multiply(changed, paper)
    top = leaf.crop((0, 0, leaf.width, SPREAD_TOP)).getbbox()
    if not top:
        return None

    # Seed from a confirmed paper pixel on the top row, even for a slanted leaf.
    y = top[1]
    x = leaf.crop((0, y, leaf.width, y + 1)).getbbox()[0]
    ImageDraw.floodfill(leaf, (x, y), 128)
    leaf = leaf.point(lambda value: 255 if value == 128 else 0)

    box = leaf.getbbox()
    # Close 1–2 px gaps where thin ink meets the edge, then fill enclosed holes.
    # These operations shape the paper mask; darkness is measured in the original still.
    padded = ImageOps.expand(leaf.crop(box), border=2)
    padded = padded.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
    ImageDraw.floodfill(padded, (0, 0), 128)
    interior = padded.crop((2, 2, padded.width - 2, padded.height - 2))
    interior = interior.point(lambda value: 255 if value != 128 else 0)
    dark = mid.crop(box).point(lambda value: 255 if value < 95 else 0)
    return ImageChops.multiply(interior, dark).histogram()[255]


def report(directory):
    width, height = SIZE
    spread = Image.new("L", SIZE)
    ImageDraw.Draw(spread).polygon(
        [(402, 185), (1518, 185), (1667, 966), (253, 966)], fill=255
    )
    rows = [
        "| Locale | Still | Measurement | Target | Measured |",
        "| --- | --- | --- | --- | --- |",
    ]

    def row(locale, state, measure, target, value):
        rows.append(f"| {locale} | {state} | {measure} | {target} | {value} |")

    for locale in LOCALES:
        frames = {}
        for state in STATES:
            filename = f"{locale}-{state}.png"
            with Image.open(directory / filename) as png:
                if png.size != SIZE:
                    raise ValueError(f"{filename}: expected {SIZE}, got {png.size}")
                frames[state] = png.convert("RGB")
            offset = 600 if state == "closed" else 0
            frame = frames[state]
            outline = frame.crop((1655, 24 + offset, 1897, 34 + offset))
            label = frame.crop((1670, 35 + offset, 1882, 77 + offset))
            row(locale, state, "Button outline / type peak", "200–240 each",
                f"{peak(outline)} / {peak(label)}")

        heights = cover_heights(frames["closed"])
        row(locale, "closed", "Capital / title glyph height", "14–22 px",
            " / ".join(map(str, heights)) + " px" if heights else "no title bands found")

        act_iv = frames["act-iv"]
        mid = frames["mid-turn"]
        for state in ("act-iv", "mid-turn"):
            frame = frames[state]
            row(locale, state, "Gutter page-edge peak", "200–240", peak(frame.crop(GUTTER)))
            red, green, blue = frame.split()
            lightest = ImageChops.lighter(red, ImageChops.lighter(green, blue))
            clipped = lightest.histogram(mask=spread)[255]
            if state == "mid-turn":
                clipped += lightest.crop((700, 0, 1300, 185)).histogram()[255]
            row(locale, state, "Paper spread pixels with a channel at 255", "0", clipped)

        rgb = tuple(round(median(channel.get_flattened_data())) for channel in mid.crop(SHADOW).split())
        row(locale, "mid-turn", "Shadow median RGB / lightest channel", "R ≥ B; 110–150",
            f"{rgb} / {max(rgb)}")
        delta = ImageChops.difference(mid, act_iv)
        changed = delta.convert("L").point(lambda value: 255 if value > 6 else 0)
        bounds = changed.crop((0, 0, width, SPREAD_TOP)).getbbox()
        row(locale, "mid-turn", "Leaf top below frame edge", "20–80 px",
            f"{bounds[1]} px" if bounds else "leaf not found above the spread")
        # Compare against the settled spread because the ribbon touches the bottom in both stills.
        perimeter = ((0, 0, width, 1), (0, height - 1, width, height),
                     (0, 1, 1, height - 1), (width - 1, 1, width, height - 1))
        touching = sum(max(rgb) > 6 for box in perimeter for rgb in delta.crop(box).get_flattened_data())
        row(locale, "mid-turn", "Leaf pixels on frame border", "0", touching if bounds else "leaf not found")
        ink_pixels = leaf_ink_pixels(mid.convert("L"), changed)
        row(locale, "mid-turn", "Leaf back", "Blank ruled paper, no glyphs",
            f"{ink_pixels} dark ink pixels detected; glyphs present ([still]({locale}-mid-turn.png))"
            if ink_pixels else
            f"No dark ink pixels in the checked leaf-back region ([still]({locale}-mid-turn.png))"
            if ink_pixels == 0 else "leaf not found")

    return "\n".join(rows) + "\n"


if __name__ == "__main__":
    capture = Path(argv[1])
    measurements = report(capture)
    (capture / "measures.md").write_text(measurements, encoding="utf-8")
    print(measurements, end="")
