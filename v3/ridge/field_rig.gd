extends Skeleton3D
## The control transforms belong to the locomotion / IK solver. Vertices live
## in character space. The bind transforms remove the neutral pose exactly once.
var body := MeshInstance3D.new()
var fabric := ArrayMesh.new()
var controls: Array[Node3D] = []
var bisectors := {}
var tailor := preload("geometry.gd").new()

func _joint(label: String, control: Node3D, parent := -1, halfway := false) -> int:
	var id := add_bone(label)
	controls.append(control)
	if parent>=0: set_bone_parent(id,parent)
	set_bone_rest(id,control.transform)
	if halfway: bisectors[id] = true
	return id

func fit(a, shirt: Array) -> void:
	name = "FieldSkeleton"
	a.add_child(self)
	tailor.materials = a.g.materials
	var hips := _joint("Pelvis",a.hips)
	var spine := _joint("Spine",a.chest,hips)
	var skull := _joint("Head",a.head,spine)
	# The hem follows the belt and the top of the neck follows the jaw.
	_panel("vest" if not a.kit else "cotton",shirt,36,0.024,hips,spine,0.048,0.135)
	_panel("skin",[[0.508,0.072,0.074],[0.567,0.064,0.07],[0.603,0.059,0.064,0,0.008],
		[0.634,0.058,0.065,0,0.015],[0.665,0.057,0.062,0,0.015]],26,0,spine,skull,0.55,0.65,spine)
	for i in 2:
		var side := "_L" if i==0 else "_R"
		var thigh := _joint("Thigh"+side,a.thighs[i],hips)
		var shin := _joint("Shin"+side,a.calves[i],thigh)
		var knee := _joint("KneeFold"+side,a.calves[i],thigh,true)
		var ankle := _joint("Boot"+side,a.boots[i],shin)
		var arm := _joint("UpperArm"+side,a.arms[i],spine)
		var elbow := _joint("Forearm"+side,a.forearms[i],arm)
		var fold := _joint("ElbowFold"+side,a.forearms[i],arm,true)
		_trousers(hips,thigh,knee,shin,ankle)
		_sleeve(spine,arm,fold,elbow)
	body.name = "FieldClothes"
	body.skin = create_skin_from_rest_transforms()
	body.skeleton = NodePath("..")
	body.mesh = fabric
	body.custom_aabb = AABB(Vector3(-1.1,-0.32,-1.3),Vector3(2.2,2.65,2.6))
	add_child(body)

func drive() -> void:
	for i in controls.size():
		var t := controls[i].transform
		if bisectors.has(i):
			t.basis = Basis.IDENTITY.slerp(t.basis,0.5)
		set_bone_pose(i,t)

# A single continuous trouser leg from waistband to boot. Fabric folds rotate
# through half the angle at the knee instead of losing volume in a deep squat.
func _trousers(hips: int, thigh: int, knee: int, shin: int, ankle: int) -> void:
	var rows := [
		[-0.608,0.064,0.069],[-0.575,0.083,0.081],[-0.559,0.09,0.088],
		[-0.542,0.081,0.079],[-0.503,0.078,0.082],[-0.475,0.074,0.083],
		[-0.45,0.084,0.089,0,-0.004],[-0.434,0.082,0.092,0,-0.008],
		[-0.416,0.083,0.092,0,-0.005],[-0.394,0.078,0.083],[-0.381,0.088,0.09],
		[-0.368,0.082,0.084],[-0.347,0.094,0.094],[-0.326,0.086,0.091],
		[-0.277,0.09,0.099],[-0.189,0.099,0.111],[-0.094,0.104,0.12],
		[-0.055,0.105,0.118],[-0.01,0.103,0.126],[0.04,0.096,0.125],[0.094,0.085,0.11]]
	_panel("trouser",rows,24,0.053,shin,thigh,-0.529,-0.339,thigh,knee,hips,-0.11,0.083)
	_panel("leather",[[-0.455,0.055,0.059],[-0.422,0.064,0.068],[-0.405,0.062,0.063],
		[-0.389,0.065,0.068],[-0.367,0.056,0.066],[-0.273,0.069,0.076],
		[-0.179,0.079,0.082],[-0.152,0.079,0.079]],20,0.04,ankle,shin,-0.447,-0.36)

func _sleeve(spine: int, arm: int, fold: int, forearm: int) -> void:
	# Tuck the high edge into the shoulder seam. The armpit moves with the arm.
	var s := signf(get_bone_rest(arm).origin.x)
	var rows := [
		[-0.284,0.068,0.077],[-0.265,0.075,0.078],[-0.239,0.081,0.082],
		[-0.217,0.069,0.073],[-0.201,0.078,0.084],[-0.179,0.073,0.079],
		[-0.141,0.075,0.084],[-0.105,0.082,0.087],[-0.057,0.086,0.094],
		[-0.017,0.089,0.098,-0.009*s,0],[0.016,0.084,0.092,-0.018*s,0],
		[0.042,0.073,0.076,-0.03*s,0],[0.061,0.06,0.054,-0.052*s,0],
		[0.072,0.035,0.036,-0.075*s,0],[0.075,0.002,0.002,-0.086*s,0]]
	_panel("cotton",rows,24,0.052,arm,spine,-0.062,0.077,arm)
	_panel("cuff",[[-0.379,0.056,0.064],[-0.363,0.065,0.071],[-0.343,0.068,0.073],
		[-0.318,0.071,0.076],[-0.294,0.075,0.078],[-0.264,0.074,0.08],
		[-0.249,0.076,0.08]],22,0.041,forearm,arm,-0.389,-0.247,arm,fold)
	_panel("skin",[[-0.302,0.028,0.035],[-0.265,0.031,0.034],[-0.222,0.035,0.039],
		[-0.147,0.043,0.05],[-0.108,0.051,0.057],[-0.074,0.053,0.061],[-0.031,0.053,0.059],
		[0,0.055,0.057],[0.02,0.047,0.055]],18,0,forearm,arm,-0.075,0.075,forearm,fold)

func _panel(id: String, rows: Array, sides: int, grain: float, low: int, high: int,
		start: float, end: float, space := -1, bend := -1, top := -1,
		top_start := 0.0, top_end := 0.0) -> void:
	# Rows are relative to the high joint unless a different space is given.
	var origin := get_bone_global_rest(space if space>=0 else high).origin
	tailor.loft(id,Vector3.ZERO,rows,sides,grain)
	var st: SurfaceTool = tailor.batches[id]
	st.index()
	if tailor.materials[id].normal_enabled: st.generate_tangents()
	var arrays := st.commit_to_arrays()
	tailor.batches.clear()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for j in vertices.size():
		var p := vertices[j]
		var t := smoothstep(start,end,p.y)
		if id=="cotton" and space==low:
			t *= 1.0-smoothstep(0.135,0.269,absf(origin.x+p.x))
		var hem := smoothstep(top_start,top_end,p.y) if top>=0 else 0.0
		var middle := 0.92*(1.0-absf(2.0*t-1.0)) if bend>=0 else 0.0
		bones.append_array(PackedInt32Array([low,high,maxi(0,bend),maxi(0,top)]))
		weights.append_array(PackedFloat32Array([
			(1.0-t-middle*0.5)*(1.0-hem),(t-middle*0.5)*(1.0-hem),middle*(1.0-hem),hem]))
		vertices[j] += origin
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	fabric.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	fabric.surface_set_material(fabric.get_surface_count()-1,tailor.materials[id])
