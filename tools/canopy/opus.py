"""Kit in the rain-washed forest of Principe, 1919. Meshes and materials only.

Run from the project root with runpy.run_path(..., run_name="__main__") on an
empty scene. Kit goes in the "Kit" collection and the set in "Forest".
"""
import math
import random
from itertools import chain
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

ROOT = Path.cwd()
TEX = ROOT / "v3" / "ridge"
rng = random.Random(1919)
nr = np.random.default_rng(1919)
TAU = math.tau


# ------------------------------------------------------------------ helpers
def collection(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c


KIT = collection("Kit")
FOREST = collection("Forest")


def put(name, data, coll, mat=None, matrix=None):
    ob = bpy.data.objects.new(name, data)
    coll.objects.link(ob)
    if mat and not data.materials:
        data.materials.append(mat)
    if matrix is not None:
        ob.matrix_world = matrix
    return ob


def make(name, v, f, mat=None, uv=None, smooth=True, tint=None):
    me = bpy.data.meshes.new(name)
    # foreach_set keeps this quick: from_pydata walks every face in Python
    v = np.asarray(v, np.float32)
    if isinstance(f, np.ndarray):
        size, flat = np.full(len(f), f.shape[1], np.int32), f.ravel()
    else:
        size = np.fromiter(map(len, f), np.int32, len(f))
        flat = np.fromiter(chain.from_iterable(f), np.int32, int(size.sum()))
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", v.ravel())
    me.loops.add(len(flat))
    me.loops.foreach_set("vertex_index", flat.astype(np.int32))
    me.polygons.add(len(size))
    me.polygons.foreach_set("loop_start", (np.cumsum(size) - size).astype(np.int32))
    me.update(calc_edges=True)
    if smooth:
        me.shade_smooth()
    idx = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", idx)
    if uv is not None:
        layer = me.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", np.asarray(uv, np.float32)[idx].ravel())
    if tint is not None:
        a = me.attributes.new("tint", "FLOAT", "POINT")
        a.data.foreach_set("value", np.asarray(tint, np.float32))
    if mat:
        me.materials.append(mat)
    me.update()
    return me


class Bag:
    """Accumulates many small pieces into one mesh."""

    def __init__(self):
        self.v, self.f, self.uv, self.t, self.n = [], [], [], [], 0

    def add(self, v, f, uv=None, tint=0.5):
        v = np.asarray(v, float)
        self.v.append(v)
        self.f.extend([tuple(i + self.n for i in q) for q in f])
        self.uv.append(np.zeros((len(v), 2)) if uv is None else np.asarray(uv, float))
        self.t.append(np.broadcast_to(np.asarray(tint, float), (len(v),)))
        self.n += len(v)

    def mesh(self, name, mat, smooth=True):
        return make(name, np.concatenate(self.v), self.f, mat, np.concatenate(self.uv), smooth,
                    np.concatenate(self.t))


def grid_faces(rows, cols, wrap=False):
    r, c = np.meshgrid(np.arange(rows - 1), np.arange(cols if wrap else cols - 1), indexing="ij")
    c2 = (c + 1) % cols
    return np.stack([r * cols + c, r * cols + c2, (r + 1) * cols + c2, (r + 1) * cols + c], -1).reshape(-1, 4)


def spline(pts, n):
    """Catmull-Rom through points (any dimension)."""
    p = np.asarray(pts, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, len(p) - 3 - 1e-6, n)
    i = t.astype(int)
    u = (t - i)[:, None]
    a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
    return 0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3)


def tube(pts, rad, n=10, segs=None, flat=1.0, wob=0.0, seed=0.0):
    """Loft with parallel transport. Returns verts, faces, uv."""
    pts, rad = np.asarray(pts, float), np.asarray(rad, float)
    if rad.ndim == 0:
        rad = np.full(len(pts), float(rad))
    if segs:
        q = spline(np.column_stack([pts, rad]), segs)
        pts, rad = q[:, :3], np.maximum(q[:, 3], 1e-5)
    t = np.gradient(pts, axis=0)
    t /= np.linalg.norm(t, axis=1)[:, None] + 1e-12
    u = np.cross(t[0], [0, 0, 1] if abs(t[0][2]) < .9 else [0, 1, 0])
    u /= np.linalg.norm(u)
    a = np.arange(n) / n * TAU
    out, uv = [], []
    ln = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    for k in range(len(pts)):
        u = u - t[k] * u.dot(t[k])
        u /= np.linalg.norm(u) + 1e-12
        w = np.cross(t[k], u)
        r = np.full(n, rad[k])
        if wob:
            r = r * np.array([1 + wob * noise.noise((math.cos(x) * 1.6 + seed, math.sin(x) * 1.6, ln[k] * 3 / max(rad[k], .02) * .12))
                              for x in a])
        out.append(pts[k] + (np.cos(a) * r)[:, None] * u + (np.sin(a) * r * flat)[:, None] * w)
        uv.append(np.column_stack([a / TAU, np.full(n, ln[k])]))
    f = grid_faces(len(pts), n, True).tolist()
    m = (len(pts) - 1) * n
    f += [tuple(range(n))[::-1], tuple(range(m, m + n))]
    return np.concatenate(out), f, np.concatenate(uv)


def ellipsoid(c, r, rot=None, nu=20, nv=12):
    v = []
    for i in range(nv + 1):
        p = math.pi * (i / nv * .996 + .002)
        for j in range(nu):
            v.append((math.sin(p) * math.cos(j / nu * TAU), math.sin(p) * math.sin(j / nu * TAU), math.cos(p)))
    v = np.array(v) * np.asarray(r)
    if rot is not None:
        v = v @ np.array(rot.to_3x3()).T
    f = grid_faces(nv + 1, nu, True)[:, ::-1].tolist()
    f += [tuple(range(nu)), tuple(range(nv * nu, nv * nu + nu))[::-1]]
    return v + np.asarray(c), f


def fuse(bag, voxel, smooth=4, factor=.5):
    """Voxel-union overlapping lofts into one continuous skin; returns co, faces."""
    me = make("tmp", np.concatenate(bag.v), bag.f)
    ob = bpy.data.objects.new("tmp", me)
    bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new("r", "REMESH")
    m.mode, m.voxel_size = "VOXEL", voxel
    s = ob.modifiers.new("s", "SMOOTH")
    s.iterations, s.factor = smooth, factor
    dg = bpy.context.evaluated_depsgraph_get()
    out = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return out


def coords(me):
    a = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", a)
    n = np.empty_like(a)
    me.vertices.foreach_get("normal", n)
    return a.reshape(-1, 3).astype(float), n.reshape(-1, 3).astype(float)


def setco(me, co):
    me.vertices.foreach_set("co", np.asarray(co, np.float32).ravel())
    me.shade_smooth()
    me.update()


def nz(x, y, z):
    return noise.noise((x, y, z))


# ---------------------------------------------------------------- materials
class Mat:
    def __init__(self, name, **inputs):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.t = self.m.node_tree
        self.b = next(n for n in self.t.nodes if n.type == "BSDF_PRINCIPLED")
        self.o = next(n for n in self.t.nodes if n.type == "OUTPUT_MATERIAL")
        for k, v in inputs.items():
            self.set(k.replace("_", " "), v)

    def set(self, k, v):
        s = self.b.inputs[k]
        if hasattr(v, "node"):
            self.t.links.new(v, s)
        else:
            s.default_value = (*v, 1) if isinstance(v, tuple) and len(v) == 3 and s.type == "RGBA" else v

    def node(self, kind, out=0, props=None, **inputs):
        n = self.t.nodes.new(kind)
        for k, v in (props or {}).items():
            setattr(n, k, v)
        for k, v in inputs.items():
            s = n.inputs[int(k[1:])] if k[0] == "i" and k[1:].isdigit() else n.inputs[k.replace("_", " ")]
            if hasattr(v, "node"):
                self.t.links.new(v, s)
            else:
                s.default_value = (*v, 1) if isinstance(v, tuple) and len(v) == 3 and s.type == "RGBA" else v
        return n.outputs[out]

    def pos(self, scale=(1, 1, 1), space="Object"):
        c = self.t.nodes.new("ShaderNodeTexCoord").outputs[space]
        return self.node("ShaderNodeMapping", Vector=c, Scale=scale)

    def noise(self, scale, vec=None, detail=5, rough=.55, dist=0.):
        kw = dict(Scale=scale, Detail=detail, Roughness=rough, Distortion=dist)
        if vec is not None:
            kw["Vector"] = vec
        return self.node("ShaderNodeTexNoise", **kw)

    def ramp(self, fac, *stops):
        n = self.t.nodes.new("ShaderNodeValToRGB")
        e = n.color_ramp.elements
        while len(e) < len(stops):
            e.new(.5)
        for el, (p, c) in zip(e, stops):
            el.position = p
            el.color = (c, c, c, 1) if isinstance(c, (int, float)) else (*c, 1)
        self.t.links.new(fac, n.inputs[0])
        return n.outputs[0]

    def mix(self, fac, a, b, mode="MIX"):
        n = self.t.nodes.new("ShaderNodeMix")
        n.data_type, n.blend_type = "RGBA", mode
        rgba = [s for s in n.inputs if s.type == "RGBA"]
        for s, v in ((n.inputs[0], fac), (rgba[0], a), (rgba[1], b)):
            if hasattr(v, "node"):
                self.t.links.new(v, s)
            else:
                s.default_value = (*v, 1) if isinstance(v, tuple) and len(v) == 3 else v
        return next(s for s in n.outputs if s.type == "RGBA")

    def math(self, op, a, b=0.):
        return self.node("ShaderNodeMath", props={"operation": op}, i0=a, i1=b)

    def bump(self, h, strength=.3, dist=.002, chain=None):
        kw = dict(Height=h, Strength=strength, Distance=dist)
        if chain is not None:
            kw["Normal"] = chain
        out = self.node("ShaderNodeBump", **kw)
        self.set("Normal", out)
        return out

    def image(self, img, vec=None, **props):
        n = self.t.nodes.new("ShaderNodeTexImage")
        n.image = img
        for k, v in props.items():
            setattr(n, k, v)
        if vec is not None:
            self.t.links.new(vec, n.inputs[0])
        return n.outputs[0]

    def attr(self, name):
        return self.node("ShaderNodeAttribute", 2, props={"attribute_name": name})

    def translucent(self, color, amount):
        tr = self.node("ShaderNodeBsdfTranslucent", Color=color)
        mx = self.t.nodes.new("ShaderNodeMixShader")
        mx.inputs[0].default_value = amount
        self.t.links.new(self.b.outputs[0], mx.inputs[1])
        self.t.links.new(tr, mx.inputs[2])
        self.t.links.new(mx.outputs[0], self.o.inputs[0])


def load(name):
    return bpy.data.images.load(str(TEX / name), check_existing=True)


def kit_photo():
    """Crop Kit from the portrait sheet and take the ginger down to light brown."""
    src = load("portraits.png")
    w, h = src.size
    a = np.empty(w * h * 4, np.float32)
    src.pixels.foreach_get(a)
    a = a.reshape(h, w, 4)[::-1, w // 2:, :].copy()       # row 0 is now the top
    yy, xx = np.mgrid[0:h, 0:a.shape[1]].astype(np.float32)
    rgb = a[..., :3]
    lum = rgb @ np.array([.3, .59, .11], np.float32)
    # hair region: above the hairline, plus the temples
    line = np.interp(xx[0], [0, 200, 235, 300, 420, 540, 640, 690, 720, 887], [470, 470, 330, 235, 175, 140, 160, 300, 460, 460])
    hair = np.clip((line[None] - yy) / 36 + .5, 0, 1)
    ear = np.clip(1 - np.maximum(0, (yy - 372) / 14), 0, 1)
    hair *= np.where((xx < 228) | (xx > 706), ear, 1)
    brown = np.stack([lum * 1.12, lum * .90, lum * .66], -1)
    rgb[:] = rgb * (1 - .72 * hair[..., None]) + brown * .72 * hair[..., None]
    # calm the redness of the skin slightly
    skin = (1 - hair)[..., None] * .14
    rgb[:] = rgb * (1 - skin) + lum[..., None] * np.array([1.12, .97, .86], np.float32) * skin
    img = bpy.data.images.new("Kit portrait, brown hair", a.shape[1], h)
    img.pixels.foreach_set(a[::-1].ravel())
    img.pack()
    return img


PHOTO = kit_photo()


def skin_material(name, photo):
    m = Mat(name, Roughness=.46, Subsurface_Weight=.16, Subsurface_Scale=.006, Specular_IOR_Level=.42, Coat_Weight=.07,
            Coat_Roughness=.28)
    m.set("Subsurface Radius", (1.0, .34, .18))
    p = m.pos()
    if photo:
        uv = m.node("ShaderNodeUVMap")
        img = m.image(PHOTO, uv, extension="EXTEND")
        col = m.node("ShaderNodeBrightContrast", Color=img, Bright=.035, Contrast=.04)
        col = m.node("ShaderNodeGamma", Color=col, Gamma=.86)
        h = m.node("ShaderNodeRGBToBW", Color=img)
        nrm = m.bump(h, .22, .0012)
    else:
        col = m.ramp(m.noise(34, p, 6), (.25, (.37, .165, .098)), (.55, (.50, .255, .162)), (.8, (.58, .32, .215)))
        frk = m.ramp(m.noise(260, p, 2), (.60, 1.), (.72, .62))
        col = m.mix(1., col, frk, "MULTIPLY")
        nrm = None
    m.set("Base Color", col)
    pores = m.node("ShaderNodeTexVoronoi", Vector=p, Scale=900.)
    m.bump(pores, .10, .0005, nrm)
    m.set("Roughness", m.ramp(m.noise(55, p, 4), (.3, .38), (.7, .54)))
    return m.m


def cloth(name, dark, light, weave=900., rough=.88, scale=9., bump=.35, sheen=.25, damp=0.):
    m = Mat(name, Roughness=rough, Sheen_Weight=sheen, Sheen_Roughness=.5, Specular_IOR_Level=.25)
    p = m.pos()
    n = m.noise(scale, p, 8, .62)
    col = m.ramp(n, (.28, dark), (.70, light))
    w1 = m.node("ShaderNodeTexWave", 1, props={"bands_direction": "Z"}, Vector=p, Scale=weave / 5.5, Distortion=1.2, Detail=2.)
    w2 = m.node("ShaderNodeTexWave", 1, props={"bands_direction": "DIAGONAL"}, Vector=p, Scale=weave / 5., Distortion=1.2, Detail=2.)
    wv = m.math("MULTIPLY", w1, w2)
    col = m.mix(1., col, m.ramp(wv, (0., .86), (.6, 1.04)), "MULTIPLY")
    if damp:
        z = m.node("ShaderNodeSeparateXYZ", 2, Vector=m.t.nodes.new("ShaderNodeNewGeometry").outputs["Position"])
        d = m.math("ADD", z, m.math("MULTIPLY", n, .35))
        col = m.mix(m.ramp(d, (.45, .85), (damp, 0.)), col, (.055, .026, .013))
    m.set("Base Color", col)
    m.bump(m.noise(140, p, 3), .2, .001, m.bump(wv, bump, .0007))
    return m.m


def tweed():
    m = Mat("Tweed", Roughness=.95, Sheen_Weight=.35, Specular_IOR_Level=.15)
    p = m.pos()
    a = m.node("ShaderNodeTexWave", 1, props={"bands_direction": "DIAGONAL"}, Vector=p, Scale=62., Distortion=2.5, Detail=3., Detail_Scale=3.)
    f = m.noise(520, p, 3, .7)
    col = m.ramp(f, (.34, (.035, .025, .016)), (.48, (.13, .095, .058)), (.60, (.25, .19, .12)), (.72, (.40, .33, .22)))
    col = m.mix(m.math("MULTIPLY", a, .5), col, (.07, .05, .033))
    fleck = m.ramp(m.noise(240, p, 1), (.70, 0.), (.76, 1.))
    col = m.mix(m.math("MULTIPLY", fleck, .5), col, (.30, .13, .045))
    m.set("Base Color", col)
    m.bump(f, .55, .0012, m.bump(a, .3, .0012))
    return m.m


def leather(name, dark, light, rough=.42):
    m = Mat(name, Coat_Weight=.12, Coat_Roughness=.3)
    p = m.pos()
    n = m.noise(24, p, 8, .7)
    m.set("Base Color", m.ramp(n, (.3, dark), (.72, light)))
    m.set("Roughness", m.ramp(m.noise(70, p, 4), (.3, rough - .1), (.7, rough + .2)))
    m.bump(m.node("ShaderNodeTexVoronoi", Vector=p, Scale=420.), .22, .0008, m.bump(n, .2, .002))
    return m.m


def leaf(name, dark, light, back, trans=.36, rough=.30, texture=None):
    m = Mat(name, Roughness=rough, Coat_Weight=.35, Coat_Roughness=.12, Specular_IOR_Level=.5)
    t = m.attr("tint")
    if texture:
        uv = m.node("ShaderNodeUVMap")
        img = m.image(load(texture), uv, extension="EXTEND")
        col = m.node("ShaderNodeHueSaturation", Color=img, Hue=.485, Saturation=.80, Value=.62)
        col = m.mix(m.ramp(t, (.55, 0.), (1., .7)), col, (.16, .095, .025))
        glow = m.mix(.55, m.node("ShaderNodeGamma", Color=img, Gamma=.8), back)
        m.bump(m.node("ShaderNodeRGBToBW", Color=img), .35, .006)
    else:
        rnd = m.node("ShaderNodeObjectInfo", props={}, out=0)
        rnd = m.t.nodes.new("ShaderNodeObjectInfo").outputs["Random"]
        g = m.math("ADD", m.math("MULTIPLY", t, .7), m.math("MULTIPLY", rnd, .3))
        col = m.ramp(g, (.1, dark), (.75, light), (.98, (.20, .17, .035)))
        glow = m.mix(.5, col, back)
        p = m.pos()
        m.bump(m.noise(40, p, 4), .25, .004)
    m.set("Base Color", col)
    m.translucent(glow, trans)
    return m.m


def bark(name, moss=.5, dark=(.028, .020, .014), light=(.17, .125, .085)):
    m = Mat(name, Coat_Weight=.15, Coat_Roughness=.25)
    p = m.pos((1, 1, .22))
    q = m.pos()
    n = m.noise(16, p, 9, .68, .6)
    col = m.ramp(n, (.28, dark), (.62, light), (.8, (.27, .23, .17)))
    lichen = m.ramp(m.noise(7, q, 6, .7), (.62, 0.), (.68, .75))
    col = m.mix(lichen, col, (.27, .29, .22))
    up = m.node("ShaderNodeSeparateXYZ", 2, Vector=m.t.nodes.new("ShaderNodeNewGeometry").outputs["Normal"])
    k = m.math("ADD", m.math("MULTIPLY", up, .30), m.noise(4.5, q, 7, .65))
    k = m.ramp(k, (.62 - .2 * moss, 0.), (.74 - .2 * moss, 1.))
    mossc = m.ramp(m.noise(90, q, 3), (.3, (.018, .040, .006)), (.7, (.10, .155, .022)))
    m.set("Base Color", m.mix(k, col, mossc))
    m.set("Roughness", m.mix(k, m.ramp(n, (.3, .28), (.6, .62)), (.95, .95, .95)))
    m.bump(m.noise(180, q, 3), .5, .006, m.bump(n, .8, .03))
    return m.m


def stone(name, img, scale, wet):
    m = Mat(name, Coat_Weight=.55 * wet, Coat_Roughness=.07, Specular_IOR_Level=.5)
    p = m.pos((scale,) * 3)
    t = m.image(load(img), p, projection="BOX", projection_blend=.3)
    q = m.pos()
    col = m.node("ShaderNodeHueSaturation", Color=t, Saturation=.8, Value=.62)
    up = m.node("ShaderNodeSeparateXYZ", 2, Vector=m.t.nodes.new("ShaderNodeNewGeometry").outputs["Normal"])
    k = m.ramp(m.math("ADD", m.math("MULTIPLY", up, .35), m.noise(3.5, q, 7, .7)), (.72 if wet else .92, 0.), (.86 if wet else 1.02, .9))
    mossc = m.ramp(m.noise(70, q, 3), (.3, (.016, .036, .006)), (.7, (.085, .135, .02)))
    m.set("Base Color", m.mix(k, col, mossc))
    m.set("Roughness", m.ramp(m.noise(9, q, 5), (.35, .10 if wet else .5), (.65, .42 if wet else .9)))
    g = m.node("ShaderNodeRGBToBW", Color=t)
    m.bump(m.noise(30, q, 8, .65), .5, .015, m.bump(g, .6, .03))
    return m.m


SKIN_FACE = skin_material("Kit skin, portrait", True)
SKIN = skin_material("Kit skin", False)
LINEN = cloth("Field linen", (.33, .275, .19), (.62, .55, .42), damp=.95, scale=6.)
DRILL = cloth("Drill trousers", (.105, .075, .045), (.225, .17, .105), weave=700, damp=.80)
RED = cloth("Madder neckerchief", (.20, .010, .008), (.47, .030, .020), weave=800, scale=14, sheen=.35, rough=.8)
TWEED = tweed()
STRAP = leather("Strap leather", (.060, .024, .010), (.22, .095, .036))
BOOT = leather("Boot leather", (.022, .012, .007), (.10, .050, .024), .36)
BRASS = Mat("Aged brass", Base_Color=(.52, .33, .11), Metallic=1., Roughness=.34).m
HORN = Mat("Horn", Base_Color=(.10, .055, .028), Roughness=.3).m
BANANA = leaf("Banana leaf", None, None, (.30, .52, .045), .40, .27, "banana.png")
FERN = leaf("Fern", (.012, .040, .008), (.075, .165, .022), (.26, .42, .045), .36, .38)
BROAD = leaf("Broadleaf", (.008, .034, .010), (.050, .125, .022), (.20, .38, .04), .30, .24)
CROWN = leaf("Canopy leaves", (.012, .040, .008), (.095, .165, .024), (.36, .48, .06), .44, .34)
LITTER = leaf("Fallen leaves", (.045, .020, .008), (.24, .105, .028), (.25, .1, .02), .08, .35)
BARK = bark("Mossed bark", .55)
WOOD = bark("Staff wood", -1.2, (.055, .028, .013), (.23, .135, .068))
ROCK = stone("Wet basalt", "basalt.png", .9, 1.)
GROUND = stone("Red earth trail", "trail.png", .42, 0.)


# --------------------------------------------------------------------- head
S = .000285                     # metres per portrait pixel
CX, EY = 468., 387.             # portrait axis and pupil line
HEAD = (Matrix.Translation((0, -.012, 1.64)) @ Matrix.Rotation(math.radians(19), 4, "Z")
        @ Matrix.Rotation(math.radians(2.5), 4, "Y") @ Matrix.Rotation(math.radians(-3), 4, "X"))

_T = np.array([
    # dz    half-width front  back
    (-.1225, .016, .050, .010), (-.119, .027, .068, .022), (-.112, .037, .0785, .034), (-.100, .0480, .0835, .046),
    (-.085, .0590, .0830, .058), (-.070, .0640, .0820, .068), (-.050, .0665, .0825, .080), (-.030, .0685, .0835, .090),
    (-.010, .0700, .0855, .097), (.010, .0710, .0880, .101), (.030, .0715, .0890, .102), (.050, .0705, .0860, .100),
    (.070, .0660, .0790, .094), (.090, .0570, .0660, .082), (.105, .0450, .0500, .064), (.117, .0290, .0320, .042),
    (.1245, .006, .0070, .009)])
_Z = np.linspace(_T[0, 0], _T[-1, 0], 700)
_P = []
for c in (1, 2, 3):
    q = np.interp(_Z, _T[:, 0], _T[:, c])
    pad = np.pad(q, 24, mode="reflect", reflect_type="odd")
    k = np.hanning(49)
    _P.append(np.convolve(pad, k / k.sum(), "valid"))


def g(px, py, x, y, sx, sy):
    return np.exp(-((px - x) / sx) ** 2 - ((py - y) / sy) ** 2)


EYES = ((305., 408., 352.), (640., 540., 588.))          # outer, inner corner, iris x


POLE = -.0705                    # front of the eyeballs, head space


def ball_at(rr):
    """Depth of the eye surface at squared distance rr; flattens into the canthi."""
    d = .0165 - np.sqrt(np.maximum(.0165 ** 2 - rr, 0))
    return POLE + .0058 * (1 - np.exp(-d / .0058))


def lids(px, eye):
    t = np.clip((px - eye[0]) / (eye[1] - eye[0]), 0, 1)
    s = np.sin(np.pi * t)
    return 393 - 1.5 * t - 21 * s ** .75, 393 - 1.5 * t + 12 * s ** .85


def relief(px, py):
    """Forward relief of the face (metres) in portrait pixels."""
    dx = px - 474
    ridge = np.interp(py, [345, 372, 395, 425, 460, 492, 508, 522, 535, 547, 560],
                      [0, .0035, .0055, .0100, .0155, .0212, .0225, .0205, .0135, .0045, 0])
    wide = np.interp(py, [345, 390, 430, 470, 505, 540], [44, 25, 27, 34, 41, 50])
    d = ridge * np.exp(-np.abs(dx / wide) ** 2.3)
    for sx in (-1, 1):
        d += .0078 * g(px, py, 474 + sx * 48, 520, 17, 17)
        d -= .0065 * g(px, py, 474 + sx * 34, 536, 13, 6)
        d -= .0018 * g(px, py, 474 + sx * 74, 528, 9, 24)
        d += .0048 * g(px, py, CX + sx * 105, 338, 82, 21)
        d -= .0090 * g(px, py, CX + sx * 112, 385, 50, 30)
        d -= .0035 * g(px, py, CX + sx * 66, 380, 18, 26)
        d += .0042 * g(px, py, CX + sx * 158, 468, 62, 44)
        d -= .0030 * g(px, py, CX + sx * 165, 590, 48, 60)
        d -= .0016 * g(px, py, 478 + sx * 108, 634, 14, 18)
    d += .0050 * g(px, py, 478, 632, 98, 58)
    d += .0036 * g(px, py, 478, 617, 66, 13) + .0050 * g(px, py, 478, 654, 58, 15)
    d -= .0040 * np.exp(-((py - 634.5 - 2 * np.cos((px - 478) / 22)) / 4.2) ** 2 - ((px - 478) / 88) ** 4)
    d -= .0012 * g(px, py, 477, 584, 8, 18)
    d -= .0045 * g(px, py, 478, 694, 58, 15)
    d += .0072 * g(px, py, 474, 757, 60, 40)
    d += .0020 * g(px, py, CX, 240, 130, 60)
    return d


def head_surface(theta, dz):
    w, f, b = (np.interp(dz, _Z, p) for p in _P)
    s, c = np.sin(theta), np.cos(theta)
    e = .86
    x = w * np.sign(s) * np.abs(s) ** e
    y = np.where(c > 0, -f * np.abs(c) ** e, b * np.abs(c) ** .95) + .006
    px, py = CX + x / S, EY - dz / S
    front = np.clip(c * 2.4, 0, 1)
    y = y - relief(px, py) * front
    z = dz.copy()
    eye_mask = np.zeros_like(x)
    for eye in EYES:
        ex, ez = (eye[2] - CX) * S, (EY - 388) * S
        rr = (x - ex) ** 2 + (z - ez) ** 2
        ball = ball_at(rr)
        up, lo = lids(px, eye)
        lo_x, hi_x = min(eye[:2]), max(eye[:2])
        inside = np.minimum(np.minimum(py - up, lo - py), np.minimum(px - lo_x, hi_x - px))
        k = np.clip(inside / 2.2 + .5, 0, 1) * front
        lid = ball - .0016
        near = np.clip(1.45 - np.sqrt(rr) / .0145, 0, 1)
        near = near * near * (3 - 2 * near)
        y = y * (1 - near) + np.minimum(y, lid) * near
        crease = np.exp(-((py - (up - 9)) / 3.) ** 2) * (px > lo_x) * (px < hi_x)
        y = y + .0010 * crease * front
        y = y * (1 - k) + (ball + .0002) * k
        eye_mask = np.maximum(eye_mask, k)
    # expression: brows lifted, lids a shade wider, a smile about to start
    for sx in (-1, 1):
        z = z + front * (.0034 * g(px, py, CX + sx * 85, 330, 75, 24) + .0009 * g(px, py, CX + sx * 118, 366, 46, 9))
        m = g(px, py, 478 + sx * 98, 632, 30, 26) * front
        z, x, y = z + .0036 * m, x + sx * .0018 * m, y + .0012 * m
        y = y - .0014 * g(px, py, CX + sx * 140, 500, 50, 40) * front
    lim = w / S * .955
    u = CX + np.clip(px - CX, -lim, lim)
    return np.stack([x, y, z], -1), np.stack([u / 887, 1 - py / 887], -1), eye_mask


def dense(lo, hi, n, bumps):
    q = np.linspace(lo, hi, 4000)
    d = np.ones_like(q)
    for c, s, a in bumps:
        d += a * np.exp(-((q - c) / s) ** 2)
    k = np.cumsum(d)
    k = (k - k[0]) / (k[-1] - k[0])
    return np.interp(np.linspace(0, 1, n), k, q)


def build_head():
    th = dense(-math.pi, math.pi, 263, [(-.36, .20, 9), (.36, .20, 9), (0, .3, 5), (0, .9, 3)])[:-1]
    dz = dense(-.1225, .1245, 236, [(0, .009, 7), (-.04, .014, 2.2), (-.071, .012, 3)])
    T, Z = np.meshgrid(th, dz)
    v, uv, _ = head_surface(T, Z)
    r, c = T.shape
    f = grid_faces(r, c, True).tolist()
    f += [tuple(range(c))[::-1], tuple(range((r - 1) * c, r * c))]
    put("Kit head", make("Kit head", v.reshape(-1, 3), f, SKIN_FACE, uv.reshape(-1, 2)), KIT, matrix=HEAD)

    # wet cornea: a clear lens in front of each eye
    m = Mat("Cornea")
    gl = m.node("ShaderNodeBsdfGlossy", Color=(1., 1., 1.), Roughness=.015)
    tr = m.node("ShaderNodeBsdfTransparent")
    fr = m.node("ShaderNodeFresnel", IOR=1.38)
    mx = m.t.nodes.new("ShaderNodeMixShader")
    for a, b in ((fr, 0), (tr, 1), (gl, 2)):
        m.t.links.new(a, mx.inputs[b])
    m.t.links.new(mx.outputs[0], m.o.inputs[0])
    lash = Bag()
    for e, eye in enumerate(EYES):
        c = ((eye[2] - CX) * S, 0., (EY - 388) * S)
        v = []
        for i in range(15):
            r = .0112 * i / 14 + 1e-5
            y = float(ball_at(r * r)) - .00025 - .0008 * math.exp(-(r / .0056) ** 4)
            for j in range(36):
                b = j / 36 * TAU
                v.append((c[0] + r * math.cos(b), y, c[2] + r * math.sin(b)))
        put(f"Kit cornea {e}", make("Cornea", v, grid_faces(15, 36, True).tolist(), m.m), KIT, matrix=HEAD)
        for low in (0, 1):
            for i in range(44 if low else 95):
                t = rng.uniform(.06, .97)
                px = eye[0] + (eye[1] - eye[0]) * t
                up, lo = lids(np.array(px), eye)
                py = float(lo if low else up)
                x, z = (px - CX) * S, (EY - py) * S + (0 if low else .0006)
                y = float(ball_at((x - c[0]) ** 2 + (z - c[2]) ** 2)) - .0017
                ln = rng.uniform(.003, .0045) if low else rng.uniform(.0055, .0085)
                side = (-1 if e == 0 else 1) * (1 - t) * .8 + rng.uniform(-.18, .18)
                s = -1 if low else 1
                pts = [(x, y, z), (x + side * ln * .4, y - ln * .62, z + s * ln * .05), (x + side * ln * .8, y - ln * .95, z + s * ln * .5)]
                hair_ribbon(lash, spline(pts, 5), .00009, (1, 0, .1))
    put("Kit eyelashes", lash.mesh("Lashes", HAIR), KIT, matrix=HEAD)

    # ears, modelled as folded shells with the portrait projected on them
    outl = np.array([(171, 374), (148, 386), (138, 425), (144, 470), (153, 515), (170, 552), (198, 576), (222, 573), (232, 545),
                     (232, 480), (226, 430), (205, 392)], float)
    outr = np.array([(745, 386), (763, 400), (768, 432), (762, 475), (752, 520), (738, 555), (715, 576), (700, 568), (695, 540),
                     (697, 480), (704, 435), (722, 398)], float)
    for sx, o in ((-1, outl), (1, outr)):
        loop = spline(np.vstack([o, o[:1]]), 65)[:-1]
        mid = loop.mean(0)
        v, uv = [], []
        rr = np.linspace(.02, 1, 26)
        for back in (0, 1):
            for r in (rr if not back else rr[::-1]):
                p = mid + (loop - mid) * r
                out = np.clip(sx * (p[:, 0] - CX) - 225, 0, 100) / 95
                y = .004 + .017 * out
                rim = np.exp(-((r - .86) / .09) ** 2) * (.3 + .7 * out)
                conch = np.exp(-((p[:, 0] - (CX + sx * 262)) / 22) ** 2 - ((p[:, 1] - 482) / 42) ** 2)
                anti = np.exp(-((r - .58) / .10) ** 2) * out
                y = y - .0045 * rim - .003 * anti + .010 * conch
                if back:
                    y = y + .0045 * math.sqrt(max(0, 1 - r ** 4)) + .001
                v.append(np.column_stack([(p[:, 0] - CX) * S * 1.02, y, (EY - p[:, 1]) * S]))
                q = mid + (p - mid) * .95
                uv.append(np.column_stack([q[:, 0] / 887, 1 - q[:, 1] / 887]))
        put(f"Kit ear {'L' if sx > 0 else 'R'}",
            make("Ear", np.concatenate(v), grid_faces(52, 64, True).tolist(), SKIN_FACE, np.concatenate(uv)), KIT, matrix=HEAD)


# --------------------------------------------------------------------- hair
def hair_material():
    m = Mat("Light brown hair", Roughness=.34, Specular_IOR_Level=.55, Coat_Weight=.15, Coat_Roughness=.35)
    t = m.attr("tint")
    m.set("Base Color", m.ramp(t, (0., (.050, .023, .010)), (.5, (.155, .078, .033)), (1., (.33, .185, .085))))
    m.translucent((.42, .21, .085), .22)
    return m.m


HAIR = hair_material()


def hair_ribbon(bag, pts, w, outward, tint=.35):
    n = len(pts)
    t = np.gradient(pts, axis=0)
    sd = np.cross(t, outward)
    sd /= np.linalg.norm(sd, axis=1)[:, None] + 1e-12
    taper = (w * np.clip(1.25 - np.linspace(0, 1, n) ** 2 * 1.15, .1, 1))[:, None]
    v = np.empty((2 * n, 3))
    v[::2], v[1::2] = pts - sd * taper, pts + sd * taper
    bag.add(v, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n - 1)], None, tint)


def build_hair():
    bag = Bag()
    locks = []
    for _ in range(150):                                  # sides and nape
        a = rng.choice((-1, 1)) * rng.uniform(1.12, 3.14)
        locks.append((a, rng.uniform(.018, .062), rng.uniform(.030, .052) * (1.25 if abs(a) > 2 else 1), 0))
    for _ in range(26):                                   # temple waves in front of the ears
        a = rng.choice((-1, 1)) * rng.uniform(1.02, 1.32)
        locks.append((a, rng.uniform(.030, .062), rng.uniform(.028, .044), 0))
    for a, ln in ((-.62, .042), (-.50, .050), (-.36, .046), (-.20, .038), (-.74, .038), (.55, .024), (.72, .030), (.86, .032), (-.9, .036)):
        locks.append((a, .064, ln, 1))                    # forelock escaping under the peak
        locks.append((a + rng.uniform(-.06, .06), .066, ln * .8, 1))
    for a, dz, ln, fore in locks:
        root, _, _ = head_surface(np.array([a]), np.array([dz]))
        root = root[0]
        out = np.array([math.sin(a), -math.cos(a), 0.])
        tan = np.array([math.cos(a), math.sin(a), 0.])
        curl, phase = rng.uniform(.004, .009), rng.uniform(0, TAU)
        sweep = rng.uniform(-.25, .25) + (.55 if fore else -.35 * math.copysign(1, a))
        flick = rng.uniform(.004, .016)
        base = rng.uniform(.2, .75)
        for _ in range(26 if fore else 27):
            o = nr.normal(0, 1, 3) * (.0022 if fore else .0036)
            l2 = ln * rng.uniform(.72, 1.12)
            u = np.linspace(0, 1, 9)
            fr = rng.uniform(.85, 1.15)
            wave = curl * np.sin(u * 5.2 * fr + phase) * u
            drop = -l2 * u * (1 - .15 * u)
            spread = 1 - .55 * u + .9 * u ** 3
            bow = .006 + .011 * np.sin(np.minimum(u * 2.6, math.pi)) * (.7 if fore else 1) + flick * u ** 2.5 + .3 * wave
            skull, _, _ = head_surface(np.full(9, a), np.clip(dz + drop, -.1, .12))
            away = np.where(dz + drop < 0, 1, .4)[:, None] * out * .002
            p = np.column_stack([skull[:, 0], skull[:, 1], dz + drop]) + away + out * bow[:, None] * (.6 if fore else 1)
            p += tan * (wave + sweep * l2 * u ** 1.3)[:, None] + o * spread[:, None]
            hair_ribbon(bag, p, rng.uniform(.00010, .00020), out + tan * rng.uniform(-.5, .5), min(1, max(0, base + rng.gauss(0, .14))))
    # brows: fine hairs over the photographed ones
    for sx in (-1, 1):
        for _ in range(190):
            t = rng.random()
            px = CX + sx * (42 + 165 * t)
            py = np.interp(t, [0, .45, 1], [342, 333, 352]) + rng.gauss(0, 5.5) * (1 - .6 * t)
            x, z = (px - CX) * S, (EY - py) * S
            w = np.interp(z, _Z, _P[0])
            a = math.copysign(math.asin(min(1, abs(x) / w) ** (1 / .86)), x)
            p, _, _ = head_surface(np.array([a]), np.array([z]))
            p = p[0] + np.array([0, -.0003, 0])
            l2 = rng.uniform(.005, .009)
            d = np.array([sx * (.45 + .55 * t), .10 + .35 * t, .75 - 1.0 * t + rng.uniform(-.2, .2)])
            d /= np.linalg.norm(d)
            q = [p, p + d * l2 * .5 + np.array([0, -.0010, 0]), p + d * l2 + np.array([sx * .001, -.0004, -.0004])]
            hair_ribbon(bag, spline(q, 5), .00008, (0, -1, 0), rng.uniform(.4, .85))
    put("Kit hair", bag.mesh("Hair", HAIR), KIT, matrix=HEAD)


# ---------------------------------------------------------------------- cap
def build_cap():
    n = 144
    a = np.arange(n) / n * TAU
    sa, ca = np.sin(a), np.cos(a)                          # a = 0 faces forward (-Y)
    fw = np.clip(ca, 0, 1)
    prof = [  # out, height above band, forward slump
        (-.004, -.002, 0), (.004, -.003, 0), (.0075, .002, 0), (.0078, .011, 0), (.012, .017, .1), (.018, .024, .5), (.0205, .034, .9),
        (.018, .044, 1.05), (.009, .054, 1.0), (-.004, .0650, .85), (-.026, .0715, .6), (-.050, .0760, .3), (-.072, .0785, .1)]
    pr = spline(np.array(prof), 44)
    v = []
    for o, h, sl in pr:
        rx, ryf, ryb = .0755 + o, .0935 + o, .106 + o
        x = rx * sa
        y = np.where(ca > 0, -ryf * ca, -ryb * ca) + .006
        y = y - .012 * sl * fw
        z = .050 + .013 * ca * min(1, rx / .0755) + h * (1 - .28 * fw * min(1, sl + .2)) + (.006 * sl * np.clip(-ca, 0, 1))
        z = z - .004 * sl * np.abs(sa) ** 3
        q = np.column_stack([x, y, z])
        if h > .008:
            for i in range(n):
                s = nz(x[i] * 24 + 3, y[i] * 24, z[i] * 30)
                f = nz(x[i] * 60, y[i] * 60 + 7, z[i] * 60)
                seam = -.0011 * math.exp(-((a[i] * 8 / TAU + .5) % 1 - .5) ** 2 / .0012)
                k = (.0052 * s + .0018 * f) * min(1, h / .02) + seam
                q[i] += k * np.array([sa[i] * .7, -ca[i] * .7, .7])
        v.append(q)
    rows = len(v)
    f = grid_faces(rows, n, True).tolist() + [tuple(range((rows - 1) * n, rows * n))]
    put("Kit tweed cap", make("Cap", np.concatenate(v), f, TWEED), KIT, matrix=HEAD)
    v, fb = ellipsoid((0, -.004, .1285), (.0075, .0075, .004))
    put("Kit cap button", make("Cap button", v, fb, TWEED), KIT, matrix=HEAD)
    # stiffened peak: closed crescent, curved down at the sides
    pv, cols, rws = [], 56, 12
    for side in (0, 1):
        for r in (np.linspace(0, 1, rws) if not side else np.linspace(1, 0, rws)):
            for b in np.linspace(-1.08, 1.08, cols):
                reach = .043 * math.cos(b / 1.08 * math.pi / 2) ** .62
                x = (.079 + .10 * reach * r) * math.sin(b)
                y = -(.0945) * math.cos(b) + .006 - reach * r
                z = .0605 - .0135 * (1 - math.cos(b)) * 1.7 - .013 * r ** 1.4 * math.cos(b) - .004 * abs(math.sin(b)) * r
                th = .0024 * math.sqrt(max(0, 1 - r ** 6))
                pv.append((x, y, z + (th if not side else -th)))
    put("Kit cap peak", make("Cap peak", pv, grid_faces(rws * 2, cols).tolist(), TWEED), KIT, matrix=HEAD)
    # wool nap catching the backlight
    nap = Bag()
    me = bpy.data.meshes["Cap"]
    co, no = coords(me)
    for i in nr.integers(n * 8, len(co), 3600):
        p, m_ = co[i], no[i]
        if m_.dot(co[i] - np.array([0, 0, .06])) < 0:
            m_ = -m_
        d = m_ + nr.normal(0, .6, 3)
        d /= np.linalg.norm(d)
        q = np.array([p, p + d * .0012, p + d * .0021 + nr.normal(0, .0005, 3)]) + nr.normal(0, .0007, 3)
        hair_ribbon(nap, q, .00005, (0, -1, .2), rng.uniform(.3, 1))
    put("Kit cap nap", nap.mesh("Cap nap", HAIR), KIT, matrix=HEAD)


# --------------------------------------------------------------------- body
def hand(axis_c, a, p, r, nm, flip=1):
    """A hand closed round a bar. a = bar axis (thumb end up), p = wrist-to-bar."""
    a = np.asarray(a, float) / np.linalg.norm(a)
    p = np.asarray(p, float)
    p = p - a * p.dot(a)
    p /= np.linalg.norm(p)
    s = np.cross(a, p) * flip
    C = np.asarray(axis_c, float)
    bag = Bag()
    R = r + .0082
    for k in range(4):
        off = .030 - k * .0195
        rad = (.0086, .0091, .0086, .0074)[k]
        end = (208, 220, 214, 196)[k]
        pts = [C + a * off * .92 + s * (R + .004) - p * .018]
        for d in np.linspace(12, end, 9):
            q = math.radians(d)
            sq = 1 + .10 * math.cos(4 * (q - .5))
            pts.append(C + a * (off + .0015 * math.sin(3 * q)) + (R * sq) * (math.cos(q) * s + math.sin(q) * p))
        rr = [rad * 1.12, rad * 1.13, rad, rad * 1.02, rad * .95, rad * 1.0, rad * .92, rad * .92, rad * .86, rad * .62]
        bag.add(*tube(pts, rr, 12, 30)[:2])
    pal = [C + s * (R + .004) - p * d + a * o for d, o in ((.075, -.004), (.050, 0), (.022, .001), (-.004, .001))]
    for o in (.026, .009, -.009, -.026):
        bag.add(*tube([q + a * o * k for q, k in zip(pal, (.55, .85, 1, .95))], [.014, .0145, .0125, .0095], 12, 14)[:2])
    th = [C + s * (R + .003) - p * .058 + a * .022, C + s * R * .75 - p * .034 + a * .046, C - s * R * .35 - p * R * .95 + a * .050,
          C - s * R * 1.0 + p * .002 + a * .047]
    bag.add(*tube(th, [.0135, .0125, .0102, .0072], 12, 18)[:2])
    wrist = C + s * (R + .004) - p * .092 - a * .003
    bag.add(*tube([wrist - p * .02, wrist, pal[0], pal[1]], [.0235, .0225, .024, .022], 14, 10, flat=1.)[:2])
    return bag, wrist


STRAP_A, STRAP_B = np.array([.085, 0, 1.478]), np.array([-.172, 0, .985])


def build_body():
    # --- shirt: torso and sleeves fused, then folded
    rings = np.array([(.930, .132, .088, .080, 0), (.985, .152, .104, .096, 0), (1.03, .158, .110, .100, 0), (1.12, .163, .112, .102, 0), (1.24, .172, .120, .110, 0),
                      (1.33, .176, .118, .114, .002), (1.395, .158, .100, .106, .008), (1.435, .124, .076, .088, .014), (1.468, .086, .058, .070, .018),
                      (1.500, .066, .052, .060, .020)])
    rg = spline(rings, 50)
    a = np.arange(56) / 56 * TAU
    v = []
    for z, w, fr, bk, y0 in rg:
        c, s = np.cos(a), np.sin(a)
        v.append(np.column_stack([w * np.sign(s) * np.abs(s) ** .88, np.where(c > 0, -fr * np.abs(c) ** .88, bk * np.abs(c) ** .88) + y0, np.full(56, z)]))
    bag = Bag()
    bag.add(np.concatenate(v), grid_faces(50, 56, True).tolist() + [tuple(range(56))[::-1], tuple(range(49 * 56, 50 * 56))])

    p_r = np.array([.93, -.36, .10])                       # right hand reaches across to the strap
    ax_r = STRAP_A - STRAP_B
    ax_r /= np.linalg.norm(ax_r)
    c_r = np.array([-.050, -.158, 1.232])
    hr, wr_r = hand(c_r, ax_r, p_r, .010, "R", -1)
    c_l = np.array([.405, -.245, 1.085])
    hl, wr_l = hand(c_l, (0, 0, 1), (.20, -.95, 0), .0165, "L", 1)

    sh_r, el_r = np.array([-.150, .012, 1.388]), np.array([-.292, .012, 1.128])
    sh_l, el_l = np.array([.150, .012, 1.388]), np.array([.296, .035, 1.128])
    for sh, el, wr in ((sh_r, el_r, wr_r), (sh_l, el_l, wr_l)):
        cuff = el + (wr - el) * .30
        inn = sh * np.array([.45, 1, 1]) + np.array([0, .004, .022])
        bag.add(*tube([inn, sh, (sh + el) / 2 + (0, 0, .004), el, cuff], [.054, .0590, .0545, .0515, .0530], 28, 44)[:2])
    me = fuse(bag, .0060, 4)
    co, no = coords(me)
    out = np.zeros(len(co))
    arms = [(sh_r, el_r, wr_r), (sh_l, el_l, wr_l)]
    for i, (x, y, z) in enumerate(co):
        side = arms[0] if x < 0 else arms[1]
        ab = side[1] - side[0]
        t = float(np.dot(co[i] - side[0], ab) / ab.dot(ab))
        d = np.linalg.norm(co[i] - (side[0] + ab * min(1, max(0, t))))
        arm = min(1, max(0, (abs(x) - .140) / .05)) if d < .12 else 0
        # torso: long soft drags toward the belt and strap, blousing at the waist
        q = 1 - abs(nz(x * 11 + z * 5.5, y * 6 + 4, z * 2.6)) * 2.3
        q2 = 1 - abs(nz(x * 24 - z * 9, y * 14, z * 6.0 + 9)) * 2.3
        drape = .0078 * max(q, -.3) ** 3 + .0036 * max(q2, -.2) ** 3 + .0045 * nz(x * 7, y * 7, z * 7)
        waist = math.exp(-((z - 1.035) / .035) ** 2)
        drape += waist * (.017 + .008 * nz(x * 38, y * 38, z * 4)) - .006 * math.exp(-((z - .985) / .018) ** 2)
        # sleeve: spiral compression folds packed round the elbow
        ang = math.atan2(y, x)
        pack = .35 + 1.3 * math.exp(-((t - .95) / .30) ** 2)
        s1 = 1 - abs(nz(x * 13, y * 13, t * 7.0 + .5 * ang)) * 2.4
        s2 = 1 - abs(nz(x * 27 + 5, y * 27, t * 13)) * 2.4
        fold = pack * (.0068 * max(s1, -.3) ** 3 + .0032 * max(s2, -.3) ** 3) + .003 * nz(x * 9, y * 9, z * 9)
        out[i] = drape * (1 - arm) + fold * arm - .003
        # placket ridge
        if abs(x) < .03 and y < 0 and arm == 0:
            out[i] += .0022 / (1 + math.exp((abs(x) - .0165) * 1600))
    setco(me, co + no * out[:, None])
    me.materials.clear()
    me.materials.append(LINEN)
    shirt = put("Kit linen shirt", me, KIT)
    co, no = coords(me)
    bvh = BVHTree.FromPolygons([tuple(c) for c in co], [tuple(p.vertices) for p in me.polygons])

    # forearms and hands
    for nm, hb, el, wr in (("R", hr, el_r, wr_r), ("L", hl, el_l, wr_l)):
        d = wr - el
        hb.add(*tube([el + d * .05, el + d * .28, el + d * .48, el + d * .78, wr + d * .04], [.040, .0435, .0395, .0285, .0232], 20, 24)[:2])
        hm = fuse(hb, .0037, 3, .45)
        c, n_ = coords(hm)
        k = np.array([.0009 * nz(*(q * 55)) + .0006 * nz(*(q * 130)) for q in c])
        setco(hm, c + n_ * k[:, None])
        hm.materials.clear()
        hm.materials.append(SKIN)
        put(f"Kit forearm and hand {nm}", hm, KIT)
        # rolled cuff
        cb = Bag()
        for j, (at, rad, ln) in enumerate(((.33, .0575, .024), (.40, .0545, .016))):
            c0 = el + d * at
            dd = d / np.linalg.norm(d)
            sec = [c0 - dd * ln, c0 - dd * ln * .7, c0, c0 + dd * ln * .7, c0 + dd * ln, c0 + dd * ln * .8]
            vv, ff, _ = tube(sec, [rad * .93, rad * 1.0, rad * 1.03, rad * 1.0, rad * .93, rad * .78], 48, 20, wob=.09, seed=j * 5 + (3 if nm == "R" else 0))
            cb.add(vv, ff)
        put(f"Kit rolled cuff {nm}", cb.mesh("Cuff", LINEN), KIT)

    # neck with the two muscle cords and the larynx
    pts = spline([(0, .012, 1.60), (0, .010, 1.54), (0, .016, 1.49), (0, .022, 1.43)], 60)
    v = []
    for k, (x0, y0, z0) in enumerate(pts):
        b = np.arange(72) / 72 * TAU
        r = .0555 + .010 * max(0, (1.49 - z0) / .06) ** 1.5
        t = (z0 - 1.44) / .14
        r = r * np.ones(72)
        for sx in (-1, 1):
            r += .0050 * np.exp(-((((b - sx * (.28 + .95 * t) + math.pi) % TAU) - math.pi) / .17) ** 2)
        r += .0050 * np.exp(-((((b + math.pi) % TAU) - math.pi) / .16) ** 2) * math.exp(-((z0 - 1.515) / .012) ** 2)
        v.append(np.column_stack([x0 + r * np.sin(b), y0 - r * np.cos(b) * .97, np.full(72, z0)]))
    put("Kit neck", make("Neck", np.concatenate(v), grid_faces(60, 72, True)[:, ::-1].tolist(), SKIN), KIT)

    # collar: one turned-down band, open at the throat
    v, cols = [], 90
    sec = np.array([(.004, -.012), (.003, .010), (.004, .026), (.008, .0325), (.013, .030), (.018, .018), (.0235, .000), (.029, -.016)])
    sec = spline(sec, 22)
    for i, (o, h) in enumerate(sec):
        for b in np.linspace(.42, TAU - .42, cols):
            f_ = max(0, math.cos(b)) ** 1.5
            fall = max(0, i / 21 - .35) / .65
            tip = math.exp(-((min(b, TAU - b) - .52) / .22) ** 2) * fall
            r = .0645 + o + .018 * f_ + .012 * tip + .0022 * nz(math.cos(b) * 5, math.sin(b) * 5, i * .12)
            z = 1.478 + h - .034 * f_ - .020 * tip + .004 * math.cos(b * 2)
            v.append((r * math.sin(b) * 1.05, .018 - r * math.cos(b), z))
    cm = make("Collar", v, grid_faces(22, cols).tolist(), LINEN)
    ob = put("Kit collar", cm, KIT)
    so = ob.modifiers.new("Cloth thickness", "SOLIDIFY")
    so.thickness = .0016

    def on_shirt(x, z, off):
        h = bvh.ray_cast(Vector((x, -.6, z)), Vector((0, 1, 0)))
        return np.array(h[0]) + np.array(h[1]) * off if h[0] else np.array([x, -.11, z])

    bb = Bag()
    for z in (1.375, 1.285, 1.195, 1.105):
        p = on_shirt(.002, z, .001)
        v, f = ellipsoid((0, 0, 0), (.0062, .0062, .0019), None, 18, 8)
        v = v @ np.array(Matrix.Rotation(math.radians(90), 3, "X")).T + p + (0, -.0015, 0)
        bb.add(v, f)
    put("Kit horn buttons", bb.mesh("Buttons", HORN), KIT)

    # cross-body strap: a loop hugged to the shirt by ray casting
    L = []
    d = STRAP_B - STRAP_A
    n_ = np.array([d[2], 0, -d[0]])
    mid = (STRAP_A + STRAP_B) / 2 + np.array([0, .008, 0])
    u = d / np.linalg.norm(d)
    for b in np.linspace(0, TAU, 161)[:-1]:
        dr = Vector(tuple(u * math.cos(b) + np.array([0, -1, 0]) * math.sin(b)))
        h = bvh.ray_cast(Vector(tuple(mid)) + dr * .7, -dr)
        L.append(np.array(h[0]) if h[0] else mid + np.array(dr) * .25)
    L = np.array(L)
    for _ in range(14):                                    # leather bridges the hollows of the cloth
        L = (np.roll(L, 1, 0) + np.roll(L, -1, 0) + 2 * L) / 4
    c = L - mid
    L = mid + c * (1 + .010 / np.linalg.norm(c, axis=1))[:, None]
    grip = np.exp(-(np.linalg.norm(L - c_r, axis=1) / .06) ** 2)[:, None]
    L = L * (1 - grip) + (c_r + ax_r * ((L - c_r) @ ax_r)[:, None]) * grip
    v = []
    wd = n_ / np.linalg.norm(n_)
    for q in L:
        o = q - mid
        o /= np.linalg.norm(o)
        for e, h in ((-.0185, 0), (-.0175, .0024), (-.0135, .0030), (-.0120, .0024), (.0120, .0024), (.0135, .0030), (.0175, .0024), (.0185, 0)):
            v.append(q + wd * e + o * h)
    f = grid_faces(160, 8).tolist() + [tuple((159 * 8 + j, 159 * 8 + j + 1, j + 1, j)) for j in range(7)]
    put("Kit leather strap", make("Strap", v, f, STRAP), KIT)
    st = Bag()
    for q0, q1 in zip(L[::1], np.roll(L, -1, 0)):
        o = (q0 - mid) / np.linalg.norm(q0 - mid)
        for e in (-.0152, .0152):
            st.add(*tube([q0 + wd * e + o * .003, (q0 + q1) / 2 + wd * e + o * .0036, q0 * .3 + q1 * .7 + wd * e + o * .003], .0005, 4)[:2])
    put("Kit strap stitching", st.mesh("Stitching", LINEN), KIT)
    k = int(np.argmin(np.abs(L[:, 2] - 1.36) + (L[:, 1] > 0) * 9))
    q, o = L[k], L[k] - mid
    o /= np.linalg.norm(o)
    t_ = np.roll(L, -1, 0)[k] - q
    t_ /= np.linalg.norm(t_)
    fr = [q + o * .0055 + wd * sx * .024 + t_ * sy * .016 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))]
    bk = Bag()
    for i in range(4):
        bk.add(*tube([fr[i], fr[i + 1]], .0021, 10)[:2])
        bk.add(*ellipsoid(fr[i], (.0023,) * 3, None, 10, 6))
    bk.add(*tube([q + o * .006 + t_ * .016, q + o * .009, q + o * .0065 - t_ * .017], .0016, 8, 8)[:2])
    put("Kit strap buckle", bk.mesh("Buckle", BRASS), KIT)

    # satchel at the right hip
    sb = Bag()
    for sz, off, z0 in (((.036, .115, .090), 0, .90), ((.040, .119, .052), -.004, .945)):
        v, f = ellipsoid((0, 0, 0), (1, 1, 1), None, 40, 24)
        v = np.sign(v) * np.abs(v) ** .36 * np.array(sz)
        v = v + np.array([-.218 + off, .015, z0])
        v += np.array([[.004 * nz(*(q * 14)), .003 * nz(*(q * 11 + 5)), .004 * nz(*(q * 13 + 9))] for q in v])
        sb.add(v, f)
    put("Kit satchel", sb.mesh("Satchel", STRAP), KIT)

    # --- trousers
    bag = Bag()
    a = np.arange(40) / 40 * TAU
    v = [np.column_stack([w * np.sin(a), -dp * np.cos(a) + .002, np.full(40, z)]) for z, w, dp in ((1.0, .150, .102), (.95, .160, .108), (.88, .168, .114), (.82, .160, .108), (.77, .12, .08))]
    bag.add(np.concatenate(v), grid_faces(5, 40, True)[:, ::-1].tolist() + [tuple(range(40)), tuple(range(160, 200))[::-1]])
    legs = [((-.086, 0, .90), (-.108, -.018, .50), (-.125, .010, .22)), ((.086, 0, .90), (.112, -.055, .51), (.135, -.045, .22))]
    for hp, kn, an in legs:
        bag.add(*tube([hp, (np.array(hp) + kn) / 2, kn, (np.array(kn) + an) / 2, an], [.094, .087, .073, .076, .060], 30, 44)[:2])
    me = fuse(bag, .0095, 3)
    co, no = coords(me)
    k = np.empty(len(co))
    for i, (x, y, z) in enumerate(co):
        kn = .45 + math.exp(-((z - .50) / .10) ** 2) + 1.5 * math.exp(-((z - .27) / .06) ** 2) + .6 * math.exp(-((z - .82) / .06) ** 2)
        q = 1 - abs(nz(x * 9, y * 9 + 3, z * 14 + x * 8)) * 2.3
        q2 = 1 - abs(nz(x * 16 + 8, y * 16, z * 24 - y * 14)) * 2.3
        k[i] = kn * (.0085 * max(q, -.3) ** 3 + .004 * max(q2, -.3) ** 3) + .005 * nz(x * 6, y * 6, z * 5)
    setco(me, co + no * k[:, None])
    me.materials.clear()
    me.materials.append(DRILL)
    put("Kit drill trousers", me, KIT)
    # belt
    v = []
    for z, o in ((.966, .000), (.967, .004), (.984, .005), (1.001, .004), (1.002, 0)):
        b = np.arange(80) / 80 * TAU
        v.append(np.column_stack([(.160 + o) * np.sign(np.sin(b)) * np.abs(np.sin(b)) ** .9, -(.114 + o) * np.sign(np.cos(b)) * np.abs(np.cos(b)) ** .9, np.full(80, z)]))
    put("Kit belt", make("Belt", np.concatenate(v), grid_faces(5, 80, True).tolist(), STRAP), KIT)
    bk = Bag()
    c = [(-.024, -.122, .964), (.024, -.122, .964), (.024, -.122, 1.004), (-.024, -.122, 1.004), (-.024, -.122, .964)]
    for i in range(4):
        bk.add(*tube([c[i], c[i + 1]], .0025, 8)[:2])
        bk.add(*ellipsoid(c[i], (.0027,) * 3, None, 8, 6))
    put("Kit belt buckle", bk.mesh("Belt buckle", BRASS), KIT)
    # boots
    for nm, (hp, kn, an), yaw in (("R", legs[0], -14), ("L", legs[1], 16)):
        bg = Bag()
        x, y = an[0], an[1]
        bg.add(*tube([(0, .012, .305), (0, .012, .24), (0, .014, .15), (0, .016, .09), (0, .02, .045)], [.057, .054, .046, .049, .046], 28, 26)[:2])
        bg.add(*tube([(0, .055, .043), (0, .0, .058), (0, -.075, .050), (0, -.140, .039), (0, -.186, .032)], [.036, .045, .043, .041, .022], 26, 28)[:2])
        bm = fuse(bg, .0068, 4)
        co, no = coords(bm)
        k = np.array([.0035 * nz(q[0] * 22, q[1] * 22, q[2] * 45) * (1 + math.exp(-((q[2] - .11) / .04) ** 2)) for q in co])
        co = co + no * k[:, None]
        co[:, 2] = np.maximum(co[:, 2], .012)
        setco(bm, co)
        bm.materials.clear()
        bm.materials.append(BOOT)
        mt = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        put(f"Kit boot {nm}", bm, KIT, matrix=mt)
        ol = spline([(0, .068), (.036, .045), (.038, 0), (.046, -.09), (.036, -.165), (0, -.200), (-.036, -.165), (-.044, -.09), (-.036, 0), (-.034, .045), (0, .068)], 61)[:-1]
        v = np.concatenate([np.column_stack([ol * k_, np.full(60, z)]) for z, k_ in ((-.004, .97), (0, 1), (.016, 1.02), (.018, .9))])
        put(f"Kit sole {nm}", make("Sole", v, grid_faces(4, 60, True).tolist() + [tuple(range(180, 240))], BOOT), KIT, matrix=mt)
        lace = Bag()
        for i in range(7):
            z = .085 + i * .027
            yy = -.052 - .012 * max(0, 3 - i) + .012
            for s in (-1, 1):
                lace.add(*tube([(-s * .017, yy + .008, z), (0, yy - .008, z + .012), (s * .017, yy + .008, z + .024)], .0016, 6, 8)[:2])
        put(f"Kit laces {nm}", lace.mesh("Laces", STRAP), KIT, matrix=mt)

    # walking staff cut from the forest
    z = np.linspace(-.02, 1.29, 60)
    pts = np.array([(c_l[0] + .012 * nz(q * 2.5, 1, 0) - .012 * nz(1.085 * 2.5, 1, 0), c_l[1] + .012 * nz(q * 2.5, 8, 0) - .012 * nz(1.085 * 2.5, 8, 0), q) for q in z])
    rad = np.array([.0165 + .0035 * max(0, nz(q * 11, 4, 2)) * 2 for q in z])
    rad[-1] *= .7
    put("Kit staff", make("Staff", *tube(pts, rad, 18, None, wob=.10)[:2], WOOD), KIT)
    return bvh


def build_neckerchief(bvh):
    # rolled cloth ring with twist folds
    n, m = 150, 34
    v = []
    for i in range(n):
        b = i / n * TAU
        f_ = max(0, math.cos(b))
        c = np.array([.0660 * math.sin(b), .016 - (.068 + .014 * f_) * math.cos(b), 1.507 - .034 * f_ ** 1.3 + .004 * math.sin(b * 3)])
        o = np.array([math.sin(b), -math.cos(b), 0])
        for j in range(m):
            q = j / m * TAU
            tw = q + b * 1.5
            r = 1 + .16 * math.sin(3 * tw) + .10 * math.sin(7 * tw + 2 * b) + .25 * nz(math.cos(b) * 5 + math.cos(q), math.sin(b) * 5, math.sin(q) * 1.4)
            v.append(c + o * math.cos(q) * .0115 * r + np.array([0, 0, 1]) * math.sin(q) * .0185 * r)
    f = [((i * m + j), ((i + 1) % n) * m + j, ((i + 1) % n) * m + (j + 1) % m, i * m + (j + 1) % m) for i in range(n) for j in range(m)]
    put("Kit neckerchief", make("Neckerchief", v, f, RED), KIT)
    # knot
    K = np.array([.004, -.078, 1.462])
    v, f = ellipsoid((0, 0, 0), (.0185, .0135, .0160), Matrix.Rotation(.35, 4, "Y"), 48, 28)
    v = np.array([q * (1 + .13 * math.sin(q[0] * 420 + q[2] * 260) + .35 * nz(*(q * 55))) for q in v]) + K
    put("Kit neckerchief knot", make("Knot", v, f, RED), KIT)
    # two tails, pleated at the knot and opening to points
    for s, ln, sw, tw in ((-1, .098, -.036, .5), (1, .084, .044, -.4)):
        rows, cols = 40, 26
        v = []
        for i in range(rows):
            t = i / (rows - 1)
            for j in range(cols):
                e = j / (cols - 1) * 2 - 1
                half = .0055 + .031 * math.sin(min(t * 1.35, 1) * math.pi / 2) * (1 - max(0, t - .52) / .52)
                z = -ln * t * (1 - .1 * e * s) - .014 * (1 - abs(e)) * t
                pleat = math.sin(e * 6.5 + s + t * 1.4) * .0062 * (1 - .35 * t) + .006 * nz(e * 1.5 + s * 4, t * 3, 2)
                x = sw * t ** .85 + e * half + .004 * math.sin(t * 5 + s)
                q = K + np.array([x + s * .006, -.007 - .017 * math.sin(t * 2.6) + pleat + abs(x) * .12 - .012 * t, z - .003])
                hit = bvh.ray_cast(Vector((q[0], -.6, q[2])), Vector((0, 1, 0)))[0]
                if hit:                                    # lie on the shirt front, never in it
                    q[1] = min(q[1], hit[1] - .0065 + .45 * pleat)
                v.append(q)
        ob = put(f"Kit neckerchief tail {s}", make("Tail", v, grid_faces(rows, cols).tolist(), RED), KIT)
        so = ob.modifiers.new("Cloth thickness", "SOLIDIFY")
        so.thickness = .0012


# ------------------------------------------------------------------- forest
def path_x(y):
    """Centre line of the trail."""
    return .95 + .10 * y + .55 * math.sin(max(0, y - 1.5) * .26) + .03 * max(0, y - 9)


def ground_z(x, y):
    d = abs(x - path_x(y))
    bank = max(0, d - 1.15)
    kit = 1 - math.exp(-((x * x + y * y) / .45) ** 2)
    z = .10 * bank ** 1.25 / (1 + .16 * bank) + .16 * nz(x * .55, y * .55, 1) * min(1, .25 + bank)
    z += .05 * nz(x * 1.9, y * 1.9, 5) + .018 * nz(x * 6, y * 6, 2)
    z -= .055 * math.exp(-(d / .7) ** 2) * (1 if y > .7 else .3)
    return z * kit + .02 * max(0, y - 5) * kit


def frond(bag, base, yaw, length, arch, lean, pairs=26, width=.24, kind="fern", droop=.0, tint=.4):
    """Compound leaf: arching rachis with tapered pinnae."""
    cy, sy = math.cos(yaw), math.sin(yaw)
    fwd, side = np.array([cy, sy, 0]), np.array([-sy, cy, 0])
    n = 18
    pts, ang, p = [], lean, np.array(base, float)
    for i in range(n):
        pts.append(p.copy())
        p = p + (fwd * math.cos(ang) + np.array([0, 0, 1]) * math.sin(ang)) * length / (n - 1)
        ang -= arch / (n - 1) * (.5 + 1.3 * i / n)
    pts = np.array(pts)
    v, f, _ = tube(pts, np.linspace(.010, .0018, n) * (length / 1.3), 5)
    bag.add(v, f, None, tint * .5 + .4)
    curve = spline(pts, 200)
    tang = np.gradient(curve, axis=0)
    tang /= np.linalg.norm(tang, axis=1)[:, None]
    for i in range(pairs):
        t = .14 + .85 * (i / (pairs - 1))
        k = int(t * 199)
        o, T = curve[k], tang[k]
        N = np.cross(T, side)
        prof = math.sin(math.pi * min(1, (t - .06) * 1.02) ** .72) ** .8
        L = width * length * max(.10, prof) * rng.uniform(.9, 1.08)
        for s in (-1, 1):
            d = side * s * .92 + T * (.36 + .35 * t) - N * -.02
            d /= np.linalg.norm(d)
            if kind == "fern":
                m = 7
                hw = L * .115 + .003
                vv = []
                for q in range(m):
                    u = q / (m - 1)
                    c = o + d * L * u - np.array([0, 0, 1]) * L * (.22 + droop) * u * u
                    wq = hw * (1 - u) ** .65 * (1.25 if q % 2 else .55)
                    vv += [c - T * wq, c + T * wq * .95 + d * hw * .3]
                bag.add(vv, [(2 * q, 2 * q + 1, 2 * q + 3, 2 * q + 2) for q in range(m - 1)], None,
                        tint + rng.uniform(-.12, .12) + (.14 * t))
            else:
                hw = .021 * length / 2.2
                vv = []
                sag = rng.uniform(.25, .55) + droop
                for q, wq in enumerate((.5, 1., .85, .05)):
                    u = q / 3
                    c = o + d * L * u - np.array([0, 0, 1]) * L * sag * u * u
                    vv += [c - T * hw * wq + N * hw * .35, c, c + T * hw * wq + N * hw * .35]
                bag.add(vv, [x for q in range(3) for x in ((3 * q, 3 * q + 1, 3 * q + 4, 3 * q + 3), (3 * q + 1, 3 * q + 2, 3 * q + 5, 3 * q + 4))],
                        None, tint + rng.uniform(-.12, .12))


def fern_plant(name, count, length, kind="fern", trunk=0., mat=None, pairs=26, width=.24, lean=(.75, 1.25)):
    bag = Bag()
    for i in range(count):
        yaw = i * 2.39996 + rng.uniform(-.25, .25)
        frond(bag, (0.03 * math.cos(yaw), .03 * math.sin(yaw), trunk), yaw, length * rng.uniform(.78, 1.1), rng.uniform(1.2, 1.9),
              rng.uniform(*lean), pairs, width, kind, 0, rng.uniform(.15, .62))
    return bag.mesh(name, mat or FERN)


def banana_leaf(bag, base, yaw, length, lean, arch, tint=.3, tears=6, width=.27):
    fwd, side = np.array([math.cos(yaw), math.sin(yaw), 0]), np.array([-math.sin(yaw), math.cos(yaw), 0])
    up = np.array([0, 0, 1.])
    pts, ang, p = [], lean, np.array(base, float)
    n = 31
    for i in range(n):
        pts.append(p.copy())
        p = p + (fwd * math.cos(ang) + up * math.sin(ang)) * length / (n - 1)
        ang -= arch / (n - 1) * (.35 + 1.5 * i / n)
    pts = np.array(pts)
    T = np.gradient(pts, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None]
    v, f, _ = tube(pts, np.linspace(.024, .004, n) * length / 2, 6)
    uvs = np.tile([.5, .5], (len(v), 1))
    bag.add(v, f, uvs, tint)
    start = int(n * .15)
    for s in (-1, 1):
        cuts = sorted(rng.sample(range(start + 2, n - 3), min(tears, 8)))
        segs, a0 = [], start
        for c in cuts + [n - 1]:
            segs.append((a0, c))
            a0 = c
        for a0, a1 in segs:
            hang = rng.uniform(.10, .55)
            skew = rng.uniform(-.03, .05)
            vv, uu = [], []
            m = 6
            for i in range(a0, a1 + 1):
                t = (i - start) / (n - 1 - start)
                w = width * length * .62 * (math.sin(math.pi * min(1, t * .93 + .07) ** .75) ** .55) * (1 if i < n - 1 else .1)
                N = np.cross(T[i], side)
                e_ = 0 if a1 == a0 else (i - a0) / (a1 - a0) - .5
                for j in range(m):
                    q = j / (m - 1)
                    rip = 1 - .07 * abs(e_) * 2 * (q > .6)
                    pnt = pts[i] + side * s * w * q * rip * (1 - .25 * hang * q) + N * -0 + up * (.10 * w * math.sin(q * 2.2) - hang * w * q * q)
                    pnt = pnt + T[i] * (w * .30 * q + skew * q) + up * .008 * math.sin(i * 1.9) * q
                    vv.append(pnt)
                    uu.append((.5 + s * q * .47, .04 + .92 * t))
            r = a1 - a0 + 1
            bag.add(vv, grid_faces(r, m).tolist(), uu, np.tile(tint + .45 * np.linspace(0, 1, m) ** 6 * rng.random(), r))


def banana_plant(name, leaves, height, length):
    bag = Bag()
    stem = Bag()
    stem.add(*tube([(0, 0, -.1), (.02, 0, height * .4), (.01, .02, height * .8), (0, .02, height * 1.05)], [.13, .105, .08, .045], 20, 24, wob=.12))
    for i in range(leaves):
        yaw = i * 2.4 + rng.uniform(-.3, .3)
        banana_leaf(bag, (.03 * math.cos(yaw), .03 * math.sin(yaw), height * rng.uniform(.9, 1.04)), yaw, length * rng.uniform(.75, 1.1),
                    rng.uniform(.85, 1.35), rng.uniform(1.3, 2.2), rng.uniform(.1, .6), rng.randint(4, 11))
    return bag.mesh(name, BANANA), stem.mesh(name + " stem", BARK)


def heart_leaf(bag, c, yaw, pitch, size, tint):
    """Cordate aroid / begonia blade with raised veins."""
    R = Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(pitch, 3, "Y")
    R = np.array(R)
    n, m = 32, 5
    v = [np.zeros(3)]
    for r in range(1, m):
        q = r / (m - 1)
        for i in range(n):
            a = i / n * TAU
            rad = (.62 + .38 * math.cos(a) ** 3 if math.cos(a) > 0 else .62 - .06 * math.cos(a)) - .44 * math.exp(-((a - math.pi) / .30) ** 2)
            rad *= 1 + .035 * math.sin(a * 9)
            z = -.20 * q * q * (1 + .6 * max(0, math.cos(a))) + .045 * math.cos(a * 8) * q * (1 - q) * 1.6 + .10 * abs(math.sin(a)) * q * (1 - .6 * q)
            v.append((rad * q * math.cos(a), rad * q * math.sin(a), z))
    v = np.array(v) * size @ R.T + np.asarray(c)
    f = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    f += [(1 + r * n + i, 1 + r * n + (i + 1) % n, 1 + (r + 1) * n + (i + 1) % n, 1 + (r + 1) * n + i)[::-1] for r in range(m - 2) for i in range(n)]
    rib = np.concatenate([[.9], np.tile(.10 * np.cos(np.arange(n) / n * TAU * 8), m - 1)])
    bag.add(v, f, None, tint + rib * .8)


def aroid(name, count, height, size):
    bag = Bag()
    for i in range(count):
        yaw = i * 2.4 + rng.uniform(-.4, .4)
        h = height * rng.uniform(.55, 1.1)
        r = h * rng.uniform(.35, .7)
        tip = np.array([r * math.cos(yaw), r * math.sin(yaw), h])
        bag.add(*tube([(0, 0, 0), tip * (.35, .35, .6), tip * (.8, .8, .98), tip], [.012, .009, .006, .004], 6, 10)[:2], None, .8)
        heart_leaf(bag, tip, yaw, rng.uniform(.35, .95), size * rng.uniform(.7, 1.15), rng.uniform(.15, .6))
    return bag.mesh(name, BROAD)


def leaf_mass(name, count, radius, size, squash=.6):
    bag = Bag()
    for i in range(count):
        d = nr.normal(0, 1, 3)
        d /= np.linalg.norm(d)
        c = d * radius * rng.uniform(.35, 1) ** .6 * np.array([1, 1, squash])
        c += .35 * radius * np.array([nz(*(c * 1.3)), nz(*(c * 1.3 + 7)), nz(*(c * 1.3 + 3))])
        a = nr.normal(0, 1, 3) + d * .5 - np.array([0, 0, .5])
        a /= np.linalg.norm(a)
        s = np.cross(a, d + nr.normal(0, .4, 3))
        s /= np.linalg.norm(s) + 1e-9
        n_ = np.cross(a, s)
        l_, w = size * rng.uniform(.6, 1.2), size * rng.uniform(.17, .27)
        v = [c, c + a * l_ * .4 + s * w - n_ * w * .3, c + a * l_ * .45, c + a * l_ * .4 - s * w - n_ * w * .3, c + a * l_ - n_ * -.1 * l_]
        bag.add(v, [(0, 1, 2), (0, 2, 3), (1, 4, 2), (2, 4, 3)], None, rng.uniform(.1, .85))
    return bag.mesh(name, CROWN, True)


def buttress_tree(name, r0, height, roots, seed, lean=(0, 0), reach=1.):
    """Trunk whose base opens into sinuous plank roots."""
    n, m = 112, 62
    rt = [(k / roots * TAU + rng.uniform(-.25, .25), rng.uniform(.6, 1.3), rng.uniform(.10, .2)) for k in range(roots)]
    v = []
    for i in range(m):
        t = (i / (m - 1)) ** 1.9
        z = t * height - .12
        for j in range(n):
            a = j / n * TAU
            r = r0 * (1 - .35 * t) * (1 + .10 * nz(math.cos(a) * 1.5 + seed, math.sin(a) * 1.5, z * .7) + .05 * math.sin(a * 5 + z * 1.4 + seed))
            for ra, ln, w in rt:
                b = (a - ra - .28 * nz(z * 1.4, ra * 3, seed) - .25 * z / (1 + z) + math.pi) % TAU - math.pi
                fl = math.exp(-max(0, z + .1) / (.42 * reach * ln)) * ln * reach
                r += fl * r0 * 2.2 * math.exp(-(b / (w * (1 + .9 * z))) ** 2)
            r += r0 * .05 * nz(math.cos(a) * 7, math.sin(a) * 7, z * 1.6 + seed)
            v.append((r * math.cos(a) + lean[0] * z + .1 * math.sin(z * .6 + seed), r * math.sin(a) + lean[1] * z, z))
    return make(name, v, grid_faces(m, n, True).tolist(), BARK)


def rock_mesh(name, seed, sub=20):
    v, f = ellipsoid((0, 0, 0), (1, 1, 1), None, sub * 2, sub)
    pl = [(nr.normal(0, 1, 3), rng.uniform(.62, .86)) for _ in range(13)]
    pl = [(p / np.linalg.norm(p), d) for p, d in pl]
    for i, q in enumerate(v):
        for p, d in pl:                                    # cleaved planes give basalt its facets
            e = q.dot(p) - d
            if e > 0:
                q = q - p * e * .93
        v[i] = q * (1 + .16 * nz(*(q * 1.7 + seed)) + .05 * nz(*(q * 5 + seed)) + .018 * nz(*(q * 14)))
    return make(name, v, f, ROCK)


def place(name, data, x, y, scale=1., yaw=None, z=None, tilt=(0, 0), mat=None, sink=0.):
    zz = ground_z(x, y) - sink if z is None else z
    sc = Matrix.Diagonal((*((scale,) * 3 if isinstance(scale, (int, float)) else scale), 1))
    M = Matrix.Translation((x, y, zz)) @ Matrix.Rotation(rng.uniform(0, TAU) if yaw is None else yaw, 4, "Z") @ Matrix.Rotation(tilt[0], 4, "X") @ Matrix.Rotation(tilt[1], 4, "Y") @ sc
    return put(name, data, FOREST, mat, M)


def build_forest():
    # ground
    xs = np.concatenate([np.linspace(-16, -3, 26)[:-1], np.linspace(-3, 5, 90), np.linspace(5, 20, 28)[1:]])
    ys = np.concatenate([np.linspace(-6, 5, 95), np.linspace(5, 30, 46)[1:]])
    v = [(x, y, ground_z(x, y)) for y in ys for x in xs]
    put("Forest floor", make("Forest floor", v, grid_faces(len(ys), len(xs)).tolist(), GROUND), FOREST)
    water = Mat("Rain pools", Base_Color=(.060, .034, .018), Roughness=.04, Specular_IOR_Level=.6)
    water.bump(water.noise(7, water.pos(), 2), .04, .01)
    for i, (x, y, r) in enumerate(((1.25, 1.1, .52), (.8, 2.7, .60), (1.75, 4.4, .75), (1.7, 6.9, .8), (1.25, -1.0, .42), (2.1, 10, 1.))):
        zz = min(ground_z(x + a, y + b) for a in np.linspace(-.3, .3, 5) for b in np.linspace(-.3, .3, 5)) + .020
        pts = [(x, y, zz)] + [(x + r * math.cos(a) * (1 + .3 * nz(math.cos(a) * 2, math.sin(a) * 2, i)), y + r * 1.2 * math.sin(a), zz) for a in np.arange(48) / 48 * TAU]
        put(f"Rain pool {i}", make("Rain pool", pts, [(0, 1 + k, 1 + (k + 1) % 48) for k in range(48)], water.m), FOREST)

    # rocks
    rocks = [rock_mesh(f"Basalt {i}", i * 9.1) for i in range(5)]
    for x, y, s in ((-.95, .75, .42), (-1.45, .35, .30), (-.55, 1.15, .22), (2.35, .95, .50), (2.95, .45, .36), (2.05, 1.55, .26), (-1.9, 1.7, .62), (3.4, 2.4, .8),
                    (-.35, 2.9, .40), (2.95, 4.2, .55), (.15, 4.9, .55), (3.4, 6.6, .7), (.5, 7.6, .6), (-1.25, -.55, .16), (1.95, -.55, .17), (2.3, -1.0, .22), (-.75, .25, .11),
                    (1.75, .55, .13), (-2.7, 3.2, .9)):
        place("Wet basalt", rng.choice(rocks), x, y, (s * rng.uniform(.9, 1.35), s, s * rng.uniform(.6, .95)), tilt=(rng.uniform(-.3, .3), rng.uniform(-.3, .3)), sink=s * .12)
    for _ in range(90):
        y = rng.uniform(-2.8, 9)
        s = rng.uniform(.02, .07)
        x = path_x(y) + rng.choice((-1, 1)) * abs(rng.gauss(.75, .4))
        if math.hypot(x, y) > .42:
            place("Trail stone", rng.choice(rocks[:2]) if s > .06 else PEBBLE, x, y, (s * 1.3, s, s * .7), sink=0)

    # great tree on the left of the path, a second on the right
    place("Ocá tree", buttress_tree("Buttress tree A", .40, 11, 7, 3., (-.02, .01), 1.0), -2.15, 4.3, 1, .5)
    place("Ocá tree far", buttress_tree("Buttress tree B", .34, 12, 6, 8., (.03, 0), .9), 4.6, 6.2, 1, 1.1)
    # gnarled roots crossing the bank and trail
    rb = Bag()
    for sx, sy, tx, ty, r in ((-1.7, 3.7, 1.1, 2.4, .070), (-1.7, 3.8, .7, 3.6, .085), (-1.6, 3.6, -.7, 1.6, .075), (-2.0, 3.4, -1.7, .9, .08), (-1.4, 4.1, 2.2, 5.1, .08), (4.0, 5.6, 2.2, 3.4, .08),
                              (4.1, 5.8, 1.5, 6.2, .07), (4.1, 5.5, 3.3, 1.6, .09), (-1.5, 3.7, .35, 1.75, .045), (-1.1, 2.6, .2, 2.75, .04), (3.0, 3.0, 1.6, 2.1, .04)):
        p, seed = [], rng.uniform(0, 90)
        for t in np.linspace(0, 1, 15):
            x = sx + (tx - sx) * t + .42 * nz(t * 3.4, seed, 0)
            y = sy + (ty - sy) * t + .42 * nz(t * 3.4, seed, 9)
            p.append((x, y, ground_z(x, y) + r * (.55 - 1.3 * t ** 3) + .10 * max(0, nz(t * 6, seed, 4))))
        rb.add(*tube(p, r * (1.25 - .95 * np.linspace(0, 1, 15) ** .8), 14, 90, wob=.55, seed=seed))
    put("Gnarled roots", rb.mesh("Gnarled roots", BARK), FOREST)

    # understorey stock
    fernA, fernB = fern_plant("Wood fern A", 11, .85, pairs=22), fern_plant("Wood fern B", 9, 1.05, pairs=24, width=.27)
    crownF = fern_plant("Tree fern crown", 11, 2.0, pairs=25, width=.27, lean=(.35, 1.0))
    palm = fern_plant("Oil palm crown", 12, 3.4, "palm", 0, CROWN, 30, .27, (.45, 1.35))
    ar = [aroid("Aroid A", 7, .75, .30), aroid("Aroid B", 9, .5, .22), aroid("Aroid C", 6, 1.2, .46)]
    nest = Bag()
    for i in range(13):                                    # bird's-nest fern for the trunks
        banana_leaf(nest, (0, 0, 0), i * 2.4, rng.uniform(.45, .7), rng.uniform(.5, 1.2), 1.3, .2, 0, .16)
    nest = nest.mesh("Nest fern", BANANA)

    for x, y, s, k in ((-1.05, 1.35, 1.0, 0), (-1.65, 2.2, 1.2, 1), (-.75, 2.2, .75, 0), (2.5, 1.7, 1.0, 1), (3.1, 1.1, 1.05, 0), (2.75, 2.9, 1.1, 0), (-.35, 3.9, .95, 1), (3.0, 5.0, 1.1, 1),
                       (.1, 6.1, 1.1, 0), (-2.6, 1.0, 1.2, 1), (-1.75, -1.05, .62, 0), (2.35, -.6, .72, 1), (2.65, 3.7, .8, 0), (3.4, 7.4, 1.2, 0), (.6, 8.8, 1.2, 1), (3.8, 9.8, 1.4, 0)):
        place("Wood fern", (fernA, fernB)[k], x, y, s)
    for x, y, s, k in ((-1.35, 1.8, 1.0, 0), (-.95, 3.05, 1.1, 2), (2.15, 2.35, .85, 1), (3.35, 3.4, 1.25, 2), (-1.25, .95, .7, 1), (2.65, .75, .8, 1), (-2.4, 2.4, 1.3, 2), (.05, 5.4, 1.0, 2),
                       (2.65, 6.1, 1.0, 0), (-1.95, .1, .9, 0), (3.6, .1, 1.1, 2), (-.6, 7.2, 1.3, 2), (4.2, 8.3, 1.4, 2), (-.55, 1.6, .55, 1), (2.75, -1.35, .75, 0), (1.95, .15, .4, 1), (-1.1, .1, .45, 1)):
        place("Giant aroid", ar[k], x, y, s)

    # tree ferns with fibrous trunks
    for x, y, h, s in ((-1.55, 3.0, 2.0, .95), (3.75, 4.4, 2.5, 1.0), (-.9, 6.6, 2.9, 1.05), (4.9, 9.3, 3.2, 1.15), (.3, 11.5, 3.0, 1.2), (-4.4, 5.6, 3.0, 1.3)):
        z0 = ground_z(x, y)
        t = tube([(x, y, z0 - .1), (x + .05, y, z0 + h * .5), (x, y + .04, z0 + h)], [.11, .075, .085], 14, 26, wob=.6, seed=x)
        put("Tree fern trunk", make("Tree fern trunk", *t[:2], BARK), FOREST)
        place("Tree fern crown", crownF, x, y + .04, s, z=z0 + h)
    # bananas
    for i, (x, y, h, ln, s, yaw) in enumerate(((-2.9, 1.9, 1.75, 2.1, 1, .4), (3.95, 2.7, 1.9, 2.1, 1, 2.2), (-1.7, 6.0, 2.3, 2.3, 1.1, 1.), (5.4, 5.0, 2.2, 2.3, 1.15, 0.))):
        lf, st = banana_plant(f"Banana {i}", 8, h, ln)
        place("Banana leaves", lf, x, y, s, yaw)
        place("Banana stem", st, x, y, s, yaw)
    # foreground frame for the wide shot, behind the close camera
    fg = Bag()
    banana_leaf(fg, (3.0, -2.15, 1.55), math.radians(168), 1.35, .95, 1.9, .2, 7, .24)
    banana_leaf(fg, (3.1, -2.0, 1.25), math.radians(150), 1.15, .75, 1.7, .35, 5, .24)
    put("Foreground banana", fg.mesh("Foreground banana", BANANA), FOREST)
    place("Foreground fern", fernA, -.75, -1.95, .55)
    place("Foreground fern", fernB, 2.3, -2.15, .60)

    # palms and the receding canopy
    for x, y, h, s in ((-4.6, 9.5, 5.2, 1.0), (6.4, 11.5, 6.0, 1.1), (-1.4, 14, 5.6, 1.15), (4.0, 17, 6.5, 1.2), (-7, 15, 6.5, 1.3), (9.5, 17, 6.8, 1.3)):
        z0 = ground_z(x, y)
        t = tube([(x + .3, y, z0 - .2), (x + .12, y, z0 + h * .5), (x, y, z0 + h)], [.24, .17, .19], 16, 36, wob=.4, seed=y)
        put("Palm trunk", make("Palm trunk", *t[:2], BARK), FOREST)
        place("Palm crown", palm, x, y, s, z=z0 + h)
    slim = [make(f"Forest trunk {i}", *tube([(0, 0, -.3), (.1 * i, 0, 1), (.3 * nz(i, 1, 1), .2, 5), (.8 * nz(i, 5, 1), .3, 13)], [.30, .19, .15, .11], 16, 40, wob=.3, seed=i * 4.)[:2], BARK) for i in range(3)]
    for x, y, s in ((-3.6, 7.2, 1.2), (-5.5, 6.6, 1.4), (-2.6, 10.5, 1.3), (-6.5, 11.5, 1.6), (-3.8, 14.5, 1.5), (-.9, 18, 1.6), (6.9, 8.6, 1.4), (5.6, 13.2, 1.4), (8.4, 13.6, 1.6), (6.4, 19, 1.7),
                    (-8.5, 18, 1.8), (-5.2, 20, 1.8), (10.5, 20, 1.9), (2.3, 22.5, 1.7), (-3.3, 5.6, .8), (7.4, 6.4, 1.1), (-10, 13, 1.7), (12, 15, 1.8)):
        place("Forest trunk", rng.choice(slim), x, y, (s, s, 1))
    mass = [leaf_mass(f"Leaf mass {i}", 430, 1.35, .35) for i in range(3)]
    far = [leaf_mass(f"Far leaf mass {i}", 300, 1.35, .50) for i in range(2)]
    for x, y, z, s in ((-3.5, 4.6, 3.6, 1.0), (-4.3, 4.2, 1.6, 1.2), (-3.4, 6.6, 2.0, 1.2), (-2.4, 7.6, 3.9, 1.2), (-4.4, 7.6, 4.4, 1.4), (-1.9, 5.6, 5.2, 1.0), (7.2, 5.2, 4.6, 1.1), (6.2, 5.4, 2.1, 1.2),
                       (5.6, 8.2, 1.7, 1.2), (-5.4, 9.5, 2.2, 1.6), (-2.9, 9.8, 1.4, 1.3), (-1.5, 9.0, 1.1, .9), (4.9, 10.8, 1.5, 1.2), (7.4, 9.8, 2.6, 1.6), (7.5, 9.6, 5.6, 1.5), (-.2, 8.6, 5.9, 1.1),
                       (-3.0, 3.1, 1.1, .7), (4.8, 3.6, 1.1, .8)):
        place("Understorey foliage", rng.choice(mass), x, y, s, z=ground_z(x, y) + z)
    for _ in range(48):
        y = rng.uniform(11.5, 26)
        x = path_x(y) + rng.choice((-1, 1)) * rng.uniform(3.0 + (y - 11) * .05, 4 + y * .55)
        place("Receding canopy", rng.choice(far), x, y, rng.uniform(1.2, 2.2), z=ground_z(x, y) + rng.choice((.8, 1.6, 3.2, 5.2, 7.2)) * rng.uniform(.8, 1.2))
    for x, y, z, k in ((1.2, 25, .8, 2.0), (3.6, 26, 1.0, 2.2), (6.0, 25, .8, 2.0), (2.4, 28, 2.6, 2.3), (5.0, 28, 2.8, 2.3)):
        place("Forest beyond the trail", rng.choice(far), x, y, k, z=ground_z(x, y) + z)
    # epiphytes and lianas on the great tree
    for x, y, z, s in ((-1.80, 3.90, 2.15, .8), (-2.45, 3.92, 3.0, .9), (4.2, 5.86, 2.5, .9)):
        place("Nest fern", nest, x, y, s, z=z)
    lb = Bag()
    for x0, y0, x1, y1, h0, h1, sag in ((-2.0, 4.0, -.6, 6.4, 5.6, 5.2, 2.2), (-1.8, 4.0, 4.3, 6.0, 6.2, 6.0, 1.9), (4.3, 5.9, 5.6, 8.0, 5.4, 5.8, 2.0), (-2.4, 3.9, -3.6, 5.2, 4.6, 5.0, 2.4), (-1.65, 3.9, -1.45, 3.7, 6.0, .1, 0), (4.15, 5.8, 3.9, 5.5, 6.0, .1, 0)):
        p = [(x0 + (x1 - x0) * t + .10 * nz(t * 5, x0, 1), y0 + (y1 - y0) * t + .1 * nz(t * 5, y0, 7), h0 + (h1 - h0) * t - sag * 4 * t * (1 - t)) for t in np.linspace(0, 1, 12)]
        lb.add(*tube(p, .017, 7, 60, wob=.4, seed=x0))
        for q in spline(p, 15):
            if rng.random() < .75:
                heart_leaf(lb_leaf, q + nr.normal(0, .04, 3), rng.uniform(0, TAU), rng.uniform(.8, 1.6), rng.uniform(.06, .13), rng.uniform(.2, .7))
    put("Lianas", lb.mesh("Lianas", BARK), FOREST)
    put("Liana leaves", lb_leaf.mesh("Liana leaves", BROAD), FOREST)

    # litter, seedlings and moss tufts
    lit, sp = Bag(), Bag()
    for _ in range(900):
        y = rng.uniform(-3, 8)
        x = path_x(y) + rng.gauss(0, 1.5)
        z = ground_z(x, y) + .006
        a, l_ = rng.uniform(0, TAU), rng.uniform(.03, .09)
        d, s = np.array([math.cos(a), math.sin(a), rng.uniform(-.1, .25)]), np.array([-math.sin(a), math.cos(a), rng.uniform(-.3, .3)])
        c = np.array([x, y, z])
        cu = np.array([0, 0, l_ * rng.uniform(.05, .3)])
        lit.add([c, c + d * l_ * .4 + s * l_ * .24 + cu, c + d * l_ * .5, c + d * l_ * .4 - s * l_ * .24 + cu, c + d * l_ + cu * .6], [(0, 1, 2), (0, 2, 3), (1, 4, 2), (2, 4, 3)], None, rng.uniform(0, .9))
    for _ in range(420):
        y = rng.uniform(-2.8, 8)
        d_ = rng.choice((-1, 1)) * rng.uniform(.65, 2.4)
        x = path_x(y) + d_
        if math.hypot(x, y) < .4:
            continue
        z, h = ground_z(x, y), rng.uniform(.04, .15)
        for k in range(5):
            a = k * 1.3 + rng.random()
            o = np.array([math.cos(a), math.sin(a), 0])
            s = np.array([-o[1], o[0], 0])
            b = np.array([x, y, z])
            sp.add([b, b + o * h * .4 + s * h * .15 + (0, 0, h * .8), b + o * h * .4 - s * h * .15 + (0, 0, h * .8), b + o * h + (0, 0, h * .7)], [(0, 1, 3, 2)], None, rng.uniform(.2, .8))
    put("Leaf litter", lit.mesh("Leaf litter", LITTER), FOREST)
    put("Seedlings", sp.mesh("Seedlings", FERN), FOREST)


lb_leaf = Bag()
PEBBLE = rock_mesh("Pebble", 77., 8)

build_head()
build_hair()
build_cap()
build_neckerchief(build_body())
build_forest()

for me_ in [m for m in bpy.data.meshes if m.users == 0]:
    bpy.data.meshes.remove(me_)
