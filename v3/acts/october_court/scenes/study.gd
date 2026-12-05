extends Node3D

const WOOD := preload("res://slice3d/assets/wood/wood_table_large_diff_2k.jpg")
const WOOD_NORMAL := preload("res://slice3d/assets/wood/wood_table_large_nor_gl_2k.jpg")
const WOOD_ROUGH := preload("res://slice3d/assets/wood/wood_table_large_rough_2k.jpg")


func _ready() -> void:
	var oak := _material(Color("#8f7b65"))
	oak.albedo_texture = WOOD
	oak.normal_enabled = true
	oak.normal_texture = WOOD_NORMAL
	oak.normal_scale = 0.31
	oak.roughness_texture = WOOD_ROUGH
	oak.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	var oak_edge := oak.duplicate() as StandardMaterial3D
	oak_edge.albedo_color = Color("#645449")
	var plaster := _material(Color("#686963"))
	var stone := _material(Color("#5a5e60"))
	var lead := _material(Color("#44494b"))
	lead.metallic = 0.55

	_box(self, Vector3(2.38, 0.064, 1.54), Vector3(0, 0.788, -0.08), oak_edge)
	# The desktop uses the horizontal UV face of a box, with scan grain running along its span.
	_box(self, Vector3(2.34, 0.020, 1.50), Vector3(0, 0.825, -0.08), oak)
	for x in [-1.065, 1.065]:
		for z in [-0.61, 0.51]:
			_box(self, Vector3(0.105, 0.70, 0.105), Vector3(x, 0.35, z), oak_edge)
	_box(self, Vector3(2.22, 0.125, 0.045), Vector3(0, 0.69, 0.631), oak_edge)
	_box(self, Vector3(6, 0.1, 7), Vector3(0, -0.065, -0.7), oak_edge)

	# The reveal is an opening in the back wall. Dusk shadows fall through its leadwork.
	var wall_z := -2.68
	_box(self, Vector3(6, 0.73, 0.20), Vector3(0, 0.365, wall_z), oak_edge)
	_box(self, Vector3(6, 0.67, 0.20), Vector3(0, 2.683, wall_z), plaster)
	_box(self, Vector3(1.75, 1.62, 0.20), Vector3(-2.125, 1.54, wall_z), plaster)
	_box(self, Vector3(1.49, 1.62, 0.20), Vector3(2.255, 1.54, wall_z), plaster)
	_box(self, Vector3(0.18, 3, 6), Vector3(-3, 1.50, -0.3), plaster)
	_box(self, Vector3(0.18, 3, 6), Vector3(3, 1.50, -0.3), plaster)
	_box(self, Vector3(2.99, 0.085, 0.38), Vector3(0.13, 0.754, wall_z), stone)
	_box(self, Vector3(2.99, 0.12, 0.24), Vector3(0.13, 2.29, wall_z), stone)
	for x in [-1.20, -0.31, 0.57, 1.46]:
		_box(self, Vector3(0.085, 1.57, 0.22), Vector3(x, 1.53, wall_z), stone)
	_box(self, Vector3(2.74, 0.055, 0.09), Vector3(0.13, 1.57, wall_z), stone)
	for x in [-0.76, 0.13, 1.02]:
		for y in [0.875, 1.104, 1.333, 1.562, 1.791, 2.020]:
			for i in range(-2, 2):
				var edge_x: float = x + i * 0.201
				_leading(Vector2(edge_x, y), Vector2(edge_x + 0.1005, y + 0.1145), wall_z, lead)
				_leading(Vector2(edge_x + 0.1005, y + 0.1145), Vector2(edge_x + 0.201, y), wall_z, lead)
				_leading(Vector2(edge_x, y + 0.229), Vector2(edge_x + 0.1005, y + 0.1145), wall_z, lead)
				_leading(Vector2(edge_x + 0.1005, y + 0.1145), Vector2(edge_x + 0.201, y + 0.229), wall_z, lead)

	for x in range(-25, 26, 5):
		_box(self, Vector3(0.026, 0.66, 0.025), Vector3(x * 0.11, 0.359, -2.56), oak)
	_box(self, Vector3(5.85, 0.057, 0.035), Vector3(0, 0.17, -2.549), oak_edge)
	_box(self, Vector3(5.85, 0.034, 0.035), Vector3(0, 0.67, -2.549), oak_edge)
	_build_roofline()


func _build_roofline() -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#32486d"), Color("#8599b0"), Color("#a1abb4")])
	gradient.offsets = PackedFloat32Array([0.0, 0.69, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.5, 0.13)
	texture.fill_to = Vector2(0.5, 0.82)
	var sky := _material(Color.WHITE, true)
	sky.albedo_texture = texture
	var backdrop := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(54, 26)
	backdrop.mesh = quad
	backdrop.material_override = sky
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop.position = Vector3(0, 9.2, -25)
	add_child(backdrop)

	var stone := _material(Color("#45556e"), true)
	var roof := _material(Color("#36455b"), true)
	for house: Vector3 in [Vector3(-6.0, 1.22, 0.8), Vector3(-3.0, 1.08, 1.15),
			Vector3(-0.4, 0.95, 0.88), Vector3(2.3, 1.32, 1.24), Vector3(5.0, 1.08, 1.04)]:
		var x := house.x
		var height := house.y
		var width := house.z
		_box(self, Vector3(width * 2, height, 0.8), Vector3(x, height * 0.5, -9), stone)
		for side in [-1, 1]:
			var slope := _box(self, Vector3(width * 1.18, 0.09, 0.87),
				Vector3(x + side * width * 0.5, height + width * 0.28, -9), roof)
			slope.rotation.z = -side * 0.49
		_box(self, Vector3(0.29, 0.54, 0.3), Vector3(x + width * 0.54, height + 0.32, -9), stone)
		_box(self, Vector3(0.35, 0.07, 0.36), Vector3(x + width * 0.54, height + 0.62, -9), roof)


func _leading(a: Vector2, b: Vector2, z: float, material: Material) -> void:
	var middle := (a + b) / 2.0
	var came := _box(self, Vector3(a.distance_to(b) + 0.003, 0.0055, 0.009),
		Vector3(middle.x, middle.y, z), material)
	came.rotation.z = (b - a).angle()


func _material(color: Color, unshaded := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.79
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _box(parent: Node3D, dimensions: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	instance.position = at
	return instance
