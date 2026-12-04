"""Render a neutral stage from the generated model-only .blend."""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector


VIEWS = {
    "wide": ((0.32, -0.66, 0.52), (0.013, 0, 0.113), 42),
    "scale": ((0.13, -0.49, 0.54), (0.007, -0.081, 0.137), 60),
    "crank": ((0.43, -0.52, 0.267), (0.105, -0.043, 0.109), 63),
}
TURNS = 1.75


def aim(obj, point):
    obj.rotation_euler = (Vector(point) - obj.location).to_track_quat("-Z", "Y").to_euler()


def turn_crank():
    objects = bpy.data.objects
    angle = TURNS * math.tau
    for name, ratio in (("crank", 1), ("gear", -1), ("gear_orbit", 1), ("perihelion_ring", 1 / 12)):
        objects[name].rotation_euler.z += ratio * angle
    arm = objects["mercury_arm"]
    arm.rotation_euler.z += angle * (1 - 1 / 12)
    anomaly = arm.rotation_euler.z + math.pi / 2
    a, e = 0.156, 0.2056
    objects["mercury_slide"].location.x = a * (1 - e * e) / (1 + e * math.cos(anomaly))


def main():
    output, *frames = sys.argv[sys.argv.index("--") + 1:]
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Cool surround")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (0.22, 0.27, 0.36, 1)
    background.inputs["Strength"].default_value = 0.18

    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.0005))
    ground = bpy.data.materials.new("Neutral grey ground")
    ground.diffuse_color = (0.145, 0.145, 0.145, 1)
    bpy.context.object.data.materials.append(ground)

    bpy.ops.object.light_add(type="AREA", location=(-0.26, 0.045, 0.55))
    lamp = bpy.context.object
    lamp.name = "Warm desk lamp"
    lamp.data.shape = "DISK"
    lamp.data.size = 0.21
    lamp.data.energy = 62
    lamp.data.color = (1, 0.77, 0.55)
    aim(lamp, (0.03, -0.11, 0.02))

    bpy.ops.object.camera_add()
    camera = bpy.context.object
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.cycles.time_limit = 510
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 4
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 1080
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"

    for frame in frames:
        if frame == "turned":
            turn_crank()
        location, target, focal_length = VIEWS["wide" if frame == "turned" else frame]
        camera.location = location
        aim(camera, target)
        camera.data.lens = focal_length
        scene.render.filepath = str(Path(output, frame + ".png").resolve())
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
