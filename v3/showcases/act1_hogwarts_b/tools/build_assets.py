"""Bake the original materials and export the four Cambridge tower models."""
import math
from pathlib import Path
import random

import bpy
import numpy as np
from mathutils import Vector

OUT = Path(__file__).resolve().parents[1] / "assets"
TAU = math.tau
Z = Vector((0, 0, 1))
rng = random.Random(1915)


def material(name, rgb, metal=0.0, rough=0.6, glow=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    if glow:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = glow
    return mat


def bake_material(name, colors, kind, metal, rough):
    """Sample a seamless material field into 2K base color, normal and packed MR."""
    size = 2048
    row = np.arange(size, dtype=np.float32) * (TAU / size)
    u, v = row[None, :], row[:, None]
    grain = (np.sin(149*u + 83*v) + np.sin(97*u - 127*v) + np.cos(71*u + 173*v))/3
    clouds = (np.sin(3*u + 2*v) + np.cos(7*u - 3*v) + np.sin(13*u + 11*v)) / 3
    if kind == 1:
        height = (0.28*clouds + 0.22*np.sin(37*u + 53*v + 2*clouds)
                  + 0.13*np.sin(134*u - 61*v) + 0.09*grain)
    elif kind == 2:
        height = (0.32*clouds + 0.08*np.cos(215*v + 2*np.sin(4*u))
                  + 0.07*np.cos(73*v - 3*u) + 0.025*grain)
    else:
        rings = 25*v + 2*np.sin(3*u + 4*v) + 1.3*np.cos(2*u - 2*v)
        height = 0.28*np.sin(rings) + 0.16*np.sin(4*rings) + 0.05*grain
    tint = np.rint(np.clip(0.49 + height * 0.78 + clouds * 0.24, 0, 1)*24)/24
    low, high = (np.array(color, dtype=np.float32) for color in colors)
    color = low + tint[:, :, None] * (high - low)
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * (0.6 if kind == 1 else 0.35)
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * (0.6 if kind == 1 else 0.35)
    norm = np.sqrt(dx**2 + dy**2 + 1)
    normal = np.stack((0.5 - dx/norm/2, 0.5 - dy/norm/2, 0.5 + 0.5/norm), axis=2)
    packed = np.stack((np.ones_like(height), np.clip(rough + 0.18*height, 0, 1),
                       np.clip(metal - 0.12*height, 0, 1)), axis=2)
    packed = np.rint(packed*63)/63

    mat = material(name, (0.3, 0.3, 0.3))
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    maps = (("Base Color", color, "sRGB"), ("Normal", normal, "Non-Color"),
            ("Metallic Roughness", packed, "Non-Color"))
    for label, pixels, space in maps:
        image = bpy.data.images.new(f"{name} {label} 2K", width=size, height=size)
        image.colorspace_settings.name = space
        rgba = np.ones((size, size, 4), dtype=np.float32)
        rgba[:, :, :3] = pixels
        image.pixels.foreach_set(rgba.ravel())
        image.pack()
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = image
        if label == "Base Color":
            links.new(texture.outputs["Color"], bsdf.inputs[label])
        elif label == "Normal":
            normal_map = nodes.new("ShaderNodeNormalMap")
            links.new(texture.outputs["Color"], normal_map.inputs["Color"])
            links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
        else:
            separate = nodes.new("ShaderNodeSeparateColor")
            links.new(texture.outputs["Color"], separate.inputs["Color"])
            links.new(separate.outputs["Green"], bsdf.inputs["Roughness"])
            links.new(separate.outputs["Blue"], bsdf.inputs["Metallic"])
    return mat


class Model:
    """Batch the small architectural details into one mesh per finish."""

    def __init__(self):
        self.batches = {}

    def add(self, mat, points, faces, uv=None, smooth=False):
        vertices, polygons, coords, shading = self.batches.setdefault(mat, ([], [], [], []))
        start = len(vertices)
        vertices.extend(points)
        for face in faces:
            if uv is None:
                a, b, c = (Vector(points[i]) for i in face[:3])
                normal = (b-a).cross(c-a)
                drop = max(range(3), key=lambda i: abs(normal[i]))
                mapped = [tuple(points[i][axis] * 0.63 for axis in range(3) if axis != drop)
                          for i in face]
            else:
                mapped = [uv[i] for i in face]
            for end in range(2,len(face)):
                indices = (0,end-1,end)
                polygons.append(tuple(start+face[i] for i in indices))
                coords.extend(mapped[i] for i in indices)
                shading.append(smooth)

    def block(self, center, size, mat, angle=0.0, bevel=0.025):
        x, y, z = (dimension/2 for dimension in size)
        b = min(bevel, x*0.38, y*0.38, z*0.38)
        c, s = math.cos(angle), math.sin(angle)
        points = []
        for inset, h in ((b, -z), (0, -z+b), (0, z-b), (b, z)):
            w, d, k = x-inset, y-inset, b*0.66
            for u, v in ((-w+k, -d), (w-k, -d), (w, -d+k), (w, d-k),
                         (w-k, d), (-w+k, d), (-w, d-k), (-w, -d+k)):
                points.append((center[0]+u*c-v*s, center[1]+u*s+v*c, center[2]+h))
        faces = [tuple(reversed(range(8))), tuple(range(24, 32))]
        faces += [(8*r+i, 8*r+(i+1)%8, 8*(r+1)+(i+1)%8, 8*(r+1)+i)
                  for r in range(3) for i in range(8)]
        self.add(mat, points, faces)

    def sweep(self, path, radius, mat, sides=12, guide=Z, closed=False, squash=1.0):
        points, uv = [], []
        for i, point in enumerate(path):
            before = path[(i-1) % len(path)] if closed or i else point
            after = path[(i+1) % len(path)] if closed or i < len(path)-1 else point
            axis = (after-before).normalized()
            side = axis.cross(guide).normalized()
            up = axis.cross(side)
            for j in range(sides+1):
                angle = TAU*j/sides
                points.append(point + radius*(math.cos(angle)*side + squash*math.sin(angle)*up))
                uv.append((j/sides, i/max(len(path)-1, 1)))
        stride = sides+1
        faces = [(i*stride+j, i*stride+j+1, ((i+1)%len(path))*stride+j+1,
                  ((i+1)%len(path))*stride+j)
                 for i in range(len(path) if closed else len(path)-1) for j in range(sides)]
        self.add(mat, points, faces, uv, True)

    def profile(self, a, b, rings, mat, sides=32):
        """Turn a radial profile about an arbitrary axis, including stepped bevels."""
        a, b = Vector(a), Vector(b)
        axis = (b-a).normalized()
        guide = Z if abs(axis.z) < 0.9 else Vector((1, 0, 0))
        side = axis.cross(guide).normalized()
        up = axis.cross(side)
        points, uv = [], []
        for index, (axial, radius) in enumerate(rings):
            for j in range(sides+1):
                theta = TAU*j/sides
                points.append(a + (b-a)*axial + radius*(side*math.cos(theta) + up*math.sin(theta)))
                uv.append((j/sides, index/(len(rings)-1)))
        stride = sides+1
        faces = []
        for i in range(len(rings)-1):
            for j in range(sides):
                a, b = i*stride+j, (i+1)*stride+j
                if rings[i][1] <= 1e-7:
                    faces.append((a,b+1,b))
                elif rings[i+1][1] <= 1e-7:
                    faces.append((a,a+1,b))
                else:
                    faces.append((a,a+1,b+1,b))
        self.add(mat, points, faces, uv, True)

    def rod(self, a, b, r, mat, sides=16):
        rings = [(0,0),(0,r),(1,r),(1,0)]
        if r >= .05:
            rings = [(0,0),(0,r*.85),(.08,r),(.92,r),(1,r*.85),(1,0)]
        self.profile(a,b,rings,mat,sides)

    def ring(self, center, radius, thickness, mat, u=(1, 0, 0), v=(0, 1, 0),
             steps=96, sides=12):
        center, u, v = Vector(center), Vector(u), Vector(v)
        path = [center + radius*(u*math.cos(TAU*i/steps) + v*math.sin(TAU*i/steps))
                for i in range(steps)]
        self.sweep(path, thickness, mat, sides, u.cross(v), True)

    def sphere(self, center, radius, mat, sides=32):
        c = Vector(center)
        latitudes = min(20, max(6, round(radius*42)))
        rings = [((1-math.cos(math.pi*i/latitudes))/2, radius*math.sin(math.pi*i/latitudes))
                 for i in range(latitudes+1)]
        self.profile(c-Z*radius, c+Z*radius, rings, mat, sides)

    def export(self, filename):
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete(use_global=False)
        for mat, (points, faces, uv, smooth) in self.batches.items():
            mesh = bpy.data.meshes.new(mat.name)
            mesh.from_pydata(points, [], faces)
            mesh.polygons.foreach_set("use_smooth", smooth)
            if any(node.type == "TEX_IMAGE" for node in mat.node_tree.nodes):
                mesh.uv_layers.new().uv.foreach_set("vector", [value for pair in uv for value in pair])
            mesh.update()
            obj = bpy.data.objects.new(mat.name, mesh)
            bpy.context.collection.objects.link(obj)
            mesh.materials.append(mat)
        bpy.ops.export_scene.gltf(filepath=str(OUT / (filename + ".glb")), export_format="GLB",
                                  export_animations=False, export_image_format="WEBP", export_image_quality=92)
        print(f"Built {filename}", flush=True)


def angle_points(center, radius, steps, start=0, end=TAU, u=(1, 0, 0), v=(0, 1, 0)):
    center, u, v = Vector(center), Vector(u), Vector(v)
    return [center + radius*(u*math.cos(t) + v*math.sin(t))
            for t in (start+(end-start)*i/steps for i in range(steps+1))]


def cog(model, center, radius, depth, teeth, mat, axis=Z):
    axis, center = Vector(axis), Vector(center)
    guide = Z if abs(axis.z) < .9 else Vector((1, 0, 0))
    u = axis.cross(guide).normalized()
    v = axis.cross(u)
    outer = []
    for tooth in range(teeth):
        for fraction, radial in ((0.0, 0.84), (0.22, 1.0), (0.58, 1.0), (0.8, 0.84)):
            angle = TAU*(tooth+fraction)/teeth
            outer.append((u*math.cos(angle)+v*math.sin(angle))*radius*radial)
    size = len(outer)
    points = [center + radial*scale + axis*offset for scale, offset in
              ((1, -depth/2), (1, depth/2), (0.52, depth/2), (0.52, -depth/2)) for radial in outer]
    faces = [(r*size+i, r*size+(i+1)%size, ((r+1)%4)*size+(i+1)%size, ((r+1)%4)*size+i)
             for r in range(4) for i in range(size)]
    model.add(mat, points, faces)
    for i in range(6):
        angle = TAU*i/6
        spoke = (u*math.cos(angle)+v*math.sin(angle))*radius
        model.rod(center + spoke*0.16, center + spoke*0.74, depth*0.50, mat)
    model.rod(center-axis*depth, center+axis*depth, radius*0.18, mat, 32)


def bench_lamp(model, p, shade, brass, amber, jade):
    model.profile(p, p+Z*0.16, [(0, 0), (0, .24), (.33, .24), (.55, .20),
                                (.8, .16), (1, .09), (1, 0)], brass, 48)
    path = [p+Vector((0, .18*math.sin(t*math.pi), .1+.54*t)) for t in np.linspace(0, 1, 24)]
    model.sweep(path, 0.027, brass, 12, Vector((1, 0, 0)))
    lantern = p+Z*.52
    model.sphere(lantern, .066, amber)
    model.profile(p+Z*.51, p+Z*.79, [(0, .29), (.12, .29), (.34, .26), (.75, .15),
                                     (.94, .095), (1, .04), (1, 0)], shade, 64)
    model.ring(p+Z*.522, .29, .015, brass, steps=64)
    model.sphere(p+Z*.80, .043, jade, 20)


def lancet(u, half, spring, crown):
    offset = ((crown-spring)**2-half**2)/(2*half)
    radial = half+offset
    return spring+math.sqrt(max(0, radial**2-(abs(u)+offset)**2))


def build_tower(m):
    tower = Model()
    front_r, span = 8.32, 8.32*math.tan(math.pi/8)
    window_centers = (-1.48, 1.48)
    half, sill, spring, crown = 1.19, 5.16, 9.18, 12.32
    panel_z, apex = 12.74, 17.16
    roof_in = 2.16
    stone, brass, iron, oak = (m[k] for k in ("stone", "brass", "iron", "oak"))
    edge, wall, shadow = (m[k] for k in ("trim", "wall", "shadow"))
    amber, snow = m["amber"], m["snow"]

    for bay in range(8):
        angle = bay * TAU/8
        n = Vector((math.sin(angle), -math.cos(angle), 0))
        tangent = Vector((math.cos(angle), math.sin(angle), 0))

        def p(u, z, radial=front_r):
            return n*radial + tangent*u + Z*z

        def slab(left, right, bottom, top, mat, radial=front_r, thick=.36):
            tower.block(p((left+right)/2, (top+bottom)/2, radial),
                        (right-left, thick, top-bottom), mat, angle)

        # Staggered limestone courses below the lancet openings.
        for row in range(10):
            z = row*.51
            joints = [-span-.06] + [-span+.88*(i+.5*(row%2)) for i in range(1, 8)
                                    if -span+.88*(i+.5*(row%2)) < span-.21] + [span+.06]
            for a, b in zip(joints, joints[1:]):
                slab(a+.012, b-.012, z, z+.487, stone if rng.random() < .27 else wall)
        for h, protrusion, width in ((.20, .24, .26), (3.78, .29, .20), (4.16, .18, .24),
                                       (5.07, .32, .20), (12.59, .30, .24), (12.83, .35, .16)):
            slab(-span, span, h-width/2, h+width/2, edge, front_r-protrusion, .32)

        joints = [-span, window_centers[0]-half, window_centers[0]+half,
                  window_centers[1]-half, window_centers[1]+half, span]
        for a, b in zip(joints[::2], joints[1::2]):
            for row in range(14):
                z = sill+(panel_z-sill)*row/14
                slab(a-.032, b+.032, z, z+(panel_z-sill)/14-.014, stone)

        for center_u in window_centers:
            outline = [-half+2*half*i/32 for i in range(33)]
            for a, b in zip(outline, outline[1:]):
                za, zb = lancet(a, half, spring, crown), lancet(b, half, spring, crown)
                pts = [p(center_u+a, za, r) for r in (front_r-.18, front_r+.24)]
                pts += [p(center_u+b, zb, r) for r in (front_r-.18, front_r+.24)]
                pts += [p(center_u+u, panel_z+.02, r) for u in (a,b)
                        for r in (front_r-.18, front_r+.24)]
                tower.add(stone, pts, [(4,6,2,0), (3,7,5,1), (2,3,1,0)])
            for offset, rib, mat, d in ((.055,.11,edge,-.22), (.14,.085,stone,-.34),
                                          (.21,.048,edge,-.45), (.013,.032,iron,.02)):
                width = half+offset
                arch = [p(center_u+u, lancet(u,width,spring,crown+offset*1.84), front_r+d)
                        for u in (outline_i*width/half for outline_i in outline)]
                arch.insert(0, p(center_u-width,sill-.04,front_r+d))
                arch.append(p(center_u+width,sill-.04,front_r+d))
                tower.sweep(arch,rib,mat,12,n)
            for u in (-.78, -.39, 0, .39, .78):
                tower.rod(p(center_u+u,sill), p(center_u+u,lancet(u,half,spring,crown)-.13),
                          .026 if u else .054, iron, 10)
            for row in range(8):
                h = sill+.53*row
                tower.rod(p(center_u-half,h),p(center_u+half,h),.023,iron,8)
                for sign in (-1,1):
                    u = center_u+sign*.97
                    pts = [p(u-.145,h+.031),p(u+.145,h+.031),p(u+.145,h+.5),p(u-.145,h+.5)]
                    tower.add(m["glass"][(row+bay+(sign>0))%4], pts, [(3,2,1,0)])
            top_center = p(center_u,9.82)
            tower.ring(top_center,.53,.029,iron,tangent,Z,40,8)
            for i in range(8):
                t = TAU*i/8
                pos = top_center + .32*(tangent*math.cos(t)+Z*math.sin(t))
                tower.ring(pos,.16,.017,brass,tangent,Z,20,6)
                tile = [pos+.135*(tangent*math.cos(t+TAU*j/8)+Z*math.sin(t+TAU*j/8))
                        for j in range(8)]
                tower.add(m["glass"][i%4],tile,[tuple(reversed(range(8)))])
            slab(center_u-half-.18, center_u+half+.18, sill-.135,sill+.02,snow,front_r+.43,.38)

        corner = p(span,0,front_r-.10)
        for dz, width, depth, mat in ((.36,.98,.82,shadow),(.86,.84,.30,edge),
                                      (4.07,.84,.32,edge),(12.36,.87,.37,edge),(12.65,1.03,.23,stone)):
            tower.block(corner+Z*dz,(width,width,depth),mat,angle+.39,.08)
        for i in range(3):
            base = corner + (n*(i%2)-tangent*(i//2))*.23
            tower.rod(base+Z*.80,base+Z*12.53,.21 if i==0 else .13,stone,16)
        for h in (1.10,4.30,11.98,12.16,12.47):
            tower.ring(corner+Z*h,.43,.051,edge,steps=24,sides=8)

        # The oak and wrought iron balcony is supported by stone corbels.
        inner = 5.28 if bay == 7 else 6.61
        deck_width = front_r-inner-.13
        for j in range(17):
            u = -span+(j+.5)*2*span/17
            slab(u-.194,u+.194,4.04,4.22,oak,inner+deck_width/2,deck_width)
        end = (6.61 if bay == 7 else inner)*math.tan(math.pi/8)
        for z, width, mat in ((4.14,.108,iron),(4.32,.045,iron),(5.27,.053,iron),(5.37,.075,oak)):
            tower.rod(p(-end,z,inner),p(end,z,inner),width,mat,12)
        for j in range(16):
            u = -end + j*2*end/16
            tower.rod(p(u,4.24,inner),p(u,5.36,inner),.025 if j%5 else .05,iron,12)
            if j < 15:
                tower.ring(p(u+end/15,4.78,inner),.138,.015,iron,tangent,Z,20,6)
            if j%5==0:
                tower.sphere(p(u,5.40,inner),.075,brass,12)
                tower.rod(p(u,3.33,8.02),p(u,4.06,inner),.105,iron,12)
        if bay == 7:
            for sign in (-1,1):
                for level, mat in ((4.32,iron),(5.27,iron),(5.37,oak)):
                    tower.rod(p(sign*end,level,inner),p(sign*end,level,6.61),.051,mat,12)
                tower.rod(p(sign*end,4.24,inner),p(sign*end,5.37,inner),.051,iron,12)

        # Ribbed vault webs meet the inner edge of the riveted oculus.
        def vault(t, u):
            outer = p(u,0)
            direction = outer.normalized()
            xy = outer.lerp(direction*roof_in,t**1.56)
            return xy+Z*(panel_z+(apex-panel_z)*t+.25*math.sin(math.pi*t)*(1-abs(u/span)))

        for i in range(18):
            a, b = i/18, (i+1)/18
            pts = [vault(t,-span+2*span*j/12) for t in (a,b) for j in range(13)]
            tower.add(wall if i%3 else stone,pts,[(j+13,j+14,j+1,j) for j in range(12)])
        for u, radius, mat in ((span,.27,stone),(span-.19,.10,edge),(0,.12,edge),(-span+.26,.065,stone)):
            path = [vault(i/38,u)-Z*.08 for i in range(39)]
            tower.sweep(path,radius,mat,16,tangent)
            for i in range(3,37,4):
                direction = (path[i+1]-path[i-1]).normalized()
                tower.rod(path[i]-direction*.037,path[i]+direction*.037,radius*1.12,edge,14)

        for z, size in ((12.75,.11),(12.91,.052)):
            cornice = [p(u,z,7.87+.18*(u/span)**2) for u in np.linspace(-span,span,25)]
            tower.sweep(cornice,size,brass,12)
        for j in range(12):
            u = (j-5.5)*.53
            disk = p(u,12.79,7.735+.18*(u/span)**2)
            tower.ring(disk,.15,.019,brass,tangent,Z,18,8)
            zodiac_mark(tower,disk,tangent,Z,j,brass,.104)

        if bay % 2 == 1:
            for h in (2.43, 6.5):
                base = p(0,h,7.84)
                tower.rod(base-n*.20,base+n*.47,.071,iron,12)
                tower.rod(base,base+Z*.105,.165,brass,24)
                tower.profile(base+Z*.43,base+Z*.57,[(0,0),(0,.215),(.28,.214),
                              (.8,.128),(1,.075),(1,0)],brass,24)
                tower.sphere(base+Z*.26,.12,amber,24)
                for u in range(6):
                    theta = TAU*u/6
                    radial = Vector((math.cos(theta),math.sin(theta),0))
                    tower.rod(base+radial*.12,base+Z*.5+radial*.13,.015,iron,8)

    for r,z,size,mat in ((2.05,17.18,.15,iron),(2.04,17.04,.054,brass),
                          (2.32,17.14,.16,brass),(2.59,17.18,.115,iron),(2.68,17.29,.06,brass)):
        tower.ring((0,0,z),r,size,mat,steps=128)
    for i in range(56):
        a = TAU*i/56
        tower.sphere((2.41*math.cos(a),2.41*math.sin(a),17.04),.071,iron,12)
    for sector in range(4):
        a = TAU*sector/4+.39
        u = Vector((math.cos(a),math.sin(a),0))
        v = Z.cross(u)
        # The four iris shutters are visibly parked outside the open aperture.
        pts = [u*r + v*d + Z*(17.12+rise) for r,d,rise in
               ((2.16,-.41,0),(2.89,-1.04,.36),(3.7,-.65,.33),(3.52,.58,.2),(2.33,.39,0))]
        tower.add(iron,pts,[(4,3,2,1,0)])
        for b,c in zip(pts,pts[1:]+pts[:1]):
            tower.rod(b,c,.049,brass,12)
        hanger = u*1.98+Z*17.15
        end = u*.25+Z*12.21
        for j in range(19):
            q = hanger.lerp(end,j/19)
            side = u if j%2 else v
            loop = [q+side*.105*math.cos(TAU*k/20)+Z*.179*math.sin(TAU*k/20) for k in range(20)]
            tower.sweep(loop,.032,brass,8,Z.cross(side),True)
    tower.ring((0,0,12.17),.31,.101,iron,steps=44)
    tower.rod((0,0,11.87),(0,0,12.31),.19,brass,32)

    # The meridian is inlaid in a worn, tiled stone floor.
    for row in range(-13,14):
        for col in range(-13,14):
            x,y = (col+.5*(row%2))*.68,row*.68
            if max(abs(x),abs(y),(abs(x)+abs(y))/math.sqrt(2)) >= 8.02:
                continue
            finish = m["floor"][(row*7+col*11)%4]
            tower.block((x,y,-.12),(.655,.655,.23),finish,bevel=.016)
    for r, thickness in ((1.18,.025),(1.30,.015),(2.19,.023),(2.36,.033),(3.58,.022)):
        tower.ring((0,0,.002),r,thickness,brass,steps=112,sides=8)
    for i in range(72):
        a = TAU*i/72
        tower.rod((2.21*math.cos(a),2.21*math.sin(a),.013),
                  ((2.6 if i%6==0 else 2.34)*math.cos(a),
                   (2.6 if i%6==0 else 2.34)*math.sin(a),.013),.015,brass,8)

    # Tight spiral rises to the northeast landing.
    stair = Vector((5.12,3.27,0))
    start = math.atan2(stair.y,stair.x)-TAU*1.16
    tower.rod(stair,stair+Z*5.36,.105,iron,24)
    rails = []
    for i in range(25):
        a, h = start+TAU*1.16*i/24, .17+4.02*i/24
        r = Vector((math.cos(a), math.sin(a), 0))
        stair_center = stair+Z*h
        tower.block(stair_center+r*.76,(1.39,.38,.123),oak,a)
        tower.rod(stair_center+r*.27,stair_center+r*1.41,.048,iron,12)
        outer = stair_center+r*1.38
        tower.rod(outer,outer+Z*.93,.026,iron,10)
        rails.append(outer+Z*.93)
        if i%4==0:
            tower.sphere(outer+Z*.93,.055,brass,12)
    tower.sweep(rails,.052,brass,12)
    build_cambridge(tower,m)
    tower.export("tower")


def zodiac_mark(model, center, u, v, index, mat, size):
    # Original engraving paths for Aries through Pisces on a 0–8 grid.
    paths = (
        ("40536476684728261524",),
        ("4322314142536343","22637578181622"),
        ("07677787","00607080","2720","6760"),
        ("178786765615272717","7181818070602011122271"),
        ("42120203142434434245566878675654504030",),
        ("08062420363946405057685561403020",),
        ("0787","0181","025262544435262202"),
        ("0806252036384740505765646352757870",),
        ("1167","1654","476787877684","6727"),
        ("181524234755616370716252405060",),
        ("06827666564636261606","04807464544434241404"),
        ("173634332120","576674736160","0484"),
    )
    for path in paths[index%12]:
        points = [center + size*((int(x)-4)*u+(int(y)-4)*v)/4
                  for x,y in zip(path[::2],path[1::2])]
        points = [point for i,point in enumerate(points) if i==0 or point != points[i-1]]
        model.sweep(points,.009,mat,6,u.cross(v))


def build_orrery(m):
    model = Model()
    brass, rim, ink, core = (m[k] for k in ("brass","gold","iron","sun"))
    y = Vector((0,1,0))
    bands = (
        (3.22, Vector((1,0,0)), Vector((0,.42,.907)).normalized()),
        (2.86, Vector((.88,.47,0)).normalized(), Vector((-.272,.510,.816)).normalized()),
        (2.48, Vector((1,0,0)), Vector((0,.95,-.31)).normalized()),
        (1.83, Vector((.93,-.367,0)).normalized(), Vector((.34,.861,.378)).normalized()),
    )
    for index,(radius,u,v) in enumerate(bands):
        normal = u.cross(v).normalized()
        model.profile(-normal*.15,normal*.15,[(0,radius-.117),(0,radius+.035),
                      (.15,radius+.071),(.84,radius+.071),(1,radius+.035),(1,radius-.117),
                      (0,radius-.117)],brass,128)
        for sign in (-1,1):
            model.ring(normal*(sign*.146),radius+.008,.027,rim,u,v,128,10)
            model.ring(normal*(sign*.146),radius-.101,.015,ink,u,v,128,8)
        for step in range(96):
            theta = TAU*step/96
            r = u*math.cos(theta)+v*math.sin(theta)
            tangent = -u*math.sin(theta)+v*math.cos(theta)
            model.rod(r*(radius+.074)-normal*.105,r*(radius+.074)+normal*(.10 if step%8==0 else .018),
                      .012 if step%8==0 else .007,ink,8)
            if step%8==0:
                zodiac_mark(model,r*(radius+.078)+normal*.065,tangent,normal,step//8,rim,.081)
                model.sphere(r*(radius+.08)-normal*.115,.035,rim,12)
        for sign in (-1,1):
            end = u*radius*sign
            cog(model,end,.31+.06*(index==0),.095,20,rim,u)
            model.sphere(end+u*.135*sign,.137,ink,22)

    model.rod((0,0,-2.86),(0,0,3.38),.088,ink,24)
    for h, r in ((-2.74,.24),(-1.67,.34),(-.94,.51),(.94,.48),(1.51,.37),(2.62,.32),(3.23,.23)):
        cog(model,Z*h,r,.118,24,brass)
    model.sphere((0,0,0),.56,core,64)
    for sign in (-1,1):
        model.ring(Z*sign*.26,.54,.072,rim,steps=64)
    for i in range(8):
        a = TAU*i/8
        axis = Vector((math.cos(a),math.sin(a),0))
        model.ring((0,0,0),.66,.028,brass,axis,Z,steps=40,sides=8)

    for i,(a,r,h,planet,size) in enumerate(((.30,2.41,-.38,"earth",.264),
            (2.34,2.77,.38,"jupiter",.380),(4.43,2.19,.47,"mars",.208),(5.88,1.42,-.80,"ivory",.146))):
        u = Vector((math.cos(a),math.sin(a),0))
        center = u*r+Z*h
        model.rod(Z*h,center,.029,rim,16)
        model.rod(center-Z*.32,center+Z*.26,.025,ink,14)
        model.sphere(center,size,m[planet],48)
        if i==1:
            for j in range(3):
                model.ring(center,.48+j*.042,.014,brass,u,(.1,.89,.44),steps=56,sides=8)
        if i==0:
            model.ring(center,.41,.012,brass,u,Z,steps=46,sides=8)
            model.sphere(center+u*.34+Z*.23,.071,m["ivory"],20)
        model.sphere(-u*(r*.43)+Z*h,.13,brass,24)
    model.export("orrery")


def build_refractor(m):
    model = Model()
    brass, rim, iron, oak = (m[k] for k in ("brass","gold","iron","oak"))
    base = Vector((3.20,-.42,0))
    pivot = base+Z*2.71
    aim = (Vector((1.37,.25,17.2))-pivot).normalized()
    cross = Vector((.0,1,.0))
    for a,b,r,mat in ((0,.16,.85,iron),(.15,.34,.72,oak),(.32,.43,.79,brass),(.41,.59,.58,iron)):
        model.profile(base+Z*a,base+Z*b,[(0,0),(0,r*.89),(.21,r),(.74,r),(1,r*.89),(1,0)],mat,72)
    for sign in (-1,1):
        foot = base+cross*.47*sign
        model.profile(foot+Z*.42,foot+Z*2.70,[(0,0),(0,.33),(.1,.34),(.21,.23),(.45,.17),
                           (.8,.17),(.93,.27),(1,.23),(1,0)],brass,48)
        for j in range(10):
            a = TAU*j/10
            radial = Vector((math.cos(a),math.sin(a),0))
            model.rod(foot+radial*.177+Z*.88,foot+radial*.177+Z*2.44,.027,rim,12)
        for h,r in ((.60,.30),(.83,.24),(1.1,.185),(2.35,.186),(2.55,.267)):
            model.ring(foot+Z*h,r,.027,rim,steps=40,sides=10)
        cog(model,pivot+cross*.72*sign,.43,.095,22,rim,cross)
        cap = pivot+cross*.91*sign
        model.ring(cap,.35,.041,iron,(1,0,0),Z,steps=56)
        for n in range(6):
            t = TAU*n/6
            model.rod(cap,cap+Vector((math.cos(t),0,math.sin(t)))*.35,.022,brass,12)

    model.rod(pivot-cross*.91,pivot+cross*.91,.11,iron,36)
    back, nose = pivot-aim*1.58,pivot+aim*3.81
    model.profile(back,nose,[(0,0),(0,.16),(.085,.25),(.31,.335),(.59,.396),(.87,.45),
                            (.978,.48),(1,.48),(1,.417),(.962,.417)],brass,96)
    u = aim.cross(cross).normalized()
    v = aim.cross(u)
    for t, r, width in ((.021,.194,.065),(.19,.30,.078),(.315,.366,.092),(.51,.401,.083),
                        (.67,.432,.073),(.84,.478,.12),(.977,.502,.073)):
        center = back.lerp(nose,t)
        model.ring(center,r,width,rim,u,v,steps=72,sides=14)
        for j in range(12):
            a = TAU*j/12
            model.sphere(center+(u*math.cos(a)+v*math.sin(a))*(r+width*.6),.029,iron,12)
    model.profile(nose-aim*.077,nose-aim*.032,[(0,0),(0,.416),(.77,.411),(1,0)],m["lens"],72)
    model.rod(back-aim*.28,back,.14,iron,44)
    model.ring(back-aim*.26,.148,.031,rim,u,v,48)
    finder = cross*.55
    model.rod(back+finder+aim*.46,back+finder+aim*2.05,.105,brass,36)
    for t in (.57,1.05,1.85):
        model.rod(back+aim*t,back+finder+aim*t,.046,iron,16)
        model.ring(back+finder+aim*t,.104,.028,rim,u,v,42,10)
    model.export("refractor")


def build_cambridge(model, m):
    """Layer snow-covered hall roofs and college spires behind the glazing."""
    for row, count in ((0, 23), (1, 31)):
        for i in range(count):
            a = TAU*(i+.31*row)/count
            r = Vector((math.cos(a),math.sin(a),0))
            v = Z.cross(r)
            loc = r*(21+row*16+rng.uniform(-2.4,2.4))
            hall = m["distant"][row]
            snow = m["distant_snow"][row]
            wall_top = rng.uniform(3.1,7.2) - row*.7
            width = rng.uniform(3.4,5.5)
            model.block(loc+Z*(wall_top-7.5),(width,3.2,15),hall,a+math.pi/2,.07)
            for sign in (-1,1):
                points = [loc+d*v+radial*r+Z*(wall_top+h) for d,radial,h in
                          ((-width*.55,0,1.6),(width*.55,0,1.6),
                           (width*.55,1.76*sign,-.04),(-width*.55,1.76*sign,-.04))]
                model.add(snow,points,[(0,1,2,3) if sign < 0 else (3,2,1,0)])
            for k in range(3):
                if rng.random() < .8:
                    p = loc-r*1.625+v*(k-1)*width*.23+Z*(wall_top-.96)
                    model.block(p,(.31,.035,.76),m["distant_glow"],a+math.pi/2,.02)

            if (i+row)%3:
                continue
            loc += v*1.07
            top = wall_top+rng.uniform(2.2,5.0)
            model.block(loc+Z*(top-4.7),(2.04,2.04,9.4),hall,a,.07)
            for z, sz in ((top-.80,2.16),(top-.12,2.23),(top+.04,2.25)):
                model.block(loc+Z*z,(sz,sz,.13),snow if z>top else hall,a)
            for sign in (-1,1):
                for d in (-1,1):
                    tip = loc+.91*(r*sign+v*d)+Z*top
                    model.profile(tip,tip+Z*1.50,[(0,.22),(.32,.22),(.35,.18),(1,0)],hall,8)
                    model.rod(tip+Z*.44,tip+Z*1.24,.052,snow,8)
            model.profile(loc+Z*top,loc+Z*(top+3.2),[(0,1.03),(.12,.91),(.25,.74),
                           (.85,.19),(1,0)],hall,8)
            model.profile(loc+Z*(top+.68),loc+Z*(top+3.23),[(0,.76),(.56,.34),(.96,.08),(1,0)],snow,8)
            for k in (-1,0,1):
                p = loc-r*1.036+v*k*.49+Z*(top-1.68)
                points = [p+v*d+Z*h for d,h in ((-.12,-.50),(.12,-.50),(.12,.35),(0,.59),(-.12,.35))]
                model.add(m["distant_glow"],points,[(4,3,2,1,0)])


# Original single-line lettering for the two readable period props.
GLYPHS = {
    "A": ["0242", "004240"], "B": ["004045253242404000", "022232"],
    "C": ["454505000040"], "E": ["454505000040", "0232"],
    "I": ["0545", "2520", "0040"], "L": ["050040"],
    "N": ["00054540", "4540"], "P": ["000545434303"],
    "R": ["00054543430340"], "1": ["132520", "1040"],
    "5": ["450502424000"], "9": ["004045050343"],
}


def letter(model, message, location, size, mat):
    scale = size/5
    for i,char in enumerate(message):
        for line in GLYPHS.get(char, ()):
            points = [location+Vector(((i*6+int(x))*scale,int(y)*scale,0))
                      for x,y in zip(line[::2],line[1::2])]
            for a,b in zip(points,points[1:]):
                if a != b:
                    model.rod(a,b,size*.048,mat,8)


def build_desk(m):
    model = Model()
    oak, brass, gold, iron, paper, ink = (m[k] for k in ("oak","brass","gold","iron","paper","ink"))
    center = Vector((-4.79,-5.07,4.22))
    for x in (-1.06,1.06):
        for y in (-.39,.39):
            foot = center+Vector((x,y,0))
            model.profile(foot,foot+Z*1.10,[(0,0),(0,.15),(.1,.15),(.14,.10),(.27,.065),
                          (.45,.092),(.64,.072),(.76,.105),(.86,.145),(1,.145),(1,0)],oak,40)
            for h,r in ((.104,.145),(.295,.084),(.914,.14)):
                model.ring(foot+Z*h,r,.02,brass,steps=36,sides=10)
    model.block(center+Z*.96,(2.44,1.02,.30),oak,bevel=.04)
    for h, width, depth, thick in ((1.15,2.69,1.24,.17),(1.06,2.60,1.17,.085),(1.235,2.59,1.14,.038)):
        model.block(center+Z*h,(width,depth,thick),oak,bevel=.043)
    for i in range(3):
        x = (i-1)*.79
        pull = center+Vector((x,-.539,.95))
        model.block(pull,(.71,.10,.23),oak,bevel=.025)
        model.ring(pull+Vector((0,-.061,0)),.068,.012,brass,(1,0,0),Z,32,10)
        for j in range(2):
            model.rod(pull+Vector((-.28+j*.56,-.055,.08)),
                      pull+Vector((-.28+j*.56,-.055,-.08)),.011,brass,8)

    top = center+Z*1.256
    bench_lamp(model,top+Vector((-.83,.30,0)),m["jade"],brass,m["sun"],gold)
    chart = top+Vector((.017,.022,.013))
    model.block(chart,(.83,.68,.015),paper,angle=.035,bevel=.005)
    chart += Z*.011
    for radius in (.094,.171,.257,.273):
        model.ring(chart,radius,.0036,ink,steps=64,sides=6)
    for i in range(18):
        theta = TAU*i/18
        u = Vector((math.cos(theta),math.sin(theta),0))
        model.rod(chart+u*.236,chart+u*.273,.004,ink,6)
    stars = [chart+Vector((rng.uniform(-.23,.23),rng.uniform(-.226,.226),0)) for _ in range(23)]
    for i, star in enumerate(stars):
        model.sphere(star,.007+(i%4)*.0016,ink,12)
        if i and i%3:
            model.rod(stars[i-1],star,.0025,ink,6)
    for i in range(2):
        start = top+Vector((.65,.37-i*.17,.079))
        end = start+Vector((.54,.07-i*.14,0))
        model.rod(start,end,.065,paper,40)
        for a in (start,end):
            model.ring(a,.052,.004,ink,(0,1,0),Z,44,8)
            model.ring(a,.035,.003,ink,(0,1,0),Z,40,8)
        model.ring(start.lerp(end,.54),.069,.012,m["red_leather"],(0,1,0),Z,42,8)

    book = top+Vector((.83,-.205,.084))
    model.block(book,(.59,.38,.13),paper,bevel=.013)
    for h in (-.078,.079):
        model.block(book+Z*h,(.64,.43,.028),m["red_leather"],bevel=.009)
    model.rod(book+Vector((-.297,-.20,0)),book+Vector((-.297,.20,0)),.086,m["red_leather"],36)
    for i in range(4):
        model.ring(book+Vector((-.297,-.135+i*.09,0)),.086,.007,gold,(1,0,0),Z,32,8)
    letter(model,"PRINCIPIA",book+Vector((-.255,-.026,.096)),.045,gold)

    envelope = top+Vector((-.65,-.265,.022))
    model.block(envelope,(.43,.26,.019),m["envelope"],bevel=.005)
    label = envelope+Vector((-.16,.037,.014))
    letter(model,"BERLIN",label,.037,ink)
    letter(model,"1915",label+Vector((0,-.054,0)),.033,ink)
    seal = envelope+Vector((.134,-.027,.019))
    model.profile(seal,seal+Z*.026,[(0,0),(0,.064),(.3,.069),(.8,.059),(1,.049),(1,0)],m["wax"],42)
    model.ring(seal+Z*.027,.033,.0035,m["red_leather"],steps=28,sides=8)

    lectern = Vector((-5.79,-3.88,4.22))
    model.profile(lectern,lectern+Z*1.10,[(0,0),(0,.30),(.08,.34),(.16,.24),(.26,.11),
                  (.48,.095),(.68,.13),(.88,.11),(1,.23),(1,0)],oak,48)
    for h,r in ((.125,.32),(.334,.116),(.79,.135),(1.034,.19)):
        model.ring(lectern+Z*h,r,.019,brass,steps=42)
    points = [lectern+Vector((x,y,1.21+y*.52+z)) for z in (-.079,0) for x,y in
              ((-.41,-.28),(.41,-.28),(.41,.28),(-.41,.28))]
    model.add(oak,points,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
    for i in range(4):
        a,b = points[4+i],points[4+(i+1)%4]
        model.rod(a,b,.026,brass,12)
    for side in (-1,1):
        p = lectern+Vector((.196*side,0,1.225))
        q = [(p+Vector((x,y,.52*y))) for x,y in ((-.188,-.229),(.188,-.229),(.188,.23),(-.188,.23))]
        model.add(paper,q,[(0,1,2,3)])
        for j in range(7):
            h = .155-j*.043
            start = p+Vector((-.144,h,.52*h+.005))
            model.rod(start,start+Vector((.26 if j%3 else .19,0,0)),.004,ink,6)
    model.export("scholars_desk")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.context.scene.render.threads_mode = "FIXED"
    bpy.context.scene.render.threads = 2
    m = {
        "stone": bake_material("Weathered limestone", ((.25,.28,.33),(.71,.70,.67)), 1, 0, .83),
        "brass": bake_material("Patinated brass", ((.27,.12,.045),(.83,.57,.23)), 2, .78, .33),
        "oak": bake_material("Quarter-sawn oak", ((.10,.041,.022),(.48,.25,.103)), 3, 0, .48),
        "trim": material("Pale carved arris", (.4,.41,.40), rough=.72),
        "wall": material("Blue-grey ashlar", (.155,.173,.191), rough=.91),
        "shadow": material("Dark plinth", (.068,.079,.096), rough=.81),
        "iron": material("Hammered blue iron", (.074,.083,.099), .72,.35),
        "gold": material("Polished gold edges", (.82,.485,.151), .72,.244),
        "sun": material("Orrery sun and lantern flames", (1,.415,.084), .06,.36,5.1),
        "amber": material("Amber oil", (1,.36,.076), glow=2.8),
        "snow": material("Fresh snow", (.56,.69,.79), rough=.89),
        "jade": material("Deep green enamel", (.012,.182,.073), .28,.20, .14),
        "lens": material("Indigo crown glass", (.016,.081,.183), .56,.13,.16),
        "earth": material("Cobalt enamel planet", (.044,.18,.43), .4,.31),
        "jupiter": material("Honey-brown gas giant", (.67,.29,.105), .22,.37),
        "mars": material("Red jasper planet", (.48,.067,.039), .43,.35),
        "ivory": material("Ivory planet and moon", (.7,.59,.43), .08,.43),
        "paper": material("Celestial parchment", (.64,.51,.306), rough=.82),
        "envelope": material("Berlin correspondence", (.75,.64,.425), rough=.76),
        "ink": material("Sepia print", (.051,.020,.012), rough=.81),
        "wax": material("Crimson sealing wax", (.52,.024,.03), .1,.35),
        "red_leather": material("Cordovan leather", (.17,.034,.028), .03,.6),
        "distant_glow": material("Distant leadlights", (.68,.32,.095), glow=.85),
        "distant": [material("College masonry near", (.020,.033,.058), glow=.22),
                    material("College masonry far", (.024,.047,.084), glow=.34)],
        "distant_snow": [material("Roof snow near", (.072,.122,.200), glow=.32),
                         material("Roof snow far", (.083,.133,.214), glow=.38)],
        "floor": [material(f"Floor flagstone {i}", (v,v*.98,v*.94), rough=.86)
                  for i,v in enumerate((.116,.151,.172,.20))],
        "glass": [material(f"Leaded colour {i}", rgb, .24,.26,.55) for i,rgb in enumerate(
                  ((.047,.154,.40),(.088,.25,.28),(.48,.196,.046),(.30,.077,.135)))],
    }
    build_tower(m)
    build_orrery(m)
    build_refractor(m)
    build_desk(m)


if __name__ == "__main__":
    main()
