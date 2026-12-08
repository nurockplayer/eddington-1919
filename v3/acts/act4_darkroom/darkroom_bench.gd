extends "res://slice3d/scripts/bench_flow.gd"

const DISPLAY_NEGATIVE := preload("res://v3/acts/act5_london/assets/eclipse_negative.png")
const DRUM_REPEAT_USEC := 75_000

var _turn_inputs := {}
var _repeat_at_usec := 0
var _application_focused := true
var _window_focused := true

@onready var _bench_focus: Control = $"../../BenchFocus"


func _enter_tree() -> void:
	# Set the shade before the lamp builds the gooseneck up to its socket.
	$Lamp.position.x = -0.64
	$Lamp.scale = Vector3.ONE * 0.97
	$Lamp/Shade.rotation_degrees = Vector3(6.0, 0.0, 15.0)


func _ready() -> void:
	super._ready()
	_bench_focus.focus_exited.connect(func() -> void:
		_held_turn = 0
		_turn_inputs.clear())

	# Plate W opens resting on the light box. The original pickup, reseat and
	# measuring sequence then operates on this same piece of glass.
	_plate.glass_face.set_shader_parameter("negative", DISPLAY_NEGATIVE)
	_plate.emulsion_face.set_shader_parameter("negative", DISPLAY_NEGATIVE)
	_plate.reparent(_stage, false)
	_plate.transform = Transform3D.IDENTITY
	_plate.set_backlit(true)
	_finishes[_plate_pick].set_shader_parameter("glass_edge_light_x", _plate.global_position.x - 0.047)
	_opal.set_shader_parameter("lit", true)
	$PlateBox.hide()

	# The inherited rig exchanges two representations of the desk lamp on the
	# optical pull. The slice's fill lights contribute no energy in this room.
	$Bounce.light_energy = 0.0
	$ComparatorBounce.light_energy = 0.0
	$PlateBox/BenchBounce.light_energy = 0.0
	$Lamp/EnamelFill.light_energy = 0.0
	$Lamp/Shade/Key.spot_range = 1.70
	var enamel := ShaderMaterial.new()
	enamel.shader = preload("res://v3/acts/act4_darkroom/bounced_finish.gdshader")
	enamel.set_shader_parameter("wood", false)
	enamel.set_shader_parameter("enamel", true)
	enamel.set_shader_parameter("finish", Color(0.18, 0.47, 0.28, 1.0))
	$Lamp/Shade/EnamelBell.material_override = enamel
	var liner := $Lamp/Shade/OpalLiner as MeshInstance3D
	var liner_finish := liner.material_override.duplicate() as ShaderMaterial
	liner_finish.set_shader_parameter("emission_scale", 0.31)
	liner.material_override = liner_finish
	var bulb := $Lamp/Shade/Bulb as MeshInstance3D
	var bulb_finish := bulb.mesh.material.duplicate() as ShaderMaterial
	bulb_finish.set_shader_parameter("emission_scale", 0.06)
	bulb.material_override = bulb_finish

	var underlight := SpotLight3D.new()
	underlight.name = "LightBoxSpill"
	underlight.position = Vector3(0.0, 0.004, 0.0)
	underlight.rotation_degrees.x = 90.0
	underlight.light_color = Color(0.86, 0.93, 1.0)
	underlight.light_energy = 0.025
	underlight.spot_range = 0.18
	underlight.spot_angle = 70.0
	_stage.add_child(underlight)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_application_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_window_focused = what == NOTIFICATION_WM_WINDOW_FOCUS_IN
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		# Godot can clear keys on focus loss without sending key-up events.
		for key in [KEY_LEFT, KEY_RIGHT]:
			if not Input.is_key_pressed(key):
				_turn_input(key, 0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		super._input(event)
		return
	if not _bench_focus.has_focus():
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_DPAD_DOWN and event.pressed:
			var focused := get_viewport().gui_get_focus_owner()
			if focused and focused.get_path() == _bench_focus.focus_previous:
				_bench_focus.grab_focus()
				get_viewport().set_input_as_handled()
		return
	if event.is_action("ui_focus_prev", true):
		return
	# Leave Up to the director's focus neighbor. Down still selects bench props.
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_DPAD_UP:
		return
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X:
		var direction := int(signf(event.axis_value)) if absf(event.axis_value) >= 0.5 else 0
		_turn_input(&"stick", direction)
	elif event is InputEventKey and event.keycode in [KEY_LEFT, KEY_RIGHT]:
		# An arrow still held on return may first arrive as an echo.
		if _application_focused and _window_focused and (
				not event.echo or not Input.is_key_pressed(event.keycode)):
			var direction := -1 if event.keycode == KEY_LEFT else 1
			_turn_input(event.keycode, direction if event.pressed else 0)
	elif event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		var direction := -1 if event.button_index == JOY_BUTTON_DPAD_LEFT else 1
		_turn_input(event.button_index, direction if event.pressed else 0)
	else:
		super._input(event)
	# Forward Tab and drum arrows control the bench. Shift+Tab and the
	# keyboard's vertical arrows can move focus back to the director.
	if (event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X
			or event is InputEventKey and event.keycode in [KEY_TAB, KEY_LEFT, KEY_RIGHT]
			or event is InputEventJoypadButton and event.button_index in [
				JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]):
		get_viewport().set_input_as_handled()


func _turn_input(source: Variant, direction: int) -> void:
	if _turn_inputs.get(source, 0) == direction:
		return
	_turn_inputs.erase(source)
	if direction != 0:
		_turn_inputs[source] = direction
		_arrow(direction, true)
	elif _held_turn != 0:
		_held_turn = 0 if _turn_inputs.is_empty() else _turn_inputs.values().back()


func _arrow(direction: int, pressed: bool) -> void:
	super._arrow(direction, pressed)
	if pressed and _held_turn == direction:
		_repeat_at_usec = Time.get_ticks_usec() + roundi(_repeat_in * 1_000_000.0)


func _process(_delta: float) -> void:
	if _held_turn == 0:
		return
	var now := Time.get_ticks_usec()
	if now >= _repeat_at_usec:
		# Count the time since the press across slow frames, and skip missed repeats.
		_repeat_at_usec = now + DRUM_REPEAT_USEC - (now - _repeat_at_usec) % DRUM_REPEAT_USEC
		_machine.turn_drum(_held_turn)


func _arrive(pose: StringName) -> void:
	super._arrive(pose)
	if pose == &"Eyepiece" and not _turn_inputs.is_empty():
		_arrow(_turn_inputs.values().back(), true)


# Plate W opens lying on the light box, so its pickup sits inside the stage's
# own pickup. Until the plate is lifted the stage takes no clicks.
func _pick(pixel: Vector2) -> Area3D:
	var origin := _camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + _camera.project_ray_normal(pixel) * 5.0)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	if not _lifted:
		ray.exclude = [_stage_pick.get_rid()]
	return _camera.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")
