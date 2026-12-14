"""Build the four original Godot-ready models with Blender 5.3."""
from collections import defaultdict
from math import atan2, cos, pi, sin, tau
from pathlib import Path
from struct import pack
from tempfile import TemporaryDirectory
from zlib import compress, crc32

import bpy
import numpy as np
from mathutils import Vector

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets"
OUT.mkdir(exist_ok=True)
parts = defaultdict(lambda: [[], [], []])


def material(name, rgb, roughness, metal=0.0, emission=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, alpha)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Emission Color"].default_value = (*rgb, 1)
    shader.inputs["Emission Strength"].default_value = emission
    shader.inputs["Alpha"].default_value = alpha
    if alpha < 1:
        mat.surface_render_method = "BLENDED"
        mat.use_backface_culling = False
    return mat


def attach_map(mat, image, socket, output="Color"):
    nodes = mat.node_tree.nodes
    sampler = nodes.new("ShaderNodeTexImage")
    sampler.image = image
    mat.node_tree.links.new(sampler.outputs[output], nodes["Principled BSDF"].inputs[socket])
    return sampler


def bake_surface(mat, folder, signal, rgb, roughness):
    """Bake a tileable 2K procedural pattern to glTF albedo and roughness maps."""
    for socket, base in [("Base Color", rgb), ("Roughness", (roughness,) * 3)]:
        is_color = socket == "Base Color"
        name = mat.name + ("_albedo" if is_color else "_roughness")
        path = Path(folder) / (name + ".png")
        levels = 64 if is_color else 16
        ramp = np.linspace(-1, 1, levels, dtype=np.float32)
        palette = np.column_stack([value + ramp * (value * .36 if is_color else .055) for value in base])
        # Reflectance changes more gradually than pigment across the surface.
        field = signal if is_color else signal.reshape(512, 4, 512, 4).mean(axis=(1, 3))
        indices = np.round((np.clip(field, -1, 1) + 1) * (levels - 1) / 2).astype(np.uint8)
        if not is_color:
            indices = indices.repeat(4, axis=0).repeat(4, axis=1)
        rows = np.pad(indices, ((0, 0), (1, 0)))
        with path.open("wb") as file:
            file.write(b"\x89PNG\r\n\x1a\n")
            for tag, data in [
                (b"IHDR", pack(">IIBBBBB", 2048, 2048, 8, 3, 0, 0, 0)),
                (b"PLTE", np.round(palette * 255).astype(np.uint8).tobytes()),
                (b"IDAT", compress(rows.tobytes(), level=6)),
                (b"IEND", b""),
            ]:
                file.write(pack(">I", len(data)) + tag + data + pack(">I", crc32(tag + data)))
        image = bpy.data.images.load(str(path))
        image.colorspace_settings.name = "sRGB" if is_color else "Non-Color"
        attach_map(mat, image, socket)


def add(mat, vertices, faces, smooth=False, uvs=None):
    verts, polys, info = parts[mat]
    start = len(verts)
    verts.extend(vertices)
    for face in faces:
        polys.append(tuple(start + i for i in face))
        info.append((smooth, [uvs[i] for i in face] if uvs else None))


def loft(mat, rings, smooth=False, caps=False):
    count = len(rings[0])
    faces = [(j * count + i, j * count + (i + 1) % count,
              (j + 1) * count + (i + 1) % count, (j + 1) * count + i)
             for j in range(len(rings) - 1) for i in range(count)]
    if caps:
        faces += [tuple(reversed(range(count))), tuple(range((len(rings) - 1) * count, len(rings) * count))]
    add(mat, [point for ring in rings for point in ring], faces, smooth)


def tube(mat, start, end, profile, sides=16, flutes=0):
    start, end = Vector(start), Vector(end)
    axis = (end - start).normalized()
    right = axis.cross(Vector((0, 0, 1) if abs(axis.z) < .98 else (0, 1, 0))).normalized()
    up = axis.cross(right)
    circles = []
    for step, radius in profile:
        center = start.lerp(end, step)
        ring = []
        for i in range(sides):
            t = tau * i / sides
            flute = 1 - .095 * (1 + cos(flutes * t)) / 2 if flutes else 1
            ring.append(tuple(center + (right * cos(t) + up * sin(t)) * radius * flute))
        circles.append(ring)
    loft(mat, circles, True, True)


def rail(mat, path, radius, sides=8):
    rings = []
    for i, p in enumerate(path):
        a = Vector(path[max(0, i - 1)])
        b = Vector(path[min(len(path) - 1, i + 1)])
        axis = (b - a).normalized()
        reference = Vector((0, 0, 1) if abs(axis.z) < .94 else (0, 1, 0))
        right = axis.cross(reference).normalized()
        up = axis.cross(right)
        rings.append([tuple(Vector(p) + radius * (cos(tau*j/sides)*right + sin(tau*j/sides)*up))
                      for j in range(sides)])
    loft(mat, rings, True)


def block(mat, center, size, bevel=.035, angle=0):
    """Octagonal corners and two inset bevel loops keep furniture edges crisp."""
    a, b, c = (dim / 2 for dim in size)
    d = min(bevel, a * .33, b * .33, c * .33)
    rings = []
    for z, x, y in [(-c, a-d, b-d), (-c+d, a, b), (c-d, a, b), (c, a-d, b-d)]:
        rim = [(x-d,y), (-x+d,y), (-x,y-d), (-x,-y+d),
               (-x+d,-y), (x-d,-y), (x,-y+d), (x,y-d)]
        rings.append([(center[0]+u*cos(angle)-v*sin(angle), center[1]+u*sin(angle)+v*cos(angle), center[2]+z)
                      for u, v in rim])
    loft(mat, rings, caps=True)


def arc(radius, start=0, end=tau, steps=64, z=0, offset=0):
    return [(radius*sin(t), offset+radius*cos(t), z) for t in np.linspace(start, end, steps+1)]


def arc_strip(mat, profile, start, end, steps=24, offset=0):
    rings = []
    for t in np.linspace(start, end, steps+1):
        rings.append([(r*sin(t), offset+r*cos(t), z) for r,z in profile])
    loft(mat, rings, caps=True)


def band(mat, radius, height, depth, thickness):
    for i in range(4):
        arc_strip(mat, [(radius-depth,height), (radius,height),
                        (radius,height+thickness), (radius-depth,height+thickness)],
                  i*pi/2, (i+1)*pi/2, 32)


def facade(mat, x, y, z, w, h):
    vertices = [(x-w/2,y,z-h/2), (x+w/2,y,z-h/2),
                (x+w/2,y,z+h/2), (x-w/2,y,z+h/2)]
    add(mat, vertices, [(0, 1, 2, 3)], uvs=[(0,0), (1,0), (1,1), (0,1)])


def export(name):
    bpy.ops.object.select_all(action="DESELECT")
    objects = []
    for mat, (vertices, faces, info) in parts.items():
        mesh = bpy.data.meshes.new(mat.name)
        mesh.from_pydata(vertices, [], faces)
        mesh.materials.append(mat)
        uv = mesh.uv_layers.new().data
        for polygon, (smooth, custom) in zip(mesh.polygons, info):
            polygon.use_smooth = smooth
            if custom:
                coords = custom
            else:
                normal = polygon.normal
                drop = max(range(3), key=lambda i: abs(normal[i]))
                axes = [i for i in range(3) if i != drop]
                coords = [(vertices[index][axes[0]] * .48, vertices[index][axes[1]] * .48)
                          for index in polygon.vertices]
            for loop, value in zip(polygon.loop_indices, coords):
                uv[loop].uv = value
        mesh.update()
        obj = bpy.data.objects.new(mat.name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.select_set(True)
        objects.append(obj)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), use_selection=True, export_format="GLB")
    for obj in objects:
        bpy.data.objects.remove(obj, do_unlink=True)
    parts.clear()


def rotunda():
    # Drum, plinths, fluted piers and glass lunettes.
    n = 24
    for i in range(n):
        a, b = tau*i/n, tau*(i+1)/n
        x, y, _ = arc(11.62, a, a, 1)[0]
        for low, height, r, mat in [(0, .28, .54, stone), (.28, .18, .47, brass),
                                     (.45, .45, .42, stone), (6.94, .25, .47, stone),
                                     (7.18, .12, .50, brass), (7.3, .27, .51, stone)]:
            block(mat, (x,y,low+height/2), (r*2,r*2,height), .065, -a)
        tube(stone, (x,y,.83), (x,y,7.0), [(0,.37),(.02,.36),(.22,.342),(.74,.309),(.98,.29),(1,.34)], 96, 16)
        arc_strip(wall, [(11.93,-.07),(12.19,-.07),(12.19,5.12),(11.93,5.12)], a,b,6)
        arc_strip(walnut, [(11.78,0),(11.98,0),(11.98,2.06),(11.78,2.06)], a,b,6)
        arch_top = [5.19 + 1.91*sin(pi*j/12) for j in range(13)]
        top = arc(12.08,a,b,12)
        rail(stone, [(x,y,h) for (x,y,_),h in zip(top,arch_top)], .12)
        rail(brass, [(x*.983,y*.983,h-.09) for (x,y,_),h in zip(top,arch_top)], .026)
        for j in range(12):
            p, q = top[j], top[j+1]
            xx, yy, _ = p
            xx2, yy2, _ = q
            add(wall, [(xx,yy,arch_top[j]),(xx2,yy2,arch_top[j+1]),(xx2,yy2,7.84),(xx,yy,7.84)],
                [(3,2,1,0)])
            add(glass[i % 3], [(xx,yy,5.10),(xx2,yy2,5.10),(xx2,yy2,arch_top[j+1]),(xx,yy,arch_top[j])],
                [(3,2,1,0)])
        for j in (4,6,8):
            x,y,_ = top[j]
            rail(iron, [(x,y,5.12),(x,y,arch_top[j])], .032)
        # London chimney silhouettes just beyond the clerestory.
        x, y, _ = arc(15.2, (a+b)/2, (a+b)/2, 1)[0]
        block(silhouette, (x,y,3.4), (2.05,1.65,5.4+.44*sin(i*8)), .07, -a)
        block(silhouette, (x,y,6.35+.22*sin(i*8)), (.48,.5,.62), .024, -a)
    for h, mat, d, thick in [(1.98,brass,.31,.065),(5.02,stone,.25,.24),(7.55,stone,.43,.28),
                             (7.82,brass,.37,.055),(7.875,iron,.38,.25)]:
        band(mat,12.12,h,d,thick)

    def roof(t, phi):
        return tuple(v for v in (12.1*sin(phi)*sin(t), 12.1*sin(phi)*cos(t), 8.1+6.55*cos(phi)))

    latitudes = np.linspace(.115, pi/2, 9)
    for i in range(n):
        a,b = tau*i/n,tau*(i+1)/n
        rail(iron, [roof(a,p) for p in np.linspace(.115, pi/2, 25)], .102, 10)
        rail(iron_trim, [roof(a+.014,p) for p in np.linspace(.15, pi/2, 25)], .029)
        rail(iron, [roof((a+b)/2,p) for p in np.linspace(.115, pi/2, 25)], .031)
        for j in range(len(latitudes) - 1):
            p,q = latitudes[j:j+2]
            for u,v in [(a,(a+b)/2),((a+b)/2,b)]:
                pane = [roof(u,p),roof(v,p),roof(v,q),roof(u,q)]
                add(glass[(i*7+j)%3], pane, [(0,1,2,3)])
    for j, p in enumerate(latitudes):
        rail(brass if j in (0,6) else iron, [roof(t,p) for t in np.linspace(0,tau,129)], .092 if j%2==0 else .045)
    for i in range(n):
        a = tau*(i+.5)/n
        for offset in (-.06,.06):
            rail(brass, [roof(a+offset,.115),roof(a,.195),roof(a-offset,.115)], .021)
        tube(brass, roof(a,1.35), roof(a,1.40), [(0,.045),(.5,.084),(1,.036)], 12)

    # Parquet, crimson aisle, four curved walnut tiers and upholstered banquettes.
    tube(oak, (0,0,-.27), (0,0,0), [(0,12.16),(1,12.16)], 128)
    for i in range(14):
        band(inlay, .95+i*.79, .005, .026, .007)
    block(velvet, (0,-3.1,.013), (2.0,15.7,.033), .005)
    for x in (-.95,.95):
        block(brass, (x,-3.1,.033), (.019,15.7,.009), .002)
    for row in range(4):
        r, h = 9.2+row*1.61, .22+row*.29
        outer = .91-row*.138
        for side in (-1,1):
            start,end = sorted((pi+side*.16,pi+side*outer))
            arc_strip(oak, [(r-.56,0),(r+.61,0),(r+.61,h),(r-.56,h)],start,end,22,5.8)
            arc_strip(brass, [(r-.56,h-.06),(r-.50,h-.06),(r-.50,h),(r-.56,h)],start,end,22,5.8)
            arc_strip(walnut, [(r-.25,h+.08),(r+.37,h+.08),(r+.38,h+.61),(r-.26,h+.61)],
                      start,end,22,5.8)
            arc_strip(walnut, [(r+.25,h+.48),(r+.46,h+.48),(r+.5,h+1.14),(r+.26,h+1.14)],
                      start,end,22,5.8)
            slots = np.linspace(start,end,8-row)
            for a,b in zip(slots,slots[1:]):
                arc_strip(velvet, [(r-.30,h+.54),(r+.25,h+.54),(r+.26,h+.67),
                                  (r+.22,h+.73),(r-.25,h+.73),(r-.31,h+.68)],a+.006,b-.006,6,5.8)
                arc_strip(velvet, [(r+.19,h+.72),(r+.29,h+.69),(r+.38,h+1.07),
                                  (r+.28,h+1.12),(r+.20,h+1.08)],a+.006,b-.006,6,5.8)
            for t in slots:
                x,y,_ = arc(r+.04,t,t,1,offset=5.8)[0]
                block(walnut, (x,y,h+.78), (.10,.77,.115), .045, -t)
                xx,yy,_ = arc(r+.37,t,t,1,offset=5.8)[0]
                block(brass, (xx,yy,h+.96), (.079,.09,.33), .028, -t)

    # President's dais and walnut Council table.
    for lo, w, d, y in [(0,16.1,4.93,6.3),(.17,15.8,4.8,6.42),(.34,15.5,4.7,6.51)]:
        block(oak, (0,y,lo+.09), (w,d,.18), .06)
        block(brass, (0,y-d/2+.006,lo+.145), (w-.27,.015,.018), .004)
    block(walnut, (0,5.32,1.51), (10.1,1.37,.18), .085)
    block(brass, (0,5.32,1.426), (10.02,1.35,.032), .009)
    block(velvet, (0,5.32,1.37), (9.82,1.29,.16), .043)
    for x in np.linspace(-4.86,4.86,13):
        block(walnut, (x,4.685,1.04), (.74,.14,.69), .039)
        block(oak, (x,4.597,1.055), (.61,.051,.53), .024)
        block(brass, (x,4.565,1.336), (.55,.024,.023), .005)
    for x in (-4.66,-2.33,0,2.33,4.66):
        for y in (4.94,5.76):
            tube(walnut,(x,y,.51),(x,y,1.41),[(0,.16),(.12,.16),(.24,.1),(.68,.12),(.92,.17),(1,.17)],18)
    block(oak, (0,6.85,.63), (1.65,1.14,.24), .05)
    block(oak, (0,6.85,1.33), (1.31,.88,1.32), .06)
    block(walnut, (0,6.388,1.35), (1.11,.1,1.05), .048)
    block(oak, (0,6.85,2.03), (1.62,1.19,.19), .065)
    for x in (-.53,.53):
        tube(brass,(x,6.32,.78),(x,6.32,1.94),[(0,.034),(.10,.053),(.95,.037),(1,.05)],12)
    tube(brass,(0,6.31,1.55),(0,6.24,1.55),[(0,.25),(.26,.25),(.64,.231),(1,.202)],40)
    tube(oak,(0,6.23,1.55),(0,6.20,1.55),[(0,.156),(1,.156)],32)
    for i,x in enumerate(np.linspace(-4.42,4.42,7)):
        y = 5.36
        tube(brass,(x,y,1.60),(x,y,1.98),[(0,.19),(.12,.19),(.21,.134),(.24,.073),(.85,.034),(1,.072)],24)
        for j in range(17):
            t0,t1 = pi*j/17,pi*(j+1)/17
            for mat,d in [(green,0),(warm,-.027)]:
                y0,z0 = y+.16*cos(t0),1.94+(.20+d)*sin(t0)+d
                y1,z1 = y+.16*cos(t1),1.94+(.20+d)*sin(t1)+d
                add(mat, [(x-.32,y0,z0),(x-.32,y1,z1),(x+.32,y1,z1),(x+.32,y0,z0)],
                    [(0,1,2,3)], True)
        for dx in (-.32,.32):
            rail(brass, [(x+dx,y+.164*cos(t),1.94+.202*sin(t)) for t in np.linspace(0,pi,17)],.017)
        block(linen, (x+.30,4.84,1.605), (.34,.25,.013), .004, .16*sin(i))
        block(leather, (x-.3,5.66,1.64), (.29,.34,.078), .019, .18*sin(i+2))
    # Ceremonial mace, chased collar, faceted crown and oak grip.
    tube(oak,(1.55,5.78,1.74),(3.2,5.78,1.74),[(0,.041),(.12,.047),(.84,.047),(1,.062)],20)
    for x in np.linspace(1.58,3.1,11):
        tube(brass,(x,5.78,1.74),(x+.05,5.78,1.74),[(0,.052),(.5,.062),(1,.052)],20)
    tube(brass,(3.08,5.78,1.74),(3.53,5.78,1.74),
         [(0,.065),(.18,.095),(.35,.118),(.59,.146),(.85,.128),(.95,.079),(1,.039)],32)
    for i in range(8):
        t = tau*i/8
        rail(gold, [(3.15,5.78+.09*cos(t),1.74+.09*sin(t)),
                    (3.34,5.78+.156*cos(t),1.74+.156*sin(t)),(3.53,5.78,1.74)],.014)
    # Chased wall panels and candles framing the tribunal.
    for x in (-8.55,-3.45,3.45,8.55):
        block(walnut, (x,8.58,3.09), (.67,.28,5.13), .06)
        block(brass, (x,8.414,3.16), (.426,.05,4.72), .022)
        block(oak, (x,8.379,3.16), (.371,.052,4.61), .018)
        tube(brass,(x,8.33,4.27),(x,8.02,4.27),[(0,.10),(.13,.10),(.7,.031),(1,.08)])
        tube(brass,(x,8.01,4.27),(x,8.01,4.50),[(0,.09),(.4,.049),(.72,.048),(1,.113)])
        tube(linen,(x,8.01,4.48),(x,8.01,4.72),[(0,.05),(1,.043)])
        tube(warm,(x,8.01,4.7),(x,8.01,4.88),[(0,.024),(.3,.042),(.7,.024),(1,.002)],12)


def portrait(canvas):
    # Layered gold leaf beading and acanthus scrollwork around the original canvas.
    x,y,z = 0,8.43,4.62
    block(walnut,(x,y+.105,z),(2.98,.23,4.24),.085)
    for w,h,r,dy,mat in [(2.94,4.22,.084,.014,brass),(2.80,4.08,.061,-.04,gold),
                          (2.67,3.95,.072,-.075,old_gold),(2.52,3.80,.027,-.15,gold),
                          (2.42,3.70,.037,-.11,brass)]:
        pts = [(-w/2,y+dy,z-h/2),(w/2,y+dy,z-h/2),(w/2,y+dy,z+h/2),
               (-w/2,y+dy,z+h/2),(-w/2,y+dy,z-h/2)]
        for a,b in zip(pts,pts[1:]):
            rail(mat,[a,b],r,12)
    for side in (-1,1):
        for j in range(39):
            t = tau*j/13
            a = z-1.96+j*.103
            path = [(side*(1.355 + .052*sin(p)),y-.15,a+.053*cos(p)) for p in np.linspace(t,t+pi,9)]
            rail(gold,path,.019,7)
        for j in range(27):
            a = -1.31+j*.10
            path = [(a+.052*cos(p),y-.15,z+side*(2+.050*sin(p))) for p in np.linspace(0,pi,9)]
            rail(gold,path,.019,7)
        for h in (-2.03,2.03):
            for curl in (-1,1):
                path = [(side*1.39 + curl*.15*p*cos(tau*p),y-.20,z+h+.16*p*sin(tau*p))
                        for p in np.linspace(.15,1,20)]
                rail(gold,path,.034,10)
    for side in (-1,1):
        rail(gold,[(side*.65*p,y-.13,z+2.1+.31*(1-p)*cos(pi*p)) for p in np.linspace(0,1,18)],.045)
    tube(gold,(0,y-.11,z+2.14),(0,y-.20,z+2.45),[(0,.105),(.45,.145),(.82,.093),(1,.02)],20)
    block(brass,(0,y-.133,z-2.12),(.74,.083,.23),.023)
    print_mat = material("Oil on canvas", (.45,.45,.45), .84, emission=.1)
    sampler = attach_map(print_mat, canvas, "Base Color")
    print_mat.node_tree.links.new(sampler.outputs["Color"], print_mat.node_tree.nodes["Principled BSDF"].inputs["Emission Color"])
    facade(print_mat,0,y-.102,z,2.41,3.68)


def lantern():
    axle = Vector((0,-2.91,1.81))
    for t in (.3,.3+tau/3,.3+2*tau/3):
        foot = Vector((.69*cos(t),-2.88+.69*sin(t),.09))
        joint = Vector((.25*cos(t),-2.88+.25*sin(t),1.55))
        tube(walnut,foot,joint,[(0,.047),(.12,.055),(.37,.076),(.88,.093),(1,.083)],10)
        tube(brass,foot,foot.lerp(joint,.17),[(0,.051),(.10,.058),(.91,.056),(1,.065)],16)
        tube(brass,(0,-2.88,1.12),foot.lerp(joint,.58),[(0,.018),(1,.024)],10)
    tube(brass,(0,-2.88,1.38),(0,-2.88,1.75),[(0,.25),(.35,.31),(.46,.21),(.85,.27),(1,.33)],32)
    block(walnut,(0,-2.98,1.78),(1.03,.75,.27),.075)
    block(brass,(0,-2.98,1.90),(.98,.72,.064),.025)
    for s in (-1,1):
        lens = Vector((s*.61,-2.24,2.10))
        axis = (Vector((s*6,8.38,3.55))-lens).normalized()
        back = lens - axis*1.13
        tube(brass,back,lens,[(0,.242),(.04,.268),(.12,.257),(.64,.207),
                             (.73,.208),(.81,.179),(.92,.194),(1,.217)],48)
        tube(walnut,back-axis*.046,back+axis*.078,[(0,.20),(.22,.238),(.9,.228),(1,.21)],32)
        for t,r in [(.11,.262),(.25,.259),(.58,.239),(.78,.223),(.94,.222)]:
            center = back.lerp(lens,t)
            tube(old_gold,center-axis*.042,center+axis*.042,
                 [(0,r-.013),(.24,r),(.75,r),(1,r-.012)],48)
        tube(glow_lens,lens-axis*.002,lens+axis*.053,
             [(0,.178),(.32,.178),(.68,.143),(.94,.082),(1,.015)],48)
        wheel = back.lerp(lens,.58)+Vector((s*.235,0,.085))
        end = wheel+Vector((s*.135,0,0))
        tube(brass,wheel,end,[(0,.115),(.18,.126),(.76,.126),(1,.113)],40,20)
        tube(iron,end,end+Vector((s*.024,0,0)),[(0,.085),(.8,.074),(1,.053)],28)
    block(old_gold,(0,axle.y+.22,2.245),(.182,.19,.15),.029)
    tube(brass,(0,axle.y+.22,2.29),(0,axle.y+.22,2.46),[(0,.076),(.78,.093),(1,.067)],24)


def screens():
    for x in (-6,6):
        for dx in (-2.225,2.225):
            block(walnut,(x+dx,8.61,2.77),(.16,.24,4.44),.048)
            block(oak,(x+dx,8.57,.59),(.63,.58,.18),.055)
            tube(brass,(x+dx,8.58,4.91),(x+dx,8.58,5.31),
                 [(0,.115),(.16,.131),(.32,.081),(.63,.115),(.90,.056),(1,.013)],24)
        block(oak,(x,8.53,3.55),(4.55,.22,2.87),.085)
        for dz in (-1.418,1.418):
            block(brass,(x,8.402,3.55+dz),(4.52,.13,.069),.023)
        for dx in (-2.24,2.24):
            block(brass,(x+dx,8.402,3.55),(.071,.12,2.80),.023)
        facade(screen_linen,x,8.387,3.55,4.39,2.76)


bpy.ops.wm.read_factory_settings(use_empty=True)
walnut = material("Satin walnut", (.29,.17,.097), .65)
oak = material("Toasted oak", (.135,.064,.029), .69)
inlay = material("Parquet inlay", (.161,.083,.039), .65)
stone = material("Portland limestone", (.44,.39,.33), .76)
wall = material("Midnight plaster", (.066,.078,.10), .90)
brass = material("Patinated brass", (.41,.235,.075), .38, .76)
gold = material("Gold leaf highlights", (.74,.41,.132), .28, .67)
old_gold = material("Dark chased brass", (.24,.12,.038), .44, .70)
velvet = material("Oxblood velvet", (.32,.045,.065), .90)
leather = material("Russet book leather", (.18,.05,.026), .76)
linen = material("Paper and wax", (.67,.54,.34), .85)
screen_linen = material("Backlit woven linen", (.84,.76,.56), .89, emission=.65)
green = material("Emerald banker glass", (.022,.29,.16), .25, .24, .29)
warm = material("Amber flame and opal diffuser", (1,.57,.21), .40, emission=3.1)
glow_lens = material("Lit condenser optics", (1,.51,.16), .26, emission=4)
iron = material("Blued wrought iron", (.044,.06,.071), .54, .72)
iron_trim = material("Rib beading", (.098,.12,.136), .44, .60)
silhouette = material("London rooflines", (.021,.031,.047), .87)
glass = [material("Glazed " + name,rgb,.19,.14,alpha=alpha) for name,rgb,alpha in [
    ("smoke",(.10,.27,.42),.10),("amethyst",(.25,.13,.33),.14),("teal",(.07,.34,.38),.12)]]

with TemporaryDirectory(prefix=".bake-", dir=OUT) as maps:
    u = np.linspace(0,tau,2048,endpoint=False,dtype=np.float32)[None,:]
    v = u.T
    rng = np.random.default_rng(1919)
    grain = (np.sin(v*48+np.sin(u*2)*3+np.sin(v*6+u*3)*2)*.27
             +np.sin(v*88+np.sin(u*3+v*7)*3)*.18 + np.sin(v*13+np.sin(u)*2)*.43
             +rng.standard_normal((2048,2048),dtype=np.float32)*.05)
    bake_surface(walnut,maps,grain,(.43,.278,.176),.66)
    veins = np.sin(v*7+u*4+np.sin(u*5-v*3)*2)*.24 + np.sin(u*13+v*21)*.08
    veins += rng.standard_normal((2048,2048),dtype=np.float32)*.095
    bake_surface(stone,maps,veins,(.64,.59,.52),.77)
    weave = (np.sin(u*137)*np.sin(v*136)*.22
             +rng.standard_normal((2048,2048),dtype=np.float32)*.07)
    bake_surface(velvet,maps,weave+np.sin(u*3+v*5)*.15,(.47,.081,.115),.88)
    bake_surface(screen_linen,maps,weave,(.89,.83,.69),.88)
    jpeg = bpy.data.images.load(str(HERE / "newton_canvas.jpg"))
    canvas_path = str(Path(maps) / "newton_canvas.png")
    jpeg.file_format = "PNG"
    jpeg.save(filepath=canvas_path, save_copy=True)
    canvas = bpy.data.images.load(canvas_path)
    for name, build in [("rotunda",rotunda),("magic_lantern",lantern),("screens",screens)]:
        build()
        export(name)
    portrait(canvas)
    export("newton")
