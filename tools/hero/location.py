"""Stage two snapshots of the ridge player's actual rig in the Opus forest."""

import bpy
import numpy as np
from mathutils import Matrix, Vector
from pathlib import Path
from portrait import set_expression, material, mesh


def showers(wide):
    # Short wind-driven exposures of backlit drops. Leave the face clear.
    rng = np.random.default_rng(19190529)
    n = 1300 if wide else 470
    origin = rng.uniform((-3, -0.6, 0.0), (3, 4.8, 4.2), (n, 3))
    origin = origin[(abs(origin[:, 0]) > 0.28) | (origin[:, 1] > 0.28)]
    n = len(origin)
    length = rng.uniform(0.018, 0.074, (n, 1))
    tip = origin + length * [-0.22, -0.09, -1.0]
    width = rng.uniform(0.00016, 0.00072, (n, 1)) * [1.0, 0.0, -0.22]
    drop = material("Sunlit drizzle", (0.39, 0.53, 0.51), 0.15)
    bs = drop.node_tree.nodes["Principled BSDF"]
    bs.inputs["Emission Color"].default_value = (0.64, 0.81, 0.88, 1)
    bs.inputs["Emission Strength"].default_value = 0.72
    mesh(
        "Passing shower",
        np.stack((origin, tip - width, tip + width), axis=1).reshape(-1, 3),
        np.arange(n * 3).reshape(-1, 3).tolist(),
        [drop],
    )


def dew(face):
    """Set shallow, gravity-stretched lenses on the evaluated, posed skin."""
    rng = np.random.default_rng(5291919)
    bpy.context.view_layer.update()
    skin = face.evaluated_get(bpy.context.evaluated_depsgraph_get())
    water = material("Rain on skin", (0.89, 0.96, 0.99), 0.065)
    bs = water.node_tree.nodes["Principled BSDF"]
    bs.inputs["IOR"].default_value = 1.333
    bs.inputs["Transmission Weight"].default_value = 1
    coords, polys = [], []
    # Keep eyelids and lips clear. Drops collect on the brow and cheekbone.
    points = []
    for count, x, z, dx, dz in [
        (54, 0, 0.134, 0.049, 0.014),
        (25, 0.048, 0.065, 0.015, 0.014),
        (16, -0.045, 0.063, 0.011, 0.011),
        (13, 0, 0.073, 0.007, 0.019),
    ]:
        for _ in range(count):
            points.append(
                (
                    rng.uniform(x - dx, x + dx),
                    rng.uniform(z - dz, z + dz),
                    0.0002 + 0.00059 * rng.random() ** 2,
                    rng.uniform(1, 1.65),
                )
            )
    points += [
        (0.048, 0.057, 0.00114, 2.25),
        (0.0477, 0.0602, 0.00042, 2.2),
        (0.019, 0.128, 0.00105, 1.8),
        (-0.007, 0.065, 0.00089, 1.45),
    ]
    for x, z, radius, stretch in points:
        hit, pos, n, _ = skin.ray_cast((x, -0.23, z), (0, 1, 0))
        if not hit or n.y > -0.35:
            continue
        across = Vector((0, 0, 1)).cross(n).normalized()
        along = n.cross(across)
        # Flatten the contact patch and draw the upper end out into a tail.
        for j in range(7):
            angle = -0.28 + j * 1.84 / 6
            r = np.cos(angle)
            for k in range(12):
                a = k * np.pi / 6
                u, v = np.cos(a) * r, np.sin(a) * r
                offset = across * (u * (1 - 0.21 * v)) + along * (v * stretch)
                offset += n * (0.78 * np.sin(angle))
                idx = len(coords)
                coords.append((pos + radius * offset)[:])
                if j:
                    nxt = idx + 1 if k < 11 else idx - 11
                    polys.append((idx - 12, nxt - 12, nxt, idx))
    drops = mesh("Beads", np.array(coords), polys, [water])
    drops.visible_shadow = False


def retain_detail(scene):
    """Keep a little native sample detail where denoising would erase hair."""
    scene.view_layers[0].cycles.denoising_store_passes = True
    tree = bpy.data.node_groups.new("Negative", "CompositorNodeTree")
    tree.interface.new_socket(
        name="Image", in_out="OUTPUT", socket_type="NodeSocketColor"
    )
    scene.compositing_node_group = tree
    scene.render.use_compositing = True
    scene.render.compositor_device = "CPU"
    source = tree.nodes.new("CompositorNodeRLayers")
    source.location = (-410, 0)
    mix = tree.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[0].default_value = 0.12
    tree.links.new(source.outputs["Image"], mix.inputs[6])
    tree.links.new(source.outputs["Noisy Image"], mix.inputs[7])
    output = tree.nodes.new("NodeGroupOutput")
    output.location = (310, 0)
    tree.links.new(mix.outputs[2], output.inputs["Image"])
    print("SILVER", source.outputs["Noisy Image"].enabled, flush=True)


def stage(scene, face, mount, action, label, mode, root):
    wide = action == "sprint"
    close = action == "umbra"
    moods = (
        {"Resolve": 0.85, "Open": 0.31}
        if wide
        else {"Resolve": 0.48, "Appeal": 0.31, "Open": 0.10, "Relief": 0.13}
    )
    if close:
        moods = {"Resolve": 0.76, "Appeal": 0.50, "Open": 0.15, "Doubt": 0.23}
    for obj in (face, bpy.data.objects.get("Brows"), bpy.data.objects.get("Whiskers")):
        if obj and obj.type == "MESH" and obj.data.shape_keys:
            for key in obj.data.shape_keys.key_blocks[1:]:
                key.value = moods.get(key.name, 0)
    set_expression(moods)
    for sign, eye in [(-1, "EyeA"), (1, "EyeB")]:
        bpy.data.objects[eye].rotation_euler = (
            -0.028 if wide else -0.018,
            0,
            (0.092 if wide else -0.076) - sign * 0.018,
        )
        if close:
            bpy.data.objects[eye].rotation_euler = (-0.087, 0, -0.15 - sign * 0.023)
    if not wide:
        retain_detail(scene)
        dew(face)
    # Restore the actor's world-space orientation from the Godot head mount.
    swap = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
    world = (swap @ Matrix(mount[:3]).transposed() @ swap).to_4x4()
    world.translation = swap @ Vector(mount[3])
    bpy.context.view_layer.update()
    for obj in list(scene.objects):
        if not obj.parent:
            obj.matrix_world = world @ obj.matrix_world
    bpy.context.view_layer.update()
    focus = bpy.data.objects["EyeB"].matrix_world.translation.copy()
    for name in ("EyeA", "EyeB"):
        position = world.inverted() @ bpy.data.objects[name].matrix_world.translation
        assert abs(abs(position.x) - 0.033) < 0.006 and abs(position.z - 0.094) < 0.006
    with bpy.data.libraries.load(str(Path("build/canopy/Opus56.blend").resolve())) as (
        _,
        lib,
    ):
        lib.collections = ["Forest"]
    scene.collection.children.link(lib.collections[0])
    showers(wide)
    scene.world.color = (0.077, 0.146, 0.192)
    scene.cycles.volume_bounces = 0
    scene.cycles.sample_clamp_indirect = 5
    scene.render.resolution_y = round(
        scene.render.resolution_x * (0.62 if wide else 0.61)
    )
    scene.view_settings.exposure = -0.05

    def place(data, point, aim):
        obj = bpy.data.objects.new(data.name, data)
        scene.collection.objects.link(obj)
        obj.location = point
        obj.rotation_euler = (
            (Vector(aim) - obj.location).to_track_quat("-Z", "Y").to_euler()
        )
        return obj

    lighting = [
        ("Break in the clouds", (-1.25, -1.35, 2.45), 112, (1, 0.84, 0.68), 1.06),
        ("Open water", (1.55, -1.4, 1.88), 23, (0.47, 0.76, 1), 1.85),
        ("Sun through palms", (0.67, 1.6, 2.75), 123, (1, 0.79, 0.56), 0.87),
        ("Patch of sky", (-0.20, -1.15, 1.91), 3, (0.88, 0.95, 1), 0.20),
        ("Last sun", (5, 9, 8), 4.1, (1, 0.87, 0.59), 0),
    ]
    if close:
        # The last warm light comes from behind the rain. A gap in the
        # canopy reflects in the eyes as the daylight drains from his face.
        scene.world.color = (0.022, 0.048, 0.085)
        scene.render.resolution_y = round(scene.render.resolution_x * 0.52)
        scene.cycles.transmission_bounces = 3
        lighting = [
            ("Gap over the river", (-0.94, -0.69, 2.12), 35, (0.75, 0.91, 1), 0.76),
            ("Tent bounce", (1.13, -0.59, 1.54), 6.7, (0.68, 0.79, 0.98), 1.38),
            ("Last crescent", (0.67, 0.78, 2.21), 39, (1.0, 0.65, 0.36), 0.40),
            ("Reflected sky", (-0.29, -1.0, 1.9), 1.7, (0.74, 0.91, 1), 0.13),
            ("Shadow line", (5, 9, 8), 1.65, (1, 0.81, 0.49), 0),
        ]
    for name, pos, power, color, size in lighting:
        light = bpy.data.lights.new(name, "AREA" if size else "SUN")
        light.energy, light.color = power, color
        if size:
            light.shape = "DISK"
            light.size = size
        else:
            light.angle = 0.065
        place(light, pos, focus)
    bpy.ops.mesh.primitive_cube_add(location=(0, 10, 5), scale=(19, 9.5, 8))
    mist = bpy.context.object
    mist.name = "Humid air"
    mist.display_type = "WIRE"
    mat = bpy.data.materials.new("Mist")
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.remove(tree.nodes["Principled BSDF"])
    fog = tree.nodes.new("ShaderNodeVolumeScatter")
    fog.inputs["Density"].default_value = 0.036
    fog.inputs["Color"].default_value = (0.45, 0.75, 0.81, 1)
    fog.inputs["Anisotropy"].default_value = 0.48
    tree.links.new(fog.outputs[0], tree.nodes["Material Output"].inputs["Volume"])
    mist.data.materials.append(mat)
    cam = bpy.data.cameras.new(action)
    cam.lens = 50 if wide else 73
    cam.dof.use_dof = True
    cam.dof.aperture_fstop = 3.5 if wide else 4.8
    cam.dof.aperture_blades = 9
    point = (-1.47, -4.52, 0.63) if wide else (0.34, -2.26, 1.65)
    aim = (0.30, 0.0, 0.89) if wide else (-0.132, -0.07, 1.507)
    if close:
        cam.lens = 89
        cam.dof.aperture_fstop = 5.6
        point = focus + Vector((0.20, -1.02, -0.032))
        aim = focus + Vector((-0.071, 0, -0.019))
    scene.camera = place(cam, point, aim)
    cam.dof.focus_distance = (Vector(point) - focus).length
    if mode == "save":
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_as_mainfile(
            filepath=str((root / (label + ".blend")).resolve()), compress=True
        )
    scene.render.filepath = str((root / (label + "-" + action + ".png")).resolve())
    bpy.ops.render.render(write_still=True)
    print("LOCATION_OK", action, scene.render.filepath, flush=True)
