"""Blender 5.3 entry point for the five original, self-contained museum GLBs."""
import math
import subprocess
import tempfile
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parent / "assets"
TAU = math.tau
FRONT = (math.pi / 2, 0, 0)


def material(name, color, rough=.48, metal=0, texture=None, finish=None, emission=0, alpha=1):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1:
        mat.surface_render_method = "BLENDED"
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*color, 1)
        bsdf.inputs["Emission Strength"].default_value = emission
    if texture:
        def image_node(stem, space, extension=".jpg"):
            path = str(BAKES / (stem + extension))
            image = bpy.data.images.load(path, check_existing=True)
            image.colorspace_settings.name = space
            node = nodes.new("ShaderNodeTexImage")
            node.image = image
            return node.outputs["Color"]

        albedo = image_node(texture, "sRGB")
        links.new(albedo, bsdf.inputs["Base Color"])
        if emission:
            links.new(albedo, bsdf.inputs["Emission Color"])
        if finish:
            links.new(image_node(finish + "_rough", "Non-Color", ".png"), bsdf.inputs["Roughness"])
            normal = nodes.new("ShaderNodeNormalMap")
            normal.inputs["Strength"].default_value = .7
            links.new(image_node(finish + "_normal", "Non-Color"), normal.inputs["Color"])
            links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def surface(obj, name, mat, smooth=False):
    obj.name = name
    obj.data.materials.append(mat)
    if smooth:
        for poly in obj.data.polygons:
            poly.use_smooth = True
    return obj


def box(name, loc, size, mat, edge=.028, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler = rotation
    if edge:
        bevel = obj.modifiers.new("Rounded edges", "BEVEL")
        bevel.width, bevel.segments = edge, 2
    return surface(obj, name, mat)


def cylinder(name, loc, radius, depth, mat, rotation=(0, 0, 0), vertices=64):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth,
                                      location=loc, rotation=rotation)
    obj = bpy.context.object
    bevel = obj.modifiers.new("Turned rim", "BEVEL")
    bevel.width, bevel.segments = min(.014, depth * .18), 2
    surface(obj, name, mat)
    for polygon in obj.data.polygons:
        polygon.use_smooth = len(polygon.vertices) == 4
    return obj


def sphere(name, loc, radius, mat, segments=32, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=radius, location=loc)
    return surface(bpy.context.object, name, mat, True)


def mesh(name, vertices, faces, mat, uv=None, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    if uv is not None:
        layer = data.uv_layers.new()
        for polygon in data.polygons:
            for loop in polygon.loop_indices:
                layer.data[loop].uv = uv[data.loops[loop].vertex_index]
    return surface(obj, name, mat, smooth)


def tube(name, points, radius, mat, closed=False, sides=8):
    points = [Vector(p) for p in points]
    vertices, faces = [], []
    for i, p in enumerate(points):
        before = points[(i - 1) % len(points)] if i or closed else p
        after = points[(i + 1) % len(points)] if i + 1 < len(points) or closed else p
        tangent = (after - before).normalized()
        axis = Vector((0, 0, 1)) if abs(tangent.z) < .99 else Vector((0, 1, 0))
        u = tangent.cross(axis).normalized()
        v = tangent.cross(u)
        for j in range(sides):
            a = TAU * j / sides
            vertices.append(p + radius * (u * math.cos(a) + v * math.sin(a)))
    for i in range(len(points) if closed else len(points) - 1):
        k = (i + 1) % len(points)
        for j in range(sides):
            n = (j + 1) % sides
            faces.append((i*sides+j, i*sides+n, k*sides+n, k*sides+j))
    return mesh(name, vertices, faces, mat, smooth=True)


def circle(name, center, radius, thickness, mat, vertical=False, segments=96):
    x, y, z = center
    points = []
    for i in range(segments):
        a = TAU * i / segments
        dx, dv = radius * math.cos(a), radius * math.sin(a)
        points.append((x + dx, y, z + dv) if vertical else (x + dx, y + dv, z))
    return tube(name, points, thickness, mat, closed=True)


def spindle(name, center, profile, mat, segments=64):
    x, y, z = center
    vertices = [(x+r*math.cos(TAU*i/segments), y+r*math.sin(TAU*i/segments), z+h)
                for h, r in profile for i in range(segments)]
    faces = [tuple(reversed(range(segments)))]
    for row in range(len(profile)-1):
        for i in range(segments):
            a, b = row*segments+i, row*segments+(i+1)%segments
            faces.append((a, b, b+segments, a+segments))
    faces.append(tuple(range(len(vertices)-segments, len(vertices))))
    uv = [(i/segments, h/profile[-1][0]) for h, _ in profile for i in range(segments)]
    return mesh(name, vertices, faces, mat, uv, smooth=True)


def arch(name, width, spring, base, depth, material_, side=0, along=0):
    half = width / 2
    path = [(-half, base), (-half, spring)]
    path += [(half*math.cos(math.pi*(1-i/48)), spring+half*math.sin(math.pi*(1-i/48)))
             for i in range(1, 49)]
    path.append((half, base))
    if side:
        xyz = [(depth*side, along+x, z) for x, z in path]
    else:
        xyz = [(along+x, depth, z) for x, z in path]
    return tube(name, xyz, .05, material_, sides=12)


def window(side, y, width, base, spring, moon=False):
    x = side * 4.84
    half = width / 2
    outline = [(-half,base), (half,base), (half,spring)]
    outline += [(half*math.cos(math.pi*i/48), spring+half*math.sin(math.pi*i/48))
                for i in range(1, 49)]
    vertices = [(x, y+u, z) for u, z in outline]
    uv = [(u/width+.5,(z-base)/(spring+half-base)) for u, z in outline]
    mesh("Starlight glass", vertices, [tuple(range(len(vertices))),tuple(reversed(range(len(vertices))))],
         M["sky"], uv)
    arch("Walnut window surround", width+.19, spring, base-.03, 4.78, M["wood"], side, y)
    arch("Brass window bead", width+.075, spring, base, 4.73, M["dark_brass"], side, y)
    for i in (-1, 0, 1):
        offset = i*width*.23
        top = spring + math.sqrt(half**2-offset**2)
        box("Glazing bar", (side*4.73,y+offset,(top+base)/2), (.055,.032,top-base), M["wood"], .006)
    for z in (base, base+(spring-base)*.5, spring):
        box("Window cross bar", (side*4.72,y,z), (.10,width,.049), M["wood"], .008)
    if moon:
        obj = sphere("Moon beyond the glass", (side*4.825,y+.25,spring+.43), .20, M["moon"], 32, 16)
        obj.scale.x = .04


def sconce(x, y, z):
    side = math.copysign(1, x)
    box("Sconce backplate", (x,y,z), (.06,.21,.52), M["brass"])
    for offset in (-.135, .135):
        px, py = x-side*.27, y+offset
        tube("Scrolled sconce arm", [(x,y+offset*.5,z-.12),(x-side*.16,py,z-.25),
                                    (px,py,z-.20),(px,py,z-.02)], .022, M["brass"])
        cylinder("Candle cup", (px,py,z-.04), .078,.055, M["brass"])
        cylinder("Beeswax taper", (px,py,z+.043), .029,.15, M["wax"], vertices=24)
        flame = sphere("Candle flame", (px,py,z+.143), .027, M["amber"], 16, 10)
        flame.scale = (.65,.65,1.8)


def hall():
    box("Slate foundation", (0,1.6,-.142), (10.4,21,.26), M["slate"])
    for row in range(12):
        y = -6.5 + row*1.6
        for col in range(6):
            x = -4.0+col*1.6
            box("Honed marble floor tile", (x,y,-.036), (1.576,1.57,.068),
                M["marble"] if (row+col)%2 else M["cool_marble"], .012)
    for x in (-4.68, -3.94, 3.94, 4.68):
        box("Floor brass fillet", (x,2,.007), (.021,18.4,.013), M["dark_brass"], .002)
    cylinder("Compass inlay", (0,2.3,.009),1.72,.038,M["slate"], vertices=128)
    for r, thickness in ((1.71,.021),(1.61,.010),(1.49,.013),(.55,.013),(.18,.022)):
        circle("Inlaid concentric brass", (0,2.3,.031), r, thickness, M["brass"], segments=120)
    for i in range(16):
        a = i*TAU/16
        r = 1.44 if i%4==0 else 1.07 if i%2==0 else .8
        points = [(0,2.3,.033),(.30*math.cos(a+.29),2.3+.30*math.sin(a+.29),.033),
                  (r*math.cos(a),2.3+r*math.sin(a),.033),
                  (.30*math.cos(a-.29),2.3+.30*math.sin(a-.29),.033)]
        mesh("Compass rose", points, [(0,2,1)], M["cool_marble"], [(0,0),(.15,1),(.5,0),(.1,.7)])
        mesh("Compass rose brass half", points, [(0,3,2)], M["brass"], [(0,0),(.15,1),(.5,0),(.1,.7)])
    for side in (-1, 1):
        x = side*4.85
        box("Lower gallery wall", (x,2.1,1.09), (.27,19.5,2.18), M["wood"])
        box("Upper cornice backing", (x,2.1,5.28), (.28,19.5,1.31), M["teal"])
        for z, thickness in ((.21,.26),(1.89,.14),(2.14,.14),(4.75,.18),(5.42,.24)):
            box("Continuous gallery rail", (side*4.68,2.1,z), (.22,19.5,thickness), M["wood"])
            box("Cornice brass bead", (side*4.55,2.1,z+.06), (.035,19.5,.024), M["dark_brass"], .005)
        for i in range(13):
            y = -6.8+i*1.47
            box("Raised oak panel", (side*4.68,y,1.05), (.10,1.22,1.05), M["wood"], .045)
        for i, y in enumerate((-4.6,-.95,2.7,6.35,10.0)):
            window(side, y, 2.32, 2.23, 3.55, moon=(side == 1 and i == 2))
            box("Upper wall pier", (x,y-1.83,3.69), (.26,1.25,3.14), M["teal"])
            box("Carved pilaster", (side*4.60,y-1.82,3.42), (.28,.32,3.85), M["wood"])
            for yy in (-.105,-.053,0,.053,.105):
                box("Pilaster brass flute", (side*4.45,y-1.82+yy,3.74), (.027,.018,2.91),
                    M["dark_brass"], .005)
            for z in (2.14,4.67,5.22):
                box("Pilaster capital", (side*4.56,y-1.82,z), (.38,.52,.16), M["wood"])
            sconce(side*4.51, y-1.82, 2.62)
    box("Rear oak elevation", (0,11.65,2.74), (9.94,.31,5.43), M["wood"])
    box("Entry oak elevation", (0,-7.8,2.73), (9.94,.30,5.5), M["wood"])
    box("Rear exhibition alcove", (0,11.43,2.69), (4.66,.14,4.83), M["teal"], .08)
    for width, depth, mat in [(4.52,11.34,M["wood"]),(4.32,11.29,M["dark_brass"]),(4.11,11.28,M["brass"])]:
        arch("Apse moulding", width, 2.91, .24, depth, mat)
    for x in (-3.3,3.3):
        box("Rear recessed panel", (x,11.39,2.38), (1.88,.20,4.17), M["teal"])
        for z in (.45,1.32,3.32,4.42):
            box("Rear panel gilt rail", (x,11.27,z),(1.75,.028,.031),M["dark_brass"], .006)
    for r, thick in ((.69,.015),(.50,.024),(.38,.013)):
        circle("Apse eclipse cartouche", (0,11.26,4.09), r, thick, M["brass"], True)
    cylinder("Apse dark moon", (0,11.30,4.09), .36,.07,M["slate"], FRONT)
    for i in range(36):
        a = TAU*i/36
        inner = (.40*math.cos(a),11.251,4.09+.40*math.sin(a))
        outer = ((.49 if i%3 else .62)*math.cos(a),11.251,4.09+(.49 if i%3 else .62)*math.sin(a))
        tube("Engraved apse rays", [inner,outer], .006, M["brass"])
    # Elliptical barrel ceiling and five transverse ribs.
    vault = [(4.9*math.cos(math.pi*i/64), 5.05+2.15*math.sin(math.pi*i/64)) for i in range(65)]
    ceiling = [(x,y,z) for y in (-8,11.75) for x,z in vault]
    faces = [(i,i+1,i+66,i+65) for i in range(64)]
    mesh("Barrel vaulted ceiling", ceiling, faces, M["teal"], smooth=True)
    for y in (-6.45,-2.8,.85,4.5,8.15,11.54):
        tube("Vaulted transverse rib", [(x,y,z-.035) for x,z in vault],.096,M["wood"], sides=16)
        for yy in (-.078,.078):
            tube("Gilt vault fillet", [(x,y+yy,z-.083) for x,z in vault],.017,M["dark_brass"])
    for y in (-2.5,4.4,9.10):
        tube("Chandelier drop", [(0,y,7.18),(0,y,5.87)],.038,M["brass"])
        circle("Chandelier brass hoop", (0,y,5.63),.61,.027,M["brass"])
        for i in range(8):
            a = TAU*i/8
            x, yy = .61*math.cos(a), y+.61*math.sin(a)
            tube("Chandelier tension arm", [(0,y,5.98),(x,yy,5.63)],.012,M["brass"])
            cylinder("Chandelier candle", (x,yy,5.74),.033,.16,M["wax"],vertices=24)
            flame = sphere("Chandelier flame", (x,yy,5.86),.030,M["amber"],16,10)
            flame.scale.z = 1.5


def coordinates(lon, lat):
    lo, la = math.radians(lon), math.radians(lat)
    return Vector((math.sin(lo)*math.cos(la),-math.cos(lo)*math.cos(la),math.sin(la)))


def globe():
    base = [(0,.47),(.07,.58),(.14,.59),(.20,.50),(.25,.37),(.32,.34),(.40,.31),(.48,.34),
            (.56,.32),(.62,.25),(.71,.20),(.79,.20),(.87,.23),(.95,.31),(1.05,.34),(1.12,.30)]
    spindle("Carved walnut globe stand", (0,0,0), base, M["wood"], 96)
    for h,r in ((.08,.584),(.18,.551),(.41,.32),(.51,.33),(.92,.282),(1.07,.326)):
        circle("Stand brass collar", (0,0,h),r,.018,M["brass"])
    for i in range(24):
        a = TAU*i/24
        pts = [((r+.003)*math.cos(a),(r+.003)*math.sin(a),h) for h,r in base[5:-1]]
        tube("Spindle carving", pts, .010, M["dark_brass"])
    z, radius = 1.99, .79
    circle("Engraved meridian", (0,0,z),.925,.027,M["brass"],True,128)
    circle("Beaded meridian rim", (0,-.023,z),.961,.013,M["dark_brass"],True,128)
    for i in range(72):
        a = TAU*i/72
        points = [((.94-d)*math.cos(a),-.031,z+(.94-d)*math.sin(a)) for d in (0,.024 if i%6==0 else .011)]
        tube("Meridian degree tick", points,.004,M["brass"] if i%6 else M["walnut_dark"], sides=6)
    for height in (z-.865,z+.865):
        cylinder("Polar trunnion", (0,0,height),.058,.136,M["brass"])
    rotor = bpy.data.objects.new("Rotor", None)
    bpy.context.collection.objects.link(rotor)
    rotor.location.z = z
    vertices, faces, uv = [], [], []
    for row in range(97):
        for col in range(193):
            u, v = col/192, row/96
            vertices.append(radius*coordinates(360*u-180,180*v-90))
            uv.append((u,v))
    for row in range(96):
        for col in range(192):
            k = row*193+col
            faces.append((k,k+1,k+194,k+193))
    body = mesh("Etched terrestrial sphere", vertices, faces, M["map"], uv, smooth=True)
    body.parent = rotor
    stops = [(.1218,52.2053),(-2.9916,53.4084),(-16.925,32.65),(7.416,1.616),
             (-40.35,-3.69),(-.1276,51.5072)]
    for i, (lon,lat) in enumerate(stops):
        point = coordinates(lon,lat)
        marker = sphere(f"Stop{i}", point*.814,.012,M["dark_brass"], 20, 12)
        marker.parent = rotor
    def route(name, a, b, lift, mat):
        start, end = (coordinates(*stops[i]) for i in (a,b))
        points = [(start.lerp(end,t/80)).normalized() *
                  (.817+lift*math.sin(math.pi*t/80)) for t in range(81)]
        tube(name, points,.0055,mat).parent = rotor
    for a,b,h in ((0,1,.04),(1,2,.11),(2,3,.19),(2,4,.21),(3,5,.27),(4,5,.33)):
        route("Outward voyage" if b!=5 else "Journey to London", a,b,h,
              M["gold_light"] if b!=5 else M["return_light"])


def trim(name, x, y, z, width, height, material_):
    for dx in (-width/2,width/2):
        box(name,(x+dx,y,z),(.045,.052,height),material_,.009)
    for dz in (-height/2,height/2):
        box(name,(x,y,z+dz),(width,.052,.045),material_,.009)


def lectern():
    cylinder("Octagonal plinth", (0,0,.10),.64,.20,M["wood"],vertices=8)
    cylinder("Brass step", (0,0,.22),.48,.065,M["brass"],vertices=8)
    spindle("Fluted brass pedestal", (0,0,.22), [(0,.32),(.065,.33),(.11,.23),(.23,.18),(.46,.16),
             (.69,.18),(.81,.25),(.93,.28)], M["brass"])
    for i in range(12):
        a = TAU*i/12
        tube("Pedestal fluting", [(r*math.cos(a),r*math.sin(a),z) for z,r in
                                 ((.48,.191),(.65,.170),(.86,.184),(1.01,.218))],.012,M["dark_brass"])
    angle = math.atan(.47)
    box("Sloping walnut lectern", (0,-.015,1.35), (1.55,1.56,.18), M["wood"], .056, (angle,0,0))
    for x in (-.72,.72):
        box("Burnished lectern edge", (x,-.02,1.44), (.055,1.51,.047), M["brass"], .013, (angle,0,0))
    box("Page rest", (0,-.707,1.127), (1.42,.084,.101), M["brass"])
    for x in (-.60,.60):
        sphere("Brass page weight", (x,-.65,1.198),.038,M["brass"])
    for layer in range(5):
        yy = -.024 + layer*.005
        box("Paper edges", (0,yy,1.447+layer*.004), (1.245,1.38,.009), M["paper_edge"],
            .008, (angle,0,0))
    # A fine mesh keeps the bent sheet and curled top corners smooth in close-up.
    verts, faces, uv = [], [], []
    for j in range(81):
        for i in range(73):
            u,v = i/72,j/80
            x,y = (u-.5)*1.27,(v-.5)*1.25
            curl = .038*(2*u-1)**4 + .024*v**6*(.5+.5*u)
            verts.append((x,y-.02,1.493+y*.47+curl))
            uv.append((u,v))
    for j in range(80):
        for i in range(72):
            k = j*73+i
            faces.append((k,k+1,k+74,k+73))
    mesh("Curved exhibition broadsheet", verts, faces, M["paper"], uv, True)


def medal(i, x, z):
    y = -.035
    cylinder(f"Milestone{i+1:02}", (x,y,z),.179,.040,M["brass"],FRONT)
    cylinder("Medal patina field", (x,y-.024,z),.146,.013,M["dark_brass"],FRONT)
    for r,w in ((.165,.007),(.139,.004)):
        circle("Medal milled rim", (x,y-.034,z),r,w,M["brass"],True,48)
    for j in range(24):
        a = TAU*j/24
        sphere("Medal rim beading", (x+.154*math.cos(a),y-.038,z+.154*math.sin(a)), .006,
               M["brass"], 8, 6)
    yc = y-.041

    def line(points, thick=.008):
        tube("Raised medal device", [(x+dx,yc,z+dz) for dx,dz in points],thick,M["brass"],sides=6)

    if i == 0:  # Radiant sun
        circle("Sun", (x,yc,z),.038,.009,M["brass"],True,32)
        for n in range(12):
            a=TAU*n/12
            line([(r*math.cos(a),r*math.sin(a)) for r in (.055,.105)])
    elif i == 1:  # Sextant
        line([(-.10,.073),(.102,.076),(.016,-.084),(-.10,.073),(.015,.030),(.016,-.084)])
        line([(-.088,-.009),(-.045,-.054),(.016,-.084),(.071,-.045),(.105,-.003)])
    elif i == 2:  # Compass
        line([(0,.106),(.027,.023),(.105,0),(.027,-.026),(0,-.106),(-.027,-.026),(-.105,0),(-.027,.023),(0,.106)])
    elif i == 3:  # Anselm
        line([(-.11,-.02),(-.063,-.065),(.063,-.066),(.107,-.018),(-.11,-.02)])
        line([(-.05,-.017),(-.05,.078),(.060,-.014),(.026,.058),(.026,-.018)])
    elif i == 4:  # Island
        line([(-.106,-.049),(-.044,.045),(-.014,.014),(.034,.079),(.104,-.049),(-.106,-.049)])
        line([(-.09,-.075),(.09,-.075)])
    elif i == 5:  # Coelostat
        line([(-.064,-.076),(-.013,.043),(.054,-.076),(-.064,-.076)])
        line([(-.079,.050),(.058,.098)], .015)
        line([(.013,.071),(.088,.014)], .006)
    elif i == 6:  # Cloud
        line([(-.10,-.043),(-.109,-.017),(-.080,.024),(-.048,.014),(-.027,.066),
              (.021,.073),(.051,.027),(.090,.036),(.114,-.010),(.085,-.043),(-.10,-.043)])
    elif i == 7:  # Totality
        circle("Corona", (x,yc,z),.090,.010,M["brass"],True,48)
        circle("Lunar edge", (x+.018,yc,z+.009),.059,.006,M["brass"],True,40)
    elif i == 8:  # Photographic plate
        line([(-.095,-.078),(.094,-.078),(.094,.078),(-.095,.078),(-.095,-.078)])
        for dx,dz in ((-.042,.035),(.051,-.032),(.0,.003)):
            sphere("Raised star image",(x+dx,yc-.007,z+dz),.013,M["brass"],12,8)
    elif i == 9:  # Comparator reticle
        circle("Comparator field", (x,yc,z), .065,.006,M["brass"],True,40)
        line([(-.105,0),(.105,0)])
        line([(0,-.105),(0,.105)])
    elif i == 10:  # Gravitational bending
        for dz in (-.055,0,.055):
            line([(-.109,dz-.021),(-.06,dz-.019),(0,dz),(.06,dz+.018),(.109,dz+.021)])
    else:  # Open proceedings
        line([(0,-.079),(-.108,-.055),(-.108,.061),(-.049,.078),(0,.059),
              (.049,.078),(.108,.061),(.108,-.055),(0,-.079),(0,.059)])
        line([(-.087,.025),(-.025,.036)])
        line([(.025,.036),(.087,.025)])


def cabinet():
    box("Cabinet lower mahogany", (0,0,.62),(2.58,.84,1.13),M["wood"],.062)
    for z in (.12, .28, 1.13, 2.84, 2.94):
        box("Cabinet crown and plinth", (0,0,z),(2.68,.91,.108),M["wood"],.035)
        box("Cabinet gilt strip", (0,-.459,z+.008),(2.55,.02,.020),M["brass"],.004)
    for x in (-.61,.61):
        trim("Lower door inlay", x,-.43,.66,1.13,.59,M["dark_brass"])
        sphere("Drawer pull", (x*.20,-.471,.66),.052,M["brass"])
    box("Vitrine velvet", (0,.132,2.01),(2.40,.24,1.61),M["velvet"],.031)
    for x in (-1.235,1.235):
        box("Vitrine frame post", (x,0,2.0),(.112,.84,1.80),M["wood"])
    trim("Glazing brightwork",0,-.410,2.01,2.42,1.55,M["brass"])
    box("Display glass", (0,-.408,2.01),(2.40,.018,1.53),M["glass"],.006)
    for x in (-1.187,1.187):
        box("Vitrine side glass",(x,-.096,2.01),(.016,.60,1.57),M["glass"],.005)
    box("Cabinet inner strip", (0,-.23,2.777),(2.21,.026,.026),M["amber"],.003)
    for i in range(12):
        medal(i,(i%4-1.5)*.556,2.53-(i//4)*.476)


def quad(name,x,y,z,width,height,mat):
    vertices = [(x-width/2,y,z-height/2),(x+width/2,y,z-height/2),
                (x+width/2,y,z+height/2),(x-width/2,y,z+height/2)]
    return mesh(name, vertices, [(0,1,2,3)],mat,[(0,0),(1,0),(1,1),(0,1)])


def plates():
    for z, width, dy, h in ((.1,2.65,.85,.18),(.26,2.52,.75,.15),(1.02,2.63,.82,.20),
                            (1.16,2.53,.75,.075)):
        box("Plate pedestal moulding",(0,0,z),(width,dy,h),M["wood"],.036)
    box("Plate pedestal body",(0,0,.59),(2.37,.68,.81),M["wood"],.05)
    for x in (-.59,.59):
        trim("Pedestal door inlay", x,-.35,.61,1.03,.54,M["dark_brass"])
    for x, name in ((-.65,"principe"),(.65,"sobral")):
        box("Backlight case",(x,0,1.86),(1.24,.37,1.37),M["wood"],.049)
        trim("Glass frame gilt bezel",x,-.229,1.86,1.18,1.30,M["brass"])
        quad(name, x,-.224,1.86,1.116,1.215,M[name])
        box("Protective glass", (x,-.248,1.86),(1.125,.021,1.222),M["glass"],.006)
        for dx in (-.55,.55):
            for dz in (-.61,.61):
                px,pz = x+dx,1.86+dz
                cylinder("Plate bezel screw",(px,-.263,pz),.035,.024,M["brass"],FRONT,32)
                circle("Milled screw crown",(px,-.278,pz),.027,.004,M["dark_brass"],True,40)
                box("Screw slot",(px,-.281,pz),(.042,.005,.004),M["walnut_dark"],.001)
        for dz in (-.654,.654):
            points = [(x+u*.56,-.252,1.86+dz+.009*math.sin(30*math.tau*u))
                      for u in (-1+2*j/180 for j in range(181))]
            tube("Engraved brass frame braid",points,.004,M["dark_brass"],sides=6)


def export(name, build):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    build()
    # Hall components are static. Batch them by finish to keep its draw calls small.
    if name == "hall":
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.convert(target="MESH")
        groups = {}
        for obj in bpy.context.scene.objects:
            groups.setdefault(obj.data.materials[0].name, []).append(obj)
        for finish, members in groups.items():
            bpy.ops.object.select_all(action="DESELECT")
            for obj in members:
                obj.select_set(True)
            bpy.context.view_layer.objects.active = members[0]
            bpy.ops.object.join()
            members[0].name = finish
    bpy.ops.export_scene.gltf(filepath=str(ASSETS / (name + ".glb")), export_format="GLB",
                              export_apply=True, export_yup=True, export_image_format="AUTO")


with tempfile.TemporaryDirectory(dir=HERE, prefix="museum_bakes_") as folder:
    BAKES = Path(folder)
    subprocess.run([str(Path.home()/".local/bin/python3"), str(HERE/"bake_textures.py"), folder], check=True)
    ASSETS.mkdir(exist_ok=True)
    M = {
        "wood": material("Satin walnut and oak", (.28,.12,.06), .66, texture="walnut", finish="walnut"),
        "walnut_dark": material("Burnished walnut accents", (.062,.027,.017), .68),
        "brass": material("Brushed brass", (.59,.37,.13), .34, .69, texture="brass", finish="brass"),
        "dark_brass": material("Patinated brass", (.34,.188,.068), .42, .52),
        "velvet": material("Ox-blood velvet", (.17,.026,.038), .88, texture="velvet", finish="velvet"),
        "marble": material("Silver-grey veined marble", (.33,.34,.34), .38, texture="marble", finish="marble"),
        "cool_marble": material("Blue-grey honed marble", (.105,.136,.152), .49, .08),
        "slate": material("Midnight slate", (.023,.038,.045), .52, .14),
        "teal": material("Petrol-blue plaster", (.037,.076,.087), .78),
        "sky": material("Night window glass", (.06,.10,.22), .36, texture="star_field", emission=.9),
        "wax": material("Beeswax", (.77,.53,.27), .61),
        "amber": material("Candle flame", (1,.42,.08), .25, emission=3.5),
        "moon": material("Moon", (.48,.67,1), .56, emission=1.8),
        "map": material("Patinated copper and engraved brass", (.32,.26,.13), .45,.47,
                        texture="terrestrial", finish="relief"),
        "gold_light": material("Gold expedition lamp wire", (1,.54,.13), .32,.2, emission=2.7),
        "return_light": material("Pale gold return wire", (1,.74,.38), .32,.2, emission=1.7),
        "glass": material("Low-iron vitrine glazing", (.26,.44,.47), .24, .08, alpha=.045),
        "paper_edge": material("Paper edge", (.68,.47,.28), .78),
        "paper": material("Letterpress on rag paper", (.83,.69,.50), .83, texture="newspaper", emission=.14),
        "principe": material("Príncipe backlit negative", (.76,.69,.47), .55, texture="principe", emission=.85),
        "sobral": material("Sobral backlit negative", (.76,.69,.47), .55, texture="sobral", emission=.85),
    }
    for name, build in (("hall",hall),("globe",globe),("newspaper",lectern),
                        ("medals",cabinet),("plates",plates)):
        export(name, build)
