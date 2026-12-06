"""Build the four CC0 hero models and embed their 2048px PBR bakes in GLB."""
import math
import os
import subprocess
import tempfile
from collections import defaultdict
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
from paint_newton import paint

OUT = Path(__file__).resolve().parents[1] / "assets"
TAU = math.tau
# sRGB pigment, roughness, metalness, grain family
PIGMENTS = {
    "Limestone": ((.48, .43, .33), .68, 0, "stone"),
    "Verdigris": ((.19, .27, .26), .79, 0, "stone"),
    "Walnut": ((.25, .13, .077), .39, 0, "wood"),
    "Mahogany": ((.39, .19, .115), .37, 0, "wood"),
    "Gold": ((.73, .50, .23), .31, .78, "foil"),
    "Brass": ((.80, .59, .32), .26, .82, "foil"),
    "Skylight": ((.28, .44, .52), .39, .12, "glass"),
    "Linen": ((.84, .76, .62), .92, 0, "linen"),
    "Leather": ((.30, .084, .066), .66, 0, "linen"),
    "Optic": ((.18, .47, .44), .17, .50, "glass"),
    "Marble": ((.39, .32, .23), .52, 0, "stone"),
    "Iron": ((.095, .10, .11), .47, .65, "foil"),
    "LampGlass": ((.91, .62, .28), .33, .10, "glass"),
}


def bake_materials(directory):
    """Bake analytic pigment, relief and wear into one padded 4×4 UV atlas."""
    size, tile = 2048, 512
    base, normal, orm = (np.ones((size, size, 4), dtype=np.float32) for _ in range(3))
    y, x = np.mgrid[0:tile, 0:tile].astype(np.float32) * TAU / tile
    for i, (name, (color, roughness, metallic, family)) in enumerate(PIGMENTS.items()):
        low = np.sin(3*x + 2*np.sin(2*y)) * np.cos(4*y - x)
        pores = np.sin(55*x + 11*np.sin(9*y)) * np.sin(63*y + 6*np.cos(7*x))
        if family == "wood":
            wave = 17*x + 3*np.sin(y) + 2.5*np.sin(2*x - y) + low
            grain = .55*np.sin(wave) + .25*np.sin(4*wave) + .13*np.cos(12*wave)
        elif family == "linen":
            grain = .45*np.sin(112*x) * np.cos(108*y) + .18*pores + .3*low
        elif family == "stone":
            vein = np.exp(-10*np.abs(np.sin(4*x + 3*y + 2*low)))
            grain = .52*low + .22*pores + .38*vein
        elif family == "foil":
            grain = .45*low + .35*pores + .18*np.cos(94*x + 2*np.sin(y))
        else:
            grain = .2*low + .12*pores
        ys, xs = (i // 4) * tile, (i % 4) * tile
        section = np.s_[ys:ys+tile, xs:xs+tile]
        base[section][:, :, :3] = np.array(color) * (1 + .19*np.round(grain[..., None]*12)/12)
        dy, dx = np.gradient(grain)
        normal[section][:, :, :3] = np.stack((.5-.19*dx, .5-.19*dy, .98+0*dx), axis=2)
        orm[section][:, :, :3] = np.stack((
            .94+.055*low, roughness+.075*low, metallic+.04*metallic*low), axis=2)

    def image(name, pixels, colorspace, extension, indexed=False):
        path = directory / f"{name}.{extension}"
        img = bpy.data.images.new(name, width=size, height=size, alpha=False)
        img.colorspace_settings.name = colorspace
        img.pixels.foreach_set(np.clip(pixels, 0, 1).ravel())
        img.filepath_raw = str(path)
        img.file_format = "JPEG" if extension == "jpg" else "PNG"
        img.save()
        if indexed:
            source = path.with_stem(f"{name}-rgba")
            path.rename(source)
            subprocess.run(["magick", "-limit", "thread", "2", str(source), "-dither", "None",
                            "-colors", "192", f"PNG8:{path}"], check=True)
        return bpy.data.images.load(str(path), check_existing=False)

    albedo = image("Albedo", base, "sRGB", "png", indexed=True)
    relief = image("Normal", normal, "Non-Color", "jpg")
    packed = image("AO-Roughness-Metallic", orm, "Non-Color", "png")
    packed.colorspace_settings.name = relief.colorspace_settings.name = "Non-Color"
    gltf = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    gltf.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    for name in PIGMENTS:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        bsdf = nodes.get("Principled BSDF")
        color, bumps, channels = [nodes.new("ShaderNodeTexImage") for _ in range(3)]
        color.image, bumps.image, channels.image = albedo, relief, packed
        separate = nodes.new("ShaderNodeSeparateColor")
        normal_map = nodes.new("ShaderNodeNormalMap")
        ao = nodes.new("ShaderNodeGroup")
        ao.node_tree = gltf
        links.new(color.outputs["Color"], bsdf.inputs["Base Color"])
        links.new(bumps.outputs["Color"], normal_map.inputs["Color"])
        links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
        links.new(channels.outputs["Color"], separate.inputs["Color"])
        links.new(separate.outputs["Red"], ao.inputs["Occlusion"])
        links.new(separate.outputs["Green"], bsdf.inputs["Roughness"])
        links.new(separate.outputs["Blue"], bsdf.inputs["Metallic"])
        if name in ("Skylight", "LampGlass"):
            bsdf.inputs["Emission Color"].default_value = (
                (.22, .36, .62, 1) if name == "Skylight" else (1, .45, .11, 1))
            bsdf.inputs["Emission Strength"].default_value = .28 if name == "Skylight" else 1.5

    mat = bpy.data.materials.new("Oil on canvas")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    painting = nodes.new("ShaderNodeTexImage")
    painting.image = bpy.data.images.load(str(paint(directory)))
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = .78
    links.new(painting.outputs["Color"], bsdf.inputs["Base Color"])


class Sculpture:
    """Collect primitives into one mesh per architectural part and pigment."""
    def __init__(self):
        self.parts = defaultdict(list)
        self.section = "Structure"

    def add(self, material, points, faces, smooth=False, uv=None):
        self.parts[self.section, material].append((points, faces, smooth, uv))

    def box(self, mat, center, dimensions, bevel=.035, yaw=0):
        a, b, c = (d/2 for d in dimensions)
        d = min(bevel, a*.36, b*.36, c*.36)
        outline = [(-a+d,-b), (a-d,-b), (a,-b+d), (a,b-d),
                   (a-d,b), (-a+d,b), (-a,b-d), (-a,-b+d)]
        co, si = math.cos(yaw), math.sin(yaw)
        points = []
        for z, inset in ((-c,d),(-c+d,0),(c-d,0),(c,d)):
            for x, y in outline:
                x, y = x * (1-inset/a), y * (1-inset/b)
                points.append((center[0]+co*x-si*y, center[1]+si*x+co*y, center[2]+z))
        faces = [tuple(reversed(range(8))), tuple(range(24,32))]
        faces.extend((k+i,k+(i+1)%8,k+8+(i+1)%8,k+8+i)
                     for k in (0,8,16) for i in range(8))
        self.add(mat, points, faces)

    def sweep(self, mat, centers, radii, sides=12, flute=0):
        points = []
        for i, center in enumerate(centers):
            axis = (Vector(centers[min(i+1,len(centers)-1)]) -
                    Vector(centers[max(i-1,0)]))
            if axis.length < 1e-5:
                axis = Vector(centers[-1]) - Vector(centers[0])
            axis.normalize()
            u = axis.cross(Vector((0, 0, 1)) if abs(axis.z) < .92 else Vector((0, 1, 0)))
            u.normalize()
            v = axis.cross(u)
            for j in range(sides):
                t = TAU*j/sides
                radius = radii[i] * (1 + .085 * math.cos(t*flute)) if flute else radii[i]
                points.append(tuple(Vector(center) + radius*(u*math.cos(t) + v*math.sin(t))))
        faces = [(i*sides+j,i*sides+(j+1)%sides,(i+1)*sides+(j+1)%sides,(i+1)*sides+j)
                 for i in range(len(centers)-1) for j in range(sides)]
        faces.extend((tuple(reversed(range(sides))), tuple(range(len(points)-sides,len(points)))))
        self.add(mat, points, faces, True)

    def rod(self, material, start, end, radius, sides=20, flute=0):
        p, q = Vector(start), Vector(end)
        self.sweep(material, [p, p.lerp(q,.08), p.lerp(q,.92), q],
                   [radius*.84, radius, radius, radius*.84], sides, flute)

    def lathe(self, material, origin, direction, profile, sides=64, flute=0):
        centers = [Vector(origin)+Vector(direction)*offset for offset, _ in profile]
        self.sweep(material, centers, [radius for _, radius in profile], sides, flute)

    def bead(self, mat, center, radius, sides=16):
        x, y, z = center
        profile = [(radius*math.sin(t), radius*max(.025,math.cos(t)))
                   for t in np.linspace(-math.pi/2, math.pi/2, 9)]
        self.lathe(mat, (x,y,z), (0,0,1), profile, sides)

    def loop(self, mat, centers, radius, sides=8):
        # A cyclic control path maintains a continuous profile through the closing join.
        self.sweep(mat, centers+[centers[0]], [radius]*(len(centers)+1), sides)

    def grid(self, mat, columns, rows, point, flip=False, uv=None):
        points = [point(i/columns,j/rows) for j in range(rows+1) for i in range(columns+1)]
        faces = [(k,k+1,k+columns+2,k+columns+1)
                 for j in range(rows) for i in range(columns) for k in (j*(columns+1)+i,)]
        if flip:
            faces = [face[::-1] for face in faces]
        self.add(mat, points, faces, True, uv or [
            (i/columns,j/rows) for j in range(rows+1) for i in range(columns+1)])

    def export(self, name):
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete(use_global=False)
        sections = {}
        for (section, pigment), primitives in self.parts.items():
            if section not in sections:
                root = bpy.data.objects.new(section, None)
                bpy.context.collection.objects.link(root)
                sections[section] = root
            vertices, polygons, uvs, smoothing = [], [], [], []
            for points, faces, smooth, uv in primitives:
                offset = len(vertices)
                vertices.extend(points)
                p = np.array(points)
                minimum, extent = p.min(axis=0), np.maximum(p.max(axis=0)-p.min(axis=0), .001)
                local = (p-minimum)/extent
                for face in faces:
                    polygons.append(tuple(v+offset for v in face))
                    smoothing.append(smooth)
                    if uv is None:
                        a,b,c = (Vector(points[v]) for v in face[:3])
                        normal = (b-a).cross(c-a)
                        drop = max(range(3), key=lambda axis: abs(normal[axis]))
                        axes = [axis for axis in range(3) if axis != drop]
                        uv_face = [tuple(local[v,axes]) for v in face]
                    else:
                        uv_face = [uv[v] for v in face]
                    if pigment in PIGMENTS:
                        tile = list(PIGMENTS).index(pigment)
                        uv_face = [((tile%4 + .015 + .97*u)/4,(tile//4 + .015 + .97*v)/4)
                                   for u,v in uv_face]
                    uvs.extend(uv_face)
            mesh = bpy.data.meshes.new(f"{section}_{pigment}")
            mesh.from_pydata(vertices, [], polygons)
            mesh.materials.append(bpy.data.materials[pigment])
            mesh.polygons.foreach_set("use_smooth", smoothing)
            mesh.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(uvs).ravel())
            mesh.update()
            obj = bpy.data.objects.new(mesh.name, mesh)
            bpy.context.collection.objects.link(obj)
            obj.parent = sections[section]
        bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB",
                                  export_yup=True, export_draco_mesh_compression_enable=False)


def rosette(s, x, y, z, scale, ceiling=False):
    def transform(u, v, depth):
        return (x+u, y+v, z-depth) if ceiling else (x+u, y-depth, z+v)
    for j in range(8):
        a = TAU*j/8
        points = [transform(scale*r*math.cos(a+t), scale*r*math.sin(a+t), scale*.12)
                  for r,t in ((.18,-.20),(.58,-.23),(1,0),(.58,.23),(.18,.20))]
        s.sweep("Gold", points, [.025*scale,.19*scale,.04*scale,.17*scale,.025*scale], 8)
    s.bead("Gold", transform(0,0,scale*.18), .23*scale)


def hall():
    s = Sculpture()
    s.box("Marble", (0,-1.3,-.17), (18.7,24,.32))
    for j in range(46):
        for i in range(-2,3):
            s.box("Mahogany" if (i+j)%2 else "Walnut",
                  (i*.48, -12.55+j*.493, .005), (.473,.487,.08), .013)
    for x in (-1.36,1.36):
        s.box("Gold", (x,-1.4,.035), (.026,23.5,.015), .003)

    s.box("Verdigris", (0,10.2,6), (18.4,.45,12.1))
    s.box("Walnut", (0,9.85,1.55), (18.1,.23,3.12))
    for x in (-9.22,9.22):
        s.box("Verdigris",(x,-1.5,5.2),(.38,23.5,10.5))
        s.box("Walnut",(x*.98,-1.5,1.42),(.16,23.4,2.85))
        for z, height, material in ((.14,.26,"Walnut"),(2.84,.18,"Mahogany"),
                                    (2.98,.05,"Gold"),(9.7,.40,"Limestone"),
                                    (9.96,.09,"Gold"),(10.24,.37,"Limestone")):
            s.box(material, (x*.978,-1.5,z), (.24,23.5,height))
        for y in np.arange(-11.9,9.4,1.14):
            s.box("Mahogany",(x*.967,y,1.47),(.115,1.04,2.34))
            s.box("Walnut",(x*.950,y,1.47),(.073,.86,2.14))
            s.box("Mahogany",(x*.944,y,1.47),(.037,.72,1.98))
        for y in (-10,-6,-2,2,6,9.6):
            column(s, x*.938, y)
        for y in (-8,-4,0,4,8):
            s.box("Limestone", (x*.975,y,5.86), (.12,2.40,4.15))
            s.box("Verdigris", (x*.963,y,5.86), (.17,2.15,3.89))
            s.box("Gold", (x*.953,y,4.18), (.13,1.76,.04))
            s.bead("LampGlass", (x*.924,y,5.74), .16)
            s.lathe("Brass", (x*.924,y,5.74), (0,0,1),
                    [(-.36,.04),(-.27,.12),(-.21,.12),(-.18,.08),(-.15,.14)])
    for x in (-7.8,-4.7,4.7,7.8):
        column(s,x,9.61)
    for z, h, mat in ((3.,.14,"Gold"),(9.74,.44,"Limestone"),(9.99,.08,"Gold")):
        s.box(mat,(0,9.71,z),(18.2,.26,h))
    s.box("Limestone",(0,9.90,6.96),(8.10,.18,5.32))
    s.box("Verdigris",(0,9.78,6.96),(7.84,.14,5.11))

    for radius, y, z in ((6.7,7.3,.14),(6.4,7.53,.32),(6.05,7.78,.52)):
        s.box("Walnut", (0,y,z),(2*radius,5.35,.29), .11)
        s.box("Gold", (0,y-2.68,z+.09),(2*radius-.17,.034,.028), .004)
    for x in (-3.65,-2.35):
        s.box("Walnut",(x,7.05,1.1),(1.7,1.03,.9),.09)
        s.box("Mahogany",(x,6.49,1.13),(1.53,.14,.67),.055)
        rosette(s,x,6.40,1.16,.19)
    s.box("Mahogany",(-3,6.95,1.64),(3.32,1.36,.2),.074)
    s.box("Leather",(-3,6.95,1.75),(2.9,1.01,.035),.014)
    s.box("Walnut",(-.9,6.38,.91),(.93,.69,.76),.08)
    s.box("Mahogany",(-.9,6.38,1.46),(1.21,.93,.16),.05)
    s.box("Gold",(-.9,6.0,1.48),(.86,.034,.040),.008)
    for x in (-1.24,-.9,-.56):
        rosette(s,x,6.015,1.02,.11)

    for row in range(7):
        base_y, floor = 2.35-row*1.8, row*.16
        for side in (-1,1):
            s.box("Walnut",(side*5.22,base_y-.04,floor/2),(6.9,1.79,.13+floor))
            for i in range(7):
                x = side*(2.02+i*.98)
                y = base_y + .020*(abs(x)-3)**2
                angle = side*.05*(abs(x)-2)
                s.box("Mahogany",(x,y,floor+.49),(1.0,.61,.16),.04,angle)
                s.box("Leather",(x,y+.057,floor+.58),(.91,.46,.105),.033,angle)
                s.box("Walnut",(x,y-.37,floor+.85),(1.0,.095,.70),.03,angle)
                s.box("Mahogany",(x,y-.41,floor+1.18),(1.01,.14,.12),.035,angle)
                s.box("Walnut",(x-side*.45,y,floor+.23),(.092,.59,.47),.025,angle)

    s.section = "Ceiling"

    def roof(u):
        theta = (u-.5)*math.pi
        return 9.16*math.sin(theta), 10.22+3.55*math.cos(theta)

    boundaries = np.linspace(-13.1,10.30,8)
    for start,end in zip(boundaries,boundaries[1:]):
        for j in range(9):
            u0,u1 = j/9,(j+1)/9
            s.grid("Skylight" if j==4 else "Verdigris", 16, 7,
                   lambda u,v: (roof(u0+(u1-u0)*u)[0],start+(end-start)*v,
                                roof(u0+(u1-u0)*u)[1]), flip=True)
            for inset, depth, mat, width in ((.018,.11,"Limestone",.15),(.034,.20,"Gold",.034)):
                path = [(roof(u)[0], y, roof(u)[1]-depth)
                        for y, us in ((start+.17,np.linspace(u0+inset,u1-inset,18)),
                                      (end-.17,np.linspace(u1-inset,u0+inset,18))) for u in us]
                s.loop(mat,path,width)
            x,z = roof((u0+u1)/2)
            if j != 4:
                rosette(s,x,(start+end)/2,z-.12,.33,True)
            else:
                for u in (u0+.04,(u0+u1)/2,u1-.04):
                    x,z = roof(u)
                    s.rod("Brass",(x,start,z-.07),(x,end,z-.07),.028)
                for y in np.linspace(start,end,6):
                    path = [(roof(u)[0],y,roof(u)[1]-.08) for u in np.linspace(u0,u1,12)]
                    s.sweep("Brass",path,[.031]*len(path))
    for y in boundaries:
        for mat, r, drop in (("Limestone",.24,.09),("Gold",.046,.28)):
            path = [(roof(u)[0],y,roof(u)[1]-drop) for u in np.linspace(0,1,76)]
            s.sweep(mat,path,[r]*len(path),12)
    s.export("burlington_hall")


def column(s, x, y):
    for z, w, h in ((.29,.90,.46),(3.12,.95,.35),(3.35,.79,.10),(8.77,.89,.15),(9.43,1.15,.25)):
        s.box("Limestone",(x,y,z),(w,w,h),.064)
    s.lathe("Limestone",(x,y,0),(0,0,1),
            [(3.38,.39),(3.44,.43),(3.57,.33),(4,.335),(7.9,.295),(8.65,.279),(8.74,.35)],96,24)
    for ring,z in enumerate((8.91,9.10)):
        for j in range(12):
            t = TAU*(j+.5*ring)/12
            path = [(x+r*math.cos(t), y+r*math.sin(t), z+dz)
                    for r,dz in ((.28,-.14),(.33,-.04),(.44,.06),(.50,.11),(.43,.20))]
            s.sweep("Gold" if ring else "Limestone",path,[.035,.069,.076,.051,.017],8)
    for dx in (-.35,.35):
        for dy in (-.35,.35):
            s.bead("Limestone",(x+dx,y+dy,9.22),.16)


def portrait():
    s = Sculpture()
    # Mounted in the centre of the front wall. The canvas faces the aisle.
    s.box("Walnut",(0,9.55,7.04),(4.07,.23,4.63),.14)
    s.grid("Oil on canvas", 1, 1, lambda u,v: (-1.58+3.16*u,9.384,5.10+3.91*v))
    for j, radius in enumerate((.115,.08,.12,.040,.075,.047)):
        w,h, y = 1.61+j*.086,1.99+j*.079,9.33+(.045 if j in (2,4) else 0)
        path = []
        for corner in range(4):
            a = corner*math.pi/2
            cx,cz = math.copysign(w-.14,math.cos(a+.5)), math.copysign(h-.14,math.sin(a+.5))
            path.extend((cx+.14*math.cos(t),y,7.055+cz+.14*math.sin(t))
                        for t in np.linspace(a,a+math.pi/2,28))
        s.loop("Gold",path,radius,14)
    for side in (-1,1):
        for i in range(25):
            z = 5.05+i*.169
            for dz in (-.035,.035):
                s.sweep("Gold",[(side*(1.89+dx),9.21-depth,z+dz+rise) for dx,depth,rise in
                                ((-.045,0,-.05),(.02,.035,0),(.10,.015,.075),(.075,.02,.11))],
                        [.019,.044,.035,.009],10)
        for i in range(23):
            x = -1.74+i*.158
            s.bead("Gold",(x,9.225,7.055+side*2.24),.054)
        for x in (-1.91,1.91):
            rosette(s,x,9.23,7.055+side*2.17,.29)
    for side in (-1,1):
        path = [(side*(.30+.48*t)*math.cos(TAU*1.1*t),9.22,9.45+.25*math.sin(TAU*t))
                for t in np.linspace(0,1,65)]
        s.sweep("Gold",path,[.055+.026*math.sin(math.pi*t) for t in np.linspace(0,1,65)],14)
    rosette(s,0,9.2,9.41,.34)
    s.box("Brass",(0,9.20,4.69),(1.05,.096,.22),.046)
    s.export("newton_portrait")


def lantern():
    s = Sculpture()
    for angle in (.4,.4+TAU/3,.4+2*TAU/3):
        x,y = math.cos(angle), math.sin(angle)
        start,end = (x*.68,y*.68,.08),(x*.19,y*.19,1.50)
        s.rod("Mahogany",start,end,.073,36,6)
        p,q = Vector(start),Vector(end)
        for a,b in ((0,.085),(.62,.68),(.93,1)):
            s.rod("Brass",p.lerp(q,a),p.lerp(q,b),.085,32)
        s.rod("Brass",(x*.04,y*.04,1.02),(x*.39,y*.39,.96),.022,16)
    s.lathe("Brass",(0,0,0),(0,0,1),[(1.43,.18),(1.49,.24),(1.54,.28),(1.58,.28)],80)
    s.box("Mahogany",(0,-.03,1.63),(.67,1.29,.16),.056)
    s.box("Mahogany",(0,-.28,1.99),(.65,.84,.65),.064)
    for x in (-.329,.329):
        s.box("Brass",(x,-.28,2),(.036,.57,.46),.016)
        s.box("Walnut",(x*1.069,-.28,2),(.03,.51,.4),.014)
        for i in range(8):
            s.box("Brass",(x*1.13,-.28,1.86+i*.04),(.028,.302,.013),.004)
        for y in (-.56,-.01):
            for z in (1.77,2.22):
                s.bead("Brass",(x*1.13,y,z),.027)
    s.lathe("Brass",(0,-.31,2.27),(0,0,1),
            [(0,.26),(.08,.25),(.12,.185),(.36,.167),(.43,.22),(.48,.248),(.51,.22),(.54,.172)],96)
    for j in range(24):
        t=TAU*j/24
        s.rod("Iron",(.225*math.cos(t),-.31+.225*math.sin(t),2.735),
              (.21*math.cos(t),-.31+.21*math.sin(t),2.768),.014,10)
    for x in (-.185,.185):
        s.rod("Brass",(x,-.03,1.76),(x,.91,1.76),.035,40)
        for i in range(24):
            s.box("Brass",(x,.11+i*.027,1.804),(.055,.015,.028),.004)
    for z,r,front in ((2.18,.192,.93),(1.90,.126,.69)):
        profile = [(-.15,.11),(-.09,.17),(0,.19),(.08,.17),(.14,.16),(.17,.191),(.19,.191),
                   (.21,.174),(.26,.171),(.29,.198),(.32,.20),(.35,.189),(.39,.192),
                   (.42,.208),(.45,.21),(.46,.18),(.455,.147),(.428,.146)]
        s.lathe("Brass",(0,front-.46,z),(0,1,0),[(t,v*r/.192) for t,v in profile],104)
        s.lathe("LampGlass" if z>2 else "Optic",(0,front-.030,z),(0,1,0),
                [(.012*math.cos(t),r*.77*math.sin(t)+.0004) for t in np.linspace(math.pi/2,0,17)],104)
        for j in range(56):
            t=TAU*j/56
            s.rod("Brass",(1.01*r*math.cos(t),front-.16,z+1.01*r*math.sin(t)),
                  (1.01*r*math.cos(t),front-.13,z+1.01*r*math.sin(t)),.009,8)
    s.lathe("Brass",(-.38,.51,1.87),(1,0,0),[(0,.053),(.04,.073),(.12,.069),(.16,.043)],72,36)
    for x in (-.25,.25):
        s.box("Brass",(x,.16,2.12),(.040,.075,.57),.014)
    s.box("Brass",(0,.16,2.416),(.54,.075,.041),.012)
    s.box("Brass",(0,.16,1.835),(.54,.075,.041),.012)
    s.box("Optic",(0,.16,2.16),(.47,.021,.48),.013)
    s.box("Mahogany",(.32,.16,2.35),(.17,.081,.091),.020)
    s.export("brass_lantern")


def screen():
    s = Sculpture()
    for x in (-2.83,2.83):
        s.box("Walnut",(x,.155,1.85),(.13,.14,3.72),.036)
        s.box("Walnut",(x,.115,.08),(.59,.67,.16),.066)
        s.bead("Brass",(x,.155,3.82),.110)
    for z in (.55,3.48):
        s.lathe("Mahogany",(0,0,z),(1,0,0),
                [(-2.89,.08),(-2.82,.12),(-2.68,.11),(2.68,.11),(2.82,.12),(2.89,.08)],100)
        for x in (-2.85,2.85):
            s.lathe("Brass",(x,0,z),(1,0,0),[(-.06,.085),(-.03,.125),(.03,.125),(.06,.085)],56)

    def drape(u,v):
        side = 2*u-1
        edge = abs(side)**10
        return (side*(2.69-.017*math.sin(math.pi*v)),
                .015+.008*math.sin(19*u+2*v)+edge*.038*math.sin(35*u+v*4),
                .60+2.83*v+.024*edge*math.sin(math.pi*v))
    s.grid("Linen",94,84,drape)
    for side in (-1,1):
        points = [(side*(2.83+.093*math.sin(t*TAU*.6)), -.02+.04*math.sin(t*TAU),
                   3.5-2.32*t) for t in np.linspace(0,1,85)]
        s.sweep("Brass",points,[.014]*len(points),12,5)
        x,y,z = points[-1]
        s.lathe("Gold",(x,y,z),(0,0,1),[(-.17,.07),(-.13,.055),(-.09,.042),(-.03,.025),(0,.02)],48)
    s.export("linen_screen")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    OUT.mkdir(exist_ok=True)
    # Parent keeps all temporary bakes inside the showcase.
    with tempfile.TemporaryDirectory(prefix=".bake-", dir=OUT) as tmp:
        bake_materials(Path(tmp))
        for build in (hall, portrait, lantern, screen):
            build()
    print("ACT5 built", " ".join(f"{p.name}={os.path.getsize(p)}" for p in sorted(OUT.glob("*.glb"))))
