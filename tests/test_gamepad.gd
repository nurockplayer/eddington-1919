extends SceneTree

const UI := preload("res://scripts/ui.gd")
const Prompts := preload("res://scripts/prompts.gd")
const Overlay := preload("res://scripts/cambridge/overlay_viewer.gd")
const C17 := preload("res://scripts/cambridge/content_1917.gd")
const Plan := preload("res://scripts/cambridge/plan_board.gd")
const Checklist := preload("res://scripts/cambridge/departure_checklist.gd")
const Report := preload("res://scripts/cambridge/report_sheet.gd")
const Settings := preload("res://scripts/settings.gd")
const ScorePlayer := preload("res://scripts/audio/score_player.gd")
const Render := preload("res://scripts/plate_render.gd")
const Sim := preload("res://scripts/eclipse_sim.gd")
var checks := 0
var failures := 0


class WorldInputProbe extends Node:
	var pause_events := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("pause"):
			pause_events += 1


class LightboxDrawProbe extends Overlay:
	var magnified_marks: Dictionary = {}
	var magnified_stars: Dictionary = {}

	func _draw_loupe() -> void:
		magnified_marks.clear()
		magnified_stars.clear()
		super._draw_loupe()

	func _draw_star(point: Vector2, index: int, zoom: float) -> void:
		if zoom == 2.0:
			magnified_stars[index] = point
		super._draw_star(point, index, zoom)

	func _draw_copy_mark(point: Vector2, index: int, zoom: float) -> void:
		if zoom == 2.0:
			magnified_marks[index] = point
		super._draw_copy_mark(point, index, zoom)


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)


func button(index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	root.push_input(event)
	await process_frame
	event.pressed = false
	root.push_input(event)
	await process_frame


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event.duplicate())
	await process_frame


func _send_accept(event: InputEvent, pressed: bool, echo := false) -> void:
	var input = event.duplicate()
	input.pressed = pressed
	if input is InputEventKey:
		input.echo = echo
	Input.parse_input_event(input)
	Input.flush_buffered_events()
	await process_frame


func _test_answer_handoff(main: Script, use_pad: bool) -> void:
	var chapter = main.new()
	root.add_child(chapter)
	chapter.ui.hide_title()
	chapter.phase = chapter.Phase.NIGHT
	chapter.sim.open_shutter(199.0)
	chapter.sim.accumulate(10.0, 0.0)
	var plate: Dictionary = chapter.sim.close_shutter()
	plate.included = true
	plate.read = true
	plate.reading = chapter.sim.reading_for_value(1.75)
	chapter.sim.measured = true
	chapter.plate_textures = [Render.render(chapter.sim, plate)]
	chapter.comparison_tex = Render.render(chapter.sim, null)
	var ui: UI = chapter.ui
	chapter._open_viewer()
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	var accept: InputEvent = pad if use_pad else enter
	var device := "pad A" if use_pad else "keyboard Enter"
	ui.report_btn.grab_focus()
	await _send_accept(accept, true)
	await _send_accept(accept, false)
	await _send_accept(accept, true)
	check(chapter._verdict == 0 and chapter._verdict_hold_s > 0.0, device + " commits one verdict")
	await create_timer(1.6).timeout
	if not use_pad:
		await _send_accept(accept, true, true)
	await _send_accept(accept, true)
	print("handoff ", device, " held after verdict: ", chapter._pending, " page ", ui._seq_i, " answers ", ui._results)
	check(chapter._pending == "judgment" and ui._seq_i == 0 and ui._results.is_empty(),
		device + " held through the verdict handoff leaves telegram unanswered")
	var held_page := ui._seq_i
	await _send_accept(accept, false)
	check(ui._seq_i == held_page, device + " releasing accept leaves the current choice unanswered")
	if ui._seq_i == 0:
		await _send_accept(accept, true)
		await _send_accept(accept, false)
	check(chapter._pending == "judgment" and ui._seq_i == 1 and ui._results.size() == 1,
		device + " fresh press answers one telegram choice")
	await _send_accept(accept, true)
	if not use_pad:
		await _send_accept(accept, true, true)
	await _send_accept(accept, true)
	print("handoff ", device, " held after reason: ", chapter._pending, " page ", ui._seq_i)
	check(chapter._pending == "telegram_record" and ui._seq_i == 0,
		device + " held after the reason leaves the record on its first page")
	await _send_accept(accept, false)
	await _send_accept(accept, true)
	print("handoff ", device, " release and fresh press: ", chapter._pending, " page ", ui._seq_i)
	check(chapter._pending == "reaction" and ui._seq_i == 0,
		device + " release and fresh press reaches the reaction's first page")
	if not use_pad:
		await _send_accept(accept, true, true)
	await _send_accept(accept, true)
	await _send_accept(accept, false)
	print("handoff ", device, " held and released on reaction: ", chapter._pending, " page ", ui._seq_i)
	check(chapter._pending == "reaction" and ui._seq_i == 0,
		device + " held press and release leave the reaction on its first page")
	await _send_accept(accept, true)
	await _send_accept(accept, false)
	check(chapter._pending == "reaction" and ui._seq_i == 1,
		device + " next deliberate press advances exactly one reaction page")
	chapter.queue_free()
	await process_frame


func scroll_stick(value: float, frames := 6) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_RIGHT_Y
	event.axis_value = value
	Input.parse_input_event(event.duplicate())
	Input.flush_buffered_events()
	for frame in frames:
		await process_frame
		await physics_frame
	event.axis_value = 0.0
	Input.parse_input_event(event.duplicate())
	Input.flush_buffered_events()
	await process_frame


func motion(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func _lightbox_press(pad: bool, pad_button: JoyButton, keyboard_key: Key) -> void:
	if pad:
		await button(pad_button)
	else:
		await key(keyboard_key, true)
		await key(keyboard_key, false)


func _steer_lightbox(overlay, target: Vector2, pad: bool) -> void:
	var steps := Vector2i(((target - overlay._loupe_position) / 16.0).round())
	for i in absi(steps.x):
		await _lightbox_press(pad, JOY_BUTTON_DPAD_RIGHT if steps.x > 0 else JOY_BUTTON_DPAD_LEFT,
			KEY_RIGHT if steps.x > 0 else KEY_LEFT)
	for i in absi(steps.y):
		await _lightbox_press(pad, JOY_BUTTON_DPAD_DOWN if steps.y > 0 else JOY_BUTTON_DPAD_UP,
			KEY_DOWN if steps.y > 0 else KEY_UP)


func _mouse_click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	event.pressed = false
	root.push_input(event, true)
	await process_frame


func _lightbox_readback(overlay, pad: bool) -> void:
	overlay.clue_found.connect(func(id): overlay.ui.show_toast(C17.viewer_feedback(id), 6.0))
	var device := "pad" if pad else "keyboard"
	await _lightbox_press(pad, JOY_BUTTON_DPAD_UP, KEY_UP)
	check(overlay.buttons.label_mirrored.has_focus(), device + " reaches the mirror inspection")
	await _lightbox_press(pad, JOY_BUTTON_A, KEY_ENTER)
	await _lightbox_press(pad, JOY_BUTTON_DPAD_RIGHT, KEY_RIGHT)
	check(overlay.buttons.arrow_tilted.has_focus(), device + " reaches the tilt inspection")
	await _lightbox_press(pad, JOY_BUTTON_A, KEY_ENTER)
	await _lightbox_press(pad, JOY_BUTTON_DPAD_LEFT, KEY_LEFT)
	await _lightbox_press(pad, JOY_BUTTON_DPAD_DOWN, KEY_DOWN)
	check(overlay.buttons.flip.has_focus(), device + " readback returns to Flip")
	check(overlay._clues.has("label_mirrored") and overlay._clues.has("arrow_tilted"),
		device + " reads both provenance clues before aligning")


func _lightbox_check_step(overlay, device: String, previous_angle: float) -> void:
	check(is_equal_approx(overlay.angle_deg, previous_angle - 0.5),
		"%s rotates once after alignment (%.1f° -> %.1f°)" % [device, previous_angle, overlay.angle_deg])
	check(overlay.buttons.left.has_focus(), device + " focuses the active rotation control")
	var points := Overlay.MathModel.transformed_copy(overlay.flipped, overlay.angle_deg, overlay.offset)
	check(overlay.aligned and Overlay.MathModel.match_count(points) == 17,
		device + " keeps all 17 correspondences and one unmatched mark")


func _lightbox_check_close_focus(overlay, device: String) -> void:
	var focused: bool = overlay.buttons.close.has_focus()
	check(focused and overlay.aligned, device + " reaches Close while still aligned")
	print("overlay receipt: %s Close focus=%s aligned=%s angle=%.1f residual=%s locale=%s text_scale=%.2f reduced_motion=%s size=%s" % [
		device, focused, overlay.aligned, overlay.angle_deg, overlay._clues.has("residual"),
		TranslationServer.get_locale(), Settings.text_scale, Settings.reduced_motion, root.get_visible_rect().size])


func _test_mouse_lightbox(ui: UI) -> void:
	var overlay := Overlay.new()
	overlay.ui = ui
	root.add_child(overlay)
	overlay.open()
	overlay.clue_found.connect(func(id): ui.show_toast(C17.viewer_feedback(id), 6.0))
	await process_frame
	var plate_label: Rect2 = overlay._plate_label_hit_rect()
	await _mouse_click(plate_label.get_center())
	var arrow: Array = overlay._source_arrow_pixels()
	await _mouse_click(arrow[1])
	check(overlay._clues.has("label_mirrored") and overlay._clues.has("arrow_tilted"),
		"mouse reads both provenance clues on the plate")
	await _mouse_click(overlay.buttons.flip.get_global_rect().get_center())
	for i in 6:
		await _mouse_click(overlay.buttons.right.get_global_rect().get_center())
	var previous_angle := overlay.angle_deg
	check(overlay.aligned, "mouse aligns the tracing")
	await _mouse_click(overlay.buttons.left.get_global_rect().get_center())
	_lightbox_check_step(overlay, "mouse", previous_angle)
	await _mouse_click(overlay.detail_position("residual"))
	check(overlay._clues.has("residual"), "mouse finds the real residual")
	check(overlay.buttons.loupe.has_focus(), "mouse plate inspection leaves visible focus on Loupe")
	await _lightbox_press(false, JOY_BUTTON_DPAD_DOWN, KEY_DOWN)
	_lightbox_check_close_focus(overlay, "mouse inspection")
	await _mouse_click(overlay.buttons.close.get_global_rect().get_center())
	check(not overlay.visible and overlay.aligned, "mouse Close preserves alignment")
	overlay.free()


func _test_lightbox_inspection(overlay, pad: bool) -> void:
	var device := "pad" if pad else "keyboard"
	check(overlay.buttons.has("loupe"), device + " can choose a general-purpose loupe after alignment")
	if not overlay.buttons.has("loupe"):
		return

	var row: Dictionary = C17.report_rows()[2]
	var hints: Array = []
	overlay.hint_requested.connect(func(): hints.append(true))
	await _lightbox_press(pad, JOY_BUTTON_DPAD_RIGHT, KEY_RIGHT)
	await _lightbox_press(pad, JOY_BUTTON_DPAD_RIGHT, KEY_RIGHT)
	await _lightbox_press(pad, JOY_BUTTON_DPAD_RIGHT, KEY_RIGHT)
	await _lightbox_press(pad, JOY_BUTTON_DPAD_UP, KEY_UP)
	check(overlay.buttons.loupe.has_focus(), device + " reaches Loupe from Close")
	await _lightbox_press(pad, JOY_BUTTON_A, KEY_ENTER)
	var matched: Vector2 = overlay._point_to_pixel(Overlay.MathModel.star_points()[16])
	var copies := Overlay.MathModel.transformed_copy(overlay.flipped, overlay.angle_deg, overlay.offset)
	var matched_copy: Vector2 = overlay._point_to_pixel(copies[16])
	var origin: Vector2 = overlay._loupe_position
	await _steer_lightbox(overlay, matched, pad)
	check(overlay._loupe_position != origin and overlay._loupe_position.distance_to(matched) <= 12.0,
		device + " steers the loupe to a matched point")
	await _lightbox_press(pad, JOY_BUTTON_A, KEY_ENTER)
	check(overlay.aligned and hints.is_empty() and Report.available_options(row, overlay._clues).is_empty(),
		device + " inspection of a matched point leaves the residual report row gated before any hint")

	var matched_mark_drawn := false
	if pad:
		var marks: Dictionary = overlay.magnified_marks
		var lens: Vector2 = overlay._loupe_position
		matched_mark_drawn = marks.has(16) and marks[16].is_equal_approx(lens + (matched_copy - lens) * 2.0)
		overlay._process(90.0)
		check(hints.size() == 1, "a stalled inspection can request the existing timed hint")
	await _lightbox_press(pad, JOY_BUTTON_A, KEY_ENTER)
	await _steer_lightbox(overlay, overlay.detail_position("residual"), pad)
	check(not overlay._clues.has("residual"), device + " can aim at the speck without automatically marking it")
	await _lightbox_press(pad, JOY_BUTTON_A, KEY_ENTER)
	check(overlay._clues.has("residual") and Report.available_options(row, overlay._clues).size() == 3,
		device + " inspection of the real residual unlocks its report options")
	await _lightbox_press(pad, JOY_BUTTON_DPAD_DOWN, KEY_DOWN)
	_lightbox_check_close_focus(overlay, device)
	if pad:
		var marks: Dictionary = overlay.magnified_marks
		var lens: Vector2 = overlay._loupe_position
		var extra_mark: Vector2 = overlay._point_to_pixel(copies[17])
		check(matched_mark_drawn and marks.has(17) and marks[17].is_equal_approx(lens + (extra_mark - lens) * 2.0),
			"the live loupe draws magnified tracing marks at the matched point and over the pale speck")
		# Place the matched pair 33 px from the centre after magnification.
		var offset_from_match := Vector2(16.5, 0.0)
		overlay._loupe_position = matched - offset_from_match
		overlay.queue_redraw()
		await process_frame
		await process_frame
		var stars: Dictionary = overlay.magnified_stars
		var expected := matched + offset_from_match
		var expected_copy := expected + (matched_copy - matched) * 2.0
		check(stars.has(16) and marks.has(16) and stars[16].is_equal_approx(expected) and marks[16].is_equal_approx(expected_copy),
			"the live loupe draws both layers of a matched pair 33 px from its centre")
		var previous_scale := Settings.text_scale
		var previous_viewport_size := root.content_scale_size
		var previous_viewport_aspect := root.content_scale_aspect
		root.content_scale_size = Vector2i(1600, 900)
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		Settings.text_scale = 1.2
		Settings.refresh_fonts(self)
		await process_frame
		var plate: Rect2 = overlay.canvas_rect().grow(-1.0)
		overlay._inspect_plate(Vector2(plate.get_center().x, plate.end.y))
		overlay.ui.show_toast(C17.viewer_feedback("residual"))
		await process_frame
		await process_frame
		var low_centre: Vector2 = overlay.get_global_transform() * overlay._loupe_position
		check(overlay.ui.toast.is_visible_in_tree() and not overlay.ui.toast.get_global_rect().has_point(low_centre),
			"the inspection note clears the lowest loupe centre at text scale 1.2")
		root.content_scale_size = previous_viewport_size
		root.content_scale_aspect = previous_viewport_aspect
		Settings.text_scale = previous_scale
		Settings.refresh_fonts(self)
	else:
		check(hints.is_empty(), "keyboard inspection can finish before the timed hint")


func _ending_layout(ui: UI) -> void:
	var original_size := root.size
	var original_scale_size := root.content_scale_size
	var original_scale := Settings.text_scale
	var buttons := ui.ending_replay.get_parent().get_children()
	var hint := ui.ending_panel.get_child(ui.ending_panel.get_child_count() - 1) as Label
	var replay_hint := ui.ending_panel.find_child("EndingReplayHint", true, false) as Label
	var original_scroll_bottom := ui.ending_scroll.offset_bottom
	for window_size in [Vector2i(1600, 900), Vector2i(1280, 960), Vector2i(800, 900)]:
		# The third case forces wrapping even with the expand aspect's base width.
		root.content_scale_size = window_size if window_size.x == 800 else Vector2i(1600, 900)
		root.size = window_size
		for scale in [1.0, 1.2]:
			Settings.text_scale = scale
			Settings.refresh_fonts(self)
			ui.show_ending("結局", "雲層之後\n".repeat(80), "歷史", "證據與評語")
			for frame in 6:
				await process_frame
			var context := "%s scale %s" % [window_size, scale]
			var expected_size := Vector2(1600, 1200) if window_size.x == 1280 else Vector2(window_size)
			check(root.get_visible_rect().size.is_equal_approx(expected_size), "expanded canvas: " + context)
			if window_size.x == 800:
				check(buttons[-1].position.y > buttons[0].position.y, "narrow canvas wraps buttons: " + context)
			check(root.gui_get_focus_owner() == buttons[0], "Replay starts focused: " + context)
			check(replay_hint != null and root.get_visible_rect().encloses(replay_hint.get_global_rect()), "replay hint fits: " + context)
			for i in buttons.size():
				var rect: Rect2 = buttons[i].get_global_rect()
				check(root.get_visible_rect().encloses(rect), "ending button fits: %s %s" % [buttons[i].text, context])
				check(not rect.intersects(ui.ending_scroll.get_global_rect()), "button clears ending scroll: " + context)
				check(not rect.intersects(hint.get_global_rect()), "button clears scroll hint: " + context)
				check(not rect.intersects(replay_hint.get_global_rect()), "button clears replay hint: " + context)
				for j in range(i):
					check(not rect.intersects(buttons[j].get_global_rect()), "ending buttons do not overlap: " + context)
				if i > 0:
					var previous: Rect2 = buttons[i - 1].get_global_rect()
					check(rect.position.y > previous.position.y or (is_equal_approx(rect.position.y, previous.position.y)
						and rect.position.x > previous.position.x), "buttons follow visual reading order: " + context)
				check(root.gui_get_focus_owner() == buttons[i], "ui_right reaches button %d: %s" % [i, context])
				await button(JOY_BUTTON_DPAD_DOWN)
				check(root.gui_get_focus_owner() == buttons[i], "ui_down scrolls without stranding focus: " + context)
				if i == 4:
					await button(JOY_BUTTON_A)
					check(ui.credits_panel.visible, "focused credits opens: " + context)
					await button(JOY_BUTTON_B)
					check(not ui.credits_panel.visible and root.gui_get_focus_owner() == buttons[i],
						"credits restores Credits focus: " + context)
				await button(JOY_BUTTON_DPAD_RIGHT)
			check(root.gui_get_focus_owner() == buttons[0], "ui_right wraps to Replay: " + context)
			for i in range(buttons.size() - 1, -1, -1):
				await button(JOY_BUTTON_DPAD_LEFT)
				check(root.gui_get_focus_owner() == buttons[i], "ui_left reverses reading order: " + context)
	# Returning to standard size must release any space used by wrapped rows.
	root.size = original_size
	root.content_scale_size = original_scale_size
	Settings.text_scale = original_scale
	Settings.refresh_fonts(self)
	ui.show_ending("結局", "雲層之後\n".repeat(80), "歷史", "證據與評語")
	for frame in 6:
		await process_frame
	check(is_equal_approx(ui.ending_scroll.offset_bottom, original_scroll_bottom), "returning to original layout releases wrapped row space")


func _run() -> void:
	var player = load("res://scripts/player.gd").new()
	var look_event := InputEventMouseMotion.new()
	look_event.relative = Vector2(0, 10)
	Settings.look_speed = 1.0
	Settings.invert_y = false
	player._unhandled_input(look_event)
	var normal_pitch: float = player.pitch
	player.pitch = 0.0
	Settings.invert_y = true
	player._unhandled_input(look_event)
	check(is_equal_approx(player.pitch, -normal_pitch) and normal_pitch < 0.0, "invert Y reverses mouse pitch")
	look_event.relative = Vector2(10, 0)
	player._unhandled_input(look_event)
	var normal_yaw: float = player.yaw
	player.yaw = 0.0
	Settings.look_speed = 1.5
	player._unhandled_input(look_event)
	check(is_equal_approx(player.yaw, normal_yaw * 1.5) and normal_yaw != 0.0, "look speed scales mouse yaw")
	Settings.look_speed = 1.0
	Settings.invert_y = false
	player.free()
	var main := load("res://scripts/main.gd")
	# Exercise desktop ui_right defaults even when the headless server omits them.
	var ui_stick := InputEventJoypadMotion.new()
	ui_stick.axis = JOY_AXIS_LEFT_X
	ui_stick.axis_value = 1.0
	if not InputMap.action_has_event("ui_right", ui_stick):
		InputMap.action_add_event("ui_right", ui_stick)
	main._ensure_inputs()
	# Derive the action names from the authored map so new actions cannot escape this check.
	var source := FileAccess.get_file_as_string("res://scripts/main.gd")
	var setup := source.get_slice("static func _ensure_inputs()", 1).get_slice("# ------------------------------------------------------------------ Environment", 0)
	var pattern := RegEx.new()
	pattern.compile('"([a-z_]+)": \\[')
	var actions := {}
	for hit in pattern.search_all(setup):
		actions[hit.get_string(1)] = true
	for action in actions:
		if action == "toggle_fullscreen":
			continue
		var has_pad := false
		for event in InputMap.action_get_events(action):
			has_pad = has_pad or event is InputEventJoypadButton or event is InputEventJoypadMotion
		check(has_pad, action + " has a gamepad binding")
		if action.begins_with("move_") or action.begins_with("look_") or action.begins_with("gamepad_look_"):
			check(is_equal_approx(InputMap.action_get_deadzone(action), 0.25), action + " has 0.25 deadzone")
	var count := InputMap.action_get_events("shutter").size()
	main._ensure_inputs()
	check(InputMap.action_get_events("shutter").size() == count, "chapter startup does not duplicate bindings")
	# UI._ready() reloads the settings file; point it at a throwaway file so a
	# developer's saved 長按互動 value cannot flip the hold checks below.
	var previous_env := OS.get_environment("EDD_SETTINGS_PATH")
	var had_env := OS.has_environment("EDD_SETTINGS_PATH")
	var temp_path := ProjectSettings.globalize_path("user://test-gamepad-settings.cfg")
	var n := 0
	while FileAccess.file_exists(temp_path) or DirAccess.dir_exists_absolute(temp_path):
		n += 1
		temp_path = ProjectSettings.globalize_path("user://test-gamepad-settings-%d.cfg" % n)
	OS.set_environment("EDD_SETTINGS_PATH", temp_path)
	var ui := UI.new()
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(ui)
	await process_frame
	check(root.gui_get_focus_owner() == ui.prologue_btn, "title focuses its first button")
	await button(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner() == ui.start_btn, "D-pad navigates title buttons")
	var title_buttons := ui.prologue_btn.get_parent().get_children()
	var credits: Button = title_buttons[2]
	var settings: Button = title_buttons[3]
	credits.grab_focus()
	await button(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner() == settings, "D-pad right reaches title settings")
	await button(JOY_BUTTON_DPAD_LEFT)
	check(root.gui_get_focus_owner() == credits, "D-pad left returns to credits")
	check(Prompts.key("interact") == "A 鍵", "joypad switches prompts")
	check(Prompts.key("trim") == L.t("方向鍵左／右"), "prep trim selects the D-pad prompt")
	check(Prompts.key("rotate") == "LB／RB" and Prompts.key("toggle_log") == "Back", "joypad names the rotate and log inputs")
	var keyboard := InputEventKey.new()
	keyboard.keycode = KEY_W
	keyboard.pressed = true
	root.push_input(keyboard)
	check(Prompts.key("interact") == "E", "keyboard restores prompts")
	check(Prompts.key("trim") == L.t("←／→"), "prep trim restores the keyboard prompt")
	check(Prompts.key("rotate") == "Q／E" and Prompts.key("toggle_log") == "Tab", "keyboard names the rotate and log inputs")
	await motion(JOY_AXIS_RIGHT_X, 0.15)
	await motion(JOY_AXIS_RIGHT_X, 0.0)
	check(not Prompts.joypad, "resting stick preserves keyboard prompts")
	keyboard.pressed = false
	root.push_input(keyboard)
	await motion(JOY_AXIS_RIGHT_X, 0.5)
	check(Prompts.joypad, "analog input switches prompts")
	check(Input.get_axis("look_left", "look_right") > 0.0 and Input.get_axis("look_left", "look_right") < 1.0, "half stick preserves analog look strength")
	await motion(JOY_AXIS_RIGHT_X, 0.0)
	ui.hide_title()
	ui.play([{"s": "Kit", "t": "一"}, {"s": "Kit", "t": "二", "key": "answer", "choices": ["甲", "乙"]}])
	await button(JOY_BUTTON_A)
	check(ui._seq_i == 1 and ui.dialog_active(), "A advances exactly one dialogue entry")
	check(root.gui_get_focus_owner() == ui._choice_buttons[0], "first dialogue choice is highlighted")
	await button(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() == ui._choice_buttons[1], "D-pad down highlights second choice")
	await button(JOY_BUTTON_A)
	check(not ui.dialog_active() and ui._results.get("answer") == 1, "A chooses highlighted second choice exactly once")
	var pause_original_size := root.size
	var pause_original_scale_size := root.content_scale_size
	var pause_original_scale := Settings.text_scale
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	Settings.text_scale = 1.2
	Settings.refresh_fonts(self)
	ui.set_objectives("□ 最後的工作目標\n".repeat(35))
	ui.pause_enabled = true
	await button(JOY_BUTTON_START)
	check(paused and root.gui_get_focus_owner() is Button and ui.pause_panel.is_ancestor_of(root.gui_get_focus_owner()), "Start opens pause with button focus")
	for frame in 6:
		await process_frame
	var pause_focus := root.gui_get_focus_owner()
	var pause_bar := ui.pause_scroll.get_v_scroll_bar()
	check(pause_bar.max_value > pause_bar.page, "large-text pause objectives overflow at 1280x720")
	await scroll_stick(1.0, 240)
	check(ui.pause_scroll.scroll_vertical >= int(pause_bar.max_value - pause_bar.page) - 1 and root.gui_get_focus_owner() == pause_focus, "right stick reaches final pause objective without moving focus")
	await scroll_stick(-1.0, 240)
	check(ui.pause_scroll.scroll_vertical == 0 and root.gui_get_focus_owner() == pause_focus, "right stick returns pause to top without moving focus")
	ScorePlayer.set_music_enabled(true)
	var music_label: Label = ui.music_row.get_child(0)
	var music_ink := music_label.get_theme_color("font_color")
	ui.music_button.pressed.emit()
	check(not ScorePlayer.music_enabled() and not ui.music_slider.editable and ui.music_slider.focus_mode == Control.FOCUS_NONE
		and music_label.get_theme_color("font_color") != music_ink,
		"music off dims and locks the music slider")
	ui.music_button.pressed.emit()
	check(ScorePlayer.music_enabled() and ui.music_slider.editable and ui.music_slider.focus_mode == Control.FOCUS_ALL
		and music_label.get_theme_color("font_color") == music_ink,
		"music on restores the music slider")
	var invert_button: Button = null
	var motion_button: Button = null
	for candidate in ui.pause_panel.find_children("*", "Button", true, false):
		if candidate is Button and candidate.text.begins_with("上下反轉"):
			invert_button = candidate
		elif candidate is Button and candidate.text.begins_with("減少晃動"):
			motion_button = candidate
	check(motion_button != null and motion_button.focus_mode == Control.FOCUS_ALL, "pause settings adds the 減少晃動 row")
	if invert_button and motion_button:
		invert_button.grab_focus()
		await button(JOY_BUTTON_DPAD_DOWN)
		check(root.gui_get_focus_owner() == motion_button, "D-pad down reaches 減少晃動")
	Settings.hold_toggle = false
	ui.hold_button.grab_focus()
	check(root.gui_get_focus_owner() == ui.hold_button, "pause hold row takes focus")
	await button(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text == "操作說明",
		"D-pad down leaves the hold row for help")
	await button(JOY_BUTTON_DPAD_UP)
	check(root.gui_get_focus_owner() == ui.hold_button, "D-pad up returns to the hold row")
	await button(JOY_BUTTON_A)
	check(Settings.hold_toggle and ui.hold_button.text == "長按互動：按一下", "A switches the hold row to a single press")
	await button(JOY_BUTTON_A)
	check(not Settings.hold_toggle and ui.hold_button.text == "長按互動：按住", "A switches the hold row back to holding")
	ui.restart_button.grab_focus()
	await button(JOY_BUTTON_A)
	check(ui.restart_button.text == "再按一次：從頭開始" and root.gui_get_focus_owner() == ui.restart_button,
		"pause restart asks twice and keeps focus")
	ui.quit_button.pressed.emit()
	check(ui.quit_button.text == "再按一次：離開（進度不會保留）", "pause quit asks twice")
	await button(JOY_BUTTON_B)
	check(not paused and not ui.pause_panel.visible, "B closes pause")
	check(ui.restart_button.text == "從頭開始" and ui.quit_button.text == "離開遊戲",
		"closing pause disarms the destructive rows")
	ui.set_objectives("")
	root.size = pause_original_size
	root.content_scale_size = pause_original_scale_size
	Settings.text_scale = pause_original_scale
	Settings.refresh_fonts(self)
	# Long real ending text must stay at its beginning even with history available.
	ui.show_ending("結局", "雲層之後\n".repeat(80), "歷史")
	for frame in 4:
		await process_frame
	var ending_scroll := ui.ending_scroll
	check(ending_scroll.get_v_scroll_bar().max_value > ending_scroll.size.y, "ending regression text overflows the scroll container")
	check(ending_scroll.scroll_vertical == 0, "opening ending keeps narrative scrolled to the top")
	check(not ending_scroll.is_ancestor_of(root.gui_get_focus_owner()), "ending focuses a button outside the narrative scroll")
	check(not ui.ending_review_toggle.visible, "three-argument ending has no empty review toggle")
	ending_scroll.scroll_vertical = int(ending_scroll.get_v_scroll_bar().max_value)
	ui.show_ending("結局", "雲層之後\n".repeat(80), "歷史", "Eddington 的回應\n你留下的證據")
	for frame in 4:
		await process_frame
	check(ending_scroll.scroll_vertical == 0, "reopening ending resets narrative scroll to the top")
	var ending_focus := root.gui_get_focus_owner()
	check(ending_focus == ui.ending_replay, "ending initially focuses Replay with review available")
	for ending_button in ui.ending_replay.get_parent().get_children():
		check(root.get_visible_rect().encloses(ending_button.get_global_rect()), "ending button fits viewport: " + ending_button.text)
	await button(JOY_BUTTON_DPAD_DOWN)
	check(ending_scroll.scroll_vertical == 80 and root.gui_get_focus_owner() == ending_focus, "D-pad down scrolls ending 80 pixels with Replay still focused")
	var before_stick := ending_scroll.scroll_vertical
	await scroll_stick(0.5)
	check(ending_scroll.scroll_vertical > before_stick and root.gui_get_focus_owner() == ending_focus, "right stick scrolls ending continuously without changing Replay focus")
	var before_arrow := ending_scroll.scroll_vertical
	await key(KEY_UP, true)
	await key(KEY_UP, false)
	check(ending_scroll.scroll_vertical == maxi(before_arrow - 80, 0) and root.gui_get_focus_owner() == ending_focus, "up arrow scrolls ending without moving button focus")
	var before_history := ending_scroll.scroll_vertical
	await button(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner() == ui.ending_review_toggle, "D-pad right reaches the external review button")
	await button(JOY_BUTTON_A)
	for frame in 4:
		await process_frame
	check(ui.ending_review.visible and root.gui_get_focus_owner() == ui.ending_review_toggle
		and not ending_scroll.is_ancestor_of(ui.ending_review_toggle)
		and ending_scroll.scroll_vertical == before_history, "gamepad opens review without moving focus or jumping the scroll")
	await button(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner() == ui.ending_history_toggle, "D-pad right reaches the external history button")
	await button(JOY_BUTTON_A)
	for frame in 4:
		await process_frame
	check(not ending_scroll.follow_focus and not ending_scroll.is_ancestor_of(ui.ending_history_toggle)
		and ending_scroll.scroll_vertical == before_history, "history toggle stays outside narrative and does not jump the scroll")
	ui.ending_replay.grab_focus()
	var before_pause := ending_scroll.scroll_vertical
	ui.toggle_pause()
	await button(JOY_BUTTON_DPAD_DOWN)
	await scroll_stick(0.5)
	check(ending_scroll.scroll_vertical == before_pause, "pause on top blocks ending D-pad and stick scrolling")
	ui.toggle_pause()
	await motion(JOY_AXIS_RIGHT_Y, 0.5)
	ui.toggle_pause()
	await motion(JOY_AXIS_RIGHT_Y, 0.0)
	ui.toggle_pause()
	var scroll_after_resume := ending_scroll.scroll_vertical
	for frame in 6:
		await process_frame
		await physics_frame
	check(ending_scroll.scroll_vertical == scroll_after_resume, "stick release while paused stops menu scrolling on resume")
	ui._open_credits()
	for frame in 4:
		await process_frame
	check(root.gui_get_focus_owner() is Button and ui.credits_panel.is_ancestor_of(root.gui_get_focus_owner()), "credits focus Return")
	var credits_scroll := ui.credits_panel.find_child("Scroll", true, false) as ScrollContainer
	var credits_focus := root.gui_get_focus_owner()
	await button(JOY_BUTTON_DPAD_DOWN)
	check(credits_scroll.scroll_vertical == 80 and root.gui_get_focus_owner() == credits_focus, "D-pad down scrolls credits with Return still focused")
	before_stick = credits_scroll.scroll_vertical
	await scroll_stick(0.5)
	check(credits_scroll.scroll_vertical > before_stick and root.gui_get_focus_owner() == credits_focus, "right stick scrolls credits continuously without changing Return focus")
	var ending_under_credits := ending_scroll.scroll_vertical
	await button(JOY_BUTTON_DPAD_DOWN)
	check(ending_scroll.scroll_vertical == ending_under_credits, "credits scrolling leaves ending underneath unchanged")
	await button(JOY_BUTTON_A)
	check(not ui.credits_panel.visible and root.gui_get_focus_owner() == ending_focus, "A on Return still closes scrolled credits")
	ui._open_credits()
	await button(JOY_BUTTON_B)
	check(not ui.credits_panel.visible and root.gui_get_focus_owner() == ending_focus, "B returns credits focus to ending")
	await _ending_layout(ui)
	ui.ending_panel.hide()
	await button(JOY_BUTTON_BACK)
	check(ui.log_open(), "Back opens dialogue log")
	await button(JOY_BUTTON_B)
	check(not ui.log_open(), "B closes dialogue log")
	var overlay := LightboxDrawProbe.new()
	overlay.ui = ui
	root.add_child(overlay)
	overlay.open()
	check(root.gui_get_focus_owner() == overlay.buttons.flip, "overlay focuses Flip")
	await key(KEY_ESCAPE, true)
	await key(KEY_ESCAPE, false)
	check(not overlay.visible and not paused, "Escape closes the focused overlay without pausing")
	if paused:
		ui.toggle_pause()
	overlay.open()
	var closed_events: Array = []
	overlay.closed.connect(func(): closed_events.append(true))
	var world_input := WorldInputProbe.new()
	world_input.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(world_input)
	ui.toggle_log()
	var offset_under_log := overlay.offset
	var angle_under_log := overlay.angle_deg
	await motion(JOY_AXIS_LEFT_X, 1.0)
	await motion(JOY_AXIS_RIGHT_X, 0.5)
	for frame in 6:
		await process_frame
		await physics_frame
	await motion(JOY_AXIS_LEFT_X, 0.0)
	await motion(JOY_AXIS_RIGHT_X, 0.0)
	check(overlay.offset.is_equal_approx(offset_under_log) and is_equal_approx(overlay.angle_deg, angle_under_log), "dialogue log blocks light-box stick movement and rotation")
	await button(JOY_BUTTON_RIGHT_SHOULDER)
	check(is_equal_approx(overlay.angle_deg, angle_under_log), "dialogue log blocks light-box shoulder rotation")
	await key(KEY_ESCAPE, true)
	await key(KEY_ESCAPE, false)
	check(paused and ui.log_open() and overlay.visible and closed_events.is_empty() and not ui.dialog_active(), "log Escape opens pause without closing light-box or starting dialogue")
	check(world_input.pause_events == 0, "log Escape is consumed before unhandled world input")
	await button(JOY_BUTTON_B)
	await button(JOY_BUTTON_START)
	check(paused and ui.log_open() and overlay.visible and closed_events.is_empty(), "log Start opens pause while preserving light-box")
	check(world_input.pause_events == 0, "log Start is consumed before unhandled world input")
	await button(JOY_BUTTON_B)
	if ui.log_open():
		ui.toggle_log()
	world_input.free()
	var paper_before := overlay.offset
	var focus_before := root.gui_get_focus_owner()
	var move_stick := InputEventJoypadMotion.new()
	move_stick.axis = JOY_AXIS_LEFT_X
	move_stick.axis_value = 1.0
	Input.parse_input_event(move_stick.duplicate())
	for i in 4:
		await process_frame
	move_stick.axis_value = 0.0
	Input.parse_input_event(move_stick.duplicate())
	await process_frame
	check(overlay.offset.x > paper_before.x, "left stick moves the tracing paper")
	check(root.gui_get_focus_owner() == focus_before, "left stick leaves overlay button focus unchanged")
	await button(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner() != focus_before, "D-pad right still moves overlay button focus")
	overlay._reset()
	overlay.buttons.flip.grab_focus()
	var before_angle := overlay.angle_deg
	await key(KEY_RIGHT, true)
	await create_timer(0.08).timeout
	await key(KEY_RIGHT, false)
	check(root.gui_get_focus_owner() != overlay.buttons.flip, "right arrow moves overlay button focus")
	check(is_equal_approx(overlay.angle_deg, before_angle), "right arrow navigates focus without rotating the overlay")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 0.5
	Input.parse_input_event(stick.duplicate())
	for i in 4:
		await process_frame
	stick.axis_value = 0.0
	Input.parse_input_event(stick.duplicate())
	await process_frame
	check(overlay.angle_deg > before_angle, "right stick still rotates the overlay smoothly")
	await motion(JOY_AXIS_RIGHT_X, 0.5)
	ui.toggle_pause()
	await motion(JOY_AXIS_RIGHT_X, 0.0)
	check(is_zero_approx(Input.get_axis("look_left", "look_right")), "stick release updates engine input while overlay is paused")
	ui.toggle_pause()
	var angle_after_resume := overlay.angle_deg
	for frame in 6:
		await process_frame
		await physics_frame
	check(is_equal_approx(overlay.angle_deg, angle_after_resume), "stick release while paused stops overlay rotation on resume")
	overlay._reset()
	overlay.buttons.flip.grab_focus()
	await _lightbox_readback(overlay, true)
	await button(JOY_BUTTON_A)
	check(overlay.flipped, "A flips tracing")
	for i in 6:
		await button(JOY_BUTTON_RIGHT_SHOULDER)
	check(overlay.aligned, "RB rotates tracing into alignment")
	var settled_angle := overlay.angle_deg
	await button(JOY_BUTTON_LEFT_SHOULDER)
	_lightbox_check_step(overlay, "pad", settled_angle)
	await _test_lightbox_inspection(overlay, true)
	await button(JOY_BUTTON_A)
	check(not overlay.visible and overlay.aligned, "A on Close preserves alignment")
	overlay.free()

	var keyboard_overlay := Overlay.new()
	keyboard_overlay.ui = ui
	root.add_child(keyboard_overlay)
	keyboard_overlay.open()
	await _lightbox_readback(keyboard_overlay, false)
	await key(KEY_ENTER, true)
	await key(KEY_ENTER, false)
	for i in 6:
		await key(KEY_E, true)
		await key(KEY_E, false)
	check(keyboard_overlay.aligned, "keyboard aligns the tracing")
	settled_angle = keyboard_overlay.angle_deg
	await _lightbox_press(false, JOY_BUTTON_LEFT_SHOULDER, KEY_Q)
	_lightbox_check_step(keyboard_overlay, "keyboard", settled_angle)
	await _test_lightbox_inspection(keyboard_overlay, false)
	await _lightbox_press(false, JOY_BUTTON_A, KEY_ENTER)
	check(not keyboard_overlay.visible and keyboard_overlay.aligned, "Enter on Close preserves alignment")
	keyboard_overlay.free()
	await _test_mouse_lightbox(ui)
	var board := Plan.new()
	root.add_child(board)
	board.open()
	check(board.card_buttons.values().has(root.gui_get_focus_owner()), "plan board focuses a card")
	board.free()
	var report := Report.new()
	root.add_child(report)
	report.open({})
	check(root.gui_get_focus_owner() is BaseButton and report.is_ancestor_of(root.gui_get_focus_owner()), "report focuses a button")
	var old_report_focus_id := root.gui_get_focus_owner().get_instance_id()
	var previous_report := report.selected.duplicate(true)
	report._submit()
	report.open({}, previous_report)
	await process_frame
	var revised_focus := root.gui_get_focus_owner()
	check(is_instance_valid(revised_focus) and revised_focus is BaseButton and revised_focus.is_inside_tree()
		and report.is_ancestor_of(revised_focus) and revised_focus.get_instance_id() != old_report_focus_id
		and report.option_buttons.values().has(revised_focus), "revising report keeps focus on a new in-tree form button after old controls are freed")
	report.free()
	var checklist := Checklist.new()
	root.add_child(checklist)
	checklist.open()
	checklist.allow_mark()
	check(root.gui_get_focus_owner() == checklist.row_buttons[0][0], "checklist focuses first mark when reading finishes")
	await button(JOY_BUTTON_A)
	checklist.allow_mark()
	check(root.gui_get_focus_owner() == checklist.row_buttons[1][0], "next checklist row regains focus")
	checklist.free()
	var sim := Sim.new(1919)
	var plate := {"index": 0, "number": 1, "start": 10.0, "duration": 6.0, "sunlit": false,
		"fog": 0.0, "trail": 0.0, "stars": 12, "included": true, "usable": true, "value": 1.1, "sigma": 0.2}
	var eclipse := Render.render(sim, plate)
	var oxford := Render.render(sim, null)
	ui.open_viewer([plate], oxford, [eclipse], false)
	await process_frame
	ui.thumbs.get_child(1).grab_focus()
	await button(JOY_BUTTON_A)
	ui.loupe_btn.grab_focus()
	await button(JOY_BUTTON_DPAD_RIGHT)
	check(ui.blink_btn.has_focus(), "D-pad reaches blink next to loupe")
	# Step the blink clock explicitly so input frames cannot consume its first phase.
	ui.set_process(false)
	await button(JOY_BUTTON_A)
	check(ui.blink_btn.button_pressed and ui.loupe_btn.button_pressed, "gamepad A starts blink and loupe")
	check(ui.big_plate.texture.atlas == eclipse, "gamepad blink starts on the eclipse plate")
	var crop: Rect2 = ui.big_plate.texture.region
	await button(JOY_BUTTON_DPAD_RIGHT)
	check(ui.blink_btn.has_focus() and ui.big_plate.texture.region.position.x > crop.position.x, "D-pad pans while blink retains focus")
	crop = ui.big_plate.texture.region
	var blink_interval := 1.0 if Settings.reduced_motion else 0.5
	for phase in 2:
		ui._process(blink_interval)
		var expected: Texture2D = oxford if phase == 0 else eclipse
		check(ui.big_plate.texture.atlas == expected and ui.big_plate.texture.region == crop, "gamepad blink alternates atlas with same crop: %d" % phase)
		check(ui.blink_label.text == ("牛津（無日）" if phase == 0 else "第 1 號（全食）・位移已放大（示意）"), "gamepad blink label follows atlas: %d" % phase)
	await button(JOY_BUTTON_A)
	ui.set_process(true)
	check(not ui.blink_btn.button_pressed and ui.big_plate.texture == eclipse, "gamepad A stops blink and restores full plate")
	ui.loupe_btn.grab_focus()
	await key(KEY_RIGHT, true)
	await key(KEY_RIGHT, false)
	check(ui.blink_btn.has_focus(), "keyboard right arrow reaches blink from loupe")
	await key(KEY_ENTER, true)
	await key(KEY_ENTER, false)
	check(ui.blink_btn.button_pressed, "keyboard Enter activates blink")
	await button(JOY_BUTTON_A)
	ui.loupe_btn.grab_focus()
	await button(JOY_BUTTON_A)
	crop = ui.big_plate.texture.region
	await button(JOY_BUTTON_RIGHT_SHOULDER)
	check(ui.blink_btn.has_focus() and ui.big_plate.texture.region == crop, "R1 reaches blink from an active loupe without recentering")
	await button(JOY_BUTTON_A)
	await button(JOY_BUTTON_A)
	check(ui.loupe_btn.button_pressed and not ui.blink_btn.button_pressed, "blink off preserves a pre-existing loupe")
	await button(JOY_BUTTON_DPAD_LEFT)
	check(ui.loupe_btn.has_focus() and ui.big_plate.texture.region == crop, "blink off allows D-pad focus recovery without panning")
	await key(KEY_E, true)
	await key(KEY_E, false)
	check(ui.blink_btn.has_focus(), "keyboard E reaches blink from active loupe")
	await key(KEY_Q, true)
	await key(KEY_Q, false)
	check(ui.loupe_btn.has_focus() and ui.big_plate.texture.region == crop, "keyboard Q returns to loupe without recentering")
	await button(JOY_BUTTON_RIGHT_SHOULDER)
	await button(JOY_BUTTON_A)
	ui.thumbs.get_child(0).grab_focus()
	await button(JOY_BUTTON_A)
	check(not ui.blink_btn.button_pressed and ui.blink_btn.disabled and ui.big_plate.texture == oxford, "gamepad Oxford selection stops blink")
	var blank := plate.duplicate(true)
	blank.duration = 0.1
	ui.open_viewer([blank], oxford, [Render.render(sim, blank)], false)
	check(ui.blink_btn.disabled, "blank plate disables blink")
	ui.close_viewer()
	ui.open_viewer([], null, [], false)
	await process_frame
	check(root.gui_get_focus_owner() == ui.thumbs.get_child(0), "darkroom focuses comparison thumbnail")
	check(ui.include_box.focus_mode == Control.FOCUS_ALL, "darkroom checkbox accepts focus")
	ui.measure_pressed.connect(func(): ui.set_viewer_locked(true))
	ui.reselect_pressed.connect(func(): ui.set_viewer_locked(false))
	ui.measure_btn.grab_focus()
	await button(JOY_BUTTON_A)
	check(root.gui_get_focus_owner() == ui.reselect_btn, "measurement moves focus from disabled Measure to Reselect")
	await button(JOY_BUTTON_A)
	check(root.gui_get_focus_owner() == ui.measure_btn, "reselection restores Measure focus")
	ui.viewer_closed.connect(ui.close_viewer)
	await button(JOY_BUTTON_B)
	check(not ui.viewer.visible, "B leaves darkroom viewer")
	ui.open_viewer([plate], oxford, [eclipse], true)
	await process_frame
	ui.blink_btn.grab_focus()
	await button(JOY_BUTTON_A)
	ui.report_pressed.connect(func():
		ui.set_viewer_report(true)
		ui.play([{"s": "Eddington", "t": "看著證據選擇。", "key": "answer", "choices": ["甲", "乙"]}])
	)
	ui.report_btn.grab_focus()
	await button(JOY_BUTTON_A)
	check(not ui.blink_btn.button_pressed and not ui.blink_label.visible and ui.big_plate.texture == eclipse, "gamepad report stops blink")
	check(ui.viewer.visible and root.gui_get_focus_owner() == ui._choice_buttons[0], "report A keeps evidence visible and focuses dialogue")
	await button(JOY_BUTTON_B)
	check(ui.viewer.visible and ui.dialog_active(), "B cannot dismiss evidence during judgment")
	await button(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() == ui._choice_buttons[1], "judgment D-pad navigates dialogue choices")
	await key(KEY_TAB, true)
	await key(KEY_TAB, false)
	check(ui.log_open() and ui.viewer.visible, "judgment Tab opens the log without dismissing evidence")
	await button(JOY_BUTTON_BACK)
	check(not ui.log_open() and root.gui_get_focus_owner() in ui._choice_buttons, "closing judgment log restores dialogue choice focus")
	check(Prompts.joypad, "pad log close selects pad hints at the darkroom table")
	check(ui.hint_label.text == L.t("［方向鍵／A 鍵］選擇"), "darkroom choices select the D-pad hint")
	var hint_locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	ui._refresh_hints()
	check(ui.hint_label.text.contains("D-pad"), "English darkroom pad hint names the D-pad")
	TranslationServer.set_locale(hint_locale)
	ui._refresh_hints()
	root.push_input(InputEventMouseMotion.new())
	check(Prompts.joypad, "passive cursor motion preserves darkroom pad hints")
	await key(KEY_TAB, false)
	check(Prompts.joypad, "a keyboard release preserves darkroom pad hints")
	await key(KEY_DOWN, true)
	await key(KEY_DOWN, false)
	check(not Prompts.joypad, "keyboard navigation selects keyboard hints at the darkroom table")
	check(ui.hint_label.text == L.t("［1–%d 或點擊］選擇") % 2, "darkroom choices restore the keyboard hint")
	check(root.gui_get_focus_owner() in ui._choice_buttons, "judgment keyboard arrows stay on dialogue choices")
	await button(JOY_BUTTON_A)
	check(not ui.dialog_active() and ui._results.has("answer"), "judgment A chooses without triggering a viewer action")
	ui.close_viewer()
	ui.open_viewer([], null, [], false)
	check(not ui._viewer_reporting and not ui.measure_btn.disabled and ui.measure_btn.is_visible_in_tree(), "reopening restores editable viewer controls")
	ui.free()
	await _test_answer_handoff(main, false)
	await _test_answer_handoff(main, true)
	if had_env:
		OS.set_environment("EDD_SETTINGS_PATH", previous_env)
	else:
		OS.unset_environment("EDD_SETTINGS_PATH")
	DirAccess.remove_absolute(temp_path)
	# UI stops its viewer SFX on exit; let AudioServer release the playback
	# before this harness immediately shuts down the engine.
	await create_timer(0.1).timeout
	print("test_gamepad: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
