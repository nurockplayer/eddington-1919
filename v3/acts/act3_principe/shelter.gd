extends Node3D

const SEA := preload("res://v3/acts/act3_principe/sea.gdshader")

const HORIZON_STRIP := preload("res://v3/acts/act3_principe/act3-horizon-strip-v1.png")
const LINEN_NORMAL := preload("res://v3/acts/act3_principe/rough-linen-normal.png")
const LINEN_ROUGHNESS := preload("res://v3/acts/act3_principe/rough-linen-roughness.jpg")
const ROOF_X := Vector2(-0.195, 2.435)
const ROOF_Z := Vector2(-1.525, 1.225)
const CLOTH_REPEAT := 0.30

var _sea_material := ShaderMaterial.new()
@onready var _interior_layer: int = $SeaOpening.light_cull_mask

func _ready() -> void:
	var timber := _material("#694e3b", 0.83)
	timber.disable_ambient_light = true
	var frame := _material("#302821", 0.83)
	frame.disable_ambient_light = true
	_fit_canvas(frame)

	_box("Damp bench", Vector3(0.42, 0.96, -1.35), Vector3(0.91, 0.10, 0.72), frame)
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


func _fit_canvas(frame: StandardMaterial3D) -> void:
	var cloth := _material("#302c27", 0.96)
	cloth.disable_ambient_light = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.metallic_specular = 0.0
	cloth.normal_enabled = true
	cloth.normal_texture = LINEN_NORMAL
	cloth.normal_scale = 0.24
	cloth.roughness_texture = LINEN_ROUGHNESS
	# Woven fibres scatter light through the panel as well as reflecting it.
	cloth.backlight_enabled = true
	cloth.backlight = Color.WHITE

	_cloth_patch("Canvas roof", Vector2i(64, 64), cloth, _roof_point)
	for edge: float in [0.0, 1.0]:
		_cloth_patch("Canvas eave fold", Vector2i(64, 8), cloth,
			func(u: float, v: float) -> Vector3:
				var point := _roof_point(u, edge + (1.0 - 2.0 * edge) * v * 0.022)
				point.y -= 0.006 * sin(PI * v) + 0.001
				return point)
	_cloth_patch("Canvas opening fold", Vector2i(8, 64), cloth,
		func(u: float, v: float) -> Vector3:
			var point := _roof_point(u * 0.025, v)
			point.y -= 0.006 * sin(PI * u) + 0.001
			return point)
	_box("Eave", Vector3(1.12, 2.39, -1.49), Vector3(2.64, 0.045, 0.065), frame)
	$Eave.rotation.z = atan2(-0.21, ROOF_X.y - ROOF_X.x)
	_box("Rafter", Vector3(-0.17, 2.48, -0.15), Vector3(0.052, 0.048, 2.74), frame)
	_box("Post", Vector3(2.39, 1.14, -1.47), Vector3(0.08, 2.28, 0.08), frame)

	var passage_z := Vector2(-0.68, -0.17)
	var passage_y := Vector2(0.85, 1.39)
	var panels := [
		Rect2(ROOF_Z.x, 0.18, ROOF_Z.y - ROOF_Z.x, 0.67),
		Rect2(ROOF_Z.x, 1.39, ROOF_Z.y - ROOF_Z.x, 0.86),
		Rect2(ROOF_Z.x, 0.85, passage_z.x - ROOF_Z.x, 0.54),
		Rect2(passage_z.y, 0.85, ROOF_Z.y - passage_z.y, 0.54),
	]
	for panel: Rect2 in panels:
		_cloth_patch("Canvas wall panel", Vector2i(48, 20), cloth,
			func(u: float, v: float) -> Vector3:
				var at := panel.position + Vector2(u, v) * panel.size
				return _wall_point(at.x, at.y), true)
	for join: float in [0.85, 1.39]:
		var away_from_opening := signf(join - 1.12)
		_cloth_patch("Canvas wall seam", Vector2i(64, 8), cloth,
			func(u: float, v: float) -> Vector3:
				var point := _wall_point(lerpf(ROOF_Z.x, ROOF_Z.y, u),
					join + (1.0 - v) * 0.024 * away_from_opening)
				point.x -= 0.001 + 0.004 * sin(PI * v)
				return point, true)

	var center := Vector2(passage_z.x + passage_z.y, passage_y.x + passage_y.y) / 2.0
	var half_size := Vector2(passage_z.y - passage_z.x, passage_y.y - passage_y.x) / 2.0
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	_cloth_patch("Canvas passage binding", Vector2i(64, 8), cloth,
		func(u: float, v: float) -> Vector3:
			var side := mini(int(u * 4.0), 3)
			var square: Vector2 = corners[side].lerp(corners[(side + 1) % 4], u * 4.0 - side)
			var round_edge := square / pow(pow(absf(square.x), 4) + pow(absf(square.y), 4), 0.25)
			var at := center + square.lerp(round_edge * 0.96, v) * (half_size + Vector2(0.012, 0.012))
			var point := _wall_point(at.x, at.y)
			point.x -= 0.003 + 0.013 * sin(PI * v) + 0.012 * v
			return point, true)


func _roof_point(u: float, v: float) -> Vector3:
	var sag := 0.031 * sin(PI * u) * sin(PI * v)
	var fold := 0.007 * sin(TAU * v * 3.0) * sin(PI * u) * sin(PI * v)
	return Vector3(lerpf(ROOF_X.x, ROOF_X.y, u), 2.46 - 0.21 * u - sag + fold,
		lerpf(ROOF_Z.x, ROOF_Z.y, v))


func _wall_point(z: float, y: float) -> Vector3:
	var across := inverse_lerp(ROOF_Z.x, ROOF_Z.y, z)
	var down := sin(PI * inverse_lerp(0.18, 2.25, y))
	var tension := 0.016 * sin(PI * across) + 0.006 * sin(TAU * 4.0 * across)
	return Vector3(2.41 - tension * down, y, z)


func _cloth_patch(label: String, steps: Vector2i, cloth: StandardMaterial3D,
		point_at: Callable, wall_uv: bool = false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in range(steps.y + 1):
		for x in range(steps.x + 1):
			var point: Vector3 = point_at.call(float(x) / steps.x, float(y) / steps.y)
			var uv := Vector2(point.z, point.y) if wall_uv else Vector2(point.x, point.z)
			surface.set_uv(uv / CLOTH_REPEAT)
			surface.add_vertex(point)
	var stride := steps.x + 1
	for y in range(steps.y):
		for x in range(steps.x):
			var first := y * stride + x
			for index: int in [first, first + 1, first + stride + 1,
					first, first + stride + 1, first + stride]:
				surface.add_index(index)
	surface.generate_normals()
	surface.generate_tangents()
	var panel := MeshInstance3D.new()
	panel.name = label
	panel.layers = _interior_layer
	panel.mesh = surface.commit()
	panel.material_override = cloth
	add_child(panel, true)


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
	interior_earth.albedo_color = Color("#23251f")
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
