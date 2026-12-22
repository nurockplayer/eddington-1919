"""Load each packed model in Blender and check the paired comparison setup."""
from pathlib import Path
import bpy
import json
import sys

def inspect(path):
    bpy.ops.wm.open_mainfile(filepath=str(path.resolve()),load_ui=False,use_scripts=False)
    scene=bpy.context.scene
    result={}
    for role in ["Kit","Forest"]:
        count=len(bpy.data.collections[role].all_objects)
        assert count>0,role
        result[role]=count
    floor=scene.objects.get("Slopes") or scene.objects["Forest floor"]
    shoes=[ob for ob in scene.objects if ob.name.lower().startswith(("sole","kit sole"))]
    assert len(shoes)==2
    for ob in shoes:
        gaps=[]
        for vertex in ob.data.vertices:
            p=ob.matrix_world @ vertex.co
            ok,hit,_,_=floor.ray_cast((p.x,p.y,.5),(0,0,-1))
            if ok:gaps.append(p.z-hit.z)
        result[ob.name+" min gap mm"]=round(min(gaps)*1000,1)
    files=[i for i in bpy.data.images if i.source=="FILE" and i.users]
    assert all(i.packed_file for i in files),[i.name for i in files if not i.packed_file]
    result["packed"]=len(files)
    rig={}
    for ob in scene.objects:
        if ob.type in {"CAMERA","LIGHT"}:
            data=ob.data
            params=(data.lens,data.sensor_width,data.dof.focus_distance,data.dof.aperture_fstop) if ob.type=="CAMERA" else (data.energy,tuple(data.color),data.type)
            rig[ob.name]=(tuple(ob.location),tuple(ob.rotation_euler),params)
    print("PACKED",path.name,result,flush=True)
    return (rig,scene.render.resolution_x,scene.render.resolution_y,scene.cycles.samples,
            scene.view_settings.look,scene.view_settings.exposure)
runs=[inspect(Path(p)) for p in sys.argv[sys.argv.index("--")+1:]]
assert len(runs)==2 and runs[0]==runs[1]
print("RESULT",json.dumps({"matched":True,"settings":runs[0][1:]}))
