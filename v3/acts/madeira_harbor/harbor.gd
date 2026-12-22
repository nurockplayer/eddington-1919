extends Node3D


func _ready() -> void:
	var basalt := _material(Color("#30323a"), 0.93)
	var iron := _material(Color("#34363d"), 0.63)
	for i in range(9):
		var x := (i - 4) * 0.85
		_box(self, Vector3(x, 0.15, -2.06), Vector3(0.84, 0.67, 0.30), basalt)
		_box(self, Vector3(x, 0.52, -2.06), Vector3(0.842, 0.09, 0.37), basalt)
	_box(self, Vector3(0, -0.17, 0.3), Vector3(12, 0.3, 5.0), basalt)
	for x in [-3.39, -2.55, -1.70, -0.85, 0.0, 0.85, 1.70, 2.55, 3.39]:
		_box(self, Vector3(x, 0.69, -2.06), Vector3(0.027, 0.27, 0.027), iron)
	_box(self, Vector3(0, 0.82, -2.06), Vector3(6.8, 0.039, 0.053), iron)

	_headland(Vector3(-35, -2.8, -31), PackedVector2Array([
		Vector2(-51, 23), Vector2(-41, 27), Vector2(-30, 23), Vector2(-25, 24),
		Vector2(-16, 18), Vector2(-10, 13), Vector2(-6, 12), Vector2(0, 8),
		Vector2(5, 9), Vector2(12, 5), Vector2(16, 5), Vector2(23, 1.3),
		Vector2(27, 0),
	]), Color("#252d3a"))
	_headland(Vector3(66, -2.8, -93), PackedVector2Array([
		Vector2(-35, 0), Vector2(-28, 2.0), Vector2(-20, 4.0), Vector2(-15, 3.0),
		Vector2(-11, 7.0), Vector2(-4, 8.0), Vector2(3, 13), Vector2(8, 12),
		Vector2(12, 16), Vector2(17, 17), Vector2(21, 21), Vector2(26, 19),
		Vector2(30, 22), Vector2(39, 25), Vector2(51, 24),
	]), Color("#394452"))
	_steamer(Vector3(-12, -2.67, -42), deg_to_rad(-13), 1.0)
	_steamer(Vector3(16, -2.68, -58), deg_to_rad(163), 0.81)


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	_place(parent, at, box, mat)


func _place(parent: Node3D, at: Vector3, shape: Mesh, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance


func _headland(origin: Vector3, crest: PackedVector2Array, color: Color) -> void:
	var ridges := SurfaceTool.new()
	ridges.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(crest.size() - 1):
		var a := crest[i]
		var b := crest[i + 1]
		var shoulder := float(i % 3) * 0.11 + 0.36
		var a_peak := origin + Vector3(a.x * 1.25, a.y, -15)
		var b_peak := origin + Vector3(b.x * 1.25, b.y, -15)
		var a_slope := origin + Vector3(a.x * 1.20, a.y * shoulder, -3 - float(i % 4))
		var b_slope := origin + Vector3(b.x * 1.20, b.y * (float((i + 1) % 3) * 0.11 + 0.36), -3 - float((i + 1) % 4))
		var a_water := origin + Vector3(a.x * 1.25, -0.10, 5 + float(i % 3))
		var b_water := origin + Vector3(b.x * 1.25, -0.10, 5 + float((i + 1) % 3))
		ridges.set_color(color.lightened(float(i % 4) * 0.017))
		for vertex in [a_peak, b_peak, a_slope, a_slope, b_peak, b_slope]:
			ridges.add_vertex(vertex)
		ridges.set_color(color.darkened(0.16 + float(i % 3) * 0.04))
		for vertex in [a_slope, b_slope, a_water, a_water, b_slope, b_water]:
			ridges.add_vertex(vertex)
	ridges.generate_normals()
	var rock := _material(Color.WHITE, 0.96)
	rock.cull_mode = BaseMaterial3D.CULL_DISABLED
	rock.vertex_color_use_as_albedo = true
	rock.vertex_color_is_srgb = true
	_place(self, Vector3.ZERO, ridges.commit(), rock)


func _steamer(at: Vector3, heading: float, size: float) -> void:
	var ship := Node3D.new()
	ship.position = at
	ship.rotation.y = heading
	ship.scale = Vector3.ONE * size
	add_child(ship)
	var hull := CSGPolygon3D.new()
	hull.polygon = PackedVector2Array([
		Vector2(-4.9, 0.10), Vector2(-3.5, 0.78), Vector2(2.9, 0.78), Vector2(4.6, 0.36),
		Vector2(4.7, -0.30), Vector2(3.1, -0.78), Vector2(-3.5, -0.78), Vector2(-4.9, -0.10),
	])
	hull.depth = 0.67
	hull.rotation.x = PI / 2
	hull.position.y = -0.17
	hull.material = _material(Color("#252832"), 0.72)
	ship.add_child(hull)
	var deck := _material(Color("#868b91"), 0.79)
	var funnel := _material(Color("#584046"), 0.65)
	var dark := _material(Color("#242631"), 0.71)
	_box(ship, Vector3(0.18, 0.55, 0), Vector3(5.55, 0.31, 1.38), deck)
	_box(ship, Vector3(-0.41, 0.79, 0), Vector3(3.67, 0.26, 1.06), deck)
	_box(ship, Vector3(-1.70, 1.00, 0), Vector3(0.88, 0.20, 0.91), deck)
	_box(ship, Vector3(-1.81, 1.05, 0.457), Vector3(0.51, 0.057, 0.01), dark)
	_cylinder(ship, Vector3(0.33, 1.24, 0), 0.22, 0.77, funnel).rotation.z = -0.11
	_cylinder(ship, Vector3(0.38, 1.63, 0), 0.23, 0.125, dark).rotation.z = -0.11
	for x in [-3.30, 2.95]:
		_cylinder(ship, Vector3(x, 1.45, 0), 0.034, 1.90, dark).rotation.z = -0.07
	for x in [0.97, 1.69]:
		for z in [-0.64, 0.64]:
			_box(ship, Vector3(x, 0.82, z), Vector3(0.61, 0.14, 0.20), deck)


func _cylinder(parent: Node3D, at: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 16
	return _place(parent, at, cylinder, mat)
