"""Deterministic tileable colour, roughness and tangent normals for glTF."""

import bpy
import numpy as np


SIZE = 512


def noise(rng, nx, ny):
    grid = rng.random((ny, nx), dtype=np.float32)
    u = np.arange(SIZE) * (nx / SIZE)
    v = np.arange(SIZE) * (ny / SIZE)
    ix, iy = u.astype(int), v.astype(int)
    u, v = u - ix, v - iy
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    rows = grid[:, ix] * (1 - u) + grid[:, (ix + 1) % nx] * u
    return rows[iy, :] * (1 - v[:, None]) + rows[(iy + 1) % ny, :] * v[:, None]


def image(name, rgb, space):
    pixels = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    pixels[:, :, :3] = rgb
    tex = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
    tex.colorspace_settings.name = space
    tex.pixels.foreach_set(pixels.ravel())
    tex.pack()
    return tex


def material(name, color, roughness, metal=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    return mat


def weathered(name, low, high, roughness, metal, texture):
    rng = np.random.default_rng(19190529)
    fine = noise(rng, 192, 192)
    broad = noise(rng, 7, 8)
    flecks = noise(rng, 92, 88)
    if texture == "wood":
        grain = noise(rng, 4, 130)
        figure = noise(rng, 5, 25)
        ridges = np.sin(2 * np.pi * (np.arange(SIZE)[:, None] * 32 / SIZE + figure * .8))
        value = .34 * broad + .38 * grain + .22 * figure + .06 * fine
        value -= np.maximum(ridges - .6, 0) * .30
        height = grain * .65 + figure * .23 + fine * .12
    elif texture == "stone":
        grains = noise(rng, 28, 35)
        value = .38 * broad + .30 * grains + .22 * flecks + .10 * fine
        value -= np.maximum(flecks - .72, 0) * .72
        height = grains * .47 + flecks * .42 + fine * .11
    elif texture == "card":
        fibre = noise(rng, 38, 175)
        value = .52 * broad + .28 * fibre + .20 * fine
        height = fibre * .18 + fine * .12
    else:
        stipple = noise(rng, 26, 35)
        wear = np.maximum(flecks - .77, 0) * (1.2 - broad)
        value = .46 * broad + .33 * stipple + .16 * fine + .70 * wear
        height = .13 * fine + .28 * stipple - .54 * wear

    factor = np.clip((value - .12) * 1.38, 0, 1)[:, :, None]
    colors = np.asarray(low) * (1 - factor) + np.asarray(high) * factor
    orm = np.stack((np.ones_like(value), np.clip(roughness + .30 * (value - .48), .13, .94),
                    np.full_like(value, metal)), axis=2)
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * .84
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * .84
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)

    mat = material(name, (.2, .2, .2), roughness, metal)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    base, packed, bump = [nodes.new("ShaderNodeTexImage") for _ in range(3)]
    base.image = image(name + " colour", colors, "sRGB")
    packed.image = image(name + " roughness-metallic", orm, "Non-Color")
    bump.image = image(name + " tangent normal", normal * .5 + .5, "Non-Color")
    separate = nodes.new("ShaderNodeSeparateColor")
    norm_map = nodes.new("ShaderNodeNormalMap")
    links.new(base.outputs["Color"], shader.inputs["Base Color"])
    links.new(packed.outputs["Color"], separate.inputs["Color"])
    links.new(separate.outputs["Green"], shader.inputs["Roughness"])
    links.new(separate.outputs["Blue"], shader.inputs["Metallic"])
    links.new(bump.outputs["Color"], norm_map.inputs["Color"])
    links.new(norm_map.outputs["Normal"], shader.inputs["Normal"])
    return mat
