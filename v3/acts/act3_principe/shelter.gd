extends Node3D

const SEA := preload("res://v3/acts/act3_principe/sea.gdshader")

const HORIZON_STRIP := preload("res://v3/acts/act3_principe/act3-horizon-strip-v1.png")

var _sea_material := ShaderMaterial.new()
@onready var _interior_layer: int = $SeaOpening.light_cull_mask

func _ready() -> void:
	var timber := _material("#694e3b", 0.83)
	var canvas := _material("#353129", 0.96)
	timber.disable_ambient_light = true
	canvas.disable_ambient_light = true
	canvas.metallic_specular = 0.0
	var roof_canvas := canvas.duplicate() as StandardMaterial3D
	roof_canvas.albedo_color = Color("#7d7568")
	_box("Canvas roof", Vector3(1.12, 2.48, -0.15), Vector3(2.63, 0.04, 2.75), roof_canvas)
	# Leave a passage through the canvas side for the tube.
	_box("Canvas side upper", Vector3(2.41, 1.925, -0.15), Vector3(0.03, 1.07, 2.75), canvas)
	_box("Canvas side lower", Vector3(2.41, 0.515, -0.15), Vector3(0.03, 0.67, 2.75), canvas)
	_box("Canvas side forward", Vector3(2.41, 1.12, -1.1025), Vector3(0.03, 0.54, 0.845), canvas)
	_box("Canvas side rear", Vector3(2.41, 1.12, 0.5275), Vector3(0.03, 0.54, 1.395), canvas)
	_box("Eave", Vector3(1.12, 2.43, -1.51), Vector3(2.67, 0.07, 0.08), timber)
	_box("Post", Vector3(2.39, 1.24, -1.47), Vector3(0.08, 2.48, 0.08), timber)
	_box("Rafter", Vector3(-0.17, 2.43, -0.15), Vector3(0.06, 0.07, 2.74), timber)

	_box("Damp bench", Vector3(0.42, 0.96, -1.35), Vector3(0.91, 0.10, 0.72), timber)
	for x: float in [0.04, 0.81]:
		_box("Bench leg", Vector3(x, 0.45, -1.40), Vector3(0.11, 0.93, 0.14), timber)

	var earth := _material("#484e43", 0.94)
	earth.metallic_specular = 0.0
	_cut_clearing(earth)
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


func _cut_clearing(earth: Material) -> void:
	var pit := $PrincipeRig.find_child("weight_pit", true, false) as Node3D
	# Keep the clearing's original outer triangles. The sea view sees their distant silhouette.
	var outside := [Vector3(-18, -0.01, -7), Vector3(18, -0.01, -7),
		Vector3(18, -0.01, 17), Vector3(-18, -0.01, 17)]
	var inside: Array[Vector3] = []
	for corner: Vector3 in [Vector3(-0.1405, -0.01, -0.1145), Vector3(0.1405, -0.01, -0.1145),
			Vector3(0.1405, -0.01, 0.1145), Vector3(-0.1405, -0.01, 0.1145)]:
		inside.append(to_local(pit.to_global(corner)))
	var tiles := []
	for i in range(4):
		var next := (i + 1) % 4
		tiles.append([outside[i], outside[next], inside[next], inside[i]])
	_add_ground("Damp clearing", tiles, earth, 1)

	var interior_earth := earth.duplicate() as StandardMaterial3D
	interior_earth.disable_ambient_light = true
	# The sheltered floor covers the clearing up to the drip line, with a 1 mm separation.
	var floor_tiles := [[Vector3(-0.195, -0.009, -1.525), Vector3(2.435, -0.009, -1.525),
		Vector3(2.435, -0.009, 1.225), Vector3(-0.195, -0.009, 1.225)]]
	_add_ground("Damp clearing under roof", floor_tiles, interior_earth, _interior_layer)


func _add_ground(label: String, tiles: Array, material: Material, layers: int) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tile: Array in tiles:
		for index in [0, 1, 2, 0, 2, 3]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(tile[index])
	var clearing := MeshInstance3D.new()
	clearing.name = label
	clearing.layers = layers
	clearing.mesh = surface.commit()
	clearing.material_override = material
	add_child(clearing)


func set_sea_light(zenith: Vector3, horizon: Vector3, sun: Vector3, seconds: float) -> void:
	_sea_material.set_shader_parameter("sky_fill", zenith)
	_sea_material.set_shader_parameter("horizon_fill", horizon)
	_sea_material.set_shader_parameter("sun_direction", sun)
	_sea_material.set_shader_parameter("clock", seconds)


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
	mesh.layers = _interior_layer
	add_child(mesh)
