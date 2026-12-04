extends Node3D


func _ready() -> void:
	var timber := _material("#69696d", 0.65)
	_box("Roof", Vector3(-1.62, 2.76, 0.0), Vector3(2.92, 0.14, 2.48), timber)
	_box("Eave", Vector3(-1.62, 2.65, -1.17), Vector3(2.96, 0.18, 0.21), timber)
	_box("Post", Vector3(-1.98, 1.33, -1.16), Vector3(0.17, 2.66, 0.18), timber)
	_box("Rafter", Vector3(-0.54, 2.62, 0.0), Vector3(0.13, 0.12, 2.45), timber)

	var bench := _material("#63605c", 0.32)
	_box("Wet bench", Vector3(-1.03, 1.02, -2.02), Vector3(1.33, 0.10, 0.75), bench)
	for x in [-1.57, -0.48]:
		_box("Bench leg", Vector3(x, 0.48, -1.84), Vector3(0.13, 0.96, 0.14), timber)

	var metal := _material("#373337", 0.47)
	_box("Lantern foot", Vector3(-0.81, 1.09, -2.03), Vector3(0.18, 0.05, 0.17), metal)
	_box("Lantern shield", Vector3(-0.81, 1.21, -2.10), Vector3(0.15, 0.20, 0.05), metal)
	_box("Lantern cap", Vector3(-0.81, 1.32, -2.03), Vector3(0.19, 0.09, 0.17), metal)
	var flame := _material("#ffbf6e", 0.8)
	flame.emission_enabled = true
	flame.emission = Color("#ffb44e")
	flame.emission_energy_multiplier = 2.4
	_box("Filament", Vector3(-0.81, 1.17, -2.02), Vector3(0.018, 0.055, 0.018), flame)
	var light := SpotLight3D.new()
	light.position = Vector3(-0.80, 1.21, -1.99)
	light.rotation_degrees.x = -133.0
	light.light_color = Color("#ffb365")
	light.light_energy = 2.6
	light.spot_angle = 48.0
	light.spot_range = 0.77
	add_child(light)

	_box("Rain-dark clearing", Vector3(0.0, -0.31, 1.0), Vector3(108.0, 0.60, 76.0),
		_material("#484e43", 0.65))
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


func _box(label: String, at: Vector3, size: Vector3, material: StandardMaterial3D) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.position = at
	mesh.mesh = shape
	mesh.material_override = material
	add_child(mesh)
