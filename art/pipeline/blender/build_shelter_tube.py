"""Build the canvas shelter and horizontal camera tube in Blender metres.

Run with Blender: blender -b -P <this file> -- --no-sandbox tube.
Period reference: https://commons.wikimedia.org/wiki/File:Eclipse_instruments_at_Sobral.jpg
The eye end/front faces -Y; all exported origins stay at ground-level zero.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
import kit
from mathutils import Vector


GROUND = Vector((0, 0, 0))


def finish(name, parts):
    obj = kit.join(name, parts)
    kit.set_origin(obj, GROUND)
    return obj


def build_shelter():
    kit.reset()
    kit._mats.clear()
    frame_parts = []
    for row, y, height in (("front", -3.15, 2.75), ("rear", 3.15, 2.85)):
        for side, x in (("left", -2.3), ("right", 2.3)):
            name = f"sun_shelter_{row}_{side}"
            frame_parts.append(kit.cyl(
                name + "_post", 0.07, height, (x, y, height / 2),
                "teak", verts=12, bevel=0.012))
            # Broad, simplified rope wraps; each strap is at least 2 cm thick.
            for z in (height - 0.045, height + 0.025):
                frame_parts.append(kit.box(
                    name + "_lashing", (0.18, 0.18, 0.025), (x, y, z),
                    "pine", bevel=0.006))
    frame_parts.extend([
        kit.box("sun_shelter_front_beam", (4.9, 0.12, 0.12),
                (0, -3.15, 2.81), "teak_dark", bevel=0.02),
        kit.box("sun_shelter_rear_beam", (5.2, 0.30, 0.30),
                (0, 3.2, 3.0), "teak_dark", bevel=0.02),
    ])
    slope = (3.15 - 2.87) / (3.2 + 3.15)
    angle = math.atan(slope)
    for x in (-2.3, 2.3):
        frame_parts.append(kit.box(
            "sun_shelter_side_beam", (0.12, 6.35 / math.cos(angle), 0.12),
            (x, 0.025, 3.01 - 0.06 * math.cos(angle)), "teak_dark",
            rot=(math.degrees(angle), 0, 0), bevel=0.02))
    frame = finish("sun_shelter", frame_parts)

    # Shear a slab rather than rotating it: the Y edges remain exactly +/-3.5.
    canvas = kit.box("sun_shelter_roof_slab", (5.2, 7.0, 0.04),
                     (0, 0, 2.87 + 3.15 * slope + 0.02),
                     "canvas", bevel=0.008)
    for v in canvas.data.vertices:
        v.co.z += slope * v.co.y
    front_top = 2.87 + (-3.5 + 3.15) * slope + 0.04
    roof = finish("sun_shelter_roof", [
        canvas,
        kit.box("sun_shelter_roof_valance", (5.4, 0.03, 0.35),
                (0, -3.485, front_top - 0.175), "canvas", bevel=0.008),
    ])
    roll_parts = [kit.cyl(
        "sun_shelter_roll_canvas", 0.14, 5.0, (0, 3.2, 3.29),
        "canvas", rot=(0, 90, 0), verts=16)]
    for x in (-1.85, 0, 1.85):
        roll_parts.append(kit.cyl(
            "sun_shelter_roll_band", 0.15, 0.04, (x, 3.2, 3.29),
            "pine", rot=(0, 90, 0), verts=16, bevel=0.006))
    roll = finish("sun_shelter_roll", roll_parts)
    kit.export("assets/models/sun_shelter.glb", [frame, roof, roll])


def trestle_leg(name, foot, head):
    """Sheared timber with horizontal end cuts, keeping every foot at z=0."""
    height = head[2]
    leg = kit.box(name, (0.07, 0.07, height),
                  (foot[0], foot[1], height / 2), "teak", bevel=0.008)
    for v in leg.data.vertices:
        t = (v.co.z + height / 2) / height
        v.co.x += (head[0] - foot[0]) * t
        v.co.y += (head[1] - foot[1]) * t
    return leg


def build_tube():
    kit.reset()
    kit._mats.clear()
    # Separate print surfaces retain their original materials in totality.
    kit.PALETTE["tube_lacquer"] = kit.PALETTE["teak_dark"]
    kit.PALETTE["brass_patina"] = kit.PALETTE["iron"]
    along_tube = (90, 0, 0)
    parts = [
        kit.cyl("tube_barrel", 0.225, 3.45, (0, -0.04, 1.35),
                "tube_lacquer", rot=along_tube, verts=12),
        kit.ring("dew_cap", 0.254, 0.226, 0.22, (0, 1.78, 1.35),
                 "iron", rot=along_tube),
        kit.ring("dew_cap_lip", 0.262, 0.224, 0.022, (0, 1.885, 1.35),
                 "brass", rot=along_tube),
        kit.ring("lens_cell", 0.228, 0.169, 0.043, (0, 1.72, 1.35),
                 "brass", rot=along_tube),
        kit.cyl("object_glass", 0.173, 0.018, (0, 1.727, 1.35),
                "mirror", rot=along_tube, verts=24, bevel=0.003),
    ]
    for y in (-1.60, -1.25, 1.25, 1.60):
        parts.extend([
            kit.cyl("barrel_band", 0.244, 0.07, (0, y, 1.35),
                    "brass_patina", rot=along_tube, verts=12, bevel=0.004),
            kit.cyl("band_edge", 0.248, 0.016, (0, y - 0.036, 1.35),
                    "brass", rot=along_tube, verts=12, bevel=0.002),
        ])
    for index, y in enumerate((-1.25, 1.25)):
        for xsign in (-1, 1):
            for ysign in (-1, 1):
                parts.append(trestle_leg(
                    f"horizontal_tube_trestle_{index}_leg_{xsign}_{ysign}",
                    (xsign * 0.35, y + ysign * 0.12, 0),
                    (xsign * 0.20, y + ysign * 0.035, 1.075)))
        parts.extend([
            kit.box(f"horizontal_tube_trestle_{index}_stretcher", (0.65, 0.10, 0.07),
                    (0, y, 0.35), "teak", bevel=0.008),
            kit.box(f"horizontal_tube_trestle_{index}_saddle", (0.56, 0.14, 0.08),
                    (0, y, 1.10), "teak_dark", bevel=0.008),
        ])
    parts.extend([
        kit.box("camera_back", (0.60, 0.14, 0.58), (0, -1.81, 1.35), "teak_dark"),
        kit.box("plate_holder_frame", (0.54, 0.068, 0.47), (0.037, -1.891, 1.35), "brass"),
        kit.box("dark_slide", (0.49, 0.043, 0.405), (0.063, -1.928, 1.35), "ebonite"),
        kit.box("slide_top_rule", (0.459, 0.003, 0.007), (0.063, -1.950, 1.536),
                "brass", bevel=0),
        kit.box("slide_side_rule", (0.007, 0.003, 0.366), (0.289, -1.950, 1.3495),
                "brass", bevel=0),
        kit.box("slide_pull", (0.036, 0.035, 0.215), (0.352, -1.943, 1.35), "brass"),
    ])
    for z in (1.12, 1.58):
        parts.append(kit.box("holder_rail", (0.61, 0.035, 0.048),
                             (0, -1.939, z), "teak_dark", bevel=0.004))
    for z in (1.265, 1.435):
        parts.append(kit.box("slide_pull_post", (0.08, 0.028, 0.032),
                             (0.323, -1.943, z), "brass", bevel=0.003))
    tube = finish("horizontal_tube", parts)
    kit.export("assets/models/horizontal_tube.glb", [tube])


if __name__ == "__main__":
    if sys.argv[-1] != "tube":
        build_shelter()
    build_tube()
