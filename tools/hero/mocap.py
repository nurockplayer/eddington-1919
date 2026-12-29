"""Fit Adobe X Bot performances to the ridge controllers. No mesh or FBX is shipped."""

from math import atan2, isfinite
from pathlib import Path

import bpy
from mathutils import Vector

SOURCE = Path("build/hero/mocap")
OUTPUT = Path("v3/ridge/field_motion.tres")
# Source frames are one-based. Phase zero is the left heel contact.
CLIPS = {"idle": (299, 1), "walk": (38, 10), "run": (22, 8), "jump": (43, 1)}


def extract(name, expected, contact):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(
        filepath=str((SOURCE / (name + ".fbx")).resolve()),
        use_anim=True,
        ignore_leaf_bones=True,
    )
    scene = bpy.context.scene
    (actor,) = [o for o in scene.objects if o.type == "ARMATURE"]
    first, last = map(int, actor.animation_data.action.frame_range)
    if last - first + 1 != expected or scene.render.fps != 30:
        raise ValueError(f"Check the clip, trim and frame rate for {name}")

    def joint(bone):
        x, y, z = actor.matrix_world @ actor.pose.bones["mixamorig:" + bone].head
        return Vector((-x, z, y))  # Y up, -Z forward

    data = []
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        hips = joint("Hips")
        up = (joint("Neck") - hips).normalized()
        across = (joint("RightArm") - joint("LeftArm")).normalized()
        # Retain spinal pitch, shoulder counter-rotation, and side bend. Remove
        # root travel so only the CharacterBody can move through the world.
        angles = Vector(
            (atan2(up.z, up.y), atan2(-across.z, across.x), atan2(-up.x, up.y))
        )
        row = [Vector((hips.x, hips.y, 0)), angles]
        for side in ("Left", "Right"):
            shoulder, elbow, wrist, finger, hip, knee, ankle, toe = (
                joint(side + suffix)
                for suffix in (
                    "Arm",
                    "ForeArm",
                    "Hand",
                    "HandMiddle1",
                    "UpLeg",
                    "Leg",
                    "Foot",
                    "ToeBase",
                )
            )
            # The solver has hanging arms and different bone rolls from the
            # source T pose. Capture segment directions instead of Euler keys.
            row.extend(
                (
                    (elbow - shoulder).normalized(),
                    (wrist - elbow).normalized(),
                    (finger - wrist).normalized(),
                )
            )
            thigh, shin = knee - hip, ankle - knee
            bend = thigh.angle(shin)
            foot = toe - ankle
            roll = atan2(foot.y, -foot.z) + 0.69
            row.append(Vector((atan2(-thigh.z, -thigh.y), bend, roll)))
            row.append(
                Vector((ankle.x - hip.x, max(0, ankle.y - 0.10), ankle.z - hips.z))
            )
        data.append(row)
    # Drop the repeated last frame. Re-centre lateral motion around each
    # performer's balance point. The foot solver supplies the absolute height.
    if name != "jump":
        data.pop()
        data = data[contact - 1 :] + data[: contact - 1]
    centre = sum((r[0] for r in data), Vector()) / len(data)
    for row in data:
        row[0] -= centre
    print(
        "Fitted",
        name,
        len(data),
        "poses",
        "torso range",
        *(
            tuple(round(fn(r[1][i] for r in data), 3) for i in range(3))
            for fn in (min, max)
        ),
    )
    return [v for row in data for vec in row for v in vec]


lines = ['[gd_resource type="Resource" format=3]', "", "[resource]"]
for clip, params in CLIPS.items():
    fitted = extract(clip, *params)
    if not all(isfinite(v) for v in fitted):
        raise ValueError(clip)
    values = ", ".join(f"{v:.6f}" for v in fitted)
    lines.append(f"metadata/{clip} = PackedVector3Array({values})")
OUTPUT.write_text("\n".join(lines) + "\n")
