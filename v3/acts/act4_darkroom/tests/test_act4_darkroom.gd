extends SceneTree

const TITLE := preload("res://v3/director/scenes/title_cosmos.tscn")
const BENCH := "res://slice3d/scenes/bench.tscn"
const OPTICS := "res://slice3d/scenes/eyepiece.tscn"
const HALL := "res://v3/acts/act5_london/scenes/burlington_hall.tscn"
const ACT4 := 3
const ACT5 := 4
const ECLIPSE_CENTER := 15

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var director := TITLE.instantiate()
	director.save_path = "user://act4_darkroom_test_%d.cfg" % OS.get_process_id()
	var progress_path: String = director.save_path.get_basename() + "_progress.cfg"
	director.fade_seconds = 0.01
	director.card_seconds = 0.01
	root.add_child(director)
	director.state.unlock_act(ACT4)

	await director.enter_act(ACT4)
	_expect(director.phase == director.Phase.ACT and not director.get_node("%PreviewCard").visible,
		"Act IV opens as a playable scene through the director")
	if director.active_scene != null:
		var room: Node = director.active_scene.get_node("Room")
		var rain_material: ShaderMaterial = room.get_node("RainGlass").material_override
		director.set_reduced_motion(false)
		await process_frame
		var moving_rain_time: Variant = rain_material.get_shader_parameter("rain_time")
		_expect(moving_rain_time is float and moving_rain_time > 0.0,
			"the real darkroom window advances its rain frame")
		director.set_reduced_motion(true)
		await process_frame
		var still_rain_time: Variant = rain_material.get_shader_parameter("rain_time")
		await process_frame
		_expect(still_rain_time is float and is_equal_approx(
			rain_material.get_shader_parameter("rain_time"), still_rain_time),
			"Reduced Motion holds the window rain on one streak frame")
		director.set_reduced_motion(false)
		await process_frame
		_expect(still_rain_time is float
			and rain_material.get_shader_parameter("rain_time") > still_rain_time,
			"turning Reduced Motion off resumes the window rain")
		director.set_reduced_motion(true)
		await process_frame

		var bench_focus := root.gui_get_focus_owner()
		_press(KEY_TAB, true)
		var reached_title: bool = root.gui_get_focus_owner() == director._act_title
		_expect(reached_title, "Shift+Tab reaches Return to Title before measuring")
		if reached_title:
			_press(KEY_TAB)
			_expect(root.gui_get_focus_owner() == bench_focus, "Tab returns focus to the bench")
			_press(KEY_UP)
			_expect(root.gui_get_focus_owner() == director._act_title, "Up reaches Return to Title from the bench")
			_press(KEY_ENTER)
			while director.phase == director.Phase.INTERLUDE:
				await process_frame
			_expect(director.phase == director.Phase.TITLE, "Enter returns to the title before measuring")
			if director.phase == director.Phase.TITLE:
				await director.enter_act(ACT4)

		var bench: Node = director.active_scene.get_node("BenchMount/Bench")
		var optics := bench.get_node("Rig/Camera3D/OpticalComparison")
		_expect(bench.scene_file_path == BENCH and optics.scene_file_path == OPTICS,
			"the director's node path reaches the real bench optics")
		_expect(director._act_next.disabled and director.state.unlocked_act == ACT4,
			"Act V is locked before the measurement")

		var plate_pick: Area3D = bench._plate_pick
		var plate_shape := plate_pick.get_child(0) as Node3D
		await physics_frame
		await physics_frame
		var plate_pixel: Vector2 = bench._camera.unproject_position(plate_shape.global_position)
		_expect(bench._pick(plate_pixel) == plate_pick, "a mouse click on the plate resting on the light box picks the plate")
		var instrument := bench.get_node("Attachments/ComparatorBase/Comparator")
		await _use_prop(0.6) # Pick up the eclipse plate.
		await _use_prop(1.4) # Seat the plate and move to the drum.
		await _use_prop(0.9) # Look through the eyepiece.
		_expect(optics.is_visible_in_tree(), "keyboard controls reach the bench eyepiece")
		_turn_to(instrument, ECLIPSE_CENTER)
		_expect(instrument.blink_armed, "centring the eclipse plate arms the blink lever")
		await _use_prop(0.0)
		_expect(instrument.blink_state, "the lever switches to the Oxford plate")
		_expect(director.state.deflection_arcsec == null and director._act_next.disabled,
			"the eclipse centre and blink do not complete the measurement")
		_turn_to(instrument, 0)

		var saved: RefCounted = director.SaveState.new(director.save_path)
		var reading: Variant = saved.deflection_arcsec
		_expect(reading is float and is_equal_approx(reading, 1.75), "the saved deflection is 1.75 arcseconds")
		_expect(saved.unlocked_act == ACT5, "completing the measurement unlocks Act V in the save")
		_expect(director._act_actions.visible and not director._act_next.disabled,
			"the director offers Continue after the measurement")
		if not director._act_next.disabled:
			_press(KEY_ENTER)
			while director.phase == director.Phase.INTERLUDE:
				await process_frame
			_expect(director.current_act == ACT5 and director.phase == director.Phase.ACT
				and not director.get_node("%PreviewCard").visible
				and director.active_scene.scene_file_path == HALL,
				"Continue opens the playable Burlington House scene")

	director.free()
	DirAccess.remove_absolute(progress_path)
	print("Act IV darkroom: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _use_prop(seconds: float) -> void:
	_press(KEY_TAB)
	_press(KEY_ENTER)
	await create_timer(seconds).timeout


func _turn_to(instrument: Node, steps: int) -> void:
	var delta: int = steps - instrument.setting_steps
	var key := KEY_RIGHT if delta > 0 else KEY_LEFT
	for i in absi(delta):
		_press(key)


func _press(key: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.shift_pressed = shift
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + message)
