"""Paint the gallery's 2K material maps and original exhibit graphics with Pillow."""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, ImageOps

SIZE = 2048
OUT = Path(sys.argv[1])
FONTS = Path("/System/Library/Fonts/Supplemental")
rng = random.Random(1919)


def save(image, name, quality=90):
    image.convert("RGB").save(OUT / f"{name}.jpg", quality=quality, subsampling=0, optimize=True)


def noise(width, height, amplitude):
    image = Image.new("L", (width, height))
    image.putdata([128 + rng.randint(-amplitude, amplitude) for _ in range(width * height)])
    return image.resize((SIZE, SIZE), Image.Resampling.BICUBIC)


def finish(height, name, dark, light, roughness, spread):
    save(ImageOps.colorize(height, dark, light), name)
    # Broad roughness variation leaves the finer grain to albedo and normals.
    rough = height.resize((128, 128), Image.Resampling.BILINEAR)
    rough = rough.point(lambda v: round(255 * roughness + (v - 128) * spread))
    rough.resize((SIZE, SIZE), Image.Resampling.NEAREST).convert("RGB").save(
        OUT / (name + "_rough.png"), optimize=True)
    edge_x = Image.new("L", height.size)
    edge_x.paste(height.crop((1, 0, SIZE, SIZE)), (0, 0))
    edge_x.paste(height.crop((0, 0, 1, SIZE)), (SIZE - 1, 0))
    edge_y = Image.new("L", height.size)
    edge_y.paste(height.crop((0, 1, SIZE, SIZE)), (0, 0))
    edge_y.paste(height.crop((0, 0, SIZE, 1)), (0, SIZE - 1))
    save(Image.merge("RGB", (ImageChops.subtract(height, edge_x, offset=128),
                             ImageChops.subtract(edge_y, height, offset=128),
                             Image.new("L", height.size, 255))), name + "_normal", 82)


def materials():
    wood = Image.new("L", (512, 512))
    pixels = wood.load()
    for x in range(512):
        drift = 4 * math.sin(x * .017) + 1.9 * math.cos(x * .043)
        for y in range(512):
            fiber = y + drift + 2 * math.sin(x * .011 + y * .028)
            grain = 32 * math.sin(fiber * .12) + 19 * math.sin(fiber * .43) + 9 * math.sin(fiber * 1.8)
            pixels[x, y] = round(125 + grain + rng.randint(-10, 10))
    finish(wood.resize((SIZE, SIZE), Image.Resampling.BICUBIC),
           "walnut", "#1d100c", "#955a37", .66, .22)
    finish(noise(24, 1024, 34), "brass", "#8c6531", "#ffe4a5", .34, .9)
    finish(noise(512, 512, 46), "velvet", "#120d16", "#79343f", .88, .22)
    marble = Image.new("L", (512, 512))
    pixels = marble.load()
    for y in range(512):
        for x in range(512):
            vein = (x + .55 * y + 22 * math.sin(y * .021) + 14 * math.cos(x * .02)) * .064
            pixels[x, y] = round(179 + 23 * math.sin(vein) - 55 * max(0, math.cos(vein * 2)) ** 12)
    finish(marble.resize((SIZE, SIZE), Image.Resampling.BICUBIC),
           "marble", "#29353b", "#b0a898", .38, .29)


def font(size, bold=False):
    name = "Georgia Bold.ttf" if bold else "Georgia.ttf"
    return ImageFont.truetype(str(FONTS / name), size)


def text(draw, xy, value, size, ink, bold=False, anchor="mt"):
    draw.text(xy, value, fill=ink, font=font(size, bold), anchor=anchor)


def newspaper():
    paper = ImageOps.colorize(noise(176, 200, 26), "#ab8c61", "#ffedc6")
    d = ImageDraw.Draw(paper)
    ink = "#2d221b"
    d.rectangle((70, 57, 1978, 1992), outline=ink, width=4)
    text(d, (1024, 98), "THE TIMES", 239, ink, True)
    for y, width in ((363, 8), (382, 2), (461, 4), (812, 5), (1901, 3)):
        d.line((116, y, 1932, y), fill=ink, width=width)
    text(d, (1024, 404), "LONDON   ·   FRIDAY, NOVEMBER 7, 1919   ·   EXHIBITION EDITION", 40, ink)
    text(d, (1024, 500), "REVOLUTION IN SCIENCE", 112, ink, True)
    text(d, (1024, 643), "NEW THEORY OF THE UNIVERSE", 76, ink)
    text(d, (1024, 735), "NEWTONIAN IDEAS OVERTHROWN", 67, ink, True)
    bodies = [
        ("THE EXPEDITIONS", "Two parties left Liverpool aboard the Anselm and parted at Madeira. "
         "Arthur Eddington and Edwin Cottingham continued to Príncipe. Andrew Crommelin and Charles "
         "Davidson travelled to Sobral, where the smaller of their objectives produced the clearest plates. "
         "Both teams set out to photograph the stars close to the darkened Sun."),
        ("THE MEASUREMENT", "The eclipse of 29 May made the stars around the Sun visible to a photographic plate. "
         "Their positions were compared with reference exposures of the same field. "
         "The shift expected from general relativity was about 1.75 seconds of arc at the solar limb. "
         "The printed result for the Sobral four-inch instrument was 1.98 seconds of arc."),
        ("THE ANNOUNCEMENT", "The results were presented in London on 6 November at a joint meeting of the Royal "
         "Society and the Royal Astronomical Society. By the next morning the news was in print. "
         "A measurement made in the brief darkness of an eclipse had become a public story about the nature of gravity."),
    ]
    for i, (heading, body) in enumerate(bodies):
        x = 134 + i * 610
        if i:
            d.line((x - 22, 853, x - 22, 1860), fill=ink, width=2)
        text(d, (x, 861), heading, 43, ink, True, "lt")
        f = font(39)
        y, line = 954, ""
        for word in body.split():
            candidate = (line + " " + word).strip()
            if d.textlength(candidate, font=f) > 545:
                d.text((x, y), line, font=f, fill=ink)
                y += 54
                line = word
            else:
                line = candidate
        d.text((x, y), line, font=f, fill=ink)
    text(d, (1024, 1936), "MUSEUM RECONSTRUCTION   ·   THE ORIGINAL ARTICLE APPEARED ON PAGE 12", 34, ink)
    save(paper, "newspaper")


# Hand-drawn, deliberately period-styled continental outlines (longitude, latitude).
LAND = (
    [(-167,65),(-140,71),(-114,73),(-96,78),(-79,72),(-61,60),(-63,49),(-76,43),
     (-81,27),(-90,30),(-97,19),(-84,15),(-78,8),(-89,16),(-103,20),(-117,32),
     (-125,48),(-135,58),(-151,59),(-161,55),(-167,60)],
    [(-80,10),(-70,12),(-61,9),(-50,2),(-36,-6),(-40,-19),(-48,-28),(-54,-37),
     (-62,-45),(-67,-55),(-73,-47),(-75,-31),(-70,-17),(-79,-7)],
    [(-54,60),(-46,61),(-36,66),(-23,77),(-29,83),(-62,82),(-73,77),(-65,69)],
    [(-17,14),(-11,28),(-6,35),(12,37),(25,31),(34,31),(39,15),(51,11),
     (43,-8),(39,-17),(34,-26),(25,-35),(17,-34),(12,-20),(9,-3),(-1,5),(-9,5)],
    [(-10,37),(-9,43),(-2,45),(-4,49),(8,53),(12,55),(9,60),(17,68),(31,71),
     (50,70),(67,73),(92,76),(113,72),(133,72),(148,70),(180,68),(180,59),
     (164,62),(150,57),(143,49),(131,43),(123,38),(121,26),(112,21),(107,9),
     (100,11),(101,4),(96,13),(91,22),(83,17),(77,7),(72,19),(66,26),(58,24),
     (51,14),(43,14),(42,29),(34,36),(26,40),(16,39),(13,45),(8,43),(2,43),(-1,38)],
    [(112,-22),(121,-17),(129,-14),(137,-12),(145,-17),(151,-24),(153,-30),
     (146,-40),(135,-34),(126,-34),(115,-35)],
    [(-10,50),(-6,51),(-5,55),(-3,58),(0,57),(0,52),(2,51)],
    [(47,-12),(51,-16),(46,-26),(43,-24)],
    [(131,34),(136,38),(141,44),(145,44),(141,36),(137,34)],
    [(165,-46),(172,-40),(176,-36),(176,-40),(169,-47)],
    [(95,5),(105,-2),(115,-8),(126,-9),(119,-4),(110,1),(105,4)],
)


def globe():
    ocean = ImageOps.colorize(noise(144, 128, 48), "#192b2b", "#59725e")
    mask = Image.new("L", (SIZE, SIZE))
    d = ImageDraw.Draw(mask)
    for coast in LAND:
        d.polygon([((lon + 180) / 360 * SIZE, (90 - lat) / 180 * SIZE)
                   for lon, lat in coast], fill=255)
    color = ImageOps.colorize(noise(180, 180, 48), "#825334", "#dda55b")
    ocean.paste(color, mask=mask)
    d = ImageDraw.Draw(ocean)
    for lon in range(-165, 180, 15):
        x = (lon + 180) / 360 * SIZE
        d.line((x, 0, x, SIZE), fill="#886d48", width=2)
    for lat in range(-75, 90, 15):
        y = (90 - lat) / 180 * SIZE
        d.line((0, y, SIZE, y), fill="#9c824e", width=2)
    save(ocean, "terrestrial")
    finish(mask.filter(ImageFilter.GaussianBlur(1.6)), "relief", "#192b2b", "#dda55b", .47, .26)


def sky():
    image = ImageOps.colorize(noise(8, 12, 53), "#060910", "#263852")
    d = ImageDraw.Draw(image)
    for i in range(520):
        x, y = rng.randrange(SIZE), rng.randrange(SIZE)
        v = rng.randint(66, 199)
        r = rng.choice((1, 1, 1, 2, 3))
        d.ellipse((x-r, y-r, x+r, y+r), fill=(v, v, min(255, v + 24)))
        if i % 31 == 0:
            d.line((x-6, y, x+6, y), fill=(v, v, v), width=1)
            d.line((x, y-6, x, y+6), fill=(v, v, v), width=1)
    save(image, "star_field")


def plate(name, clouded):
    image = ImageOps.colorize(noise(160, 160, 36), "#aaa18b", "#e6dbb8")
    d = ImageDraw.Draw(image)
    cx, cy, radius = (1040, 912, 221) if clouded else (1038, 1015, 346)
    corona = Image.new("RGBA", image.size)
    c = ImageDraw.Draw(corona)
    for i in range(2200):
        a = rng.uniform(0, math.tau)
        length = 50 + rng.random() ** 3 * (145 if clouded else 375)
        length *= .72 + .24 * math.cos(4*a) + .13 * math.sin(7*a)
        r = radius + length
        c.line((cx + radius*.96*math.cos(a), cy + radius*.96*math.sin(a),
                cx + r*math.cos(a+.043), cy + r*math.sin(a+.043)),
               fill=(28, 29, 29, rng.randrange(15, 131)), width=rng.randrange(1, 8))
    image.paste(corona, mask=corona.getchannel("A").filter(ImageFilter.GaussianBlur(7 if clouded else 4)))
    d.ellipse((cx-radius, cy-radius, cx+radius, cy+radius), fill="#f5ebcf", outline="#59574f", width=5)
    for x, y in ((490, 388), (630, 1144), (1490, 425), (1418, 1360), (1090, 1600)):
        d.ellipse((x-4, y-4, x+4, y+4), fill="#4a493d")
        d.line((x + 15, y, x + 37, y), fill="#75725f", width=2)
    d.rectangle((36, 36, 2012, 2012), outline="#534d40", width=8)
    text(d, (90, 92), name.upper() + "  ·  29 MAY 1919", 57, "#34302a", True, "lt")
    text(d, (1024, 1822), "1.61″" if clouded else "1.98″", 132, "#332d22", True)
    text(d, (1024, 1951), "PLATE RECONSTRUCTION   ·   SOLAR LIMB DEFLECTION", 37, "#34302a")
    save(image, "principe" if clouded else "sobral")


materials()
newspaper()
globe()
sky()
plate("Príncipe", True)
plate("Sobral", False)
