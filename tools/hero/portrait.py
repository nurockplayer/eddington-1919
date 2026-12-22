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


def subset(name, polys, mats, materials, offset=None):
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
    o = mesh(name, xyz, faces, mats, uv, [materials[f.material_index] for f in polys])
    if offset is not None:
        o.location = offset
    return o, idx, faces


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
    face, idx, faces = subset(
        "Performance", polys, [skin, mouth, tear], {4: 0, 1: 1, 7: 2}
    )
    expressions(face, points[idx] - pivot, {name: a[idx] for name, a in keys.items()})
    patina(face, idx, keys, kit, game)
    ocular = material("Limball", (1, 1, 1), 0.18, root / (who + "Eye.jpg"))
    ocular.node_tree.nodes.get("Principled BSDF").inputs["IOR"].default_value = 1.385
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
        if not game:
            eye.modifiers.new("Corneal arc", "SUBSURF").render_levels = 2
    if not game:
        face.modifiers.new("Epidermis", "SUBSURF").render_levels = 2
    print("HEAD", who, len(idx), len(polys), flush=True)
    tree = KDTree(len(idx))
    for i in idx:
        tree.insert(basis[i], int(i))
    tree.balance()
    hair(who, tree, keys, game)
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
        shader.inputs["Melanin"].default_value = (
            0.64
            if mat.node_tree.nodes.get("Principled BSDF").inputs[0].default_value[0]
            < 0.05
            else 0.46
        )
        shader.inputs["Melanin Redness"].default_value = 0.58
        shader.inputs["Random Color"].default_value = 0.18
        shader.inputs["Roughness"].default_value = 0.32
        tree.links.new(shader.outputs[0], tree.nodes.get("Material Output").inputs[0])
    cv.materials.append(mat)
    cv.update_tag()
    return obj


def ribbons(name, p, width, mat, keys=None):
    # Taper each strip in the tangent plane. Use local forward for brows.
    d = np.gradient(p, axis=1)
    normal = p - [0, 0, 0.096] if keys is None else np.array([0, -1, 0])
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


def hair(who, tree, keys, game):
    kit = who == "Kit"
    rng = np.random.default_rng(1920 if kit else 1919)
    hue = (0.105, 0.041, 0.019) if kit else (0.039, 0.018, 0.011)
    cap = material("Chestnut", hue, 0.54)
    if game:
        fibre_map(cap, hue)
    brow = material("Umber", (0.052, 0.024, 0.014), 0.55)
    for kind, fn, n, mat in [
        ("Brows", "mind_eyebrows_11_Default", 6, brow),
        ("Sweep", "Combover_zoro_d", 8, cap),
    ]:
        brows = kind == "Brows"
        p = guides(fn, n)
        if game:
            p = p[:: 6 if brows else 8]
        elif brows:
            p = p[::2]
        ids = np.array([tree.find(co)[1] for co in p[:, 0]])
        p = p + (points - basis)[ids, None] - pivot
        if not brows and kit:
            p[:, :, 0] *= -1
            p[:, :, 2] += 0.007 * np.clip((p[:, :, 2] - 0.134) / 0.079, 0, 1)
        if not brows and not kit:
            p[:, :, 2] -= 0.006 * np.clip((p[:, :, 2] - 0.149) / 0.07, 0, 1)
        if brows:
            p[:, :, 1] -= 0.0005
            p[:, :, 2] = 0.108 + (p[:, :, 2] - 0.108) * 0.84
            p[:, :, 1] += rng.normal(0, 0.00028, (len(p), 1))
            p[:, :, 2] += rng.normal(0, 0.00044, (len(p), 1))
        if game:
            ribbons(
                kind,
                p,
                0.00022 if brows else 0.00185,
                mat,
                {k: v[ids] for k, v in keys.items()} if brows else None,
            )
        else:
            if not brows:
                copies = [p]
                for scale in [0.00072, 0.0012]:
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


def patina(o, ids, keys, kit, game):
    """Beard growth follows face triangles, including during speech."""
    m = o.data
    xyz = points[ids] - pivot
    rng = np.random.default_rng(529)

    def coverage(a):
        x, y, z = a.T
        x = np.abs(x)

        def smooth(v):
            u = np.clip(v, 0, 1)
            return u * u * (3 - 2 * u)

        cheek = smooth(
            (0.024 + 0.67 * x + 0.028 * smooth((x - 0.054) / 0.017) - z) / 0.012
        )
        cheek *= (
            smooth((0.025 - y) / 0.032)
            * smooth((z + 0.029) / 0.015)
            * smooth((0.079 - x) / 0.009)
        )
        cheek *= smooth(((x / 0.034) ** 2 + ((z - 0.027) / 0.018) ** 2 - 1) * 2.5)
        lipline = 0.0335 - 0.009 * (x / 0.027) ** 1.65
        lip = smooth((z - lipline + 0.002) / 0.004) * smooth(
            (lipline + 0.014 - z) / 0.004
        )
        lip *= (
            smooth((0.034 - x) / 0.009)
            * smooth((-y - 0.083) / 0.016)
            * smooth((x + 0.002) / 0.007)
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
        tint[:, :3] *= 1 - cover[:, None] * [0.42, 0.34, 0.24] - lip[:, None] * 0.08
    c = m.color_attributes.new(name="Weather", type="FLOAT_COLOR", domain="POINT")
    c.data.foreach_set("color", tint.ravel())
    if not game:
        tree = m.materials[0].node_tree
        bs = tree.nodes.get("Principled BSDF")
        color = tree.nodes.new("ShaderNodeVertexColor")
        color.layer_name = "Weather"
        mult = tree.nodes.new("ShaderNodeMixRGB")
        mult.blend_type = "MULTIPLY"
        mult.inputs[0].default_value = 1
        tree.links.new(bs.inputs[0].links[0].from_socket, mult.inputs[1])
        tree.links.new(color.outputs[0], mult.inputs[2])
        tree.links.new(mult.outputs[0], bs.inputs[0])
    if kit:
        return
    m.calc_loop_triangles()
    tri = np.array([t.vertices[:] for t in m.loop_triangles if t.material_index == 0])
    tri = tri[cover[tri].max(axis=1) > 0.01]
    a, b, d = xyz[tri].transpose(1, 0, 2)
    area = np.linalg.norm(np.cross(b - a, d - a), axis=1)
    tri = tri[rng.choice(len(tri), 6500 if game else 35000, p=area / area.sum())]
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
    length = rng.uniform(0.0006, 0.002, (len(p), 1)) + lip[:, None] * 0.003
    roots = p - normals * 0.00043
    ends = p + length * (0.85 * normals + flow * 0.76)
    strands3 = np.stack([roots, (roots + ends) / 2 + 0.00038 * normals, ends], axis=1)
    hue = material("Stubble", (0.043, 0.021, 0.011), 0.64)
    if game:
        ribbons(
            "Whiskers",
            strands3,
            0.00016,
            hue,
            {k: interp(v[ids]) for k, v in keys.items()},
        )
    else:
        attachments["Whiskers"] = (
            strands3,
            {k: interp(v[ids]) for k, v in keys.items()},
        )
        strands("Whiskers", strands3, 0.000065, hue)
