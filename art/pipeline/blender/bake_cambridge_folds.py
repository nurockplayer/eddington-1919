"""Bake the Cambridge suit folds into the study plate's roughness mask.

blender -b -t 1 --python art/pipeline/blender/bake_cambridge_folds.py -- --no-sandbox
"""
from pathlib import Path

import bpy
import numpy as np

MODELS = Path(__file__).resolve().parents[3] / "assets/models"
SIZE = 1024


def crease(along, across, start, end, centre, slope, curve, width):
    t = (along - start) / (end - start)
    path = centre + t * (slope + curve * t)
    taper = np.maximum(0, 1 - np.abs(2 * t - 1)) ** 0.55
    return np.clip((width * taper - np.abs(across - path)) / 0.002, 0, 1)


def folds(x, y, z):
    # The local cuts from the Príncipe figures. Leave the panels clear between them.
    side = np.abs(x)
    elbow = z + 0.55 * y
    return np.maximum.reduce([
        crease(side, elbow, .28, .43, 1.27, -.095, .02, .006),
        (y > -.045) * crease(side, elbow, .34, .43, 1.23, -.045, -.01, .004),
        (side < .31) * crease(z, side + .24 * y, 1.23, 1.46, .157, .127, -.021, .006),
        (y < -.03) * crease(side, z, .025, .225, 1.08, -.14, .045, .006),
        (y > -.13) * crease(side, z + .14 * y, .04, .243, .90, .05, -.024, .005),
        crease(side, z + .33 * y, .05, .19, .48, .068, -.01, .006),
        crease(z, side + .29 * y, .17, .80, .119, -.006, .026, .006),
        (y < -.035) * crease(z, side - .19 * y, .26, .59, .075, .021, -.009, .004),
        (y < -.04) * crease(z, side, 1.11, 1.50, .008, .175, -.018, .005),
    ])


def bake(person, height_offset):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(MODELS / f"{person}.glb"))
    suit = bpy.data.objects[f"{person}_suit"]
    mesh = suit.data
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.uv
    mask = np.zeros((SIZE, SIZE), dtype=np.float32)
    for triangle in mesh.loop_triangles:
        a, b, c = np.array([tuple(uv[i].vector) for i in triangle.loops]) * SIZE - 0.5
        lo = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 2, 0)
        hi = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 3, SIZE)
        matrix = np.array([b - a, c - a]).T
        if abs(np.linalg.det(matrix)) < 0.0001:
            continue
        iy, ix = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
        u, v = np.linalg.inv(matrix) @ np.array([ix.ravel() - a[0], iy.ravel() - a[1]])
        w = 1 - u - v
        keep = (u > -.025) & (v > -.025) & (w > -.025)
        points = np.array([tuple(suit.matrix_world @ mesh.vertices[i].co) for i in triangle.vertices])
        x, y, z = np.array([w[keep], u[keep], v[keep]]).T.dot(points).T
        indices = (iy.ravel()[keep], ix.ravel()[keep])
        mask[indices] = np.maximum(mask[indices], folds(x, y, z + height_offset))
    # Both the plain ground and the strokes identify cloth in the study prepass.
    rgba = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    rgba[:, :, :3] = (0.22 + 0.18 * mask)[:, :, None]
    image = bpy.data.images.new(f"{person}_folds", SIZE, SIZE, alpha=False, is_data=True)
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(MODELS / f"{image.name}.png")
    image.save()


for figure, offset in (("ashby", .032), ("kit", .096), ("eddington_cambridge", 0)):
    bake(figure, offset)
