"""Tileable, baked color and normal maps. All texture data is made here."""

import bpy
import numpy as np

SIZE = 512
U, V = np.meshgrid(np.arange(SIZE) / SIZE, np.arange(SIZE) / SIZE)


def texture(name, rgb, normal=False):
    image = bpy.data.images.new(name, width=SIZE, height=SIZE, alpha=False)
    if normal:
        image.colorspace_settings.name = 'Non-Color'
    pixels = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    pixels[:, :, :3] = rgb
    image.pixels.foreach_set(pixels.ravel())
    image.pack()
    return image


def noise(rng, cols, rows):
    """Interpolate a seeded periodic lattice in the texture plane."""
    grid = rng.uniform(-1, 1, (rows, cols))
    x, y = U * cols, V * rows
    i, j = x.astype(int), y.astype(int)
    s, t = x - i, y - j
    s, t = s * s * (3 - 2 * s), t * t * (3 - 2 * t)
    a = grid[j, i] * (1 - s) + grid[j, (i + 1) % cols] * s
    b = grid[(j + 1) % rows, i] * (1 - s) + grid[(j + 1) % rows, (i + 1) % cols] * s
    return a * (1 - t) + b * t


def material(name, color, metal, rough, surface=None, seed=1):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*color, 1)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = (*color, 1)
    bsdf.inputs['Metallic'].default_value = metal
    bsdf.inputs['Roughness'].default_value = rough
    if surface is None:
        return mat

    rng = np.random.default_rng(seed)
    wide = noise(rng, 5, 6)
    mid = noise(rng, 23, 26)
    fleck = noise(rng, 166, 179)
    if surface == 'wood':
        warp = noise(rng, 4, 8) + noise(rng, 2, 3) * 2
        growth = np.sin(2 * np.pi * (V * 33 + warp * .48))
        grain = noise(rng, 9, 174)
        color_variation = .075 * wide + .077 * growth + .085 * grain + .014 * fleck
        height = .22 * growth + .45 * grain + .09 * fleck
    elif surface == 'stone':
        color_variation = .075 * wide + .093 * mid + .09 * fleck
        height = .35 * wide + .4 * mid + .4 * fleck
    elif surface == 'paint':
        worn = np.clip((.8 * mid + .45 * fleck + .6 * wide - .4) * 2, 0, 1)
        color_variation = .037 * wide + .026 * mid + .025 * fleck + .13 * worn
        height = .12 * fleck - .22 * worn
    else:
        color_variation = .050 * wide + .04 * mid + .029 * fleck
        height = .18 * fleck + .11 * mid

    rgb = np.clip(np.array(color) + color_variation[:, :, None], .018, .96)
    color_map = nodes.new('ShaderNodeTexImage')
    color_map.image = texture(name + ' color', rgb)
    links.new(color_map.outputs['Color'], bsdf.inputs['Base Color'])

    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 1.2
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 1.2
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    normal_map = nodes.new('ShaderNodeTexImage')
    normal_map.image = texture(name + ' normal', normal * .5 + .5, normal=True)
    tangent = nodes.new('ShaderNodeNormalMap')
    links.new(normal_map.outputs['Color'], tangent.inputs['Color'])
    links.new(tangent.outputs['Normal'], bsdf.inputs['Normal'])
    return mat
