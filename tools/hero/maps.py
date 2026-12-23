"""Convert the Vitruvian UDIM head, mouth and eye tiles into portable maps."""

from pathlib import Path

import numpy as np
import OpenImageIO as oiio

root = Path("build/hero")
oiio.attribute("threads", 2)


def tile(name, size):
    # Read narrow strips so the 4K float source and destination never coexist.
    im = oiio.ImageInput.open(str(root / "src" / (name + ".exr")))
    spec = im.spec()
    step = spec.width // size
    assert spec.width == spec.height == step * size
    out = np.empty((size, size, 3), "f")
    for top in range(0, spec.height, 128):
        pixels = im.read_scanlines(
            top, top + 128, 0, 0, min(3, spec.nchannels), oiio.FLOAT
        )
        chunk = pixels.reshape(128 // step, step, size, step, -1).mean(axis=(1, 3))
        out[top // step : (top + 128) // step] = chunk
    im.close()
    return out[::-1]


def save(name, arr, linear=False):
    n = len(arr)
    im = oiio.ImageOutput.create(str(root / (name + ".jpg")))
    spec = oiio.ImageSpec(n, n, 3, oiio.UINT8)
    spec.attribute("CompressionQuality", 97)
    spec.attribute("jpeg:subsampling", "4:4:4")
    assert im.open(str(root / (name + ".jpg")), spec)
    if not linear:
        arr = 1.055 * np.maximum(arr, 0) ** (1 / 2.4) - 0.055
    assert im.write_image(np.ascontiguousarray(arr[::-1], "f"))
    im.close()
    print(name, n, flush=True)


# The colour tiles contain display values in linear EXR containers.
def rgb(a):
    return np.maximum((a + 0.055) / 1.055, 0) ** 2.4


base = tile("Light_Skin_Color.1001", 2048)
save("skin", rgb(base) * np.array([1.13, 1.32, 1.51], "f"))
del base
save("mouth", rgb(tile("Mouth_Color.1008", 512)))
rough = tile("Skin_Roughness.1001", 1024)
save("rough", np.clip(rough * 0.72 + 0.154, 0.3, 0.65), True)
h = tile("Skin_Height.1001", 2048)[:, :, 0]
dy, dx = np.gradient(h)
normal = np.stack((-dx * 8, -dy * 8, np.ones_like(h)), axis=-1)
normal /= np.linalg.norm(normal, axis=2, keepdims=True)
save("relief", 0.5 * normal + 0.5, True)

del normal, dy, dx, h, rough
n = 512
iris = tile("Iris_Color.1007", n)
white = tile("Sclera_Color.1005", n)
y, x = np.mgrid[-1 : 1 : complex(n), -1 : 1 : complex(n)]
r = np.hypot(x, y)


def lookup(img, scale):
    return img[
        np.clip((y * scale + 1) * n * 0.5, 0, n - 1).astype(int),
        np.clip((x * scale + 1) * n * 0.5, 0, n - 1).astype(int),
    ]


for name, col in [("Observer", [0.42, 0.76, 1.3]), ("Kit", [0.36, 1.19, 3.32])]:
    observer = name == "Observer"
    pigment = lookup(iris, 2.12) * col
    if observer:
        # Grey hazel with an amber collarette. Light entering at the upper left
        # crosses the cornea and pools on the far side of the iris.
        ring = np.exp(-(((r - 0.232) / 0.042) ** 2))[:, :, None]
        pigment *= 1 + ring * [0.62, 0.36, 0.05]
        pigment *= 1 + 0.34 * np.clip(1.7 * (x - y), -1, 1)[:, :, None]
    edge = np.clip((r - 0.365) / 0.074, 0, 1)[:, :, None]
    pigment = pigment * (1 - edge * 0.88) + [0.009, 0.011, 0.012]
    # Break up the inner collarette. In the shade of the canopy the pupils
    # open farther than in the original eye tile.
    az = np.arctan2(y, x)
    rays = 0.09 * np.sin(83 * az + 27 * r) + 0.07 * np.cos(121 * az - 14 * r)
    pigment *= (1 + rays * np.exp(-(((r - 0.32) / 0.087) ** 2)))[:, :, None]
    pupil = np.clip((r - (0.216 if observer else 0.222)) / 0.012, 0, 1)[:, :, None]
    pigment = pigment * pupil + (1 - pupil) * [0.003, 0.003, 0.004]
    edge = np.clip((r - 0.444) / 0.031, 0, 1)[:, :, None]
    sclera = lookup(white, 0.80) * (
        [0.60, 0.655, 0.69] if observer else [0.60, 0.69, 0.74]
    )
    # Both tear ducts are warm. The upper eyelid occludes the iris and sclera.
    corner = np.clip((np.abs(x) - 0.48) / 0.4, 0, 1)[:, :, None]
    sclera = sclera * (1 - corner * [0.06, 0.26, 0.29])
    eye = pigment * (1 - edge) + sclera * edge
    # A faint reflected sky keeps the gaze alive when no lamp hits the cornea.
    glint = np.clip((0.047 - np.hypot(x + 0.148, 0.84 * (y - 0.123))) / 0.018, 0, 1)
    sky = np.exp(-(((x + 0.07) / 0.27) ** 2) - ((y - 0.134 - 0.14 * x) / 0.073) ** 2)
    eye += sky[:, :, None] * [0.011, 0.018, 0.024]
    eye += (np.array([0.68, 0.79, 0.87]) - eye) * 0.69 * glint[:, :, None]
    save(name + "Eye", eye)
print("MAPS_OK")
