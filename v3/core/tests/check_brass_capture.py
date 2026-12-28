"""Check the room reflection in the brass proof's 1920×1080 arm's-length still."""

import sys

from PIL import Image, ImageStat


with Image.open(sys.argv[1]) as image:
    # Sample the lower side of the 5 cm sphere, away from the lamp highlight.
    red, green, blue = ImageStat.Stat(image.convert("RGB").crop((585, 757, 590, 762))).mean

print(f"Brass sphere lower side: mean RGB ({red:.1f}, {green:.1f}, {blue:.1f})")
if not (30 <= red <= 70 and red > green > blue):
    sys.exit("Expected warm brass with mean red between 30 and 70.")
