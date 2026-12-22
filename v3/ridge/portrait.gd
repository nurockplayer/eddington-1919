extends "geometry.gd"
## Face planes in metres, relative to the pivot where the jaw meets the neck.
## Each section runs from the chin to the crown (height, width, front, back).
const SECTIONS := [
	[-0.024,0.008,-0.088,-0.061],[-0.017,0.035,-0.103,-0.026],
	[0.001,0.057,-0.108,0.023],[0.017,0.067,-0.103,0.055],
	[0.045,0.072,-0.103,0.078],[0.072,0.077,-0.101,0.099],
	[0.095,0.078,-0.098,0.108],[0.117,0.079,-0.103,0.11],
	[0.151,0.078,-0.097,0.107],[0.181,0.073,-0.081,0.094],
	[0.205,0.053,-0.052,0.069],[0.22,0.016,-0.014,0.034],[0.222,0.001,0.006,0.009]]
var kit := false

func mound(x: float,y: float,dx: float,dy: float) -> float:
	return exp(-x*x/(dx*dx)-y*y/(dy*dy))

func surface(angle: float, y: float) -> Vector3:
	var i := 1
	while i<SECTIONS.size()-1 and y>SECTIONS[i][0]: i+=1
	var a: Array = SECTIONS[i-1]
	var b: Array = SECTIONS[i]
	var t := clampf((y-a[0])/(b[0]-a[0]),0,1)
	var before: Array = SECTIONS[maxi(i-2,0)]
	var after: Array = SECTIONS[mini(i+1,SECTIONS.size()-1)]
	var width := cubic_interpolate(a[1],b[1],before[1],after[1],t)*(1.038 if kit else 1.0)
	var front := cubic_interpolate(a[2],b[2],before[2],after[2],t)
	var rear := cubic_interpolate(a[3],b[3],before[3],after[3],t)
	var c := cos(angle)
	var x := sin(angle)*width
	var z := (rear+front)*0.5-(rear-front)*0.5*signf(c)*pow(absf(c),0.74 if c>0 else 1.0)
	if c>0:
		var u := absf(x)
		z += 0.008*mound(u-0.032,y-0.094,0.022,0.012)
		z -= 0.006*mound(u-0.035,y-0.109,0.031,0.01)
		z -= 0.008*mound(u-0.045,y-0.069,0.021,0.019)
		z -= 0.013*mound(x,y-0.079,0.009,0.033)
		z -= (0.016 if kit else 0.022)*mound(x,y-0.059,0.011,0.011)
		z -= 0.009*mound(u-0.012,y-0.055,0.008,0.008)
		z -= 0.0045*mound(x,y-0.027,0.027,0.009)
		z -= 0.003*mound(x,y-0.018,0.021,0.005)
	return Vector3(x,y,z)

const SHAPES := ["Open", "Round", "Appeal", "Resolve", "Relief", "Doubt"]
var face := MeshInstance3D.new()

func cranium(parent: Node3D) -> void:
	var st := batch("face")
	var columns := 86
	var prev := []
	var seam := 0.0263 if kit else 0.024
	for j in 74:
		var row := []
		# Two coincident edge loops split only along the lips. The jaw can
		# drop without stretching the photographed line between the teeth.
		var y := lerpf(-0.024,seam,j/15.0) if j<=15 else lerpf(seam,0.222,(j-16)/57.0)
		for k in columns+1:
			var f := (k*2.0/columns-1.0)
			var theta := PI*(0.36*f+0.64*f*f*f)
			var p := surface(theta,y)
			var du := surface(theta+0.004,y)-surface(theta-0.004,y)
			var dv := surface(theta,y+0.001)-surface(theta,y-0.001)
			var normal := dv.cross(du).normalized()
			var centre := 1354.0 if kit else 468.0
			var front := smoothstep(0.02,0.58,cos(theta))
			var px := centre+clampf(p.x*(3410 if kit else 3540),-219.0,219.0)
			var py := clampf(730-3650*y,68,806)
			var uv := Vector2(px/1774.0,py/887.0)
			var temple := Vector2((centre+signf(p.x)*169)/1774.0,0.52)
			if j in [15,16] and p.z<0 and absf(p.x)<0.027:
				p.y += -0.00005 if j==15 else 0.00005
			row.append([p,normal,temple.lerp(uv,front),Color.WHITE.darkened(0.14*(1-front))])
			if j and k and j!=16:
				for v: Array in [prev[k-1],prev[k],row[k],prev[k-1],row[k],row[k-1]]:
					point(st,v[0],v[1],v[2],v[3])
		prev = row
	st.index()
	var arrays := st.commit_to_arrays()
	batches.erase("face")
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var poses: Array[Array] = []
	var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	arrays[Mesh.ARRAY_NORMAL] = _normals(base,arrays[Mesh.ARRAY_INDEX],arrays[Mesh.ARRAY_NORMAL])
	for shape in SHAPES:
		mesh.add_blend_shape(shape)
		var blend := []
		blend.resize(Mesh.ARRAY_MAX)
		var pts := base.duplicate()
		for i in base.size():
			var p := base[i]
			if p.z< -0.04 and p.y<0.16:
				pts[i] += _expression(shape,p,seam)*smoothstep(0.04,0.075,-p.z)
		blend[Mesh.ARRAY_VERTEX] = pts
		blend[Mesh.ARRAY_NORMAL] = _normals(pts,arrays[Mesh.ARRAY_INDEX],arrays[Mesh.ARRAY_NORMAL])
		poses.append(blend)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,poses)
	mesh.surface_set_material(0,materials.face)
	face.mesh = mesh
	face.name = "Expressions"
	parent.add_child(face)
	mat("mouth","401b1b",0.79)
	oval("mouth",Vector3(0,seam-0.004,-0.088),Vector3(0.032,0.017,0.013),Basis.IDENTITY,20)

func _expression(shape: String, p: Vector3, seam: float) -> Vector3:
	var x := absf(p.x)
	var y := p.y-seam
	var corner := mound(x-0.028,y,0.021,0.019)
	var cheek := mound(x-0.042,p.y-0.068,0.022,0.022)
	var brow := mound(x-0.03,p.y-0.108,0.026,0.012)
	var sign_x := signf(p.x)
	match shape:
		"Open":
			var aperture := 1.0-smoothstep(0.004,0.027,x)
			var chin := (1.0-smoothstep(-0.025,0.012,y))*(1.0-smoothstep(0.03,0.067,x))
			var lip := (-0.010 if y<0 else 0.003)*aperture*exp(-y*y/0.00022)
			return Vector3(0,lip-0.012*chin,0.005*chin)
		"Round":
			var lips := mound(x,y,0.029,0.014)
			return Vector3(-sign_x*corner*0.006,0,-0.006*lips)
		"Appeal":
			var inner := mound(x-0.016,p.y-0.107,0.017,0.011)
			return Vector3(-sign_x*inner*0.002,0.007*inner+0.003*brow,-0.002*inner)
		"Resolve":
			return Vector3(-sign_x*0.004*brow,0.002*cheek-0.006*brow,-0.003*brow)
		"Relief":
			var smile := corner*(1.0+0.12*sign_x)
			return Vector3(sign_x*0.004*smile,0.006*smile+0.0045*cheek,0.002*smile-0.003*cheek)
		"Doubt":
			return Vector3(-sign_x*0.002*corner,-0.003*corner+0.003*brow*sign_x,0.002*corner)
	return Vector3.ZERO

func _normals(pts: PackedVector3Array, indices: PackedInt32Array, rest: PackedVector3Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(pts.size())
	for j in range(0,indices.size(),3):
		var a := indices[j]
		var b := indices[j+1]
		var c := indices[j+2]
		var n := (pts[c]-pts[a]).cross(pts[b]-pts[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in pts.size():
		var n := normals[i].normalized()
		normals[i] = n if n.dot(rest[i])>0.65 else rest[i]
	return normals


func hair() -> void:
	# A fitted hairline and hand-combed tapered ridges, with a left part.
	var centre := Vector3(0,0.115,0.013)
	for k in 62:
		var a := k*TAU/62
		var last := []
		var length := 1.83-0.65*cos(a)+0.055*sin(5*a)
		if kit: length-=0.086+0.12*sin(11*a)
		var tint := Color.WHITE.darkened(rng.randf_range(0.02,0.27))
		for j in 14:
			var u := float(j)/13
			var t := 0.017+u*length
			var turn := a+0.64*(1-u)+0.08*sin(6*u+a)
			var row := []
			for i in 5:
				var v := (i-2)*0.5
				var theta := turn+v*0.093*(1.04-pow(u,10))
				var relief := (1.0-v*v)*(0.004 if not kit else 0.007)*(0.74+0.29*cos(k*2.6+8*u))
				var n := Vector3(sin(t)*sin(theta),cos(t),-sin(t)*cos(theta))
				var r := Vector3(0.088,0.119,0.119) if not kit else Vector3(0.087,0.106,0.117)
				var p := centre+n*r+n*relief
				p.x -= 0.02*(1.0-u)
				row.append([p,(n+Vector3(cos(theta),0,sin(theta))*v*0.44).normalized(),Vector2(i*0.25,u),tint])
				if i and j:
					var st := batch("highlight" if k%5==0 else "hair")
					for val: Array in [last[i-1],row[i-1],row[i],last[i-1],row[i],last[i]]:
						point(st,val[0],val[1],val[2],val[3])
			last = row
	oval("hair",centre+Vector3(-0.006,0.038,0.013),Vector3(0.083,0.073,0.098),Basis.IDENTITY,22)

func hat() -> void:
	var tilt := Basis(Vector3.RIGHT,0.085)*Basis(Vector3.BACK,-0.038)
	var rows := [[0.14,0.091,0.11],[0.144,0.171,0.19],[0.149,0.182,0.203],
		[0.155,0.181,0.204],[0.158,0.167,0.187],[0.164,0.114,0.132],
		[0.177,0.111,0.13],[0.21,0.108,0.126],[0.24,0.105,0.12],
		[0.26,0.102,0.112],[0.267,0.087,0.098],[0.253,0.068,0.079],[0.248,0.002,0.002]]
	var prev := []
	for j in rows.size():
		var row := []
		for i in 65:
			var a := i*TAU/64
			var bend := (0.024*sin(a)*sin(a)-0.019*cos(a)+0.004*sin(3*a)) if j>0 and j<5 else 0.0
			var pinch := 0.021*exp(-pow((absf(sin(a))-0.49)*4.9,2))*maxf(0,cos(a)) if j>=8 else 0.0
			row.append(tilt*Vector3(sin(a)*(rows[j][1]-pinch),rows[j][0]+bend,-cos(a)*rows[j][2]))
			if j and i:
				quad("binding" if j==3 else "felt",prev[i-1],prev[i],row[i],row[i-1],Color.WHITE,Rect2(i/64.0,j/12.0,0.016,0.083))
		prev = row
	loft("binding",Vector3.ZERO,[[0.165,0.116,0.135],[0.171,0.115,0.134],[0.196,0.113,0.133],[0.199,0.112,0.13]],48,0.006,tilt)
	for y in [0.171,0.19]:
		loft("welt",Vector3.ZERO,[[y,0.116,0.135],[y+0.002,0.116,0.135]],48,0,tilt)
	box("brass",tilt*Vector3(-0.074,0.182,0.103),Vector3(0.028,0.023,0.008),tilt*Basis(Vector3.UP,-0.73))

func sculpt(parent: Node3D, helper: bool, palette: Dictionary) -> Node3D:
	materials = palette
	kit = helper
	mat("face","fff6ed",0.68,0,"portraits")
	mat("hair","643823" if kit else "37241c",0.65)
	mat("highlight","825037" if kit else "583927",0.58)
	mat("ear","a55c46" if kit else "935538")
	cranium(parent)
	hair()
	for s: int in [-1,1]:
		oval("skin",Vector3(s*0.078,0.072,0.002),Vector3(0.016,0.029,0.017),Basis(Vector3.RIGHT,0.3))
		oval("ear",Vector3(s*0.09,0.075,-0.002),Vector3(0.005,0.017,0.009))
		oval("hair",Vector3(s*0.077,0.106,-0.026),Vector3(0.006,0.026,0.014),Basis(Vector3.RIGHT,0.23))
	if kit: flat_cap()
	else: hat()
	flush(parent,"Portrait")
	# Hinged lids are on the actual orbital surface. Their pivot is above
	# the eye and a separate seam marks the lash line during a blink.
	var lids := Node3D.new()
	parent.add_child(lids)
	lids.position = Vector3(0,0.104,0)
	mat("lid","bf8061" if helper else "aa6e51")
	for s in [-1,1]:
		var last := Vector3.ZERO
		for k in 11:
			var angle: float = s*(0.21+k*0.046)
			var b := surface(angle,0.094)-lids.position
			b.z -= 0.003
			b.y -= sin(PI*k/10)*0.006
			var h := Vector3(0,0.016,0)
			if k:
				quad("lid",last+h,b+h,b,last)
				beam("hair",last,b,0.0016)
			last = b
	flush(lids,"Lids")
	lids.hide()
	return lids

func flat_cap() -> void:
	var tilt := Basis(Vector3.RIGHT,-0.021)*Basis(Vector3.BACK,0.067)
	var crown := [[0.122,0.093,0.117],[0.143,0.109,0.129,0,-0.008],[0.157,0.114,0.143,0,-0.014],[0.18,0.112,0.136,0,-0.006],[0.208,0.099,0.108,0,0.008],[0.232,0.068,0.076,0,0.022],[0.246,0.021,0.025,0,0.029],[0.248,0.002,0.002,0,0.029]]
	loft("felt",Vector3.ZERO,crown,48,0.031,tilt)
	loft("binding",Vector3.ZERO,[[0.118,0.094,0.119],[0.13,0.099,0.123]],40,0.01,tilt)
	oval("felt",tilt*Vector3(0,0.141,-0.102),Vector3(0.094,0.009,0.067),tilt*Basis(Vector3.RIGHT,-0.034),24)
	oval("binding",tilt*Vector3(0,0.248,0.029),Vector3(0.011,0.006,0.011))
	for k in 8:
		var prev := Vector3.ZERO
		for j in range(2,crown.size()):
			var row: Array = crown[j]
			var p := tilt*Vector3(row[1]*cos(k*PI/4),row[0]+0.001,row[2]*sin(k*PI/4)+row[4])
			if j>2: beam("binding",prev,p,0.0017)
			prev = p

# Timings are spoken beats in the subtitle, in seconds. Pauses between
# clauses close the lips. Waiting for input never loops the question.
const QUESTION := [0.09,0.27,0.48,0.69,0.89, 1.29,1.45,1.62,1.79,1.96,2.19,2.44]
const PROMISE := [0.065,0.24,0.38,0.55,0.69,0.88,1.04]
const REPLY := [1.24,1.42,1.58,1.78,2.04]
const DECLINE := [0.08,0.28,0.44, 0.82,0.97,1.14,1.26,1.43,1.61,1.78,1.96,2.14]
var beats := []
var speech_time := 0.0
var feeling := Vector4.ZERO

func speak(phrase: Array) -> void:
	beats = phrase
	speech_time = 0

func animate(dt: float, mood: Vector4) -> void:
	feeling = feeling.lerp(mood,1.0-exp(-dt*9))
	speech_time += dt
	var opening := 0.0
	var purse := 0.0
	for i in beats.size():
		var t: float = speech_time-beats[i]
		if absf(t)>0.19: continue
		var accent: float = [0.53,0.31,0.74,0.39,0.58][i%5]
		var syllable := smoothstep(-0.087,0,t)*(1-smoothstep(0.014,0.139,t))
		opening = maxf(opening,accent*syllable)
		if i%4 in [1,3]: purse = maxf(purse,0.69*syllable)
	face.set_blend_shape_value(0,opening)
	face.set_blend_shape_value(1,purse)
	face.set_blend_shape_value(2,feeling.x)
	face.set_blend_shape_value(3,feeling.y)
	face.set_blend_shape_value(4,feeling.z)
	face.set_blend_shape_value(5,feeling.w)

func quiet() -> void:
	feeling = Vector4.ZERO
	speak([])
