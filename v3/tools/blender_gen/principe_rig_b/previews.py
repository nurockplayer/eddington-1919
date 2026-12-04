"""Cycles CPU inspection stage. Called after GLB export."""

import bpy
from mathutils import Vector

from geometry import block
from surfaces import material


def render(scene, directory, pit):
    directory.mkdir(parents=True, exist_ok=True)
    stage = material("Grey inspection ground", (.16, .157, .154), .84)
    x, y = pit
    xmin, xmax, ymin, ymax = x - .193, x + .193, y - .204, y + .204
    # Four slabs form a real hole at the shaft; none of this stage is exported.
    for l, r, b, t in [(-200, xmin, -200, 200), (xmax, 200, -200, 200),
                        (xmin, xmax, -200, ymin), (xmin, xmax, ymax, 200)]:
        block("Grey stage slab", ((l + r) / 2, (b + t) / 2, -.016),
              (r - l, t - b, .032), stage, None, .0001)

    world = bpy.data.worlds.new("Dark surround, broad cool reflection")
    scene.world = world
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    ambient = nodes.get("Background")
    ambient.inputs["Color"].default_value = (.31, .40, .55, 1)
    coords = nodes.new("ShaderNodeTexCoord")
    dot = nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    dot.inputs[1].default_value = (.42, .32, .849)
    ramp = nodes.new("ShaderNodeMapRange")
    for key, value in (("From Min", -.10), ("From Max", .93), ("To Min", .12), ("To Max", .83)):
        ramp.inputs[key].default_value = value
    links.new(coords.outputs["Normal"], dot.inputs[0])
    links.new(dot.outputs["Value"], ramp.inputs["Value"])
    links.new(ramp.outputs["Result"], ambient.inputs["Strength"])

    lamp_data = bpy.data.lights.new("Warm working lamp", "AREA")
    lamp_data.color, lamp_data.energy, lamp_data.size = (1, .71, .45), 490, 1.45
    lamp = bpy.data.objects.new("Warm working lamp", lamp_data)
    scene.collection.objects.link(lamp)
    lamp.location = (1.02, -1.27, 2.92)
    lamp.rotation_euler = (Vector((1.50, 0, .73)) - lamp.location).to_track_quat("-Z", "Y").to_euler()

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.adaptive_threshold = .035
    scene.cycles.use_denoising = True
    scene.cycles.seed = 1919
    scene.render.threads_mode, scene.render.threads = "FIXED", 4
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    camera_data = bpy.data.cameras.new("Inspection camera")
    camera = bpy.data.objects.new("Inspection camera", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera

    shots = [
        ("01-wide", (.08, 5.12, 2.68), (2.08, -.02, .64), 36, (1440, 900)),
        ("02-plate-end", (-.54, -.34, 1.40), (.72, .015, 1.13), 27, (1440, 1000)),
        ("03-mirror", (2.90, .79, 1.80), (4.26, -.11, .62), 37, (1200, 1050)),
    ]
    for name, position, target, focal_mm, size in shots:
        camera.location = position
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = focal_mm
        scene.render.resolution_x, scene.render.resolution_y = size
        scene.render.filepath = str(directory / (name + ".png"))
        bpy.ops.render.render(write_still=True)
