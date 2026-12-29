"""Godot head export and Blender costume / expression proof. See README."""

import json
import math
import struct
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from portrait import build, material, mesh, root, set_expression

print("Blender", bpy.app.version, flush=True)
mode, who, label, *options = sys.argv[sys.argv.index("--") + 1 :]
bpy.ops.wm.read_factory_settings(use_empty=True)
s = bpy.context.scene
if mode == "cards":
    bpy.ops.import_scene.gltf(
        filepath=str((Path("v3/ridge") / (who.lower() + ".glb")).resolve())
    )
    face = bpy.data.objects["Performance"]
else:
    face = build(who, False)


action = options[2] if options[2] in ("signal", "sprint", "umbra") else ""


def suit():
    mats = {}
    with (root / (who + ("signal" if action == "umbra" else action) + ".suit")).open(
        "rb"
    ) as stream:

        def field():
            n = stream.read(4)
            if n:
                return stream.read(struct.unpack("<I", n)[0])

        while raw := field():
            data = json.loads(raw)
            v, n, uv, t = [
                np.frombuffer(field(), dtype=dt).reshape(-1, k)
                for dt, k in [("f", 3), ("f", 3), ("f", 2), ("i", 3)]
            ]
            colors = None
            if data.get("colors"):
                colors = np.frombuffer(field(), dtype="f").reshape(-1, 4).copy()
                colors[:, :3] **= 2.2
            key = data["key"]
            if key not in mats:
                tex = Path(data["albedo"][6:]) if data["albedo"] else None
                mat = material(
                    key,
                    tuple(a**2.2 for a in data["color"]),
                    data["rough"],
                    tex,
                    data["metal"],
                )
                if colors is not None:
                    tree = mat.node_tree
                    base = tree.nodes["Principled BSDF"].inputs["Base Color"]
                    dye = tree.nodes.new("ShaderNodeMixRGB")
                    dye.blend_type = "MULTIPLY"
                    dye.inputs[0].default_value = 1.0
                    if base.is_linked:
                        tree.links.new(base.links[0].from_socket, dye.inputs[1])
                    else:
                        dye.inputs[1].default_value = base.default_value
                    wear = tree.nodes.new("ShaderNodeVertexColor")
                    wear.layer_name = "Wear"
                    tree.links.new(wear.outputs[0], dye.inputs[2])
                    tree.links.new(dye.outputs[0], base)
                if key == "skin":
                    bs = mat.node_tree.nodes["Principled BSDF"]
                    bs.inputs["Subsurface Weight"].default_value = 0.13
                    bs.inputs["Subsurface Scale"].default_value = 0.002
                    bs.inputs["Specular IOR Level"].default_value = 0.27
                mats[key] = mat
                if key in [
                    "vest",
                    "cloth",
                    "cotton",
                    "cuff",
                    "trouser",
                    "leather",
                    "strap",
                    "case",
                ]:
                    tree = mat.node_tree
                    bs = tree.nodes.get("Principled BSDF")
                    bs.inputs["Sheen Weight"].default_value = (
                        0.16 if data["rough"] > 0.65 else 0.035
                    )
                    bump = tree.nodes.new("ShaderNodeBump")
                    bump.inputs["Distance"].default_value = 0.00045
                    bump.inputs["Strength"].default_value = 0.46
                    tex = tree.nodes.get("Image Texture")
                    if tex:
                        tree.links.new(tex.outputs[0], bump.inputs["Height"])
                    tree.links.new(bump.outputs[0], bs.inputs["Normal"])
            # Godot faces -Z. Rotate around Y while converting to Blender Z up.
            t = t[:, ::-1]
            o = mesh(
                "Field." + key,
                v[:, [0, 2, 1]] * [-1, 1, 1],
                t.tolist(),
                [mats[key]],
                (uv[t] * [1, -1] + [0, 1]) * data["scale"],
            )
            if colors is not None:
                wear = o.data.color_attributes.new(
                    name="Wear", type="FLOAT_COLOR", domain="POINT"
                )
                wear.data.foreach_set("color", colors.ravel())
            o.data.normals_split_custom_set_from_vertices(
                (n[:, [0, 2, 1]] * [-1, 1, 1]).tolist()
            )
    return data.get("mount")


mount = suit()
s.world = bpy.data.worlds.new("Blue hour")
s.world.color = (0.068, 0.102, 0.14)
s.render.engine = "CYCLES"
s.cycles.device = "CPU"
s.cycles.samples = int(options[1])
s.cycles.max_bounces = 3
s.cycles.use_denoising = True
s.cycles.denoising_use_gpu = False
s.render.resolution_percentage = 100
s.render.resolution_x = int(options[0])
s.render.resolution_y = int(options[0]) * 4 // 5
s.render.hair_type = "STRIP"
s.render.hair_subdiv = 2
s.view_settings.view_transform = "AgX"
s.view_settings.look = "AgX - Medium High Contrast"
s.view_settings.exposure = 0.1
s.render.image_settings.file_format = "PNG"
s.render.image_settings.color_mode = "RGB"
s.render.image_settings.color_depth = "8"
s.render.film_transparent = False
if action:
    from location import stage

    stage(s, face, mount, action, label, mode, root)
else:
    # A softly lit cyclorama behind the actors picks up cool spill from the window.
    bpy.ops.mesh.primitive_plane_add(
        size=26, location=(0, 1.9, 0), rotation=(math.pi / 2, 0, 0)
    )
    back = bpy.context.object
    back.name = "Backdrop"
    back.data.materials.append(material("Petrol", (0.055, 0.119, 0.132), 0.93))

    def aim(obj, target):
        obj.rotation_euler = (
            (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
        )

    def soft(name, pos, watts, rgb, size):
        l = bpy.data.lights.new(name, "AREA")
        l.energy = watts
        l.color = rgb
        l.shape = "DISK"
        l.size = size
        ob = bpy.data.objects.new(name, l)
        s.collection.objects.link(ob)
        ob.location = pos
        aim(ob, (0, 0, 0))

    soft("Window", (-0.85, -0.78, 0.81), 33, (1, 0.83, 0.72), 0.78)
    soft("Sky", (0.78, -0.55, 0.24), 6, (0.63, 0.8, 1), 0.92)
    soft("Last light", (0.42, 0.50, 0.48), 14, (1, 0.74, 0.52), 0.47)
    soft("Bounce", (-0.1, -0.48, -0.41), 1.25, (0.95, 0.72, 0.58), 0.7)
    bpy.ops.object.camera_add()
    cam = s.camera = bpy.context.object
    cam.data.lens = 80
    cam.data.clip_start = 0.02
    cam.data.dof.use_dof = True
    cam.data.dof.aperture_fstop = 9
    cam.data.dof.aperture_blades = 9
    cam.data.dof.aperture_ratio = 1
    cam.data.dof.aperture_rotation = 0.38
    poses = {
        "portrait": (24, 1.12, 0.048, {"Resolve": 0.48, "Open": 0.063}),
        "front": (0, 1.08, 0.05, {}),
        "profile": (-76, 1.15, 0.05, {"Appeal": 0.39}),
        "answer": (-29, 1.11, 0.051, {"Relief": 0.88, "Appeal": 0.22}),
        "ask": (14, 1.06, 0.055, {"Open": 0.43, "Appeal": 0.8}),
        "blink": (0, 0.85, 0.081, {"Blink": 1}),
        # Same settled lid weights as eyes.gd at 0.24 radians.
        "follow": (0, 0.66, 0.096, {"LookUp": 0.54, "Appeal": 0.42}),
        "lower": (0, 0.66, 0.096, {"Blink": 0.24, "Doubt": 0.36}),
        "full": (17, 5.8, -0.67, {"Resolve": 0.17}),
    }
    for shot in options[2:]:
        deg, dist, z, emotions = poses[shot]
        for o in (
            face,
            bpy.data.objects.get("Brows"),
            bpy.data.objects.get("Whiskers"),
        ):
            if o and o.type == "MESH" and o.data.shape_keys:
                for k in o.data.shape_keys.key_blocks[1:]:
                    k.value = emotions.get(k.name, 0)
        set_expression(emotions)
        angle = math.radians(deg)
        cam.location = (
            math.sin(angle) * dist,
            -math.cos(angle) * dist,
            0.094 if shot != "full" else -0.39,
        )
        aim(cam, (0, -0.035, z))
        cam.data.dof.focus_distance = (
            Vector((0.033 * np.sign(deg), -0.10, 0.094)) - cam.location
        ).length
        for sign, eye in [(-1, "EyeA"), (1, "EyeB")]:
            bpy.data.objects[eye].rotation_euler = (
                {"follow": -0.24, "lower": 0.24}.get(shot, 0.035),
                0,
                np.clip(angle * 0.4, -0.21, 0.21) - sign * 0.026,
            )
        if shot == "full":
            s.render.resolution_y = int(options[0]) * 5 // 4
        if mode == "save" and shot == options[2]:
            bpy.ops.file.pack_all()
            bpy.ops.wm.save_as_mainfile(
                filepath=str((root / (label + ".blend")).resolve()), compress=True
            )
        s.render.filepath = str((root / (label + "-" + shot + ".png")).resolve())
        bpy.ops.render.render(write_still=True)
        print("SHOT_OK", s.render.filepath, flush=True)
    print("PORTRAIT_OK")
