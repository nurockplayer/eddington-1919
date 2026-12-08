"""Bake the Act 5 rear-view audience from the pinned MakeHuman pack."""
import math
from pathlib import Path
import sys
import tomllib

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / "art/pipeline/blender"))
from build_person import create_rig, pose_person

TURN = Matrix.Rotation(math.pi, 4, "Z")
REGIONS = {"skin": 0.0, "hair": 0.25, "coat": 0.5, "collar": 0.75}


def linear_color(hex_code):
    srgb = [int(hex_code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return Vector(((channel + 0.055) / 1.055) ** 2.4 for channel in srgb)


def posed_mesh(obj):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
    mesh.transform(obj.matrix_world)
    return mesh


def cut_below(mesh, height):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                          dist=0.00001, plane_co=(0, 0, height), plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(mesh)
    bm.free()


def neck_section(mesh, z):
    points = []
    for edge in mesh.edges:
        a, b = (mesh.vertices[i].co for i in edge.vertices)
        if (a.z < z) != (b.z < z):
            points.append(a.lerp(b, (z - a.z) / (b.z - a.z)))
    bounds = [(min(p[axis] for p in points), max(p[axis] for p in points)) for axis in (0, 1)]
    return [(a + b) / 2 for a, b in bounds], [(b - a) / 2 for a, b in bounds]


def collar(body, neck):
    # The four sections make the stiff band and its folded upper edge.
    count = 24
    levels = [(neck - 0.018, 0.009), (neck + 0.010, 0.006),
              (neck + 0.014, 0.005), (neck + 0.014, 0.001)]
    vertices = []
    for z, gap in levels:
        (x, y), (rx, ry) = neck_section(body, z)
        for i in range(count):
            angle = math.tau * i / count
            vertices.append((x + (rx + gap) * math.cos(angle), y + (ry + gap) * math.sin(angle), z))
    faces = [(k * count + i, k * count + (i + 1) % count,
              (k + 1) * count + (i + 1) % count, (k + 1) * count + i)
             for k in range(len(levels) - 1) for i in range(count)]
    mesh = bpy.data.meshes.new("Stiff collar")
    mesh.from_pydata(vertices, [], faces)
    return mesh


def reduce_mesh(source, target, smooth):
    obj = bpy.data.objects.new(source.name, source.copy())
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.context.view_layer.update()
    if smooth:
        modifier = obj.modifiers.new("Smooth hair silhouette", "SUBSURF")
        modifier.levels = 1
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    triangles = sum(len(face.vertices) - 2 for face in obj.data.polygons)
    if triangles > target:
        modifier = obj.modifiers.new("Triangle budget", "DECIMATE")
        modifier.ratio = target / triangles
        modifier.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    return obj


def finish(obj, region, color, material, joint, beard):
    mesh = obj.data
    mesh.materials.clear()
    mesh.materials.append(material)
    for face in mesh.polygons:
        face.material_index = 0
        face.use_smooth = True
    if len(mesh.uv_layers):
        mesh.uv_layers[0].name = "Fabric"
    else:
        mesh.uv_layers.new(name="Fabric")
    mask_uv = mesh.uv_layers.new(name="Region")
    for corner in mask_uv.data:
        corner.uv = (REGIONS[region], 0.0)
    shades = mesh.color_attributes.new(name="Palette", type="FLOAT_COLOR", domain="POINT")
    mesh.color_attributes.active_color = shades
    whiskers = linear_color(beard) if beard else color
    for vertex, shade in zip(mesh.vertices, shades.data):
        tint = color
        if region == "skin" and beard:
            _, y, z = vertex.co - joint
            jaw = min(1.0, max(0.0, (-y - 0.030) / 0.013))
            below_lip = min(1.0, max(0.0, (0.005 - z) / 0.020))
            upper_neck = min(1.0, max(0.0, (z + 0.075) / 0.012))
            tint = color.lerp(whiskers, jaw * below_lip * upper_neck)
        shade.color = (*tint, 1.0)
    mesh.transform(TURN)


def bake_variant(common, variant, material):
    # Keep the previous variant's baked objects and remove just this source rig below.
    suit = variant["suit"]
    hair = variant.get("hair")
    assets = {"body": common["body"], "suit": (f"clothes/{suit}/{suit}.mhclo", "Clothes")}
    if hair:
        assets["hair"] = (f"hair/{hair}/{hair}.mhclo", "Hair")
    pose = {**common["pose"], "stoop_deg": variant["stoop_deg"], "head_deg": variant["head_deg"]}
    base, rig, parts, _ = create_rig({**variant, "assets": assets, "pose": pose})
    pose_person(rig, pose)
    bpy.ops.object.mode_set(mode="OBJECT")
    joint = rig.matrix_world @ rig.pose.bones["head"].head
    neck = joint.z - 0.062
    body = posed_mesh(parts["body"])
    coat = posed_mesh(parts["suit"])
    band = collar(body, neck)
    cut_below(body, neck - 0.025)

    sources = [(body, "skin", variant["skin_color"], 870, 430),
               (coat, "coat", "ffffff", 1390, 650),
               (band, "collar", "9a968a", 144, 72)]
    if hair:
        hair_mesh = posed_mesh(parts["hair"])
        if variant["name"] == "upswept":
            # Shorten the long tail against the back of the head into a gathered roll.
            for vertex in hair_mesh.vertices:
                if vertex.co.y > joint.y + 0.055 and vertex.co.z < joint.z + 0.065:
                    vertex.co.z = joint.z + 0.065 + (vertex.co.z - joint.z - 0.065) * 0.24
                    vertex.co.y = joint.y + 0.055 + (vertex.co.y - joint.y - 0.055) * 0.52
        sources.append((hair_mesh, "hair", variant["hair_color"], 1050, 223))
    skull = [v.co for v in body.vertices]
    top = max(v.co.z for mesh, region, *_ in sources if region in ("skin", "hair") for v in mesh.vertices)
    chin = min((point for point in skull if abs(point.x) < 0.035
                and point.y < joint.y - 0.051 and point.z > joint.z - 0.083), key=lambda point: point.z)
    rim_vertices = [v.co for mesh, region, *_ in sources if region in ("skin", "hair") for v in mesh.vertices]
    rim = max((p for p in rim_vertices if joint.z + 0.04 < p.z < joint.z + 0.096), key=lambda p: p.x)
    markers = {"Crown": Vector((0, joint.y, top)), "Chin": chin.copy(), "Rim": rim.copy()}
    for obj in dict.fromkeys([*rig.children_recursive, base, rig]):
        bpy.data.objects.remove(obj, do_unlink=True)

    for tier_index, tier in enumerate(("near", "far")):
        baked = []
        for source, region, color, near, far in sources:
            obj = reduce_mesh(source, (near, far)[tier_index], region == "hair" and tier == "near")
            finish(obj, region, linear_color(color), material, joint, variant.get("beard"))
            baked.append(obj)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in baked:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = baked[0]
        bpy.ops.object.join()
        result = baked[0]
        result.name = f"{tier}_{variant['name']}"
        result.data.name = result.name
        for name, location in markers.items():
            marker = bpy.data.objects.new(name, None)
            bpy.context.collection.objects.link(marker)
            marker.parent = result
            marker.location = TURN @ location
            marker.name = f"{result.name}_{name}"
        triangles = sum(len(face.vertices) - 2 for face in result.data.polygons)
        print(f"{result.name}: {triangles} triangles, crown {top:.3f} m, chin {chin.z:.3f} m")


def main():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    spec = tomllib.loads((ROOT / "art/people/people.toml").read_text())["audience"]
    material = bpy.data.materials.new("Audience vertex palette")
    material.use_fake_user = True
    material.diffuse_color = (1, 1, 1, 1)
    for variant in spec["variants"]:
        bake_variant(spec, variant, material)
    bpy.ops.export_scene.gltf(filepath=str(HERE / "seated_audience.glb"), export_format="GLB",
                              export_animations=False, export_skins=False, export_morph=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False)


if __name__ == "__main__":
    main()
