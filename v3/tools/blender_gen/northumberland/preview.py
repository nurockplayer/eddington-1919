"""Isolated Cycles stills. Stage, lamps and cameras are outside the GLB."""

import bpy
from mathutils import Vector

from finishes import material
from geometry import block, collar, shaft, turned


def aim(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def area(name, color, power, shape, width, height):
    data = bpy.data.lights.new(name, "AREA")
    data.color = color
    data.energy = power
    data.shape = shape
    data.size = width
    if shape == "RECTANGLE":
        data.size_y = height
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    return obj


def render_previews(directory, optic, hour_center, turn_to_hyades, *, only_hyades_eye=False):
    directory.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.adaptive_threshold = .045
    scene.cycles.use_denoising = True
    scene.cycles.seed = 19
    scene.cycles.time_limit = 525
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 4
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 1080
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = .05
    scene.world = bpy.data.worlds.new("Mid-grey surround")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (.20, .20, .20, 1)
    background.inputs["Strength"].default_value = .75

    floor = material("Preview ground", (.19, .19, .19), .77)
    enamel = material("Lamp enamel", (.021, .058, .037), .29)
    brass = bpy.data.materials["Lacquered brass"]
    block("Preview ground", None, (0, 0, -.095), (200, 200, .19), floor, bevel=0)
    cool = area("Sky through the slit", (.56, .71, 1), 218, "RECTANGLE", .82, 5.1)
    cool.location = (2.7, -3.25, 7.4)
    aim(cool, (0, .65, 2.46))
    warm = area("Small working lamp", (1, .82, .63), 22, "DISK", .26, .26)

    camera = bpy.data.objects.new("Preview camera", bpy.data.cameras.new("Preview camera"))
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    lamp_fixture = []

    def lamp_by_eyepiece():
        for part in lamp_fixture:
            bpy.data.objects.remove(part, do_unlink=True)
        eye = optic.matrix_world @ Vector((0, 0, -2.57))
        warm.location = eye + Vector((.75, .35, -.34))
        aim(warm, eye + Vector((-.095, -.16, .055)))
        direction = (eye + Vector((-.095, -.16, .055)) - warm.location).normalized()
        socket = warm.location - .09 * direction
        base = Vector((socket.x, socket.y, .061))
        lamp_fixture[:] = [
            collar("Lamp foot", None, base, .113, 0, .058, brass),
            shaft("Lamp stem", None, base, socket, .013, brass),
            turned("Small enamel shade", None, warm.location,
                   [(.028, -.111), (.063, -.092), (.095, -.052), (.112, -.008),
                    (.109, -.006), (.092, -.048), (.060, -.089), (.028, -.107)],
                   enamel, direction),
        ]

    def still(name, location, target, focal_length):
        camera.location = location
        camera.data.lens = focal_length
        aim(camera, target)
        scene.render.filepath = str(directory / (name + ".png"))
        print(f"Rendering {scene.render.filepath}", flush=True)
        bpy.ops.render.render(write_still=True)

    bpy.context.view_layer.update()
    if only_hyades_eye:
        turn_to_hyades()
        lamp_by_eyepiece()
        local = optic.matrix_world
        still("hyades-eye-end", local @ Vector((.24, .08, -3.10)),
              local @ Vector((.135, -.075, -2.43)), 46)
        hour_camera = hour_center + Vector((.059, -.337, .940)).normalized() * 2
        warm.location = hour_center + Vector((.55, -.75, .70))
        aim(warm, bpy.data.objects["Hour index"].matrix_world.translation)
        still("hyades-hour-circle-2m", hour_camera, hour_center - Vector((0, 0, .10)), 27)
        return

    lamp_by_eyepiece()
    still("wide", (8.9, -7.6, 3.62), (-.06, .12, 2.93), 35)
    local = optic.matrix_world
    still("eyepiece", local @ Vector((.24, -.105, -3.14)),
          local @ Vector((.04, .018, -2.40)), 46)
    still("eye-end-close", local @ Vector((.085, .070, -2.98)),
          local @ Vector((.058, .055, -2.412)), 53)
    hour_camera = hour_center + Vector((.69, -.06, .94)).normalized() * 2
    still("hour-circle-2m", hour_camera, hour_center, 37)
    turn_to_hyades()
    lamp_by_eyepiece()
    eye = optic.matrix_world @ Vector((0, 0, -2.591))
    floor_at_eye = Vector((eye.x, eye.y, 0))
    still("hyades", eye + Vector((6.10, -.32, 4.05)),
          floor_at_eye + Vector((0, .18, 1.47)), 39)
