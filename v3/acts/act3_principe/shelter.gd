extends Node3D

const SEA := preload("res://v3/acts/act3_principe/sea.gdshader")

const HORIZON_STRIP := preload("res://v3/acts/act3_principe/act3-horizon-strip-v1.png")

var _sea_material := ShaderMaterial.new()

func _ready() -> void:
	var timber := _material("#694e3b", 0.83)
	var canvas := _material("#a99d83", 0.96)
	canvas.backlight_enabled = true
	canvas.backlight = Color(0.64, 0.55, 0.41)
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

	var earth := _material("#484e43", 0.94)
	earth.metallic_specular = 0.0
	_box("Damp clearing", Vector3(0.0, -0.31, 5.0), Vector3(36.0, 0.60, 24.0), earth)
	var water := MeshInstance3D.new()
	water.name = "Atlantic"
	water.position.y = -150.0
	var sea := PlaneMesh.new()
	sea.size = Vector2(52000.0, 52000.0)
	water.mesh = sea
	_sea_material.shader = SEA
	_sea_material.set_shader_parameter("horizon_strip", HORIZON_STRIP)
	water.material_override = _sea_material
	add_child(water)


func set_sea_light(zenith: Vector3, horizon: Vector3, sun: Vector3, seconds: float,
		totality: bool, strip_opacity: float) -> void:
	_sea_material.set_shader_parameter("sky_fill", zenith)
	_sea_material.set_shader_parameter("horizon_fill", horizon)
	_sea_material.set_shader_parameter("sun_direction", sun)
	_sea_material.set_shader_parameter("clock", seconds)
	_sea_material.set_shader_parameter("totality", totality)
	_sea_material.set_shader_parameter("horizon_strip_opacity", strip_opacity)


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
