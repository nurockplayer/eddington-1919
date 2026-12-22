"""Build a Vitruvian portrait in the local coordinate system of the ridge head."""

import bpy
import numpy as np
from pathlib import Path
from mathutils.kdtree import KDTree

root = Path("build/hero")
src = root / "src"
pivot = np.array([0, 0.0405, 1.5406])
# Intentional contrast. The observer has a longer jaw, heavier brow and a leaner face.
IDENTITY = {
    "Gender_Male": (1, 0.86),
    "BodyType_MesoMorph": (0.35, 0.18),
    "Jaw_Definition": (0.6, 0.33),
    "Jaw_Width": (0.44, 0.22),
    "Jaw_Mandible": (0.19, -0.12),
    "Chin_Width": (0.35, 0.14),
    "Chin_Portrusion": (0.29, 0.17),
    "Chin_ChinCleft": (0.24, 0.09),
    "Cheeks_BoneDefinition": (0.6, 0.28),
    "Cheeks_BuccalFat": (-0.33, 0.07),
    "Face_FrontalBone_BrowRidge": (0.52, 0.17),
    "Nose_BridgeProminence": (0.38, -0.24),
    "Nose_Tip_Potrusion": (0.08, -0.11),
    "Mouth_Lips_Height": (-0.14, 0.08),
    "Mouth_Lips_Length": (0.23, 0.08),
    "Neck_Girth": (0.38, 0.04),
    "Eyes_EyebrowsAngle": (0.18, 0.08),
    "Eyes_Eyelid_hooded": (0.18, 0.07),
    "Eyes_UpperLidOpenness": (-0.24, -0.09),
    "Generic_Assymetry": (0.14, -0.08),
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
    lid = ids[np.linalg.norm(np.abs(points[ids] - pivot) - [0.034, 0.096, 0.094], axis=1) < 0.026]
    tree = KDTree(len(lid))
    for n, i in enumerate(lid):
        tree.insert(points[i] - pivot, n)
    tree.balance()
    t = np.linspace(0, 1, 4)
    rows, moves = [], []
    # Inner corner, crown and outer corner of each lid, then lash length and lift.
    for a, b, c, count, reach, lift in [
        ((0.0215, 0.0957, 0.0925), (0.034, 0.1012, 0.0981), (0.0455, 0.0927, 0.0935), 74, 0.0062, 1),
        ((0.024, 0.0970, 0.0893), (0.034, 0.0999, 0.0875), (0.045, 0.0925, 0.0905), 34, 0.0032, -1),
    ]:
        for sign in (-1, 1):
            u = np.clip(np.linspace(0.03, 0.99, count) + rng.normal(0, 0.005, count), 0, 1)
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
            root = 0.4 * root + 0.6 * ((points[src] - pivot) * w).sum(1)
            # Longest past the middle of the lid, and fanning out to both corners.
            size = reach * (0.42 + 0.58 * np.sin(np.pi * u**1.25) ** 0.7)
            size *= rng.uniform(0.72, 1.06, count)
            fan = sign * (u - 0.42) * 1.15 + rng.normal(0, 0.10, count)
            out = np.stack((fan, -0.9 * np.ones(count), 0.12 * lift * np.ones(count)), 1)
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
    skin = material("Complexion", (1, 1, 1), 0.49, root / "skin.jpg")
    tree = skin.node_tree
    bs = tree.nodes.get("Principled BSDF")
    nm = tree.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.64
    tree.links.new(image(skin, root / "relief.jpg", True), nm.inputs["Color"])
    tree.links.new(nm.outputs[0], bs.inputs["Normal"])
    if not game:
        tree.links.new(image(skin, root / "rough.jpg", True), bs.inputs["Roughness"])
        bs.inputs["Specular IOR Level"].default_value = 0.32
        bs.inputs["Subsurface Weight"].default_value = 0.18
        bs.inputs["Subsurface Scale"].default_value = 0.003
    mouth = material("Enamel", (1, 1, 1), 0.34, root / "mouth.jpg")
    tear = material("Waterline", (0.31, 0.09, 0.066), 0.18)
    polys = [
        f
        for f in m.polygons
        if f.material_index in (1, 7)
        or (f.material_index == 4 and uvs[f.loop_start, 0] < 1 and f.center.z > 1.46)
    ]
    mats, fringe, fold = [skin, mouth, tear], None, {}
    if not kit:
        # Damp skin breaks up its sheen between the forehead, nose and cheeks.
        rough = image(skin, root / "rough.jpg", True)
        if game:
            split = tree.nodes.new("ShaderNodeSeparateColor")
            tree.links.new(rough, split.inputs[0])
            tree.links.new(split.outputs[1], bs.inputs["Roughness"])
        else:
            film = tree.nodes.new("ShaderNodeMath")
            film.operation = "MULTIPLY"
            film.inputs[1].default_value = 0.88
            tree.links.new(rough, film.inputs[0])
            tree.links.new(film.outputs[0], bs.inputs["Roughness"])
        wet = tear.node_tree.nodes.get("Principled BSDF")
        wet.inputs["Roughness"].default_value = 0.06
        mats.append(material("Lash", (0.013, 0.008, 0.006), 0.5))
        ids = np.unique([v for f in polys if f.material_index == 4 for v in f.vertices])
        fringe, fold = lashes(ids, keys, game)
    face, idx, faces = subset(
        "Performance", polys, mats, {4: 0, 1: 1, 7: 2}, extra=fringe
    )
    motion = {name: a[idx] for name, a in keys.items()}
    coords = points[idx] - pivot
    if fringe:
        coords = np.concatenate((coords, fringe[0]))
        motion = {k: np.concatenate((v, fold[k])) for k, v in motion.items()}
    expressions(face, coords, motion)
    patina(face, idx, keys, kit, game)
    ocular = material("Limball", (1, 1, 1), 0.18, root / (who + "Eye.jpg"))
    ocular.node_tree.nodes.get("Principled BSDF").inputs["IOR"].default_value = 1.385
    if not kit:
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
        if not kit:
            # Occlusion in the corners and beneath the upper lid seats the globe.
            v = np.array([v.co[:] for v in eye.data.vertices])
            v /= np.linalg.norm(v, axis=1, keepdims=True)
            shade = 0.42 * step((np.arccos(np.clip(-v[:, 1], -1, 1)) - 0.58) / 0.62)
            shade += 0.26 * step((v[:, 2] - 0.12) / 0.32)
            tint = np.ones((len(v), 4))
            tint[:, :3] -= shade[:, None] * [0.92, 1.03, 1.08]
            paint(eye.data, tint)
        if not game:
            eye.modifiers.new("Corneal arc", "SUBSURF").render_levels = 2
    if not kit and not game:
        dye(ocular)
    if not game:
        face.modifiers.new("Epidermis", "SUBSURF").render_levels = 2
    print("HEAD", who, len(idx), len(polys), flush=True)
    tree = KDTree(len(idx))
    for i in idx:
        tree.insert(basis[i], int(i))
    tree.balance()
    hair(who, tree, keys, game, face)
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
    radii = width * np.linspace(1, 0.11, p.shape[1]) ** 0.68
    r.data.foreach_set("value", np.tile(radii, len(p)).astype("f"))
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
        shader.inputs["Roughness"].default_value = 0.25 if damp else 0.32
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


def ribbons(name, p, width, mat, keys=None, facing=None):
    # Taper each strip in the tangent plane. Use local forward for brows.
    d = np.gradient(p, axis=1)
    normal = p - [0, 0, 0.096] if keys is None else np.array([0, -1, 0])
    if facing is not None:
        normal = facing[:, None]
    side = np.cross(d, normal)
    side /= np.linalg.norm(side, axis=2, keepdims=True) + 1e-12
    side *= width * np.linspace(1, 0.04, p.shape[1])[None, :, None] ** 0.65
    if name == "Sweep":
        # Sink roots just below the scalp and feather the visible edge.
        side[:, 0] *= 0.14
        side[:, 1] *= 0.76
        p = p.copy()
        p[:, 0] -= 0.024 * (p[:, 0] - [0, 0, 0.099])
    co = np.stack((p + side, p - side), axis=2).reshape(-1, 3)
    start = np.arange(len(co)).reshape(len(p), -1)[:, :-2:2].ravel()
    poly = (start[:, None] + [0, 1, 3, 2]).tolist()
    strip_uv = np.stack(
        (np.tile([0.0, 1.0], p.shape[1]), np.repeat(np.linspace(0, 1, p.shape[1]), 2)),
        axis=1,
    )
    uv = strip_uv[np.array(poly) % (p.shape[1] * 2)]
    o = mesh(name, co, poly, [mat], uv)
    if keys is not None:
        expressions(
            o, co, {k: np.repeat(v, p.shape[1] * 2, axis=0) for k, v in keys.items()}
        )
    return o


def fibre_map(mat, hue):
    # Packed strand colour and coverage. A binary edge avoids sorted
    # transparency on overlapping locks. The first row is the root.
    y, x = np.mgrid[0:1:256j, -1:1:96j]
    rng = np.random.default_rng(1919)
    pigment = np.zeros_like(x)
    mask = np.zeros_like(x)
    for u in np.linspace(-0.97, 0.97, 29):
        centre = u + 0.055 * np.sin(5 * y + rng.random() * 6) + rng.uniform(-0.04, 0.04)
        strand = np.abs(x - centre) < rng.uniform(0.023, 0.059)
        strand &= (y > rng.uniform(0, 0.10) * abs(u)) & (
            y < 1 - 0.34 * abs(u) ** 2 * rng.random()
        )
        mask[strand] = 1
        pigment[strand] = rng.uniform(0.33, 1.26)
    pixels = np.zeros((256, 96, 4), "f")
    pixels[:, :, :3] = (pigment * (0.52 + 0.49 * y))[:, :, None] * hue
    pixels[:, :, 3] = mask
    raw = bpy.data.images.new("Fibre", 96, 256, alpha=True, float_buffer=True)
    raw.pixels.foreach_set(pixels.ravel())
    raw.filepath_raw = str((root / "fibre.png").resolve())
    raw.file_format = "PNG"
    raw.save()
    tree = mat.node_tree
    bs = tree.nodes.get("Principled BSDF")
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(raw.filepath_raw)
    tree.links.new(node.outputs[0], bs.inputs[0])
    clip = tree.nodes.new("ShaderNodeMath")
    clip.operation = "GREATER_THAN"
    clip.inputs[1].default_value = 0.45
    tree.links.new(node.outputs[1], clip.inputs[0])
    tree.links.new(clip.outputs[0], bs.inputs["Alpha"])


def wet_fibre_map(mat, hue):
    """Four locks of falling density share an atlas: sheet, lock, wisp, flyaway."""
    size, tile = 512, 128
    y, x = np.mgrid[0 : 1 : size * 1j, -1 : 1 : tile * 1j]
    rng = np.random.default_rng(1919)
    colour = np.empty((size, size, 4))
    bend = np.zeros((size, size, 3))
    for k, (count, shortest) in enumerate([(36, 0.74), (27, 0.52), (15, 0.36), (6, 0.45)]):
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
            lean += (np.clip(across, -1, 1) * 0.62 - lean) * edge
            cover = np.maximum(cover, edge)
        cols = slice(k * tile, (k + 1) * tile)
        colour[:, cols, :3] = np.clip(rgb, 0, 1) ** (1 / 2.2)
        colour[:, cols, 3] = cover
        bend[:, cols, 0] = lean
    bend[:, :, 2] = np.sqrt(1 - bend[:, :, 0] ** 2)
    relief = np.ones((size, size, 4))
    relief[:, :, :3] = 0.5 + 0.5 * bend
    for name, pixels in [("fibre", colour), ("fibre_relief", relief)]:
        raw = bpy.data.images.new(name, size, size, alpha=True)
        raw.pixels.foreach_set(np.ascontiguousarray(pixels, "f").ravel())
        raw.filepath_raw = str((root / (name + ".png")).resolve())
        raw.file_format = "PNG"
        raw.save()
        bpy.data.images.remove(raw)
    tree = mat.node_tree
    bs = tree.nodes.get("Principled BSDF")
    albedo = image(mat, root / "fibre.png")
    tree.links.new(albedo, bs.inputs[0])
    clip = tree.nodes.new("ShaderNodeMath")
    clip.operation = "GREATER_THAN"
    clip.inputs[1].default_value = 0.42
    tree.links.new(albedo.node.outputs[1], clip.inputs[0])
    tree.links.new(clip.outputs[0], bs.inputs["Alpha"])
    nm = tree.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.7
    tree.links.new(image(mat, root / "fibre_relief.png", True), nm.inputs["Color"])
    tree.links.new(nm.outputs[0], bs.inputs["Normal"])


def groom(p, face, rng):
    """Gather dry guides into rain-damp locks that lie closer to the skull.

    Both the cards and the still curves are cut from this result, so the two
    characters share one silhouette. Returns curves, scalp normals and lock data.
    """
    n = p.shape[1]
    t = np.linspace(0, 1, n)
    length = np.linalg.norm(np.diff(p, axis=1), axis=2).sum(1)
    long = step((length - 0.022) / 0.02)
    count = 950
    seeds = rng.choice(len(p), count, replace=False)
    # Compare the sweep as well as the root: neighbours must share a direction.
    feature = p[:, 0] + 0.3 * (p[:, -1] - p[:, 0])
    tree = KDTree(count)
    for i, seed in enumerate(seeds):
        tree.insert(feature[seed], i)
    tree.balance()
    lock = np.array([tree.find(q)[1] for q in feature])

    # Uneven layers instead of one clipped outline.
    trim = rng.uniform(0.78, 1, count)[lock] * rng.uniform(0.86, 1, len(p))
    u = t * (1 - (1 - trim) * long)[:, None] * (n - 1)
    i = np.minimum(u.astype(int), n - 2)
    f = (u - i)[:, :, None]
    row = np.arange(len(p))[:, None]
    p = p[row, i] * (1 - f) + p[row, i + 1] * f

    loose = rng.random(len(p)) < 0.03
    lead = p[seeds][lock]
    alike = np.exp(-(((length[seeds][lock] - length) / (0.3 * length + 0.004)) ** 2))
    grip = (0.26 + 0.52 * long) * rng.uniform(0.7, 1.12, count)[lock] * alike
    grip[loose] *= 0.15
    target = lead + (p[:, :1] - lead[:, :1]) * 0.24
    p = p + (grip[:, None] * t**1.2)[:, :, None] * (target - p)

    # A slack bend per lock, and a few heavy ones dropping onto the forehead.
    side = np.cross(np.gradient(p, axis=1), p - [0, 0, 0.096])
    side /= np.linalg.norm(side, axis=2, keepdims=True) + 1e-12
    phase = rng.uniform(0, 6.3, count)[lock, None]
    sway = rng.uniform(0.0012, 0.0034, count)[lock, None] * long[:, None]
    p += (sway * t * np.sin(4.2 * t + phase))[:, :, None] * side
    r = lead[:, 0]
    fall = (r[:, 1] < -0.085) & (np.abs(r[:, 0] + 0.018) < 0.02)
    fall = fall * rng.choice([0, 0, 0.5, 1], count)[lock]
    p[:, :, 2] -= (fall * np.minimum(length, 0.07))[:, None] * 0.3 * t**2
    p += rng.normal(0, 0.0004, (len(p), 1, 3)) * t[None, :, None]

    # Height over the nearest scalp keeps the pressed hair out of the skin.
    verts = np.array([v.co[:] for v in face.data.vertices])
    norms = np.array([v.normal[:] for v in face.data.vertices])
    skull = KDTree(len(verts))
    for k, v in enumerate(verts):
        skull.insert(v, k)
    skull.balance()
    flat = p.reshape(-1, 3)
    near = [[(h[1], h[2]) for h in skull.find_n(q, 3)] for q in flat]
    near = np.array(near)
    ids = near[:, :, 0].astype(int)
    w = 1 / (near[:, :, 1] + 0.001)
    w /= w.sum(1, keepdims=True)
    normal = (norms[ids] * w[:, :, None]).sum(1)
    normal /= np.linalg.norm(normal, axis=1, keepdims=True) + 1e-12
    height = (((flat[:, None] - verts[ids]) * norms[ids]).sum(2) * w).sum(1)
    height = height.reshape(len(p), n)
    normal = normal.reshape(p.shape)
    # The sweep overhung one temple like a shelf. Lay that side flatter.
    squash = 0.86 - 0.34 * step((-p[:, :, 0] - 0.05) / 0.028)
    rest = np.maximum(height * squash, 0.0009) + loose[:, None] * 0.0032 * t**2
    p += normal * ((rest - height) * np.minimum(4 * t, 1))[:, :, None]
    return p, normal, lock, long, loose


def locks(p, normal, lock, long, loose, mat, rng):
    """Cards with rounded scalp normals: one body of hair instead of loose tiles."""
    tone = rng.uniform(0.76, 1.2, lock.max() + 1)
    parts = []
    for mask, stride, rows, half in [
        (long > 0.65, 2, [0, 1, 2, 3, 4, 5, 6, 7], 0.00165),
        (long <= 0.65, 8, [0, 2, 4, 5, 7], 0.0019),
    ]:
        sel = np.flatnonzero(mask)[::stride]
        t = np.array(rows) / 7
        q, up = p[sel][:, rows], normal[sel][:, rows]
        d = np.gradient(q, axis=1)
        d /= np.linalg.norm(d, axis=2, keepdims=True) + 1e-12
        side = np.cross(d, up)
        side /= np.linalg.norm(side, axis=2, keepdims=True) + 1e-12
        profile = np.interp(t, [0, 0.14, 0.45, 0.8, 1], [0.5, 0.92, 1, 0.66, 0.16])
        wide = half * rng.uniform(0.72, 1.18, len(sel)) * (1 - 0.6 * loose[sel])
        lift = rng.uniform(0, 0.0011, len(sel))[:, None] * np.minimum(3 * t, 1)
        lift[:, 0] = -0.0018
        q = q + up * lift[:, :, None]
        co, poly, uv = weave(q, side * (wide[:, None] * profile)[:, :, None])
        # Follow the scalp, but tilt with the strand and roll across the card.
        nm = up - 0.6 * (up * d).sum(2, keepdims=True) * d
        nm = np.stack((nm + 0.42 * side, nm - 0.42 * side), axis=2).reshape(-1, 3)
        nm /= np.linalg.norm(nm, axis=1, keepdims=True) + 1e-12
        kind = rng.choice(4, len(sel), p=[0.5, 0.31, 0.15, 0.04])
        kind[loose[sel]] = 3
        # Four corners per quad and one quad between each pair of rows.
        cell = np.repeat(kind, (len(rows) - 1) * 4).reshape(len(poly), 4)
        uv[:, :, 0] = (cell + 0.02 + 0.96 * uv[:, :, 0]) / 4
        uv[:, :, 1] = 0.004 + 0.992 * t[np.rint(uv[:, :, 1] * (len(rows) - 1)).astype(int)]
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


def hair(who, tree, keys, game, face):
    kit = who == "Kit"
    rng = np.random.default_rng(1920 if kit else 1919)
    hue = (0.105, 0.041, 0.019) if kit else (0.039, 0.018, 0.011)
    cap = material("Chestnut", hue, 0.54 if kit else 0.47)
    if game and kit:
        fibre_map(cap, hue)
    elif game:
        wet_fibre_map(cap, np.array(hue))
    brow = material("Umber", (0.052, 0.024, 0.014), 0.55)
    for kind, fn, n, mat in [
        ("Brows", "mind_eyebrows_11_Default", 6, brow),
        ("Sweep", "Combover_zoro_d", 8, cap),
    ]:
        brows = kind == "Brows"
        p = guides(fn, n)
        if game and (brows or kit):
            p = p[:: (6 if kit else 4) if brows else 8]
        elif brows:
            p = p[::2]
        ids = np.array([tree.find(co)[1] for co in p[:, 0]])
        p = p + (points - basis)[ids, None] - pivot
        if not brows and kit:
            p[:, :, 0] *= -1
            p[:, :, 2] += 0.007 * np.clip((p[:, :, 2] - 0.134) / 0.079, 0, 1)
        if not brows and not kit:
            p[:, :, 2] -= 0.006 * np.clip((p[:, :, 2] - 0.149) / 0.07, 0, 1)
            p = p[np.linalg.norm(np.diff(p, axis=1), axis=2).sum(1) > 0.004]
            p, normal, lock, long, loose = groom(p, face, rng)
            if game:
                locks(p, normal, lock, long, loose, cap, rng)
                continue
        if brows:
            p[:, :, 1] -= 0.0005
            p[:, :, 2] = 0.108 + (p[:, :, 2] - 0.108) * 0.84
            p[:, :, 1] += rng.normal(0, 0.00028, (len(p), 1))
            p[:, :, 2] += rng.normal(0, 0.00044, (len(p), 1))
            if not kit:
                # Uneven, slightly crossed hairs replace a pencilled outline.
                p = p[:, :1] + (p - p[:, :1]) * rng.uniform(0.66, 1.06, (len(p), 1, 1))
                stray = rng.normal(0, 0.0007, (len(p), 1, 3)) * [1, 0.4, 1]
                p += stray * np.linspace(0, 1, n)[None, :, None] ** 1.5
        if game:
            ribbons(
                kind,
                p,
                (0.00022 if kit else 0.00015) if brows else 0.00185,
                mat,
                {k: v[ids] for k, v in keys.items()} if brows else None,
            )
        else:
            if not brows:
                copies = [p]
                # Damp fibres stay inside their lock instead of fuzzing its edge.
                for scale in [0.00072, 0.0012] if kit else [0.00034, 0.00055]:
                    copies.append(
                        p
                        + rng.normal(0, scale, (len(p), 1, 3))
                        + rng.normal(0, scale * 0.16, p.shape)
                    )
                p = np.concatenate(copies)
            if brows:
                attachments[kind] = (p, {k: v[ids] for k, v in keys.items()})
            strands(kind, p, 0.000057 if brows else 0.000058, mat)
    print("GROOM", who, flush=True)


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
    """Beard growth follows face triangles, including during speech."""
    m = o.data
    xyz = points[ids] - pivot
    rng = np.random.default_rng(529)

    def coverage(a):
        x, y, z = a.T
        x = np.abs(x)
        cheek = step(
            (0.024 + 0.67 * x + 0.028 * step((x - 0.054) / 0.017) - z) / 0.017
        )
        cheek *= (
            step((0.025 - y) / 0.032)
            * step((z + 0.029) / 0.015)
            * step((0.079 - x) / 0.009)
        )
        cheek *= step(((x / 0.034) ** 2 + ((z - 0.027) / 0.018) ** 2 - 1) * 2.5)
        lipline = 0.0335 - 0.009 * (x / 0.027) ** 1.65
        lip = step((z - lipline + 0.002) / 0.004) * step(
            (lipline + 0.014 - z) / 0.004
        )
        lip *= (
            step((0.034 - x) / 0.009)
            * step((-y - 0.083) / 0.016)
            * step((x + 0.002) / 0.007)
        )
        return np.maximum(cheek, lip), lip

    cover, lip = coverage(xyz)
    x, y, z = xyz.T
    shadow = np.exp(-(((abs(x) - 0.032) / 0.023) ** 2) - ((z - 0.098) / 0.012) ** 2) * (
        y < -0.06
    )
    tint = np.ones((len(xyz), 4), "f")
    tint[:, :3] = [1, 0.96, 0.91] if kit else [0.88, 0.81, 0.74]
    tint[:, :3] *= 1 - shadow[:, None] * 0.25
    if not kit:
        # Neutral growth shadow. Less red loss avoids a violet cast on the cheek.
        tint[:, :3] *= 1 - cover[:, None] * [0.29, 0.29, 0.25] - lip[:, None] * 0.06
        tint[:, :3] *= weathering(xyz, ids)
    # Lashes follow the skin vertices in the mesh and stay untinted.
    paint(m, np.concatenate((tint, np.ones((len(m.vertices) - len(tint), 4)))))
    if not game:
        dye(m.materials[0])
    if kit:
        return
    m.calc_loop_triangles()
    tri = np.array([t.vertices[:] for t in m.loop_triangles if t.material_index == 0])
    tri = tri[cover[tri].max(axis=1) > 0.01]
    a, b, d = xyz[tri].transpose(1, 0, 2)
    area = np.linalg.norm(np.cross(b - a, d - a), axis=1)
    # Even steps through the area give each triangle its share, without bald gaps.
    count = 16000 if game else 42000
    pick = np.searchsorted(np.cumsum(area) / area.sum(), (np.arange(count) + 0.5) / count)
    tri = tri[np.minimum(pick, len(tri) - 1)]
    w = rng.dirichlet([1, 1, 1], len(tri))[:, :, None]

    def interp(v):
        return (v[tri] * w).sum(axis=1)

    p = interp(xyz)
    cover, lip = coverage(p)
    survive = rng.random(len(cover)) < cover * (0.68 + 0.32 * lip)
    tri, w, p, lip = tri[survive], w[survive], p[survive], lip[survive]
    normals = interp(np.array([v.normal[:] for v in m.vertices]))
    flow = np.array(
        [
            np.sign(p[:, 0]) * (0.13 + 0.6 * lip),
            -0.11 * np.ones(len(p)),
            -np.ones(len(p)),
        ]
    ).T
    flow += rng.normal(0, 0.2, p.shape)
    normals /= np.linalg.norm(normals, axis=1, keepdims=True)
    length = rng.uniform(0.0005, 0.0015, (len(p), 1)) + lip[:, None] * 0.0014
    roots = p - normals * 0.00043
    ends = p + length * (0.85 * normals + flow * 0.76)
    strands3 = np.stack([roots, (roots + ends) / 2 + 0.00038 * normals, ends], axis=1)
    hue = material("Stubble", (0.056, 0.030, 0.019), 0.64)
    if game:
        ribbons(
            "Whiskers",
            strands3[:, ::2],
            0.0001,
            hue,
            {k: interp(v[ids]) for k, v in keys.items()},
            normals,
        )
    else:
        attachments["Whiskers"] = (
            strands3,
            {k: interp(v[ids]) for k, v in keys.items()},
        )
        strands("Whiskers", strands3, 0.000048, hue)
