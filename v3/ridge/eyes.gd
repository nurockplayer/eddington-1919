extends "geometry.gd"
## The visible cornea is a curved inset in the orbital surface. Iris and lid
## share the same centre of curvature so a side glance stays under the lashes.
const R := 0.036
const HALF := 0.0155
var irises: Array[Node3D] = []
var lids := MeshInstance3D.new()
var aim := Vector2.ZERO
var helper := false

func fit(head: Node3D, kit: bool) -> void:
	helper = kit
	mat("white","ae9990",0.54)
	mat("iris","ffffff",0.32)
	materials.iris.metallic_specular = 0.18
	materials.white.metallic_specular = 0.17
	mat("lash","fff2e9",0.63,0,"portraits")
	mat("glint","edebd9",0.12)
	materials.glint.emission_enabled = true
	materials.glint.emission = Color("a7c7d8")
	materials.glint.emission_energy_multiplier = 0.44
	for side: float in [-1,1]:
		var pivot := Node3D.new()
		head.add_child(pivot)
		pivot.position = _centre(side)
		irises.append(pivot)
		_iris(side)
		var iris := flush(pivot,"Iris")
		iris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lids(head)
	var whites := flush(head,"Sclera")
	whites.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _centre(side: float) -> Vector3:
	return Vector3(side*0.021,0.094,-0.0576)

func _arc(side: float, u: float, y: float, depth: float) -> Vector3:
	var x := side*(0.0126+HALF*u)
	return Vector3(x,y,-sqrt(R*R-x*x-y*y)-depth)

func _iris(side: float) -> void:
	var st := batch("iris")
	var old := []
	var palette := [Color("120f13"),Color("181416"),Color("835735"),Color("677465" if helper else "68452e"),Color("27302c"),Color("1c2021")]
	for j in 6:
		var radius: float = [0.0,0.00256,0.00291,0.00488,0.00586,0.00629][j]
		var ring := []
		for k in 41:
			var a := TAU*(k%40)/40.0
			var y := sin(a)*radius+0.00042
			var p := _arc(side,cos(a)*radius/HALF,y,0.00023)
			var shade := 0.07+0.23*smoothstep(0,0.004,y)+0.12*sin(a*17)*sin(a*9)
			ring.append([p,p.normalized(),Vector2(cos(a),sin(a)),palette[j].darkened(shade)])
			if j and k:
				var strip := [old[k-1],ring[k-1],ring[k],old[k-1],ring[k],old[k]]
				if side<0: strip.reverse()
				for v: Array in strip:
					point(st,v[0],v[1],v[2],v[3])
		old = ring
	var spot := _arc(side,side*0.12,0.002,0.00044)
	oval("glint",spot,Vector3(0.00077,0.00061,0.00041),Basis.IDENTITY,8)

func _lids(head: Node3D) -> void:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Blink")
	var open := SurfaceTool.new()
	open.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shut := PackedVector3Array()
	var eye := batch("white")
	for side: float in [-1,1]:
		var prev := []
		for k in 29:
			var u := k/14.0-1.0
			var arch := pow(1-absf(u)*absf(u),0.82)
			var line := 0.0012*u-0.00052
			var row := []
			for j in 9:
				var t := j/8.0
				var y := line+lerpf(-0.0041,0.00585,t)*arch
				var p := _arc(side,u,y,0)
				var shade := 0.15+0.34*t*t*t+0.24*pow(u,4)
				row.append([_centre(side)+p,p.normalized(),Vector2(u,t),Color.WHITE.darkened(shade)])
				if k and j:
					var strip := [prev[j-1],row[j-1],row[j],prev[j-1],row[j],prev[j]]
					if side<0: strip.reverse()
					for v: Array in strip:
						point(eye,v[0],v[1],v[2],v[3])
			prev = row
		for up: float in [-1,1]:
			prev = []
			for k in 29:
				var u := k/14.0-1.0
				var arch := pow(1-u*u,0.82)
				var line := 0.0012*u-0.00052
				var lip := line+arch*(0.00412 if up>0 else -0.00353)
				var stop := line-arch*0.0023
				var row := []
				for j in 6:
					var t: float = [0.0,0.075,0.23,0.48,0.74,1.0][j]
					var end := line+up*(0.009+0.002*arch)
					var depth: float = [0.0011,0.00118,0.00128,0.00094,-0.0016,-0.005][j]
					var p := _arc(side,u,lerpf(lip,end,t),depth)
					var closed := _arc(side,u,lerpf(stop,end,t),maxf(depth,0.00152-0.006*smoothstep(0.67,1,t)))
					var px := (1354 if helper else 468)+side*(115+u*51)
					var py := (383 if helper else 385)-up*(20+15*t)
					var shade := 0.34 if up>0 and j==0 else (0.67 if j==0 else 0.97)
					row.append([_centre(side)+p,p.normalized(),Vector2(px/1774,py/887),Color(shade,shade,shade),_centre(side)+closed])
					if j and k:
						var strip := [prev[j-1],row[j-1],row[j],prev[j-1],row[j],prev[j]]
						if side*up<0: strip.reverse()
						for v: Array in strip:
							point(open,v[0],v[1],v[2],v[3])
							shut.append(v[4])
				prev = row
	var arrays := open.commit_to_arrays()
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(shut.size()))
	var blink := []
	blink.resize(Mesh.ARRAY_MAX)
	blink[Mesh.ARRAY_VERTEX] = shut
	blink[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[blink])
	mesh.surface_set_material(0,materials.lash)
	lids.mesh = mesh
	lids.name = "Eyelids"
	head.add_child(lids)

func track(dt: float, direction: Vector2, blink: float) -> void:
	# Angles of the corneal patch are smaller than rotation of a full globe.
	aim = aim.lerp(direction.limit_length(0.31),1-exp(-dt*32))
	for i in 2:
		irises[i].rotation = Vector3(clampf(aim.y*0.36,-0.071,0.065),aim.x*0.29+(2*i-1)*0.008,0)
	lids.set_blend_shape_value(0,clampf(blink,0,1))
