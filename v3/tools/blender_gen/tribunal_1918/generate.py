"""Build the tribunal meshes and sound effects with Blender in background mode."""
import math
from pathlib import Path
import random
import sys
import wave
from array import array

import bpy

SOURCE, OUTPUT = map(Path, sys.argv[sys.argv.index("--") + 1:])
OUTPUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, roughness, metallic=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return mat


def scan(name, files, tint, relief):
    mat = material(name, (0.2, 0.15, 0.1), 0.6)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    diffuse, normal, rough = (nodes.new("ShaderNodeTexImage") for _ in files)
    for node, filename in zip((diffuse, normal, rough), files):
        node.image = bpy.data.images.load(str(SOURCE / filename))
    normal.image.colorspace_settings.name = "Non-Color"
    rough.image.colorspace_settings.name = "Non-Color"
    # Multiplication by the constant is exported as the glTF base-color factor.
    dyed = nodes.new("ShaderNodeMix")
    dyed.data_type = "RGBA"
    dyed.blend_type = "MULTIPLY"
    dyed.inputs[0].default_value = 1.0
    color_a = next(socket for socket in dyed.inputs if socket.identifier == "A_Color")
    color_b = next(socket for socket in dyed.inputs if socket.identifier == "B_Color")
    color_b.default_value = (*tint, 1.0)
    links.new(diffuse.outputs["Color"], color_a)
    color_out = next(socket for socket in dyed.outputs if socket.type == "RGBA")
    links.new(color_out, shader.inputs["Base Color"])
    bump = nodes.new("ShaderNodeNormalMap")
    bump.inputs["Strength"].default_value = relief
    links.new(normal.outputs["Color"], bump.inputs["Color"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    links.new(rough.outputs["Color"], shader.inputs["Roughness"])
    return mat


def polyhaven(asset):
    return [f"{asset}_{channel}_1k.jpg" for channel in ("diff", "nor_gl", "rough")]


oak = scan("Dark stained oak", polyhaven("oak_veneer_01"), (0.22, 0.16, 0.115), 0.29)
leather = scan("Brown calfskin", [f"Leather038_1K-JPG_{c}.jpg"
               for c in ("Color", "NormalGL", "Roughness")], (0.22, 0.18, 0.15), 0.35)
linen = scan("Olive dyed linen", polyhaven("rough_linen"), (0.52, 0.48, 0.28), 0.30)
brass = material("Lacquered brass", (0.46, 0.33, 0.16), 0.32, 0.82)
silver = material("Nib steel", (0.43, 0.49, 0.52), 0.30, 0.85)
ebonized = material("Ebonite", (0.024, 0.019, 0.015), 0.30)
enamel = material("Green enamel", (0.035, 0.13, 0.081), 0.27, 0.34)
porcelain = material("Ivory porcelain", (0.78, 0.70, 0.50), 0.45)
crimson = material("Carmine ink", (0.23, 0.015, 0.028), 0.73)
rubber = material("Stamp rubber", (0.083, 0.021, 0.025), 0.82)
paper = material("Cloth lining", (0.43, 0.35, 0.23), 0.92)
plaster = material("Warm grey lime plaster", (0.30, 0.28, 0.23), 0.86)


def box(name, at, size, mat, bevel, angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.z = angle
    obj.data.materials.append(mat)
    edge = obj.modifiers.new("Rounded edges", "BEVEL")
    edge.width, edge.segments = bevel, 4
    edge.harden_normals = True
    bpy.ops.object.modifier_apply(modifier=edge.name)
    for face in obj.data.polygons:
        face.use_smooth = True
    normals = obj.modifiers.new("Planar faces", "WEIGHTED_NORMAL")
    bpy.ops.object.modifier_apply(modifier=normals.name)
    return obj


def turned(name, at, profile, mat, sides=96, capped=True):
    vertices = [(radius * math.cos(math.tau * j / sides),
                 radius * math.sin(math.tau * j / sides), height)
                for height, radius in profile for j in range(sides)]
    faces = [(ring*sides+j, ring*sides+(j+1)%sides, (ring+1)*sides+(j+1)%sides,
              (ring+1)*sides+j) for ring in range(len(profile)-1) for j in range(sides)]
    if capped:
        faces += [tuple(reversed(range(sides))),
                  tuple(range(len(vertices)-sides, len(vertices)))]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = at
    mesh.materials.append(mat)
    for face in mesh.polygons:
        face.use_smooth = len(face.vertices) == 4
    return obj


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
    bpy.ops.object.join()
    bpy.context.object.name = name
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / f"{name}.glb"), export_format="GLB")
    bpy.ops.object.delete()


box("Solid oak top", (0, 0, .728), (1.88, 1.12, .064), oak, .012)
box("Moulded lip", (0, 0, .688), (1.83, 1.075, .028), oak, .009)
box("Blotter backing", (0, -.254, .765), (.70, .50, .010), oak, .004)
box("Calfskin writing surface", (0, -.254, .772), (.684, .484, .008), leather, .003)
for x in (-.746, .746):
    for y in (-.394, .394):
        box("Panelled square leg", (x, y, .337), (.151, .151, .674), oak, .012)
        box("Leg capital", (x, y, .630), (.182, .180, .112), oak, .006)
        box("Leg shoe", (x, y, .042), (.174, .174, .071), oak, .008)
    box("Side apron", (x, 0, .586), (.115, .76, .17), oak, .009)
for y in (-.414, .414):
    box("Long apron", (0, y, .597), (1.452, .074, .153), oak, .007)
for x in (-.50, 0, .50):
    box("Drawer face", (x, -.467, .596), (.48, .031, .12), oak, .006)
    pull = turned("Drawer pull", (x, -.485, .596),
                  [(0, .024), (.004, .024), (.009, .013), (.018, .020), (.024, .017)], brass)
    pull.rotation_euler.x = math.pi / 2
export("desk")

box("Pad case", (0, 0, .010), (.146, .092, .020), ebonized, .005)
box("Crimson felt inking surface", (0, 0, .021), (.132, .079, .010), crimson, .004)
box("Hinged maker's plate", (0, .079, .009), (.146, .062, .010), brass, .003)
export("ink_pad")

box("Brass stamp shoe", (0, 0, .015), (.138, .057, .019), brass, .003)
box("Carved rubber base", (0, 0, .004), (.128, .050, .008), rubber, .002)
turned("Turned stamp handle", (0, 0, .023),
       [(0, .024), (.004, .025), (.008, .022), (.014, .016), (.031, .012),
        (.051, .014), (.064, .022), (.076, .026), (.084, .025), (.091, .018),
        (.093, .008)], brass)
export("official_stamp")

box("Folder back board", (0, 0, .003), (.271, .303, .006), linen, .0025)
box("Wrapped linen spine", (-.132, 0, .007), (.012, .300, .014), linen, .004)
box("Loose endsheet", (.005, -.002, .005), (.255, .284, .006), paper, .001)
export("folder_base")

box("Linen cover", (.1355, 0, .002), (.271, .303, .004), linen, .0018)
box("Folded inner hem", (.259, 0, .002), (.022, .300, .0055), linen, .002)
for side in (-1, 1):
    box("Corner flap", (.146, side * .127, .001), (.218, .042, .004), linen, .0015)
export("folder_cover")

turned("Pocket watch case", (0, 0, 0),
       [(0, .028), (.004, .033), (.008, .034), (.013, .033),
        (.016, .030), (.018, .028), (.018, .026)], brass)
turned("Porcelain dial", (0, 0, .014), [(0, .027), (.003, .027)], porcelain)
for tick in range(60):
    angle = math.tau * tick / 60
    r = .023
    size = (.0041, .0009, .0005) if tick % 5 == 0 else (.002, .00035, .0005)
    box("Dial graduation", (r * math.cos(angle), r * math.sin(angle), .0174),
        size, ebonized, .00012, angle)
for angle, length in ((1.17, .021), (2.65, .015)):
    box("Blued hand", (length/2*math.cos(angle), length/2*math.sin(angle), .018),
        (length, .0015, .00065), ebonized, .00024, angle)
turned("Hand pin", (0, 0, .017), [(0, .002), (.002, .0018)], brass)
crown = turned("Winding crown", (0, .033, .009),
               [(0, .003), (.004, .005), (.008, .006), (.011, .005)], brass, 48)
crown.rotation_euler.x = -math.pi / 2
export("watch")

box("Inkwell glass", (0, 0, .019), (.074, .061, .038), ebonized, .012)
turned("Inkwell neck", (0, 0, .036), [(0, .016), (.006, .016), (.009, .013)], brass)
box("Brass pen rest", (0, -.024, .034), (.054, .009, .008), brass, .003)
for name, start, profile, mat in (
    ("Pen barrel", -.074, [(0, .003), (.010, .005), (.096, .005), (.105, .004)], ebonized),
    ("Pen collar", .030, [(0, .004), (.005, .005), (.013, .004)], brass),
    ("Fountain nib", .043, [(0, .0037), (.008, .0026), (.023, .0003)], silver),
):
    shaft = turned(name, (start, -.024, .042), profile, mat, 48)
    shaft.rotation_euler.y = math.pi / 2
export("pen_and_inkwell")

turned("Lamp foot", (0, 0, 0), [(0, .083), (.005, .085), (.009, .084), (.018, .071),
       (.023, .043), (.024, .021)], brass)
turned("Lamp stem", (0, 0, .024), [(0, .021), (.009, .022), (.016, .016),
       (.026, .010), (.261, .009), (.274, .018), (.299, .018)], brass)
turned("Enamel dome", (0, 0, .259), [(0, .122), (.004, .123), (.011, .119),
       (.036, .107), (.062, .082), (.081, .052), (.089, .021), (.086, .019),
       (.078, .050), (.058, .079), (.033, .104), (.009, .116), (0, .119), (0, .122)],
       enamel, capped=False)
turned("Porcelain lamp holder", (0, 0, .279), [(0, .013), (.029, .013)], porcelain)
export("lamp")

for name, at, size in (
    ("Floor", (0, .2, -.035), (6, 7, .07)),
    ("Left plaster wall", (-1.91, 2.68, 1.6), (2.22, .27, 3.2)),
    ("Right plaster wall", (2.22, 2.68, 1.6), (1.56, .27, 3.2)),
    ("Below sill", (.35, 2.68, .5), (2.30, .27, 1.0)),
    ("Above lintel", (.35, 2.68, 2.91), (2.30, .27, .58)),
    ("Side wall", (-2.78, .1, 1.6), (.18, 5.3, 3.2)),
):
    box(name, at, size, plaster, .014)
box("Broad sill", (.35, 2.533, 1.012), (2.46, .325, .074), oak, .012)
box("Lintel moulding", (.35, 2.54, 2.633), (2.45, .212, .101), oak, .012)
for x in (-.81, -.425, .35, 1.125, 1.51):
    width = .075 if x in (-.81, .35, 1.51) else .031
    box("Sash uprights", (x, 2.565, 1.82), (width, .105, 1.64), oak, .006)
for z in (1.555, 2.097):
    box("Sash meeting rail", (.35, 2.544, z), (2.30, .09, .062), oak, .005)
box("Wainscot", (0, 2.51, .411), (5.74, .077, .823), oak, .009)
box("Chair rail", (0, 2.46, .839), (5.74, .101, .052), oak, .008)
for i in range(-4, 5):
    box("Wainscot panel", (i * .621, 2.458, .43), (.546, .038, .612), oak, .012)
export("room")


def audio(name, duration, sample):
    rate = 22050
    frames = array("h", (round(32767 * sample(i / rate)) for i in range(round(duration * rate))))
    with wave.open(str(OUTPUT / f"{name}.wav"), "wb") as wav:
        wav.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        wav.writeframes(frames.tobytes())


rng = random.Random(1918)
audio("stamp_thud", .21, lambda t: (1-math.exp(-1500*t)) * math.exp(-34*t) *
      (.61*math.sin(math.tau*(108*t-122*t*t)) + .19*rng.uniform(-1, 1)))


def bells(t):
    sound = 0
    for start, pitch in ((0, 186), (.73, 166), (1.47, 186), (2.28, 148)):
        age = t - start
        if age >= 0:
            for ratio, gain, decay in ((.5, .045, 1.7), (1, .12, 2.2), (1.19, .066, 3.6),
                                       (1.51, .049, 4.9), (2, .073, 3.8), (2.45, .032, 8.1)):
                sound += gain * (1-math.exp(-100*age)) * math.exp(-decay*age) * math.sin(
                    math.tau * pitch * ratio * age)
    return sound


audio("church_bells", 5, bells)
