extends Node3D

const Part := preload("res://slice3d/assets/instrument/mesh.gd")
const WOOD := preload("res://slice3d/assets/wood/wood_table_large_diff_2k.jpg")
const GRAIN := preload("res://slice3d/assets/wood/wood_table_large_nor_gl_2k.jpg")
var emulsion := ShaderMaterial.new()
var pan := Node3D.new()
var wet := Vector2.ZERO
var tilt := 0.0
var time := 0.0


func _finish(tint: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic = metal
	return mat


func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0.045, 0.495, 0.31)
	camera.look_at(Vector3(0, 0.002, 0.006))
	camera.fov = 43
	camera.near = 0.01
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("160304")
	camera.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	camera.environment.glow_enabled = true
	camera.make_current()
	var oak := _finish(Color("997765"), 0.35)
	oak.albedo_texture = WOOD
	oak.normal_enabled = true
	oak.normal_texture = GRAIN
	oak.uv1_scale = Vector3(1.5, 1.5, 1.5)
	Part.cast(self, "Table", Vector3(0, -0.025, 0), Vector3(1.4, 0.05, 1), 0.005, oak, 0, 0.25, true)
	var brass := _finish(Color("d7af6c"), 0.25, 0.78)
	var enamel := _finish(Color("e8ddd0"), 0.23)
	var rim := _finish(Color("201e27"), 0.19, 0.34)
	var amber := _finish(Color("491b0f"), 0.12, 0.27)
	amber.clearcoat_enabled = true
	amber.clearcoat = 1.0
	add_child(pan)
	pan.position.y = 0.019
	Part.cast(pan, "Enamel", Vector3.ZERO, Vector3(0.405, 0.025, 0.354), 0.01, enamel)
	Part.cast(pan, "RolledLip", Vector3(0, 0.013, 0), Vector3(0.408, 0.009, 0.356), 0.004, rim)
	Part.cast(pan, "Basin", Vector3(0, 0.017, 0), Vector3(0.396, 0.004, 0.344), 0.002, enamel)
	emulsion.shader = preload("emulsion.gdshader")
	emulsion.set_shader_parameter("still", GameSettings.reduced_motion)
	Part.cast(pan, "Developer", Vector3(0, 0.019, 0), Vector3(0.368, 0.002, 0.318),
		0.001, emulsion, 0, 0.25, true)
	for i in 2:
		var at := Vector3(-0.34 + i * 0.094, 0, -0.12 - i * 0.065)
		var profile: Array[Vector2] = [Vector2.ZERO, Vector2(0.0, 0.038), Vector2(0.006, 0.042),
			Vector2(0.103, 0.042), Vector2(0.114, 0.037), Vector2(0.131, 0.019),
			Vector2(0.146, 0.019), Vector2(0.147, 0.023), Vector2(0.155, 0.023), Vector2(0.155, 0)]
		Part.turned(self, "Bottle%d" % i, at, profile, amber).rotation.z = PI / 2
		Part.turned(self, "Stopper%d" % i, at + Vector3.UP * 0.154,
			[Vector2(0, 0.018), Vector2(0.024, 0.022), Vector2(0.025, 0)], oak).rotation.z = PI / 2
		Part.turned(self, "Label%d" % i, at + Vector3.UP * 0.028,
			[Vector2(0, 0.0423), Vector2(0.055, 0.0423)], enamel).rotation.z = PI / 2
	for side in [-1.0, 1.0]:
		var tong := Part.cast(self, "Tong", Vector3(0.273 + 0.009 * side, 0.006, 0.037),
			Vector3(0.009, 0.009, 0.204), 0.003, brass)
		tong.rotation.y = -0.21 + side * 0.09
	for i in 32:
		var bead := MeshInstance3D.new()
		bead.mesh = SphereMesh.new()
		bead.position = Vector3(0.224 + 0.121 * absf(sin(i * 27.1)), 0.001, 0.211 * sin(i * 12.1))
		bead.scale = Vector3(1, 0.43, 1) * (0.002 + absf(cos(i * 1.64)) * 0.007)
		bead.material_override = amber
		add_child(bead)
	_lamp(Vector3(-0.27, 0.31, -0.14), Color("ff3821"), 0.74)
	_lamp(Vector3(0.29, 0.14, 0.15), Color("ff8358"), 0.17)


func _lamp(at: Vector3, tint: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = 0.91
	light.shadow_enabled = true
	light.light_size = 0.035
	add_child(light)


func immerse(texture: Texture2D) -> void:
	wet = Vector2.ZERO
	emulsion.set_shader_parameter("negative", texture)
	rock(0, 0.0)


func rock(direction: int, delta: float) -> void:
	time += delta
	tilt = move_toward(tilt, direction, 3.5 * delta)
	pan.rotation.z = 0.0 if GameSettings.reduced_motion else -tilt * 0.049
	wet.x = minf(1.0, wet.x + maxf(-tilt, 0.0) * delta / 1.85)
	wet.y = minf(1.0, wet.y + maxf(tilt, 0.0) * delta / 1.85)
	emulsion.set_shader_parameter("left_bath", wet.x)
	emulsion.set_shader_parameter("right_bath", wet.y)
	emulsion.set_shader_parameter("clock", time)
	emulsion.set_shader_parameter("swell", tilt)
