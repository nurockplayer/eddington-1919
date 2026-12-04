extends Node3D


func _ready() -> void:
	var timber := _material("#694e3b", 0.83)
	var canvas := _material("#a99d83", 0.96)
	_box("Canvas roof", Vector3(1.12, 2.48, -0.15), Vector3(2.63, 0.04, 2.75), canvas)
	_box("Canvas side", Vector3(2.41, 1.32, -0.15), Vector3(0.03, 2.28, 2.75), canvas)
	_box("Eave", Vector3(1.12, 2.43, -1.51), Vector3(2.67, 0.07, 0.08), timber)
	_box("Post", Vector3(2.39, 1.24, -1.47), Vector3(0.08, 2.48, 0.08), timber)
	_box("Rafter", Vector3(-0.17, 2.43, -0.15), Vector3(0.06, 0.07, 2.74), timber)

	var steel := _material("#292b2e", 0.53)
	steel.metallic = 0.40
	var brass := _material("#9e7740", 0.48)
	brass.metallic = 0.32
	var slide := _material("#2c2824", 0.75)
	var tube: Node3D = $Tube
	for section in range(2):
		_cylinder("SteelTube", Vector3(0, 0, -0.89 - 1.65 * section), 0.165, 1.65, steel, tube)
	_cylinder("Flange", Vector3(0, 0, -1.71), 0.188, 0.067, steel, tube)
	_cylinder("Breech", Vector3.ZERO, 0.174, 0.08, timber, tube)
	_box("PlateCarrier", Vector3(0, 0, 0.062), Vector3(0.198, 0.198, 0.040), timber, tube)
	_box("DarkSlide", Vector3(-0.055, 0, 0.088), Vector3(0.224, 0.148, 0.013), slide, tube)
	_box("SlideHandle", Vector3(-0.169, 0, 0.104), Vector3(0.019, 0.062, 0.025), brass, tube)
	for z: float in [-0.45, -2.85]:
		_box("PackingCase", Vector3(0, -0.69, z), Vector3(0.57, 1.06, 0.59), timber, tube)
		for side: float in [-1.0, 1.0]:
			var block := _box("VBlock", Vector3(0.102 * side, -0.145, z),
				Vector3(0.098, 0.135, 0.20), timber, tube)
			block.rotation.z = 0.65 * side

	_box("Damp bench", Vector3(0.42, 0.96, -1.35), Vector3(0.91, 0.10, 0.72), timber)
	for x: float in [0.04, 0.81]:
		_box("Bench leg", Vector3(x, 0.45, -1.40), Vector3(0.11, 0.93, 0.14), timber)
	var metronome := MeshInstance3D.new()
	metronome.name = "Metronome"
	metronome.position = Vector3(0.09, 1.122, -1.40)
	var case_mesh := PrismMesh.new()
	case_mesh.size = Vector3(0.14, 0.224, 0.127)
	metronome.mesh = case_mesh
	metronome.material_override = timber
	add_child(metronome)
	var pendulum := _box("Pendulum", Vector3(0.0, -0.020, 0.068), Vector3(0.007, 0.150, 0.007),
		brass, metronome)
	pendulum.rotation.z = -0.18
	_box("PendulumWeight", Vector3(0.005, 0.016, 0), Vector3(0.027, 0.026, 0.013), brass, pendulum)
	var stack := Node3D.new()
	stack.name = "CarrierStack"
	stack.position = Vector3(0.33, 1.025, -1.34)
	add_child(stack)
	for i in range(4):
		_box("Carrier", Vector3(0, i * 0.026, 0), Vector3(0.198, 0.021, 0.198), timber, stack)
		_box("CarrierPull", Vector3(0, i * 0.026, 0.104), Vector3(0.037, 0.010, 0.012), brass, stack)

	_box("Damp clearing", Vector3(0.0, -0.31, 1.0), Vector3(108.0, 0.60, 76.0),
		_material("#484e43", 0.75))
	_ridge(134.0, 3.0, 5.2, Color("#344445"), 941)
	_ridge(79.0, 2.0, 6.9, Color("#34443e"), 619)
	_ridge(42.0, -0.5, 5.8, Color("#303d32"), 172)


func _ridge(distance: float, base: float, height: float, color: Color, seed_value: int) -> void:
	var material := _material(color.to_html(false), 0.90)
	var terrain := SurfaceTool.new()
	terrain.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crowns := MultiMesh.new()
	crowns.transform_format = MultiMesh.TRANSFORM_3D
	crowns.use_colors = true
	var crown_mesh := SphereMesh.new()
	crown_mesh.radial_segments = 7
	crown_mesh.rings = 4
	crown_mesh.material = material
	crowns.mesh = crown_mesh
	crowns.instance_count = 160
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var last := Vector3(0.0, 0.0, 0.0)
	for i in range(81):
		var x := (float(i) - 40.0) * distance * 0.042
		var peak := base + height * (0.65 + 0.55 * sin(x / (distance * 0.24) + 0.4)
			+ 0.20 * sin(x / (distance * 0.08)))
		var edge := Vector3(x, peak, -distance + 0.10 * distance * cos(x / distance * 4.0))
		if i > 0:
			var a := last - Vector3(0.0, 25.0, -8.0)
			var b := edge - Vector3(0.0, 25.0, -8.0)
			for vertex in [a, last, edge, a, edge, b]:
				terrain.add_vertex(vertex)
			for j in range(2):
				var size := rng.randf_range(0.8, 1.7) * (distance / 48.0)
				var center := last.lerp(edge, rng.randf()) + Vector3(0.0, size * 0.18, 0.0)
				var basis := Basis.from_scale(Vector3(size * 1.5, size, size * 1.4))
				var index := (i - 1) * 2 + j
				crowns.set_instance_transform(index, Transform3D(basis, center))
				crowns.set_instance_color(index, Color.WHITE.darkened(rng.randf_range(0.0, 0.3)))
		last = edge
	terrain.generate_normals()
	var hill := MeshInstance3D.new()
	hill.mesh = terrain.commit()
	hill.material_override = material
	add_child(hill)
	var canopy := MultiMeshInstance3D.new()
	crown_mesh.material.vertex_color_use_as_albedo = true
	canopy.multimesh = crowns
	add_child(canopy)


func _material(hex: String, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.html(hex)
	material.roughness = roughness
	return material


func _box(label: String, at: Vector3, size: Vector3, material: StandardMaterial3D,
		parent: Node3D = null) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.position = at
	mesh.mesh = shape
	mesh.material_override = material
	(parent if parent != null else self).add_child(mesh)
	return mesh


func _cylinder(label: String, at: Vector3, radius: float, length: float,
		material: StandardMaterial3D, parent: Node3D) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = length
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.position = at
	mesh.rotation.x = PI * 0.5
	mesh.mesh = shape
	mesh.material_override = material
	parent.add_child(mesh)
