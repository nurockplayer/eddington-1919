"""Generate the Mercury apsis demonstrator and optional bench stills in Blender."""
import argparse
import math
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
from finishes import make_finishes
from geometry import ball, band, bar, cylinder, gearwheel, knurl, mount, press, screw, strip, turned

A = 0.145
ECCENTRICITY = 0.47
B = A * math.sqrt(1 - ECCENTRICITY**2)
ARM_HOME = math.radians(-48)
DRIVE_AXIS = math.radians(-14)


def radial(angle, radius):
    return Vector((radius * math.sin(angle), -radius * math.cos(angle)))


def ellipse(t):
    return Vector((B * math.sin(t), A * (ECCENTRICITY - math.cos(t))))


def elliptical_rail(parent, m):
    track_angles = [math.tau * i / 240 for i in range(240)]
    base = 0.132
    profile = [(-0.0034, -0.003), (0.0034, -0.003), (0.0041, -0.0023),
               (0.0041, 0.0013), (0.0034, 0.002), (0.0018, 0.002),
               (0.0013, 0.0007), (-0.0013, 0.0007), (-0.0018, 0.002),
               (-0.0034, 0.002), (-0.0041, 0.0013), (-0.0041, -0.0023)]
    contours = []
    for offset, height in profile:
        contour = []
        for t in track_angles:
            normal = Vector((A * math.sin(t), -B * math.cos(t))).normalized()
            x, y = ellipse(t) + normal * offset
            contour.append((x, y, base + height))
        contours.append(contour)
    track = strip("Mercury elliptical guide groove", contours, m["brass"], parent, planar=(0, 4, 6, 8))
    track.data.materials.append(m["dark"])
    for poly in track.data.polygons:
        if poly.index // len(track_angles) == 6:
            poly.material_index = 1
    for t in (-1.25, 1.25, math.pi):
        tip = ellipse(t)
        bar("Guide outrigger", tip.normalized() * 0.019, tip, 0.005, 0.083, 0.005, m["dark"], parent)
        cylinder("Guide upright", 0.0034, 0.086, 0.130, 0.0007, m["brass"], parent, (*tip, 0), n=32)
    bar("Apsidal diameter", Vector((0, -0.217)), Vector((0, 0.211)),
        0.0042, 0.136, 0.0028, m["gold"], parent)
    press("Moving perihelion index", [(-0.008, -0.206), (0, -0.236), (0.008, -0.206)],
          0.111, 0.0032, m["gold"], parent)
    bar("Bent index bridge", Vector((0, -0.212)), Vector((0, -0.204)),
        0.0052, 0.113, 0.025, m["brass"], parent)


def assemble(m):
    root = mount("Mercury apsis demonstrator")
    turned("Shellacked walnut plinth", [(0.001, 0.012), (0.259, 0.012), (0.270, 0.016),
            (0.275, 0.022), (0.276, 0.033), (0.273, 0.040), (0.266, 0.046),
            (0.001, 0.046)], m["wood"], root, n=160)
    band("Brass edge bead", 0.271, 0.277, 0.026, 0.031, 0.0009, m["brass"], root, n=160)
    cylinder("Machined bedplate", 0.246, 0.045, 0.054, 0.0014, m["dark"], root, n=160)
    band("Bedplate bright rim", 0.229, 0.259, 0.043, 0.057, 0.0013, m["brass"], root, n=160)
    for degrees in (-135, -45, 45, 135):
        at = (*radial(math.radians(degrees), 0.222), 0)
        turned("Turned brass foot", [(0.001, 0), (0.018, 0), (0.021, 0.002), (0.021, 0.005),
                (0.017, 0.008), (0.012, 0.010), (0.012, 0.014), (0.001, 0.014)], m["brass"], root, at, n=64)
    for degrees in (-125, -66, 59, 127, 180):
        xy = radial(math.radians(degrees), 0.248)
        at = (*xy, 0)
        turned("Turned dial pillar", [(0.002, 0.055), (0.012, 0.055), (0.013, 0.058), (0.013, 0.064),
                (0.009, 0.066), (0.008, 0.075), (0.007, 0.145), (0.009, 0.151),
                (0.012, 0.153), (0.012, 0.163), (0.010, 0.167), (0.002, 0.167)], m["brass"], root, at, n=56)
        band("Pillar foot washer", 0.007, 0.014, 0.054, 0.057, 0.0006, m["dark"], root, at, n=48)
        bolt = radial(math.radians(degrees + 5), 0.248)
        screw("Bedplate screw", 0.0038, (*bolt, 0.056), m["steel"], root, math.radians(degrees))
    band("Fixed brass dial carrier", 0.215, 0.269, 0.159, 0.177, 0.0028, m["brass"], root, n=240)
    band("Undercut dial rim", 0.261, 0.269, 0.160, 0.165, 0.0008, m["dark"], root, n=240)
    band("Fixed silvered degree circle", 0.219, 0.267, 0.177, 0.186, 0.0014, m["dial"], root, n=360)
    band("Inside dial bead", 0.217, 0.221, 0.181, 0.1866, 0.0006, m["silver"], root, n=240)
    band("Outside dial bead", 0.265, 0.269, 0.181, 0.1866, 0.0006, m["silver"], root, n=240)
    press("Fixed Newton index", [(-0.007, -0.280), (0.007, -0.280), (0.007, -0.271), (0, -0.263), (-0.007, -0.271)],
          0.185, 0.004, m["steel"], root)
    screw("Fixed index screw", 0.0025, (0, -0.274, 0.1885), m["silver"], root, 0.3)
    for degrees in (82, 142, 218, 278):
        screw("Silver limb screw", 0.0037, (*radial(math.radians(degrees), 0.256), 0.186), m["steel"], root, math.radians(degrees))

    drive = Vector((math.cos(DRIVE_AXIS), math.sin(DRIVE_AXIS)))
    compound_xy = drive * 0.1296
    crank_xy = drive * 0.2268
    for name, xy, r, height in (("Central", (0, 0), 0.019, 0.075),
                                ("Countershaft", compound_xy, 0.014, 0.077),
                                ("Crank", crank_xy, 0.013, 0.075)):
        cylinder(name + " bottom bearing", r, 0.053, 0.061, 0.0012, m["brass"], root, (*xy, 0))
        band(name + " bearing journal", r*0.35, r*0.7, 0.060, height, 0.0009, m["silver"], root, (*xy, 0))
    bar("Countershaft pillow block bridge", compound_xy - drive * 0.022, crank_xy + drive * 0.023,
        0.023, 0.135, 0.008, m["dark"], root)
    cylinder("Bridge post", 0.006, 0.053, 0.138, 0.001, m["brass"], root, (*(crank_xy + drive * 0.018), 0), n=48)
    screw("Countershaft thrust screw", 0.0054, (*compound_xy, 0.143), m["steel"], root, 0.4)
    screw("Crank thrust screw", 0.0054, (*crank_xy, 0.143), m["steel"], root, -0.7)

    crank = mount("crank", root, (*crank_xy, 0.114))
    gearwheel("18 tooth crank pinion", 18, 0, m["brass"], crank, DRIVE_AXIS + math.pi)
    cylinder("Crank shaft", 0.0052, -0.049, 0.027, 0.0006, m["steel"], crank, n=48)
    grip = drive * 0.078
    bar("Forged throw of crank", -drive * 0.010, grip + drive * 0.007,
        0.014, -0.038, 0.007, m["brass"], crank)
    cylinder("Crank grip spindle", 0.005, -0.036, 0.010, 0.00075, m["steel"], crank, (*grip, 0), n=48)
    turned("Turned crank grip", [(0.0048, -0.029), (0.008, -0.029), (0.0105, -0.026),
            (0.0105, -0.025), (0.0102, -0.024), (0.0102, -0.004), (0.0105, -0.003),
            (0.0105, 0), (0.0075, 0.008), (0.0048, 0.008)], m["brass"], crank, (*grip, 0), n=72)
    knurl(crank, *grip, -0.024, m["brass"])
    screw("Grip pin", 0.0035, (*grip, 0.009), m["steel"], crank)

    gear = mount("gear", root, (*compound_xy, 0.082))
    gearwheel("54 tooth counterwheel", 54, 0.032, m["brass"], gear, DRIVE_AXIS + math.pi / 54)
    gearwheel("16 tooth apsis pinion", 16, 0, m["brass"], gear, DRIVE_AXIS)
    cylinder("Countershaft", 0.0054, -0.016, 0.060, 0.00065, m["steel"], gear, n=48)

    perihelion = mount("perihelion_ring", root, (0, 0, 0.082))
    gearwheel("80 tooth apsis wheel", 80, 0, m["brass"], perihelion, DRIVE_AXIS + math.pi / 80)
    band("Apsis sleeve", 0.010, 0.015, -0.014, 0.104, 0.001, m["brass"], perihelion)
    elliptical_rail(perihelion, m)

    arm = mount("mercury_arm", perihelion, (0, 0, 0.032))
    gearwheel("42 tooth Mercury wheel", 42, 0, m["brass"], arm, DRIVE_AXIS - ARM_HOME)
    band("Mercury concentric spindle", 0.0045, 0.010, -0.012, 0.078, 0.0008, m["silver"], arm)
    for x in (-0.006, 0.006):
        bar("Mercury slider way", Vector((x, -0.015)), Vector((x, -0.207)),
            0.0033, 0.075, 0.0033, m["brass"], arm)
    bar("Mercury slider way end stop", Vector((-0.008, -0.208)), Vector((0.008, -0.208)),
        0.0034, 0.075, 0.0033, m["brass"], arm)
    slider = mount("mercury_slider", arm)
    bar("Follower carriage", Vector((-0.008, 0)), Vector((0.008, 0)), 0.009,
        0.0784, 0.0035, m["silver"], slider)
    cylinder("Mercury follower pin", 0.002, 0.081, 0.121, 0.0004, m["silver"], slider, n=32)
    band("Mercury follower shoe", 0.0018, 0.0038, 0.100, 0.1035, 0.0005, m["dark"], slider, n=40)
    ball("Mercury", 0.0090, (0, 0, 0.124), m["silver"], slider)

    cylinder("Fixed solar axle", 0.0043, 0.061, 0.235, 0.00055, m["brass"], root, n=48)
    turned("Gilt ball pedestal", [(0.001, 0.219), (0.008, 0.219), (0.009, 0.221), (0.009, 0.224),
            (0.005, 0.227), (0.004, 0.238), (0.001, 0.240)], m["gold"], root, n=64)
    ball("Sun", 0.022, (0, 0, 0.256), m["gold"], root)
    return crank, gear, perihelion, arm, slider


def wind(parts, turns):
    crank, gear, perihelion, arm, slider = parts
    driven = turns * math.tau
    apsis = driven / 15
    relative = ARM_HOME + driven * 18 / 42 - apsis
    crank.rotation_euler.z = driven
    gear.rotation_euler.z = -driven / 3
    perihelion.rotation_euler.z = apsis
    arm.rotation_euler.z = relative
    slider.location.y = -A * (1 - ECCENTRICITY**2) / (1 + ECCENTRICITY * math.cos(relative))


def light(name, position, target, color, power, size):
    data = bpy.data.lights.new(name, "AREA")
    data.shape = "DISK"
    data.size = size
    data.energy = power
    data.color = color
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = position
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def previews(directory, parts, only=None):
    directory.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.00015))
    stage = bpy.data.materials.new("Grey bench stage")
    stage.use_nodes = True
    shader = stage.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (0.13, 0.13, 0.13, 1)
    shader.inputs["Roughness"].default_value = 0.83
    bpy.context.object.data.materials.append(stage)
    scene.world = bpy.data.worlds.new("Dark bench surround")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (0.09, 0.11, 0.17, 1)
    scene.world.node_tree.nodes.get("Background").inputs["Strength"].default_value = 0.16
    light("Warm desk lamp", (-0.31, -0.38, 0.59), (0.0, -0.05, 0.11), (1, 0.75, 0.48), 62, 0.29)
    light("Cool sky", (0.37, 0.76, 0.73), (0, 0, 0.1), (0.44, 0.62, 1), 49, 1.2)
    camera = bpy.data.objects.new("Bench camera", bpy.data.cameras.new("Bench lens"))
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.time_limit = 300
    scene.cycles.adaptive_threshold = 0.04
    scene.cycles.use_denoising = True
    scene.cycles.seed = 1919
    scene.cycles.max_bounces = 6
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 6
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 1080
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = 0.35
    scale = ((0.075, -0.575, 0.630), (0.00, -0.100, 0.198), 42)
    shots = [
        ("wide", (0.49, -0.77, 0.49), (0.024, -0.030, 0.102), 39, 0),
        ("scale", *scale, 0),
        ("crank-detail", (0.48, -0.40, 0.224), (0.132, -0.034, 0.101), 77, 0),
        ("crank-turned", *scale, 1.25),
    ]
    for name, position, target, focal, turns in shots:
        if only is not None and name != only:
            continue
        wind(parts, turns)
        camera.location = position
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = focal
        scene.render.filepath = str(directory / (name + ".png"))
        bpy.ops.render.render(write_still=True)


def main(preview_only=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", type=Path)
    parser.add_argument("--previews", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    if not args.model and not args.previews:
        parser.error("provide --model, --previews, or both")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    with TemporaryDirectory(prefix="orrery-b-") as directory:
        parts = assemble(make_finishes(Path(directory)))
    wind(parts, 0)
    if args.model:
        args.model.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=str(args.model), export_format="GLB",
                                  export_apply=True, export_animations=False, export_tangents=True)
    if args.previews:
        previews(args.previews, parts, preview_only)


if __name__ == "__main__":
    main()
