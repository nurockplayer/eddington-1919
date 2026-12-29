"""Loom patterns in garment UV space. Run with Blender's bundled Python."""

from pathlib import Path

import numpy as np
import OpenImageIO as oiio

N = 1024
OUT = Path("v3/ridge")
rng = np.random.default_rng(19190529)
y, x = np.indices((N, N), dtype="f") / N


def band(d, width):
    return np.exp(-(((d - np.rint(d)) / width) ** 2))


def yarn(count):
    """Long slubs running down a warp or across the weft."""
    q = rng.normal(0, 1, count).astype("f")
    return np.repeat(q, N // count)


def write(name, tone):
    pic = oiio.ImageOutput.create(str(OUT / (name + ".jpg")))
    spec = oiio.ImageSpec(N, N, 1, oiio.UINT8)
    spec.attribute("CompressionQuality", 95)
    assert pic.open(str(OUT / (name + ".jpg")), spec)
    assert pic.write_image(np.ascontiguousarray(tone.clip(0, 1), "f"))
    pic.close()


# The period shirting is unbleached plain weave. Alternate the over-thread
# and under-thread and occasionally carry a thicker thread through the bolt.
a = np.cos(2 * np.pi * 128 * x)
b = np.cos(2 * np.pi * 128 * y)
fleck = rng.normal(0, 0.022, x.shape).astype("f")
grain = 0.024 * yarn(256) + 0.015 * yarn(256)[:, None] + fleck
base = 0.847 + grain + 0.051 * a * b - 0.031 * (a * a + b * b)
write("shirting", base + 0.012 * yarn(64))

# The twill reverses every 6 mm, with an intermittent shadow stripe at the fold.
chevron = abs((x * 24) % 1 - 0.5)
rib = np.cos(2 * np.pi * (chevron * 6 - 144 * y))
write(
    "twill",
    0.776
    + 0.072 * rib
    + grain
    - 0.085 * band(24 * x, 0.062)
    + 0.09 * band(24 * x + 0.12, 0.029)
    + 0.027 * yarn(64),
)

# Small lozenges on a diagonal repeat, interrupted by the folds of each scarf.
u, v = 17 * (x + y), 17 * (x - y)
d = np.maximum(abs(u - np.rint(u)), abs(v - np.rint(v)))
print_mark = np.exp(-(((d - 0.154) / 0.039) ** 2)) + 0.75 * np.exp(-((d / 0.055) ** 2))
write(
    "foulard",
    0.70 + 0.76 * grain + 0.026 * a * b + (0.25 + 0.035 * yarn(128)) * print_mark,
)
