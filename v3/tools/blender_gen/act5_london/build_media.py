"""Generate the optical negatives, Taurus star texture, and mechanical shutter."""
import math
from pathlib import Path
import random
import struct
import sys
import wave
import zlib

ASSETS = Path(sys.argv[1])
SUN_RA, SUN_DEC = map(math.radians, (66.2, 21.8))


def png(name, width, height, pixels):
    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data
                + struct.pack(">I", zlib.crc32(tag + data)))

    rows = (b"\0" + pixels[i:i + width] for i in range(0, len(pixels), width))
    (ASSETS / name).write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(b"".join(rows))) + chunk(b"IEND", b""))


def star_catalogue():
    for row in sys.stdin:
        values = row.split()
        if len(values) != 4 or not values[0].isdigit():
            continue
        ra, dec = map(math.radians, map(float, values[1:3]))
        dra = ra - SUN_RA
        depth = math.sin(SUN_DEC) * math.sin(dec) + math.cos(SUN_DEC) * math.cos(dec) * math.cos(dra)
        x = math.cos(dec) * math.sin(dra) / depth
        y = (math.cos(SUN_DEC) * math.sin(dec) - math.sin(SUN_DEC) * math.cos(dec) * math.cos(dra)) / depth
        yield x, y, float(values[3])


def sky(stars):
    w, h = 1920, 1200
    pixels = bytearray(w * h)
    for x, y, magnitude in stars:
        cx, cy = (0.5 + x / 2) * w, (0.5 - y / 1.25) * h
        peak = min(255, 235 * 10 ** (-.145 * (magnitude - 1)))
        spread = max(.64, 1.34 - .1 * magnitude)
        for py in range(max(0, int(cy - 4)), min(h, int(cy + 5))):
            for px in range(max(0, int(cx - 4)), min(w, int(cx + 5))):
                r2 = (px - cx) ** 2 + (py - cy) ** 2
                i = py * w + px
                pixels[i] = min(255, pixels[i] + round(peak * math.exp(-r2 / (2 * spread ** 2))))
    png("taurus.png", w, h, pixels)


def plate(name, stars, cloudy):
    w, h = 864, 672
    rng = random.Random(1919 + cloudy)
    pixels = bytearray(w * h)
    center_x, center_y, lunar = ((.48, .51, 69) if cloudy else (.54, .48, 78))
    for py in range(h):
        for px in range(w):
            x, y = px - w * center_x, py - h * center_y
            angle = math.atan2(y, x)
            radial = math.hypot(x, y) / lunar
            edge = max(0, radial - 1)
            # The 1919 corona had two broad equatorial streamers and tighter polar plumes.
            equator = abs(math.cos(angle + .28)) ** 9
            filament = .72 + .18 * math.sin(angle * 67 + edge * 2.3) + .10 * math.sin(angle * 149 - edge * 2)
            halo = 143 * math.exp(-edge * 8.2) + 83 * equator * math.exp(-edge * 2.1) * filament
            halo += 21 * filament * abs(math.sin(angle + .28)) ** 8 * math.exp(-edge * 4.4)
            base = 198 - 17 * min(radial / 5, 1)
            cloud = 0
            if cloudy:
                cloud = 12 * math.sin(x * .008 - y * .015 + 1.7 * math.sin(y * .013))
            disc = min(1, max(0, (radial - 1) * lunar + .5))
            value = (1 - disc) * 235 + disc * (base + cloud - halo * (.83 if cloudy else 1))
            pixels[py * w + px] = min(255, max(0, int(value + rng.randrange(-4, 5))))

    # Plate reconstructions use the nearby catalogue field. Neither file is a measurement plate.
    local_stars = sorted((s for s in stars if .018 < math.hypot(s[0], s[1]) < .086),
                         key=lambda star: star[2])
    for x, y, m in local_stars[:7 if cloudy else 15]:
        cx = center_x * w + x * 3850
        cy = center_y * h - y * 3850
        radius = max(1.4, 3.5 - m * .28) + (.35 if cloudy else 0)
        for py in range(max(0, int(cy - 7)), min(h, int(cy + 8))):
            for px in range(max(0, int(cx - 7)), min(w, int(cx + 8))):
                dark = int((88 - 6 * m) * math.exp(-((px - cx) ** 2 + (py - cy) ** 2) / (2 * radius ** 2)))
                i = py * w + px
                pixels[i] = max(0, pixels[i] - dark)
    png(name, w, h, pixels)


def shutter():
    rng = random.Random(19)
    frames = bytearray()
    for i in range(4800):
        t = i / 48000
        impulse = (rng.uniform(-.42, .42) + .22 * math.sin(math.tau * 2480 * t)) * math.exp(-150 * t)
        strike_t = max(0, t - .019)
        strike = .34 * math.sin(math.tau * 1640 * strike_t) * math.exp(-96 * strike_t)
        frames += struct.pack("<h", int(28000 * (impulse + strike)))
    with wave.open(str(ASSETS / "shutter.wav"), "wb") as sound:
        sound.setparams((1, 2, 48000, 0, "NONE", "not compressed"))
        sound.writeframes(frames)


stars = list(star_catalogue())
if not stars:
    raise SystemExit("Expected Hipparcos RA, Dec and V magnitude rows on stdin")
sky(stars)
plate("principe.png", stars, cloudy=True)
plate("sobral.png", stars, cloudy=False)
shutter()
