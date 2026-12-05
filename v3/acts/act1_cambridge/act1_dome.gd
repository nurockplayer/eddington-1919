extends Node3D

signal mercury_observed

const NightSky := preload("night_sky.gd")
const LAMP := preload("res://slice3d/scenes/lamp.tscn")
const SLIT_WIDTH := 29.0 * 0.0254
const CURB_RADIUS := (25.0 * 12.0 + 8.0) * 0.0254 * 0.5
const CURB_Y := 3.55
const BELT_Y := 6.60
const BELT_RADIUS := 2.92
const CROWN := Vector3(0.0, 7.70, -0.30)
const OPEN_SECONDS := 4
const DESK_EYE := Vector3(2.0, 1.36, -0.40)
const DESK_AZIMUTH := 232.0
const LAMP_ENERGY := 3.1
const ORRERY_RATIOS := {"crank": 1.0, "gear": -1.0, "gear_orbit": 1.0,
	"perihelion_ring": 1.0 / 12.0, "mercury_arm": 11.0 / 12.0}

@export var moonlit := false
@export_file("*.glb") var orrery_path: String

var opening_progress := 0.0:
	set(progress):
		opening_progress = progress
		for index in shutters.size():
			var first := 0.5 if index == 0 else 0.0
			var last := 1.0 if index == 0 else 0.5
			var angle := deg_to_rad(105.0) * smoothstep(first, last, progress)
			shutters[index].basis = Basis(hinge_axes[index], angle)
		environment.ambient_light_energy = 0.035 + progress * (0.072 if moonlit else 0.055)

var shutters: Array[Node3D] = []
var hinge_axes: Array[Vector3] = []
var environment: Environment
var stars: MeshInstance3D
var roof: Node3D
var timber := ShaderMaterial.new()
var iron := _finish(Color(0.19, 0.20, 0.20), 0.34)
var zinc := _finish(Color(0.30, 0.33, 0.34), 0.45)
var _orrery: Node3D
var _turn := 0.0


func _ready() -> void:
	timber.shader = preload("timber.gdshader")
	# Rotate the roof for each sky as seen from the same off-centre observer.
	var dome_azimuth := 162.0 if moonlit else 136.0
	var sky := WorldEnvironment.new()
	environment = NightSky.environment(moonlit)
	sky.environment = environment
	add_child(sky)
	stars = NightSky.star_field(moonlit)
	add_child(stars)
	_build_room()
	_build_roof(dome_azimuth)
	_build_telescope()
	_build_desk()
	var cool := DirectionalLight3D.new()
	cool.name = "SkyLight"
	cool.light_color = Color(0.55, 0.70, 1.0)
	cool.light_energy = 0.62 if moonlit else 0.035
	cool.shadow_enabled = true
	cool.shadow_bias = 0.025
	cool.directional_shadow_max_distance = 15.0
	add_child(cool)
	var source := NightSky.MOON if moonlit else Vector2(67.0, 174.4)
	cool.look_at(global_position - NightSky.direction(source))
	_build_cameras()
	_build_animation()
	show_pose("Desk")


func _process(_delta: float) -> void:
	stars.global_position = get_viewport().get_camera_3d().global_position


func _unhandled_input(event: InputEvent) -> void:
	if _orrery == null or not event is InputEventKey or not event.pressed:
		return
	var pose := get_viewport().get_camera_3d().name
	match event.keycode:
		KEY_R when not event.echo:
			show_pose("Desk" if pose == &"ArmLength" else "ArmLength")
		KEY_V when not event.echo:
			show_pose("Desk" if pose == &"Slit" else "Slit")
		KEY_LEFT, KEY_RIGHT when pose == &"ArmLength":
			var turn := 0.36 if event.keycode == KEY_RIGHT else -0.36
			for part in ORRERY_RATIOS:
				_orrery.find_child(part, true, false).rotate_y(turn * ORRERY_RATIOS[part])
			_turn += turn
			var anomaly := deg_to_rad(-63.0) + _turn * 11.0 / 12.0
			_orrery.find_child("mercury_slide", true, false).position.x = 0.131 * 0.84 / (1.0 + 0.40 * cos(anomaly))
			if absf(_turn) >= TAU:
				mercury_observed.emit()
		_:
			return
	get_viewport().set_input_as_handled()


func show_pose(pose: String) -> void:
	var camera := get_node("Cameras/" + pose) as Camera3D
	camera.make_current()
	stars.global_position = camera.global_position


func dim_lamp() -> void:
	var shade := get_node("Desk/Lamp/Shade")
	(shade.get_node("Key") as SpotLight3D).light_energy = LAMP_ENERGY * 0.16
	for part in ["Bulb", "OpalLiner"]:
		var mesh := shade.get_node(part) as MeshInstance3D
		var finish := mesh.get_active_material(0).duplicate() as ShaderMaterial
		finish.shader = preload("lamp_finish.gdshader")
		finish.set_shader_parameter("emission_scale", 0.16)
		mesh.material_override = finish


func _build_room() -> void:
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mortar := _finish(Color(0.25, 0.21, 0.19))
	var collar := SurfaceTool.new()
	collar.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 8:
		var angle := TAU * side / 8.0
		var a := _round(angle - PI / 8.0, CURB_RADIUS / cos(PI / 8.0), 0.0)
		var b := _round(angle + PI / 8.0, CURB_RADIUS / cos(PI / 8.0), 0.0)
		_quad(wall, a, b, b + Vector3.UP * CURB_Y, a + Vector3.UP * CURB_Y, 1.0)
		for step in 7:
			var start := lerpf(angle - PI / 8.0, angle + PI / 8.0, step / 7.0)
			var end := start + TAU / 56.0
			_quad(collar, _round(start, CURB_RADIUS, CURB_Y), _round(end, CURB_RADIUS, CURB_Y),
				_round(end, CURB_RADIUS / cos(end - angle), CURB_Y),
				_round(start, CURB_RADIUS / cos(start - angle), CURB_Y), 1.0)
		_beam(room, a + Vector3.UP * 0.18, b + Vector3.UP * 0.18, 0.10, 0.15, timber)
	_mesh(room, wall, mortar, "OctagonalWalls")
	_mesh(room, collar, timber, "WallCurb")
	for plank in 38:
		var x := (plank + 0.5) * (CURB_RADIUS * 2.0 / 38.0) - CURB_RADIUS
		var depth := 2.0 * minf(CURB_RADIUS, CURB_RADIUS * sqrt(2.0) - absf(x))
		var finish := timber.duplicate() as ShaderMaterial
		var shade := 0.91 + 0.03 * (plank * 11 % 7)
		finish.set_shader_parameter("tint", Vector3(0.30, 0.204, 0.137) * shade)
		_box(room, Vector3(x, -0.05, 0), Vector3(CURB_RADIUS * 2.0 / 38.0 - 0.001, 0.10, depth), finish)


func _build_roof(azimuth: float) -> void:
	roof = Node3D.new()
	roof.name = "Roof"
	roof.rotation.y = deg_to_rad(180.0 - azimuth)
	add_child(roof)
	var boards := SurfaceTool.new()
	boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	for board in 112:
		var a := _roof_section(board / 112.0)
		var b := _roof_section((board + 1) / 112.0)
		var shade := 0.78 + 0.035 * (board * 17 % 9)
		_quad(boards, a[0], b[0], b[1], a[1], shade)
		_quad(boards, a[1], b[1], b[2], a[2], shade * 0.96)
		if board % 4 == 0 and board != 0:
			_beam(roof, a[0], a[1], 0.085, 0.13, timber)
			_beam(roof, a[1], a[2], 0.061, 0.11, timber)
		if board % 2 == 0:
			var end := _roof_section((board + 2) / 112.0)
			_beam(roof, a[1], end[1], 0.079, 0.084, iron)
			_beam(roof, a[0] - Vector3.UP * 0.085, end[0] - Vector3.UP * 0.085, 0.13, 0.12, iron)
	_mesh(roof, boards, timber, "TimberBoards")
	var hinge := _roof_section(0.0)
	var far_edge := _roof_section(1.0)
	for segment in 2:
		_beam(roof, hinge[segment] + Vector3.RIGHT * 0.047,
			hinge[segment + 1] + Vector3.RIGHT * 0.047, 0.094, 0.115, iron)
		_beam(roof, far_edge[segment] - Vector3.RIGHT * 0.047,
			far_edge[segment + 1] - Vector3.RIGHT * 0.047, 0.094, 0.115, iron)
		var shutter := Node3D.new()
		shutter.name = ["LowerShutter", "UpperShutter"][segment]
		shutter.position = hinge[segment]
		roof.add_child(shutter)
		var slope := hinge[segment + 1] - hinge[segment]
		var width := Vector3.LEFT * SLIT_WIDTH
		var panel := SurfaceTool.new()
		panel.begin(Mesh.PRIMITIVE_TRIANGLES)
		_quad(panel, width, Vector3.ZERO, slope, width + slope, 1.0)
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


func _build_desk() -> void:
	var desk := Node3D.new()
	desk.name = "Desk"
	desk.rotation.y = deg_to_rad(180.0 - DESK_AZIMUTH)
	desk.position = Vector3(DESK_EYE.x, 0, DESK_EYE.z) + desk.basis.z * 1.86
	add_child(desk)
	_box(desk, Vector3(0, 0.755, 0), Vector3(1.55, 0.075, 0.74), timber, "Top")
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
		_orrery = (load(orrery_path) as PackedScene).instantiate()
		slot.add_child(_orrery)
	var paper := _finish(Color(0.64, 0.54, 0.37))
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
	key.light_energy = LAMP_ENERGY
	key.spot_range = 2.45
	key.spot_angle = 53.0
	key.look_at(desk.to_global(Vector3(0.015, 0.77, 0.03)))


func _build_cameras() -> void:
	var cameras := Node3D.new()
	cameras.name = "Cameras"
	add_child(cameras)
	var eye := DESK_EYE
	var slot := get_node("Desk/OrrerySlot") as Node3D
	_camera(cameras, "Desk", eye, eye + NightSky.direction(Vector2(29, DESK_AZIMUTH)), 102)
	_camera(cameras, "ArmLength", slot.to_global(Vector3(0.04, 0.29, -0.37)),
		slot.global_position, 52)
	var hyades := Vector2(53.6, 197.1) if moonlit else Vector2(54.5, 174.4)
	_camera(cameras, "Slit", eye, eye + NightSky.direction(hyades), 21)
	_camera(cameras, "Opening", eye, eye + NightSky.direction(Vector2(45, hyades.y)), 65)


func _build_animation() -> void:
	var player := AnimationPlayer.new()
	player.name = "ShutterAnimation"
	add_child(player)
	var opening := Animation.new()
	opening.length = OPEN_SECONDS
	var track := opening.add_track(Animation.TYPE_VALUE)
	opening.track_set_path(track, NodePath(".:opening_progress"))
	opening.track_insert_key(track, 0.0, 0.0)
	opening.track_insert_key(track, OPEN_SECONDS, 1.0)
	var library := AnimationLibrary.new()
	library.add_animation("open", opening)
	player.add_animation_library("", library)
	player.play("open")
	player.advance(0)


func _camera(parent: Node3D, label: String, eye: Vector3, target: Vector3, fov: float) -> void:
	var camera := Camera3D.new()
	camera.name = label
	camera.position = eye
	camera.fov = fov
	camera.far = 150.0
	parent.add_child(camera)
	camera.look_at(target)


func _round(angle: float, radius: float, height: float) -> Vector3:
	return Vector3(sin(angle) * radius, height, cos(angle) * radius)


func _finish(color: Color, metalness := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metalness
	material.roughness = 0.72
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: float) -> void:
	for point in [a, b, c, a, c, d]:
		surface.set_color(Color(tone, tone, tone))
		surface.add_vertex(point)


func _mesh(parent: Node3D, surface: SurfaceTool, material: Material, label: String) -> void:
	surface.generate_normals()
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
