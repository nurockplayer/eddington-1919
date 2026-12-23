"""Build a Vitruvian portrait in the local coordinate system of the ridge head."""

from itertools import chain, pairwise
from pathlib import Path

import bpy
import numpy as np
from mathutils.kdtree import KDTree

root = Path("build/hero")
src = root / "src"
pivot = np.array([0, 0.0405, 1.5406])
# Intentional contrast. The observer has a longer jaw, heavier brow and a leaner face.
IDENTITY = {
    "Gender_Male": (1, 0.86),
    "BodyType_MesoMorph": (0.35, 0.18),
    "Jaw_Definition": (0.6, 0.33),
    "Jaw_Width": (0.43, 0.08),
    "Jaw_Mandible": (0.19, -0.12),
    "Chin_Width": (0.35, 0.14),
    "Chin_Portrusion": (-0.08, 0.07),
    "Chin_ChinCleft": (0.24, 0.09),
    "Cheeks_BoneDefinition": (0.39, 0.47),
    "Cheeks_BuccalFat": (-0.20, 0.025),
    "Face_FrontalBone_BrowRidge": (0.32, 0.32),
    "Nose_BridgeProminence": (0.21, -0.08),
    "Nose_Tip_Potrusion": (0.08, -0.11),
    "Mouth_Lips_Height": (-0.26, 0.08),
    "Mouth_Lips_Length": (0.23, 0.08),
    "Neck_Girth": (0.38, 0.04),
    "Eyes_EyebrowsAngle": (0.18, 0.08),
    "Eyes_Eyelid_hooded": (0.13, 0.055),
    "Eyes_UpperLidOpenness": (-0.14, -0.12),
    "Generic_Assymetry": (0.32, -0.17),
}
# The observer never quite relaxes: a held frown, one worried brow, narrowed lids.
REST = {
    "Eyebrows_Frown_Left": 0.15,
    "Eyebrows_Frown_Right": 0.24,
    "Eyebrows_InnerBrow_Raised_Left": 0.09,
    "Eyes_Squint": 0.045,
}
ACT = {
    "Open": {"Mouth_Large_Opened": 0.52},
    "Round": {"ow_08": 0.52},
    "Appeal": {
        "Eyebrows_InnerBrow_Raised_Left": 0.53,
        "Eyebrows_InnerBrow_Raised_Right": 0.47,
        "Eyebrows_Raised_Left": 0.29,
        "Jaw_Lower": 0.05,
    },
    "Resolve": {
        "Eyebrows_Frown_Left": 0.65,
        "Eyebrows_Frown_Right": 0.72,
        "Eyes_Squint": 0.33,
    },
    "Relief": {
        "Smile_Lips_Closed_Left": 0.82,
        "Smile_Lips_Closed_Right": 0.63,
        "Cheeks_Raised_Left": 0.43,
        "Cheeks_Raised_Right": 0.4,
    },
    "Doubt": {"Thinking": 0.46, "Sad": 0.37},
    "Blink": {"Eyes_Closed_Max": 1},
}


def step(v):
    u = np.clip(v, 0, 1)
    return u * u * (3 - 2 * u)


def delta(key):
    d = np.load(src / (key + ".npz"))
    a = np.zeros_like(basis)
    a[d["idx"]] = d["delta"]
    return a


def material(name, colour, rough=0.52, texture=None, metal=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    tree = m.node_tree
    bs = tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*colour, 1)
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metal
    if texture:
        t = image(m, texture)
        if colour != (1, 1, 1):
            mult = tree.nodes.new("ShaderNodeMixRGB")
            mult.blend_type = "MULTIPLY"
            mult.inputs[0].default_value = 1
            mult.inputs[2].default_value = (*colour, 1)
            tree.links.new(t, mult.inputs[1])
            t = mult.outputs[0]
        tree.links.new(t, bs.inputs[0])
    return m


def image(m, path, data=False):
    n = m.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(str(path.resolve()), check_existing=True)
    if data:
        n.image.colorspace_settings.name = "Non-Color"
    return n.outputs[0]


def paint(m, tint):
    c = m.color_attributes.new(name="Weather", type="FLOAT_COLOR", domain="POINT")
    c.data.foreach_set("color", np.ascontiguousarray(tint, "f").ravel())


def dye(mat):
    """Cycles counterpart of the vertex colour that Godot multiplies in."""
    tree = mat.node_tree
    bs = tree.nodes.get("Principled BSDF")
    color = tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "Weather"
    mult = tree.nodes.new("ShaderNodeMixRGB")
    mult.blend_type = "MULTIPLY"
    mult.inputs[0].default_value = 1
    tree.links.new(bs.inputs[0].links[0].from_socket, mult.inputs[1])
    tree.links.new(color.outputs[0], mult.inputs[2])
    tree.links.new(mult.outputs[0], bs.inputs[0])


def object3d(name, mesh):
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    return o


def mesh(name, pts, faces, mats, uv=None, ids=None):
    m = bpy.data.meshes.new(name)
    m.from_pydata(pts.tolist(), [], faces)
    m.update()
    m.shade_smooth()
    for mat in mats:
        m.materials.append(mat)
    if ids is not None:
        m.polygons.foreach_set("material_index", np.array(ids, "i"))
    if uv is not None:
        m.uv_layers.new().data.foreach_set("uv", np.ascontiguousarray(uv, "f").ravel())
    return object3d(name, m)


def expressions(o, coords, keys):
    o.shape_key_add(name="Basis")
    for k, d in keys.items():
        key = o.shape_key_add(name=k, from_mix=False)
        key.value = 0.0
        key.data.foreach_set("co", np.ascontiguousarray(coords + d, "f").ravel())


def subset(name, polys, mats, materials, offset=None, extra=None):
    idx, rev = np.unique(
        np.concatenate([f.vertices[:] for f in polys]), return_inverse=True
    )
    rev = iter(rev.ravel().tolist())
    faces = [tuple(next(rev) for _ in f.vertices) for f in polys]
    uv = uvs[np.concatenate([list(f.loop_indices) for f in polys])]
    uv[:, 0] -= np.floor(uv[:, 0])
    xyz = points[idx] - pivot
    if offset is not None:
        xyz -= offset
    slots = [materials[f.material_index] for f in polys]
    if extra:
        co, strips, strip_uv = extra
        faces = faces + [tuple(i + len(xyz) for i in f) for f in strips]
        slots += [len(mats) - 1] * len(strips)
        uv = np.concatenate((uv, strip_uv.reshape(-1, 2)))
        xyz = np.concatenate((xyz, co))
    o = mesh(name, xyz, faces, mats, uv, slots)
    if offset is not None:
        o.location = offset
    return o, idx, faces


def lashes(ids, keys, game):
    """Rows on the lid margins. Each lash takes the motion of the lid under it."""
    rng = np.random.default_rng(383)
    lid = ids[
        np.linalg.norm(np.abs(points[ids] - pivot) - [0.034, 0.096, 0.094], axis=1)
        < 0.026
    ]
    tree = KDTree(len(lid))
    for n, i in enumerate(lid):
        tree.insert(points[i] - pivot, n)
    tree.balance()
    t = np.linspace(0, 1, 4)
    rows, moves = [], []
    # Inner corner, crown and outer corner of each lid, then lash length and lift.
    for a, b, c, count, reach, lift in [
        (
            (0.0215, 0.0957, 0.0925),
            (0.034, 0.1012, 0.0981),
            (0.0455, 0.0927, 0.0935),
            74,
            0.0062,
            1,
        ),
        (
            (0.024, 0.0970, 0.0893),
            (0.034, 0.0999, 0.0875),
            (0.045, 0.0925, 0.0905),
            34,
            0.0032,
            -1,
        ),
    ]:
        for sign in (-1, 1):
            u = np.clip(
                np.linspace(0.03, 0.99, count) + rng.normal(0, 0.005, count), 0, 1
            )
            v = u[:, None]
            a, b, c = np.array([a, b, c])
            root = (
                a * (v - 0.52) * (v - 1) / 0.52
                + b * v * (v - 1) / (0.52 * -0.48)
                + c * v * (v - 0.52) / 0.48
            ) * [sign, -1, 1]
            near = [tree.find_n(p, 4) for p in root]
            src = lid[[[q[1] for q in n] for n in near]]
            w = 1 / (np.array([[q[2] for q in n] for n in near]) + 0.0004)
            w = (w / w.sum(1, keepdims=True))[:, :, None]
            # Seat the idealised arc on the sculpted margin.
            root = 0.2 * root + 0.8 * ((points[src] - pivot) * w).sum(1)
            # Longest past the middle of the lid, and fanning out to both corners.
            size = reach * (0.42 + 0.58 * np.sin(np.pi * u**1.25) ** 0.7)
            size *= rng.uniform(0.72, 1.06, count)
            fan = sign * (u - 0.42) * 1.15 + rng.normal(0, 0.10, count)
            out = np.stack(
                (fan, -0.9 * np.ones(count), 0.12 * lift * np.ones(count)), 1
            )
            out /= np.linalg.norm(out, axis=1, keepdims=True)
            p = root[:, None] + out[:, None] * (size[:, None] * t)[:, :, None]
            p[:, :, 2] += lift * 0.42 * size[:, None] * t**2
            rows.append(p)
            fold = {}
            for k, d in keys.items():
                fold[k] = np.repeat((d[src] * w).sum(1)[:, None], 4, axis=1)
            if lift > 0:
                # A closing lid also rolls its lashes down towards the cheek.
                fold["Blink"][:, :, 2] -= 0.85 * size[:, None] * t
            moves.append(fold)
    p = np.concatenate(rows)
    side = np.cross(np.gradient(p, axis=1), [0, -0.35, 1])
    side /= np.linalg.norm(side, axis=2, keepdims=True)
    side *= (0.00013 if game else 0.00008) * np.linspace(1, 0.12, 4)[None, :, None]
    co, poly, uv = weave(p, side)
    return (co, poly, uv), {
        k: np.repeat(np.concatenate([m[k] for m in moves]).reshape(-1, 3), 2, axis=0)
        for k in keys
    }


def careworn(a):
    """Broad folds at the scale of the mesh. The normal map carries the fine ones."""
    x, y, z = a.T * 1000
    out = np.abs(x)

    def swell(px, pz, wx, wz):
        return np.exp(-(((out - px) / wx) ** 2) - ((z - pz) / wz) ** 2)

    # Tear trough under a small bag, then the fold between the cheek and the mouth.
    push = 0.9 * swell(33, 74, 14, 3.2) - 0.55 * swell(34, 80.5, 11, 2.6)
    line = 20 + 13 * np.clip((50 - z) / 26, 0, 1)
    span = step((z - 16) / 9) * step((55 - z) / 9)
    push += span * 1.3 * np.exp(-(((out - line) / 2.7) ** 2))
    push -= span * 0.8 * np.exp(-(((out - line - 7) / 5) ** 2))
    front = step((-y - 55) / 25)
    # Hollow temples, and a nose that was broken once.
    pull = -1.4 * np.sign(x) * swell(64, 110, 11, 14) * front
    pull += 1.1 * swell(0, 74, 13, 15) * step((-y - 95) / 10)
    push *= front * (1 + 0.16 * np.sign(x))
    return np.stack((pull, push, np.zeros_like(x)), 1) / 1000


def vermilion(x):
    """Upper and lower lip borders at a distance from the midline, in metres."""
    u = np.minimum(np.abs(x) / 0.027, 1.5)
    return 0.0312 - 0.0096 * u**1.7, 0.0129 + 0.0088 * u**2.9


def beard(a):
    """Density of several days of growth, and of the longer moustache."""
    x, y, z = a.T
    x = np.abs(x)
    upper, lower = vermilion(x)
    bare = 1 - step((np.minimum(upper - z, z - lower) + 0.0012) / 0.0016)
    line = 0.027 + 0.64 * x + 0.028 * step((x - 0.054) / 0.017)
    growth = step((line - z) / 0.020)
    growth = growth * step((0.025 - y) / 0.032) * step((0.079 - x) / 0.009)
    growth = growth * step((z + 0.055) / 0.02) * (1 - 0.45 * step((-z - 0.024) / 0.015))
    # Thin patches below the corners of the mouth leave a separate chin tuft.
    growth = growth * (
        1 - 0.5 * np.exp(-(((x - 0.019) / 0.006) ** 2) - ((z - 0.009) / 0.005) ** 2)
    )
    top = 0.0438 - 0.0175 * np.minimum(x / 0.032, 1.3) ** 1.8
    lip = step((z - upper) / 0.002) * step((top - z) / 0.0045)
    lip = lip * step((0.031 - x) / 0.009) * step((-y - 0.083) / 0.012)
    lip = lip * (0.5 + 0.5 * step((x - 0.0006) / 0.0035))
    return np.maximum(growth, 0.75 * lip) * bare, lip * bare


def survey(polys, n):
    """Head-space position of every texel, so that detail lands on real anatomy."""
    chart = np.zeros((n, n, 3), "f")
    hit = np.zeros((n, n), bool)
    for f in polys:
        xyz = points[list(f.vertices)] - pivot
        q = uvs[list(f.loop_indices)] * n - 0.5
        for k in range(1, len(q) - 1):
            a, b, c = q[0], q[k] - q[0], q[k + 1] - q[0]
            area = b[0] * c[1] - b[1] * c[0]
            if abs(area) < 1e-6:
                continue
            tri = q[[0, k, k + 1]]
            x0, y0 = np.maximum(np.floor(tri.min(0)), 0).astype(int)
            x1, y1 = np.minimum(np.ceil(tri.max(0)) + 1, n).astype(int)
            dx = np.arange(x0, x1)[None, :] - a[0]
            dy = np.arange(y0, y1)[:, None] - a[1]
            s = (dx * c[1] - dy * c[0]) / area
            t = (dy * b[0] - dx * b[1]) / area
            inside = (s > -0.02) & (t > -0.02) & (s + t < 1.02)
            spot = xyz[0] + s[inside][:, None] * (xyz[k] - xyz[0])
            spot += t[inside][:, None] * (xyz[k + 1] - xyz[0])
            chart[y0:y1, x0:x1][inside] = spot
            hit[y0:y1, x0:x1] |= inside
    return chart, hit


def fog(n, cell, rng):
    """Smooth value noise in -1..1 with features about one cell wide."""
    grid = rng.uniform(-1, 1, (n // cell + 2, n // cell + 2)).astype("f")
    t = np.arange(n) / cell
    i = t.astype(int)
    f = step(t - i).astype("f")
    rows = grid[i] * (1 - f)[:, None] + grid[i + 1] * f[:, None]
    return rows[:, i] * (1 - f) + rows[:, i + 1] * f


def soften(a, sigma):
    reach = int(np.ceil(2.6 * sigma))
    taps = np.exp(-0.5 * (np.arange(-reach, reach + 1) / sigma) ** 2)
    taps /= taps.sum()
    for axis in (0, 1):
        a = sum(np.float32(w) * np.roll(a, k - reach, axis) for k, w in enumerate(taps))
    return a


def splat(n, row, col, weight):
    """Add weighted points to a map with bilinear coverage."""
    out = np.zeros(n * n, "f")
    r, c = np.floor(row).astype(int), np.floor(col).astype(int)
    fr, fc = row - r, col - c
    for dr, wr in ((0, 1 - fr), (1, fr)):
        for dc, wc in ((0, 1 - fc), (1, fc)):
            at = np.clip(r + dr, 0, n - 1) * n + np.clip(c + dc, 0, n - 1)
            out += np.bincount(at, weight * wr * wc, n * n).astype("f")
    return out.reshape(n, n)


def dots(n, row, col, height, sigma):
    """Round bumps whose peaks have the requested height."""
    return soften(splat(n, row, col, height * 2 * np.pi * sigma**2), sigma)


def display(name):
    im = bpy.data.images.load(str((root / name).resolve()))
    w, h = im.size
    a = np.empty(w * h * 4, "f")
    im.pixels.foreach_get(a)
    bpy.data.images.remove(im)
    return a.reshape(h, w, 4)[:, :, :3].copy()


def publish(name, rgb):
    n = len(rgb)
    raw = bpy.data.images.new(name, n, n)
    rgba = np.ones((n, n, 4), "f")
    rgba[:, :, :3] = np.clip(rgb, 0, 1)
    raw.pixels.foreach_set(rgba.ravel())
    raw.filepath_raw = str((root / name).resolve())
    raw.file_format = "JPEG"
    raw.save(quality=94)
    bpy.data.images.remove(raw)
    return name


# Creases across the front of the face, in millimetres from the midline and above
# the jaw pivot: path, depth, width. The second group is repeated on both sides.
CREASES = [
    ([(-36, 121), (-18, 126), (0, 124.5), (17, 127), (34, 121)], 0.17, 0.9),
    ([(-31, 130), (-12, 133.5), (4, 132), (30, 131)], 0.14, 0.8),
    ([(-20, 139), (0, 140), (23, 138)], 0.09, 0.8),
    ([(-9, 98.5), (0, 96.5), (8, 98.5)], 0.16, 0.8),
    ([(-14, 8.5), (0, 6.6), (14, 8.5)], 0.25, 2.0),
]
PAIRED = [
    ([(6.8, 105), (5.8, 111), (5.2, 118)], 0.30, 1.0),
    ([(50, 92.5), (55, 95), (62, 97.5)], 0.20, 0.7),
    ([(50, 90), (56, 89.5), (63, 89)], 0.22, 0.7),
    ([(49, 87), (54, 84), (60, 80.5)], 0.18, 0.7),
    ([(21, 84), (30, 79.5), (41, 80), (48, 84)], 0.22, 0.9),
    ([(19, 80), (28, 73.5), (40, 71.5)], 0.18, 1.5),
    ([(26, 82), (34, 76.8), (43, 77.5)], 0.11, 0.6),
    ([(19.5, 53), (25, 43), (31, 30), (34.5, 20)], 0.42, 1.5),
    ([(30, 18), (33, 9), (34, 1)], 0.20, 1.3),
]


def complexion(polys, who):
    """Paint age, sun exposure and fine relief in the actor’s own UV chart."""
    kit = who == "Kit"
    n = 2048
    rng = np.random.default_rng(1890 if kit else 1905)
    pos, hit = survey(polys, n)
    x, y, z = [pos[:, :, k] * 1000 for k in range(3)]
    out = np.abs(x)
    front = hit * step((-y - 35) / 30)
    growth, lip = [v.reshape(n, n) * hit for v in beard(pos.reshape(-1, 3))]
    if kit:
        growth.fill(0)
        lip.fill(0)
    upper, lower = vermilion(pos[:, :, 0])
    lips = step((np.minimum(upper * 1000 - z, z - lower * 1000) + 0.7) / 1.8)
    lips = lips * step((-y - 98) / 8)
    # Millimetres per texel along each map axis.
    pitch = [
        np.clip(np.linalg.norm(np.gradient(pos, axis=k), axis=2) * 1000, 0.06, 0.4)
        for k in (1, 0)
    ]

    def zone(px, pz, wx, wz):
        return front * np.exp(-(((out - px) / wx) ** 2) - ((z - pz) / wz) ** 2)

    nose, malar = zone(0, 60, 14, 15), zone(43, 62, 18, 13)
    brow = zone(0, 128, 42, 17)
    broad, mid, small = fog(n, 96, rng), fog(n, 34, rng), fog(n, 14, rng)
    grain = fog(n, 5, rng)

    # Height in millimetres: uneven flesh first, then creases that waver and break.
    calm = front * (1 - lips)
    height = calm * (0.10 * mid + 0.036 * small + 0.013 * grain)
    fold = np.zeros((n, n), "f")
    drift = [0.6 * fog(n, 40, rng), 0.6 * fog(n, 40, rng)]
    paths = [(1, c) for c in CREASES]
    paths += [(sign, c) for c in PAIRED for sign in (-1, 1)]
    for sign, (path, depth, wide) in paths:
        depth *= 0.31 if kit else 0.8
        path = np.array(path, float) * [sign, 1] + rng.normal(0, 0.6, (len(path), 2))
        lo, hi = path.min(0) - 4 * wide, path.max(0) + 4 * wide
        near = (x > lo[0]) & (x < hi[0]) & (z > lo[1]) & (z < hi[1])
        near = np.nonzero(near & (front > 0.1))
        q = np.stack([(a + b)[near] for a, b in zip((x, z), drift)], 1)
        best, along = np.full(len(q), 1e9), np.zeros(len(q))
        for i, (a, b) in enumerate(pairwise(path)):
            t = np.clip((q - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
            gap = np.linalg.norm(q - a - t[:, None] * (b - a), axis=1)
            along = np.where(gap < best, (i + t) / (len(path) - 1), along)
            best = np.minimum(best, gap)
        fade = step(4 * along) * step(4 * (1 - along)) * (0.75 + 0.35 * small[near])
        cut = np.exp(-((best / wide) ** 2)) * fade
        rim = np.exp(-(((best - 2.1 * wide) / wide) ** 2)) * fade
        height[near] += depth * rng.uniform(0.75, 1.2) * (0.3 * rim - cut)
        fold[near] = np.maximum(fold[near], cut * min(1, depth / 0.3))

    # Fine vertical furrows on dry lips.
    furrow = np.sin(2 * np.pi * x / 1.25 + 2.4 * mid + 1.3 * small)
    furrow = lips * (0.5 + 0.5 * furrow) ** 5 * (0.65 + 0.45 * small)
    height -= 0.11 * furrow
    height += lips * 0.03 * grain

    def scatter(count, chance):
        row, col = rng.uniform(0.2, 0.86, count) * n, rng.uniform(0.17, 0.83, count) * n
        keep = rng.random(count) < chance[row.astype(int), col.astype(int)]
        return row[keep], col[keep]

    row, col = scatter(56000, calm * np.clip(0.42 + 0.6 * (nose + malar), 0, 1))
    pores = dots(n, row, col, rng.uniform(0.2, 1, len(row)) ** 2, 1.25)
    height -= 0.055 * pores
    # Humidity stands on the forehead, the temples and the bridge of the nose.
    damp = np.clip(brow + zone(52, 104, 13, 16) + 0.6 * nose, 0, 1) * (1 - lips)
    beads = np.zeros((n, n), "f")
    for count, sigma, tall in [(1500, 2.0, 0.10), (420, 3.4, 0.17)]:
        row, col = scatter(count, damp)
        drop = dots(n, row, col, rng.uniform(0.5, 1, len(row)), sigma)
        height += tall * drop
        beads = np.maximum(beads, drop)

    base = display("relief.jpg") * 2 - 1
    slope = [
        1.5 * base[:, :, k] / np.maximum(base[:, :, 2], 0.2)
        - np.gradient(height, axis=1 - k) / pitch[k]
        for k in (0, 1)
    ]
    del base
    normal = np.stack((slope[0], slope[1], np.ones_like(height)), 2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    relief = publish(who + "Relief.jpg", 0.5 * normal + 0.5)
    del normal, slope, height

    # Sun, fatigue and dirt, multiplied in linear light.
    tone = display("skin.jpg") ** 2.2

    def stain(amount, rgb):
        for k in range(3):
            tone[:, :, k] *= 1 - amount * rgb[k]

    ruddy = nose + 0.85 * malar + 0.35 * brow + 0.3 * zone(0, -8, 15, 8)
    stain(np.clip(ruddy * (0.7 + 0.45 * mid + 0.25 * broad), 0, 1), [0.02, 0.17, 0.18])
    # Cooler half tones on the jaw, more blood near the lid and ear rims.
    stain(front, [0.075, -0.015, -0.085])
    stain(zone(32, 84, 16, 3.8), [0.09, 0.18, 0.11])
    stain(zone(35, 94, 18, 5), [-0.10, 0.06, 0.08])
    stain(zone(44, 26, 20, 19), [0.09, 0.035, -0.025])
    stain(front * (0.6 * broad + 0.4 * mid), [0.07, 0.09, 0.09])
    stain(front * (0.6 * small + 0.4 * grain), [0.045, 0.075, 0.08])
    for count, sigma in [(420, 2.4), (90, 5.5)]:
        row, col = scatter(count, np.clip(malar + nose + 0.7 * brow, 0, 1))
        spots = dots(n, row, col, rng.uniform(0.25, 1, len(row)), sigma)
        stain(np.minimum(spots, 1), [0.20, 0.30, 0.36])
    if kit:
        # A scatter of sun freckles across the nose and high on the cheeks.
        row, col = scatter(5200, np.clip(malar + zone(0, 72, 18, 8), 0, 1))
        specks = dots(n, row, col, rng.uniform(0.1, 1, len(row)), 3.0)
        stain(np.minimum(specks, 1), [0.18, 0.36, 0.48])
    grime = step((broad + 0.6 * small + 0.3 * mid - 0.25) / 0.7)
    grime = grime * np.clip(
        zone(56, 100, 17, 30) + zone(50, 40, 20, 22) + 0.5 * brow, 0, 1
    )
    stain(grime, [0.055, 0.08, 0.1])
    stain(fold, [0.12, 0.16, 0.17])
    stain(np.minimum(pores, 1), [0.13, 0.17, 0.18])
    # Chapped brown-rose lips instead of an even magenta.
    stain(lips, [0.06, -0.13, 0.12])
    stain(furrow, [0.26, 0.34, 0.34])
    flake = lips * step((small + 0.7 * grain - 0.55) / 0.5)
    stain(flake, [-0.16, -0.24, -0.24])

    # Skin darkened by the follicles, then the lying hairs drawn one by one.
    shade = np.clip(growth * (0.88 + 0.22 * mid + 0.12 * broad), 0, 1)
    stain(shade, [0.37, 0.31, 0.26])
    stain(lip, [0.20, 0.18, 0.15])
    count = 0 if kit else 72000
    row = rng.uniform(0.08, 0.68, count) * n
    col = rng.uniform(0.03, 0.97, count) * n
    at = row.astype(int), col.astype(int)
    keep = rng.random(count) < growth[at] * (0.85 + 0.25 * mid[at])
    row, col = row[keep], col[keep]
    at = row.astype(int), col.astype(int)
    size = rng.uniform(0.7, 2.1, len(row))
    lean = np.sign(x[at]) * 0.22 + rng.normal(0, 0.28, len(row))
    t = np.linspace(0, 1, 18)[:, None]
    rows = row - t * size / pitch[1][at]
    cols = col + t * size * lean / pitch[0][at]
    ink = np.broadcast_to(1.15 * (1 - 0.6 * t), rows.shape)
    ink = 1 - np.exp(-splat(n, rows.ravel(), cols.ravel(), ink.ravel()))
    for k, dark in enumerate((0.030, 0.019, 0.013)):
        tone[:, :, k] += (dark - tone[:, :, k]) * 0.8 * ink
    colour = publish(who + "Skin.jpg", np.maximum(tone, 0) ** (1 / 2.2))
    tone = None  # Release the full colour chart before resizing the gloss layers.

    # Matt cheeks and beard, some oil on the nose and forehead, glossy drops.
    half = n // 2

    def shrink(a):
        return a.reshape(half, 2, half, 2).mean(axis=(1, 3))

    sheen = display("rough.jpg")[:, :, 0] * 0.55 + 0.31
    sheen += shrink(0.05 * mid + 0.03 * grain + 0.09 * growth + 0.06 * grime)
    sheen -= shrink(
        0.11 * nose + 0.11 * brow * (1 + broad) + 0.065 * malar + 0.07 * damp
    )
    wet = shrink(lips)
    sheen += (0.47 + 0.16 * shrink(flake) - sheen) * wet
    sheen += (0.17 - sheen) * shrink(step((beads - 0.3) / 0.4))
    gloss = publish(
        who + "Rough.jpg", np.repeat(np.clip(sheen, 0.16, 0.91)[:, :, None], 3, axis=2)
    )
    print("WEATHER", int(hit.sum()), len(row), flush=True)
    return [colour, relief, gloss]


def planes(a, kit):
    """Broad modelling in millimetres. Leave the lip seam and orbital rim alone."""
    x, y, z = a.T * 1000
    lateral = np.abs(x)
    front = step((-y - 31) / 39)

    def pad(px, pz, wx, wz):
        return np.exp(-(((lateral - px) / wx) ** 2) - ((z - pz) / wz) ** 2)

    # A fuller malar pad above a shallow hollow, not a single flat cheek.
    ridge = pad(46, 69, 17, 10)
    hollow = pad(49, 42, 16, 17)
    jaw = pad(53, 8, 20, 24) * step((25 - y) / 36)
    chin = pad(0, -9, 23, 13)
    brow = pad(26, 111, 20, 8)
    side = ridge * front * 1.45 + jaw * (-3.6 if kit else 1.4)
    side -= (0.45 if kit else 1.75) * hollow * front
    side += (0.9 if kit else -1.0) * pad(6, 56, 6, 9) * front
    forward = (1.9 if kit else 2.3) * ridge + (0.4 if kit else 1.45) * brow
    forward += (0.65 if kit else 1.95) * chin - (0.35 if kit else 2.1) * hollow
    # A softer chin and a slightly upturned tip distinguish Kit in profile.
    tip = pad(0, 57, 12, 10) * step((-y - 100) / 17)
    rise = (1.65 if kit else -0.45) * tip + (2.0 if kit else -0.8) * chin * front
    return np.stack((side * np.sign(x), -forward * front, rise), 1) / 1000


def polish(face, coords, motion):
    """One Catmull-Clark step, using the same weights for all deltas.

    Work on relative displacements directly so that the blink and mouth
    opening cannot be baked into another cue. Keep the enamel and lash strips
    at their original resolution. Only refine the skin and waterline.
    """
    m = face.data
    tint = np.empty((len(coords), 4), "f")
    m.color_attributes["Weather"].data.foreach_get("color", tint.ravel())
    data = np.column_stack([coords, tint, *motion.values()])
    uv = np.empty((len(m.loops), 2), "f")
    m.uv_layers.active.data.foreach_get("uv", uv.ravel())
    patches = [p for p in m.polygons if p.material_index in (0, 2)]
    ids = np.concatenate([p.vertices[:] for p in patches])
    corners = uv[np.concatenate([list(p.loop_indices) for p in patches])]
    sizes = np.array([len(p.vertices) for p in patches])
    start = sizes.cumsum() - sizes
    owner = np.repeat(np.arange(len(sizes)), sizes)
    after = np.arange(len(ids)) + 1
    after[start + sizes - 1] = start
    before = np.argsort(after)
    pairs = np.sort(np.stack([ids, ids[after]], axis=1), axis=1)
    edges, edge_id, count = np.unique(
        pairs, axis=0, return_inverse=True, return_counts=True
    )
    edge_id = edge_id.ravel()

    def centres(a):
        return np.add.reduceat(a, start, axis=0) / sizes[:, None]

    # Interior edge points average their endpoints and the two face points.
    # Keep boundary vertices fixed where the face meets another surface.
    centres3 = centres(data[ids])
    ends = data[edges].sum(axis=1)
    middle = ends.copy()
    np.add.at(middle, edge_id, centres3[owner])
    middle[count != 2] = 2 * ends[count != 2]
    n = np.bincount(ids, minlength=len(data))[:, None]
    accum = np.zeros_like(data)
    np.add.at(accum, ids, centres3[owner] + ends[edge_id])
    mask = n[:, 0] >= 3
    mask[edges[count != 2]] = False
    degree = n[mask]
    data[mask] += (accum[mask] / degree - 3 * data[mask]) / degree
    refined = np.vstack([data, 0.25 * middle, centres3])
    e = edge_id + len(data)
    quads = np.column_stack([ids, e, owner + len(data) + len(edges), e[before]])
    tex = (corners + corners[after]) * 0.5
    chart = np.stack([corners, tex, centres(corners)[owner], tex[before]], axis=1)
    faces = quads.tolist()
    slots = np.repeat([p.material_index for p in patches], sizes).tolist()
    flat = [p for p in m.polygons if p.material_index not in (0, 2)]
    faces.extend(p.vertices[:] for p in flat)
    slots.extend(p.material_index for p in flat)
    flat_uv = uv[np.concatenate([list(p.loop_indices) for p in flat])]
    chart = np.vstack((chart.reshape(-1, 2), flat_uv))
    detail = mesh("Closeup", refined[:, :3], faces, list(m.materials), chart, slots)
    paint(detail.data, refined[:, 3:7])
    cues = dict(zip(motion, np.split(refined[:, 7:], len(motion), axis=1)))
    expressions(detail, refined[:, :3], cues)
    bpy.data.objects.remove(face, do_unlink=True)
    detail.name = "Performance"
    print("POLISHED", len(refined), list(cues), flush=True)
    return detail


def cast_profile(a, kit):
    """Transfer the broad relief. Keep the moving lid margins and lip seal."""
    depth = np.load(root / "cast2" / "cut.npz")["depth"]
    x, y, z = a.T * 1000
    u = np.clip(np.rint(x + 100).astype(int), 0, 200)
    v = np.clip(np.rint(z + 70).astype(int), 0, 289)
    target = depth[v, u]
    front = step((-y - 53) / 32) * step((z + 32) / 18) * step((152 - z) / 38)
    front *= step((68 - abs(x)) / 11) * step((target - 55) / 22)
    orbit = step((abs(z - 94) - 10) / 12) + step((abs(abs(x) - 32) - 20) / 8)
    lips = step((abs(z - 23) - 9) / 12) + step((abs(x) - 24) / 11)
    front *= np.minimum(1, orbit) * np.minimum(1, lips)
    move = np.clip(target + y, -10, 10) * front * (0.32 if kit else 0.68)
    return np.stack((np.zeros_like(x), -move, np.zeros_like(x)), 1) / 1000


def crop(face, kit):
    """Fit the donor's asymmetric hairline, volume and grain over the scalp."""
    from mathutils.bvhtree import BVHTree

    raw = np.load(root / "cast2" / "waves.npz")
    rim, radii = raw["edge"], raw["radius"]
    cols, rows = 256, 75
    u, v = np.meshgrid(np.arange(cols) / cols, np.linspace(0, 1, rows))
    theta = (u - 0.5) * 2 * np.pi
    col = np.rint((-u if kit else u) * len(rim)).astype(int) % len(rim)
    brow = np.maximum(0, np.cos(theta)) ** 4
    edge = rim[col] - (0.042 if kit else 0.067) * brow
    edge += (0.064 + 0.044 * np.sin(13 * theta)) * np.exp(
        -(((abs(theta) - 1.21) / 0.36) ** 2)
    )
    # Stagger the fine ends, then turn the last ring into the scalp.
    edge += 0.013 * np.sin(49 * theta) + 0.009 * np.sin(94 * theta + 0.8)
    lat = edge + (np.pi * 0.5 - edge) * v
    ray = np.stack(
        (np.sin(theta) * np.cos(lat), -np.cos(theta) * np.cos(lat), np.sin(lat)), 2
    )
    dist = radii[np.rint((1 - v) * (len(radii) - 1)).astype(int), col]
    origin = np.array([0, -0.011, 0.092])
    bvh = BVHTree.FromPolygons(
        [p.co[:] for p in face.data.vertices],
        [p.vertices[:] for p in face.data.polygons if p.material_index == 0],
    )

    def scalp(direction):
        hit = bvh.ray_cast(origin, direction, 0.16)[3]
        return hit if hit is not None else 0.075

    skin = np.array([scalp(d) for d in ray.reshape(-1, 3)]).reshape(u.shape)
    # Close undercoat. The fine guides supply the volume above it. Clamp
    # excess relief near the crown where azimuth samples converge.
    wave = 0.0024 + 0.0014 * np.tanh((dist - 0.1) / 0.016)
    wave += 0.0008 * brow
    length = skin - 0.0016 + step(v / 0.105) * (0.0016 + wave)
    xyz = origin + ray * length[:, :, None]
    xyz[-1] = xyz[-1].mean(0)
    verts = np.vstack((xyz[:-1].reshape(-1, 3), xyz[-1, 0]))
    faces, texture = [], []
    for j in range(rows - 1):
        for i in range(cols):
            k = j * cols + i
            nxt = j * cols + (i + 1) % cols
            ids = (
                [k, nxt, nxt + cols, k + cols]
                if j < rows - 2
                else [k, nxt, len(verts) - 1]
            )
            faces.append(ids)
            for a, b in [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)][: len(ids)]:
                texture.append((1 - a / cols if kit else a / cols, b / (rows - 1)))
    cap = material("Rain comb", (1, 1, 1), 0.79, root / "cast2" / "waves.png")
    tree = cap.node_tree
    nm = tree.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.54
    tree.links.new(image(cap, root / "cast2" / "fibres.png", True), nm.inputs["Color"])
    tree.links.new(nm.outputs[0], tree.nodes.get("Principled BSDF").inputs["Normal"])
    cut = mesh("Crown", verts, faces, [cap], texture)
    tint = np.ones((len(verts), 4))
    tint[:, :3] = [1.0, 0.74, 0.54] if kit else [0.74, 0.8, 0.84]
    tint[:, :3] *= 0.42
    paint(cut.data, tint)
    # Fine hair overlaps the uneven edge of the undercoat. Trace the actual
    # skull so the sideburns turn in above the ears instead of hanging in air.
    rng = np.random.default_rng(276 if kit else 707)
    n = 1280
    angle = rng.uniform(-np.pi, np.pi, n)
    side = np.sign(angle)
    t = np.linspace(0, 1, 8)
    hairline = np.interp(angle, theta[0], edge[0])
    length = rng.uniform(0.10, 0.25, n)
    sweep = rng.uniform(0.018, 0.095, n) * side
    sweep *= 1 - 1.7 * np.exp(-(((np.abs(angle) - 1.25) / 0.28) ** 2))
    a = angle[:, None] + sweep[:, None] * (t + 0.18 * np.sin(np.pi * t))
    top = hairline + length * rng.uniform(0.25, 0.78, n)
    h = top[:, None] - length[:, None] * t
    d = np.stack((np.sin(a) * np.cos(h), -np.cos(a) * np.cos(h), np.sin(h)), 2)
    r = np.array([scalp(q) for q in d.reshape(-1, 3)]).reshape(n, -1)
    r += (0.0006 + 0.0028 * np.sin(t * np.pi)) * rng.uniform(0.65, 1.12, (n, 1))
    valid = (np.abs(np.diff(r, axis=1)).max(axis=1) < 0.005) & (np.abs(angle) > 0.54)
    part = comb(scalp, origin, theta[0], edge[0], kit, rng)
    return (origin + d * r[:, :, None])[valid], d[valid], part


def build(who, game):
    global basis, points, uvs
    kit = who == "Kit"
    with bpy.data.libraries.load(str((src / "char.blend").resolve())) as (_, data):
        data.objects = ["cm_vitruvian"]
    original = data.objects[0]
    m = original.data
    basis = np.array([v.co[:] for v in m.vertices])
    uvs = np.empty((len(m.loops), 2), "f")
    m.uv_layers["VitruvianUV.UDIM"].data.foreach_get("uv", uvs.ravel())
    points = basis + sum(delta(k) * v[kit] for k, v in IDENTITY.items())
    keys = {
        name: sum(delta(k) * weight for k, weight in recipe.items())
        for name, recipe in ACT.items()
    }
    polys = [
        f
        for f in m.polygons
        if f.material_index in (1, 7)
        or (f.material_index == 4 and uvs[f.loop_start, 0] < 1 and f.center.z > 1.46)
    ]
    surface = np.unique([v for f in polys if f.material_index == 4 for v in f.vertices])
    points[surface] += cast_profile(points[surface] - pivot, kit)
    points[surface] += planes(points[surface] - pivot, kit)
    flesh = [f for f in polys if f.material_index == 4]
    if not kit:
        points = points + sum(delta(k) * v for k, v in REST.items())
        ids = np.unique([v for f in flesh for v in f.vertices])
        points[ids] += 0.82 * careworn(points[ids] - pivot)
        # The lids start lower, so a full blink has less far to travel.
        lid = step((points[:, 2:] - pivot[2] - 0.080) / 0.006)
        keys["Blink"] = (
            keys["Blink"]
            + 0.07 * delta("Eyes_UpperLidOpenness")
            - REST["Eyes_Squint"] * delta("Eyes_Squint") * lid
        )
    else:
        keys["Blink"] += 0.10 * delta("Eyes_UpperLidOpenness")
    maps = complexion(flesh, who)
    skin = material("Complexion", (1, 1, 1), 0.49, root / maps[0])
    tree = skin.node_tree
    bs = tree.nodes.get("Principled BSDF")
    nm = tree.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.64 if kit else 0.95
    tree.links.new(image(skin, root / maps[1], True), nm.inputs["Color"])
    tree.links.new(nm.outputs[0], bs.inputs["Normal"])
    if not game:
        tree.links.new(image(skin, root / maps[2], True), bs.inputs["Roughness"])
        bs.inputs["Specular IOR Level"].default_value = 0.32
        bs.inputs["Subsurface Weight"].default_value = 0.18
        bs.inputs["Subsurface Scale"].default_value = 0.003
    mouth = material("Enamel", (1, 1, 1), 0.34, root / "mouth.jpg")
    tear = material("Waterline", (0.31, 0.09, 0.066), 0.18)
    mats, fringe, fold = [skin, mouth, tear], None, {}
    # Damp skin breaks up its sheen between the forehead, nose and cheeks.
    bs.inputs["Specular IOR Level"].default_value = 0.32
    if game:
        split = tree.nodes.new("ShaderNodeSeparateColor")
        tree.links.new(image(skin, root / maps[2], True), split.inputs[0])
        tree.links.new(split.outputs[1], bs.inputs["Roughness"])
    if not game and not kit:
        bs.inputs["Subsurface Weight"].default_value = 0.28
    wet = tear.node_tree.nodes.get("Principled BSDF")
    wet.inputs["Roughness"].default_value = 0.06
    mats.append(
        material("Lash", (0.023, 0.012, 0.007) if kit else (0.013, 0.008, 0.006), 0.5)
    )
    keys["LookUp"] = 0.52 * delta("Eyes_UpperLidOpenness")
    fringe, fold = lashes(surface, keys, game)
    face, idx, _ = subset("Performance", polys, mats, {4: 0, 1: 1, 7: 2}, extra=fringe)
    motion = {name: a[idx] for name, a in keys.items()}
    coords = points[idx] - pivot
    if fringe:
        coords = np.concatenate((coords, fringe[0]))
        motion = {k: np.concatenate((v, fold[k])) for k, v in motion.items()}
    if not game:
        expressions(face, coords, motion)
    patina(face, idx, {k: keys[k] for k in ACT}, kit, game)
    ocular = material("Limball", (1, 1, 1), 0.18, root / (who + "Eye.jpg"))
    ocular.node_tree.nodes.get("Principled BSDF").inputs["IOR"].default_value = 1.385
    # A tear film gives a small sharp catchlight.
    ocular.node_tree.nodes.get("Principled BSDF").inputs[
        "Roughness"
    ].default_value = 0.07
    for sign, label in [(-1, "EyeA"), (1, "EyeB")]:
        polys = [
            f for f in m.polygons if f.material_index == 3 and f.center.x * sign > 0
        ]
        offset = points[list({v for f in polys for v in f.vertices})]
        center = (offset.min(0) + offset.max(0)) * 0.5 - pivot
        eye, ids, _ = subset(label, polys, [ocular], {3: 0}, center)
        uv = np.array(
            [(v.co.x / 0.027 + 0.5, v.co.z / 0.027 + 0.5) for v in eye.data.vertices]
        )
        eye.data.uv_layers.active.data.foreach_set(
            "uv", np.array(uv[[i.vertex_index for i in eye.data.loops]], "f").ravel()
        )
        # Occlusion in the corners and beneath the upper lid seats the globe.
        v = np.array([v.co[:] for v in eye.data.vertices])
        v /= np.linalg.norm(v, axis=1, keepdims=True)
        shade = 0.46 * step((np.arccos(np.clip(-v[:, 1], -1, 1)) - 0.52) / 0.6)
        shade += 0.34 * step((v[:, 2] - 0.07) / 0.3)
        tint = np.ones((len(v), 4))
        tint[:, :3] -= shade[:, None] * [0.92, 1.03, 1.08]
        paint(eye.data, tint)
        eye.modifiers.new("Corneal arc", "SUBSURF").render_levels = 2
        if game:
            bpy.context.view_layer.objects.active = eye
            bpy.ops.object.modifier_apply(modifier="Corneal arc")
        else:
            film = ocular.node_tree.nodes.get("Principled BSDF")
            film.inputs["Coat Weight"].default_value = 1
            film.inputs["Coat Roughness"].default_value = 0.02

    if not game:
        dye(ocular)
        face.modifiers.new("Epidermis", "SUBSURF").render_levels = 2
    print("HEAD", who, len(idx), len(polys), flush=True)
    if game:
        face = polish(face, coords, motion)
    hair(who, game, face)

    bpy.data.objects.remove(original, do_unlink=True)
    return face


def guides(key, n):
    d = np.load(src / (key + ".npz"))
    counts = d["cnt"].astype(int)
    starts = np.cumsum(counts) - counts
    return d["data"][
        starts[:, None]
        + np.rint((counts - 1)[:, None] * np.linspace(0, 1, n)).astype(int)
    ]


attachments = {}


def set_expression(weights):
    # In the still rig, retain the full curve density and follow the same
    # barycentric root displacement used by the exported realtime ribbons.
    for name, (neutral, keys) in attachments.items():
        co = neutral.copy()
        for key, value in weights.items():
            co += keys[key][:, None] * value
        cv = bpy.data.objects[name].data
        cv.attributes["position"].data.foreach_set("vector", co.astype("f").ravel())
        cv.update_tag()


def strands(name, p, width, mat):
    cv = bpy.data.hair_curves.new(name)
    obj = object3d(name, cv)
    cv.add_curves([p.shape[1]] * len(p))
    cv.attributes["position"].data.foreach_set("vector", p.astype("f").ravel())
    r = cv.attributes.get("radius") or cv.attributes.new("radius", "FLOAT", "POINT")
    radii = np.multiply.outer(
        np.broadcast_to(width, len(p)), np.linspace(1, 0.11, p.shape[1]) ** 0.68
    )
    r.data.foreach_set("value", radii.astype("f").ravel())
    if name == "Sweep":
        tree = mat.node_tree
        shader = tree.nodes.new("ShaderNodeBsdfHairPrincipled")
        shader.model = "CHIANG"
        shader.parametrization = "MELANIN"
        damp = tree.nodes.get("Principled BSDF").inputs[0].default_value[0] < 0.05
        shader.inputs["Melanin"].default_value = 0.46
        shader.inputs["Melanin Redness"].default_value = 0.34 if damp else 0.58
        if damp:
            # Rain-dark chestnut, deepest at the root and a little sunned at the tip.
            strand = tree.nodes.new("ShaderNodeHairInfo")
            grade = tree.nodes.new("ShaderNodeMapRange")
            grade.inputs[3].default_value = 0.95
            grade.inputs[4].default_value = 0.83
            tree.links.new(strand.outputs["Intercept"], grade.inputs[0])
            tree.links.new(grade.outputs[0], shader.inputs["Melanin"])
        shader.inputs["Random Color"].default_value = 0.18
        shader.inputs["Roughness"].default_value = 0.31 if damp else 0.35
        tree.links.new(shader.outputs[0], tree.nodes.get("Material Output").inputs[0])
    cv.materials.append(mat)
    cv.update_tag()
    return obj


def weave(p, side):
    n = p.shape[1]
    co = np.stack((p + side, p - side), axis=2).reshape(-1, 3)
    start = np.arange(len(co)).reshape(len(p), -1)[:, :-2:2].ravel()
    # Wound to face away from the head, so authored normals are kept in Godot.
    poly = (start[:, None] + [0, 2, 3, 1]).tolist()
    strip_uv = np.stack(
        (np.tile([0.0, 1.0], n), np.repeat(np.linspace(0, 1, n), 2)), axis=1
    )
    return co, poly, strip_uv[np.array(poly) % (n * 2)]


def eyebrows(face, kit, game):
    """Root the brow fan on the actual sculpt. Each follicle follows its triangle."""
    from mathutils.bvhtree import BVHTree

    rng = np.random.default_rng(584 if kit else 822)
    m = face.data
    m.calc_loop_triangles()
    triangles = np.array(
        [f.vertices[:] for f in m.loop_triangles if f.material_index == 0]
    )
    verts = np.array([v.co[:] for v in m.vertices])
    tree = BVHTree.FromPolygons(verts.tolist(), triangles.tolist(), all_triangles=True)
    count = 468 if kit else 540
    sign = np.repeat([-1, 1], count)
    n = len(sign)
    u = rng.beta(1.38, 1.5, n)
    out = 9.2 + 43.4 * u + (1.75 if kit else 0) + rng.normal(0, 0.65, n)
    inner = 1 - step(u / 0.31)
    level = np.clip(rng.normal(0, 0.58, n), -1.42, 1.42)
    bow = 108.4 + 4.0 * np.sin(2.58 * u) - 6.2 * u**5
    bow += 0.68 * sign * np.sin(4.2 * u + 0.25) + (0.8 if kit else -0.7)
    z = bow + (4.20 if kit else 4.55) * (1 - 0.51 * u) * level - 1.7 * inner
    # Inner hairs grow upwards. On the outer arch the two edges meet.
    curl = rng.uniform(0.44, 1.68, n)
    reach = rng.uniform(3.2, 8.0, n) * (1 - 0.51 * inner)
    rise = 4.4 * inner + 1.3 - 3.9 * u**2 - 2.85 * level + rng.normal(0, 0.81, n)
    t = np.linspace(0, 1, 5)
    x = sign[:, None] * (out[:, None] + reach[:, None] * t**1.19)
    z = z[:, None] + rise[:, None] * t + curl[:, None] * np.sin(t * np.pi)
    hits = [
        tree.ray_cast((a * 0.001, -0.2, b * 0.001), (0, 1, 0))
        for a, b in zip(x.ravel(), z.ravel())
    ]
    p = np.array([q[0][:] for q in hits]).reshape(n, -1, 3)
    up = np.array([q[1][:] for q in hits]).reshape(p.shape)
    roots = triangles[[q[2] for q in hits[:: len(t)]]]
    a, b, c = verts[roots].transpose(1, 0, 2)

    def area(v, w):
        return np.linalg.norm(np.cross(v, w), axis=1)

    q = p[:, 0]
    weights = np.stack([area(b - q, c - q), area(c - q, a - q), area(a - q, b - q)], 1)
    weights /= weights.sum(1, keepdims=True)
    moves = {}
    for key in m.shape_keys.key_blocks[1:]:
        co = np.empty_like(verts, dtype="f")
        key.data.foreach_get("co", co.ravel())
        moves[key.name] = ((co - verts)[roots] * weights[:, :, None]).sum(1)
    height = (
        rng.uniform(0.00035, 0.00127, (n, 1)) * np.sin(t * 2.64) + 0.00023 * t - 0.00012
    )
    p += up * height[:, :, None]
    mat = material(
        "Umber", (0.060, 0.026, 0.012) if kit else (0.032, 0.015, 0.008), 0.73
    )
    if not game:
        attachments["Brows"] = p, moves
        strands("Brows", p, 0.000062, mat)
        return
    side = np.cross(np.gradient(p, axis=1), up)
    side /= np.linalg.norm(side, axis=2, keepdims=True) + 1e-12
    widths = rng.uniform(0.000061, 0.000138, (n, 1)) * (1 - 0.31 * u[:, None])
    co, poly, uv = weave(p, side * (widths * [0.61, 1, 0.8, 0.51, 0.06])[:, :, None])
    obj = mesh("Brows", co, poly, [mat], uv)
    tint = np.ones((n, len(t), 2, 4))
    tint[:, :, :, :3] = (
        rng.uniform(0.32, 0.95, (n, 1, 1, 1))
        * np.linspace(0.6, 1, len(t))[None, :, None, None]
    )
    paint(obj.data, tint.reshape(-1, 4))
    expressions(
        obj, co, {k: np.repeat(v, len(t) * 2, axis=0) for k, v in moves.items()}
    )


def wet_fibre_map(mat, hue, who):
    """Four locks of falling density share an atlas: sheet, lock, wisp, flyaway."""
    size, tile = 512, 128
    y, x = np.mgrid[0 : 1 : size * 1j, -1 : 1 : tile * 1j]
    rng = np.random.default_rng(1919)
    colour = np.empty((size, size, 4))
    bend = np.zeros((size, size, 3))
    for k, (count, shortest) in enumerate(
        [(36, 0.74), (27, 0.52), (15, 0.36), (6, 0.45)]
    ):
        # Uncovered texels keep a hair colour, so mipmaps never bleed a pale halo.
        rgb = np.ones((size, tile, 3)) * hue * 0.62
        cover = np.zeros((size, tile))
        lean = np.zeros((size, tile))
        for u in rng.permutation(np.linspace(-0.93, 0.93, count)):
            # Water draws the fibres together towards the tip of the lock.
            centre = (u + rng.normal(0, 0.03)) * (1 - 0.5 * y**1.7)
            centre += 0.05 * y * np.sin(4.6 * y + rng.uniform(0, 6.3))
            wide = rng.uniform(0.032, 0.074) * (1 - 0.55 * y)
            end = 1 - (1 - shortest) * rng.random() * (0.35 + 0.65 * abs(u))
            across = (x - centre) / wide
            edge = np.clip((1 - np.abs(across)) * wide * tile / 2 + 0.5, 0, 1)
            edge *= np.clip((end - y) * 24, 0, 1)
            edge *= np.clip((y - 0.07 * rng.random() * abs(u)) * 40 + 0.5, 0, 1)
            pigment = hue * rng.uniform(0.62, 1.34)
            if rng.random() < 0.13:
                pigment = pigment * [1.42, 1.25, 1.08]
            round_ = 1 - 0.38 * np.clip(across, -1, 1) ** 2
            shade = (round_ * (0.44 + 0.62 * y**0.8))[:, :, None] * pigment
            rgb += (shade - rgb) * edge[:, :, None]
            lean += (np.clip(across, -1, 1) * 0.44 - lean) * edge
            cover = np.maximum(cover, edge)
        cols = slice(k * tile, (k + 1) * tile)
        colour[:, cols, :3] = np.clip(rgb, 0, 1) ** (1 / 2.2)
        colour[:, cols, 3] = cover
        bend[:, cols, 0] = lean
    bend[:, :, 2] = np.sqrt(1 - bend[:, :, 0] ** 2)
    relief = np.ones((size, size, 4))
    relief[:, :, :3] = 0.5 + 0.5 * bend
    for name, pixels in [("fibre", colour), ("fibre_relief", relief)]:
        name = who + name
        raw = bpy.data.images.new(name, size, size, alpha=True)
        raw.pixels.foreach_set(np.ascontiguousarray(pixels, "f").ravel())
        raw.filepath_raw = str((root / (name + ".png")).resolve())
        raw.file_format = "PNG"
        raw.save()
        bpy.data.images.remove(raw)
    tree = mat.node_tree
    bs = tree.nodes.get("Principled BSDF")
    albedo = image(mat, root / (who + "fibre.png"))
    tree.links.new(albedo, bs.inputs[0])
    clip = tree.nodes.new("ShaderNodeMath")
    clip.operation = "GREATER_THAN"
    clip.inputs[1].default_value = 0.42
    tree.links.new(albedo.node.outputs[1], clip.inputs[0])
    tree.links.new(clip.outputs[0], bs.inputs["Alpha"])
    nm = tree.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.42
    tree.links.new(
        image(mat, root / (who + "fibre_relief.png"), True), nm.inputs["Color"]
    )
    tree.links.new(nm.outputs[0], bs.inputs["Normal"])


def comb(scalp, origin, theta, edge, kit, rng):
    """Comb a long and a short bank away from the part, then down the nape.
    Longitude runs ear to ear. Latitude travels from hairline to nape.
    A lock has a shared bend and trim, but separate roots, tips and flyaways.
    """
    t = np.linspace(0, 1, 8)[None, :]
    arch = np.sin(np.pi * t)
    banks = []

    def gather(d, lift, stray, group):
        radius = np.array([scalp(q) for q in d.reshape(-1, 3)]).reshape(d.shape[:2])
        # Avoid spanning the gap between the rim of an ear and the skull.
        valid = (np.abs(np.diff(radius, axis=1)).max(axis=1) < 0.014) & (
            radius.min(1) > 0.075
        )
        h = lift * arch**0.74 + 0.0031 * t
        h += stray * (0.0038 * t + 0.0024 * arch)
        r = radius + h
        r[:, 1:-1] = 0.25 * r[:, :-2] + 0.5 * r[:, 1:-1] + 0.25 * r[:, 2:]
        offset = banks[-1][3].max() + 1 if banks else 0
        banks.append(
            (
                origin + d[valid] * r[valid, :, None],
                d[valid],
                stray[valid, 0],
                group[valid, 0] + offset,
            )
        )

    def population(count, fibres):
        group = np.repeat(np.arange(count), fibres)[:, None]

        def bundle(a, b):
            return rng.uniform(a, b, (count, 1))[group[:, 0]]

        def grain(scale):
            return rng.normal(0, scale, group.shape)

        return group, bundle, grain

    for side, count in [(-1, 272), (1, 143)]:
        group, bundle, grain = population(count, 9)

        stray = rng.random(group.shape) < 0.046
        # Close, higher part on Kit. The observer's wet front falls to his right.
        seam = 0.33 if kit else 0.29
        lat = bundle(0.762 if kit else 0.71, 2.25)
        lat[: (56 if side < 0 else 28) * 9] = bundle(0.729 if kit else 0.693, 0.919)[
            : (56 if side < 0 else 28) * 9
        ]
        front = step((1.27 - lat) / 0.54)
        part = seam + 0.037 * np.sin(5.7 * lat) - 0.12 * (lat - 0.82)
        start = part + side * (bundle(0.008, 0.46) ** 1.6 + grain(0.018) - 0.072)
        extent = bundle(0.82, 1.37) if side < 0 else bundle(0.53, 0.88)
        extent *= (1 + grain(0.072)) * (1 - 0.25 * front)
        wave = bundle(0.04, 0.14) * arch * np.cos(bundle(-0.7, 0.7) + t * 2.65)
        a = start + side * extent * (t - 0.048 * arch) + grain(0.013) * t
        bend = bundle(0.11, 0.32) + front * (-0.055 if kit else -0.17)
        drop = (
            front * (bundle(0.11, 0.31) if kit else bundle(0.17, 0.38))
            if side < 0
            else 0
        )
        h = (
            lat
            + grain(0.029) * (1 - 0.6 * t)
            + bend * t
            + wave
            + 0.08 * front * arch
            - drop * t**2
        )
        h += (grain(0.016) + stray * grain(0.056)) * t
        if kit:
            a = -a
        lift = bundle(0.007, 0.014) + front * (0.008 if kit else 0.005) + grain(0.0011)
        if side > 0:
            lift *= 0.72
        elif kit:
            # Feather the lifted quiff into the temple. The lower tier turns
            # down early, closing the gap between dry tips and the hairline.
            low = (group % 3 == 0) * front
            lift *= 1 - 0.45 * low
            h -= low * 0.16 * t
        d = np.stack((np.sin(a), -np.cos(a) * np.cos(h), np.cos(a) * np.sin(h)), 2)
        gather(d, lift, stray, group)
    # Short curved roots close the part just beneath the longer banks. Comb
    # them diagonally to break up the hard line where the two sweeps separate.
    group, bundle, grain = population(168, 5)
    lat = bundle(0.746, 2.23)
    part = seam + 0.037 * np.sin(5.7 * lat) - 0.12 * (lat - 0.82)
    a = part + bundle(-0.16, 0.19) + grain(0.013) - bundle(0.18, 0.41) * t**1.5
    h = lat + grain(0.019) + bundle(0.13, 0.33) * t + 0.031 * arch
    if kit:
        a = -a
    d = np.stack((np.sin(a), -np.cos(a) * np.cos(h), np.cos(a) * np.sin(h)), 2)
    gather(
        d, bundle(0.006, 0.010) + grain(0.0009), rng.random(group.shape) < 0.02, group
    )
    # Layer over the ear and back. Keep the roots on the same side as their tips.
    count = 500
    group, bundle, grain = population(count, 7)
    angle = bundle(0.82, np.pi) * rng.choice([-1, 1], (count, 1))[group[:, 0]]
    base = np.interp(angle, theta, edge)
    start = base + bundle(0.09, 0.98) * (1.33 - base)
    stray = rng.random(group.shape) < 0.035
    a = (
        angle
        + grain(0.024) * (1 - 0.62 * t)
        + np.sign(angle) * (bundle(0.10, 0.37) * t + bundle(0.012, 0.085) * arch)
    )
    h = (
        start
        + grain(0.021)
        - np.minimum(bundle(0.25, 0.64), start - base + 0.018) * t**1.28
    )
    h += grain(0.029) * t
    d = np.stack((np.sin(a) * np.cos(h), -np.cos(a) * np.cos(h), np.sin(h)), 2)
    gather(d, bundle(0.0028, 0.0074) + grain(0.0006), stray, group)
    paths, directions, loose, groups = zip(*banks)
    return (
        np.concatenate(paths),
        np.concatenate(directions),
        np.concatenate(loose),
        np.concatenate(groups),
    )


def forelock(face, rng, kit):
    from mathutils.bvhtree import BVHTree

    m = face.data
    skull = BVHTree.FromPolygons(
        [v.co for v in m.vertices],
        [p.vertices[:] for p in m.polygons if p.material_index == 0],
    )
    # Cubic control points in frontal projection, in millimetres.
    design = [
        (145, [[27, 164], [8, 186], [-49, 152], [-34, 115]]),
        (97, [[20, 166], [-7, 181], [-48, 152], [-42, 123]]),
        (108, [[29, 166], [22, 175], [9, 150], [-15, 135]]),
        (38, [[34, 161], [53, 169], [57, 144], [56, 124]]),
        (56, [[19, 163], [12, 177], [-25, 151], [-22, 119]]),
        (22, [[30, 163], [12, 171], [12, 134], [2, 128]]),
    ]
    t = np.linspace(0, 1, 8)
    b = np.stack([(1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t**2 * (1 - t), t**3], axis=1)
    locks, normals, groups = [], [], []
    for k, (count, controls) in enumerate(design):
        for _ in range(count):
            c = np.array(controls, float)
            c[:, 0] += rng.normal(0, 2) + rng.normal(0, 1.7, 4)
            c[:, 1] += rng.normal(0, 1.3, 4)
            c[-1, 1] += rng.uniform(-4, 10)
            if kit:
                c[:, 0] *= -1
                c[-1, 1] += 12 if k != 3 else 1
                c[2, 0] += 8 if k < 2 else -3
            points, up = [], []
            lift = rng.uniform(0.011, 0.017) * (1 if k < 2 else 0.75)
            for u, (x, z) in zip(t, b @ c * 0.001):
                pos, norm, _, _ = skull.ray_cast((x, -0.21, z), (0, 1, 0))
                if pos is None:
                    break
                h = lift * np.sin(u * np.pi) + 0.0016 * u - 0.001 * (1 - u)
                points.append((pos + norm * h)[:])
                up.append(norm[:])
            if len(points) == len(t):
                locks.append(points)
                normals.append(up)
                groups.append(k)
    return np.array(locks), np.array(normals), np.array(groups)


def locks(p, normal, lock, long, loose, mat, rng):
    """Cards with rounded scalp normals: one body of hair instead of loose tiles."""
    tone = rng.uniform(0.38, 1.10, lock.max() + 1)
    parts = []
    for mask, rows, half in [
        (long, [0, 1, 2, 3, 4, 5, 6, 7], 0.00062),
        (~long, [0, 2, 4, 5, 7], 0.00059),
    ]:
        sel = np.flatnonzero(mask)
        t = np.array(rows) / 7
        q, up = p[sel][:, rows], normal[sel][:, rows]
        d = np.gradient(q, axis=1)
        d /= np.linalg.norm(d, axis=2, keepdims=True) + 1e-12
        side = np.cross(d, up)
        side /= np.linalg.norm(side, axis=2, keepdims=True) + 1e-12
        profile = np.interp(t, [0, 0.14, 0.45, 0.8, 1], [0.26, 0.70, 1, 0.52, 0.045])
        wide = half * rng.uniform(0.45, 1.18, len(sel)) * (1 - 0.6 * loose[sel])
        lift = rng.uniform(0, 0.0011, len(sel))[:, None] * np.minimum(3 * t, 1)
        lift[:, 0] = -0.0018
        q = q + up * lift[:, :, None]
        co, poly, uv = weave(q, side * (wide[:, None] * profile)[:, :, None])
        # Follow the scalp, but tilt with the strand and roll across the card.
        nm = up - 0.74 * (up * d).sum(2, keepdims=True) * d
        nm = np.stack((nm + 0.24 * side, nm - 0.24 * side), axis=2).reshape(-1, 3)
        nm /= np.linalg.norm(nm, axis=1, keepdims=True) + 1e-12
        kind = rng.choice(4, len(sel), p=[0.35, 0.32, 0.25, 0.08])
        kind[loose[sel]] = 3
        # Four corners per quad and one quad between each pair of rows.
        cell = np.repeat(kind, (len(rows) - 1) * 4).reshape(len(poly), 4)
        uv[:, :, 0] = (cell + 0.02 + 0.96 * uv[:, :, 0]) / 4
        uv[:, :, 1] = (
            0.004 + 0.992 * t[np.rint(uv[:, :, 1] * (len(rows) - 1)).astype(int)]
        )
        x, z = np.abs(co[:, 0]), co[:, 2]
        temple = step((x - 0.05) / 0.02) * step((0.172 - z) / 0.04)
        shade = np.repeat(tone[lock[sel]], len(rows) * 2) * (1 - 0.34 * temple)
        parts.append((co, np.array(poly), uv, nm, shade))
    base = len(parts[0][0])
    co, uv, nm, shade = [np.concatenate([a[k] for a in parts]) for k in (0, 2, 3, 4)]
    poly = np.concatenate((parts[0][1], parts[1][1] + base)).tolist()
    o = mesh("Sweep", co, poly, [mat], uv)
    tint = np.ones((len(co), 4))
    tint[:, :3] = shade[:, None]
    paint(o.data, tint)
    o.data.normals_split_custom_set_from_vertices(nm.tolist())


def hair(who, game, face):
    kit = who == "Kit"
    rng = np.random.default_rng(1920 if kit else 1919)
    hue = (0.072, 0.032, 0.013) if kit else (0.037, 0.016, 0.008)
    cap = material("Chestnut", hue, 0.65 if kit else 0.64)
    eyebrows(face, kit, game)
    temple, radial, part = crop(face, kit)
    p, normal, loose, lock = part
    fringe, up, clump = forelock(face, rng, kit)
    lock = np.r_[lock, lock.max() + 1 + clump]
    lock = np.r_[lock, lock.max() + 1 + np.arange(len(temple)) // 4]
    loose = np.r_[
        loose, np.arange(len(fringe)) % 5 == 0, rng.random(len(temple)) < 0.25
    ]
    p = np.concatenate([p, fringe, temple])
    normal = np.concatenate([normal, up, radial])
    if game:
        wet_fibre_map(cap, np.array(hue), who)
        long = np.linalg.norm(np.diff(p, axis=1), axis=2).sum(1) > 0.044
        locks(p, normal, lock, long, loose, cap, rng)
    else:
        copies = [
            p
            + rng.normal(0, scale, (len(p), 1, 3))
            + rng.normal(0, scale * 0.16, p.shape)
            for scale in [0.00012, 0.00025, 0.0005, 0.00074, 0.00093]
        ]
        strands("Sweep", np.concatenate(copies), 0.000058, cap)
    print("GROOM", who, len(p), flush=True)


def weathering(xyz, ids):
    """Low, organic colour changes at the landmarks of a tired outdoor face."""
    x, y, z = xyz.T
    x = np.abs(x)

    def patch(px, pz, wx, wz, front):
        return np.exp(-(((x - px) / wx) ** 2) - ((z - pz) / wz) ** 2) * (y < front)

    def growth(key, reach, full):
        roots = guides(key, 2)[:, 0]
        tree = KDTree(len(roots))
        for i, co in enumerate(roots):
            tree.insert(co, i)
        tree.balance()
        return step(
            np.array([len(tree.find_range(basis[i], reach)) for i in ids]) / full
        )

    tone = np.ones((len(xyz), 3))
    for weight, amount in [
        (patch(0.043, 0.058, 0.019, 0.017, -0.04), [0, 0.07, 0.08]),  # cheeks
        (patch(0, 0.058, 0.012, 0.012, -0.118), [0, 0.08, 0.09]),  # nose
        (patch(0.032, 0.079, 0.014, 0.0065, -0.07), [0.10, 0.10, 0.06]),  # eye bags
        (patch(0.034, 0.1035, 0.016, 0.0045, -0.07), [0.20, 0.23, 0.25]),  # lid fold
        (patch(0.0185, 0.096, 0.006, 0.009, -0.07), [0.14, 0.17, 0.18]),  # inner socket
        # Shaded scalp under the parting, then skin seen between the brow hairs.
        (growth("Combover_zoro_d", 0.007, 62), [0.72, 0.74, 0.76]),
        (growth("mind_eyebrows_11_Default", 0.004, 120), [0.20, 0.22, 0.23]),
    ]:
        tone *= 1 - weight[:, None] * amount
    rng = np.random.default_rng(71)
    mottle = sum(
        np.sin(xyz @ rng.normal(0, 90, 3) + rng.uniform(0, 6.3)) for _ in range(6)
    )
    return tone * (1 + mottle[:, None] / 6 * [0.035, 0.055, 0.06])


def patina(o, ids, keys, kit, game):
    """Vertex shading of the skin, then the growth that stands off it."""
    m = o.data
    xyz = points[ids] - pivot
    x, y, z = xyz.T
    shadow = np.exp(-(((abs(x) - 0.032) / 0.023) ** 2) - ((z - 0.098) / 0.012) ** 2) * (
        y < -0.06
    )
    tint = np.ones((len(xyz), 4), "f")
    tint[:, :3] = [1, 0.96, 0.91] if kit else [0.96, 0.95, 0.92]
    tint[:, :3] *= 1 - shadow[:, None] * (0.16 if kit else 0.075)
    tint[:, :3] *= weathering(xyz, ids) ** (0.64 if kit else 0.72)
    # Lashes follow the skin vertices in the mesh and stay untinted.
    paint(m, np.concatenate((tint, np.ones((len(m.vertices) - len(tint), 4)))))
    if not game:
        dye(m.materials[0])
    if not kit:
        whiskers(m, xyz, {k: v[ids] for k, v in keys.items()}, game)


def bristles(q, rows, half, facing):
    """Tapered strips that end in a single point. Returns points, faces and rows."""
    q = q[:, rows]
    side = np.cross(np.gradient(q, axis=1), facing[:, None])
    side /= np.linalg.norm(side, axis=2, keepdims=True) + 1e-12
    k = len(rows) - 1
    side = side[:, :k] * half * np.linspace(1, 0.55, k)[None, :, None]
    pairs = np.stack((q[:, :k] + side, q[:, :k] - side), axis=2).reshape(len(q), -1, 3)
    co = np.concatenate((pairs, q[:, k:]), axis=1)
    # Wound to face away from the skin.
    strip = [[2 * j, 2 * j + 2, 2 * j + 3, 2 * j + 1] for j in range(k - 1)]
    strip.append([2 * k - 2, 2 * k, 2 * k - 1])
    start = np.arange(len(q)) * (2 * k + 1)
    faces = [(np.array(f) + start[:, None]).tolist() for f in strip]
    uv = np.array([(e, j / k) for j in range(k) for e in (0, 1)] + [(0.5, 1)])
    return (
        co.reshape(-1, 3),
        list(chain.from_iterable(faces)),
        np.tile(uv, (len(q), 1)),
        2 * k + 1,
    )


def whiskers(m, xyz, keys, game):
    """Stubble and a tapered moustache, rooted in face triangles during speech."""
    rng = np.random.default_rng(529)
    m.calc_loop_triangles()
    tri = np.array([t.vertices[:] for t in m.loop_triangles if t.material_index == 0])
    vertex_normals = np.array([v.normal[:] for v in m.vertices])
    t = np.linspace(0, 1, 4)[None, :, None]
    crops = []
    for kind, count in enumerate((20500, 1390) if game else (80000, 850)):
        near = tri[beard(xyz)[kind][tri].max(axis=1) > 0.01]
        a, b, d = xyz[near].transpose(1, 0, 2)
        area = np.linalg.norm(np.cross(b - a, d - a), axis=1)
        # Even steps through the area give each triangle its share, without bald gaps.
        pick = np.searchsorted(
            np.cumsum(area) / area.sum(), (np.arange(count) + 0.5) / count
        )
        near = near[np.minimum(pick, len(near) - 1)]
        w = rng.dirichlet([1, 1, 1], count)[:, :, None]
        p = (xyz[near] * w).sum(axis=1)
        keep = rng.random(count) < beard(p)[kind]
        near, w, p = near[keep], w[keep], p[keep]
        up = (vertex_normals[near] * w).sum(axis=1)
        up /= np.linalg.norm(up, axis=1, keepdims=True)
        side, out = np.sign(p[:, 0]), np.abs(p[:, 0])
        # Stubble falls. The moustache is combed outwards, most of all at its tips.
        sweep = 0.28 + 0.74 * step((out - 0.006) / 0.02) if kind else 0.2
        flow = np.stack((side * sweep, np.zeros(len(p)), -np.ones(len(p))), 1)
        flow += rng.normal(0, 0.27 if kind else 0.3, flow.shape)
        flow -= up * (up * flow).sum(1, keepdims=True)
        flow /= np.linalg.norm(flow, axis=1, keepdims=True)
        if kind:
            size = rng.uniform(0.0019, 0.0046, len(p)) * (
                1 - 0.24 * step((out - 0.018) / 0.01)
            )
            # Trimmed just over the edge of the upper lip.
            room = p[:, 2] - vermilion(p[:, 0])[0] + 0.0021
            size = np.minimum(size, room / np.maximum(-flow[:, 2], 0.25))
            size = np.maximum(size, 0.0022)[:, None, None]
            rise = 0.00015 + 0.00089 * t - (size * t) ** 2 / 0.09
            q = p[:, None] + flow[:, None] * size * t + up[:, None] * rise
            seeds = rng.choice(len(q), len(q) // 13, replace=False)
            tree = KDTree(len(seeds))
            for i, seed in enumerate(seeds):
                tree.insert(p[seed], i)
            tree.balance()
            lead = q[seeds[[tree.find(co)[1] for co in p]]]
            q += (lead - q) * 0.24 * t**1.5
        else:
            size = rng.uniform(0.0014, 0.0031, len(p))[:, None, None]
            q = p[:, None] + size * (
                0.84 * t * flow[:, None] + (0.52 * t - 0.16 * t**2) * up[:, None]
            )
        q[:, 0] -= 0.0004 * up
        crops.append((q, up, {k: (v[near] * w).sum(axis=1) for k, v in keys.items()}))
    hue = material("Stubble", (0.034, 0.019, 0.012), 0.6)
    motion = {k: np.concatenate([c[2][k] for c in crops]) for k in keys}
    if not game:
        q = np.concatenate([c[0] for c in crops])
        attachments["Whiskers"] = (q, motion)
        width = np.repeat([0.000058, 0.000039], [len(c[0]) for c in crops])
        strands("Whiskers", q, width, hue)
        return
    parts = [
        bristles(crops[0][0], [0, 3], 0.000125, crops[0][1]),
        bristles(crops[1][0], [0, 1, 2, 3], 0.000071, crops[1][1]),
    ]
    base = len(parts[0][0])
    faces = parts[0][1] + [[i + base for i in f] for f in parts[1][1]]
    co, uv = [np.concatenate([p[k] for p in parts]) for k in (0, 2)]
    corners = np.array([i for f in faces for i in f])
    o = mesh("Whiskers", co, faces, [hue], uv[corners])
    owner = np.repeat(
        np.arange(sum(len(c[0]) for c in crops)),
        np.repeat([p[3] for p in parts], [len(c[0]) for c in crops]),
    )
    expressions(o, co, {k: v[owner] for k, v in motion.items()})
    print("WHISKERS", len(crops[0][0]), len(crops[1][0]), len(faces), flush=True)
