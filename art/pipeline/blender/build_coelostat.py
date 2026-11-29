"""Príncipe coelostat and weight drive; the original pier origin and mirror pivot.

Period reference: https://commons.wikimedia.org/wiki/File:Eclipse_instruments_at_Sobral.jpg
Clockwork reference: https://collection.sciencemuseumgroup.org.uk/objects/co431366/
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
import kit
from mathutils import Vector


def wheel(x, z, radius, teeth, phase):
    """Spoke wheel in the enclosed drive train."""
    face = (90, 0, 0)
    y = -0.110
    parts = [
        kit.ring("gear_rim", radius, radius * 0.73, 0.023, (x, y, z), "brass", rot=face),
        kit.cyl("gear_hub", radius * 0.30, 0.042, (x, y, z), "brass", rot=face, verts=12),
        kit.cyl("axle_pin", radius * 0.14, 0.048, (x, y, z), "iron", rot=face, verts=8),
    ]
    for i in range(4):
        angle = math.tau * i / 4 + phase
        offset = radius * 0.49
        parts.append(kit.box("spoke", (radius * 0.67, 0.022, radius * 0.19),
                             (x + offset * math.cos(angle), y, z + offset * math.sin(angle)),
                             "brass", rot=(0, -math.degrees(angle), 0), bevel=0))
    for i in range(teeth):
        angle = math.tau * i / teeth + phase
        parts.append(kit.box("gear_tooth", (0.018, 0.023, 0.016),
                             (x + radius * math.cos(angle), y, z + radius * math.sin(angle)),
                             "brass", rot=(0, -math.degrees(angle), 0), bevel=0))
    return parts


def drive():
    # The timber case encloses the train. Only the index and winding gear are accessible.
    parts = [
        kit.box("drive_bracket", (0.23, 0.13, 0.043), (0.475, 0.045, 0.787), "iron"),
        kit.box("drive_back", (0.42, 0.05, 0.36), (0.62, 0.12, 0.92), "teak_dark"),
        kit.box("drive_side_plate", (0.405, 0.031, 0.291), (0.62, -0.157, 0.921),
                "iron", bevel=0.006),
        kit.cyl("index_bezel", 0.052, 0.016, (0.602, -0.176, 0.932),
                "brass", rot=(90, 0, 0), verts=20, bevel=0.003),
        kit.cyl("index_face", 0.043, 0.008, (0.602, -0.184, 0.932),
                "stone", rot=(90, 0, 0), verts=20, bevel=0.002),
        kit.box("index_needle", (0.006, 0.006, 0.032), (0.608, -0.190, 0.941),
                "iron", rot=(0, 34, 0), bevel=0),
        kit.cyl("winding_hub", 0.055, 0.04, (0.84, -0.025, 0.95),
                "brass", rot=(0, 90, 0), verts=12),
        kit.box("winding_arm", (0.027, 0.031, 0.117), (0.867, -0.061, 0.908),
                "brass", rot=(-41, 0, 0), bevel=0.004),
        kit.cyl("winding_grip", 0.024, 0.083, (0.901, -0.099, 0.865),
                "teak_dark", rot=(0, 90, 0), verts=10, bevel=0.005),
        kit.cyl("governor_spindle", 0.014, 0.132, (0.691, -0.021, 1.14),
                "iron", verts=8, bevel=0),
        kit.cyl("governor_collar", 0.04, 0.031, (0.691, -0.021, 1.110),
                "brass", verts=12),
    ]
    for z in (0.764, 1.076):
        parts.append(kit.box("drive_rail", (0.43, 0.34, 0.05),
                             (0.62, -0.005, z), "teak_dark", bevel=0.006))
    for x in (0.434, 0.806):
        parts.append(kit.box("drive_post", (0.047, 0.34, 0.28),
                             (x, -0.005, 0.924), "teak_dark", bevel=0.004))
    for x in (0.455, 0.785):
        for z in (0.802, 1.041):
            parts.append(kit.cyl("plate_screw", 0.011, 0.008, (x, -0.175, z),
                                 "brass", rot=(90, 0, 0), verts=10, bevel=0.001))
    for degrees in (-60, -30, 0, 30, 60):
        angle = math.radians(degrees)
        parts.append(kit.box("index_mark", (0.004, 0.004, 0.008),
                             (0.602 + 0.034 * math.sin(angle), -0.189,
                              0.932 + 0.034 * math.cos(angle)),
                             "iron", rot=(0, degrees, 0), bevel=0))
    parts.extend(wheel(0.537, 0.896, 0.084, 14, 0.10))
    parts.extend(wheel(0.696, 0.955, 0.066, 11, 0.24))

    for direction in (-1, 1):
        parts.append(kit.box("governor_link", (0.070, 0.015, 0.014),
                             (0.691 + direction * 0.034, -0.021, 1.181),
                             "brass", rot=(0, direction * 23, 0), bevel=0))
        parts.append(kit.torus("governor_ball", 0.016, 0.014,
                               (0.691 + direction * 0.067, -0.021, 1.166),
                               "brass", major_seg=10, minor_seg=5))
    for x, z, radius in ((0.63, 0.51, 0.047), (0.76, 0.42, 0.039)):
        parts.extend([
            kit.cyl("weight_line", 0.009, 0.70 - z, (x, -0.11, (0.81 + z) / 2),
                    "iron", verts=6, bevel=0),
            kit.cyl("weight", radius, 0.13, (x, -0.11, z), "iron", verts=12),
            kit.cyl("weight_cap", radius * 0.87, 0.018, (x, -0.11, z + 0.066),
                    "brass", verts=12, bevel=0.002),
        ])
    return parts


def main():
    kit.reset()
    # The mirror recess keeps its original iron material in totality.
    kit.PALETTE["brass_patina"] = kit.PALETTE["iron"]
    # Four masonry courses, capped beneath the bolted rotating base.
    parts = []
    for i in range(4):
        parts.append(kit.box("pier_course", (1, 1, 0.25),
                             (0, 0, 0.125 + 0.25 * i), "brick", bevel=0.006))
    parts.extend([
        kit.box("cap", (1.08, 1.08, 0.06), (0, 0, 1.03), "stone"),
        kit.cyl("base_flange", 0.224, 0.038, (0, 0, 1.077), "iron"),
        kit.cyl("azimuth_ring", 0.177, 0.025, (0, 0, 1.106), "brass", verts=24),
        kit.cyl("column", 0.141, 0.09, (0, 0, 1.151),
                "iron", radius_top=0.092),
        kit.box("fork_bridge", (0.58, 0.11, 0.070), (0, 0, 1.214), "iron"),
    ])
    for x in (-0.141, 0.141):
        for y in (-0.141, 0.141):
            parts.append(kit.cyl("anchor_bolt", 0.014, 0.017, (x, y, 1.100),
                                 "brass", verts=6, bevel=0.001))
    for x in (-0.272, 0.272):
        parts.extend([
            kit.box("fork_arm", (0.074, 0.10, 0.205), (x, 0, 1.32), "iron"),
            kit.cyl("trunnion", 0.060, 0.083, (x, 0, 1.40),
                    "brass", rot=(0, 90, 0), verts=12, bevel=0.004),
        ])
    static = kit.join("coelostat", parts + drive())
    kit.set_origin(static, Vector((0, 0, 0)))

    pivot = Vector((0, 0, 1.40))
    normal = Vector((0, -0.5, math.sqrt(3) / 2))
    tilt = (30, 0, 0)
    moving = [
        kit.cyl("cell_back", 0.227, 0.028, pivot - normal * 0.023, "brass_patina",
                rot=tilt, verts=24, bevel=0.004),
        kit.ring("mirror_cell", 0.237, 0.199, 0.060, pivot, "brass", rot=tilt),
        kit.ring("retaining_lip", 0.220, 0.199, 0.013, pivot + normal * 0.033,
                 "brass_patina", rot=tilt),
        kit.cyl("silvered_face", 0.201, 0.020, pivot + normal * 0.020, "mirror",
                rot=tilt, verts=24, bevel=0.003),
    ]
    for x in (-0.218, 0.218):
        moving.append(kit.cyl("cell_screw", 0.013, 0.016,
                              pivot + normal * 0.034 + Vector((x, 0, 0)), "stone",
                              rot=tilt, verts=8, bevel=0.001))
    mirror = kit.join("coelostat_mirror", moving)
    kit.set_origin(mirror, pivot)
    kit.export("assets/models/coelostat.glb", [static, mirror])


if __name__ == "__main__":
    main()
