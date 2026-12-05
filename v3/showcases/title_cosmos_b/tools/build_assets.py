"""Generate the CC0 orrery, dial and their baked 2K glTF material atlas."""

from math import cos, pi, sin, tau
from pathlib import Path
import struct
import tempfile
import zlib

import bpy
import numpy as np


OUTPUT = Path(__file__).resolve().parents[1] / "assets"
SIZE = 2048
FINISHES = {
    "Brass": ((176, 116, 55), 104, 228),
    "Gilt": ((227, 177, 100), 72, 215),
    "Enamel": ((21, 43, 53), 119, 88),
    "Copper": ((165, 78, 46), 117, 205),
    "Silver": ((155, 185, 195), 92, 220),
}


def write_png(path, pixels):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    # Sub filtering keeps the deterministic atlas compact without losing detail.
    rows = np.empty((SIZE, 1 + SIZE * 3), dtype=np.uint8)
    rows[:, 0] = 1
    rows[:, 1:4] = pixels[:, 0]
    rows[:, 4:] = (pixels[:, 1:] - pixels[:, :-1]).reshape(SIZE, -1)
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(rows.tobytes(), 5))
        + chunk(b"IEND", b"")
    )


def bake_atlas(directory):
    y, x = np.ogrid[:SIZE, :SIZE]
    brushed = 5 * np.sin(1.53 * x + 0.15 * np.sin(y / 29))
    brushed += 3 * np.sin(x * 0.21 + y * 0.11)
    patina = 5 * np.sin(x / 39 + y / 23) * np.cos(x / 51 - y / 63)
    scratches = np.maximum(np.cos(x * 0.91 + y * 0.015), 0) ** 32 * 5
    field = brushed + patina - scratches
    albedo = np.empty((SIZE, SIZE, 3), dtype=np.uint8)
    orm = np.empty_like(albedo)
    for index, (rgb, roughness, metalness) in enumerate(FINISHES.values()):
        start, end = (len(FINISHES) - index - 1) * SIZE // 5, (len(FINISHES) - index) * SIZE // 5
        grain = field[start:end]
        albedo[start:end] = np.asarray(rgb)[None, None, :] + grain[:, :, None]
        orm[start:end, :, 0] = 255
        orm[start:end, :, 1] = roughness - grain * 1.65
        orm[start:end, :, 2] = metalness + grain * 0.5

    base_path = directory / "Brushed metal - base color.png"
    orm_path = directory / "Brushed metal - roughness and metallic.png"
    write_png(base_path, albedo)
    write_png(orm_path, orm)
    base = bpy.data.images.load(str(base_path))
    packed = bpy.data.images.load(str(orm_path))
    packed.colorspace_settings.name = "Non-Color"
    return base, packed


def finishes(base, packed):
    materials = {}
    for name in FINISHES:
        material = bpy.data.materials.new(name)
        material.use_nodes = True
        nodes = material.node_tree.nodes
        link = material.node_tree.links.new
        shader = nodes.get("Principled BSDF")
        color = nodes.new("ShaderNodeTexImage")
        color.image = base
        link(color.outputs["Color"], shader.inputs["Base Color"])
        channels = nodes.new("ShaderNodeTexImage")
        channels.image = packed
        split = nodes.new("ShaderNodeSeparateColor")
        link(channels.outputs["Color"], split.inputs["Color"])
        link(split.outputs["Green"], shader.inputs["Roughness"])
        link(split.outputs["Blue"], shader.inputs["Metallic"])
        materials[name] = material
    return materials


class Metalwork:
    def __init__(self):
        self.points = []
        self.faces = []
        self.finishes = []
        self.smooth = []

    def add(self, points, faces, finish, smooth=False):
        offset = len(self.points)
        self.points.extend(points)
        self.faces.extend(tuple(offset + i for i in face) for face in faces)
        self.finishes.extend([list(FINISHES).index(finish)] * len(faces))
        self.smooth.extend([smooth] * len(faces))

    def turn(self, profile, finish, segments=192, center=(0, 0), tilt=0, closed=True):
        points = []
        width = len(profile)
        for step in range(segments):
            angle = step * tau / segments
            for radius, z in profile:
                x = radius * cos(angle)
                points.append((center[0] + x, center[1] + radius * sin(angle), z + tilt * x))
        faces = [
            (a * width + b, ((a + 1) % segments) * width + b,
             ((a + 1) % segments) * width + (b + 1) % width, a * width + (b + 1) % width)
            for a in range(segments)
            for b in range(width if closed else width - 1)
        ]
        self.add(points, faces, finish, True)

    def wire(self, radius, thickness, z, finish, segments=192, sides=8, tilt=0):
        profile = [
            (radius + thickness * cos(i * tau / sides), z + thickness * sin(i * tau / sides))
            for i in range(sides)
        ]
        self.turn(profile, finish, segments, tilt=tilt)

    def plaque(self, angle, radius, outline, z, depth, finish):
        points = [
            ((radius + r) * cos(angle) - t * sin(angle),
             (radius + r) * sin(angle) + t * cos(angle), height)
            for height in (z, z + depth) for r, t in outline
        ]
        n = len(outline)
        faces = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
        faces.extend((i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n))
        self.add(points, faces, finish)

    def mount(self, angle, radius, width, length, z, depth, finish):
        a, b = length * 0.5, width * 0.5
        cut = min(a, b) * 0.35
        self.plaque(angle, radius, [(-a, -b + cut), (-a + cut, -b), (a - cut, -b), (a, -b + cut),
                                  (a, b - cut), (a - cut, b), (-a + cut, b), (-a, b - cut)],
                    z, depth, finish)

    def build(self, name, materials):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.points, [], self.faces)
        mesh.update()
        for material in materials.values():
            mesh.materials.append(material)
        uv = mesh.uv_layers.new()
        for face, finish, smooth in zip(mesh.polygons, self.finishes, self.smooth):
            face.material_index = finish
            face.use_smooth = smooth
            for index in face.loop_indices:
                x, y, z = self.points[mesh.loops[index].vertex_index]
                u = (x * 0.083 + y * 0.112 + z * 0.17) % 1.0
                v = (x * 0.051 + y * 0.097 + z * 0.13) % 1.0
                uv.data[index].uv = (u, (finish + 0.05 + 0.9 * v) / len(FINISHES))
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def dial_type(text, angle, radius, size, z, finish, materials):
    data = bpy.data.curves.new(text, "FONT")
    data.body = text
    data.align_x = "CENTER"
    data.align_y = "CENTER"
    data.size = size
    data.extrude = 0.004
    data.materials.append(materials[finish])
    obj = bpy.data.objects.new("Engraving " + text, data)
    bpy.context.collection.objects.link(obj)
    obj.location = (radius * cos(angle), radius * sin(angle), z)
    obj.rotation_euler.z = angle - pi / 2
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    bpy.context.object.select_set(False)
    mesh = bpy.context.object.data
    uv = mesh.uv_layers.active or mesh.uv_layers.new()
    for point in uv.data:
        point.uv = (point.uv.x, (list(FINISHES).index(finish) + 0.5) / len(FINISHES))


def astrolabe(materials):
    body = Metalwork()
    body.turn([(8.95, -0.13), (9.02, -0.22), (10.18, -0.22), (10.29, -0.11),
               (10.29, 0.09), (10.18, 0.18), (9.02, 0.18), (8.95, 0.1)], "Brass")
    body.turn([(9.13, 0.17), (9.18, 0.21), (9.79, 0.21), (9.84, 0.17)], "Enamel")
    for radius, thickness, z, finish in [
        (8.98, 0.049, 0.16, "Gilt"), (9.11, 0.019, 0.206, "Gilt"),
        (9.81, 0.028, 0.204, "Gilt"), (10.05, 0.017, 0.19, "Copper"),
        (10.24, 0.060, 0.123, "Gilt"), (10.27, 0.019, -0.081, "Enamel"),
        (10.50, 0.077, -0.01, "Copper"), (10.59, 0.032, 0.026, "Gilt"),
    ]:
        body.wire(radius, thickness, z, finish, tilt=0.042 if radius >= 10.5 else 0)
    for degree in range(360):
        a = degree * tau / 360
        length = 0.27 if degree % 15 == 0 else (0.17 if degree % 5 == 0 else 0.074)
        body.mount(a, 9.73 - length / 2, 0.022, length, 0.21, 0.008, "Gilt")
    for tick in range(48):
        a = tick * tau / 48
        center = (10.13 * cos(a), 10.13 * sin(a))
        body.turn([(0.066, 0.18), (0.067, 0.215), (0.047, 0.251), (0.002, 0.26)],
                  "Gilt", 12, center)
        body.mount(a + tau / 96, 10.16, 0.016, 0.12, 0.18, 0.008, "Enamel")
    for quarter, letter in enumerate("ENWS"):
        a = quarter * pi / 2
        body.mount(a, 10.32, 0.42, 0.72, -0.22, 0.36, "Brass")
        body.plaque(a, 9.5, [(-1.12, 0), (-0.24, -0.33), (0.51, 0), (-0.24, 0.33)],
                    0.22, 0.056, "Brass")
        body.plaque(a, 9.5, [(-0.97, 0), (-0.21, -0.21), (0.42, 0), (-0.21, 0.21)],
                    0.276, 0.016, "Copper")
        body.mount(a, 9.30, 0.041, 1.25, 0.295, 0.01, "Gilt")
        dial_type(letter, a, 10.01, 0.21, 0.222, "Enamel", materials)
        for offset in (0.014, -0.014):
            p = a + offset
            body.turn([(0.036, 0.278), (0.037, 0.321), (0.002, 0.334)],
                      "Silver", 12, (9.30 * cos(p), 9.30 * sin(p)))
    for degree in range(0, 360, 15):
        if degree % 90:
            dial_type(str(degree), degree * tau / 360, 9.34, 0.15, 0.215, "Gilt", materials)
    body.build("Astrolabe Horizon and Compass Gimbal", materials)


def orrery(materials):
    for name, radius, finish in [
        ("Mercury", 0.29, "Copper"),
        ("Venus", 0.37, "Gilt"),
        ("Earth", 0.42, "Enamel"),
        ("Moon", 0.115, "Silver"),
    ]:
        body = Metalwork()
        profile = [
            (radius * cos(i * pi / 32 - pi / 2), radius * sin(i * pi / 32 - pi / 2))
            for i in range(33)
        ]
        body.turn(profile, finish, 64, closed=False)
        for latitude in (-0.58, -0.28, 0.0, 0.28, 0.58):
            body.wire(radius * cos(latitude), radius * 0.017, radius * sin(latitude),
                      "Gilt" if latitude == 0.0 else "Brass", 64, 6)
        body.wire(radius * 1.23, radius * 0.038, 0, "Gilt", 72, 8, tilt=0.46)
        for i in range(12):
            angle = i * tau / 12
            body.mount(angle, radius * 1.24, radius * 0.10, radius * 0.16,
                       radius * 0.57 * cos(angle), radius * 0.04, "Silver")
        body.build(name, materials)


def export(name):
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT / name), export_format="GLB", export_image_format="AUTO",
        export_animations=False, export_cameras=False, export_lights=False,
    )
    print(f"{name}: {(OUTPUT / name).stat().st_size:,} bytes")


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
OUTPUT.mkdir(exist_ok=True)
with tempfile.TemporaryDirectory(dir=OUTPUT) as temporary:
    materials = finishes(*bake_atlas(Path(temporary)))
    astrolabe(materials)
    export("astrolabe.glb")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    orrery(materials)
    export("orrery.glb")
