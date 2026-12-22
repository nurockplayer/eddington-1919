"""The clearing. All dimensions in metres. Kit's head uses a local, eye-level origin."""
import bpy, math, random
from math import sin,cos,pi,exp,sqrt,atan2,tau
from mathutils import Vector as V, Euler
from pathlib import Path
import numpy as np
rng=random.Random(19190529)
U=rng.uniform
kit=bpy.data.collections.new("Kit")
wood=bpy.data.collections.new("Forest")
for c in (kit,wood): bpy.context.scene.collection.children.link(c)
group=kit
anchor=None

def shader(name,base,rough=.6,bump=0,scale=240,metal=0,tex=None):
    m=bpy.data.materials.new(name)
    t=m.node_tree
    p=t.nodes["Principled BSDF"]
    p.inputs['Base Color'].default_value=(*base,1)
    p.inputs['Roughness'].default_value=rough
    p.inputs['Metallic'].default_value=metal
    tc=t.nodes.new("ShaderNodeTexCoord")
    if tex:
        n=t.nodes.new("ShaderNodeTexImage")
        n.image=bpy.data.images.load(str(Path.cwd()/'v3/ridge'/tex),check_existing=True)
        t.links.new(tc.outputs['UV'],n.inputs[0])
        t.links.new(n.outputs[0],p.inputs[0])
    if bump:
        n=t.nodes.new('ShaderNodeTexNoise')
        n.inputs['Scale'].default_value=scale
        n.inputs['Detail'].default_value=3.5
        t.links.new(tc.outputs['Object'],n.inputs[0])
        b=t.nodes.new('ShaderNodeBump')
        b.inputs['Distance'].default_value=bump
        b.inputs['Strength'].default_value=.44
        t.links.new(n.outputs[0],b.inputs['Height'])
        t.links.new(b.outputs[0],p.inputs['Normal'])
        if not tex:
            mix=t.nodes.new('ShaderNodeValToRGB')
            for e,w,at in zip(mix.color_ramp.elements,(.42,1.5),(.25,.76)):
                e.position=at
                e.color=(*(a*w for a in base),1)
            t.links.new(n.outputs[0],mix.inputs[0])
            t.links.new(mix.outputs[0],p.inputs[0])
    return m

def link(n,d,m=None):
    o=bpy.data.objects.new(n,d)
    group.objects.link(o)
    if m:d.materials.append(m)
    o.parent=anchor
    return o

def mesh(n,v,f,m,uv=None,sub=0,smooth=True):
    d=bpy.data.meshes.new(n)
    d.from_pydata(v,[],f)
    if smooth:d.shade_smooth()
    if uv:
        attr=d.uv_layers.new()
        ix=np.empty(len(d.loops),np.int32)
        d.loops.foreach_get("vertex_index",ix)
        attr.data.foreach_set('uv',np.array(uv,np.float32)[ix].ravel())
    o=link(n,d,m)
    if sub:
        mod=o.modifiers.new('Tension','SUBSURF')
        mod.levels=mod.render_levels=sub
    return o

def grid(n,v,w,m,uv=None,sub=0,wrap=True):
    f=[]
    for i in range(0,len(v)-w,w):
        for j in range(w if wrap else w-1):
            a=i+j
            b=i+(j+1)%w
            f.append((a,b,b+w,a+w))
    return mesh(n,v,f,m,uv,sub)

def ell(n,c,r,m,rot=(0,0,0),w=24):
    mat=Euler(rot).to_matrix()
    vs=[]
    for k in range(1,w//2):
        h=pi*(k/(w//2)-.5)
        for i in range(w):
            a=tau*i/w
            vs.append(V(c)+mat@V((r[0]*cos(h)*sin(a),-r[1]*cos(h)*cos(a),r[2]*sin(h))))
    top=len(vs)
    vs.extend([V(c)+mat@V((0,0,s*r[2])) for s in [-1,1]])
    fs=[]
    for i in range(w):
        j=(i+1)%w
        fs.extend([(top,j,i),(top+1,top-w+i,top-w+j)])
        for a in range(0,top-w,w):fs.append((a+i,a+j,a+j+w,a+i+w))
    return mesh(n,vs,fs,m)

def lines(n,paths,m,res=1):
    d=bpy.data.curves.new(n,'CURVE')
    d.dimensions='3D'
    d.resolution_u=3
    d.bevel_resolution=res
    d.bevel_depth=.001
    d.use_fill_caps=True
    for pts,r in paths:
        s=d.splines.new('POLY')
        s.points.add(len(pts)-1)
        for i,(p,q) in enumerate(zip(pts,s.points)):
            q.co=(*p,1)
            q.radius=1000*(r[i] if isinstance(r,list) else r)
    return link(n,d,m)

def tube(n,pts,r,m,res=1):return lines(n,[(pts,r)],m,res)
def ring(n,rows,m,noise=None,w=48,sub=1):
    vs=[]
    for j,(z,x,y,rx,ry) in enumerate(rows):
        for i in range(w):
            a=tau*i/w
            p=V((x+rx*sin(a),y-ry*cos(a),z))
            if noise:p+=V(noise(a,z,j))
            vs.append(p)
    return grid(n,vs,w,m,sub=sub)

skin=shader('Sunburn',(.391,.169,.102),.57,.00011,620)
face=shader('Kit • field plate',(.45,.19,.12),.55,.00026,730,tex='portraits.png')
for m in [skin,face]:
    p=m.node_tree.nodes['Principled BSDF']
    p.inputs['Subsurface Weight'].default_value=.21
    p.inputs['Subsurface Scale'].default_value=.0024
    p.inputs['Specular IOR Level'].default_value=.28
ink=shader('Lash',(.041,.012,.006))
lip=shader('Lip line',(.096,.021,.014))
chestnut=shader('Auburn',(.079,.027,.01),.48,.0004,460)
copper=shader('Copper glints',(.175,.064,.018),.49)
eye=shader('Cornea • hazel',(.25,.17,.115),.21,tex='portraits.png')
eye.node_tree.nodes['Principled BSDF'].inputs['Coat Weight'].default_value=.24
linen=shader('Unbleached flax',(.51,.422,.3),.69,.00094,470)
red=shader('Turkey red',(.29,.021,.014),.61,.00065,380)
cord=shader('Oxblood seams',(.09,.008,.005))
tweed=shader('Moss herringbone',(.08,.063,.038),.76,.0012,460)
thread=shader('Flax thread',(.42,.28,.14))
brass=shader('Scratched brass',(.49,.25,.06),.32,.00029,150,.8)
leather=shader('Oak tanned hide',(.094,.033,.013),.44,.00093,108)
hairRoot=link('Kit • glance',None)
hairRoot.location=(0,-.014,1.64)
hairRoot.rotation_euler=(-.062,-.046,.51)
anchor=hairRoot

# z, half breadth, front, rear, height of the angle of the jaw behind the chin (mm)
landmarks=np.array([
 (-120,1,-65,-64,0),(-117,19,-82,-50,6),(-111,33,-92,-32,15),
 (-100,47,-96,-13,25),(-88,57,-93,8,32),(-72,64,-93,36,30),
 (-50,68,-93,58,21),(-30,73,-92,76,12),(-16,76,-93,85,5),
 (0,75,-91,91,0),(14,73,-96,95,0),(31,74,-98,96,0),(52,75,-95,94,0),
 (73,71,-88,88,0),(93,60,-73,74,0),(110,39,-50,54,0),(119,1,-2,6,0)])
def G(x,y,a,b):return exp(-(x/a)**2-(y/b)**2)
def detail(x,z):
    X=abs(x)
    d=7*G(X-33,z-1,21,11)-5*G(X-32,z-12,21,8)
    d-=5.3*G(X-41,z+19,20,14)
    d+=3.6*G(X-48,z+46,14,18)
    d-=4*G(x,z+59,32,20)+2*G(x,z+101,24,12)
    d-= (8+12*G(0,z+28,1,21))*G(x,z+14,8.7,31)
    d-=16*G(x,z+34,10,8)+9*G(X-12,z+37,6.1,5.7)
    d+=4*G(X-10,z+40,3,2.5)+1.3*G(x,z+51,2.7,7)
    d-=2*G(X-4,z+52,2.2,7)
    crease=z+68.8+.8*cos(x*.22)-1.3*(x/26)**2
    d+=1.5*G(X-22,z+66,3,4)+2.4*G(x,crease,22,1.25)
    d-=3.3*G(x,crease-3.6,19,3)+4*G(x,crease+4,17,4)
    d+=2.2*G(x,z+81,16,4)
    return d

vs=[];uv=[]
for z in np.linspace(-120,119,185):
    rx,front,back,lift=[np.interp(z,landmarks[:,0],k) for k in landmarks.T[1:]]
    for i in range(224):
        a=tau*i/224
        c=cos(a)
        x=rx*sin(a)
        h=z+lift*(1-c)*.84
        if c>0:
            y=front*(c**.62)+detail(x,h)*min(1,c*2)
        else:y=-back*c
        vs.append((x*.001,y*.001,(h-.32*max(0,h-48))*.001))
        u=min(abs(x),52)*3.51+max(abs(x)-52,0)*1.6
        u+=min(1,max(0,.66-c))*22
        if c<0:u=192+24*abs(sin(a))
        px=1355+math.copysign(u,x)
        if c<-.1:px=1514+12*sin(a)
        uv.append((px/1774,1-(387-3.57*h)/887))
head=grid('Kit • living planes',vs,224,face,uv)
for s in (-1,1):
    ell('Concha',(s*.073,-.001,-.017),(.013,.017,.031),skin,(.17,s*.09,0))
    arc=[(s*(.081+.003*sin(a)),-.004+.013*cos(a),-.016+.026*sin(a)) for a in np.linspace(-1.9,3.54,40)]
    tube('Ear rim',arc,.0027,skin)
    ell('Ear well',(s*.084,-.007,-.016),(.0015,.008,.014),lip)
    ell('Naris',(s*.0103,-.1038,-.0393),(.0036,.0019,.0014),lip,(0,-s*.32,0))
# A fine meniscus of moisture above the atlas. The lid follows the orbital hollow.
def face_y(x,z):
    w=np.interp(z,landmarks[:,0],landmarks[:,1])
    return np.interp(z,landmarks[:,0],landmarks[:,2])*max(0,1-(x/w)**2)**.31+detail(x,z)

for s in [-1,1]:
    edge=[];lashes=[]
    for i in range(32):
        t=i/31
        x=s*(18+28*t)
        h= -2+1.2*t+5.7*sin(t*pi)**.79
        y=face_y(x,h)
        q=V((x,y-.42,h))*.001
        edge.append(q)
        lashes.append(([q,q+V((s*t,-1.45,.15))*.001,q+V((s*1.4*t,-2.42,.82))*.001],[.00013,.000105,.00002]))
    lines('Eyelashes',lashes,ink,0)
    tube('Upper lids',edge,.00036,ink)
    x=s*33.3+.85
    # Match aperture to the eye on the colour atlas, but give the cornea its own glints.
    lens_pts=[];lens_uv=[]
    for b in np.linspace(0,1,11):
        for t in np.linspace(.006,.994,28):
            X=s*(18.7+27.3*t)
            Z=-1.6+1.2*t+(9.1*b-3.65)*sin(t*pi)**.76
            depth=face_y(X,Z)-.24-2.25*sin(pi*b)**.9*sin(t*pi)
            lens_pts.append((X*.001,depth*.001,Z*.001))
            lens_uv.append(((1355+X*3.51)/1774,1-(387-3.57*Z)/887))
    lens=grid('Cornea',lens_pts,28,eye,lens_uv,wrap=False)
    if s<0:lens.data.flip_normals()
    y=face_y(x,0)-2.14
    ell('Catchlight',(x*.001-.0016,y*.001-.0013,.0016),(.00057,.00037,.00049),shader('Wet eye',(.97,.94,.84),.09),w=10)
    brows=[]
    for i in range(116):
        t=U(0,1)
        a=12+t*43
        z=10+6*sin(t*3)+U(-2,2)
        v=[]
        for k in range(4):
            X=s*(a+k*1.15)
            Z=z+(.8-t)*k+sin(k*.9)*.9
            v.append((X*.001,(face_y(X,Z)-.42)*.001,Z*.001))
        brows.append((v,[.00018,.00024,.00016,.00003]))
    lines('Sun bleached brows',brows,chestnut,0)

# Broad side panels under a collapsed cap with a bound crescent peak.
def crown(a,z,j):
    return (.006*sin(2*a)*j/7,.003*cos(5*a),(.008*sin(a+.4)+.0017*cos(8*a)-.014*max(0,cos(a))*(j/7)**.7)*min(1,(7-j)*.61)-.007*j/7)
ring('Eight panel cap',[(.032,0,0,.077,.098),(.042,0,0,.081,.1),(.049,0,-.01,.097,.116),(.055,0,-.014,.099,.117),(.084,-.004,-.005,.095,.104),(.108,-.006,0,.079,.085),(.124,-.005,0,.042,.05),(.128,-.005,0,.0001,.0001)],tweed,crown,80,2)
ell('Cloth button',(-.004,0,.119),(.008,.008,.004),tweed)
vs=[]
for t in np.linspace(0,1,6):
    for a in np.linspace(-1.23,1.23,51):
        vs.append((.082*sin(a),-.103*cos(a)-.042*t*cos(a*1.27),.037+.006*cos(2*a)-t*.012*cos(a)))
bill=grid('Peak',vs,51,tweed,wrap=False)
bill.modifiers.new('Binding','SOLIDIFY').thickness=.003
tube('Piped peak',vs[-51:],.00125,leather)
for s in (-1,1):
    hair=[[],[]]
    for j in range(66):
        a=U(.65,2.83);b=U(.034,.062)
        if a>1.4:b+=.045
        for k in range(9):
            pts=[]
            off=U(-.044,.044)
            for t in np.linspace(0,1,11):
                q=a+off+.17*t+.113*sin(t*5.7+a*13)
                r=1.02+.055*sin(t*3)+.015*sin(t*6+off*15)+off*.23
                pts.append((s*.077*sin(q)*r,-.106*cos(q)*r,.053-b*t+.003*sin(t*5+a*43)+off*.08))
            hair[k%9==0].append((pts,[.00091*(1-i/11)**.68 for i in range(11)]))
    for layer,m in zip(hair,[chestnut,copper]):lines('Combed curls',layer,m,0)
anchor=None
ring('Neck',[(1.365,0,.01,.082,.08),(1.485,0,.012,.062,.06),(1.55,0,.004,.054,.059),(1.64,0,.017,.06,.055)],skin)


# Worn linen. Tall compression folds at belt, diagonal tension at shoulders.
def wrinkle(a,z,j):
    fold=.006*sin(16*a+5*z+sin(7*a+10*z))+.0025*cos(29*a-13*z)
    fold+=.014*sin(63*z+3*sin(a*2+4*z))*exp(-((z-1.117)/.105)**2)
    # Compress linen beneath the scarf's diagonal wrap.
    under=max(0,min(1,(z-1.346)/.065))*max(0,cos(a))**2
    return (fold*sin(a),-fold*cos(a)+under*.037,.012*sin(3*a+9*z)+.015*sin(a)-under*.012)
def interp_rows(rows,n):
    return [(z,*(np.interp(z,np.array(rows)[:,0],col) for col in np.array(rows).T[1:])) for z in np.linspace(rows[0][0],rows[-1][0],n)]
torso=[(.963,.006,.016,.145,.1),(1.04,.006,.008,.159,.112),(1.069,0,.005,.177,.132),
    (1.135,0,.005,.166,.114),(1.25,0,.003,.179,.125),(1.327,0,.005,.201,.134),
    (1.381,0,.009,.208,.124),(1.418,0,.011,.19,.099),(1.46,0,.012,.094,.083),(1.466,0,.015,.065,.071)]
ring('Linen • shaped yoke',interp_rows(torso,46),linen,wrinkle,88)
tube('Placket',[(.003,-.132,1.043),(.002,-.125,1.14),(-.004,-.125,1.22),(-.002,-.134,1.32),(0,-.077,1.39)],.008,linen)
for j in range(5):
    z=1.066+j*.067
    ell('Shell button',(-.001,-(.145 if j in [0,4] else .134),z),(.007,.003,.007),thread,w=12)

# A bias-cut strip runs from the loose edge to the nape. Gather folds towards the knot.
cloth=[]; hems=[]
for i in range(46):
    t=i/45
    row=[]
    for j in range(120):
        a=j*tau/120
        f=max(0,cos(a-.14))
        lobe=sin(2*a+t*1.8)
        z=1.411+.102*t-.084*f**4*(1-.81*t)+.012*sin(2*a-.5+t*1.25)+.004*sin(4*a+t)
        wave=t*18+1.85*sin(a+.7)+.85*sin(a*3-2*t)+.52*sin(5*a+1.1)
        pleat=(.0042*sin(wave)-.0016*cos(wave*2+.6)+.0012*sin(8*a+4*t))
        radius=.116-.045*t+pleat+.0018*lobe+.009*sin(t*pi)
        row.append((radius*sin(a),-(radius+.014+.065*(1-t**2)*f**1.3)*cos(a),z))
    cloth.extend(row)
    if i in (0,45): hems.append((row+[row[0]],.0014))
wrap=grid('Crushed silk',cloth,120,red,sub=1)
wrap.modifiers.new('Selvedge','SOLIDIFY').thickness=.002
lines('Rolled hem',hems,cord)
ell('Reef knot',(.038,-.192,1.366),(.033,.024,.023),red,(.1,.38,-.31))
for s in [-1,1]:
    pts=[]
    for j in range(13):
        t=j/12
        for k in range(7):
            a=(k-3)/3
            pts.append((.037+.055*s*t+.021*a,-.151-.048*(1-t)**5+.006*cos(4*a+2*t),1.364-(.112+s*.024)*t+.009*a))
    grid('Silk tail',pts,7,red,sub=1,wrap=False)


# The messenger bag's harness sits on both shoulders. Stitches follow the cut.
def resting_arm(s):
    ring('Forearm',[(.845,.243*s,-.139,.029,.026),(.891,s*.253,-.128,.031,.028),
         (.992,s*.27,-.084,.044,.045),(1.054,s*.268,-.037,.051,.055),(1.15,s*.254,-.022,.048,.053)],skin)
    ell('Palm',(.24*s,-.145,.817),(.027,.046,.061),skin,(.1,s*.12,0))
    for k in range(4):
        y=-.174+k*.018
        tube('Finger',[(.245*s,y,.803),(.242*s,y,.763),(.229*s,y-.005,.727+.006*abs(k-1)),(.211*s,y-.006,.719+.006*abs(k-1))],[.011,.01,.009,.006],skin,2)
    tube('Thumb',[(.239*s,-.168,.836),(.223*s,-.195,.795),(.206*s,-.197,.775)],[.018,.014,.011],skin,2)

for s in (-1,1):
    ell('Shoulder seam',(.159*s,0,1.377),(.088,.082,.073),linen,(0,s*.2,0))
    path=[(s*x,y,z) for x,y,z in ((.154,-.052,.994),(.146,-.081,1.112),(.139,-.104,1.242),
         (.13,-.128,1.32),(.124,-.128,1.377),(.125,-.109,1.421),(.125,-.052,1.462),(.124,.037,1.453),(.132,.1,1.407),(.127,.151,1.319),(.123,.144,1.071))]
    v=[]
    for x,y,z in path:
        for j in [-1,-.9,.9,1]:
            v.append((x+.021*j,y+s*.009*j,z-s*.009*j))
    strap=grid('Camera harness',v,4,leather,sub=2,wrap=False)
    strap.modifiers.new("Full grain",'SOLIDIFY').thickness=.004
    for k in [-1,1]:
        p=[V((x+.017*k,y+.007*k*s-.002,z-.007*k*s+.002)) for x,y,z in path]
        pieces=[]
        for a,b in zip(p,p[1:]):
            count=max(1,int((b-a).length/.006))
            for i in range(count):
                pieces.append(([a.lerp(b,i/count),a.lerp(b,(i+.55)/count)],.00039))
        lines("Saddle stitches",pieces,thread,0)
    x=s*.131
    tube('Adjuster',[(x+a,-.14+s*a*.42,1.302+b) for a,b in [(-.024,-.019),(-.024,.019),(.024,.019),(.024,-.019),(-.024,-.019)]],.003,brass)
    tube('Tongue',[(x,-.141,1.28),(x,-.144,1.312)],.002,brass)
    # relaxed sleeve, nested rolls, elbow, palm and fingers
    rows=[(1.102,.262,-.03,.055,.052),(1.175,.247,-.02,.064,.066),
          (1.223,.237,-.013,.066,.063),(1.286,.224,0,.067,.073),(1.354,.202,.003,.078,.084),
          (1.388,.186,.006,.076,.077),(1.411,.177,.01,.066,.072),(1.437,.161,.012,.014,.015)]
    def gathers(a,z,j):
        f=.005*cos(8*a+z*13)+.007*sin(67*z+2*sin(3*a+9*z))*max(0,min(1,(1.37-z)*7))
        return (cos(a)*.003+sin(a)*f,-cos(a)*f,.01*sin(2*a)+s*.01)
    ring('Gathered sleeve',interp_rows([(z,s*x,y,rx,ry) for z,x,y,rx,ry in rows],30),linen,gathers,40)
    for i in range(3):
        z=1.089+i*.021
        ring('Rolled cuff',[(z+h,s*.26,-.03,.066+d,.065+d) for h,d in [(0,-.012),(.002,.004),(.019,.003),(.035,-.005)]],linen,lambda a,z,j:(0,0,.014*sin(a*2)+.01*s))
    if s==1:
        elbow=V((.271,-.023,1.08))
        wrist=V((.16,-.188,1.276))
        u=(wrist-elbow).normalized()
        side=V((1,0,0)).cross(u).normalized()
        cross=u.cross(side)
        arm=[]
        for t,r in [(-.22,.02),(-.13,.049),(.04,.056),(.3,.053),(.68,.04),(.92,.031),(1.04,.028)]:
            for angle in np.linspace(0,tau,24,endpoint=False):
                arm.append(elbow.lerp(wrist,t)+r*(side*cos(angle)+cross*sin(angle)))
        grid('Bent elbow',arm,24,skin,sub=2)
        ell('Palm on strap',(.145,-.166,1.304),(.046,.027,.05),skin,(.41,-.24,.24))
        for k in range(4):
            z=1.287+k*.018
            x=.105+.005*abs(k-2)
            tube('Curl around strap',[(.155,-.181,z),(.128,-.173,z+.006),(x,-.156,z+.011),(x-.011,-.125,z+.008),(x,-.116,z+.002)],[.011,.01,.009,.008,.006],skin,2)
        tube('Hooked thumb',[(.169,-.175,1.294),(.178,-.146,1.321),(.158,-.122,1.351)],[.018,.013,.01],skin,2)
        centre=elbow.lerp(wrist,.87)
        tube('Watch band',[centre-u*.011,centre+u*.011],.037,leather,3)
        ell('Pocket dial',centre+V((.025,-.023,0)),(.021,.011,.021),brass,(.3,-.2,.65))
    else:
        resting_arm(s)
    ring('Khaki drill',[(.302,s*.11,0,.053,.054),(.42,s*.111,-.016,.072,.08),(.52,s*.112,-.035,.068,.077),
        (.669,s*.107,-.014,.081,.083),(.777,s*.092,.006,.092,.107),(.891,s*.082,.012,.096,.117),(1.013,s*.073,0,.09,.108)],tweed,wrinkle)
    ring('Gaiter',[(.074,s*.11,0,.056,.071),(.147,s*.11,.0,.054,.065),(.26,s*.113,0,.061,.073),
         (.363,s*.116,.002,.071,.083),(.394,s*.116,.002,.07,.08)],leather)
    ell('Oiled boot',(s*.11,-.049,.063),(.061,.139,.061),leather,(0,0,s*.086))
    ell('Sole',(s*.11,-.049,.021),(.064,.14,.018),ink,(0,0,s*.086))
ring('Belt',[(.958,0,0,.164,.119),(.969,0,0,.174,.121),(1.008,0,0,.174,.122),(1.015,0,0,.163,.116)],leather)
ell('Belt buckle',(0,-.123,.986),(.037,.006,.025),brass)
ring('Backpack',[(1.005,0,.157,.123,.043),(1.046,0,.178,.173,.093),(1.362,0,.18,.174,.087),(1.43,0,.176,.155,.074),(1.45,0,.17,.12,.05)],leather)


# Split the stance, settle the leading boot, ease the trailing knee forward.
for item in kit.objects:
    if item.type!='MESH' or item.parent:continue
    if item.name.split('.')[0] in ('Khaki drill','Gaiter','Oiled boot','Sole'):
        for vert in item.data.vertices:
            p=vert.co
            side=1 if p.x>0 else -1
            f=max(0,min(1,(.945-p.z)/.66))
            p.y+=f*(.139*side+.018)-.097*exp(-((p.z-.53)/.145)**2)
            p.x+=f*(.037*side+.022)
            p.z-=f*.008
# The trail bends through a humid basalt ravine. Batch the understory by species.
group=wood
moss=shader('Liverwort',(.075,.109,.019),.77,.016,44)
bark=shader('Strangler bark',(.078,.044,.023),.63,.055,9)
stone=shader('Trachyte',(.042,.052,.046),.53,.026,16)
ochre=shader('Flood silt',(.068,.035,.014),.41,.038,22)
rain=shader('Standing water',(.023,.034,.027),.115,.00095,105)
rootmat=shader('Buttress',(.1,.059,.025),.7,.024,13)
jade=shader('Shadow palm',(.013,.083,.027),.38,.002,52)
laurel=shader('Forest green',(.044,.165,.038),.36,.002,79)
lime=shader('New fern',(.186,.31,.038),.38,.001,95)
emerald=shader('Malachite',(.012,.109,.051),.35,.002,120)
rust=shader('Copper leaf',(.247,.076,.014),.45,.002,55)
flower=shader('Torch ginger',(.684,.049,.006),.33,.001,55)
pollen=shader('Anther',(.91,.36,.011),.42)
def trail(y):return 1.67*sin(.48*y)+.052*y
def height(x,y):
    bank=min(1,max(0,(abs(x-trail(y))-.65)*.63))
    return -.039+.039*sin(x*4)*sin(y*3)+.09*max(0,y-3)+bank*(.22+.78*min(1,abs(y)/2.45))*(.56+.27*sin(x*1.88+.58*y)+.32*cos(y*1.71)+.13*sin(6*x+3*y))
vs=[];uv=[]
for y in np.linspace(-5,23,106):
    for x in np.linspace(-13,13,105):
        noise=U(-.026,.022)
        w=min(1,max(0,(math.hypot(x,y)-.39)*2.25))
        vs.append((x,y,(height(x,y)+noise)*w-.001*(1-w)))
        uv.append((x/3,y/3))
ground=shader('Stones underfoot',(.13,.1,.07),.70,.012,21,tex='trail.png')
grid('Slopes',vs,105,ground,uv,wrap=False)
for i in range(21):
    y=U(.53,11)
    x=trail(y)+U(-.46,.46)
    ell('Puddle',(x,y,height(x,y)+.027),(U(.18,.62),U(.28,.82),.008),rain,w=16)
def boulder(x,y,r):
    h=height(x,y)
    seed=U(0,90)
    v=[]
    for b in np.linspace(-1.42,1.56,10):
        for j in range(16):
            a=tau*j/16
            fac=r*(1+.18*sin(3*a+seed+b)+.12*cos(5*a-b*3+seed)+U(-.068,.068))
            v.append((x+fac*sin(a)*cos(b),y-fac*1.2*cos(b)*cos(a),h+r*(.78*sin(b)+.124*cos(a)*cos(b)+U(-.073,.073))))
    o=grid('Lava',v,16,stone)
    o.data.materials.append(moss)
    for p in o.data.polygons:
        if p.center.z>h+r*U(.16,1.14):p.material_index=1
for i in range(110):
    y=U(-1,15)
    x=trail(y)+rng.choice([-1,1])*U(1.3,6)
    r=U(.14,.81) if y<4 else U(.41,1.83)
    if y<.6 or (y<2 and abs(x)<1.8):r*=.39
    boulder(x,y,r)
for i in range(29):
    x=U(-12,12)
    y=U(13,22)
    boulder(x,y,U(1.8,4.5))

batch={}
def batch_grid(m,vs,w):
    v,f=batch.setdefault(m,([],[]))
    a=len(v)
    v.extend(vs)
    for i in range(a,a+len(vs)-w,w):
        for j in range(w-1):f.append((i+j,i+j+1,i+j+w+1,i+j+w))
stalks=[]
def blade(o,a,length,width,rise,drop,m,steps=9,tear=False):
    forward=V((cos(a),sin(a),0))
    side=V((-sin(a),cos(a),0))
    up=V((0,0,1))
    theta=U(-.49,.49)
    twist=U(-.7,.7)
    bend=U(-.18,.18)
    vs=[];mid=[]
    for i in range(steps+1):
        t=i/steps
        p=o+length*(forward*t+up*(rise*t-drop*t*t)+side*bend*t*t)
        k=theta+t*twist
        cross=side*cos(k)+up*sin(k)
        normal=up*cos(k)-side*sin(k)
        w=width*(.005+sin(pi*t**1.16)**.72)
        mid.append(p)
        for j in [-1,0,1]:
            d=w*j
            if tear and j and rng.random()<.085:d*=U(.05,.41)
            vs.append(p+cross*d+normal*(abs(d)*(.22+.15*sin(t*23+j*3))))
    batch_grid(m,vs,3)
    if tear:stalks.append((mid,[.008*(1-i/steps)+.0004 for i in range(steps+1)]))
    return mid

def palm(o,r,count,kind):
    for i in range(count):
        a=i*2.4+U(-.4,.4)
        l=r*U(.63,1.19)
        rise=U(.78,1.88)
        drop=U(.64,1.32)
        m=rng.choice([laurel,emerald,jade,lime if i<2 else jade])
        if kind=='fern':
            fan=blade(o,a,l,.009*l,rise,drop,m,14)
            for j in range(2,14):
                for s in (-1,1):
                    size=.24*l*(1-(j/15)**2)
                    blade(fan[j],a+s*(1.34-.05*j),size,.115*size,.5,.79,m,4)
        else:
            blade(o,a,l,.205*l,rise,drop,m,17,True)
def tree(x,y,r):
    z=height(x,y)-.33
    seed=U(0,tau)
    lean=V((U(-.23,.23),U(-.09,.09),1))
    o=V((x,y,z))
    def centre(h):return o+lean*h+V((.14*sin(h+seed),.11*cos(.67*h+seed),0))
    v=[]
    for h in [0,.34,.85,1.46,2,3.3,4.4,6.3,9.8,14.6]:
        for j in range(20):
            q=tau*j/20
            d=r*(1+.14*cos(7*q+h*.61)+.09*sin(3*q+h*.32)+1.32*exp(-h)*cos(3*q)**4)/(1+.105*h)
            v.append(centre(h)+d*V((sin(q),-cos(q),0)))
    grid('Canopy trunk',v,20,bark)
    roots=[]
    if y<9:
        for j in range(11):
            a=j*2.4+seed
            path=[]
            h=U(1.5,4.4)
            for t in np.linspace(0,1,14):
                p=centre(h*(1-t)**3)+r*V((sin(a+t*.41),cos(a+t*.41),0))*(.72+3*t*t)
                p.z=max(p.z,height(p.x,p.y)+.046-.16*t**5)
                path.append(p)
            roots.append((path,[r*(.14+.21*sin(t*pi))*(1-t**5)+.006 for t in np.linspace(0,1,14)]))
        lines('Strangler roots',roots,rootmat)
        for i in range(3):
            p=centre(U(1.1,3.8))+V((0,-r*.91,0))
            palm(p,U(.27,.65),8,'broad')
    branches=[];vines=[]
    for j in range(4):
        a=U(0,tau)
        h=U(3.4,7.3)
        stem=centre(h)
        path=[stem+V((sin(a)*t,cos(a)*t,.24*t*t+.2*sin(3*t))) for t in np.linspace(0,3,7)]
        branches.append((path,[r*k for k in [.74,.59,.46,.36,.28,.166,.046]]))
        for b in range(18):
            blade(rng.choice(path[2:])+V((U(-.68,.68),U(-.45,.45),U(-.31,.38))),U(0,tau),U(.45,1.56),U(.095,.41),U(-.31,1),U(.18,.62),rng.choice([jade,emerald,laurel]),4)
        if y<12:
            for b in range(2):
                tip=rng.choice(path[1:])
                L=U(.6,4.1)
                vines.append(([tip+V((.057*sin(t*5+seed),.082*cos(t*4+seed),-t)) for t in np.linspace(0,L,20)],U(.006,.024)))
    lines('Limbs',branches,bark,0)
    if vines:lines('Lianas',vines,rootmat,0)

for x,y,r in [(-1.63,1.12,.52),(3.32,1.9,.61),(-2.9,3.1,.4),(-.9,4.2,.32),(4.64,5,.29),(3.16,6.35,.47),(-4,6,.64),(-2.18,7,.42)]:tree(x,y,r)
for i in range(21):tree(U(-11,11),U(8,22),U(.16,.69))
for i in range(70):
    y=U(-.35,13)
    x=trail(y)+rng.choice((-1,1))*U(1.14,5.35)
    palm(V((x,y,height(x,y))),U(.53,1.36),10,'broad')
for x,y,r in [(-.92,.13,.67),(-1.26,-1.76,.95),(2.22,-1.1,1.08),(1.73,.33,.62),(.41,2.31,.44),(-.62,1.7,.68),(2.62,2,.91),(-.41,3,.49),(3.61,3.66,.87)]:
    palm(V((x,y,height(x,y))),r,9,'fern')
for x,y,r in [(-1.05,-.29,.88),(2.42,-.08,1.21),(.46,2.6,.65),(2.06,.85,1.24)]:
    for i in range(4):
        p=V((x+U(-.17,.17),y+U(-.19,.19),height(x,y)))
        q=p+V((U(-.25,.25),0,U(.56,.91)*r))
        stalks.append(([p,q],.005))
        for j in range(9):
            blade(q+V((.018*sin(j),0,j*.023)),pi*(j%2)+.3,.083-j*.006,.024,1.1,.39,flower if j<7 else pollen,6)
for i in range(350):
    y=U(-2,9)
    x=trail(y)+U(-1.35,1.35)
    blade(V((x,y,height(x,y)+.024)),U(0,tau),U(.05,.18),U(.009,.047),.43,.41,rng.choice([rust,ochre,lime]),5)
lines('Light catching midribs',stalks,laurel,0)
for m,(v,f) in batch.items():mesh('Understory • '+m.name,v,f,m)


# Pale parallel veins on broad leaves; irregular scallops on the torn outer margins.
plantain=shader('Plantain • rain stripe',(.12,.25,.05),.38,.00087,171,tex='banana.png')
for x,y,r in [(-1.62,-1.3,.87),(1.79,-.94,.56),(1.28,.11,.43),(-.56,2.28,.88),
              (1.9,3.35,.84),(2.74,1.4,.9),(-.76,1.06,.54),(-1.28,.28,.61),(2.41,-.62,.8)]:
    o=V((x,y,height(x,y)-.055))
    vs=[];uv=[];fs=[]
    for j in range(8):
        a=j*2.4+U(-.24,.24)
        f=V((cos(a),sin(a),0))
        q=V((-sin(a),cos(a),0))
        up=V((0,0,1))
        L=U(.72,1.26)*r
        lift=U(1.24,2.42)
        drop=U(.65,1.34)
        roll=U(-.5,.5)
        base=len(vs)
        for i in range(25):
            t=i/24
            mid=o+L*(f*t+up*(lift*t-drop*t*t))
            for k in range(9):
                u=(k-4)/4
                w=.13*L*max(.008,sin(t*pi)**.7)
                if k in (0,8) and rng.random()<.065:w*=.36
                vs.append(mid+w*(q*u+up*(.33*abs(u)+roll*u+.16*sin(t*22)*u*u)))
                uv.append((.5+.39*u,.04+.9*t))
                h=base+i*9+k
                if i and k:fs.append((h-10,h-1,h,h-9))
    mesh('Rain stripe rosette',vs,fs,plantain)
