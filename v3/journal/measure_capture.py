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


def follow_leaf_edges(mid, delta, paper, top):
    # Above the spread the leaf is against the backdrop. Continue those two
    # edges into the spread, where the cast shadow touches the leaf silhouette.
    y = top[3] - 1
    left, _, right, _ = paper.crop((0, y, mid.width, y + 1)).getbbox()
    gate = Image.new("L", mid.size)
    draw = ImageDraw.Draw(gate)
    draw.rectangle((0, 0, mid.width - 1, y), fill=255)
    colors = mid.filter(ImageFilter.BoxBlur(2)).load()
    changes = delta.filter(ImageFilter.BoxBlur(2)).load()

    def follow_edge(previous, row):
        def score(x):
            before = max(x - 2, 0)
            after = min(x + 1, mid.width - 1)
            rgb_step = sum(abs(a - b) for a, b in zip(colors[before, row], colors[after, row]))
            delta_step = abs(changes[before, row] - changes[after, row])
            # Prefer continuing a contour over jumping to a nearby printed line.
            return (rgb_step + delta_step / 3) / (1 + 0.14 * abs(x - previous))

        return max(range(max(previous - 5, 0), min(previous + 5, mid.width) + 1), key=score)

    for row in range(y + 1, mid.height):
        left = follow_edge(left, row)
        right = follow_edge(right, row)
        if left < right:
            draw.line((left, row, right - 1, row), fill=255)
    return gate


def leaf_ink_pixels(mid, settled, delta, changed):
    gray = mid.convert("L")
    red, _, blue = mid.split()
    warmth = ImageChops.subtract(red, blue, offset=128)
    # The curl can be dim and nearly neutral. The cast shadow is bluer, even
    # where its luminance overlaps the paper at the tracked contour.
    paper = ImageChops.multiply(gray.point(lambda value: 255 if value >= 95 else 0),
                                warmth.point(lambda value: 255 if value >= 128 - 8 else 0))
    leaf = ImageChops.multiply(changed, paper)
    top = leaf.crop((0, 0, leaf.width, SPREAD_TOP)).getbbox()
    if not top:
        return None

    leaf = ImageChops.multiply(leaf, follow_leaf_edges(mid, delta, leaf, top))
    # Seed from a confirmed paper pixel on the top row, even for a slanted leaf.
    y = top[1]
    x = leaf.crop((0, y, leaf.width, y + 1)).getbbox()[0]
    ImageDraw.floodfill(leaf, (x, y), 128)
    leaf = leaf.point(lambda value: 255 if value == 128 else 0)

    x0, y0, x1, y1 = leaf.getbbox()
    # Include the settled pixels just beyond the contour.
    box = (max(x0 - 2, 0), max(y0 - 2, 0), min(x1 + 2, mid.width), min(y1 + 2, mid.height))
    # Close 1–2 px gaps where thin ink meets the edge, then fill enclosed holes.
    # These operations shape the paper mask; darkness is measured in the original still.
    padded = ImageOps.expand(leaf.crop(box), border=2)
    padded = padded.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
    ImageDraw.floodfill(padded, (0, 0), 128)
    interior = padded.point(lambda value: 255 if value != 128 else 0)
    gray = ImageOps.expand(gray.crop(box), border=2, fill=255)
    reference = ImageOps.expand(settled.crop(box).convert("L"), border=2, fill=255)
    ink_levels = [255 if value < 95 else 0 for value in range(256)]
    ink = ImageChops.multiply(interior, gray.point(ink_levels))
    settled_dark = reference.point(ink_levels)
    # Above the spread the leaf is against the backdrop, which can be dark.
    ImageDraw.Draw(settled_dark).rectangle((0, 0, settled_dark.width - 1, SPREAD_TOP - box[1] + 1), fill=0)

    # Trace settled strokes that enter the one-pixel leaf rim from outside.
    # Flooding through the settled stroke tolerates gaps in mid-turn darkness
    # caused by lighting. The leaf interior blocks the flood.
    rim_and_exterior = ImageChops.invert(interior.filter(ImageFilter.MinFilter(3)))
    exterior = ImageChops.invert(interior.filter(ImageFilter.MaxFilter(3)))
    settled_strokes = ImageChops.multiply(settled_dark, rim_and_exterior)
    reachable = ImageChops.lighter(exterior, settled_strokes)
    ImageDraw.floodfill(reachable, (0, 0), 128)
    anchored = reachable.point(lambda value: 255 if value == 128 else 0)
    # Preserve every pixel that darkened in mid-turn, even on a settled stroke.
    not_darkened = ImageChops.subtract(reference, gray).point(lambda value: 0 if value else 255)
    stationary = ImageChops.multiply(anchored, not_darkened)
    return ImageChops.subtract(ink, stationary).histogram()[255]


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
        delta_gray = delta.convert("L")
        changed = delta_gray.point(lambda value: 255 if value > 6 else 0)
        bounds = changed.crop((0, 0, width, SPREAD_TOP)).getbbox()
        row(locale, "mid-turn", "Leaf top below frame edge", "20–80 px",
            f"{bounds[1]} px" if bounds else "leaf not found above the spread")
        # Compare against the settled spread because the ribbon touches the bottom in both stills.
        perimeter = ((0, 0, width, 1), (0, height - 1, width, height),
                     (0, 1, 1, height - 1), (width - 1, 1, width, height - 1))
        touching = sum(max(rgb) > 6 for box in perimeter for rgb in delta.crop(box).get_flattened_data())
        row(locale, "mid-turn", "Leaf pixels on frame border", "0", touching if bounds else "leaf not found")
        ink_pixels = leaf_ink_pixels(mid, act_iv, delta_gray, changed)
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
