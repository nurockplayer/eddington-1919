"""Convert the Vitruvian UDIM head, mouth and eye tiles into portable maps."""

import OpenImageIO as oiio
import numpy as np
from pathlib import Path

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


for name, col in [("Observer", [0.47, 1.05, 1.52]), ("Kit", [0.34, 1.68, 6.3])]:
    pigment = lookup(iris, 2.12) * col
    edge = np.clip((r - 0.365) / 0.074, 0, 1)[:, :, None]
    pigment = pigment * (1 - edge * 0.88) + [0.009, 0.011, 0.012]
    pigment[r < 0.193] = [0.002, 0.002, 0.003]
    edge = np.clip((r - 0.444) / 0.031, 0, 1)[:, :, None]
    sclera = lookup(white, 0.80) * [0.69, 0.80, 0.89]
    save(name + "Eye", pigment * (1 - edge) + sclera * edge)
print("MAPS_OK")
