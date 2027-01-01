"""Blender 5.3 background builder for the original optical workbench."""
from math import cos, pi, sin, tau
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

OUTPUT = Path(__file__).resolve().parents[1] / "assets"
OUTPUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

WOOD, BRASS, BAIZE, PAPER, LEATHER, WAX, COPPER, BLACK = range(8)
PALETTE = np.array([
    (.26, .096, .047), (.79, .57, .29), (.065, .24, .175), (.88, .77, .58),
    (.18, .078, .055), (.45, .044, .081), (.68, .34, .19), (.105, .12, .121),
], dtype=np.float32)
ROUGHNESS = (.37, .29, .87, .82, .64, .41, .31, .37)
METALLIC = (0, .90, 0, 0, 0, 0, .86, .58)


def bake_atlases():
    """Rasterize continuous, tileable material signals to shared 2K maps."""
    rows, cols = 1024, 512
    y, x = np.mgrid[0:rows, 0:cols].astype(np.float32)
    x *= tau / cols
    y *= tau / rows
    rng = np.random.default_rng(1919)
    maps = {key: np.ones((2048, 2048, 4), np.float32)
            for key in ("Albedo", "Normal", "Roughness", "Metallic", "AO")}
    for tile, base in enumerate(PALETTE):
        noise = rng.random((rows, cols), dtype=np.float32) - .5
        slow = np.sin(3*x + np.sin(2*y)) * np.cos(4*y - x)
        if tile == WOOD:
            relief = (.45*np.sin(31*y + 3*np.sin(2*x) + .8*np.sin(7*x))
                      + .30*np.sin(67*y + 2*np.sin(3*x)) + .13*slow)
        elif tile in (BRASS, COPPER, BLACK):
            relief = .2*np.sin(132*y + 4*np.sin(x)) + .43*slow + .18*np.sin(13*x - 9*y)
        elif tile == BAIZE:
            relief = .52*np.cos(122*x)*np.cos(177*y) + .12*slow
        elif tile == PAPER:
            relief = .18*np.sin(97*y)*np.cos(101*x) + .38*slow
        elif tile == LEATHER:
            relief = .42*np.cos(43*x + 2*np.sin(19*y))*np.sin(61*y + np.sin(7*x)) + .15*slow
        else:
            relief = .55*slow + .25*np.cos(17*x - 21*y)
        relief += noise * .16
        # Quantize the bake at the signal level for clean PNG compression.
        modulation = np.round((1 + relief * (.47 if tile == WOOD else .26)) * 64) / 64
        dy, dx = np.gradient(relief)
        normals = np.stack((-dx*.32, -dy*.32, np.ones_like(relief)), axis=-1)
        normals /= np.linalg.norm(normals, axis=-1, keepdims=True)
        r = slice((tile // 4) * rows, (tile // 4 + 1) * rows)
        c = slice((tile % 4) * cols, (tile % 4 + 1) * cols)
        maps["Albedo"][r, c, :3] = np.clip(modulation[..., None] * base, 0, 1)
        maps["Normal"][r, c, :3] = np.round((normals * .5 + .5) * 95) / 95
        maps["Roughness"][r, c, :3] = (ROUGHNESS[tile] + np.round(relief*9)/95)[..., None]
        maps["Metallic"][r, c, :3] = METALLIC[tile]
        maps["AO"][r, c, :3] = (.955 + np.round(relief*9)/98)[..., None]

    images = {}
    for key, pixels in maps.items():
        image = bpy.data.images.new("Optical Craft " + key, 2048, 2048, alpha=False)
        image.colorspace_settings.name = "sRGB" if key == "Albedo" else "Non-Color"
        image.pixels.foreach_set(pixels.ravel())
        image.pack()
        images[key] = image
    return images


def alloy(images):
    material = bpy.data.materials.new("Optical Craft · 2K PBR")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    textures = {}
    for key, image in images.items():
        node = nodes.new("ShaderNodeTexImage")
        node.image = image
        textures[key] = node.outputs["Color"]
    for key, socket in (("Albedo", "Base Color"), ("Roughness", "Roughness"), ("Metallic", "Metallic")):
        links.new(textures[key], bsdf.inputs[socket])
    normal = nodes.new("ShaderNodeNormalMap")
    links.new(textures["Normal"], normal.inputs["Color"])
    links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
    gltf = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    gltf.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    occlusion = nodes.new("ShaderNodeGroup")
    occlusion.node_tree = gltf
    links.new(textures["AO"], occlusion.inputs["Occlusion"])
    return material


def plain(name, color, metal=0, roughness=.48, glow=0):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    bsdf = result.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Emission Color"].default_value = (*color, 1)
    bsdf.inputs["Emission Strength"].default_value = glow
    return result


ATLAS = alloy(bake_atlases())
INK = plain("Iron gall ink", (.049, .025, .018))
GOLD = plain("Incised gilt lettering", (.75, .47, .19), .42)
IVORY = plain("Ivory enamel lettering", (.79, .67, .38))
GASKET = plain("Oxidized recess", (.022, .028, .023), .31)
LAMP = plain("Frosted tungsten bulb", (1, .62, .25), roughness=.25, glow=3)
GLASS = plain("Blue black optical glass", (.013, .051, .078), .41, .16)


def part(name, at, parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = at
    return obj


def finish(obj, material):
    if not isinstance(material, int):
        obj.data.materials.append(material)
        return obj
    obj.data.materials.append(ATLAS)
    mesh = obj.data
    uv = mesh.uv_layers.active
    if uv is None:
        uv = mesh.uv_layers.new()
        bounds = [max(abs(v.co[i]) for v in mesh.vertices) or 1 for i in range(3)]
        for poly in mesh.polygons:
            axes = sorted(range(3), key=lambda i: abs(poly.normal[i]))[:2]
            for loop in poly.loop_indices:
                vertex = mesh.vertices[mesh.loops[loop].vertex_index].co
                uv.data[loop].uv = tuple(.5 + .5*vertex[i]/bounds[i] for i in axes)
    for loop in uv.data:
        u, v = loop.uv
        loop.uv = ((material % 4 + .012 + u*.976)/4, (material // 4 + .012 + v*.976)/2)
    return obj


def mesh(name, parent, at, points, faces):
    data = bpy.data.meshes.new(name)
    data.from_pydata(points, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = at
    return obj


def bevel(obj, width, segments=3):
    edge = obj.modifiers.new("Machined edges", "BEVEL")
    edge.width = width
    edge.segments = segments
    edge.harden_normals = True
    normals = obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    normals.keep_sharp = True


def block(name, parent, at, dims, mat, radius=.005):
    a, b, c = (size/2 for size in dims)
    obj = mesh(name, parent, at,
               [(-a,-b,-c), (a,-b,-c), (a,b,-c), (-a,b,-c),
                (-a,-b,c), (a,-b,c), (a,b,c), (-a,b,c)],
               [(3,2,1,0), (0,1,5,4), (1,2,6,5), (2,3,7,6), (3,0,4,7), (4,5,6,7)])
    finish(obj, mat)
    if radius:
        bevel(obj, radius)
    return obj


def lathe(name, parent, at, profile, mat, sides=96, flutes=0):
    points = []
    for z, r in profile:
        for side in range(sides):
            angle = tau*side/sides
            rr = r
            if flutes:
                rr += .0025*cos(flutes*angle + z*52)*cos(z*30)
            points.append((rr*cos(angle), rr*sin(angle), z))
    faces = []
    for row in range(len(profile)-1):
        for j in range(sides):
            a = row*sides + j
            b = row*sides + (j+1) % sides
            faces.append((a, b, b+sides, a+sides))
    obj = mesh(name, parent, at, points, faces)
    uv = obj.data.uv_layers.new()
    for poly in obj.data.polygons:
        poly.use_smooth = True
        row, side = divmod(poly.index, sides)
        for loop, (j, k) in zip(poly.loop_indices, ((0,0),(1,0),(1,1),(0,1))):
            uv.data[loop].uv = ((side+j)/sides, (row+k)/(len(profile)-1))
    return finish(obj, mat)


def ring(name, parent, at, outer, inner, height, mat, sides=96, flutes=0):
    edge = min((outer-inner)*.25, height*.24)
    h = height/2
    profile = [(-h, inner+edge), (-h, outer-edge), (-h+edge, outer),
               (h-edge, outer), (h, outer-edge), (h, inner+edge),
               (h-edge, inner), (-h+edge, inner), (-h, inner+edge)]
    return lathe(name, parent, at, profile, mat, sides, flutes)


def disk(name, parent, at, radius, height, mat, sides=96):
    return ring(name, parent, at, radius, .0001, height, mat, sides)


def tube(name, parent, coords, radius, mat, sides=10):
    points = []
    for i, coordinate in enumerate(coords):
        tangent = (Vector(coords[min(i+1, len(coords)-1)]) - Vector(coords[max(i-1, 0)])).normalized()
        horiz = tangent.cross(Vector((0, 0, 1)))
        if horiz.length_squared < .001:
            horiz = tangent.cross(Vector((0, 1, 0)))
        horiz.normalize()
        vert = tangent.cross(horiz)
        for j in range(sides):
            angle = tau*j/sides
            points.append(Vector(coordinate) + radius*(cos(angle)*horiz + sin(angle)*vert))
    faces = []
    for i in range(len(coords)-1):
        for j in range(sides):
            a = i*sides + j
            b = i*sides + (j+1) % sides
            faces.append((a, b, b+sides, a+sides))
    obj = mesh(name, parent, (0,0,0), points, faces)
    uv = obj.data.uv_layers.new()
    for poly in obj.data.polygons:
        poly.use_smooth = True
        row, side = divmod(poly.index, sides)
        for loop, (j, k) in zip(poly.loop_indices, ((0,0),(1,0),(1,1),(0,1))):
            uv.data[loop].uv = ((side+j)/sides, (row+k)/(len(coords)-1))
    return finish(obj, mat)


def engraving(parent, text, at, size, material=GOLD, angle=0, front=False):
    curve = bpy.data.curves.new(text, "FONT")
    curve.body = text
    curve.size = size
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.space_character = 1.14
    curve.resolution_u = 5
    obj = bpy.data.objects.new(text, curve)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = at
    obj.rotation_euler = (pi/2 if front else 0, 0, angle)
    curve.materials.append(material)
    return obj


def screw(parent, x, y, z, size=.015):
    disk("Slotted screw", parent, (x, y, z), size, size*.55, BRASS, 24)
    slot = block("Recessed slot", parent, (x, y, z+size*.28),
                 (size*1.38, size*.19, .0009), GASKET, 0)
    slot.rotation_euler.z = (x+y)*11


def graduations(parent, name, radius, z, count, angle=tau, start=0, pitch=5):
    points, faces = [], []
    for i in range(count):
        a = start + i*angle/count
        long = i % pitch == 0
        r0 = radius - (.025 if long else .012)
        halfwidth = (.0019 if long else .0009) / radius
        points.extend((r*cos(theta), r*sin(theta), z)
                      for r, theta in ((r0,a-halfwidth),(radius,a-halfwidth),
                                       (radius,a+halfwidth),(r0,a+halfwidth)))
        k = len(points)-4
        faces.append((k,k+1,k+2,k+3))
    finish(mesh(name, parent, (0,0,0), points, faces), IVORY)


def plaque(parent, center, width, title, detail=""):
    x, y, z = center
    block("Blackened identity plate", parent, (x,y,z), (width,.068,.008), BLACK, .004)
    for side in (-1,1):
        screw(parent, x+side*(width/2-.017), y, z+.006, .006)
    engraving(parent, title, (x,y+.009,z+.0043), .024)
    if detail:
        engraving(parent, detail, (x,y-.016,z+.0043), .011, IVORY)


def desk():
    root = part("Bench", (0,0,0))
    block("Mahogany worktop", root, (0,0,-.101), (3.9,2.56,.20), WOOD, .072)
    block("Carved front apron", root, (0,-1.19,-.21), (3.76,.21,.26), WOOD, .049)
    block("Lambstongue lower molding", root, (0,-1.263,-.293), (3.71,.081,.055), WOOD, .020)
    block("Black inlay border", root, (0,0,-.008), (3.63,2.30,.026), BLACK, .010)
    block("Green baize inset", root, (0,0,.002), (3.55,2.22,.022), BAIZE, .009)
    for x in (-1.70,1.70):
        for y in (-1.03,1.03):
            block("Turned mahogany leg", root, (x,y,-.57), (.25,.25,.79), WOOD, .046)
            lathe("Carved leg turning", root, (x,y,-.54),
                  [(-.32,.081),(-.29,.092),(-.21,.060),(-.14,.068),
                   (-.11,.086),(-.08,.065),(.04,.074),(.09,.092),(.17,.100)], WOOD)
            plate = block("Cast brass corner bracket", root, (x*1.09,y*1.12,.011), (.19,.18,.024), BRASS, .015)
            plate.rotation_euler.z = (x*y)*.14
            screw(root, x*1.09, y*1.12, .030, .017)
            curl = [(x+.13*sin(tau*i/80), -1.304, -.22+.053*cos(tau*i/80)) for i in range(81)]
            tube("Carved apron oval", root, curl, .005, BRASS)
    block("Front registrar plate", root, (0,-1.303,-.212), (.59,.022,.095), BLACK, .008)
    engraving(root, "E D D I N G T O N   /   1 9 1 9", (0,-1.315,-.211), .04, front=True)
    for x in (-.253,.253):
        fastener = disk("Registrar rivet", root, (x,-1.318,-.21), .011, .012, BRASS, 32)
        fastener.rotation_euler.x = pi/2

    lamp = part("Lamp", (1.39,.81,.016), root)
    lathe("Lamp weighted brass foot", lamp, (0,0,0),
          [(0,.228),(.009,.241),(.026,.235),(.041,.205),(.058,.186),
           (.078,.136),(.081,.065),(.104,.054),(.121,.042)], BRASS, 144)
    ring("Lamp base dark gasket", lamp, (0,0,.006), .24,.219,.018, BLACK)
    coords = [(-.49*t*t, -.34*t*t, .10 + .78*sin(t*pi*.69))
              for t in (i/120 for i in range(121))]
    tube("Swept brass gooseneck", lamp, coords, .023, BRASS, 24)
    tube("Lamp silk braided cable", lamp,
         [(t*.25,t*.61,.018 + .014*sin(t*pi)) for t in (i/64 for i in range(65))], .009, LEATHER)
    x, y, z = coords[-1]
    shade = part("Bell shade", (x,y,z-.089), lamp)
    lathe("Spun brass bell", shade, (0,0,0),
          [(0,.238),(.012,.242),(.029,.225),(.085,.158),(.119,.094),
           (.148,.048),(.159,.036),(.14,.030),(.08,.085),(.018,.211),(0,.238)], BRASS, 144)
    ring("Rolled shade lip", shade, (0,0,.007), .245,.222,.017, BRASS, 144)
    disk("Frosted lamp diffuser", shade, (0,0,.029), .182,.012, LAMP, 96)
    part("LampEmitter", (0,0,-.031), shade)
    return root


def letter(group):
    root = part("Letter", (-1.05,-.60,.018), group)
    block("Envelope", root, (0,0,.009), (.66,.43,.026), PAPER, .013)
    flap = mesh("Folded envelope flap", root, (0,0,.025),
                [(-.32,.20,0),(0,-.104,.006),(.32,.20,0)], [(0,1,2)])
    finish(flap, PAPER)
    tube("Pressed fold", root, [(-.31,.195,.027),(0,-.102,.032),(.31,.195,.027)], .0025, LEATHER)
    engraving(root, "B E R L I N   /   1 9 1 5", (0,-.138,.025), .027, INK)
    engraving(root, "LIGHT AT THE SOLAR LIMB", (0,-.177,.025), .016, INK)
    wax = part("Seal", (0,-.034,.027), root)
    for i in range(7):
        start = tau*i/7
        end = tau*(i+1)/7
        middle = (start+end)/2
        cx, cy = .033*cos(middle), .033*sin(middle)
        arc = []
        for n in range(16):
            a = start + (end-start)*n/15
            r = .079 + .005*sin(13*a) + .003*cos(19*a)
            arc.append((r*cos(a)-cx, r*sin(a)-cy))
        outline = [(-cx,-cy), *arc]
        length = len(outline)
        vertices = [(x,y,z) for z in (0,.012) for x,y in outline]
        faces = [tuple(reversed(range(length))), tuple(range(length, length*2))]
        faces += [(j,(j+1)%length,(j+1)%length+length,j+length) for j in range(length)]
        shard = finish(mesh("Shard%d" % i, wax, (cx,cy,0), vertices, faces), WAX)
        bevel(shard, .0005)
    stamp = part("Stamp", (0,0,.012), wax)
    ring("Stamped wax rim", stamp, (0,0,0), .058,.051,.004, WAX)
    for i in range(3):
        ellipse = [(cos(tau*k/72)*.037, sin(tau*k/72)*.014) for k in range(73)]
        a = i*pi/3
        tube("Embossed optical rosette", stamp,
             [(x*cos(a)-y*sin(a),x*sin(a)+y*cos(a),.002) for x,y in ellipse], .0024, WAX)
    disk("Rosette center", stamp, (0,0,.003), .006,.004, WAX, 24)
    blade = part("Opener", (.39,-.148,.071), root)
    grip = lathe("Fluted opener handle", blade, (0,0,0),
                 [(-.05,.009),(-.042,.020),(-.025,.026),(.084,.024),
                  (.104,.031),(.12,.018),(.127,.013)], BRASS, 96, 24)
    grip.rotation_euler.y = pi/2
    for z in (-.023,.063,.102):
        collar = ring("Opener chased ferrule", blade, (z,0,0), .027,.022,.013, BLACK)
        collar.rotation_euler.y = pi/2
    blade_mesh = finish(mesh("Forged bevel blade", blade, (.111,0,0),
                             [(0,-.018,0),(0,.018,0),(.10,.033,0),(.24,.008,0),(.27,0,0),
                              (.1,0,.011),(.008,0,.014),(.1,0,-.006)],
                             [(0,6,5,2,1),(0,5,4,3),(2,5,4),(0,7,1),(1,7,4,2),(4,7,0,3)]), BRASS)
    bevel(blade_mesh, .001)
    opened = part("LetterReveal", (0,-.19,.065), root)
    block("Unfolded rag paper", opened, (0,.244,.006), (.72,.49,.014), PAPER, .008)
    for i in range(2):
        block("Paper crease", opened, (0,.17+i*.155,.014), (.68,.0014,.0006), LEATHER, 0)
    engraving(opened, "BERLIN   ·   NOVEMBER 1915", (0,.433,.014), .031, INK)
    engraving(opened, "A RAY SKIRTING THE SUN", (0,.358,.014), .031, INK)
    engraving(opened, "1.75″", (0,.277,.014), .089, INK)
    engraving(opened, "A DEFLECTION TO BE MEASURED", (0,.193,.014), .025, INK)
    engraving(opened, "Interpretive transcription", (0,.080,.014), .019, INK)
    return root


def loupe(group):
    root = part("Loupe", (-.95,.48,.017), group)
    disk("Ebonized mounting plinth", root, (0,0,.038), .323,.076, WOOD)
    ring("Brass plate mount", root, (0,0,.081), .301,.245,.018, BRASS, 128)
    disk("Photographic glass substrate", root, (0,0,.090), .247,.019, GLASS)
    above = part("OpticalPlate", (0,0,.103), root)
    for i in range(3):
        a = tau*i/3 + pi/2
        x,y = .272*cos(a), .272*sin(a)
        lathe("Turned support", root, (x,y,.089),
              [(0,.028),(.012,.029),(.025,.018),(.165,.015),(.182,.026),(.203,.025)], BRASS)
        tube("Lens carriage spider", root, [(x,y,.267), (x*.91,y*.91,.288), (x*.78,y*.78,.296)], .020, BRASS)
        screw(root, x*1.025,y*1.025,.095,.010)
    ring("Stepped optical barrel", root, (0,0,.286), .222,.193,.064, BRASS, 144)
    ring("Threaded black lens seat", root, (0,0,.320), .214,.185,.028, BLACK, 144)
    collar = part("FocusCollar", (0,0,.339), root)
    ring("Diamond knurled focus collar", collar, (0,0,0), .238,.201,.058, BRASS, 288, 96)
    ring("Upper collar rolled edge", collar, (0,0,.024), .237,.212,.013, BRASS, 144)
    ring("Lower collar rolled edge", collar, (0,0,-.025), .237,.219,.012, BRASS, 144)
    graduations(collar, "Micrometer division marks", .233,.030,96)
    for i in range(12):
        a = tau*i/12
        engraving(collar, str(i*5), (.206*cos(a),.206*sin(a),.030), .011, IVORY, a-pi/2)
    part("Lens", (0,0,.317), root)
    plaque(root, (0,-.324,.018), .43, "MICROMETER LOUPE", "HYADES  ·  GLASS POSITIVE")
    return root


def metronome(group):
    root = part("Metronome", (.21,.58,.015), group)
    block("Metronome stepped base", root, (0,0,.036), (.48,.39,.072), WOOD, .026)
    block("Metronome gilt foot", root, (0,0,.066), (.462,.365,.018), BRASS, .009)
    shell = mesh("Tapered mahogany case", root, (0,0,0),
                 [(-.22,-.168,.071),(.22,-.168,.071),(.22,.165,.071),(-.22,.165,.071),
                  (-.064,-.104,.653),(.064,-.104,.653),(.064,.077,.653),(-.064,.077,.653)],
                 [(3,2,1,0),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)])
    finish(shell, WOOD)
    bevel(shell, .020, 5)
    plate = mesh("Recessed graduated tempo plate", root, (0,0,0),
                 [(-.152,-.173,.099),(.152,-.173,.099),(.049,-.111,.623),(-.049,-.111,.623)],
                 [(0,1,2,3)])
    finish(plate, BLACK)
    for side in (-1,1):
        tube("Gold wire along recess", root, [(side*.157,-.178,.097),(side*.051,-.115,.628)], .005, BRASS)
    marks = []
    faces = []
    labels = (44, 60, 80, 100, 120, 140, 160, 180)
    for bpm in range(44, 181, 2):
        z = .483 - .265 * (bpm - 44) / (180 - 44)
        y = -.179 + (z-.099)*.119
        x = .082 - (z-.175)*.105
        extent = .017 if bpm in labels else .008
        for s in (-1,1):
            a = len(marks)
            marks += [(s*x,y,z),(s*x+extent,y,z),(s*x+extent,y,z+.0018),(s*x,y,z+.0018)]
            faces.append((a,a+1,a+2,a+3))
        if bpm in labels:
            engraving(root, str(bpm), (x+.036,y-.001,z), .013, IVORY, front=True)
    finish(mesh("Tempo scale", root, (0,0,0), marks, faces), IVORY)
    pivot = part("Pendulum", (0,-.210,.116), root)
    spindle = disk("Pendulum fulcrum", pivot, (0,0,0), .044,.024, BRASS, 96)
    spindle.rotation_euler.x = pi/2
    block("Pendulum blade", pivot, (0,0,.218), (.017,.011,.459), BRASS, .004)
    weight = part("TempoWeight", (0,-.013,.22), pivot)
    block("Sliding brass tempo weight", weight, (0,0,0), (.082,.04,.052), BRASS, .009)
    block("Weight witness line", weight, (0,-.020,0), (.075,.0016,.003), GASKET, 0)
    screw(root, -.138,-.152,.086,.012)
    screw(root, .138,-.152,.086,.012)
    engraving(root, "EXPEDITION  ·  TEMPO", (0,-.198,.043), .021, GOLD, front=True)
    return root


def morse(group):
    root = part("Telegraph", (.13,-.65,.014), group)
    block("Telegraph oiled mahogany base", root, (0,0,.035), (.65,.41,.071), WOOD, .027)
    block("Telegraph instrument deck", root, (0,0,.077), (.55,.31,.025), BLACK, .012)
    for x in (-.262,.262):
        for y in (-.145,.145):
            screw(root,x,y,.091,.014)
    for side in (-1,1):
        x = side*.142
        for z in (.119,.234):
            disk("Coil bobbin flange", root, (x,.052,z), .069,.019, BLACK, 80)
        lathe("Coil iron core", root, (x,.052,0),
              [(.10,.041),(.113,.053),(.243,.053),(.25,.039),(.26,.039)], BLACK, 80)
        coords = [(x+.056*cos(tau*t*16), .052+.056*sin(tau*t*16), .127+.102*t)
                  for t in (i/416 for i in range(417))]
        tube("Continuous copper winding", root, coords, .0035, COPPER, 8)
        trace = [(x,.053,.131),(x*1.14,-.041,.103),(x*1.36,-.076,.099),(x*1.49,-.087,.131)]
        tube("Terminal copper lead", root, trace, .0045, COPPER)
        disk("Terminal insulated base", root, (x*1.49,-.087,.106), .041,.024, LEATHER)
        ring("Knurled binding post", root, (x*1.49,-.087,.144), .035,.011,.043, BRASS, 96, 28)
        screw(root,x*1.49,-.087,.170,.022)
    block("Pivot bearing saddle", root, (0,.095,.153), (.095,.093,.126), BRASS, .018)
    lever = part("MorseLever", (0,.113,.241), root)
    blade = block("Forged telegraph lever", lever, (0,-.112,-.007), (.057,.335,.026), BRASS, .010)
    blade.rotation_euler.x = -.065
    axle = disk("Bearing pin and finials", lever, (0,0,0), .021,.151, BRASS, 80)
    axle.rotation_euler.y = pi/2
    lathe("Finger knob in ebonite", lever, (0,-.269,.002),
          [(0,.026),(.015,.031),(.024,.051),(.035,.057),(.044,.046),(.051,.038),(.052,.0001)], BLACK)
    disk("Contact screw", lever, (0,-.160,-.030), .022,.027, BRASS, 64)
    lathe("Brass contact anvil", root, (0,-.047,0),
          [(.090,.042),(.106,.046),(.124,.029),(.164,.028),(.181,.020),(.193,.019)], BRASS)
    part("MorseContact", (0,-.047,.199), root)
    plaque(root, (0,-.180,.075), .36, "SIGNAL KEY", "BRASS  /  COPPER  /  EBONITE")
    return root


def astrolabe(group):
    root = part("Astrolabe", (1.14,-.240,.015), group)
    disk("Pocket dial mahogany body", root, (0,0,.050), .342,.097, WOOD, 144)
    ring("Brass wire case seam", root, (0,0,.076), .343,.329,.014, BRASS, 144)
    ring("Stationary engraved brass rebate", root, (0,0,.103), .321,.285,.022, BRASS, 144)
    disk("Black enamel dial field", root, (0,0,.110), .277,.013, BLACK, 144)
    graduations(root, "Outer angle graduations", .293,.115,144)
    for i in range(12):
        a = tau*i/12
        engraving(root, str(i*30), (.263*cos(a),.263*sin(a),.118), .019, IVORY, a-pi/2)
    vernier = part("Vernier", (0,0,.134), root)
    ring("Rotating milled vernier ring", vernier, (0,0,0), .318,.232,.031, BRASS, 288, 96)
    graduations(vernier, "Vernier subdivisions", .305,.016,180)
    ring("Vernier inner black score", vernier, (0,0,.016), .244,.238,.0014, GASKET, 144)
    block("Vernier pointer", vernier, (0,-.202,.014), (.018,.09,.006), BRASS, .003)
    for s in (-1,1):
        screw(vernier, s*.266,0,.017,.011)
    engraving(root, "SOLAR DEFLECTION", (0,.114,.12), .032)
    engraving(root, "NEWTON   0.87″", (0,.026,.12), .042, IVORY)
    engraving(root, "EINSTEIN  1.75″", (0,-.047,.12), .043, IVORY)
    engraving(root, "ARC SECONDS", (0,-.122,.12), .024)
    plaque(root, (0,-.383,.013), .40, "POCKET GRAVITOMETER", "COMPARATIVE VERNIER  /  1919")
    return root


def journal(group):
    root = part("Journal", (-.05,.42,.023), group)
    root.rotation_euler.z = -.31
    root.location.x = -1.52
    root.location.y = .30
    block("Leather back board", root, (0,0,.012), (.36,.47,.024), LEATHER, .011)
    block("Rag paper page block", root, (0,0,.032), (.343,.448,.035), PAPER, .006)
    block("Leather front board", root, (0,0,.060), (.36,.47,.025), LEATHER, .010)
    for i in range(9):
        block("Exposed leaf edge", root, (0,-.224,.018+i*.0034), (.325,.001,.001), INK, 0)
    engraving(root, "FIELD JOURNAL", (0,.051,.073), .032)
    engraving(root, "PRÍNCIPE  ·  1919", (0,-.031,.073), .019)
    clasp = part("JournalClasp", (.148,0,.072), root)
    block("Inlaid clasp hinge", clasp, (0,0,.007), (.067,.076,.017), BRASS, .006)
    block("Leather clasp tongue", clasp, (-.020,-.038,.012), (.044,.105,.015), LEATHER, .005)
    screw(clasp,-.015,-.077,.025,.014)


def export(name, root):
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for child in root.children_recursive:
        child.select_set(True)
    bpy.context.view_layer.objects.active = root
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / name), export_format="GLB",
                              use_selection=True, export_apply=True, export_animations=False)


bench = desk()
export("workbench.glb", bench)

instruments = part("Instruments", (0,0,0))
letter(instruments)
loupe(instruments)
metronome(instruments)
morse(instruments)
astrolabe(instruments)
journal(instruments)
export("instruments.glb", instruments)

total = sum(path.stat().st_size for path in OUTPUT.glob("*.glb"))
if total > 35_000_000:
    raise RuntimeError(f"GLBs exceed binary budget: {total:,} bytes")
print(f"Tactile workbench GLBs: {total:,} bytes")
