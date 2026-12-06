extends Node3D

const NightSky := preload("night_sky.gd")
const LAMP := preload("res://slice3d/scenes/lamp.tscn")
const SLIT_WIDTH := 29.0 * 0.0254
const CURB_RADIUS := (25.0 * 12.0 + 8.0) * 0.0254 * 0.5
const CURB_Y := 3.55
const BELT_Y := 6.60
const BELT_RADIUS := 2.92
const CROWN := Vector3(0.0, 7.70, -0.30)
const OPEN_SECONDS := 10
const DESK_EYE := Vector3(2.0, 1.36, -0.40)
const DESK_AZIMUTH := 205.0
const LAMP_ENERGY := 1.95
const BOUNCE_ENERGY := 0.52
const ROOM_BOUNCE_ENERGY := 0.365
const LAMP_DOWN := 0.16
const SKY_ENERGIES := [1.54, 1.11]
const SLIT_SHADOW_LAYER := 1 << 2
const DESK_BOUNCE_LAYER := 1 << 3

@export var moonlit := false
@export_file("*.glb") var orrery_path: String

var opening_progress := 0.0:
	set(progress):
		opening_progress = progress
		for index in shutters.size():
			var first := 0.5 if index == 0 else 0.0
			var last := 1.0 if index == 0 else 0.5
			var opened := smoothstep(first, last, progress)
			shutters[index].basis = Basis(hinge_axes[index], deg_to_rad(105.0) * opened)
			if not moonlit:
				sky_lights[index].light_energy = SKY_ENERGIES[index] * opened
		environment.ambient_light_energy = 0.035 + progress * 0.072 if moonlit else lerpf(0.012, 0.0143, progress)

var shutters: Array[Node3D] = []
var hinge_axes: Array[Vector3] = []
var sky_lights: Array[SpotLight3D] = []
var environment: Environment
var stars: MeshInstance3D
var roof: Node3D
var timber := _finish(Color.WHITE)
var iron := _finish(Color(0.19, 0.20, 0.20), 0.34)
var zinc := _finish(Color(0.30, 0.33, 0.34), 0.45)


func _ready() -> void:
	timber.albedo_texture = preload("assets/wooden_planks_diff_2k.jpg")
	timber.normal_enabled = true
	timber.normal_texture = preload("assets/wooden_planks_nor_gl_2k.jpg")
	timber.normal_scale = 0.35
	timber.roughness_texture = preload("assets/wooden_planks_rough_2k.jpg")
	timber.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	timber.uv1_triplanar = true
	timber.uv1_scale = Vector3.ONE * 0.5
	# Rotate the roof for each sky as seen from the same off-centre observer.
	var dome_azimuth := 162.0 if moonlit else 136.0
	var sky := WorldEnvironment.new()
	environment = NightSky.environment(moonlit)
	if not moonlit:
		environment.tonemap_mode = Environment.TONE_MAPPER_AGX
		environment.tonemap_exposure = 1.0
		environment.ambient_light_color = Color(0.62, 0.78, 1.0)
	sky.environment = environment
	add_child(sky)
	stars = NightSky.star_field(moonlit)
	add_child(stars)
	_build_room()
	_build_roof(dome_azimuth)
	_build_telescope()
	_build_desk()
	_build_sky_light()
	_build_cameras()
	_build_animation()
	show_pose("Establishing")


func _process(_delta: float) -> void:
	stars.global_position = get_viewport().get_camera_3d().global_position


func show_pose(pose: String) -> void:
	var camera := get_node("Cameras/" + pose) as Camera3D
	camera.make_current()
	stars.global_position = camera.global_position


func dim_lamp() -> Tween:
	var shade := get_node("Desk/Lamp/Shade")
	var key := shade.get_node("Key") as SpotLight3D
	key.light_energy = (3.1 if moonlit else LAMP_ENERGY) * LAMP_DOWN
	for part in ["Bulb", "OpalLiner"]:
		var mesh := shade.get_node(part) as MeshInstance3D
		var finish := mesh.get_active_material(0).duplicate() as ShaderMaterial
		finish.set_shader_parameter("emission_scale", LAMP_DOWN)
		mesh.material_override = finish
	if moonlit:
		return null
	(get_node("Desk/Bounce") as OmniLight3D).light_energy = BOUNCE_ENERGY * LAMP_DOWN
	(get_node("Desk/RoomBounce") as SpotLight3D).light_energy = ROOM_BOUNCE_ENERGY * LAMP_DOWN
	var adaptation := create_tween()
	adaptation.tween_method(func(stops: float) -> void: environment.tonemap_exposure = pow(2.0, stops),
		0.0, 1.25, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return adaptation


func _build_sky_light() -> void:
	if moonlit:
		var moon := DirectionalLight3D.new()
		moon.name = "SkyLight"
		moon.light_color = Color(0.55, 0.70, 1.0)
		moon.light_energy = 0.62
		moon.shadow_enabled = true
		moon.shadow_bias = 0.025
		moon.directional_shadow_max_distance = 15.0
		add_child(moon)
		moon.look_at(global_position - NightSky.direction(NightSky.MOON))
		return
	# Each leaf admits part of the diffuse sky. Only the telescope casts direct
	# slit shadows, since a single point per panel cannot model roof occlusion.
	var edge := _roof_section(0.0)
	for segment in 2:
		var sky := SpotLight3D.new()
		sky.name = ["SkyLight", "UpperSkyLight"][segment]
		sky.position = roof.transform * (edge[segment].lerp(edge[segment + 1], 0.5)
			+ Vector3.LEFT * SLIT_WIDTH * 0.5 + Vector3.FORWARD * 0.18)
		sky.light_color = Color(0.52, 0.70, 1.0)
		sky.light_specular = 0.0
		# Center the lower opening on the floor so the pool falls away before the curb.
		# The upper opening keeps the sky fill beside the lamp.
		sky.spot_range = 8.95 if segment == 0 else 10.35
		sky.spot_angle = 39.5 if segment == 0 else 41.65
		sky.spot_angle_attenuation = 6.25 if segment == 0 else 0.674
		sky.spot_attenuation = 0.90 if segment == 0 else 1.07
		sky.light_size = 0.30
		sky.shadow_enabled = true
		sky.shadow_caster_mask = SLIT_SHADOW_LAYER
		sky.shadow_bias = 0.025
		sky.shadow_normal_bias = 0.12
		add_child(sky)
		var target := Vector3(-1.82, 0.63, 1.32) if segment == 0 else Vector3(1.00, 1.25, 1.70)
		sky.look_at(to_global(target))
		sky_lights.append(sky)


func _build_room() -> void:
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mortar := _finish(Color(0.25, 0.21, 0.19) if moonlit else Color(0.46, 0.45, 0.43))
	var collar := SurfaceTool.new()
	collar.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 8:
		var angle := TAU * side / 8.0
		var a := _round(angle - PI / 8.0, CURB_RADIUS / cos(PI / 8.0), 0.0)
		var b := _round(angle + PI / 8.0, CURB_RADIUS / cos(PI / 8.0), 0.0)
		_quad(wall, a, b, b + Vector3.UP * CURB_Y, a + Vector3.UP * CURB_Y)
		for step in 7:
			var start := lerpf(angle - PI / 8.0, angle + PI / 8.0, step / 7.0)
			var end := start + TAU / 56.0
			_quad(collar, _round(start, CURB_RADIUS, CURB_Y), _round(end, CURB_RADIUS, CURB_Y),
				_round(end, CURB_RADIUS / cos(end - angle), CURB_Y),
				_round(start, CURB_RADIUS / cos(start - angle), CURB_Y))
		_beam(room, a + Vector3.UP * 0.18, b + Vector3.UP * 0.18, 0.10, 0.15, timber)
	_mesh(room, wall, mortar, "OctagonalWalls")
	_mesh(room, collar, timber, "WallCurb")
	for plank in 38:
		var x := (plank + 0.5) * (CURB_RADIUS * 2.0 / 38.0) - CURB_RADIUS
		var depth := 2.0 * minf(CURB_RADIUS, CURB_RADIUS * sqrt(2.0) - absf(x))
		_box(room, Vector3(x, -0.05, 0), Vector3(CURB_RADIUS * 2.0 / 38.0 - 0.001, 0.10, depth), timber)


func _build_roof(azimuth: float) -> void:
	roof = Node3D.new()
	roof.name = "Roof"
	roof.rotation.y = deg_to_rad(180.0 - azimuth)
	add_child(roof)
	var boards := SurfaceTool.new()
	boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rib_finish := timber
	var roof_iron := iron
	if not moonlit:
		rib_finish = timber.duplicate() as StandardMaterial3D
		# Keep each long face within a single scan row. U repeats every 10 m.
		rib_finish.uv1_scale = Vector3(0.10, 0.28, 0.28)
		rib_finish.uv1_offset = Vector3(0.26, -0.035, 0.035)
		roof_iron = iron.duplicate() as StandardMaterial3D
		roof_iron.albedo_color = Color(0.41, 0.42, 0.42)
	for board in 112:
		var a := _roof_section(board / 112.0)
		var b := _roof_section((board + 1) / 112.0)
		var a_distance := 0.0
		var b_distance := 0.0
		for slope in 2:
			var a_next := a_distance + a[slope].distance_to(a[slope + 1])
			var b_next := b_distance + b[slope].distance_to(b[slope + 1])
			# Along the scan's grain, a full repeat spans ten metres.
			var a_row := board / 14.0
			var b_row := (board + 1) / 14.0
			_quad(boards, a[slope], b[slope], b[slope + 1], a[slope + 1],
				[Vector2(a_distance * 0.1, a_row), Vector2(b_distance * 0.1, b_row),
					Vector2(b_next * 0.1, b_row), Vector2(a_next * 0.1, a_row)])
			a_distance = a_next
			b_distance = b_next
		if board % 4 == 0 and board != 0:
			var lower := _beam(roof, a[0], a[1], 0.085, 0.13, rib_finish)
			var upper := _beam(roof, a[1], a[2], 0.061, 0.11, rib_finish)
			if not moonlit:
				for rib: MeshInstance3D in [lower, upper]:
					# Both long-face projections use local X as the grain axis.
					var box := rib.mesh as BoxMesh
					box.size = Vector3(box.size.y, box.size.x, box.size.z)
					rib.quaternion *= Quaternion(Vector3.BACK, PI * 0.5)
		if board % 2 == 0:
			var end := _roof_section((board + 2) / 112.0)
			_beam(roof, a[1], end[1], 0.079, 0.084, roof_iron)
			_beam(roof, a[0] - Vector3.UP * 0.085, end[0] - Vector3.UP * 0.085, 0.13, 0.12, roof_iron)
	var boarding := timber.duplicate() as StandardMaterial3D
	boarding.albedo_color = Color(0.73, 0.73, 0.73)
	if not moonlit:
		boarding.uv1_triplanar = false
		boarding.uv1_scale = Vector3.ONE
	_mesh(roof, boards, boarding, "TimberBoards")
	var hinge := _roof_section(0.0)
	var far_edge := _roof_section(1.0)
	for segment in 2:
		_beam(roof, hinge[segment] + Vector3.RIGHT * 0.047,
			hinge[segment + 1] + Vector3.RIGHT * 0.047, 0.094, 0.115, roof_iron)
		_beam(roof, far_edge[segment] - Vector3.RIGHT * 0.047,
			far_edge[segment + 1] - Vector3.RIGHT * 0.047, 0.094, 0.115, roof_iron)
		var shutter := Node3D.new()
		shutter.name = ["LowerShutter", "UpperShutter"][segment]
		shutter.position = hinge[segment]
		roof.add_child(shutter)
		var slope := hinge[segment + 1] - hinge[segment]
		var width := Vector3.LEFT * SLIT_WIDTH
		var panel := SurfaceTool.new()
		panel.begin(Mesh.PRIMITIVE_TRIANGLES)
		_quad(panel, width, Vector3.ZERO, slope, width + slope)
		_mesh(shutter, panel, zinc, "ZincPanel")
		for strip in [0.09, 0.50, 0.91]:
			var inset := slope * float(strip)
			_beam(shutter, inset, inset + width, 0.035, 0.037, iron)
		shutters.append(shutter)
		hinge_axes.append(slope.normalized())


func _roof_section(fraction: float) -> PackedVector3Array:
	var half := SLIT_WIDTH * 0.5
	var lower := asin(half / CURB_RADIUS)
	var upper := asin(half / BELT_RADIUS)
	return PackedVector3Array([
		_round(lerpf(lower, TAU - lower, fraction), CURB_RADIUS, CURB_Y),
		_round(lerpf(upper, TAU - upper, fraction), BELT_RADIUS, BELT_Y),
		CROWN + Vector3.RIGHT * (half * cos(PI * fraction)),
	])


func _build_telescope() -> void:
	var scope := Node3D.new()
	scope.name = "Telescope"
	add_child(scope)
	var grey := _finish(Color(0.30, 0.31, 0.32))
	var pier := _finish(Color(0.24, 0.24, 0.24))
	# Airy's English mount carries the tube between a high north bearing and a low south pier.
	var south := Vector3(0, 0.43, 2.89)
	var north := south + NightSky.direction(Vector2(52.2145, 0)) * 6.90
	_box(scope, Vector3(0, 0.20, south.z), Vector3(2.34, 0.40, 0.87), pier, "SouthPier")
	for side in [-1.0, 1.0]:
		var foot := Vector3(side * 1.93, 0.02, -2.45)
		_beam(scope, foot, north + Vector3.RIGHT * side * 0.19, 0.19, 0.30, grey)
		_beam(scope, south + Vector3.RIGHT * side * 1.06,
			north + Vector3.RIGHT * side * 0.19, 0.25, 0.29, grey)
	for fraction in [0.0, 0.18, 0.36, 0.72, 0.89, 1.0]:
		var pivot := south.lerp(north, fraction)
		var span := Vector3.RIGHT * lerpf(1.06, 0.19, fraction)
		_beam(scope, pivot - span, pivot + span, 0.17, 0.20, grey)
	var center := south.lerp(north, 0.54)
	_beam(scope, center + Vector3.LEFT * 0.67, center + Vector3.RIGHT * 0.67, 0.22, 0.22, grey)
	var axis := NightSky.direction(Vector2(47.0, 171.0))
	# Airy gives nearly 19 ft for the square tapered wooden tube and 19 ft 6 in focal length.
	var tube := _beam(scope, center - axis * 2.89, center + axis * 2.89, 0.343, 0.343, grey)
	tube.name = "SquareTube"
	for end in [-1.0, 1.0]:
		_beam(scope, center + axis * (end * 2.81), center + axis * (end * 2.90), 0.36, 0.36, iron)
	if not moonlit:
		for member: MeshInstance3D in scope.get_children():
			member.layers |= SLIT_SHADOW_LAYER


func _build_desk() -> void:
	var desk := Node3D.new()
	desk.name = "Desk"
	desk.rotation.y = deg_to_rad(180.0 - DESK_AZIMUTH)
	desk.position = Vector3(1.68, 0, 0.28)
	add_child(desk)
	var oak := _finish(Color.WHITE)
	oak.albedo_texture = preload("res://slice3d/assets/wood/wood_table_large_diff_2k.jpg")
	oak.normal_enabled = true
	oak.normal_texture = preload("res://slice3d/assets/wood/wood_table_large_nor_gl_2k.jpg")
	oak.normal_scale = 0.38
	oak.roughness_texture = preload("res://slice3d/assets/wood/wood_table_large_rough_2k.jpg")
	oak.texture_filter = timber.texture_filter
	oak.uv1_triplanar = true
	if not moonlit:
		oak.albedo_color = Color(0.70, 0.85, 0.92)
		oak.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_box(desk, Vector3(0, 0.755, 0), Vector3(1.55, 0.075, 0.74 if moonlit else 0.728), oak, "Top")
	_box(desk, Vector3(0, 0.661, 0), Vector3(1.46, 0.13, 0.64), timber)
	for x in [-0.68, 0.68]:
		for z in [-0.275, 0.275]:
			_box(desk, Vector3(x, 0.34, z), Vector3(0.075, 0.68, 0.075), timber)
	var slot := Marker3D.new()
	slot.name = "OrrerySlot"
	slot.position = Vector3(-0.40, 0.793, 0.035)
	desk.add_child(slot)
	if orrery_path.is_empty():
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				_box(slot, Vector3(x * 0.179, 0, z * 0.20), Vector3(0.048, 0.001, 0.004), zinc)
				_box(slot, Vector3(x * 0.20, 0, z * 0.179), Vector3(0.004, 0.001, 0.048), zinc)
	else:
		slot.add_child((load(orrery_path) as PackedScene).instantiate())
	var paper := _finish(Color(0.79, 0.79, 0.71) if moonlit else Color(0.43, 0.425, 0.33))
	paper.albedo_texture = preload("res://slice3d/assets/ledger/paper001_color.jpg")
	paper.roughness_texture = preload("res://slice3d/assets/ledger/paper001_roughness.jpg")
	paper.texture_filter = timber.texture_filter
	if not moonlit:
		paper.metallic_specular = 0.16
	_box(desk, Vector3(0.045, 0.798, -0.088), Vector3(0.39, 0.011, 0.27), iron, "LedgerCover")
	for x in [-0.047, 0.137]:
		_box(desk, Vector3(x, 0.807, -0.088), Vector3(0.178, 0.010, 0.252), paper, "LedgerPage")
	_beam(desk, Vector3(0.069, 0.818, -0.132), Vector3(0.163, 0.818, -0.051), 0.008, 0.008, iron)
	var lamp := LAMP.instantiate() as Node3D
	lamp.get_node("EnamelFill").free()
	lamp.position = Vector3(0.48, 0.793, 0.09)
	lamp.rotation.y = PI
	desk.add_child(lamp)
	var key := lamp.get_node("Shade/Key") as SpotLight3D
	key.light_cull_mask = 3
	key.light_color = Color(1.0, 0.81, 0.58)
	key.light_energy = 3.1 if moonlit else LAMP_ENERGY
	key.spot_range = 2.45
	key.spot_angle = 53.0
	key.look_at(desk.to_global(Vector3(0.015, 0.77, 0.03)))
	if not moonlit:
		var bounce := OmniLight3D.new()
		bounce.name = "Bounce"
		bounce.position = Vector3(0.015, 0.90, 0.03)
		bounce.light_color = Color(1.0, 0.85, 0.69)
		bounce.light_energy = BOUNCE_ENERGY
		bounce.light_specular = 0.0
		# The pool reflects up into the roof. RoomBounce already lights the wall.
		bounce.light_cull_mask = DESK_BOUNCE_LAYER
		for receiver in [desk, roof]:
			for mesh: MeshInstance3D in receiver.find_children("*", "MeshInstance3D", true, false):
				mesh.layers |= DESK_BOUNCE_LAYER
		bounce.omni_range = 10.0
		bounce.omni_attenuation = 1.15
		desk.add_child(bounce)
		var wash := SpotLight3D.new()
		wash.name = "RoomBounce"
		wash.position = bounce.position
		wash.light_color = Color(1.0, 0.70, 0.16)
		wash.light_energy = ROOM_BOUNCE_ENERGY
		wash.light_specular = 0.0
		wash.spot_range = 5.6
		wash.spot_angle = 60.0
		desk.add_child(wash)
		wash.look_at(to_global(Vector3(2.45, 1.05, 3.24)))


func _build_cameras() -> void:
	var cameras := Node3D.new()
	cameras.name = "Cameras"
	add_child(cameras)
	var eye := DESK_EYE
	var desk := get_node("Desk") as Node3D
	var standing := Vector3(2.72, 1.37, -1.825)
	_camera(cameras, "Establishing", standing,
		standing + NightSky.direction(Vector2(13.99, 203.75)), 62.5 if moonlit else 65.0)
	_camera(cameras, "ArmLength", desk.to_global(Vector3(0.05, 1.19, -0.58)),
		desk.to_global(Vector3(0.05, 0.81, -0.10)), 52)
	var hyades := Vector2(53.6, 197.1) if moonlit else Vector2(54.5, 174.4)
	_camera(cameras, "Slit", eye, eye + NightSky.direction(hyades), 21)


func _build_animation() -> void:
	var player := AnimationPlayer.new()
	player.name = "ShutterAnimation"
	add_child(player)
	var opening := Animation.new()
	opening.length = 4 if moonlit else OPEN_SECONDS
	var track := opening.add_track(Animation.TYPE_VALUE)
	opening.track_set_path(track, NodePath(".:opening_progress"))
	opening.track_insert_key(track, 0.0, 0.0)
	opening.track_insert_key(track, opening.length, 1.0)
	var library := AnimationLibrary.new()
	library.add_animation("open", opening)
	player.add_animation_library("", library)
	player.play("open")
	player.advance(0)


func _camera(parent: Node3D, label: String, eye: Vector3, target: Vector3, fov: float) -> Camera3D:
	var camera := Camera3D.new()
	camera.name = label
	camera.position = eye
	camera.fov = fov
	camera.far = 150.0
	parent.add_child(camera)
	camera.look_at(target)
	return camera


func _round(angle: float, radius: float, height: float) -> Vector3:
	return Vector3(sin(angle) * radius, height, cos(angle) * radius)


func _finish(color: Color, metalness := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metalness
	material.roughness = 0.72
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		uvs: Array[Vector2] = []) -> void:
	var points := [a, b, c, d]
	for index in [0, 1, 2, 0, 2, 3]:
		if not uvs.is_empty():
			surface.set_uv(uvs[index])
		surface.add_vertex(points[index])


func _mesh(parent: Node3D, surface: SurfaceTool, material: Material, label: String) -> void:
	surface.generate_normals()
	if material is StandardMaterial3D and material.normal_enabled and not material.uv1_triplanar:
		surface.generate_tangents()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = surface.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(instance)


func _box(parent: Node3D, center: Vector3, size: Vector3, material: Material, label := "") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	if not label.is_empty():
		instance.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = center
	parent.add_child(instance)
	return instance


func _beam(parent: Node3D, start: Vector3, end: Vector3, width: float, depth: float,
		material: Material) -> MeshInstance3D:
	var delta := end - start
	var instance := _box(parent, (start + end) * 0.5, Vector3(width, delta.length(), depth), material)
	instance.quaternion = Quaternion(Vector3.UP, delta.normalized())
	return instance
