"""PBR materials using local CC0 scan derivatives."""

from pathlib import Path

import bpy

SCANS = Path(__file__).resolve().parent / 'scans'


def material(name, color, metal, rough, *, albedo=None, roughness=None, normal=None, coat=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*color, 1)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = (*color, 1)
    bsdf.inputs['Metallic'].default_value = metal
    bsdf.inputs['Roughness'].default_value = rough
    bsdf.inputs['Coat Weight'].default_value = coat
    bsdf.inputs['Coat Roughness'].default_value = .26

    def scan(file, data=False):
        image = nodes.new('ShaderNodeTexImage')
        image.image = (bpy.data.images.load(str(SCANS / (file + '.jpg')), check_existing=True)
                       if isinstance(file, str) else file)
        if data:
            image.image.colorspace_settings.name = 'Non-Color'
        return image.outputs['Color']

    if albedo:
        links.new(scan(albedo), bsdf.inputs['Base Color'])
    if roughness:
        links.new(scan(roughness, True), bsdf.inputs['Roughness'])
    if normal:
        tangent = nodes.new('ShaderNodeNormalMap')
        tangent.inputs['Strength'].default_value = .22
        links.new(scan(normal, True), tangent.inputs['Color'])
        links.new(tangent.outputs['Normal'], bsdf.inputs['Normal'])
    return mat
