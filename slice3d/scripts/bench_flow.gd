extends Node3D

const POSES: Array[StringName] = [&"Bench", &"Drum", &"Eyepiece", &"Ledger"]
const DRUM_DRAG_PX := 24.0
const WIDE_ASPECT := 16.0 / 9.0

@export_group("Bench art")
@export var bench_camera_position := Vector3(0.035, 0.495, 0.65)
@export var bench_camera_rotation := Vector3(-31, 4, 0)
@export var bench_camera_fov := 37.0
@export var lamp_energy := 1.95
@export var lamp_tint := Color(1.0, 0.81, 0.58)
@export var lamp_pool_range := 0.70
@export var lamp_pool_angle := 63.0
@export var lamp_pool_falloff := 0.55
@export var bounce_energy := 0.21
@export var bounce_tint := Color(1.0, 0.85, 0.69)
@export var oak_tint := Vector3(1.00, 1.10, 1.10)
@export var oak_bounce := Vector3(0.0063, 0.0055, 0.0040)
@onready var _rig := $Rig
@onready var _camera: Camera3D = $Rig/Camera3D
@onready var _lamp_specular: float = $Lamp/Shade/Key.light_specular
@onready var _optics := $Rig/Camera3D/OpticalComparison
@onready var _machine := $Attachments/ComparatorBase/Comparator
@onready var _stage := _machine.get_node("Carriage/Stage") as Node3D
@onready var _opal := _stage.get_node("OpalSheet").material_override as ShaderMaterial
@onready var _plate := $Principe
@onready var _ledger := $Attachments/LedgerSpread/Ledger
@onready var _caption := $Caption/Hint
@onready var _plate_pick: Area3D = _plate.get_node("EdgePick")
@onready var _stage_pick: Area3D = _stage.get_node("Pick")
@onready var _eye_pick: Area3D = _machine.get_node("Eyepiece/Pick")
@onready var _drum_pick: Area3D = _machine.get_node("Drum/Pick")
@onready var _lever_pick: Area3D = _machine.get_node("BlinkLever/Pick")
@onready var _finishes: Dictionary = {
	_plate_pick: _plate.get_node("Glass").edge_material,
	_stage_pick: _opal,
	_eye_pick: _machine.get_node("Eyepiece/Tube").material_override,
	_drum_pick: _machine.get_node("Drum/DiamondGrip").material_override,
	_lever_pick: _machine.get_node("BlinkLever/ThumbRest").material_override,
}

var _pose := 0
var _moving := false
var _busy := false
var _lifted := false
var _seated := false
var _reading: Dictionary
var _focus: Area3D
var _drag: Area3D
var _drag_pixels := 0.0
var _mouse := Vector2.ZERO
var _mouse_mode := false
var _mouse_events: Array[InputEventMouse] = []
var _held_turn := 0
var _repeat_in := 0.0


func _ready() -> void:
	_apply_bench_art()
	get_viewport().size_changed.connect(_fit_bench_fov)
	var oxford := $Attachments/ComparatorBase/Comparator/Carriage/OxfordSlot/Oxford
	oxford.get_node("EdgePick").collision_layer = 0
	_optics.configure(_rig, _machine, _plate, oxford)
	_plate.picked_up.connect(func(_glass: Node3D) -> void:
		_lifted = true
		_busy = false
		_update_hint())
	_rig.pose_requested.connect(func(next: StringName) -> void:
		var at_eyepiece := next == &"Eyepiece"
		$Lamp/Shade/Key.visible = not at_eyepiece
		# The seated plate leads the close-up without clipping the screw or the shade lip.
		$Lamp/Shade/Key.light_specular = 0.0 if next == &"Drum" else _lamp_specular
		$Lamp/Shade/Key.light_energy = lamp_energy * (0.39 if next == &"Drum" else 1.0)
		$Bounce.visible = not at_eyepiece
		$Bounce.light_energy = bounce_energy * (0.39 if next == &"Drum" else 1.0)
		$ComparatorKey.visible = at_eyepiece
		$ComparatorBounce.visible = at_eyepiece
		_moving = true
		_focus = null
		_drag = null
		_held_turn = 0
		_update_hint())
	_rig.pose_reached.connect(_arrive)
	_optics.eclipse_centered.connect(func(_steps: int) -> void: _update_hint())
	_optics.comparison_measured.connect(_measured)
	_machine.drum_clicked.connect(func(_steps: int) -> void: $Attachments/ComparatorBase/DrumClick.play())
	_machine.thrown.connect(func(_blinked: bool) -> void:
		$Attachments/ComparatorBase/LeverClick.play()
		_update_hint())
	_update_hint()


func _apply_bench_art() -> void:
	var wide := $Rig/Poses/Bench as Marker3D
	wide.position = bench_camera_position
	wide.rotation_degrees = bench_camera_rotation
	_camera.transform = wide.transform
	_fit_bench_fov()

	var key := $Lamp/Shade/Key as SpotLight3D
	key.light_energy = lamp_energy
	key.light_color = lamp_tint
	key.spot_range = lamp_pool_range
	key.spot_angle = lamp_pool_angle
	key.spot_angle_attenuation = lamp_pool_falloff
	$Bounce.light_energy = bounce_energy
	$Bounce.light_color = bounce_tint
	$BenchTop.material_override.set_shader_parameter("oak_tint", oak_tint)
	$BenchTop.material_override.set_shader_parameter("oak_bounce", oak_bounce)

	var shade := $Lamp/Shade as Node3D
	var shade_reflection := shade.to_global(Vector3(-0.099, -0.064, -0.020))
	_plate.glass_face.set_shader_parameter("lamp_position", shade_reflection)
	_finishes[_plate_pick].set_shader_parameter("glass_edge_light_x", shade_reflection.x)
	_opal.set_shader_parameter("lamp_position", shade.to_global(Vector3(0.071, -0.104, -0.079)))


func _fit_bench_fov() -> void:
	# Keep the bench picks reachable in narrow windows and retain the art pose at 16:9.
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var tangent := tan(deg_to_rad(bench_camera_fov) * 0.5)
	var fitted := rad_to_deg(2.0 * atan(tangent * WIDE_ASPECT / aspect))
	var fov := clampf(fitted, bench_camera_fov, 45.0)
	$Rig/Poses/Bench.set_meta("fov", fov)
	if _pose == 0 and not _moving:
		_camera.fov = fov


func _arrive(pose: StringName) -> void:
	_pose = POSES.find(pose)
	_moving = false
	if pose == &"Bench":
		_fit_bench_fov()
	if pose == &"Ledger" and not _reading.is_empty():
		_ledger.write_reading(_reading)
		_reading.clear()
	_update_hint()


func _measured(_reference: int, _difference: int, limb_arcsec: float) -> void:
	_reading = {
		"local_arcsec": limb_arcsec / _optics.distance_solar_radii,
		"limb_arcsec": limb_arcsec,
	}
	_rig.move_to(&"Ledger")


func _available() -> Array:
	if _moving or _busy:
		return []
	match _pose:
		0: return [_stage_pick] if _lifted else [_plate_pick]
		1: return [_eye_pick]
		2: return [_lever_pick, _drum_pick] if _machine.blink_armed else [_drum_pick]
	return []


func _activate(prop: Area3D) -> void:
	match prop:
		_plate_pick:
			_busy = true
			_plate.pick_up($GlassGrip)
			_update_hint()
		_stage_pick:
			if _seated:
				_rig.move_to(&"Drum")
			else:
				_seat_plate()
		_eye_pick:
			_rig.move_to(&"Eyepiece")
		_lever_pick:
			_machine.throw()


func _seat_plate() -> void:
	_busy = true
	_update_hint()
	_plate.reparent(_stage)
	var motion := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(_plate, "transform", Transform3D(Basis.IDENTITY, Vector3.UP * 0.020), 0.24)
	motion.tween_property(_plate, "position", Vector3.ZERO, 0.16)
	await motion.finished
	_plate.set_backlit(true)
	_finishes[_plate_pick].set_shader_parameter("glass_edge_light_x", _plate.global_position.x - 0.047)
	_opal.set_shader_parameter("lit", true)
	_stage.get_node("SeatFoley").play()
	_seated = true
	_busy = false
	_rig.move_to(&"Drum")


func _back() -> void:
	if not _moving and _pose > 0:
		_rig.move_to(POSES[_pose - 1])


func _update_hint() -> void:
	var hint := -1
	if not _moving and not _busy:
		match _pose:
			0: hint = 2 if _seated else int(_lifted)
			1: hint = 3
			2: hint = 5 if _machine.blink_armed else (6 if _machine.blink_state else 4)
	_caption.show_hint(hint)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse_events.append(event)
	elif event is InputEventKey and not event.echo:
		match event.keycode:
			KEY_TAB: _navigate(-1 if event.shift_pressed else 1, event.pressed)
			KEY_ENTER, KEY_KP_ENTER: _use_focus(event.pressed)
			KEY_LEFT: _arrow(-1, event.pressed)
			KEY_RIGHT: _arrow(1, event.pressed)
			KEY_ESCAPE:
				if event.pressed: _back()
	elif event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_DPAD_UP: _navigate(-1, event.pressed)
			JOY_BUTTON_DPAD_DOWN: _navigate(1, event.pressed)
			JOY_BUTTON_A: _use_focus(event.pressed)
			JOY_BUTTON_DPAD_LEFT: _arrow(-1, event.pressed)
			JOY_BUTTON_DPAD_RIGHT: _arrow(1, event.pressed)
			JOY_BUTTON_B:
				if event.pressed: _back()


func _navigate(direction: int, pressed: bool) -> void:
	if not pressed:
		return
	_mouse_mode = false
	var props := _available()
	if props.is_empty():
		return
	var index := props.find(_focus)
	if index < 0:
		_focus = props[0] if direction > 0 else props[-1]
	else:
		_focus = props[posmod(index + direction, props.size())]


func _use_focus(pressed: bool) -> void:
	if pressed:
		_mouse_mode = false
		if _focus in _available():
			_activate(_focus)


func _arrow(direction: int, pressed: bool) -> void:
	if not pressed:
		if _held_turn == direction:
			_held_turn = 0
	elif _drum_pick in _available():
		_mouse_mode = false
		_held_turn = direction
		_repeat_in = 0.32
		_machine.turn_drum(direction)


func _process(delta: float) -> void:
	if _held_turn != 0:
		# Repeat follows rendered frames so a slow frame cannot turn a tap into a hold.
		_repeat_in -= minf(delta / Engine.time_scale, 0.08)
		if _repeat_in <= 0.0:
			_repeat_in += 0.075
			_machine.turn_drum(_held_turn)


func _physics_process(_delta: float) -> void:
	for event in _mouse_events:
		_handle_mouse(event)
	_mouse_events.clear()

	var props := _available()
	var active := _drag if _drag else (_pick(_mouse) if _mouse_mode else _focus)
	for prop: Area3D in _finishes:
		var glint := 0.0
		if prop in props:
			glint = 1.0 if prop == active else 0.42
		_finishes[prop].set_shader_parameter("interaction_glint", glint)


func _handle_mouse(event: InputEventMouse) -> void:
	_mouse = event.position
	_mouse_mode = true
	if event is InputEventMouseMotion:
		if _drag == _drum_pick:
			_drag_pixels += event.relative.y
			var steps := int(_drag_pixels / DRUM_DRAG_PX)
			if steps != 0:
				_drag_pixels -= steps * DRUM_DRAG_PX
				_machine.turn_drum(steps)
		elif _drag == _lever_pick:
			_drag_pixels += event.relative.x
			if _drag_pixels >= 28.0:
				_drag = null
				_activate(_lever_pick)
		return

	if not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_drag = null
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_back()
		return
	var prop := _pick(event.position)
	if prop not in _available():
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if prop == _drum_pick or prop == _lever_pick:
				_drag = prop
				_drag_pixels = 0.0
			else:
				_activate(prop)
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if prop == _drum_pick:
				_machine.turn_drum(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)


func _pick(pixel: Vector2) -> Area3D:
	var origin := _camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + _camera.project_ray_normal(pixel) * 5.0)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	return _camera.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")
