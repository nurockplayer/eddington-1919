extends SceneTree

const TITLE := preload("res://v3/director/scenes/title_cosmos.tscn")
const DIRECTOR_FIXTURE := preload("res://v3/director/tests/act_fixture.tscn")
const BENCH := "res://slice3d/scenes/bench.tscn"
const OPTICS := "res://slice3d/scenes/eyepiece.tscn"
const SURROUND := preload("res://slice3d/assets/plates/focus_surround.gdshader")
const RIG := preload("res://slice3d/scripts/bench_rig.gd")
const HALL := "res://v3/acts/act5_london/scenes/burlington_hall.tscn"
const PROJECTED_NEGATIVE := preload("res://v3/acts/act5_london/assets/eclipse_negative.png")
const ACT4 := 3
const ACT5 := 4
const ECLIPSE_CENTER := 15

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var fixture := DIRECTOR_FIXTURE.instantiate()
	root.add_child(fixture)
	await process_frame
	var fixture_optics := fixture.get_node("BenchMount/Bench/Rig/Camera3D/OpticalComparison")
	_expect(not fixture_optics.is_processing(), "unconfigured director fixture optics stay idle")
	fixture.free()
	_test_surround_blend()
	await _bench_cancel()
	await _gamepad_measurement()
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
		var opening_camera := director.active_scene.get_node("BenchMount/Bench/Rig/Camera3D") as Camera3D
		_test_opening_forearm(opening_camera, room.find_child("CoatSleeve", true, false) as MeshInstance3D)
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
		_expect(bench._plate.glass_face.get_shader_parameter("negative") == PROJECTED_NEGATIVE
			and bench._plate.emulsion_face.get_shader_parameter("negative") == PROJECTED_NEGATIVE,
			"both faces of the bench plate carry the projected eclipse negative")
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
		_key(KEY_RIGHT, true)
		var before_exit: int = instrument.setting_steps
		_press(KEY_UP)
		_expect(root.gui_get_focus_owner() == director._act_title, "Up leaves the eyepiece during a drum turn")
		_expect(bench._held_turn == 0, "leaving focus stops the drum before the held arrow is released")
		_key(KEY_RIGHT, false)
		await create_timer(0.5).timeout
		_expect(instrument.setting_steps == before_exit, "the drum stays still after releasing the arrow off the bench")
		_press(KEY_TAB)
		_expect(root.gui_get_focus_owner() == director.active_scene.get_node("BenchFocus"),
			"Tab returns to the eyepiece after leaving during a turn")
		_turn_to(instrument, ECLIPSE_CENTER - 1)
		_expect(not instrument.blink_armed, "one division short of alignment leaves the lever locked")
		_turn_to(instrument, ECLIPSE_CENTER)
		_expect(instrument.blink_armed, "centring the eclipse plate arms the blink lever")
		_turn_to(instrument, ECLIPSE_CENTER + 1)
		_expect(not instrument.blink_armed and director.state.deflection_arcsec == null,
			"turning past alignment locks the lever again before a reading can be recorded")
		_turn_to(instrument, ECLIPSE_CENTER)
		await _use_prop(0.0)
		_expect(instrument.blink_state, "the lever switches to the Oxford plate")
		_expect(director.state.deflection_arcsec == null and director._act_next.disabled,
			"the eclipse centre and blink do not complete the measurement")
		_turn_to(instrument, 0)

		var saved: RefCounted = director.SaveState.new(director.save_path)
		var reading: Variant = saved.deflection_arcsec
		_expect(reading is float and is_equal_approx(reading, 1.57),
			"the saved plate W deflection is 1.57 arcseconds, got %s" % str(reading))
		_expect(saved.unlocked_act == ACT5, "completing the measurement unlocks Act V in the save")
		_expect(director._act_actions.visible and not director._act_next.disabled,
			"the director offers Continue after the measurement")
		await bench._rig._dolly.finished
		var ledger: Node = bench._ledger
		_test_ledger_layout(ledger.layout)
		var ink: Tween = ledger._inking
		var pressed_during_ink: bool = float(ledger.page_faces.get_shader_parameter("ink_reveal")) < 1.0
		var handoff_deadline := create_timer(5.0)
		_press(KEY_ENTER)
		var waiting_for_ink: bool = director.phase == director.Phase.INTERLUDE
		var full_before_fade := false
		var last_entry := PackedStringArray()
		var limb_by_language := {"en": "At the Sun’s limb 1.57″", "ja": "太陽の縁で 1.57″",
				"zh": "換算至太陽邊緣 1.57″", "ko": "태양 가장자리에서 1.57″"}
		var expected_limb: String = limb_by_language[TranslationServer.get_locale().get_slice("_", 0)]
		while director.phase == director.Phase.INTERLUDE and director._veil.color.a == 0.0 \
				and handoff_deadline.time_left > 0.0:
			last_entry = ledger.layout.entry
			full_before_fade = is_equal_approx(ledger.page_faces.get_shader_parameter("ink_reveal"), 1.0) \
				and ledger.layout.entry[2] == expected_limb
			await process_frame
		_expect(pressed_during_ink and waiting_for_ink and not ink.is_running(),
			"Continue pressed during inking starts the fade only once the ink finishes")
		_expect(full_before_fade, "the last clear frame shows the full limb entry and its number, expected %s, got %s" % [expected_limb, last_entry])
		while director.phase == director.Phase.INTERLUDE and handoff_deadline.time_left > 0.0:
			await process_frame
		_expect(director.phase == director.Phase.JOURNAL
			and director.get_node("ExpeditionJournal/BookAction").has_focus(), "the journal focuses Close")
		_press(KEY_ENTER)
		while director.phase == director.Phase.INTERLUDE and handoff_deadline.time_left > 0.0:
			await process_frame
		_expect(director.current_act == ACT5 and director.phase == director.Phase.ACT
			and not director.get_node("%PreviewCard").visible
			and director.active_scene.scene_file_path == HALL,
			"Continue opens the playable Burlington House scene")

	director.free()
	DirAccess.remove_absolute(progress_path)
	print("Act IV darkroom: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _test_ledger_layout(layout: Node) -> void:
	var gap := 0.0
	var equal_gaps := true
	for row: int in layout.CHECKS.size():
		var plate_width: float = layout.HAND.get_string_size(
			layout.CHECKS[row][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
		var measured: float = layout.check_column_x(row, 1) - layout.check_column_x(row, 0) - plate_width
		if row == 0:
			gap = measured
		equal_gaps = equal_gaps and is_equal_approx(measured, gap)
	_expect(equal_gaps and gap > 0.0, "all six plate-to-star layout gaps match")
	var prime := "″".unicode_at(0)
	var shipped_print_glyph: bool = layout.TYPE.has_char(prime)
	for face: FontFile in layout._reference_type.fallbacks:
		if face.has_char(prime):
			shipped_print_glyph = face.resource_path.begins_with("res://assets/fonts/")
			break
	_expect(shipped_print_glyph and layout.HAND.has_char(prime),
		"the printed and handwritten double primes use shipped glyphs")


func _test_surround_blend() -> void:
	var blend := RegEx.create_from_string("float final_mix = ([^;]+);").search(SURROUND.code)
	var expression := Expression.new()
	var parses := blend != null and expression.parse(blend.get_string(1), ["pull"]) == OK
	_expect(parses, "the focus surround defines a dolly blend")
	if not parses:
		return
	var frames := roundi(RIG.DOLLY_SECONDS * 60.0)
	var previous := 0.0
	var largest := 0.0
	for frame in range(frames + 1):
		var pull: float = Tween.interpolate_value(0.0, 1.0, frame, frames,
			Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
		var weight := float(expression.execute([pull]))
		largest = maxf(largest, absf(weight - previous))
		previous = weight
	_expect(is_equal_approx(previous, 1.0), "the settled surround uses the full final composite")
	_expect(largest <= 0.25, "the surround blend spreads across 60 fps frames (max change %.3f)" % largest)


func _bench_cancel() -> void:
	for gamepad in [false, true]:
		await _bench_cancel_for_device(gamepad)


func _bench_cancel_for_device(gamepad: bool) -> void:
	var director := TITLE.instantiate()
	director.save_path = "user://act4_darkroom_cancel_%d.cfg" % OS.get_process_id()
	director.fade_seconds = 0.01
	director.card_seconds = 0.01
	root.add_child(director)
	director.state.unlock_act(ACT4)
	await director.enter_act(ACT4)
	var bench: Node = director.active_scene.get_node("BenchMount/Bench")
	var bench_focus: Control = director.active_scene.get_node("BenchFocus")
	var label := "pad B" if gamepad else "Escape"
	var cancel := func() -> void:
		if gamepad:
			_pad(JOY_BUTTON_B)
		else:
			_press(KEY_ESCAPE)
	var accept := func() -> void:
		if gamepad:
			_pad(JOY_BUTTON_A)
		else:
			_press(KEY_ENTER)

	await _use_prop(0.6, gamepad) # Pick up the plate.
	await _use_prop(1.4, gamepad) # Seat the plate and move to the drum.
	await _use_prop(0.9, gamepad) # Look through the eyepiece.
	_expect(not bench._moving and bench.POSES[bench._pose] == &"Eyepiece",
		label + " starts at the settled eyepiece")
	if gamepad:
		_pad(JOY_BUTTON_START)
		_expect(not director._pause_menu.visible and not bench._moving and bench.POSES[bench._pose] == &"Eyepiece",
			"pad Start leaves the eyepiece in play")
	for pose in [&"Drum", &"Bench"]:
		cancel.call()
		if bench._moving:
			await bench._rig._dolly.finished
		_expect(not director._pause_menu.visible and not bench._moving and bench.POSES[bench._pose] == pose,
			"%s backs out to the settled %s" % [label, pose])

	var previous_focus := root.gui_get_focus_owner()
	_expect(previous_focus == bench_focus, label + " has bench focus before pausing")
	for reduced_motion: bool in [false, true]:
		director.set_reduced_motion(reduced_motion)
		var settings_label := label + (" with Reduced Motion" if reduced_motion else " with animated Settings")
		cancel.call()
		_expect(director._pause_menu.visible and director._resume.has_focus(),
			settings_label + " opens pause from the wide bench")
		if not director._pause_menu.visible:
			break
		if gamepad:
			_pad(JOY_BUTTON_DPAD_DOWN)
		else:
			_press(KEY_DOWN)
		accept.call()
		var settings: Node = director._settings_case
		_expect(settings != null, settings_label + " can open Settings from pause")
		if settings == null:
			break
		var travel_time: float = settings.TRAVEL_TIME
		if not reduced_motion:
			await create_timer(travel_time).timeout
		cancel.call()
		if not reduced_motion:
			await create_timer(travel_time).timeout
			await process_frame
		_expect(director._settings_case == null and director._pause_menu.visible and director._settings.has_focus(),
			settings_label + " closes Settings and returns focus to the pause menu")
		cancel.call()
		_expect(not director._pause_menu.visible and bench.can_process()
			and root.gui_get_focus_owner() == previous_focus,
			settings_label + " resumes play and restores the previous bench focus")

	if bench.can_process():
		# Recreate the r2 paused-at-Drum state without sending Cancel during a dolly.
		await bench._rig.move_to(&"Drum").finished
		director._pause_act()
		accept.call()
		_expect(bench_focus.has_focus() and not director._pause_menu.visible
			and not bench._moving and bench.POSES[bench._pose] == &"Drum",
			label + " uses the settled drum after Resume")
		cancel.call()
		if bench._moving:
			await bench._rig._dolly.finished
		_expect(not director._pause_menu.visible and not bench._moving and bench.POSES[bench._pose] == &"Bench",
			label + " backs out from the resumed drum to the wide bench")
		cancel.call()
		_expect(director._pause_menu.visible and director._resume.has_focus(),
			label + " opens pause on the next press after leaving the resumed drum")
		if director._pause_menu.visible:
			cancel.call()
			_expect(bench_focus.has_focus(), label + " restores bench focus again")

	if bench.can_process():
		await bench._rig.move_to(&"Ledger").finished
		if gamepad:
			_pad(JOY_BUTTON_DPAD_UP)
		else:
			_press(KEY_UP)
		_expect(director._act_title.has_focus(), label + " can start with focus off the bench")
		cancel.call()
		if bench._moving:
			await bench._rig._dolly.finished
		_expect(not director._pause_menu.visible and not bench._moving and bench.POSES[bench._pose] == &"Eyepiece",
			label + " backs out of the ledger even when an act action has focus")

	var settings_path: String = director.save_path
	director.free()
	DirAccess.remove_absolute(settings_path)
	DirAccess.remove_absolute(settings_path.get_basename() + "_progress.cfg")


func _gamepad_measurement() -> void:
	var director := TITLE.instantiate()
	director.save_path = "user://act4_darkroom_pad_%d.cfg" % OS.get_process_id()
	director.fade_seconds = 0.01
	director.card_seconds = 0.01
	root.add_child(director)
	director.set_reduced_motion(true)
	director.state.unlock_act(ACT4)
	await director.enter_act(ACT4)
	var bench_focus := root.gui_get_focus_owner()
	_pad(JOY_BUTTON_DPAD_UP)
	_expect(root.gui_get_focus_owner() == director._act_title,
		"D-pad Up reaches Return to Title before measuring")
	_pad(JOY_BUTTON_DPAD_DOWN)
	_expect(root.gui_get_focus_owner() == bench_focus, "D-pad Down returns to the bench")

	var bench: Node = director.active_scene.get_node("BenchMount/Bench")
	var instrument := bench.get_node("Attachments/ComparatorBase/Comparator")
	await _use_prop(0.6, true)
	await _use_prop(1.4, true)
	_test_oxford_face(bench)
	var before_switch: int = instrument.setting_steps
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	_key(KEY_RIGHT, true)
	_expect(bench._moving and Input.is_key_pressed(KEY_RIGHT),
		"the arrow is down during the eyepiece transition")
	notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_expect(not Input.is_key_pressed(KEY_RIGHT) and root.gui_get_focus_owner() == bench_focus,
		"app switching clears the pressed key while the bench retains control focus")
	notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	var reticle := bench.get_node("Rig/Camera3D/OpticalComparison/Reticle") as MeshInstance3D
	var surround := bench.get_node("Rig/Camera3D/FocusSurround").material_override as ShaderMaterial
	var caption := bench.get_node("Caption/Stack/Caption") as Label
	var optical_frames: Array[float] = []
	var captions_follow: Array[bool] = []
	var lever_fades: Array[bool] = []
	var wires_follow: Array[bool] = []
	var record_transparency := func() -> void:
		if reticle.is_visible_in_tree():
			optical_frames.append(reticle.transparency)
			var opacity := clampf((1.0 - reticle.transparency) / 0.99, 0.0, 1.0)
			if opacity > 0.0 and opacity < 1.0:
				captions_follow.append(caption.is_visible_in_tree() and is_equal_approx(caption.modulate.a, opacity))
				var pull: float = surround.get_shader_parameter("pull")
				var radius: Variant = surround.get_shader_parameter("lever_radius")
				lever_fades.append(pull > 0.60 and pull < 1.0 and radius is float and radius > 0.0)
				var wires := bench.get_node_or_null("Caption/ArrivalWires") as ColorRect
				wires_follow.append(wires != null and wires.is_visible_in_tree()
					and wires.get_global_rect().encloses(Rect2(Vector2.ZERO, root.get_visible_rect().size))
					and is_equal_approx(wires.material.get_shader_parameter("opacity"), opacity)
					and reticle.material_override.get_shader_parameter("draw_wires") == false)
	process_frame.connect(record_transparency)
	await bench._rig.pose_reached
	process_frame.disconnect(record_transparency)
	_expect(optical_frames.any(func(value: float) -> bool: return value > 0.0 and value < 1.0),
		"the optical field fades in before the eyepiece pose arrives")
	_expect(reticle.is_visible_in_tree() and reticle.transparency == 0.0,
		"the optical field is fully opaque at the eyepiece pose")
	_expect(not captions_follow.is_empty() and not captions_follow.has(false) and caption.visible and caption.modulate.a == 1.0,
		"the eyepiece caption follows the field dissolve and arrives fully visible")
	_expect(lever_fades.has(true), "the lever is projected into the surround while it still dissolves")
	_expect(not wires_follow.is_empty() and not wires_follow.has(false),
		"both wires draw over the full viewport after the 3D focus pass throughout arrival")
	_expect(instrument.setting_steps == before_switch and bench._held_turn == 0,
		"an arrow released while away does not turn the drum on arrival")
	var before_fresh_press: int = instrument.setting_steps
	_press(KEY_RIGHT)
	_expect(instrument.setting_steps == before_fresh_press + 1, "a fresh arrow press turns the drum after returning")
	_pad(JOY_BUTTON_B)
	await bench._rig.pose_reached
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	var before_queued_echo: int = instrument.setting_steps
	_key(KEY_RIGHT, true)
	notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_key(KEY_RIGHT, true, false, true)
	notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	await bench._rig.pose_reached
	_expect(instrument.setting_steps == before_queued_echo and bench._held_turn == 0,
		"an arrow repeat queued while unfocused does not turn the drum on arrival")
	_key(KEY_RIGHT, false)
	_pad(JOY_BUTTON_B)
	await bench._rig.pose_reached
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	_key(KEY_RIGHT, true)
	notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_key(KEY_RIGHT, true, false, true)
	await bench._rig.pose_reached
	var on_arrival: int = instrument.setting_steps
	await create_timer(0.5).timeout
	_expect(instrument.setting_steps > on_arrival, "an arrow still held on return repeats after arrival")
	_key(KEY_RIGHT, false)
	_turn_to(instrument, before_switch)
	_pad(JOY_BUTTON_B)
	await bench._rig.pose_reached
	var before_turn: int = instrument.setting_steps
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	_stick(1.0)
	_expect(bench._moving and instrument.setting_steps == before_turn,
		"the drum stays still during the eyepiece transition")
	_stick(0.0)
	await bench._rig.pose_reached
	_expect(instrument.setting_steps == before_turn,
		"a stick released during the transition does not turn the drum on arrival")
	_pad(JOY_BUTTON_B)
	await bench._rig.pose_reached
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	_stick(1.0)
	notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await bench._rig.pose_reached
	_expect(instrument.setting_steps == before_turn + 1,
		"a stick held through the transition turns the drum on arrival")
	_stick(0.0)
	before_turn = instrument.setting_steps
	_stick(1.0)
	_expect(instrument.setting_steps == before_turn + 1, "the left stick turns the drum at the eyepiece")
	_stick(0.0)
	_expect(bench._held_turn == 0, "releasing the stick stops the drum in the same frame")
	await create_timer(0.5).timeout
	_expect(instrument.setting_steps == before_turn + 1, "the drum stays still with the stick centred")
	_stick(1.0)
	_pad(JOY_BUTTON_DPAD_RIGHT)
	before_turn = instrument.setting_steps
	await create_timer(0.5).timeout
	_expect(instrument.setting_steps > before_turn,
		"releasing the D-pad keeps the drum repeating while the stick is held")
	_stick(0.0)
	_expect(bench._held_turn == 0, "releasing the last turn input stops the drum in the same frame")
	_stick(1.0)
	_pad(JOY_BUTTON_DPAD_UP)
	_expect(root.gui_get_focus_owner() == director._act_title and bench._held_turn == 0,
		"D-pad Up leaves the eyepiece and stops a held stick turn in the same frame")
	_stick(0.0)
	_pad(JOY_BUTTON_DPAD_DOWN)
	_expect(root.gui_get_focus_owner() == bench_focus, "D-pad Down returns to the eyepiece")
	for step in range(instrument.MAX_STEPS * 2 + 1):
		if instrument.setting_steps == ECLIPSE_CENTER:
			break
		_pad(JOY_BUTTON_DPAD_RIGHT if instrument.setting_steps < ECLIPSE_CENTER else JOY_BUTTON_DPAD_LEFT)
	_expect(instrument.blink_armed, "gamepad drum controls arm the blink lever")
	await _use_prop(0.0, true)
	_expect(instrument.blink_state, "gamepad controls switch to the Oxford plate")
	for step in instrument.setting_steps:
		_pad(JOY_BUTTON_DPAD_LEFT)
	var reading: Variant = director.state.deflection_arcsec
	_expect(reading is float and is_equal_approx(reading, 1.57) and not director._act_next.disabled,
		"gamepad controls finish the measurement and unlock Continue")
	await bench._rig._dolly.finished
	var ledger: Node = bench._ledger
	var escaped_during_ink: bool = float(ledger.page_faces.get_shader_parameter("ink_reveal")) < 1.0
	bench_focus.grab_focus()
	_press(KEY_ESCAPE)
	await bench._rig._dolly.finished
	var saved: RefCounted = director.SaveState.new(director.save_path)
	_expect(escaped_during_ink and bench._optics.is_visible_in_tree()
		and ledger._inking.is_running() and saved.unlocked_act == ACT5 and not director._act_next.disabled,
		"Escape during inking leaves Act V unlocked and Continue enabled at the eyepiece")
	director._act_next.grab_focus()
	_pad(JOY_BUTTON_A)
	_expect(director.phase == director.Phase.INTERLUDE and ledger._inking.is_running()
		and director._veil.mouse_filter == Control.MOUSE_FILTER_STOP,
		"Continue at the eyepiece starts the fade immediately while ink runs offscreen")
	while director.phase == director.Phase.INTERLUDE:
		await process_frame
	_expect(director.phase == director.Phase.JOURNAL
		and director.get_node("ExpeditionJournal/BookAction").has_focus(), "the journal focuses Close")
	_pad(JOY_BUTTON_A)
	while director.phase == director.Phase.INTERLUDE:
		await process_frame
	_expect(director.current_act == ACT5, "Continue from the measured eyepiece reaches Act V")
	var progress_path: String = director.save_path.get_basename() + "_progress.cfg"
	director.free()
	DirAccess.remove_absolute(progress_path)


func _test_opening_forearm(camera: Camera3D, sleeve: MeshInstance3D) -> void:
	var frame := root.get_visible_rect().size
	_expect(root.get_camera_3d() == camera and frame.x * 9.0 == frame.y * 16.0,
		"Act IV starts in the 16:9 Bench camera (%s)" % frame)
	var cuff := camera.unproject_position(sleeve.to_global(Vector3(0.0, -0.008, 0.043)))
	var elbow := camera.unproject_position(sleeve.to_global(Vector3(0.0, -0.026, 0.220)))
	var angle := -rad_to_deg(Vector2.DOWN.angle_to(elbow - cuff))
	_expect(angle >= 15.0 and angle <= 40.0,
		"the opening forearm angles down and right by 15–40 degrees (%.1f)" % angle)

	# Clip the sleeve triangles to measure the edges they actually touch on screen.
	var faces := sleeve.mesh.get_faces()
	var frustum := camera.get_frustum()
	var rightmost_x := 0.0
	var bottom_right := false
	for i in range(0, faces.size(), 3):
		var triangle := PackedVector3Array([
			sleeve.to_global(faces[i]), sleeve.to_global(faces[i + 1]), sleeve.to_global(faces[i + 2]),
		])
		for plane in frustum:
			triangle = Geometry3D.clip_polygon(triangle, plane)
		for vertex in triangle:
			var pixel := camera.unproject_position(vertex)
			rightmost_x = maxf(rightmost_x, pixel.x)
			bottom_right = bottom_right or (pixel.y >= frame.y - 0.01 and pixel.x > frame.x * 0.5)
	print("Act IV opening forearm: %.1f degrees from vertical; right edge clearance %.1f px" %
		[angle, frame.x - rightmost_x])
	_expect(bottom_right and rightmost_x < frame.x - 0.01,
		"the sleeve enters at the lower right and clears the right edge (rightmost x=%.1f)" % rightmost_x)


func _test_oxford_face(bench: Node) -> void:
	var slot := bench.get_node("Attachments/ComparatorBase/Comparator/Carriage/OxfordSlot")
	var label := slot.get_node("Label") as MeshInstance3D
	var engraving := slot.get_node("Engraving") as MeshInstance3D
	var face: AABB = label.transform * label.get_aabb()
	var text: AABB = engraving.transform * engraving.get_aabb()
	_expect(text.position.x > face.position.x and text.end.x < face.end.x
		and text.position.y > face.position.y and text.end.y < face.end.y,
		"the whole engraving sits inside its brass face (text %s, face %s)" % [text, face])
	var rule := slot.get_parent().get_node("MillimetreRule") as MeshInstance3D
	var rule_bounds: AABB = rule.transform * rule.get_aabb()
	var camera := bench._camera as Camera3D
	var shaft := bench._machine.get_node("Drum/Screw") as MeshInstance3D
	var letters := _project_mesh_outline(camera, engraving)
	_expect(face.position.z > rule_bounds.end.z
		and Geometry2D.intersect_polygons(letters, _project_mesh_outline(camera, rule)).is_empty()
		and Geometry2D.intersect_polygons(letters, _project_mesh_outline(camera, shaft)).is_empty(),
		"the whole OXFORD engraving clears both the rule and the shaft in the drum view")


func _project_mesh_outline(camera: Camera3D, mesh: MeshInstance3D) -> PackedVector2Array:
	var points := PackedVector2Array()
	var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in vertices:
		points.append(camera.unproject_position(mesh.to_global(vertex)))
	return Geometry2D.convex_hull(points)


func _use_prop(seconds: float, gamepad := false) -> void:
	if gamepad:
		_pad(JOY_BUTTON_DPAD_DOWN)
		_pad(JOY_BUTTON_A)
	else:
		_press(KEY_TAB)
		_press(KEY_ENTER)
	await create_timer(seconds).timeout


func _turn_to(instrument: Node, steps: int) -> void:
	var delta: int = steps - instrument.setting_steps
	var key := KEY_RIGHT if delta > 0 else KEY_LEFT
	for i in absi(delta):
		_press(key)


func _press(key: Key, shift := false) -> void:
	_key(key, true, shift)
	_key(key, false, shift)


func _key(key: Key, pressed: bool, shift := false, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.shift_pressed = shift
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + message)
