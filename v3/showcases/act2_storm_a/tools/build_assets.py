"""Author the Anselm's original meshes and bake their 2048px PBR atlas into GLB."""
import json
import math
import struct
import tempfile
import zlib
from collections import defaultdict
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

OUT = Path(__file__).resolve().parents[1] / "assets"
TAU = math.tau
PORTS = (-1.64, 0.05)
PORT_Y = 1.91
# Linear base color, roughness, metallic, atlas tile.
SURFACES = {
    "Mahogany": ((0.67, 0.43, 0.30), 0.43, 0.0, 0),
    "Oak": ((0.86, 0.70, 0.52), 0.54, 0.0, 1),
    "Endgrain": ((0.42, 0.29, 0.18), 0.48, 0.0, 0),
    "Brass": ((0.87, 0.65, 0.32), 0.30, 0.83, 2),
    "Bronze": ((0.45, 0.34, 0.21), 0.49, 0.76, 2),
    "Parchment": ((0.94, 0.84, 0.63), 0.90, 0.0, 3),
    "Enamel": ((0.91, 0.83, 0.59), 0.80, 0.0, 3),
    "Steel": ((0.059, 0.079, 0.090), 0.53, 0.66, None),
    "Iron": ((0.017, 0.024, 0.027), 0.60, 0.45, None),
    "Ink": ((0.036, 0.060, 0.069), 0.82, 0.0, None),
    "Carmine": ((0.37, 0.055, 0.032), 0.78, 0.0, None),
    "Gilt": ((0.74, 0.46, 0.16), 0.42, 0.30, None),
    "Glass": ((0.24, 0.57, 0.67), 0.11, 0.12, None),
    "Flame": ((1.0, 0.30, 0.047), 0.30, 0.0, None),
    "Filament": ((1.0, 0.69, 0.26), 0.33, 0.0, None),
}

# Single-stroke engraved lettering, drawn on a 2 by 4 grid.
LETTERS = {
    "A":"00 02 14 22 20/01 21", "B":"00 04 14 23 12 02/12 21 10 00",
    "C":"24 14 03 01 10 20", "D":"00 04 14 23 21 10 00", "E":"24 04 00 20/02 22",
    "F":"00 04 24/02 22", "G":"24 14 03 01 10 20 22 12", "H":"00 04/20 24/02 22",
    "I":"04 24/14 10/00 20", "J":"04 24 21 10 01", "K":"00 04/24 02 20",
    "L":"04 00 20", "M":"00 04 12 24 20", "N":"00 04 20 24", "O":"04 24 20 00 04",
    "P":"00 04 24 22 02", "Q":"04 24 20 00 04/11 20", "R":"00 04 24 22 02/12 20",
    "S":"24 04 02 22 20 00", "T":"04 24/14 10", "U":"04 01 10 21 24",
    "V":"04 10 24", "W":"04 01 12 21 24", "X":"04 20/24 00", "Y":"04 12 24/12 10",
    "Z":"04 24 00 20", "0":"04 24 20 00 04", "1":"03 14 10/00 20", "2":"04 24 22 00 20",
    "3":"04 24 20 00/02 22", "4":"04 02 22/24 20", "5":"24 04 02 22 20 00",
    "6":"24 04 00 20 22 02", "7":"04 24 10", "8":"04 24 20 00 04/02 22", "9":"22 02 04 24 20",
    ".":"10 11", "-":"02 22", "/":"00 24", "+":"02 22/11 13", '"':"04 03/24 23",
}


class Mesh:
    def __init__(self, name):
        self.name = name
        self.parts = defaultdict(lambda: ([], [], []))

    def add(self, material, points, faces, smooth=False):
        vertices, polygons, smoothing = self.parts[material]
        offset = len(vertices)
        vertices.extend(points)
        polygons.extend(tuple(offset + i for i in face) for face in faces)
        smoothing.extend([smooth] * len(faces))

    def box(self, material, center, size, bevel=0.015):
        """A solid with three bevel bands and rounded vertical corners."""
        x, y, z = center
        w, h, d = (value * 0.5 for value in size)
        b = min(bevel, w * 0.7, h * 0.7, d * 0.7)
        points = []
        for angle in (-math.pi / 2, -math.pi / 4, 0, math.pi, 3 * math.pi / 4, math.pi / 2):
            top = angle > 0
            level = y + (h - b if top else -h + b) + math.sin(angle) * b
            corner = b * max(0.025, abs(math.cos(angle)))
            for i in range(16):
                quadrant, step = divmod(i, 4)
                theta = quadrant * math.pi / 2 + step * math.pi / 6
                sx = 1 if quadrant in (0, 3) else -1
                sz = 1 if quadrant < 2 else -1
                points.append((x + sx * (w - b) + math.cos(theta) * corner,
                               level, z + sz * (d - b) + math.sin(theta) * corner))
        faces = [tuple(range(16)), tuple(range(95, 79, -1))]
        faces += [(j + i, j + i + 16, j + (i + 1) % 16 + 16, j + (i + 1) % 16)
                  for j in range(0, 80, 16) for i in range(16)]
        self.add(material, points, faces)

    def spun(self, material, center, axis, profile, sides=48, closed=False):
        """A turned profile, ordered from rear to front along the spindle."""
        origin = Vector(center)
        axial = Vector(axis).normalized()
        ref = Vector((0, 1, 0)) if abs(axial.y) < 0.88 else Vector((0, 0, 1))
        right = ref.cross(axial).normalized()
        up = axial.cross(right)
        circle = [math.cos(TAU * i / sides) * right + math.sin(TAU * i / sides) * up
                  for i in range(sides)]
        points = [tuple(origin + axial * depth + direction * radius)
                  for depth, radius in profile for direction in circle]
        bands = len(profile) if closed else len(profile) - 1
        faces = [(b * sides + i, b * sides + (i + 1) % sides,
                  ((b + 1) % len(profile)) * sides + (i + 1) % sides,
                  ((b + 1) % len(profile)) * sides + i)
                 for b in range(bands) for i in range(sides)]
        if not closed:
            faces.extend((tuple(range(sides - 1, -1, -1)),
                          tuple(range(len(points) - sides, len(points)))))
        self.add(material, points, faces, True)

    def pin(self, material, a, b, radius, sides=14):
        delta = Vector(b) - Vector(a)
        length = delta.length
        lip = min(radius * 0.25, length * 0.22)
        self.spun(material, a, delta, [(0, radius * 0.74), (lip, radius),
                                      (length - lip, radius), (length, radius * 0.74)], sides)

    def ring(self, material, center, axis, radius, thickness, sides=72):
        profile = [(math.sin(TAU * i / 10) * thickness, radius + math.cos(TAU * i / 10) * thickness)
                   for i in range(10)]
        self.spun(material, center, axis, profile, sides, True)

    def stroke(self, material, a, b, width, normal):
        right = (Vector(b) - Vector(a)).cross(Vector(normal)).normalized() * width * 0.5
        self.add(material, [tuple(Vector(a) - right), tuple(Vector(a) + right),
                            tuple(Vector(b) + right), tuple(Vector(b) - right)], [(0, 1, 2, 3)])

    def legend(self, material, label, origin, size, flat=False):
        x, y, z = origin
        normal = (0, 1, 0) if flat else (0, 0, 1)
        for col, character in enumerate(label):
            if character == " ":
                continue
            for path in LETTERS[character].split("/"):
                points = []
                for px, py in path.split():
                    u, v = (col * 3.45 + int(px)) * size, int(py) * size
                    points.append((x + u, y, z - v) if flat else (x + u, y + v, z))
                for a, b in zip(points, points[1:]):
                    self.stroke(material, a, b, size * 0.39, normal)

    def link(self, materials):
        root = bpy.data.objects.new(self.name, None)
        bpy.context.collection.objects.link(root)
        for material, (points, faces, smoothing) in self.parts.items():
            mesh = bpy.data.meshes.new(material)
            mesh.from_pydata([(x, -z, y) for x, y, z in points], [], faces)
            mesh.update()
            mesh.materials.append(materials[material])
            tile = SURFACES[material][3]
            uv = mesh.uv_layers.new().data
            for poly in mesh.polygons:
                poly.use_smooth = smoothing[poly.index]
                nx, ny, nz = (abs(value) for value in poly.normal)
                for i in poly.loop_indices:
                    x, neg_z, y = mesh.vertices[mesh.loops[i].vertex_index].co
                    u, v = ((-neg_z, y) if nx > max(ny, nz)
                            else (x, y) if ny > nz else (x, -neg_z))
                    if tile is not None:
                        uv[i].uv = ((tile % 2) * 0.5 + 0.035 + 0.43 * ((u + 4.0) / 8.0),
                                    (1 - tile // 2) * 0.5 + 0.035 + 0.43 * ((v + 3.0) / 7.0))
            obj = bpy.data.objects.new(material, mesh)
            bpy.context.collection.objects.link(obj)
            obj.parent = root


def tile_png(rgb):
    height, width, _ = rgb.shape
    delta = rgb.copy()
    delta[:, 1:, :] -= rgb[:, :-1, :]
    scan = np.empty((height, width * 3 + 1), dtype=np.uint8)
    scan[:, 0] = 1
    scan[:, 1:] = delta.reshape((height, -1))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(scan.tobytes(), 7)) + chunk(b"IEND", b""))


def bake_atlas():
    """Sample the procedural grain, abrasion and paper pulp into albedo, normals and ORM."""
    y, x = np.mgrid[0:1024, 0:1024].astype(np.float32) / 1024.0
    s = np.sin
    grain = s(y * 280 + 4 * s(x * 18) + 2 * s(x * 38 + y * 9))
    pores = s(y * 1990 + 2.1 * s(x * 43) + s(x * 100 + y * 60))
    band = s(y * 97 + 4.6 * s(x * 12 + y * 13))
    whorl = s(32 * np.sqrt(((x - 0.5) * 0.7) ** 2 + ((y - 0.38) * 9) ** 2) + 3 * s(x * 25))
    scratches = s(y * 980 + 0.48 * s(x * 63 + y * 41))
    fibers = s(x * 417 + y * 421) * s(x * 931 - y * 708)
    tone = [
        (0.22 * grain + 0.20 * band + 0.065 * pores + 0.08 * whorl, (135, 74, 45)),
        (0.21 * grain + 0.16 * band + 0.09 * pores + 0.11 * whorl, (168, 119, 73)),
        (0.035 * scratches + 0.06 * s(x * 49) * s(y * 37) + 0.035 * s(y * 65), (229, 194, 129)),
        (0.024 * fibers + 0.033 * s(x * 27 + y * 35) + 0.02 * s(x * 92) * s(y * 41), (229, 214, 167)),
    ]
    relief = [
        (grain * 2.7 + band + 0.32 * pores, 0.13),
        (grain * 2.2 + whorl * 0.5 + 0.50 * pores, 0.12),
        (scratches * 0.20 + 0.22 * s(x * 72) * s(y * 57), 0.07),
        (fibers * 0.16 + 0.09 * s(x * 117) * s(y * 113), 0.09),
    ]
    atlases = [np.empty((2048, 2048, 3), dtype=np.uint8) for _ in range(3)]
    for tile, ((value, color), (height, occlusion)) in enumerate(zip(tone, relief)):
        dy, dx = np.gradient(height)
        local_normal = np.stack((-dx * 1.5, dy * 1.5, np.ones_like(dx)), axis=-1)
        local_normal /= np.linalg.norm(local_normal, axis=-1, keepdims=True)
        ao = 1.0 - occlusion * np.clip(-height, 0, 1)
        metal = 0.94 + 0.45 * value if tile == 2 else np.zeros_like(ao)
        orm = np.stack((ao, np.clip(0.87 - 0.24 * value, 0, 1), np.clip(metal, 0, 1)), axis=-1)
        section = (slice((tile // 2) * 1024, (tile // 2 + 1) * 1024),
                   slice((tile % 2) * 1024, (tile % 2 + 1) * 1024))
        atlases[0][section] = np.clip((1 + value[..., None]) * color, 0, 255).astype(np.uint8)
        atlases[1][section] = (128 + 127 * local_normal).astype(np.uint8)
        atlases[2][section] = (orm * 255).astype(np.uint8)
    return tuple(tile_png(atlas & mask) for atlas, mask in zip(atlases, (252, 252, 254)))


def finish_glb(path, atlases):
    """Install standard glTF PBR textures, including the red-channel occlusion map."""
    payload = path.read_bytes()
    size = struct.unpack_from("<I", payload, 12)[0]
    doc = json.loads(payload[20:20 + size])
    binary = bytearray(payload[28 + size:])
    for label, pixels in zip(("Baked albedo", "Baked tangent normal", "Baked ORM"), atlases):
        view = len(doc["bufferViews"])
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(pixels)})
        doc.setdefault("images", []).append({"name": label, "bufferView": view, "mimeType": "image/png"})
        doc.setdefault("textures", []).append({"source": len(doc["images"]) - 1})
        binary.extend(pixels)
        binary.extend(b"\0" * (-len(binary) % 4))
    for material in doc["materials"]:
        name = material["name"]
        color, roughness, metallic, tile = SURFACES[name]
        pbr = material["pbrMetallicRoughness"]
        pbr.update(baseColorFactor=[*color, 1], roughnessFactor=roughness, metallicFactor=metallic)
        if tile is not None:
            pbr.update(baseColorTexture={"index": 0}, metallicRoughnessTexture={"index": 2})
            material.update(normalTexture={"index": 1}, occlusionTexture={"index": 2})
        if name == "Glass":
            material["alphaMode"] = "BLEND"
            pbr["baseColorFactor"][3] = 0.35
        if name in ("Flame", "Filament"):
            material["emissiveFactor"] = [1, 0.37, 0.075] if name == "Flame" else [1, 0.73, 0.32]
            material["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": 3.0}}
            if "KHR_materials_emissive_strength" not in doc.setdefault("extensionsUsed", []):
                doc["extensionsUsed"].append("KHR_materials_emissive_strength")
    doc["buffers"][0]["byteLength"] = len(binary)
    raw = json.dumps(doc, separators=(",", ":")).encode()
    raw += b" " * (-len(raw) % 4)
    path.write_bytes(struct.pack("<4sII I4s", b"glTF", 2, 28 + len(raw) + len(binary),
                                 len(raw), b"JSON") + raw + struct.pack("<I4s", len(binary), b"BIN\0") + binary)


def hull_z(x, y):
    return -2.48 + 0.028 * x * x + 0.037 * (y - 1.9) ** 2


def curved_rectangle(mesh, material, x0, x1, y0, y1):
    points = [(x0 + (x1 - x0) * i / 12, y, hull_z(x0 + (x1 - x0) * i / 12, y))
              for y in (y0, y1) for i in range(13)]
    mesh.add(material, points, [(i, i + 1, i + 14, i + 13) for i in range(12)])


def porthole(mesh, x):
    y = PORT_Y
    center = (x, y, hull_z(x, y))
    front = (0, 0, 1)
    reach = 0.755
    profile = [(-0.055, 0.475), (-0.077, 0.505), (-0.072, 0.602),
               (-0.036, 0.655), (0.019, 0.655), (0.048, 0.626), (0.061, 0.577),
               (0.103, 0.565), (0.113, 0.537), (0.092, 0.508), (0.033, 0.491)]
    mesh.spun("Brass", center, front, profile, 96, True)
    for d, r, w, mat in [(0.042, .626, .009, "Bronze"), (0.097, .544, .012, "Brass"),
                         (0.11, .515, .009, "Brass"), (0.029, .492, .013, "Iron")]:
        mesh.ring(mat, (x, y, center[2] + d), front, r, w, 96)
    outer, inner = [], []
    for i in range(96):
        angle = TAU * i / 96
        s, c = math.sin(angle), math.cos(angle)
        scale = reach / max(abs(s), abs(c))
        a, b = x + c * scale, y + s * scale
        outer.append((a, b, hull_z(a, b)))
        a, b = x + c * 0.49, y + s * 0.49
        inner.append((a, b, hull_z(a, b)))
    mesh.add("Mahogany", outer + inner,
             [(i, (i + 1) % 96, (i + 1) % 96 + 96, i + 96) for i in range(96)])
    for i in range(18):
        t = TAU * (i + 0.5) / 18
        a, b = x + .607 * math.cos(t), y + .607 * math.sin(t)
        mesh.pin("Bronze", (a, b, center[2] + .048), (a, b, center[2] + .077), .020, 6)
        mesh.pin("Brass", (a, b, center[2] + .075), (a, b, center[2] + .082), .012, 8)
    for t in (.22, 2.88, 4.6):
        c, s = math.cos(t), math.sin(t)
        a, b = x + .585 * c, y + .585 * s
        z = center[2] + .12
        mesh.pin("Bronze", (a, b, z - .076), (a, b, z + .012), .052)
        mesh.pin("Brass", (a, b, z), (a - .105 * c, b - .105 * s, z + .043), .023)
        mesh.pin("Brass", (a - .102 * c - .04 * s, b - .102 * s + .04 * c, z + .043),
                 (a - .102 * c + .04 * s, b - .102 * s - .04 * c, z + .043), .027)


def instrument(mesh, name, x, y, scale, pointer):
    z = hull_z(x, y) + .11
    face = (0, 0, 1)
    mesh.spun("Bronze", (x, y, z), face, [(-.08, scale * .98), (-.045, scale),
                                         (.02, scale), (.037, scale * .90)], 80)
    mesh.ring("Brass", (x, y, z + .041), face, scale * .91, .022, 80)
    mesh.ring("Brass", (x, y, z + .020), face, scale * .78, .005, 80)
    mesh.pin("Enamel", (x, y, z + .02), (x, y, z + .027), scale * .84, 80)
    for i in range(60):
        t = TAU * i / 60
        c, s = math.cos(t), math.sin(t)
        base = .62 if i % 5 == 0 else .725
        mesh.stroke("Ink", (x + c * scale * base, y + s * scale * base, z + .029),
                    (x + c * scale * .77, y + s * scale * .77, z + .029), .0035, face)
    mesh.legend("Ink", name, (x - len(name) * scale * .026, y - scale * .43, z + .03), scale * .015)
    mesh.stroke("Ink", (x - .047, y - .038, z + .038), (x + pointer * .12, y + .135, z + .038), .013, face)
    mesh.stroke("Carmine", (x + .04, y - .044, z + .039), (x - .088, y + .052, z + .039), .005, face)
    mesh.pin("Brass", (x, y, z + .032), (x, y, z + .045), .020)


def shell():
    m = Mesh("Stateroom")
    low, high = PORT_Y - .755, PORT_Y + .755
    curved_rectangle(m, "Mahogany", -3.36, 3.36, .18, low)
    curved_rectangle(m, "Mahogany", -3.36, 3.36, high, 3.04)
    for a, b in [(-3.36, PORTS[0] - .755), (PORTS[0] + .755, PORTS[1] - .755),
                 (PORTS[1] + .755, 3.36)]:
        curved_rectangle(m, "Mahogany", a, b, low, high)
    for x in PORTS:
        porthole(m, x)
    for x in (-3.30, -2.53, -.79, .89, 2.77, 3.30):
        z = hull_z(x, 1.9)
        m.box("Endgrain", (x, 1.56, z + .045), (.092, 2.94, .14), .022)
        m.box("Mahogany", (x, 1.56, z + .096), (.034, 2.88, .049), .010)
        for y in (.37, .72, 1.05, 1.35, 1.68, 2.02, 2.34, 2.65, 2.88):
            m.pin("Bronze", (x, y, z + .116), (x, y, z + .128), .015, 10)
    for y, ht in [(.19, .15), (.36, .045), (1.07, .085), (2.74, .062), (2.99, .16)]:
        for i in range(24):
            x = -3.22 + i * .28
            m.box("Endgrain", (x, y, hull_z(x, y) + .062), (.282, ht, .137), .011)
    for i in range(18):
        x = (i - 8.5) * .379
        for j in range(4):
            m.box("Oak" if (i + j) % 4 else "Mahogany", (x, .0, -1.88 + j * 1.16),
                  (.373, .17, 1.155), .009)
    for x in (-3.37, 3.37):
        m.box("Steel", (x, 1.55, -.12), (.19, 3.15, 4.28))
        for j in range(5):
            z = -1.79 + j * .82
            m.box("Endgrain", (x * .975, 1.36, z), (.13, 2.68, .805), .032)
            m.box("Mahogany", (x * .95, 1.44, z), (.045, 2.18, .70), .014)
    for i in range(16):
        x = (i - 7.5) * .42
        m.box("Endgrain", (x, 3.14 - .035 * x * x, -.18), (.417, .16, 4.82), .010)
    for z in (-2.1, -.51, 1.04, 2.02):
        for i in range(28):
            x = (i - 13.5) * .242
            y = 3.005 - .036 * x * x
            m.box("Steel", (x, y, z), (.245, .111, .245), .018)
            m.pin("Bronze", (x, y - .060, z - .07), (x, y - .080, z - .07), .016, 10)
            m.pin("Bronze", (x, y - .060, z + .07), (x, y - .080, z + .07), .016, 10)
    for i in range(10):
        x = -.76 + .37 * i
        m.box("Oak", (x, .91, -1.60), (.367, .12, 1.42), .017)
    for z in (-2.266, -.912):
        m.box("Mahogany", (.905, 1.002, z), (3.71, .09, .077), .024)
    for x in (-.949, 2.759):
        m.box("Mahogany", (x, 1.002, -1.59), (.077, .093, 1.40), .024)
        m.box("Endgrain", (x, .46, -1.74), (.13, .91, 1.11), .018)
    m.box("Endgrain", (.905, .79, -.97), (3.54, .15, .13), .018)
    for x in (-.47, .30, 1.08, 1.85, 2.51):
        m.box("Mahogany", (x, .795, -.89), (.65 if x < 2.5 else .39, .105, .045), .013)
        m.pin("Brass", (x, .799, -.86), (x, .799, -.815), .027)
    instrument(m, "BAROMETER", 1.43, 1.998, .239, .66)
    instrument(m, "CHRONOMETER", 2.094, 1.998, .250, -.62)
    for x, y, w, label in [(1.77, 2.47, 1.16, "R M S  ANSELM"), (-.80, 2.83, 1.22, "NORTH ATLANTIC")]:
        z = hull_z(x, y) + .097
        m.box("Bronze", (x, y, z), (w, .127, .040), .013)
        m.box("Iron", (x, y, z + .024), (w - .048, .092, .016), .009)
        size = (w - .19) / (len(label) * 3.45)
        m.legend("Gilt", label, (x - (w - .19) * .5, y - size * 2, z + .034), size)
        for edge in (-1, 1):
            q = x + edge * (w / 2 - .029)
            m.pin("Brass", (q, y, z + .023), (q, y, z + .037), .009)
    return [m]


def lantern():
    canopy, outer, inner, body = (Mesh(name) for name in ("Canopy", "Outer", "Inner", "Lamp"))
    up = (0, 1, 0)
    canopy.spun("Bronze", (0, .085, 0), up, [(-.16, .065), (-.105, .09), (-.061, .158),
                                              (.002, .233), (.040, .233)], 72)
    canopy.ring("Brass", (0, .067, 0), up, .205, .014)
    for x in (-.258, .258):
        canopy.pin("Bronze", (x * .64, .102, 0), (x, 0, 0), .024)
        canopy.pin("Brass", (x - .027, 0, 0), (x + .027, 0, 0), .044)
    outer.ring("Bronze", (0, 0, 0), up, .249, .025, 96)
    outer.ring("Brass", (0, -.012, 0), up, .251, .011, 96)
    inner.ring("Brass", (0, 0, 0), up, .194, .022, 88)
    for z in (-.218, .218):
        outer.pin("Brass", (0, 0, z - .033), (0, 0, z + .033), .032)
    for x in (-.137, .137):
        inner.pin("Brass", (x, -.008, 0), (x * .58, -.173, 0), .018)
    body.spun("Brass", (0, -.30, 0), up, [(-.055, .075), (-.037, .166), (-.011, .196), (.018, .183),
                                         (.063, .133), (.095, .085), (.132, .046)], 80)
    body.spun("Bronze", (0, -.86, 0), up, [(-.067, .102), (-.047, .165), (-.016, .199), (.022, .213),
                                           (.058, .193), (.080, .146), (.115, .109)], 80)
    body.spun("Glass", (0, -.62, 0), up, [(-.152, .107), (-.134, .124), (-.078, .146),
                                         (.04, .148), (.16, .133), (.29, .104)], 72)
    body.spun("Flame", (0, -.713, 0), up, [(0, .017), (.015, .042), (.060, .040),
                                          (.110, .027), (.173, .004), (.195, .001)], 36)
    body.spun("Filament", (0, -.708, 0), up, [(0, .014), (.026, .025), (.06, .017), (.095, .002)], 24)
    for y, r in [(-.883, .165), (-.827, .202), (-.774, .135), (-.331, .181), (-.302, .186)]:
        body.ring("Brass", (0, y, 0), up, r, .012, 80)
    for i in range(8):
        t = TAU * (i + .5) / 8
        c, s = math.cos(t), math.sin(t)
        body.pin("Bronze", (c * .178, -.81, s * .178), (c * .166, -.327, s * .166), .012)
        body.pin("Brass", (c * .119, -.295, s * .119), (c * .121, -.245, s * .121), .017, 10)
    body.pin("Bronze", (0, -.826, .166), (0, -.826, .249), .013, 16)
    body.pin("Brass", (0, -.826, .242), (0, -.826, .265), .044, 24)
    return [canopy, outer, inner, body]


def comparator():
    base, prism = Mesh("Comparator"), Mesh("Prism")
    rail_axis = (1, 0, 0)
    up = (0, 1, 0)
    base.box("Endgrain", (0, .046, 0), (1.60, .088, .47), .036)
    base.box("Bronze", (0, .098, 0), (1.50, .037, .397), .018)
    base.box("Brass", (0, .122, 0), (1.46, .021, .373), .006)
    for x in (-.68, .68):
        for z in (-.168, .168):
            base.pin("Bronze", (x, -.003, z), (x, .037, z), .050)
            base.pin("Brass", (x, .129, z), (x, .147, z), .020, 10)
        base.box("Bronze", (x, .176, 0), (.113, .11, .365), .023)
    for z in (-.125, .125):
        base.pin("Brass", (-.721, .224, z), (.721, .224, z), .022, 40)
        base.pin("Bronze", (-.66, .164, z), (.66, .164, z), .011, 24)
    for i in range(35):
        x = -.61 + i * .035
        base.stroke("Ink", (x, .134, .159), (x, .134, .166 + .009 * (i % 5 == 0)), .002, up)
    base.box("Brass", (.04, .059, .236), (.72, .054, .013), .006)
    base.legend("Ink", "LENSING COMPARATOR", (-.292, .049, .243), .0114)
    base.box("Bronze", (-.601, .247, 0), (.135, .203, .145), .018)
    base.spun("Bronze", (-.60, .378, 0), rail_axis, [(-.116, .054), (-.105, .107), (-.070, .123),
                                                     (.071, .114), (.121, .069), (.134, .058)], 72)
    for x, r in [(-.7, .106), (-.666, .123), (-.545, .112), (-.477, .071)]:
        base.ring("Brass", (x, .378, 0), rail_axis, r, .009, 64)
    base.pin("Iron", (-.474, .378, 0), (-.458, .378, 0), .052, 48)
    base.spun("Filament", (-.463, .378, 0), rail_axis, [(-.009, .021), (.005, .020), (.013, .011)], 32)
    base.pin("Bronze", (.56, .224, 0), (.56, .399, 0), .039)
    base.spun("Bronze", (.56, .379, 0), rail_axis, [(-.058, .125), (-.044, .149), (.028, .149),
                                                   (.066, .127)], 80)
    base.ring("Brass", (.498, .379, 0), rail_axis, .134, .014, 80)
    base.pin("Enamel", (.497, .379, 0), (.503, .379, 0), .118, 80)
    for i in range(48):
        t = TAU * i / 48
        v = np.array([math.cos(t), math.sin(t)])
        a = v * (.078 if i % 4 == 0 else .095) + [.379, 0]
        b = v * .111 + [.379, 0]
        base.stroke("Ink", (.495, a[0], a[1]), (.495, b[0], b[1]), .0027, (-1, 0, 0))
    base.stroke("Carmine", (.491, .384, .02), (.491, .450, -.044), .0045, (-1, 0, 0))
    base.pin("Brass", (.473, .379, 0), (.492, .379, 0), .019)
    base.pin("Brass", (.49, .211, .116), (.49, .211, .291), .036, 48)
    base.spun("Brass", (.49, .211, .255), (0, 0, 1), [(-.019, .068), (-.001, .077),
                                                        (.030, .077), (.047, .064)], 64)
    for i in range(36):
        t = TAU * i / 36
        x, y = .49 + .076 * math.cos(t), .211 + .076 * math.sin(t)
        base.pin("Bronze", (x, y, .253), (x, y, .286), .004, 6)
    prism.box("Bronze", (0, .213, 0), (.155, .083, .326), .019)
    prism.pin("Brass", (0, .221, 0), (0, .292, 0), .042)
    for x in (-.045, .045):
        prism.ring("Brass", (x, .377, 0), rail_axis, .110, .015, 88)
    prism.spun("Glass", (0, .377, 0), rail_axis, [(-.040, .095), (.002, .097), (.021, .087),
                                                 (.040, .066), (.053, .028), (.056, .002)], 88)
    prism.pin("Bronze", (0, .382, .112), (0, .382, .151), .026)
    prism.pin("Brass", (0, .382, .143), (0, .382, .171), .034, 30)
    return [base, prism]


def chart():
    m = Mesh("Chart and Navigating Instruments")
    up = (0, 1, 0)
    # The damp chart lies flat in the center and curls along the cut edges.
    cols, rows = 69, 45
    points = []
    for j in range(rows):
        for i in range(cols):
            x, z = 1.39 * (i / (cols - 1) - .5), .86 * (j / (rows - 1) - .5)
            y = .011 + .0012 * math.sin(37 * x + 18 * z)
            y += .053 * max(0, abs(z) - .361) * (1 + math.sin(15 * x)) ** 2
            points.append((x, y, z))
    m.add("Parchment", points, [(n, n + cols, n + cols + 1, n + 1)
                                for j in range(rows - 1) for i in range(cols - 1)
                                for n in [j * cols + i]], True)
    for x in (-.685, .685):
        for z in (-.412, .412):
            m.pin("Brass", (x, .008, z), (x, .032, z), .018, 18)

    def line(points, material="Ink", width=.0018):
        for a, b in zip(points, points[1:]):
            m.stroke(material, (a[0], .013, a[1]), (b[0], .013, b[1]), width, up)

    for i in range(13):
        x = -.620 + .103 * i
        line([(x, -.356), (x, .355)], "Bronze", .0008)
        if i % 2 == 0:
            m.legend("Ink", str(70 - i * 5), (x - .015, .014, .375), .0032, True)
    for i in range(8):
        z = -.353 + .10 * i
        line([(-.62, z), (.62, z)], "Bronze", .001)
    line([(-.635, -.358), (.635, -.358), (.635, .36), (-.635, .36), (-.635, -.358)], width=.003)
    east = [(.398,-.354),(.408,-.323),(.386,-.306),(.399,-.285),(.376,-.266),(.392,-.246),
            (.359,-.233),(.397,-.211),(.377,-.185),(.314,-.17),(.347,-.151),(.334,-.13),
            (.378,-.115),(.361,-.080),(.376,-.046),(.409,-.032),(.391,-.007),(.355,.013),
            (.357,.047),(.320,.075),(.309,.109),(.321,.149),(.337,.189),(.385,.223),
            (.418,.250),(.473,.247),(.479,.267),(.529,.285),(.547,.322),(.570,.356)]
    west = [(-.401,-.349),(-.43,-.322),(-.409,-.306),(-.423,-.282),(-.388,-.268),(-.410,-.240),
            (-.382,-.216),(-.333,-.216),(-.317,-.193),(-.343,-.176),(-.322,-.163),(-.37,-.153),
            (-.394,-.119),(-.44,-.132),(-.452,-.108),(-.473,-.089),(-.448,-.066),(-.475,-.057),
            (-.482,-.036),(-.513,-.021),(-.521,.018),(-.564,.038),(-.558,.067),(-.545,.119),(-.587,.115)]
    line(east, width=.003); line(west, width=.003)
    for coast, direction in ((east, 1), (west, -1)):
        for i, (x, z) in enumerate(coast):
            length = .017 + .013 * (1 + math.sin(i * 5))
            line([(x + .002 * direction, z), (x + length * direction, z - .014)], "Bronze", .0008)
    line([(.302,-.247),(.288,-.232),(.312,-.213),(.281,-.202),(.267,-.214),(.276,-.242),(.302,-.247)])
    line([(.259,-.246),(.243,-.228),(.256,-.211),(.269,-.229),(.259,-.246)])
    for x, z in [(-.02,.055),(.002,.063),(-.046,.067),(.168,.105),(.122,.150)]:
        line([(x - .010,z), (x,z - .004), (x + .005,z + .003), (x - .010,z)])
    route = [(.276, -.230), (.205, -.177), (.142, -.126), (.086, -.068), (.057, .015), (.127, .099), (.208, .200)]
    for a, b in zip(route, route[1:]):
        line([a, b], "Carmine", .003)
        m.ring("Carmine", (a[0], .017, a[1]), up, .0065, .0014, 16)
    for x, z, size, wording in [(-.270,-.250,.0081,"NORTH ATLANTIC"),(-.242,-.195,.004,"MARCH 1919"),
                                (.132,.106,.0033,"MADEIRA"),(-.210,.096,.0033,"AZORES")]:
        m.legend("Ink", wording, (x, .014, z), size, True)
    for i in range(16):
        t = TAU * i / 16
        c, s = math.cos(t), math.sin(t)
        r = .065 if i % 4 == 0 else .035
        line([(-.27, .242), (-.27 + r * c, .242 + r * s)], width=.0025)
    m.ring("Ink", (-.27,.016,.242), up, .048, .0013, 48)
    m.legend("Ink", "N", (-.275,.014,.172), .004, True)
    # Sixty-degree sextant limb, index arm, telescope and vernier.
    cx, cy, cz = .284, .051, -.027
    for i in range(42):
        a = -.24 + i * .031
        b = a + .031
        at = lambda t, r: (cx + math.sin(t) * r, cy, cz + math.cos(t) * r)
        m.add("Brass", [at(a,.272), at(b,.272), at(b,.212), at(a,.212)], [(0,1,2,3)])
        m.pin("Bronze", at(a,.268), at(b,.268), .004, 8)
        if i % 2 == 0:
            start = at(a, .247 if i % 6 == 0 else .257)
            end = at(a,.264)
            m.stroke("Ink", (start[0], cy + .001, start[2]), (end[0], cy + .001, end[2]), .002, up)
    for angle in (-.24, .38, 1.06):
        m.pin("Bronze", (cx, cy, cz), (cx + math.sin(angle) * .239, cy, cz + math.cos(angle) * .239), .014, 12)
    m.pin("Brass", (cx, cy, cz), (cx + .193, cy + .009, cz + .17), .013, 18)
    m.pin("Brass", (cx, cy - .016, cz), (cx, cy + .021, cz), .031, 28)
    m.pin("Bronze", (cx - .037, cy + .035, cz + .015), (cx + .123, cy + .035, cz + .015), .026, 36)
    for x in (cx - .040, cx + .12):
        m.ring("Brass", (x, cy + .035, cz + .015), (1,0,0), .029, .005, 40)
    m.box("Ink", (cx-.054, cy+.038, cz + .063), (.046,.046,.016), .005)
    m.pin("Brass", (-.385,.055,-.204), (-.385,.087,-.204), .027, 32)
    for a, b in [((-.385,.068,-.204), (-.546,.040,.110)), ((-.385,.068,-.204), (-.416,.035,.169))]:
        middle = tuple((u * .38 + v * .62) for u, v in zip(a, b))
        m.pin("Brass", a, middle, .012, 18)
        m.pin("Bronze", middle, b, .006, 12)
    return [m]


def export(name, meshes, atlases):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials = {}
    for label, (color, roughness, metallic, _) in SURFACES.items():
        mat = bpy.data.materials.new(label)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = (*color, 1)
        shader.inputs["Roughness"].default_value = roughness
        shader.inputs["Metallic"].default_value = metallic
        materials[label] = mat
    for mesh in meshes:
        mesh.link(materials)
    path = OUT / (name + ".glb")
    with tempfile.TemporaryDirectory() as tmp:
        raw = Path(tmp) / path.name
        bpy.ops.export_scene.gltf(filepath=str(raw), export_format="GLB", export_yup=True)
        path.write_bytes(raw.read_bytes())
    finish_glb(path, atlases)
    print(f"Anselm asset {path.name}: {path.stat().st_size:,} B", flush=True)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    maps = bake_atlas()
    for asset, model in (("stateroom", shell), ("gimbal_lantern", lantern),
                         ("lensing_comparator", comparator), ("atlantic_chart", chart)):
        export(asset, model(), maps)
    total = sum(p.stat().st_size for p in OUT.glob("*.glb"))
    if total > 35_000_000:
        raise RuntimeError(f"Asset budget exceeded: {total:,} B")
    print(f"Anselm asset total: {total:,} B", flush=True)
