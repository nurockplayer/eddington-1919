extends Node3D

const SEA := preload("res://v3/acts/act3_principe/sea.gdshader")

const HORIZON_STRIP := preload("res://v3/acts/act3_principe/act3-horizon-strip-v1.png")
const LINEN_NORMAL := preload("res://v3/acts/act3_principe/rough-linen-normal.png")
const LINEN_ROUGHNESS := preload("res://v3/acts/act3_principe/rough-linen-roughness.jpg")
const ROOF_X := Vector2(-0.195, 2.435)
const ROOF_Z := Vector2(-1.525, 1.225)
const CLOTH_REPEAT := 0.30
const PASSAGE_Z := Vector2(-0.68, -0.17)
const PASSAGE_Y := Vector2(0.85, 1.39)
const WALL_START := -1.39
# Wall coordinates are (z, y). The folds fan out from the binding and the post lacing.
const WALL_FOLDS := [
	Vector4(-0.17, 0.90, 0.20, 0.32),
	Vector4(-0.17, 0.99, 0.29, 0.53),
	Vector4(-0.17, 1.09, 0.37, 0.79),
	Vector4(-0.17, 1.19, 0.29, 1.12),
	Vector4(WALL_START, 0.62, -1.02, 0.30),
	Vector4(WALL_START, 0.80, -0.96, 0.63),
	Vector4(WALL_START, 0.98, -0.78, 0.83),
	Vector4(WALL_START, 1.16, -0.76, 1.03),
]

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
	var cloth := _material("#342c22", 0.96)
	cloth.disable_ambient_light = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.metallic_specular = 0.0
	cloth.normal_enabled = true
	cloth.normal_texture = LINEN_NORMAL
	cloth.normal_scale = 0.018
	cloth.roughness_texture = LINEN_ROUGHNESS
	cloth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	cloth.vertex_color_use_as_albedo = true
	# Woven fibres scatter light through the panel as well as reflecting it.
	cloth.backlight_enabled = true
	cloth.backlight = Color.WHITE

	var roof := cloth.duplicate() as StandardMaterial3D
	# The two faces of the thin sheet shade each other at grazing angles.
	roof.disable_receive_shadows = true
	_cloth_patch("Canvas roof", Vector2i(64, 64), roof, _roof_point, false, _roof_grade)
	var hem := roof.duplicate() as StandardMaterial3D
	hem.albedo_color = Color("#3b3227")
	for edge: float in [0.0, 1.0]:
		_cloth_patch("Canvas eave hem", Vector2i(64, 8), hem,
			func(u: float, v: float) -> Vector3:
				var point := _roof_point(u, edge + (1.0 - 2.0 * edge) * v * 0.018)
				point.y -= 0.007 * sin(PI * v) + 0.003
				return point, false, _roof_grade)
	_cloth_patch("Canvas opening hem", Vector2i(8, 64), hem,
		func(u: float, v: float) -> Vector3:
			var point := _roof_point(u * 0.026, v)
			point.y -= 0.007 * sin(PI * u) + 0.003
			return point)
	_box("Eave", Vector3(1.12, 2.305, -1.50), Vector3(2.62, 0.076, 0.066), frame)
	$Eave.rotation.z = atan2(-0.21, ROOF_X.y - ROOF_X.x)
	_box("Rafter", Vector3(-0.17, 2.48, -0.15), Vector3(0.052, 0.048, 2.74), frame)
	_box("Post", Vector3(2.39, 1.14, -1.47), Vector3(0.08, 2.28, 0.08), frame)

	var panels := [
		Rect2(WALL_START, 0.18, ROOF_Z.y - WALL_START, 0.67),
		Rect2(WALL_START, 1.39, ROOF_Z.y - WALL_START, 0.86),
		Rect2(WALL_START, PASSAGE_Y.x, PASSAGE_Z.x - WALL_START, PASSAGE_Y.y - PASSAGE_Y.x),
		Rect2(PASSAGE_Z.y, PASSAGE_Y.x, ROOF_Z.y - PASSAGE_Z.y, PASSAGE_Y.y - PASSAGE_Y.x),
	]
	for panel: Rect2 in panels:
		_cloth_patch("Canvas wall panel", Vector2i(192, 72), cloth,
			func(u: float, v: float) -> Vector3:
				var at := panel.position + Vector2(u, v) * panel.size
				return _wall_point(at.x, at.y), true,
			func(point: Vector3, _v: float) -> float:
				return 1.0 - 0.36 * _wall_crease(point.z, point.y).y)
	var thread := cloth.duplicate() as StandardMaterial3D
	thread.albedo_color = Color("#41362a")
	for join: float in [0.51, 0.71]:
		_cloth_patch("Canvas wall seam", Vector2i(272, 8), thread,
			func(u: float, v: float) -> Vector3:
				var z := lerpf(WALL_START, ROOF_Z.y, u)
				var sag := (0.019 + 0.020 * sin(PI * u)) * sin(3.0 * PI * u)
				var point := _wall_point(z, join - sag + v * 0.012)
				point.x -= 0.003 + 0.002 * sin(PI * v)
				return point, true,
			func(point: Vector3, v: float) -> float:
				var stitch := smoothstep(0.10, 0.24, absf(fposmod(point.z, 0.043) / 0.043 - 0.5))
				return lerpf(0.42, lerpf(0.93, 0.70, stitch), smoothstep(0.28, 0.68, v)))

	var center := Vector2(PASSAGE_Z.x + PASSAGE_Z.y, PASSAGE_Y.x + PASSAGE_Y.y) / 2.0
	var half_size := Vector2(PASSAGE_Z.y - PASSAGE_Z.x, PASSAGE_Y.y - PASSAGE_Y.x) / 2.0
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	_cloth_patch("Canvas passage binding", Vector2i(64, 8), thread,
		func(u: float, v: float) -> Vector3:
			var side := mini(int(u * 4.0), 3)
			var square: Vector2 = corners[side].lerp(corners[(side + 1) % 4], u * 4.0 - side)
			var round_edge := square / pow(pow(absf(square.x), 4) + pow(absf(square.y), 4), 0.25)
			var outer := square * (half_size + Vector2(0.031, 0.031))
			var inner := round_edge * (half_size + Vector2(0.002, 0.002))
			var at := center + outer.lerp(inner, v)
			var point := _wall_point(at.x, at.y)
			point.x -= 0.005 + 0.009 * sin(PI * v)
			return point, true,
		func(_point: Vector3, v: float) -> float:
			return lerpf(0.86, 0.41, smoothstep(0.08, 0.36, v)))
	_cloth_patch("Canvas wall selvedge", Vector2i(8, 148), thread,
		func(u: float, v: float) -> Vector3:
			var point := _wall_point(WALL_START + u * 0.025, lerpf(0.18, 2.25, v))
			point.x -= 0.003 + 0.006 * sin(PI * u)
			return point, true,
		func(_point: Vector3, _v: float) -> float:
			return 0.83)
	var cord := _material("#4a3a2e", 1.0)
	cord.disable_ambient_light = true
	cord.cull_mode = BaseMaterial3D.CULL_DISABLED
	cord.backlight_enabled = true
	cord.backlight = Color.WHITE
	for height: float in [0.26, 0.44, 0.62, 0.80, 0.98, 1.16, 1.34, 1.52, 1.70, 1.88, 2.06]:
		_cloth_patch("Canvas post tie", Vector2i(24, 2), hem,
			func(u: float, v: float) -> Vector3:
				var angle := TAU * u
				return Vector3(2.39 + 0.061 * cos(angle), height + 0.012 * sin(angle) + 0.012 * v,
					-1.47 + 0.061 * sin(angle)), true)
		for direction: float in [-1.0, 1.0]:
			var eye := _wall_point(WALL_START + 0.013, height)
			_cloth_patch("Canvas wall lacing", Vector2i(12, 8), cord,
				func(u: float, v: float) -> Vector3:
					var turn := TAU * v
					return Vector3(lerpf(2.351, eye.x - 0.006, u) - 0.018 * sin(PI * u) + 0.005 * cos(turn),
						height + direction * 0.082 * (1.0 - u) + 0.005 * sin(turn),
						lerpf(-1.47, WALL_START + 0.013, u)), true)


func _roof_point(u: float, v: float) -> Vector3:
	var sag := 0.031 * sin(PI * u) * sin(PI * v)
	var fold := 0.007 * sin(TAU * v * 3.0) * sin(PI * u) * sin(PI * v)
	return Vector3(lerpf(ROOF_X.x, ROOF_X.y, u), 2.46 - 0.21 * u - sag + fold,
		lerpf(ROOF_Z.x, ROOF_Z.y, v))


func _roof_grade(point: Vector3, _v: float) -> float:
	var u := inverse_lerp(ROOF_X.x, ROOF_X.y, point.x)
	return lerpf(1.0, 0.69, smoothstep(0.05, 0.48, u))


func _wall_point(z: float, y: float) -> Vector3:
	var across := inverse_lerp(ROOF_Z.x, ROOF_Z.y, z)
	var down := sin(PI * inverse_lerp(0.18, 2.25, y))
	var tension := 0.016 * sin(PI * across) + 0.006 * sin(TAU * 4.0 * across)
	var post_gather := 0.012 * exp(-8.0 * (z - WALL_START)) * sin(TAU * (y - 0.62) / 0.18)
	return Vector3(2.41 - tension * down - post_gather - 0.004 * _wall_crease(z, y).x, y, z)


func _wall_crease(z: float, y: float) -> Vector2:
	var relief := Vector2.ZERO
	for fold: Vector4 in WALL_FOLDS:
		var progress := clampf(inverse_lerp(fold.x, fold.z, z), 0.0, 1.0)
		var across := (y - lerpf(fold.y, fold.w, progress)) / lerpf(0.042, 0.065, progress)
		var strength := smoothstep(fold.x - 0.020, fold.x + 0.020, z) \
			* (1.0 - smoothstep(0.68, 1.0, progress))
		var crest := exp(-pow(across + 0.37, 2.0) * 4.0)
		var trough := exp(-pow(across - 0.37, 2.0) * 4.0) * strength
		relief.x += crest * strength - trough
		relief.y = maxf(relief.y, trough)
	return relief


func _cloth_patch(label: String, steps: Vector2i, cloth: StandardMaterial3D,
		point_at: Callable, wall_uv: bool = false, shade_at: Callable = Callable()) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in range(steps.y + 1):
		for x in range(steps.x + 1):
			var v := float(y) / steps.y
			var point: Vector3 = point_at.call(float(x) / steps.x, v)
			var uv := Vector2(point.z, point.y) if wall_uv else Vector2(point.x, point.z)
			surface.set_uv(uv / CLOTH_REPEAT)
			var shade: float = shade_at.call(point, v) if shade_at.is_valid() else 1.0
			surface.set_color(Color(shade, shade, shade))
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
