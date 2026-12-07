extends Node3D

const SEA := preload("res://v3/acts/act3_principe/sea.gdshader")
const CLEARING := preload("res://v3/acts/act3_principe/damp_clearing.gdshader")

const HORIZON_STRIP := preload("res://v3/acts/act3_principe/act3-horizon-strip-v1.png")
const LINEN_NORMAL := preload("res://v3/acts/act3_principe/rough-linen-normal.png")
const LINEN_ROUGHNESS := preload("res://v3/acts/act3_principe/rough-linen-roughness.jpg")
const ROOF_LINEN := preload("res://v3/acts/act3_principe/roof-linen-diffuse.jpg")
const PINE := preload("res://v3/acts/act3_principe/frame-pine.jpg")
const DEAL := preload("res://v3/acts/act3_principe/bench-deal.jpg")
const MUD_DIFFUSE := preload("res://v3/acts/act3_principe/brown-mud-diffuse.jpg")
const MUD_NORMAL := preload("res://v3/acts/act3_principe/brown-mud-normal.jpg")
const MUD_ROUGHNESS := preload("res://v3/acts/act3_principe/brown-mud-roughness.jpg")
const ROOF_X := Vector2(-0.195, 2.435)
const ROOF_Z := Vector2(-1.525, 1.225)
const CLOTH_REPEAT := 0.30
const PASSAGE_Z := Vector2(-0.68, -0.17)
const PASSAGE_Y := Vector2(0.85, 1.39)
const WALL_START := -1.39
# Wall endpoints are (z, y), with the depth of each fold stored separately.
const WALL_FOLDS := [
	[Vector4(-0.36, 0.78, 0.26, 0.27), 0.86],
	[Vector4(-0.19, 0.88, 0.17, 0.57), 0.52],
	[Vector4(-0.22, 1.02, 0.43, 0.83), 0.72],
	[Vector4(-0.07, 1.16, 0.21, 1.09), 0.43],
	[Vector4(WALL_START, 0.62, -1.02, 0.30), 1.0],
	[Vector4(WALL_START, 0.80, -0.96, 0.63), 1.0],
	[Vector4(WALL_START, 0.98, -0.78, 0.83), 1.0],
	[Vector4(WALL_START, 1.16, -0.76, 1.03), 1.0],
]

var _sea_material := ShaderMaterial.new()
var _clearing_material := ShaderMaterial.new()
@onready var _interior_layer: int = $SeaOpening.light_cull_mask

func _ready() -> void:
	_fit_canvas()
	_fit_bench()

	var earth := _material("#f1ede3", 1.0)
	earth.albedo_texture = MUD_DIFFUSE
	earth.normal_enabled = true
	earth.normal_texture = MUD_NORMAL
	earth.normal_scale = 0.35
	earth.roughness_texture = MUD_ROUGHNESS
	earth.metallic_specular = 0.18
	earth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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


func _fit_bench() -> void:
	var deal := _material("#968465", 0.86)
	deal.albedo_texture = DEAL
	deal.uv1_triplanar = true
	deal.uv1_scale = Vector3(3.2, 0.85, 3.2)
	deal.disable_ambient_light = true
	deal.metallic_specular = 0.10
	var damp_deal := deal.duplicate() as StandardMaterial3D
	damp_deal.albedo_color = Color("#897452")
	damp_deal.roughness = 0.78
	for board in range(4):
		var z := -1.62 + 0.18 * board
		_frame_member("Damp bench" if board == 0 else "Bench plank",
			Vector3(-0.035, 0.981, z), Vector3(0.875, 0.981, z),
			Vector2(0.058, 0.175), damp_deal if board == 0 else deal)
	for x: float in [0.04, 0.80]:
		for z: float in [-1.61, -1.09]:
			_frame_member("Bench leg", Vector3(x, -0.005, z), Vector3(x, 0.961, z),
				Vector2(0.085, 0.089), deal)
		_frame_member("Bench end rail", Vector3(x, 0.900, -1.62), Vector3(x, 0.900, -1.08),
			Vector2(0.082, 0.050), deal)
		_frame_member("Bench diagonal brace", Vector3(x, 0.325, -1.60), Vector3(x, 0.860, -1.09),
			Vector2(0.043, 0.068), deal)
	for z: float in [-1.61, -1.09]:
		_frame_member("Bench apron", Vector3(0.035, 0.907, z), Vector3(0.805, 0.907, z),
			Vector2(0.098, 0.047), deal)
	_frame_member("Bench stretcher", Vector3(0.035, 0.36, -1.59), Vector3(0.805, 0.36, -1.59),
		Vector2(0.080, 0.053), deal)


func _fit_canvas() -> void:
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
	var roof_hem := roof.duplicate() as StandardMaterial3D
	roof_hem.albedo_color = Color("#241f18")
	for edge: float in [0.0, 1.0]:
		_cloth_patch("Canvas eave hem", Vector2i(64, 8), roof_hem,
			func(u: float, v: float) -> Vector3:
				var width := 0.039 + 0.015 * _eave_gather(u)
				var point := _roof_point(u, edge + (1.0 - 2.0 * edge) * v * width)
				point.y -= 0.007 * sin(PI * v) + 0.003
				return point, false, _roof_grade).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for edge: float in [0.0, 1.0]:
		_cloth_patch("Canvas opening hem", Vector2i(8, 64), roof_hem,
			func(u: float, v: float) -> Vector3:
				var point := _roof_point(edge + (1.0 - 2.0 * edge) * u * 0.014, v)
				point.y -= 0.006 * sin(PI * u) + 0.003
				return point, false, _roof_grade).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var lap := roof.duplicate() as StandardMaterial3D
	lap.albedo_color = Color("#3b3227")
	for join: float in [0.251, 0.457]:
		_cloth_patch("Canvas roof lap seam", Vector2i(64, 8), lap,
			func(u: float, v: float) -> Vector3:
				var width := lerpf(0.0048, 0.0022, u)
				var across := join + width * v
				var point := _roof_point(across, lerpf(0.044, 0.956, u))
				point.y -= 0.003 + 0.003 * sin(PI * v)
				return point, false,
			func(point: Vector3, v: float) -> float:
				var stitch := smoothstep(0.10, 0.24, absf(fposmod(point.z, 0.043) / 0.043 - 0.5))
				var lap_shade := lerpf(0.53, lerpf(0.98, 0.78, stitch), smoothstep(0.25, 0.68, v))
				return lap_shade * _roof_grade(point, v)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var binding_cord := roof_hem.duplicate() as StandardMaterial3D
	binding_cord.albedo_color = Color("#211c17")
	binding_cord.vertex_color_use_as_albedo = false
	_fit_frame(binding_cord)
	roof.albedo_color = Color("#393025")
	roof.albedo_texture = ROOF_LINEN

	var panels := [
		Rect2(WALL_START, 0.18, ROOF_Z.y - WALL_START, 0.67),
		Rect2(WALL_START, 1.39, ROOF_Z.y - WALL_START, 0.86),
		Rect2(WALL_START, PASSAGE_Y.x, PASSAGE_Z.x - WALL_START, PASSAGE_Y.y - PASSAGE_Y.x),
		Rect2(PASSAGE_Z.y, PASSAGE_Y.x, ROOF_Z.y - PASSAGE_Z.y, PASSAGE_Y.y - PASSAGE_Y.x),
	]
	var wall_cloth := cloth.duplicate() as StandardMaterial3D
	wall_cloth.albedo_color = Color("#392f25")
	wall_cloth.albedo_texture = ROOF_LINEN
	for panel: Rect2 in panels:
		_cloth_patch("Canvas wall panel", Vector2i(192, 72), wall_cloth,
			func(u: float, v: float) -> Vector3:
				var at := panel.position + Vector2(u, v) * panel.size
				return _wall_point(at.x, at.y), true,
			func(point: Vector3, _v: float) -> float:
				return 1.0 - 0.31 * _wall_crease(point.z, point.y).y)
	var thread := cloth.duplicate() as StandardMaterial3D
	thread.albedo_color = Color("#382e24")
	for join: float in [0.51, 0.71]:
		_cloth_patch("Canvas wall seam", Vector2i(272, 8), thread,
			func(u: float, v: float) -> Vector3:
				var z := lerpf(WALL_START, ROOF_Z.y, u)
				var sag := (0.019 + 0.020 * sin(PI * u)) * sin(3.0 * PI * u)
				var point := _wall_point(z, join - sag + v * 0.008)
				point.x -= 0.002 + 0.001 * sin(PI * v)
				return point, true,
			func(point: Vector3, v: float) -> float:
				var stitch := smoothstep(0.10, 0.24, absf(fposmod(point.z, 0.043) / 0.043 - 0.5))
				return lerpf(0.72, lerpf(0.99, 0.80, stitch), smoothstep(0.22, 0.66, v)))

	var binding := thread.duplicate() as StandardMaterial3D
	binding.albedo_color = Color("#41362a")
	var center := Vector2(PASSAGE_Z.x + PASSAGE_Z.y, PASSAGE_Y.x + PASSAGE_Y.y) / 2.0
	var half_size := Vector2(PASSAGE_Z.y - PASSAGE_Z.x, PASSAGE_Y.y - PASSAGE_Y.x) / 2.0
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	_cloth_patch("Canvas passage binding", Vector2i(64, 8), binding,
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
	_cloth_patch("Canvas wall selvedge", Vector2i(8, 148), binding,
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
		_wrap_cord("Canvas post tie", Vector3(2.39, height, -1.47), Vector3.UP,
			Vector3.RIGHT, Vector2(0.044, 0.044), 3, 0.008, binding_cord)
		for direction: float in [-1.0, 1.0]:
			var eye := _wall_point(WALL_START + 0.013, height)
			_cloth_patch("Canvas wall lacing", Vector2i(12, 8), cord,
				func(u: float, v: float) -> Vector3:
					var turn := TAU * v
					return Vector3(lerpf(2.351, eye.x - 0.006, u) - 0.018 * sin(PI * u) + 0.005 * cos(turn),
						height + direction * 0.082 * (1.0 - u) + 0.005 * sin(turn),
						lerpf(-1.47, WALL_START + 0.013, u)), true)


func _roof_point(u: float, v: float) -> Vector3:
	# The cloth drops between the rafter and eave, then takes up at the inner rafter.
	var sag_depth := lerpf(0.145, 0.038, smoothstep(0.49, 0.75, u))
	var sag := sag_depth * sin(PI * u) * sin(PI * v)
	var fold := 0.008 * sin(TAU * (v * 3.0 + 0.20 * u)) * sin(PI * u) * sin(PI * v)
	var gather := 0.018 * _eave_gather(u) * (1.0 - smoothstep(0.0, 0.20, v))
	return Vector3(lerpf(ROOF_X.x, ROOF_X.y, u), 2.46 - 0.21 * u - sag + fold - gather,
		lerpf(ROOF_Z.x, ROOF_Z.y, v))


func _eave_gather(u: float) -> float:
	var x := lerpf(ROOF_X.x, ROOF_X.y, u)
	return pow(sin(PI * (x - 0.13) / 0.35), 2.0)


func _fit_frame(binding: StandardMaterial3D) -> void:
	var pine := _material("#536175", 0.90)
	pine.albedo_texture = PINE
	pine.uv1_triplanar = true
	pine.uv1_scale = Vector3(2.7, 1.0, 2.7)
	pine.disable_ambient_light = true
	pine.disable_receive_shadows = true
	pine.backlight_enabled = true
	pine.backlight = Color.WHITE
	pine.metallic_specular = 0.0

	var eave_pine := pine.duplicate() as StandardMaterial3D
	eave_pine.albedo_color = Color("#605960")
	var eave_center := Vector3(1.12, 2.305, -1.50)
	var eave_half_span := Vector3(1.31, 0.0, 0.0).rotated(Vector3.BACK, atan2(-0.21, ROOF_X.y - ROOF_X.x))
	_frame_member("Eave", eave_center - eave_half_span, eave_center + eave_half_span,
		Vector2(0.076, 0.066), eave_pine)
	var edge_pine := pine.duplicate() as StandardMaterial3D
	edge_pine.albedo_color = Color("#8c8486")
	_frame_member("Rafter", Vector3(-0.17, 2.48, -1.52), Vector3(-0.17, 2.48, 1.22),
		Vector2(0.052, 0.048), edge_pine)
	_frame_member("Inner rafter", Vector3(1.78, 2.252, -1.467), Vector3(1.78, 2.252, 1.208),
		Vector2(0.049, 0.034), eave_pine).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pine.albedo_color = Color("#695856")
	_frame_member("Post", Vector3(2.39, 0.0, -1.47), Vector3(2.39, 2.28, -1.47),
		Vector2(0.08, 0.08), pine)
	var corner_pine := pine.duplicate() as StandardMaterial3D
	corner_pine.albedo_color = Color("#5b5963")
	_frame_member("Corner post", Vector3(-0.141, 0.0, -1.492), Vector3(-0.141, 2.401, -1.492),
		Vector2(0.075, 0.072), corner_pine).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var eave_axis := eave_half_span.normalized()
	var eave_up := Vector3.BACK.cross(eave_axis)
	for index in range(7):
		var x := 0.13 + 0.35 * index
		var y := eave_center.y + eave_axis.y / eave_axis.x * (x - eave_center.x)
		_wrap_cord("Canvas eave tie", Vector3(x, y, -1.50), eave_axis, eave_up,
			Vector2(0.043, 0.037), 3 if index < 4 else 2, 0.008, binding)
	_wrap_cord("Canvas corner lashing", Vector3(-0.141, 2.371, -1.492), Vector3.UP,
		Vector3.RIGHT, Vector2(0.043, 0.042), 4, 0.017, binding)


func _wrap_cord(label: String, center: Vector3, axis: Vector3, up: Vector3, half_size: Vector2,
		turns: int, pitch: float, cord: StandardMaterial3D) -> void:
	var side := axis.cross(up)
	_cloth_patch(label, Vector2i(turns * 32, 8), cord,
		func(u: float, v: float) -> Vector3:
			var angle := TAU * turns * u
			var a := cos(angle)
			var b := sin(angle)
			var around := up * (half_size.x * signf(a) * sqrt(absf(a))) \
				+ side * (half_size.y * signf(b) * sqrt(absf(b)))
			var section := TAU * v
			return center + around + axis * ((u - 0.5) * pitch * turns + 0.003 * cos(section)) \
				+ around.normalized() * (0.003 * sin(section)),
		false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _frame_member(label: String, start: Vector3, finish: Vector3, section: Vector2,
		pine: StandardMaterial3D) -> MeshInstance3D:
	var length := finish - start
	var member := _box(label, (start + finish) * 0.5, Vector3(section.x, length.length(), section.y), pine)
	member.quaternion = Quaternion(Vector3.UP, length.normalized())
	return member


func _roof_grade(point: Vector3, _v: float) -> float:
	var u := inverse_lerp(ROOF_X.x, ROOF_X.y, point.x)
	var v := inverse_lerp(ROOF_Z.x, ROOF_Z.y, point.z)
	# Broad fold shading follows the tension in the sheet at a scale the wides can resolve.
	var fold := sin(TAU * (2.65 * v + 0.32 * u + 0.19 * u * u))
	var tension := sin(PI * u) * smoothstep(0.02, 0.16, v) * (1.0 - smoothstep(0.70, 1.0, v))
	var grade := lerpf(1.0, 0.60, smoothstep(0.05, 0.48, u))
	var edge := 1.0 - smoothstep(0.01, 0.25, v)
	return grade * (1.0 - edge * (0.14 + 0.17 * _eave_gather(u)) + 0.25 * tension * fold)


func _wall_point(z: float, y: float) -> Vector3:
	var across := inverse_lerp(ROOF_Z.x, ROOF_Z.y, z)
	var down := sin(PI * inverse_lerp(0.18, 2.25, y))
	var tension := 0.016 * sin(PI * across) + 0.006 * sin(TAU * 4.0 * across)
	var post_gather := 0.012 * exp(-8.0 * (z - WALL_START)) * sin(TAU * (y - 0.62) / 0.18)
	return Vector3(2.41 - tension * down - post_gather - 0.004 * _wall_crease(z, y).x, y, z)


func _wall_crease(z: float, y: float) -> Vector2:
	var relief := Vector2.ZERO
	for crease: Array in WALL_FOLDS:
		var fold: Vector4 = crease[0]
		var progress := clampf(inverse_lerp(fold.x, fold.z, z), 0.0, 1.0)
		var bow := 0.044 * sin(PI * progress)
		var across := (y - lerpf(fold.y, fold.w, progress) - bow) / lerpf(0.038, 0.071, progress)
		var strength: float = crease[1] * smoothstep(fold.x - 0.020, fold.x + 0.041, z) \
			* (1.0 - smoothstep(0.68, 1.0, progress))
		var crest := exp(-pow(across + 0.37, 2.0) * 4.0)
		var trough := exp(-pow(across - 0.37, 2.0) * 4.0) * strength
		relief.x += crest * strength - trough
		relief.y = maxf(relief.y, trough)
	return relief


func _cloth_patch(label: String, steps: Vector2i, cloth: StandardMaterial3D,
		point_at: Callable, wall_uv: bool = false, shade_at: Callable = Callable()) -> MeshInstance3D:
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
	return panel


func _cut_clearing(earth: Material) -> void:
	var pit := $PrincipeRig.find_child("weight_pit", true, false) as Node3D
	# Keep the clearing footprint and weight pit. Only the exposed seaward edge has banks.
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
	var pit_center := Vector2(pit.global_position.x, pit.global_position.z)
	_clearing_material.shader = CLEARING
	_clearing_material.set_shader_parameter("mud_diffuse", MUD_DIFFUSE)
	_clearing_material.set_shader_parameter("mud_normal", MUD_NORMAL)
	_clearing_material.set_shader_parameter("mud_roughness", MUD_ROUGHNESS)
	_add_ground("Damp clearing", tiles, _clearing_material, 1, false, pit_center)

	var interior_earth := earth.duplicate() as StandardMaterial3D
	interior_earth.disable_ambient_light = true
	interior_earth.albedo_color = Color("#a3999a")
	# The sheltered floor covers the clearing up to the drip line.
	var floor_tiles := [[Vector3(-0.195, -0.009, -1.525), Vector3(2.435, -0.009, -1.525),
		Vector3(2.435, -0.009, 1.225), Vector3(-0.195, -0.009, 1.225)]]
	_add_ground("Damp clearing under roof", floor_tiles, interior_earth, _interior_layer, true, pit_center)


func _add_ground(label: String, tiles: Array, material: Material, layers: int,
		under_roof: bool, pit_center: Vector2) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 32
	var start := 0
	for tile: Array in tiles:
		var seaward: bool = not under_roof and tile[0].z == -7.0 and tile[1].z == -7.0
		var columns := 144 if seaward else STEPS
		var stride := columns + 1
		for z in range(STEPS + 1):
			var v := float(z) / STEPS
			for x in range(stride):
				var u := float(x) / columns
				var point: Vector3 = tile[0].lerp(tile[1], u).lerp(tile[3].lerp(tile[2], u), v)
				var uv := Vector2(point.x, point.z)
				var relief := 0.5 + 0.5 * sin(5.0 * point.x + 2.1 * point.z) * sin(4.8 * point.z - point.x)
				if under_roof:
					point.y += 0.016 * relief * sin(PI * u) * sin(PI * v)
				else:
					var radius := uv.distance_to(pit_center)
					point.y -= 0.018 * relief * smoothstep(0.24, 0.52, radius) \
						* (1.0 - smoothstep(0.65, 1.7, radius))
				if seaward:
					var bank := 0.12 + 0.065 * sin(7.3 * point.x) + 0.042 * sin(12.6 * point.x + 0.9)
					var span := smoothstep(3.0, 5.0, point.x) * (1.0 - smoothstep(12.0, 16.0, point.x))
					point.y -= bank * span * (1.0 - smoothstep(0.0, 0.075, v))
				var warp := Vector2(0.13 * sin(0.87 * uv.y), 0.16 * sin(1.05 * uv.x))
				surface.set_uv((uv + warp) / 1.3)
				surface.add_vertex(point)
		for z in range(STEPS):
			for x in range(columns):
				var first := start + z * stride + x
				for index: int in [first, first + 1, first + stride + 1, first, first + stride + 1, first + stride]:
					surface.add_index(index)
		start += stride * (STEPS + 1)
	surface.generate_normals()
	surface.generate_tangents()
	var clearing := MeshInstance3D.new()
	clearing.name = label
	clearing.layers = layers
	clearing.mesh = surface.commit()
	clearing.material_override = material
	add_child(clearing)


func set_sea_light(zenith: Vector3, horizon: Vector3, sun: Vector3, seconds: float) -> void:
	_clearing_material.set_shader_parameter("sky_fill", zenith)
	_sea_material.set_shader_parameter("sky_fill", zenith)
	_sea_material.set_shader_parameter("horizon_fill", horizon)
	_sea_material.set_shader_parameter("sun_direction", sun)
	_sea_material.set_shader_parameter("clock", seconds)


func _material(hex: String, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.html(hex)
	material.roughness = roughness
	return material


func _box(label: String, at: Vector3, size: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.position = at
	mesh.mesh = shape
	mesh.material_override = material
	mesh.layers = _interior_layer
	add_child(mesh)
	return mesh
