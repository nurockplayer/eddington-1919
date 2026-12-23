extends Skeleton3D
## The control transforms belong to the locomotion / IK solver. Vertices live
## in character space. The bind transforms remove the neutral pose exactly once.
var body := MeshInstance3D.new()
var fabric := ArrayMesh.new()
var controls: Array[Node3D] = []
var bisectors := {}
const Outfitter = preload("outfitter.gd")
var tailor: Outfitter

const Mixamo := preload("mixamo.gd")
const DIGITS := ["Index","Middle","Ring","Pinky"]
var offsets: Array[Vector3] = []
var flex := {}

func _joint(label: String, control: Node3D, offset := Vector3.ZERO, helper_parent := -1) -> int:
	var id := add_bone(label)
	var parent := helper_parent
	if parent<0:
		var source: String = Mixamo.REST[label][0]
		if source!="":
			parent = find_bone(source)
			assert(parent>=0)
	else:
		bisectors[id] = true
	if parent>=0: set_bone_parent(id,parent)
	controls.append(control)
	offsets.append(offset)
	var rest := control.transform if control else Transform3D.IDENTITY
	rest.origin += offset
	set_bone_rest(id,rest)
	return id

func _source(label: String) -> Vector3:
	return Mixamo.REST[label][1]

func fit(a) -> void:
	name = "FieldSkeleton"
	a.add_child(self)
	tailor = a.g
	# Fit MPFB's standing T to the solver's arms-down rest. The solver
	# rotates at the belt, so the first spine pivot remains at the belt.
	var hips := _joint("Hips",a.hips)
	var spine := _joint("Spine",a.chest)
	var lift: float = a.head.position.y / (_source("Head").y-_source("Hips").y)
	var back := Vector3.ZERO
	for key: String in ["Spine1","Spine2","Neck"]:
		var at := Vector3.UP*(_source(key).y-_source("Hips").y)*lift
		_joint(key,null,at-back)
		back = at
	var skull := _joint("Head",a.head,-back)
	_bind(tailor.bodice(a.kit),hips,spine,0.0,0.098,hips)
	if not a.kit:
		tailor.shirt_front()
		_bind("cotton",hips,spine,0.0,0.098,hips)
	tailor.loft("cloth",Vector3.ZERO,[[0.542,0.082,0.075,0,0.011],[0.575,0.079,0.073,0,0.011],
		[0.594,0.074,0.07,0,0.011],[0.6,0.069,0.067,0,0.01],[0.594,0.058,0.058,0,0.01]],36,0.03)
	_bind("cloth",find_bone("Neck"),skull,0.548,0.608,spine)
	for i in 2:
		var side := "Left" if i==0 else "Right"
		var s := -1.0 if i==0 else 1.0
		var thigh := _joint(side+"UpLeg",a.thighs[i])
		var shin := _joint(side+"Leg",a.calves[i])
		var knee := _joint(side+"KneeFold",a.calves[i],Vector3.ZERO,thigh)
		var ankle := _joint(side+"Foot",a.boots[i])
		var ball := _source(side+"ToeBase")-_source(side+"Foot")
		var toes := _joint(side+"ToeBase",null,ball)
		tailor.shoe(s)
		_detail(ankle,toes,-ball.z,true)
		var clavicle := _source(side+"Shoulder")-_source("Hips")
		var shoulder := _joint(side+"Shoulder",null,clavicle+get_bone_global_rest(hips).origin-get_bone_global_rest(find_bone("Spine2")).origin)
		var arm := _joint(side+"Arm",a.arms[i],-clavicle)
		var elbow := _joint(side+"ForeArm",a.forearms[i])
		var fold := _joint(side+"ElbowFold",a.forearms[i],Vector3.ZERO,arm)
		var palm := _joint(side+"Hand",a.palms[i])
		var wrist := _joint(side+"WristRoll",a.palms[i],Vector3.ZERO,elbow)
		_trousers(hips,thigh,knee,shin,ankle,a.kit)
		_sleeve(shoulder,arm,fold,elbow,palm,wrist)
		_hand(a,i,side+"Hand",s)
	body.name = "FieldClothes"
	body.skin = create_skin_from_rest_transforms()
	body.skeleton = NodePath("..")
	body.mesh = fabric
	body.custom_aabb = AABB(Vector3(-1.1,-0.32,-1.3),Vector3(2.2,2.65,2.6))
	add_child(body)

# Joint distances come from the donor hand. The last segment follows
# the middle phalanx on the grip, and extends as the palm takes weight.
func _hand(a, i: int, prefix: String, s: float) -> void:
	for j in 4:
		var key: String = prefix+DIGITS[j]
		var base := _joint(key+"1",a.knuckles[i][j])
		var mid := _joint(key+"2",a.fingertips[i][j])
		var length: float = -a.fingertips[i][j].position.y
		var width: float = [0.0101,0.0106,0.0097,0.0083][j]
		var joint := minf(_source(key+"2").distance_to(_source(key+"3")),length*0.64)
		var tip := _joint(key+"3",null,Vector3.DOWN*joint)
		flex[tip] = [a.fingertips[i][j],0.38]
		tailor.phalanx(s,length,width)
		_detail(base,mid,length)
		tailor.fingertip(s,length,width)
		_detail(mid,tip,joint)
	var thumb := prefix+"Thumb"
	var first := _joint(thumb+"1",a.thumbs[i])
	var hinge := _source(thumb+"1").distance_to(_source(thumb+"2"))*0.66
	var pad := _source(thumb+"2").distance_to(_source(thumb+"3"))*0.58
	var second := _joint(thumb+"2",null,Vector3.DOWN*hinge)
	var last := _joint(thumb+"3",null,Vector3.DOWN*pad)
	flex[second] = [a.thumbs[i],0.21]
	flex[last] = [a.thumbs[i],0.24]
	tailor.thumb(s)
	_detail(first,second,hinge,false,last,hinge+pad)

func _detail(base: int, mid: int, joint: float, shoe := false, tip := -1, end := 0.0) -> void:
	var origin := get_bone_global_rest(base).origin
	var feather := 0.026 if shoe else 0.005
	for id: String in tailor.batches:
		var arrays := _surface(id)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for p in verts:
			var along := -p.z if shoe else -p.y
			var w := smoothstep(joint-feather,joint+feather,along)
			var t := smoothstep(end-feather,end+feather,along) if tip>=0 else 0.0
			bones.append_array(PackedInt32Array([base,mid,maxi(tip,0),0]))
			weights.append_array(PackedFloat32Array([1-w,w-t,t,0]))
		_store(id,arrays,Transform3D(Basis.IDENTITY,origin)*verts,bones,weights)
	tailor.batches.clear()

func drive() -> void:
	for i in controls.size():
		var t := controls[i].transform if controls[i] else Transform3D.IDENTITY
		t.origin += offsets[i]
		if bisectors.has(i):
			t.basis = Basis.IDENTITY.slerp(t.basis,0.5)
		elif flex.has(i):
			var link: Array = flex[i]
			t.basis = Basis(Vector3.BACK,link[0].rotation.z*link[1])
		set_bone_pose(i,t)

# Whole-cloth breeches, bloused over the boot. Drag lines leave the fork for
# the hip, and creases fan out of the hollow behind the knee. The cloth turns
# through half the angle at the joint and keeps its volume in a deep squat.
const LEG := [[-0.602,0.06,0.066,0,0.008],[-0.585,0.0635,0.0695,0,0.0095],[-0.552,0.0685,0.0745,0,0.011],
	[-0.5,0.0645,0.071,0,0.009],[-0.46,0.0625,0.069,0,0.001],[-0.434,0.063,0.071,0,-0.004],
	[-0.4,0.064,0.071,0,-0.004],[-0.34,0.069,0.076,0.002,0],[-0.26,0.0775,0.086,0.006,0],
	[-0.17,0.0845,0.096,0.008,0.002],[-0.09,0.087,0.104,0.006,0.006],[-0.03,0.083,0.108,0,0.008],
	[0.03,0.076,0.101,-0.007,0.007],[0.085,0.062,0.086,-0.014,0.005]]
const LEG_FOLDS := [
	[3.3,0.005,4.95,-0.045,0.011,0.00875],[3.2,-0.035,4.75,-0.105,0.012,0.00875],[3.1,-0.075,4.4,-0.175,0.012,0.0075],
	[2.8,-0.07,1.5,-0.03,0.013,0.00875],[2.9,-0.115,1.2,-0.1,0.012,0.0075],[5.9,0.01,5.0,-0.03,0.011,0.005],
	[4.95,-0.13,4.55,-0.36,0.012,0.005625],[5.65,-0.15,5.05,-0.335,0.013,0.00625],[0.4,-0.16,0.95,-0.345,0.014,0.00625],
	[1.6,-0.425,0.1,-0.382,0.009,0.01063],[1.6,-0.448,-0.15,-0.478,0.009,0.009375],
	[1.6,-0.43,3.3,-0.384,0.009,0.01],[1.6,-0.452,3.4,-0.487,0.009,0.00875],
	[1.5,-0.398,3.0,-0.338,0.011,0.0075],[0.1,-0.352,-1.25,-0.382,0.009,0.00625],[3.3,-0.466,4.6,-0.496,0.009,0.0075],
	[0.1,-0.5,-1.45,-0.484,0.009,0.006875],[0.3,-0.552,2.0,-0.53,0.01,0.0075],[3.5,-0.538,5.2,-0.56,0.01,0.008125],
	[4.95,-0.522,6.5,-0.543,0.01,0.00625],[0,-0.6,0,0.07,0.004,0.0022]]

func _trousers(hips: int, thigh: int, knee: int, shin: int, ankle: int, puttees: bool) -> void:
	var s := signf(get_bone_rest(thigh).origin.x)
	var folds: Array = tailor.vary(LEG_FOLDS,s)
	tailor.tube("trouser",LEG,s,48,68,func(a: float, y: float) -> Vector2:
		return Vector2(tailor.crease(a,y,0.074,folds),0))
	_bind("trouser",shin,thigh,-0.529,-0.339,thigh,knee,hips,-0.11,0.083)
	var hide := "roll" if puttees else "leather"
	tailor.tube(hide,tailor.SHAFT,s,40,72 if puttees else 36,tailor.puttee if puttees else tailor.boot_shaft)
	_bind(hide,ankle,shin,-0.447,-0.36)

# One shirt sleeve from the armhole to a cuff rolled twice below the elbow.
const SLEEVE := [[-0.4,0.048,0.0545,0,-0.001],[-0.36,0.0535,0.06],[-0.318,0.0555,0.0625,0,0.002],
	[-0.25,0.053,0.059],[-0.17,0.0535,0.062,-0.004,-0.001],[-0.09,0.0545,0.064,-0.013,0],
	[-0.03,0.057,0.069,-0.023,0.002],[0.004,0.058,0.066,-0.033,0.004],[0.026,0.055,0.058,-0.048,0.006],
	[0.043,0.041,0.041,-0.065,0.009],[0.054,0.018,0.023,-0.083,0.011],[0.058,0.002,0.002,-0.093,0.011]]
const SLEEVE_FOLDS := [
	[4.71,-0.3,3.2,-0.252,0.008,0.008125],[4.71,-0.314,6.2,-0.268,0.008,0.00875],[4.6,-0.334,3.1,-0.352,0.008,0.0075],
	[4.8,-0.336,6.3,-0.36,0.008,0.008125],[4.3,-0.282,5.7,-0.218,0.01,0.006875],[1.57,-0.236,0.3,-0.292,0.009,0.005],
	[3.14,-0.045,4.55,-0.13,0.011,0.008125],[3.14,-0.055,1.75,-0.145,0.011,0.0075],[3.3,-0.09,5.3,-0.196,0.01,0.00625],
	[0.35,-0.03,-0.75,-0.115,0.012,0.005],[0,-0.13,1.5,-0.215,0.011,0.00625],[5.6,-0.12,4.6,-0.225,0.01,0.005]]
const CUFF := [[-0.4075,0.0445,0.051],[-0.406,0.054,0.0605],[-0.401,0.0588,0.0655],[-0.38,0.0605,0.067],
	[-0.352,0.061,0.068],[-0.345,0.0595,0.066],[-0.343,0.054,0.061]]

# Forearm muscle, a flat wrist and the ulna. Tendons show on the inside.
const FOREARM := [[-0.235,0.025,0.0315],
	[-0.19,0.0305,0.0365,0.001,-0.002],[-0.14,0.0365,0.0425,0.002,-0.004],[-0.1,0.0395,0.046,0.003,-0.005],
	[-0.06,0.04,0.047,0.002,-0.003],[-0.02,0.04,0.047],[0.02,0.037,0.043]]
const SINEWS := [[2.95,-0.31,3.0,-0.17,0.0042,0.0018],[3.45,-0.31,3.35,-0.19,0.0042,0.0016],
	[5.7,-0.28,5.95,-0.2,0.0036,0.0014],[5.95,-0.2,5.35,-0.12,0.0036,0.0014],[0.5,-0.25,-0.1,-0.17,0.0036,0.0012],
	[4.45,-0.26,4.3,-0.09,0.009,-0.003],[1.2,-0.24,0.7,-0.08,0.009,-0.0028]]

func _sleeve(spine: int, arm: int, fold: int, forearm: int, palm: int, wrist: int) -> void:
	var s := signf(get_bone_global_rest(arm).origin.x)
	var folds: Array = tailor.vary(SLEEVE_FOLDS,s)
	tailor.tube("cotton",SLEEVE,s,52,66,func(a: float, y: float) -> Vector2:
		var ridge := exp(-pow(wrapf(a-0.21-0.53*y,-PI,PI)/0.077,2))*0.0017
		var tuck := sin(a*13+18*y+s)*smoothstep(-0.1,0.0,y)*(1-smoothstep(0.025,0.055,y))
		return Vector2(tailor.crease(a,y,0.058,folds)+ridge+0.0018*tuck,0))
	_bind("cotton",forearm,arm,-0.389,-0.247,arm,fold,spine,-0.085,0.02)
	tailor.tube("cuff",CUFF,s,44,20,func(a: float, y: float) -> Vector2:
		var turn := -0.376+0.006*sin(a+0.8+s)
		var step := 0.003*smoothstep(turn-0.0012,turn+0.0012,y)*(1-smoothstep(-0.35,-0.344,y))
		var crush := 0.0016*sin(3*a+90*y+s)+0.001*sin(7*a-70*y)
		return Vector2(step+crush,0.004*sin(a+1.7*s)))
	_bind("cuff",forearm,arm,-0.389,-0.247,arm,fold)
	# One uninterrupted surface runs from the knuckles up under the sleeve.
	var rows := []
	var pivot := get_bone_rest(palm).origin.y
	for row: Array in tailor.PALM:
		rows.append([pivot+row[0],row[1],row[2]])
	rows.append_array(FOREARM)
	tailor.tube("skin",rows,s,44,92,func(a: float, y: float) -> Vector2:
		if y<pivot+0.055: return Vector2(tailor.palm_relief(a,y-pivot),0)
		var bone := 0.0055*exp(-pow(wrapf(a-0.95,-PI,PI)/0.42,2)-pow((y+0.281)/0.011,2))
		var muscle := 0.0045*exp(-pow(wrapf(a-5.35,-PI,PI)/0.6,2)-pow((y+0.095)/0.055,2))
		return Vector2(bone+muscle+tailor.crease(a,y,0.034,SINEWS),0))
	_bind("skin",forearm,arm,-0.075,0.075,forearm,fold,-1,0.0,0.0,palm,wrist)

# Weight the cloth waiting in the tailor's batch and add it to the body. Its
# heights are relative to the high joint unless a different space is given.
func _bind(id: String, low: int, high: int, start: float, end: float, space := -1,
		bend := -1, top := -1, top_start := 0.0, top_end := 0.0, palm := -1, wrist := -1) -> void:
	var origin := get_bone_global_rest(space if space>=0 else high).origin
	var arrays := _surface(id)
	tailor.batches.clear()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var torso := high==find_bone("Spine") and low==find_bone("Hips")
	var middle_back := find_bone("Spine1")
	var upper_back := find_bone("Spine2")
	for j in vertices.size():
		var p := vertices[j]
		if torso and p.y>0.10:
			var lower := smoothstep(0.10,0.245,p.y)
			var upper := smoothstep(0.245,0.39,p.y)
			bones.append_array(PackedInt32Array([high,middle_back,upper_back,0]))
			weights.append_array(PackedFloat32Array([1-lower,lower-upper,upper,0]))
			vertices[j] += origin
			continue
		# The two-link solver targets the palm centre. Spread the rotation
		# between there and the watch, through a half-angle wrist bone.
		var at_wrist := palm>=0 and p.y< -0.18
		var t := smoothstep(-0.337,-0.261,p.y) if at_wrist else smoothstep(start,end,p.y)
		var hem := smoothstep(top_start,top_end,p.y) if top>=0 else 0.0
		# Across the shoulder the outer half of the sleeve head stays with the arm.
		if id=="cotton" and top>=0:
			hem *= 1.0-smoothstep(0.18,0.262,absf(origin.x+p.x))
		var middle := 0.92*(1.0-absf(2.0*t-1.0)) if bend>=0 else 0.0
		if at_wrist:
			bones.append_array(PackedInt32Array([palm,low,wrist,0]))
		else:
			bones.append_array(PackedInt32Array([low,high,maxi(0,bend),maxi(0,top)]))
		weights.append_array(PackedFloat32Array([
			(1.0-t-middle*0.5)*(1.0-hem),(t-middle*0.5)*(1.0-hem),middle*(1.0-hem),hem]))
		vertices[j] += origin
	_store(id,arrays,vertices,bones,weights)

func _surface(id: String) -> Array:
	var st: SurfaceTool = tailor.batches[id]
	st.index()
	if tailor.materials[id].normal_enabled: st.generate_tangents()
	return st.commit_to_arrays()

func _store(id: String, arrays: Array, vertices: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	fabric.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	fabric.surface_set_material(fabric.get_surface_count()-1,tailor.materials[id])
