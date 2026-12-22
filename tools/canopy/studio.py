"""Matched Cycles cameras and light rig for Kit on Príncipe. Run from game root."""
from pathlib import Path
import bpy, json, runpy, sys
from mathutils import Vector

sc = bpy.context.scene
root = Path.cwd()
out = root / "build/canopy"
shots = {
    "close": ((.38,-1.53,1.60),(.045,0,1.57),70,4.8),
    "wide": ((1.05,-4.45,1.38),(.62,.5,1.12),32,6.3),
    "side": ((1.45,-.46,1.64),(0,0,1.62),85,14),
    "front": ((0,-1.5,1.64),(0,0,1.62),85,14),
    "low": ((-.76,-1.15,1.27),(0,0,1.62),78,14),
}

def place(data, xyz, aim):
    ob = bpy.data.objects.new(data.name, data)
    sc.collection.objects.link(ob)
    ob.location = xyz
    ob.rotation_euler = (Vector(aim)-Vector(xyz)).to_track_quat('-Z','Y').to_euler()
    return ob

def lighting(mist):
    sc.world = bpy.data.worlds.new("After rain")
    bg = sc.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (.44,.66,.9,1)
    bg.inputs[1].default_value = .52
    for name, loc, color, size, power in [
        ("Canvas",(-2.6,-2.4,3.75),(1,.815,.65),2.2,315),
        ("Sea",(2.1,-1.9,2.15),(.58,.79,1),2.6,65),
        ("Break in the canopy",(1.75,2.3,3.35),(1,.76,.42),1.1,570),
        ("Late sun",(6,8,10),(1,.85,.59),0,4.5)]:
        data=bpy.data.lights.new(name,"AREA" if size else "SUN")
        data.energy, data.color=power,color
        if size:
            data.shape='DISK'
            data.size=size
        else:
            data.angle=.056
        place(data,loc,(0,0,1.52))
    if mist:
        bpy.ops.mesh.primitive_cube_add(location=(0,13,6), scale=(21,12.6,10))
        ob=bpy.context.object
        ob.name='Valley vapour'
        ob.display_type='WIRE'
        m=bpy.data.materials.new('Suspended droplets')
        t=m.node_tree
        t.nodes.remove(t.nodes['Principled BSDF'])
        v=t.nodes.new('ShaderNodeVolumeScatter')
        v.inputs['Color'].default_value=(.52,.74,.78,1)
        v.inputs['Density'].default_value=.049
        v.inputs['Anisotropy'].default_value=.42
        t.links.new(v.outputs[0],t.nodes['Material Output'].inputs['Volume'])
        ob.data.materials.append(m)

def audit():
    graph=bpy.context.evaluated_depsgraph_get()
    result={}
    for col in ['Kit','Forest']:
        group=bpy.data.collections[col]
        count=0
        for ob in group.all_objects:
            if ob.type not in {'MESH','CURVE','SURFACE'}: continue
            ev=ob.evaluated_get(graph)
            mesh=ev.to_mesh()
            count+=sum(p.loop_total-2 for p in mesh.polygons)
            ev.to_mesh_clear()
        result[col]=[len(group.all_objects),count]
    print('MESH',result,flush=True)
    return result

def make_camera(key):
    eye,aim,lens,stop=shots[key]
    data=bpy.data.cameras.new(key)
    data.lens=lens
    data.sensor_width=36
    data.dof.use_dof=True
    data.dof.focus_distance=(Vector(eye)-Vector((0,-.082,1.64))).length
    data.dof.aperture_fstop=stop
    data.dof.aperture_blades=9
    return place(data,eye,aim)

def main(variant,label,width,samples,*views):
    out.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global sc
    sc=bpy.context.scene
    runpy.run_path(str(root / "tools/canopy" / (variant+'.py')),run_name='__main__')
    bpy.context.view_layer.update()
    report=audit()
    lighting('wide' in views or 'save' in views)
    sc.render.engine="CYCLES"
    sc.cycles.device="CPU"
    sc.cycles.samples=int(samples)
    sc.cycles.use_denoising=True
    sc.cycles.use_adaptive_sampling=True
    sc.cycles.adaptive_threshold=.055
    sc.cycles.max_bounces=3
    sc.cycles.volume_bounces=1
    sc.cycles.sample_clamp_indirect=5
    sc.render.resolution_x=int(width)
    sc.render.resolution_y=round(int(width)*9/16)
    sc.render.resolution_percentage=100
    sc.view_settings.view_transform='AgX'
    sc.view_settings.look='AgX - Medium High Contrast'
    sc.render.image_settings.file_format='PNG'
    sc.render.image_settings.color_mode='RGB'
    cameras={k:make_camera(k) for k in shots}
    sc.camera=cameras['close']
    if 'save' in views:
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_as_mainfile(filepath=str(out/(label+'.blend')),compress=True)
    for key in views:
        if key=='save': continue
        sc.camera=cameras[key]
        path=str(out/(label+'-'+key))
        sc.render.filepath=path+'.png'
        bpy.ops.render.render(write_still=True)
        if 'save' in views:
            sc.render.image_settings.file_format='OPEN_EXR'
            sc.render.image_settings.color_depth='16'
            bpy.data.images['Render Result'].save_render(path+'.exr',scene=sc)
            sc.render.image_settings.file_format='PNG'
            sc.render.image_settings.color_depth='8'
    print('RESULT',json.dumps(dict(label=label,geometry=report,views=views)))

if __name__=='__main__':
    main(*sys.argv[sys.argv.index('--')+1:])
