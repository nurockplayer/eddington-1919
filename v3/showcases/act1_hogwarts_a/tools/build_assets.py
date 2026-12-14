"""Blender 5.3 background generator for the original Cambridge showcase."""
from collections import defaultdict
from math import cos, pi, sin, sqrt, tau
from pathlib import Path
import struct
import tempfile
import zlib

import bpy
from mathutils import Vector
import numpy as np

OUT = Path(__file__).resolve().parents[1] / "assets"
R, SPRING = 8.15, 4.35
SURFACES = {
    "Oak": ((114, 72, 45), .49, 0, .38, "wood"),
    "Mahogany": ((79, 40, 29), .37, 0, .45, "wood"),
    "Walnut": ((51, 32, 26), .50, 0, .42, "wood"),
    "Brass": ((189, 132, 67), .29, .83, .30, "metal"),
    "Gilt": ((215, 164, 92), .25, .82, .19, "metal"),
    "Iron": ((60, 63, 71), .39, .74, .27, "stone"),
    "Silver": ((181, 178, 159), .33, .80, .23, "metal"),
    "Stone": ((99, 105, 110), .73, 0, .26, "stone"),
    "Limestone": ((148, 143, 130), .69, 0, .25, "stone"),
    "Paper": ((204, 178, 131), .69, 0, .14, "cloth"),
    "Vellum": ((223, 197, 151), .59, 0, .20, "cloth"),
    "Burgundy": ((84, 34, 35), .65, 0, .33, "cloth"),
    "Verdigris": ((36, 74, 66), .44, .37, .27, "stone"),
    "Wax": ((134, 35, 30), .29, 0, .24, "stone"),
    "Ink": ((49, 32, 31), .61, 0, .04, "cloth"),
    "Earth": ((57, 112, 132), .34, .12, .32, "planet"),
    "Mercury": ((149, 101, 78), .60, .17, .35, "stone"),
}


def png(path, pixels):
    height, width, channels = pixels.shape

    def chunk(name, data):
        return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))

    header = struct.pack(">IIBBBBB", width, height, 8, {3: 2, 4: 6}[channels], 0, 0, 0)
    raw = b"".join(b"\0" + row.tobytes() for row in pixels)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                     + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def bake_materials(folder):
    size = 256
    u, v = np.meshgrid(np.arange(size) / size, np.arange(size) / size)
    rng = np.random.default_rng(1919)
    mats = {}
    for name, (color, rough, metal, relief, family) in SURFACES.items():
        def noise(modes):
            field = np.zeros_like(u)
            for a, b in modes:
                field += np.sin(tau * (a * u + b * v) + rng.uniform(0, tau))
            return field / sqrt(len(modes))

        cloud = noise([(1, 0), (2, 1), (1, -3), (5, 3), (7, -6), (16, 9)])
        fine = noise([(27, 41), (49, 37), (61, -43), (72, 19), (53, 77)])
        if family == "wood":
            bend = .6 * np.sin(tau * (2 * u + 3 * v)) + .4 * cloud
            fibers = np.sin(tau * (19 * u + v) + bend) + .42 * np.sin(tau * 71 * u + 4 * bend)
            height = .34 * fibers + .23 * cloud + .07 * fine
            shade = 1 + height * .33 - .12 * np.maximum(0, -fibers) ** 2
        elif family == "metal":
            brush = noise([(0, 44), (1, 57), (1, 89), (5, 102)])
            height = .19 * brush + .11 * cloud + .055 * fine
            shade = 1 + .12 * cloud + .07 * brush - .13 * np.maximum(0, -cloud - .35)
        elif family == "cloth":
            thread = np.sin(tau * 91 * u) * np.sin(tau * 83 * v)
            height = .15 * thread + .10 * cloud + .08 * fine
            shade = 1 + .11 * cloud + .09 * fine + .06 * thread
        else:
            height = .32 * cloud + .19 * fine
            shade = 1 + .18 * cloud + .12 * fine

        albedo = shade[..., None] * np.array(color)
        if family == "planet":
            land = np.clip((cloud + fine * .12 - .08) * 4, 0, 1)[..., None]
            ice = np.clip((abs(v - .5) - .40) * 15, 0, 1)[..., None]
            albedo = (albedo * (1 - land) + land * [105, 120, 72]) * (1 - ice) + ice * [179, 195, 194]
        dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * relief
        dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * relief
        normal = np.stack((-dx, dy, np.ones_like(dx)), axis=2)
        normal = (normal / np.linalg.norm(normal, axis=2, keepdims=True) * .5 + .5) * 255
        occlusion = 1 - np.clip(-height * .19, 0, .18)
        metallic = np.clip(metal + cloud * .025, 0, 1) if metal else np.zeros_like(u)
        orm = np.stack((occlusion, np.clip(rough - .13 * height + .035 * cloud, .12, .9), metallic), axis=2) * 255

        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nodes, links = m.node_tree.nodes, m.node_tree.links
        bsdf = nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = tuple(c / 255 for c in color) + (1,)
        images = {}
        for channel, pixels in (("Albedo", albedo), ("Normal", normal), ("ORM", orm)):
            path = folder / f"{name}_{channel}.png"
            png(path, np.clip(pixels, 0, 255).astype(np.uint8))
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = bpy.data.images.load(str(path))
            if channel != "Albedo":
                tex.image.colorspace_settings.name = "Non-Color"
            images[channel] = tex
        links.new(images["Albedo"].outputs["Color"], bsdf.inputs["Base Color"])
        normal_map = nodes.new("ShaderNodeNormalMap")
        links.new(images["Normal"].outputs["Color"], normal_map.inputs["Color"])
        links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
        separate = nodes.new("ShaderNodeSeparateColor")
        links.new(images["ORM"].outputs["Color"], separate.inputs["Color"])
        links.new(separate.outputs["Green"], bsdf.inputs["Roughness"])
        links.new(separate.outputs["Blue"], bsdf.inputs["Metallic"])
        ao = nodes.new("ShaderNodeGroup")
        ao.node_tree = bpy.data.node_groups.get("glTF Material Output")
        links.new(separate.outputs["Red"], ao.inputs["Occlusion"])
        mats[name] = m
    return mats


def finish(name, color, roughness, emission=0, alpha=1):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    principled = material.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = (*color, 1)
    principled.inputs["Roughness"].default_value = roughness
    if emission:
        principled.inputs["Emission Color"].default_value = (*color, 1)
        principled.inputs["Emission Strength"].default_value = emission
    if alpha < 1:
        principled.inputs["Alpha"].default_value = alpha
        material.surface_render_method = "BLENDED"
    return material


class Geometry:
    """Collect continuous UV-mapped surfaces by material and moving assembly."""

    def __init__(self):
        self.groups = defaultdict(dict)
        self.origins = {"Architecture": (0, 0, 0)}
        self.group = "Architecture"

    def assembly(self, name, origin=(0, 0, 0)):
        self.group = name
        self.origins[name] = origin

    def mesh(self, mat, points, faces, uv, smooth=False):
        points_out, faces_out, uvs_out, shading = self.groups[self.group].setdefault(
            mat, ([], [], [], []))
        offset = len(points_out)
        points_out.extend(points)
        faces_out.extend(tuple(offset + i for i in face) for face in faces)
        uvs_out.extend(uv)
        shading.extend([smooth] * len(faces))

    def grid(self, mat, nu, nv, fn, us=1, vs=1, smooth=True):
        points = [fn(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]
        uv = [(i / nu * us, j / nv * vs) for j in range(nv + 1) for i in range(nu + 1)]
        faces = [(j * (nu + 1) + i, j * (nu + 1) + i + 1,
                  (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i)
                 for j in range(nv) for i in range(nu)]
        self.mesh(mat, points, faces, uv, smooth)

    def extrusion(self, mat, rings, width_uv=1, length_uv=1, smooth=False):
        count = len(rings[0])
        points = [p for ring in rings for p in (*ring, ring[0])]
        uv = [(i / count * width_uv, j / (len(rings) - 1) * length_uv)
              for j in range(len(rings)) for i in range(count + 1)]
        stride = count + 1
        faces = [(j * stride + i, j * stride + i + 1, (j + 1) * stride + i + 1,
                  (j + 1) * stride + i) for j in range(len(rings) - 1) for i in range(count)]
        self.mesh(mat, points, faces, uv, smooth)
        for ring in (list(reversed(rings[0])), rings[-1]):
            self.mesh(mat, ring, [tuple(range(count))],
                      [(cos(tau * i / count) * .47 + .5, sin(tau * i / count) * .47 + .5)
                       for i in range(count)])

    def box(self, mat, p, size, bevel=.01, angle=0):
        width, length, height = size
        b = min(bevel, width * .24, length * .24, height * .24)
        x, y = width / 2, length / 2
        z = height / 2
        rings = []
        for h, inset in ((-z, b), (-z + b, 0), (z - b, 0), (z, b)):
            a, c = x - inset, y - inset
            cut = b - inset * .68
            profile = [(-a + cut, -c), (a - cut, -c), (a, -c + cut), (a, c - cut),
                       (a - cut, c), (-a + cut, c), (-a, c - cut), (-a, -c + cut)]
            rings.append([(p[0] + i * cos(angle) - j * sin(angle),
                           p[1] + i * sin(angle) + j * cos(angle), p[2] + h)
                          for i, j in profile])
        self.extrusion(mat, rings, max(.5, (width + length) * 1.1), max(.5, height * 1.5))
        # Give broad visible faces grain aligned to the longest dimension.
        points, faces, uvs, shading = self.groups[self.group][mat]
        for start, ring in ((len(points) - 16, list(reversed(rings[0]))), (len(points) - 8, rings[-1])):
            for i, (px, py, _) in enumerate(ring):
                along_x = (px - p[0]) * cos(angle) + (py - p[1]) * sin(angle)
                along_y = -(px - p[0]) * sin(angle) + (py - p[1]) * cos(angle)
                uvs[start + i] = (along_x * 2, along_y * .72) if length >= width else (along_y * 2, along_x * .72)

    def lathe(self, mat, p, profile, axis=(0, 0, 1), n=48):
        x, y, z = frame(axis)
        p = Vector(p)
        lengths = [0.0]
        for (r, h), (r2, h2) in zip(profile, profile[1:]):
            lengths.append(lengths[-1] + sqrt((r-r2)**2 + (h-h2)**2))
        points = [tuple(p + z*h + r * (cos(tau*i/n)*x + sin(tau*i/n)*y))
                  for r, h in profile for i in range(n + 1)]
        faces = [(j*(n+1)+i, j*(n+1)+i+1, (j+1)*(n+1)+i+1, (j+1)*(n+1)+i)
                 for j in range(len(profile)-1) for i in range(n)]
        self.mesh(mat, points, faces, [(i/n, length * 2) for length in lengths
                                         for i in range(n + 1)], True)

    def cylinder(self, mat, a, b, radius, end=None, n=20):
        direction = Vector(b) - Vector(a)
        h = direction.length
        r2 = radius if end is None else end
        bevel = min(radius * .18, r2 * .18, h * .19, .035)
        self.lathe(mat, a, [(.0001, 0), (radius-bevel, 0), (radius, bevel),
                           (r2, h-bevel), (r2-bevel, h), (.0001, h)], direction, n)

    def tube(self, mat, path, radius, n=8):
        rings = []
        first = frame(Vector(path[1]) - Vector(path[0]))[0]
        x = first
        for i, p in enumerate(path):
            tangent = (Vector(path[min(i+1, len(path)-1)]) - Vector(path[max(0, i-1)])).normalized()
            x = (x - tangent * x.dot(tangent)).normalized()
            y = tangent.cross(x)
            rings.append([tuple(Vector(p) + radius * (x*cos(tau*j/n) + y*sin(tau*j/n)))
                          for j in range(n)])
        self.extrusion(mat, rings, 1, max(.5, len(path)/14), True)

    def sphere(self, mat, p, radius, squash=(1, 1, 1), n=32):
        def point(u, v):
            t, az = pi * (.99998 * v + .00001), tau * u
            return (p[0] + radius * squash[0] * sin(t) * cos(az),
                    p[1] + radius * squash[1] * sin(t) * sin(az),
                    p[2] - radius * squash[2] * cos(t))
        self.grid(mat, n, n // 2, point)

    def emit(self, mats):
        for group, materials in self.groups.items():
            origin = self.origins[group]
            pivot = bpy.data.objects.new(group, None)
            bpy.context.collection.objects.link(pivot)
            pivot.location = origin
            for mat, (points, faces, uv, shading) in materials.items():
                mesh = bpy.data.meshes.new(f"{group}_{mat}")
                mesh.from_pydata([(x-origin[0], y-origin[1], z-origin[2]) for x, y, z in points], [], faces)
                mesh.materials.append(mats[mat])
                mesh.polygons.foreach_set("use_smooth", shading)
                layer = mesh.uv_layers.new().data
                layer.foreach_set("uv", [coord for loop in mesh.loops for coord in uv[loop.vertex_index]])
                mesh.update()
                obj = bpy.data.objects.new(f"{group}_{mat}", mesh)
                bpy.context.collection.objects.link(obj)
                obj.parent = pivot
                obj.modifiers.new("Triangulate caps for tangent space", "TRIANGULATE").min_vertices = 5


def frame(axis):
    z = Vector(axis).normalized()
    ref = Vector((0, 0, 1)) if abs(z.z) < .93 else Vector((1, 0, 0))
    x = ref.cross(z).normalized()
    return x, z.cross(x), z


def segment(a, b, t):
    return tuple(x + (y-x)*t for x, y in zip(a, b))


def arc(center, radius, lo=0, hi=tau, steps=80, axis=(0, 0, 1)):
    x, y, _ = frame(axis)
    p = Vector(center)
    return [tuple(p + radius * (x*cos(lo+(hi-lo)*i/steps) + y*sin(lo+(hi-lo)*i/steps)))
            for i in range(steps+1)]


def circle_band(g, mat, center, radius, width, depth, axis, lo=0, hi=tau, n=96):
    x, y, z = frame(axis)
    c = Vector(center)
    b = min(.012, width*.2, depth*.24)
    a, d = width*.5, depth*.5
    profile = [(-a+b, -d), (a-b, -d), (a, -d+b), (a, d-b),
               (a-b, d), (-a+b, d), (-a, d-b), (-a, -d+b)]
    rings = []
    for i in range(n+1):
        t = lo + (hi-lo)*i/n
        direction = x*cos(t) + y*sin(t)
        rings.append([tuple(c + (radius+r)*direction + h*z) for r, h in profile])
    g.extrusion(mat, [ring[::-1] for ring in rings], 1, max(1, radius*(hi-lo)*.6), False)


def radial(radius, angle, z):
    return (radius*sin(angle), radius*cos(angle), z)


def roof(radius, azimuth, travel):
    return (radius*sin(azimuth), radius*cos(azimuth)*cos(travel),
            SPRING + radius*cos(azimuth)*sin(travel))


def dome(g):
    g.assembly("Dome")
    for i in range(49):
        x = i*.327 - 7.848
        length = 2 * sqrt(R*R-x*x) - .04
        g.box(("Oak", "Walnut", "Mahogany", "Oak", "Oak")[i % 5], (x, 0, -.093),
              (.319, length, .18), .009)
    for radius, mat, width in ((1.92, "Walnut", .18), (1.80, "Brass", .013),
                               (2.03, "Brass", .012), (7.49, "Iron", .053),
                               (7.58, "Brass", .013)):
        circle_band(g, mat, (0,0,.011), radius, width, .012, (0,0,1), n=144)
    for i in range(48):
        t = tau*i/48
        g.cylinder("Silver" if i%4 == 0 else "Brass", radial(1.83,t,.016),
                   radial(1.97 if i%4 else 2.12,t,.016), .008 if i%4 else .014, n=6)
    for side in (-1, 1):
        for i in range(38):
            a = side*(.114 + i*(1.565-.114)/38)
            b = side*(.114 + (i+1)*(1.565-.114)/38 - .0015)
            if side < 0:
                a, b = b, a
            # Inward-facing boards run continuously over the crown.
            mat = ("Oak", "Mahogany", "Oak", "Walnut", "Oak", "Oak")[i % 6]
            g.grid(mat, 2, 54, lambda u,v: roof(R+.075, a+(b-a)*u, pi*v), 1, 9)
        for az in (.121, .30, .51, .72, .92, 1.105, 1.29, 1.46):
            for r, width, material in ((R-.13,.24,"Walnut"), (R-.263,.105,"Oak"),
                                       (R-.333,.040,"Brass" if az == .121 else "Iron")):
                rings = []
                for n in range(57):
                    t = pi*n/56
                    rings.append([roof(r+depth, side*az+w/R, t)
                                  for depth,w in ((-.045,-width*.40),(-.027,-width*.5),(.060,-width*.5),
                                                  (.077,-width*.35),(.077,width*.35),(.060,width*.5),
                                                  (-.027,width*.5),(-.045,width*.40))])
                g.extrusion(material, [ring[::-1] for ring in rings], 1, 12)
            for j in range(1, 26):
                p = roof(R-.392, side*az, pi*j/26)
                g.sphere("Gilt" if az == .121 else "Iron", p, .035, n=8)
        for az in (.138,.155):
            g.tube("Gilt", [roof(R-.18, side*az, pi*j/96) for j in range(97)], .031)
        for i in range(100):
            t = .06+(pi-.12)*i/99
            p = roof(R-.206,side*.15,t)
            q = roof(R-.206,side*.137,t)
            g.cylinder("Brass", p, q, .021, n=6)
    # A transverse stringer lands on every iron-bound rib.
    for t in (.31, .60, 1.00, 1.42, 1.84, 2.24, 2.62, 2.90):
        for side in (-1, 1):
            path = [roof(R-.215, side*(.16+1.37*j/52), t) for j in range(53)]
            g.tube("Walnut", path, .091)
            g.tube("Iron", [roof(R-.31,side*(.16+1.37*j/52),t) for j in range(53)], .034)
    for height, radius, mat, w, d in ((.25,8.14,"Stone",.26,.48), (.53,8.04,"Limestone",.21,.12),
                                     (3.48,8.13,"Iron",.28,.22), (4.12,8.10,"Oak",.19,.18),
                                     (4.28,8.07,"Iron",.32,.20), (4.47,8.06,"Brass",.06,.055)):
        circle_band(g, mat, (0,0,height), radius,w,d,(0,0,1), n=160)
    for i in range(160):
        t = tau*i/160
        g.sphere("Gilt", radial(7.886,t,4.29), .046, n=8)

    wall_bays(g)
    gallery(g)
    skyline(g)
    g.assembly("Shutter", (0,0,SPRING))
    for i in range(10):
        a, b = -.119 + i*.0238, -.119 + (i+1)*.0238 - .0011
        g.grid("Oak" if i%3 else "Walnut", 2, 44,
               lambda u,v: roof(R+.035,a+(b-a)*u,1.73+v*1.37), .5, 5)
    for i in range(9):
        t = 1.73+i*.17
        g.cylinder("Iron",roof(R-.065,-.11,t), roof(R-.065,.11,t), .059, n=12)
    for a in (-.109,.109):
        path = [roof(R-.08,a,1.728+i*1.37/60) for i in range(61)]
        g.tube("Brass", path, .054)
        for i in range(18):
            g.sphere("Gilt", roof(R-.135,a,1.745+i*.076), .030,n=8)
    for a in (-.088,.088):
        gear(g, roof(R-.19,a,1.77), .19, .06, 24, (1,0,0))


def wall_bays(g):
    windows = {0, 1, 3, 5, 7, 9, 10, 11}
    bay_count = 12
    for i in range(bay_count):
        t = tau*i/bay_count
        window = i in windows
        for a, b in ((-.262,-.127),(.127,.262)) if window else ((-.262,.262),):
            g.grid("Stone", 11, 7, lambda u,v: radial(R,t+a+(b-a)*u,.36+v*3.96), 2,2)
            for h in (.77,1.20,1.63,2.06,2.49,2.92,3.34,3.77,4.18):
                g.tube("Iron",[radial(R-.005,t+a+(b-a)*j/12,h) for j in range(13)],.012,5)
        for rr, depth, mat in ((8.035,.22,"Walnut"),(7.927,.13,"Oak")):
            g.box(mat, radial(rr,t+.262,2.22), (.29,depth,3.92), .047, -(t+.262))
        g.box("Iron",radial(7.99,t+.262,.72),(.44,.34,.32),.037,-(t+.262))
        g.box("Brass",radial(7.93,t+.262,4.00),(.40,.29,.12),.022,-(t+.262))
        if not window:
            for j in range(-4,5):
                g.box("Walnut",radial(8.087,t+j*.047,1.74),(.366,.14,2.56),.015,-(t+j*.047))
            continue
        sill, shoulder, crown = .87, 2.49, 3.26

        def top(u):
            return shoulder + (crown-shoulder)*(1-abs(2*u-1))**.57

        g.grid("Stone", 20, 3, lambda u,v: radial(R,t-.127+.254*u,top(u)+(4.32-top(u))*v),2,1)
        g.grid("Stone", 14, 2, lambda u,v: radial(R,t-.127+.254*u,.36+(sill-.36)*v),2,.5)
        g.grid("WindowGlass", 20, 4, lambda u,v: radial(8.198,t-.125+.25*u,sill+(top(u)-sill)*v))
        for radius, mat, width in ((7.97,"Limestone",.097),(7.87,"Iron",.037),(8.06,"Brass",.024)):
            outline = [radial(radius,t-.126,sill)] + [
                radial(radius,t-.126+.252*j/44,top(j/44)) for j in range(45)] + [
                    radial(radius,t+.126,sill)]
            g.tube(mat, outline, width)
        g.box("Limestone",radial(7.99,t,sill-.025),(2.20,.39,.15),.032,-t)
        for j in (-2,-1,0,1,2):
            u = .5+j*.115
            a = t+.251*(u-.5)
            g.cylinder("Iron", radial(8.02,a,sill),radial(8.02,a,top(u)-.055),.018,n=8)
        for level in (1.16,1.53,1.90,2.27,2.56):
            g.tube("Iron",[radial(8.014,t-.119+.238*j/18,level) for j in range(19)],.017,6)
        for j in range(12):
            a = t + .105*(j%6-2.5)/2.5
            h = 1.21 + (j//6)*.83
            path = [(radial(8.002,a+da,h+dz)) for da,dz in
                    ((0,.132),(.014,0),(0,-.132),(-.014,0),(0,.132))]
            g.tube("Iron",path,.011,6)
        rosette = radial(7.985,t,2.88)
        for k in range(6):
            a = tau*k/6
            ro = (rosette[0]+.071*cos(a)*cos(t),rosette[1]-.071*cos(a)*sin(t),rosette[2]+.071*sin(a))
            g.tube("Brass",arc(ro,.063,steps=14,axis=(sin(t),cos(t),0)),.012,6)


def gallery(g):
    # The spiral occupies one bay of the catwalk; its last tread meets the landing.
    lo, hi = 4.29, tau+4.01
    for r,w,m,z,d in ((7.23,1.45,"Walnut",3.49,.13),(6.51,.15,"Iron",3.48,.24),
                      (6.43,.052,"Brass",3.40,.065),(6.49,.073,"Oak",4.39,.079),
                      (6.49,.052,"Iron",3.71,.043)):
        a,b = (0,tau) if z < 3.60 else (pi-hi,pi-lo)
        circle_band(g,m,(0,0,z),r,w,d,(0,0,1),a,b,134)
    for i in range(126):
        t = tau*i/126
        g.box("Oak", radial(7.245,t,3.57),(.354,1.34,.081),.02,-t)
    g.box("Oak",(-5.50,-3.64,3.56),(.78,.86,.092),.027,.28)
    for i in range(95):
        t = lo+(hi-lo)*i/94
        a, b = radial(6.49,t,3.61),radial(6.49,t,4.39)
        g.cylinder("Iron",a,b,.018 if i%6 else .045,n=8)
        if i%3 == 0:
            mid = radial(6.48,t,4.005)
            g.tube("Iron",arc(mid,.124,steps=15,axis=(sin(t),cos(t),0)),.015,6)
        if i%6 == 0:
            g.sphere("Gilt",radial(6.49,t,4.45),.058,n=12)
            side = [radial(6.56+(1.42*j/24),t,3.43-.88*sin(pi*j/48)) for j in range(25)]
            g.tube("Iron",side,.047)
            g.cylinder("Iron",radial(8.00,t,2.50),radial(6.55,t,3.41),.051,n=10)
    # Spiral with open risers, folded iron treads and continuous wooden handrail.
    c = (-5.98,-2.47)
    steps, start, turn = 29, -.88, tau*1.24
    g.cylinder("Iron",(*c,.04),(*c,3.78),.125,n=32)
    for i in range(steps):
        a,b = start+turn*i/steps,start+turn*(i+1)/steps
        z = .09+3.47*i/(steps-1)
        circle_band(g,"Iron",(*c,z),.74,1.18,.077,(0,0,1),a,b,6)
        circle_band(g,"Brass",(*c,z+.041),1.30,.043,.025,(0,0,1),a,b,6)
        t = (a+b)*.5
        p = (c[0]+1.34*sin(t),c[1]-1.34*cos(t),z)
        g.cylinder("Iron",p,(p[0],p[1],z+.86),.02,n=8)
        for k in range(3):
            rr=.54+.21*k
            circle_band(g,"Walnut",(*c,z+.041),rr,.034,.015,(0,0,1),a+.023,b-.023,5)
    g.tube("Oak",[(c[0]+1.34*sin(start+turn*i/144),
                    c[1]-1.34*cos(start+turn*i/144),.95+3.47*i/144) for i in range(145)],.047,10)


def skyline(g):
    g.assembly("CambridgeSkyline")
    rng = np.random.default_rng(47)
    for i in range(53):
        theta = tau*i/53+.05*float(rng.random())
        radius = float(rng.uniform(25,39))
        x,y,_ = radial(radius,theta,0)
        width, h = (float(rng.uniform(1.5,4.6)), float(rng.uniform(2.5,7)))
        base = -5.5
        mat = "SkylineNear" if i%3 else "SkylineFar"
        g.box(mat,(x,y,base+h/2),(width,2.8,h),.06,-theta)
        if i%4 != 0:
            g.cylinder(mat,(x,y,base+h),(x,y,base+h+width*.68),width*.64,.025,n=4)
        else:
            g.box(mat,(x,y,base+h+.55),(width*.71,1.75,1.2),.035)
            for d in (-.30,.30):
                for e in (-.66,.66):
                    p=(x+d*width,y+e,base+h+1.10)
                    g.cylinder(mat,p,(p[0],p[1],p[2]+1.08),.22,.014,n=6)
            if i%8 == 0:
                g.cylinder(mat,(x,y,base+h+1.10),(x,y,base+h+4),.92,.025,n=8)
                g.sphere("SkylineFar",(x,y,base+h+4),.11,n=12)


def gear(g, center, radius, depth, teeth, axis=(0,0,1)):
    x,y,z = frame(axis)
    c = Vector(center)
    outline = []
    for i in range(teeth):
        for step, r in ((0,.86),(.19,1),(.69,1),(.89,.86)):
            a = tau*(i+step)/teeth
            outline.append(r*radius*(x*cos(a)+y*sin(a)))
    g.extrusion("Brass", [[tuple(c+p*f+z*h) for p in outline]
                           for h,f in ((-depth/2,.963),(-depth/2+.013,1),
                                       (depth/2-.013,1),(depth/2,.963))])
    face = tuple(c+z*(depth*.5+.012))
    for rr in (.46,.69):
        circle_band(g,"Gilt",face,radius*rr,.019,.016,axis,n=56)
    g.cylinder("Iron",tuple(c-z*(depth*.5+.018)),tuple(c+z*(depth*.5+.026)),radius*.22,n=28)
    g.cylinder("Gilt",tuple(c+z*depth*.52),tuple(c+z*(depth*.5+.052)),radius*.117,n=20)
    for i in range(6):
        a = tau*i/6
        p = c+z*(depth*.5+.018)+radius*.57*(x*cos(a)+y*sin(a))
        g.cylinder("Iron",tuple(p),tuple(p+z*.007),radius*.067,n=10)


# Original single-line engraver's alphabet. Each pair is a point on a 2 × 4 grid.
GLYPHS = {
    "A": "00142420 0212", "B": "000423241221202000 0212",
    "C": "2404040020", "D": "0004142321120000", "E": "24040020 0212",
    "F": "000424 0212", "G": "24040400202212", "H": "0004 0212 2024",
    "I": "0424 1410 0020", "J": "0424 242100", "K": "0004 0224 0220",
    "L": "040020", "M": "0004122420", "N": "00042024", "O": "0004242000",
    "P": "000424221202", "Q": "0004242000 1120", "R": "000424221202 1220",
    "S": "240402222000", "T": "0424 1410", "U": "04002024", "V": "041024",
    "W": "0400122024", "X": "0420 0024", "Y": "041224 1210",
    "Z": "04240020", "0": "0004242000 0024", "1": "031410 0020",
    "2": "042422020020", "3": "04242000 1222", "4": "040222 2024",
    "5": "240402222000", "6": "240400202202", "7": "042410",
    "8": "0004242000 0222", "9": "22200424220204", ".": "1011",
    "-": "0222", ":": "1112 1314",
}


def stroke(g, mat, a, b, normal, width):
    side = (b-a).cross(normal).normalized() * width
    g.mesh(mat,[a-side,b-side,b+side,a+side],[(0,1,2,3)],[(0,0),(1,0),(1,1),(0,1)])


def letters(g, mat, text, origin, x, y, height, ink=.001):
    start, x, y = Vector(origin), Vector(x), Vector(y)
    normal = x.cross(y)
    unit = height/4
    for i, ch in enumerate(text):
        for line in GLYPHS.get(ch,"").split():
            path = [start+x*(3.15*i*unit+int(a)*unit)+y*int(b)*unit
                    for a,b in zip(line[::2],line[1::2])]
            for a,b in zip(path,path[1:]):
                if a != b:
                    stroke(g,mat,a,b,normal,ink)


def rosette(g, mat, p, r, axis, petals=8):
    x,y,_ = frame(axis)
    c = Vector(p)
    points = []
    for i in range(97):
        a = tau*i/96
        radius = r*(.70+.3*cos(petals*a))
        points.append(tuple(c+radius*(x*cos(a)+y*sin(a))))
    g.tube(mat,points,r*.037,6)


def instrument_ring(g, center, r, axis, width, main="Brass", count=120):
    x,y,z = frame(axis)
    c = Vector(center)
    circle_band(g,main,center,r,width,.050,axis,n=144)
    for h in (-.023,.023):
        for edge in (-.43,.43):
            g.tube("Gilt",arc(c+z*h,r+edge*width,steps=80,axis=axis),.006,6)
        for i in range(count):
            a = tau*i/count
            t = x*cos(a)+y*sin(a)
            p = c+z*h*1.13 + t*(r-width*.33)
            q = c+z*h*1.13 + t*(r+width*(.175 if i%5 == 0 else -.085))
            stroke(g,"Ink" if main == "Silver" else "Walnut",p,q,z if h > 0 else -z,.0021)
        for i in range(12):
            a = tau*(i+.5)/12
            out = x*cos(a)+y*sin(a)
            tangent = -x*sin(a)+y*cos(a)
            if h < 0:
                tangent = -tangent
            origin = c+z*h*1.22+out*(r+width*.20)-tangent*.020
            letters(g,"Ink",f"{i*30:03}", origin,tangent,-out,width*.18,.0011)


def orrery(g):
    center = (-1.30,.76,2.40)
    x,y,z = center
    g.assembly("Plinth")
    g.lathe("Mahogany",(x,y,0),[(.001,.015),(.84,.015),(.92,.042),(.92,.13),(.84,.17),(.79,.22),
                                  (.73,.26),(.71,.28),(.71,.85),(.77,.89),(.79,.96),(.85,1.00),
                                  (.86,1.08),(.78,1.13),(.001,1.13)], n=8)
    for h,r,d in ((.135,.886,.04),(.269,.742,.04),(.835,.728,.032),(1.081,.84,.022)):
        circle_band(g,"Brass",(x,y,h),r,d,.026,(0,0,1),n=8)
    for i in range(8):
        t=tau*(i+.5)/8
        u,v = cos(t),sin(t)
        p=(x+.65*u,y+.65*v,.56)
        g.box("Walnut",p,(.49,.055,.48),.024,t-pi/2)
        rosette(g,"Brass",(x+.695*u,y+.695*v,.56),.122,(u,v,0))
        g.sphere("Gilt",(x+.70*u,y+.70*v,.56),.026,n=12)
    g.box("Brass",(x,y-.694,.565),(.40,.035,.137),.012)
    letters(g,"Ink","MERCURY",(x-.146,y-.714,.568),(1,0,0),(0,0,1),.029,.0016)
    letters(g,"Ink","PRECESSION",(x-.142,y-.715,.531),(1,0,0),(0,0,1),.018,.0012)
    for sign in (-1,1):
        g.sphere("Gilt",(x+sign*.18,y-.713,.566),.010,n=8)
    g.lathe("Iron",(x,y,1.12),[(.001,0),(.66,0),(.73,.028),(.74,.075),(.68,.116),(.001,.116)])
    instrument_ring(g,(x,y,1.26),.64,(0,0,1),.094,"Silver")
    for i in range(6):
        a=tau*i/6
        u,v=cos(a),sin(a)
        g.tube("Brass",[(x+(.53+.11*sin(pi*j/14))*u,y+(.53+.11*sin(pi*j/14))*v,
                         1.23+.37*j/14) for j in range(15)],.029)
    gear(g,(x,y,1.31),.46,.09,64)
    gear(g,(x+.39,y-.33,1.388),.23,.067,33)
    gear(g,(x-.36,y-.29,1.39),.19,.061,28)
    gear(g,(x+.19,y-.625,1.25),.155,.067,24,(0,-1,0))
    g.tube("Iron",[(x+.19,y-.687,1.25),(x+.19,y-.823,1.25),(x+.36,y-.856,1.19),
                   (x+.36,y-.947,1.19)],.025)
    g.lathe("Mahogany",(x+.36,y-.87,1.19),
            [(.001,0),(.049,0),(.060,.022),(.047,.124),(.050,.145),(.001,.153)],(0,-1,0))
    g.lathe("Brass",(x,y,1.36),[(.095,0),(.10,.033),(.053,.11),(.036,.16),(.04,.93),(.07,1.0)])
    # Fixed outer gimbal and silver equatorial graduations.
    instrument_ring(g,center,1.17,(.67,.72,.20),.102,"Silver")
    for p in (tuple(Vector(center)+Vector((.67,.72,.20)).normalized()*1.16),
              tuple(Vector(center)-Vector((.67,.72,.20)).normalized()*1.16)):
        g.sphere("Gilt",p,.074,n=20)
    g.assembly("OrreryRotor",center)
    instrument_ring(g,center,1.081,(.30,.15,1),.094)
    instrument_ring(g,center, .984,(-.46,.87,-.26),.087)
    instrument_ring(g,center, .89,(.90,.33,.23),.065, count=72)
    for i in range(12):
        a=tau*i/12
        p=(x+1.06*cos(a),y+1.06*sin(a),z-.18*cos(a)-.19*sin(a))
        g.sphere("Brass",p,.021,n=8)
    g.assembly("EarthCarrier", center)
    earth=(x+.64,y-.37,z+.065)
    g.tube("Gilt",[(x,y,z-.085),(x+.23,y-.16,z-.17),(earth[0],earth[1],z-.17),earth],.018)
    g.sphere("Earth",earth,.103,n=40)
    g.tube("Brass",arc(earth,.145,steps=36,axis=(.15,.41,1)),.009,6)
    g.sphere("Silver",(earth[0]+.12,earth[1]+.08,earth[2]),.024,n=16)
    g.assembly("MercuryCarrier",center)
    mercury=(x-.31,y+.20,z+.045)
    g.tube("Brass",[(x,y,z-.12),(x-.17,y+.09,z-.14),(mercury[0],mercury[1],z-.13),mercury],.015)
    g.sphere("Mercury",mercury,.064,n=28)
    ellipse=[(x-.10+.48*cos(tau*i/100),y+.34*sin(tau*i/100),z+.014*sin(tau*i/100)) for i in range(101)]
    g.tube("Silver",ellipse,.008,6)
    g.assembly("Sun",center)
    g.sphere("SunGold",center,.181,n=48)


def telescope(g):
    x,y = 2.25,2.32
    g.assembly("Pier")
    p=(x,y,0)
    g.lathe("Iron",p,[(.001,.02),(.66,.02),(.72,.069),(.74,.16),(.68,.23),(.51,.28),(.45,.37),
                      (.36,.52),(.285,1.53),(.36,1.65),(.43,1.68),(.445,1.83),(.36,1.90),(.001,1.90)])
    for h,r in ((.17,.715),(.425,.41),(1.61,.354),(1.77,.442)):
        circle_band(g,"Brass",(x,y,h),r,.026,.049,(0,0,1))
    for i in range(8):
        a=tau*i/8
        u,v=cos(a),sin(a)
        g.cylinder("Gilt",(x+.61*u,y+.61*v,.182),(x+.61*u,y+.61*v,.265),.041,n=6)
        g.tube("Iron",[(x+r*u,y+r*v,z) for r,z in ((.614,.26),(.49,.50),(.31,1.10),(.285,1.54))],.045)
    g.box("Brass",(x,y-.317,1.12),(.43,.024,.21),.012)
    letters(g,"Ink","CAMBRIDGE",(x-.177,y-.334,1.147),(1,0,0),(0,0,1),.046,.002)
    letters(g,"Ink","OBSERVATORY",(x-.180,y-.334,1.079),(1,0,0),(0,0,1),.038,.0015)
    g.assembly("TelescopeAzimuth",(x,y,1.86))
    a=(x,y,1.83)
    b=(x+.08,y+.73,3.12)
    g.cylinder("Iron",a,b,.268,.210,n=40)
    g.cylinder("Brass",segment(a,b,.76),segment(a,b,.94),.279,n=52)
    g.cylinder("Gilt",segment(a,b,.11),segment(a,b,.19),.275,n=48)
    axis=(.994,-.11,.04)
    hub=(b[0]+.045,b[1],b[2])
    g.cylinder("Iron",(hub[0]-.44,hub[1],hub[2]),(hub[0]+.51,hub[1],hub[2]),.209,n=44)
    instrument_ring(g,(hub[0]-.35,hub[1],hub[2]),.36,axis,.078,"Silver",90)
    gear(g,(hub[0]+.42,hub[1],hub[2]),.31,.072,48,axis)
    g.cylinder("Silver",(x+.39,y+.65,3.12),(x+1.35,y+.36,2.30),.057,n=28)
    g.cylinder("Iron",(x+.91,y+.49,2.68),(x+1.24,y+.39,2.39),.211,.18,n=38)
    g.cylinder("Gilt",(x+1.25,y+.39,2.40),(x+1.37,y+.35,2.30),.084,n=30)
    # Turned brass and japanned draw tube on the optical axis.
    low=(2.99,1.28,2.67)
    high=(.63,6.38,6.57)
    direction=Vector(high)-Vector(low)
    xx,yy,zz=frame(direction)
    length=direction.length
    g.lathe("Brass",low,[(.17,.27),(.18,.29),(.178,.44),(.196,.49),(.205,1.08),
                        (.224,1.13),(.272,length-.52),(.291,length-.44),
                        (.291,length-.05),(.274,length),(.242,length)], direction,72)
    g.lathe("Iron",low,[(.075,-.36),(.124,-.36),(.142,-.29),(.137,-.22),
                         (.091,-.19),(.088,.03),(.138,.08),(.144,.40)],direction,56)
    g.lathe("Silver",low,[(.095,-.21),(.107,-.20),(.105,.23),(.120,.28)],direction,52)
    for t,r,d,material in ((.105,.211,.08,"Gilt"),(.278,.263,.14,"Iron"),(.32,.257,.18,"Iron"),
                            (.34,.245,.043,"Gilt"),(.67,.267,.045,"Gilt"),
                            (.89,.293,.060,"Gilt"),(.967,.310,.17,"Gilt"),(.995,.296,.088,"Gilt")):
        circle_band(g,material,segment(low,high,t),r,.031,d,direction,n=96)
    g.sphere("Objective",tuple(Vector(high)-zz*.06),.251,(1,1,1),n=48)
    g.sphere("Objective",tuple(Vector(low)-zz*.304),.106,n=28)
    g.box("Iron",b,(.56,.40,.37),.08,.14)
    off = xx*-.27+yy*.31
    for t in (.225,.383):
        p=Vector(segment(low,high,t))
        g.cylinder("Iron",p,p+off,.039,n=12)
        circle_band(g,"Gilt",p+off,.089,.023,.047,direction,n=48)
    f1=Vector(segment(low,high,.177))+off
    f2=Vector(segment(low,high,.44))+off
    g.cylinder("Brass",f1,f2,.066,.081,n=48)
    for t in (.015,.135,.81,.965):
        circle_band(g,"Gilt",segment(f1,f2,t),.088,.016,.043,direction,n=48)
    for t in (.08,.133):
        p=Vector(segment(low,high,t))
        gear(g,tuple(p+xx*.201),.072,.036,24,xx)
        gear(g,tuple(p-xx*.201),.080,.040,26,-xx)


def desk(g):
    g.assembly("StudyDesk")
    for sign in (-1,1):
        for side in (-1,1):
            p=(1.31*sign,.55*side,0)
            g.lathe("Mahogany",p,[(.05,.02),(.124,.02),(.142,.051),(.131,.10),(.081,.19),
                                  (.081,.31),(.101,.39),(.077,.51),(.118,.73),(.141,.79),
                                  (.105,.89),(.151,.96),(.162,1.11)],n=32)
            circle_band(g,"Brass",(p[0],p[1],.059),.133,.018,.035,(0,0,1),n=40)
            for h,r in ((.79,.133),(.25,.086)):
                circle_band(g,"Walnut",(p[0],p[1],h),r,.017,.032,(0,0,1),n=36)
    g.box("Walnut",(0,0,1.005),(3.19,1.31,.31),.074)
    g.box("Mahogany",(0,0,1.184),(3.36,1.53,.164),.055)
    g.box("Oak",(0,0,1.23),(3.34,1.50,.047),.023)
    g.box("Mahogany",(0,0,1.263),(3.31,1.47,.048),.023)
    g.box("Verdigris",(0,-.026,1.291),(2.84,1.185,.012),.013)
    for x in (-1.445,1.445):
        g.box("Brass",(x,0,1.288),(.009,1.22,.009),.002)
    for y in (-.63,.624):
        g.box("Brass",(0,y,1.288),(2.90,.009,.009),.002)
    for j in (-1,0,1):
        p=(j*1.014,-.675,1.008)
        g.box("Mahogany",p,(.98,.080,.248),.042)
        g.box("Walnut",(p[0],-.719,p[2]),(.68,.028,.161),.026)
        for s in (-1,1):
            rosette(g,"Brass",(p[0]+s*.292,-.740,p[2]),.05,(0,-1,0),5)
            g.sphere("Gilt",(p[0]+s*.079,-.751,p[2]),.024,n=12)
        g.tube("Brass",[(p[0]+.079*cos(pi*i/24),-.75-.045*sin(pi*i/24),
                         p[2]-.054*sin(pi*i/24)) for i in range(25)],.013)
    # Dark leather bound folios with brass corner keepers and sewn ribs.
    for i,(x,y,w,d,angle) in enumerate(((-.88,.18,.78,.51,.08),(-.87,.14,.69,.47,-.14),
                                          (-.91,.17,.60,.42,.16),(.96,.29,.67,.37,-.11))):
        z=1.305+(.123*i if i<3 else 0)
        def local(a,b,h):
            return (x+a*cos(angle)-b*sin(angle),y+a*sin(angle)+b*cos(angle),h)
        binding=("Burgundy","Walnut","Verdigris","Burgundy")[i]
        for h in (z+.016,z+.110):
            g.box(binding,(x,y,h),(w,d,.022),.009,angle)
        g.box("Paper",(x,y,z+.060),(w-.050,d-.027,.076),.013,angle)
        g.box(binding,local(0,-d/2+.018,z+.061),(w,.070,.110),.021,angle)
        for j in range(12):
            p=local(w/2-.011,0,z+.029+.006*j)
            g.box("Vellum" if j%3 else "Paper",p,(.014,d-.053,.0018),.001,angle)
        for j in (-.36,-.24,.25,.36):
            g.box("Brass",local(w*j,-d/2-.015,z+.065),(.012,.005,.076),.002,angle)
        for a in (-1,1):
            for b in (-1,1):
                g.box("Gilt",local(a*(w/2-.025),b*(d/2-.024),z+.124),(.040,.038,.005),.005,angle)
        letters(g,"Gilt",("TRANSITS","SIDEREAL","EPHEMERIS","OBSERVATIONS")[i],
                local(-.204,-d*.23,z+.124),(cos(angle),sin(angle),0),(-sin(angle),cos(angle),0),
                .039 if i != 3 else .027,.0015)
    # Copperplate chart beneath the letter and dividers.
    g.box("Vellum",(.10,.086,1.308),(1.03,.75,.011),.012,-.067)
    for s in (-1,1):
        g.cylinder("Ink",(-.35,.085+s*.331,1.315),(.56,.085+s*.331,1.315),.0018,n=5)
    for i in range(6):
        g.tube("Ink",arc((.21,.12,1.316),.043+i*.039,steps=54),.00145,5)
    for theta in (0, .66, 1.57, 2.38):
        p=(.21,.12,1.316)
        d=(.244*cos(theta),.244*sin(theta),0)
        g.cylinder("Ink",tuple(a-b for a,b in zip(p,d)),tuple(a+b for a,b in zip(p,d)),.0014,n=5)
    for x,y in ((.21,.12),(.365,.265),(.126,.215),(.336,.08),(.437,.15),(.08,-.012)):
        g.sphere("Ink",(x,y,1.318),.007,(1,1,.30),n=10)
    letters(g,"Ink","MERCURY - ORBIT",(-.33,.346,1.317),(1,0,0),(0,1,0),.029,.0012)
    # Address face, paper folds, and red wax monogram.
    angle=-.108
    a,b= -.30,-.332

    def letter(x,y,z):
        return (a+x*cos(angle)-y*sin(angle),b+x*sin(angle)+y*cos(angle),z)

    g.box("Paper",(a,b,1.331),(.68,.390,.022),.012,angle)
    corners=[letter(-.329,.182,1.343),letter(0,-.008,1.350),letter(.329,.182,1.343)]
    g.mesh("Vellum",corners,[(0,1,2)],[(0,1),(.5,0),(1,1)])
    for side in (-1,1):
        g.tube("Ink",[letter(.323*side,.173,1.346),letter(0,-.020,1.347)],.00145,5)
        g.tube("Ink",[letter(.323*side,-.174,1.345),letter(.139*side,.006,1.347)],.0011,5)
    seal=letter(.044,-.006,1.349)
    g.lathe("Wax",seal,[(.001,0),(.060,0),(.069,.005),(.071,.012),(.060,.021),(.048,.022),
                          (.043,.018),(.001,.018)],n=48)
    rosette(g,"Wax",letter(.044,-.006,1.372),.037,(0,0,1),7)
    letters(g,"Wax","AE",letter(.026,-.014,1.372),(1,0,0),(0,1,0),.022,.002)
    for line, ox, oy, scale in (("BERLIN 1915",-.252,.095,.028),
                                 ("A. S. EDDINGTON",-.240,-.103,.027),
                                 ("CAMBRIDGE",-.167,-.151,.022)):
        letters(g,"Ink",line,letter(ox,oy,1.347),(cos(angle),sin(angle),0),(-sin(angle),cos(angle),0),scale,.0015)
    # Brass divider, blued tips, glass ink and a hand-cut feather.
    hinge=(.663,-.005,1.389)
    g.cylinder("Brass",(.663,-.005,1.357),(.663,-.005,1.409),.044,n=30)
    for p in ((.575,-.364,1.332),(.865,-.277,1.333)):
        g.cylinder("Gilt",hinge,segment(hinge,p,.81),.022,.012,n=14)
        g.cylinder("Iron",segment(hinge,p,.74),p,.011,.002,n=10)
    g.lathe("Verdigris",(1.14,-.30,1.307),[(.001,0),(.094,0),(.115,.015),(.104,.097),
            (.067,.127),(.067,.157),(.052,.165),(.039,.158),(.036,.133)],n=40)
    g.lathe("Ink",(1.14,-.30,1.306),[(.001,.135),(.037,.135),(.037,.137)],n=30)
    quill=[(1.136,-.297,1.443),(1.14,-.168,1.59),(1.18,-.061,1.74),(1.26,.03,1.90)]
    g.tube("Vellum",quill,.006,8)
    for i in range(24):
        p=segment(quill[1],quill[3],i/24)
        w=.061*sin(pi*(i+1)/25)**.65
        for s in (-1,1):
            g.cylinder("Vellum",p,(p[0]+w*s,p[1]+.031,p[2]+.046),.002,.0008,n=5)
    lamp(g)


def lamp(g):
    p=(-1.15,.43,1.3)
    g.lathe("Brass",p,[(.001,0),(.225,0),(.268,.025),(.263,.055),(.224,.074),(.204,.110),
                       (.145,.136),(.135,.174),(.100,.200),(.098,.321),(.144,.372),
                       (.138,.410),(.107,.428),(.001,.429)],n=64)
    for h,r in ((.049,.260),(.132,.159),(.385,.144)):
        circle_band(g,"Gilt",(p[0],p[1],p[2]+h),r,.014,.026,(0,0,1),n=72)
    for i in range(36):
        t=tau*i/36
        g.sphere("Walnut",(p[0]+.114*cos(t),p[1]+.114*sin(t),p[2]+.417),.007,n=8)
    g.lathe("LampGlass",p,[(.097,.423),(.111,.458),(.128,.538),(.113,.638),(.077,.739),
                           (.068,.815),(.080,.865),(.086,.875),(.078,.879)],n=72)
    g.lathe("Gilt",p,[(.085,.416),(.103,.416),(.103,.445),(.089,.453)],n=64)
    flame=(p[0],p[1],p[2]+.528)
    g.sphere("Flame",flame,.067,(.59,.48,1.48),n=36)
    g.sphere("FlameHalo",(flame[0],flame[1],flame[2]+.012),.083,(.58,.50,1.48),n=28)
    g.lathe("Iron",(p[0],p[1],p[2]+.409),[(.001,0),(.039,0),(.044,.036),(.036,.057)],n=28)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    output = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    output.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="cambridge-pbr-") as tmp:
        mats = bake_materials(Path(tmp))
        mats.update({
            "SunGold": finish("SunGold", (1,.44,.11), .40, emission=2.6),
            "Flame": finish("Flame", (1,.57,.17), .40, emission=8.5),
            "FlameHalo": finish("FlameHalo", (1,.26,.05), .39, emission=2, alpha=.20),
            "Objective": finish("Objective", (.025,.12,.14), .085),
            "WindowGlass": finish("WindowGlass", (.12,.22,.38), .27, alpha=.09),
            "LampGlass": finish("LampGlass", (.82,.65,.38), .18, alpha=.13),
            "SkylineNear": finish("SkylineNear", (.015,.025,.051), .83, emission=.55),
            "SkylineFar": finish("SkylineFar", (.037,.055,.100), .85, emission=.62),
        })
        for name, model in (("dome",dome),("orrery",orrery),("telescope",telescope),("study",desk)):
            g = Geometry()
            model(g)
            g.emit(mats)
            bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB",
                                      export_yup=True, export_apply=True, export_animations=False)
            for obj in list(bpy.context.scene.objects):
                bpy.data.objects.remove(obj, do_unlink=True)


if __name__ == "__main__":
    build()
