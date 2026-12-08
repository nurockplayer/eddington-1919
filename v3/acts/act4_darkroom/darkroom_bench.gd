extends "res://slice3d/scripts/bench_flow.gd"

signal reading_inked
signal ledger_left

const DISPLAY_NEGATIVE := preload("res://v3/acts/act5_london/assets/eclipse_negative.png")
const FIELD := preload("res://v3/acts/act4_darkroom/arrival_field.gdshader")
const WIRES := preload("res://v3/acts/act4_darkroom/arrival_wires.gdshader")
const Part := preload("res://slice3d/assets/instrument/mesh.gd")
const DRUM_REPEAT_USEC := 75_000
const LEDGER_PAGES_LAYER := 1 << 6
const LEDGER_CASTER_LAYER := 1 << 7

var _turn_inputs := {}
var _repeat_at_usec := 0
var _application_focused := true
var _window_focused := true
var _arrival_wires := ColorRect.new()
var _wire_finish := ShaderMaterial.new()

@onready var _bench_focus: Control = $"../../BenchFocus"
@onready var _reticle: MeshInstance3D = $Rig/Camera3D/OpticalComparison/Reticle
@onready var _surround: ShaderMaterial = $Rig/Camera3D/FocusSurround.material_override


func _enter_tree() -> void:
	# Set the shade before the lamp builds the gooseneck up to its socket.
	$Lamp.position.x = -0.64
	$Lamp.scale = Vector3.ONE * 0.97
	$Lamp/Shade.rotation_degrees = Vector3(6.0, 0.0, 15.0)
	# Sample the field after its inherited process callback updates the dissolve.
	process_priority = 1


func _ready() -> void:
	(_reticle.material_override as ShaderMaterial).shader = FIELD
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
	_fit_bulb()
	_fit_ledger_shadow()
	_fit_oxford_carrier()
	_wire_finish.shader = WIRES
	_arrival_wires.name = "ArrivalWires"
	_arrival_wires.material = _wire_finish
	_arrival_wires.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrival_wires.hide()
	$Caption.add_child(_arrival_wires)
	_arrival_wires.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rig.pose_requested.connect(_prepare_eyepiece_arrival)
	_rig.pose_requested.connect(func(next: StringName) -> void:
		if next != &"Ledger" and POSES[_pose] == &"Ledger":
			ledger_left.emit())

	var underlight := SpotLight3D.new()
	underlight.name = "LightBoxSpill"
	underlight.position = Vector3(0.0, 0.004, 0.0)
	underlight.rotation_degrees.x = 90.0
	underlight.light_color = Color(0.86, 0.93, 1.0)
	underlight.light_energy = 0.025
	underlight.spot_range = 0.18
	underlight.spot_angle = 70.0
	_stage.add_child(underlight)


func _fit_oxford_carrier() -> void:
	var slot: Node3D = _machine.get_node("Carriage/OxfordSlot")
	var old_face := slot.get_node("Label") as MeshInstance3D
	var brass := old_face.material_override as ShaderMaterial
	slot.remove_child(old_face)
	old_face.queue_free()
	# The apron sits in front of the screw nut, with the lettering above the shaft.
	var face := Part.cast(slot, "Label", Vector3(-0.027, 0.089, 0.131),
		Vector3(0.056, 0.004, 0.012), 0.0007, brass)
	face.rotation.x = PI / 2.0
	var engraving := slot.get_node("Engraving") as MeshInstance3D
	engraving.position = face.position + Vector3(0.0, -0.00075, 0.00203)
	var model := preload("res://slice3d/assets/instrument/model.gd")
	var nut := _machine.get_node("Carriage/ScrewNut") as MeshInstance3D
	var slots: ShaderMaterial = nut.get_child(0).material_override
	for x in [-0.0255, 0.0255]:
		model._slot(face, Vector3(x, 0.00175, 0.0), Vector3.UP, slots, 0.0016)

	# The glass edge sits in a recess between the two brass lips. The end
	# cheeks support the face below the scale and leave the slot mouth open.
	for y in [0.084, 0.092]:
		Part.cast(slot, "SlotLip%s" % roundi(y * 1000), Vector3(-0.038, y, 0.092),
			Vector3(0.163, 0.003, 0.006), 0.0007, brass)
	for x in [-0.115, 0.042]:
		Part.cast(slot, "SlotCheek%s" % roundi(x * 1000), Vector3(x, 0.088, 0.091),
			Vector3(0.006, 0.012, 0.009), 0.0009, brass)
	Part.cast(nut, "LowerLip", Vector3(0.0, -0.009, 0.019),
		Vector3(0.043, 0.004, 0.004), 0.0009, brass)


func _prepare_eyepiece_arrival(pose: StringName) -> void:
	if pose != &"Eyepiece":
		return
	# Pre-project the lever from the eyepiece marker. The surround blends this
	# settled silhouette in as the physical lever recedes into the bench blur.
	var target := $Rig/Poses/Eyepiece as Marker3D
	var focal := 0.5 / tan(deg_to_rad(float(target.get_meta("fov"))) * 0.5)
	var arm := _machine.get_node("BlinkLever/Arm") as MeshInstance3D
	var head := _machine.get_node("BlinkLever/ThumbRest") as MeshInstance3D
	var base := arm.get_aabb().get_center()
	base.y = arm.get_aabb().position.y
	var viewer_head := target.to_local(head.global_position)
	var viewer_base := target.to_local(arm.to_global(base))
	_surround.set_shader_parameter("lever_head", Vector2(viewer_head.x, -viewer_head.y) * focal / -viewer_head.z)
	_surround.set_shader_parameter("lever_base", Vector2(viewer_base.x, -viewer_base.y) * focal / -viewer_base.z)
	_surround.set_shader_parameter("lever_radius", focal * head.get_aabb().size.z * 0.5 / -viewer_head.z)
	_caption.set_opacity(0.0)
	_caption.show_hint(5 if _machine.blink_armed else (6 if _machine.blink_state else 4))
	(_reticle.material_override as ShaderMaterial).set_shader_parameter("draw_wires", false)


func _fit_bulb() -> void:
	var bulb := $Lamp/Shade/Bulb as MeshInstance3D
	bulb.hide()
	var glass := SphereMesh.new()
	glass.radius = 0.017
	glass.height = 0.055
	bulb.mesh = glass
	bulb.position.y = -0.121
	var glass_finish := ShaderMaterial.new()
	glass_finish.shader = preload("res://v3/acts/act4_darkroom/bulb_glass.gdshader")
	bulb.material_override = glass_finish

	var holder := $Lamp/Shade/BulbHolder as MeshInstance3D
	var socket := holder.mesh.duplicate() as CylinderMesh
	socket.height = 0.086
	holder.mesh = socket
	holder.position.y = -0.053

	var filament := MeshInstance3D.new()
	filament.name = "Filament"
	filament.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	filament.rotation.x = PI / 2.0
	var loop := TorusMesh.new()
	loop.inner_radius = 0.0042
	loop.outer_radius = 0.0057
	filament.mesh = loop
	var hot_wire := StandardMaterial3D.new()
	hot_wire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot_wire.albedo_color = Color(1.0, 0.75, 0.44)
	hot_wire.emission_enabled = true
	hot_wire.emission = Color(1.0, 0.64, 0.27)
	hot_wire.emission_energy_multiplier = 7.0
	filament.material_override = hot_wire
	bulb.add_child(filament)


func _fit_ledger_shadow() -> void:
	var key := $Lamp/Shade/Key as SpotLight3D
	var ledger_key := key.duplicate(0) as SpotLight3D
	ledger_key.name = "LedgerKey"
	ledger_key.transform = Transform3D.IDENTITY
	ledger_key.light_cull_mask = LEDGER_PAGES_LAYER
	ledger_key.shadow_caster_mask = LEDGER_CASTER_LAYER
	ledger_key.light_size = 0.108
	ledger_key.shadow_normal_bias = 0.035
	key.add_child(ledger_key)
	$Attachments/LedgerSpread/Ledger/Leaves.layers = LEDGER_PAGES_LAYER

	# Close the gaps between the comparator's carriage and rails in its shadow
	# on the open pages. The desk and the rest of the room see the original casters.
	var caster := MeshInstance3D.new()
	caster.name = "LedgerShadow"
	caster.position = Vector3(0.051, 0.119, -0.082)
	caster.layers = LEDGER_CASTER_LAYER
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var silhouette := BoxMesh.new()
	silhouette.size = Vector3(0.136, 0.112, 0.080)
	caster.mesh = silhouette
	$Attachments/ComparatorBase/Comparator/Carriage.add_child(caster)
	key.shadow_caster_mask &= ~LEDGER_CASTER_LAYER
	$ComparatorKey.shadow_caster_mask &= ~LEDGER_CASTER_LAYER
	$"../../Room/WindowSpill".shadow_caster_mask &= ~LEDGER_CASTER_LAYER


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


func _use_focus(pressed: bool) -> void:
	if pressed and _return_to_ledger():
		get_viewport().set_input_as_handled()
		return
	super._use_focus(pressed)


func _handle_mouse(event: InputEventMouse) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _return_to_ledger():
			return
	super._handle_mouse(event)


func _return_to_ledger() -> bool:
	if _moving or POSES[_pose] != &"Eyepiece" or _ledger._inking == null:
		return false
	_rig.move_to(&"Ledger")
	return true


func _process(_delta: float) -> void:
	if _moving and _optics.visible:
		var opacity := clampf((1.0 - _reticle.transparency) / 0.99, 0.0, 1.0)
		_caption.set_opacity(opacity)
		_wire_finish.set_shader_parameter("opacity", opacity)
		_arrival_wires.visible = opacity > 0.0
	if _held_turn == 0:
		return
	var now := Time.get_ticks_usec()
	if now >= _repeat_at_usec:
		# Count the time since the press across slow frames, and skip missed repeats.
		_repeat_at_usec = now + DRUM_REPEAT_USEC - (now - _repeat_at_usec) % DRUM_REPEAT_USEC
		_machine.turn_drum(_held_turn)


func _arrive(pose: StringName) -> void:
	if pose == &"Eyepiece":
		_caption.set_opacity(1.0)
		_arrival_wires.hide()
		(_reticle.material_override as ShaderMaterial).set_shader_parameter("draw_wires", true)
	var writing := pose == &"Ledger" and not _reading.is_empty()
	super._arrive(pose)
	if pose == &"Eyepiece":
		if _ledger._inking != null:
			_caption.show_ledger_hint()
		if not _turn_inputs.is_empty():
			_arrow(_turn_inputs.values().back(), true)
	if writing:
		await _ledger._inking.finished
	if pose == &"Ledger" and not _moving and POSES[_pose] == &"Ledger" and not _ledger._inking.is_running():
		reading_inked.emit()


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
