"""Resample the CC0 crop onto a single continuous scalp chart."""

from pathlib import Path

import numpy as np
import OpenImageIO as oi

ROOT = Path("build/hero/cast2")
H, W = 512, 1024


def blur(array, axis):
    return (np.roll(array, -1, axis) + 2 * array + np.roll(array, 1, axis)) * 0.25


def save(name, rgb):
    path = str(ROOT / name)
    dst = oi.ImageOutput.create(path)
    dst.open(path, oi.ImageSpec(W, H, 3, oi.UINT8))
    dst.write_image(np.ascontiguousarray(np.clip(rgb, 0, 255), np.uint8))
    dst.close()


def bake():
    raw = np.load(ROOT / "cut.npz")
    faces = raw["faces"]
    p = raw["pos"][faces].mean(1) - [0, 0.148, -0.005]
    uv = raw["uv"].mean(1)
    img = oi.ImageInput.open(str(ROOT / "crop.jpg"))
    tex = img.read_image(format=oi.UINT8)
    img.close()
    u, v = np.floor(uv * tex.shape[1::-1]).astype(int).T
    rgb = tex[v % tex.shape[0], u % tex.shape[1], :3].astype("f")
    x, y, z = p.T
    az = (np.arctan2(x, z) / (2 * np.pi) + 0.5) * W
    radius = np.linalg.norm(p, axis=1)
    lat = np.arcsin(y / radius)
    # At the nape and temples the crop follows the ear, leaving the helix
    # clear. Reject isolated dark pores below the sideburns.
    column = np.floor(az).astype(int) % W
    edge = np.zeros(W) + np.pi / 2
    dark = rgb[:, 0] < 86
    np.minimum.at(edge, column[dark], lat[dark])
    edge = np.median(np.stack([np.roll(edge, i) for i in range(-6, 7)]), 0)
    for _ in range(6):
        edge = blur(edge, 0)
    row = np.rint((np.pi / 2 - lat) / (np.pi / 2 - edge[column]) * (H - 1)).astype(int)
    valid = (row < H) & dark
    cells = row[valid] * W + column[valid]
    weight = np.bincount(cells, minlength=H * W).reshape(H, W)

    def atlas(values):
        sums = np.bincount(cells, weights=values[valid], minlength=H * W).reshape(H, W)
        w = weight.copy()
        for _ in range(9):
            if w.all():
                break
            # Fill texels from progressively broader neighbours.
            for axis in (0, 1):
                a, b = np.roll(sums, 1, axis), np.roll(sums, -1, axis)
                c, d = np.roll(w, 1, axis), np.roll(w, -1, axis)
                if axis == 0:
                    c[0], a[0], d[-1], b[-1] = 0, 0, 0, 0
                holes = (w == 0) & (c + d > 0)
                sums[holes] = ((a + b) / np.maximum(1, c + d))[holes]
                w[holes] = 1
        return np.where(w > 0, sums / np.maximum(w, 1), np.median(values[valid]))

    shade = atlas(rgb[:, 0])
    shape = atlas(radius)
    for _ in range(4):
        shape[1:-1] = blur(blur(shape, 1), 0)[1:-1]
    save("waves.png", shade[:, :, None] * np.array([1.17, 0.89, 0.71]) + 4)
    relief = np.clip((shape - blur(blur(shape, 0), 1)) * 1500, -1, 1) + shade / 74
    normal = np.stack(
        (
            -np.gradient(relief, axis=1),
            np.gradient(relief, axis=0),
            np.ones_like(shape),
        ),
        2,
    )
    save(
        "fibres.png",
        127.5 + 127.5 * normal / np.linalg.norm(normal, axis=2, keepdims=True),
    )
    np.savez(ROOT / "waves.npz", edge=edge, radius=shape)
    print(
        "Crop angles",
        np.round(np.rad2deg(edge[::32])),
        "radius",
        np.percentile(shape, [1, 50, 99]),
    )


if __name__ == "__main__":
    bake()
