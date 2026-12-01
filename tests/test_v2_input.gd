extends SceneTree
## Exercise the configured game's input routes with keyboard and gamepad events.

var _game: Control
var _dialogue: Control
var _checks := 0
var _failures := 0
var _quit_selected := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	OS.set_environment("EDD_SETTINGS_PATH", "res://.godot/v2-input-%d.cfg" % OS.get_process_id())
	Engine.time_scale = 8.0
	var main: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(main) != OK:
		quit(1)
		return
	await scene_changed
	_game = current_scene
	_dialogue = _game.get_node("DialogueBar")
	# Freeze the typewriter so each advance or reveal has one observable effect.
	_dialogue.set_process(false)
	await process_frame
	if await _title() and await _dialogue_and_pause():
		if await _lightbox():
			await _voyage()
	await _lightbox_hints()
	await _game._audio.stop_and_drain()
	print("v2 input suite: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _title() -> bool:
	_check(_focused("v2.title.start_journey"), "Title initially focuses Start")
	await _pad(JOY_BUTTON_B)
	_check(_focused("v2.title.start_journey"), "B leaves the title in place")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focused("v2.title.start_eclipse"), "D-pad reaches Príncipe")
	await _stick(JOY_AXIS_LEFT_Y, 1.0)
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(_focused("v2.title.notes"), "Stick and D-pad reach Notes")
	await _pad(JOY_BUTTON_A)
	_check(_game._notes.visible, "A opens title Notes")
	await _pad(JOY_BUTTON_START)
	_check(_game._notes.visible, "Start leaves Notes open")
	await _pad(JOY_BUTTON_B)
	_check(not _game._notes.visible and _focused("v2.title.notes"), "B returns from Notes to title focus")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(_focused("v2.menu.settings"), "D-pad reaches Settings")
	await _pad(JOY_BUTTON_A)
	_check(_game._settings.visible, "A opens title Settings")
	await _pad(JOY_BUTTON_B)
	_check(not _game._settings.visible and _focused("v2.menu.settings"), "B returns from Settings to title focus")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	if not _check(_focused("v2.title.quit"), "D-pad reaches Quit"):
		return false
	# Observe the actual button signal without exiting the test process.
	_game._stage.quit_pressed.disconnect(_game._quit_game)
	_game._stage.quit_pressed.connect(func(): _quit_selected = true)
	await _pad(JOY_BUTTON_A)
	_check(_quit_selected, "A selects Quit")
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_DPAD_UP)
	if not _check(_focused("v2.title.start_journey"), "D-pad returns to Start"):
		return false
	await _pad(JOY_BUTTON_A)
	return await _arrive("act1_cambridge", "A starts the Cambridge journey")


func _dialogue_and_pause() -> bool:
	var before: int = _dialogue.history.size()
	if not _check(_dialogue._revealing, "Cambridge opens with a typing line"):
		return false
	await _key(KEY_SPACE)
	_check(not _dialogue._revealing and _dialogue.history.size() == before, "Space reveals the first line")
	await _key(KEY_ENTER)
	_check(_dialogue.history.size() == before + 1, "Enter advances the first line")
	await _key(KEY_E)
	_check(not _dialogue._revealing, "E reveals the next line")
	await _pad(JOY_BUTTON_A)
	if not _check(_dialogue._current.get("key", "") == "opening_tea", "A advances dialogue to the real tea choice"):
		return false
	await _pad(JOY_BUTTON_A)
	_check(_choice_focused(0), "A reveals choices and focuses the first option")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_choice_focused(1), "D-pad moves to the second choice")
	await _stick(JOY_AXIS_LEFT_Y, -1.0)
	_check(_choice_focused(0), "Left stick moves back to the first choice")
	await _stick(JOY_AXIS_LEFT_Y, 1.0)
	_check(_choice_focused(1), "Left stick moves to the second choice")

	await _pad(JOY_BUTTON_BACK)
	_check(_dialogue.is_log_open(), "Back/View opens the log from focused choices")
	_check(_focused("v2.dialogue.log_close"), "Opening the log focuses Close")
	var close: Button = _dialogue._log_modal.find_children("*", "Button", true, false)[0]
	close.grab_focus()
	await _pad(JOY_BUTTON_START)
	_check(_dialogue.is_log_open() and not paused, "Start leaves the log open")
	await _pad(JOY_BUTTON_A)
	_check(not _dialogue.is_log_open() and _dialogue._answers.is_empty(), "A activates the focused log Close")
	if _dialogue.is_log_open():
		await _pad(JOY_BUTTON_B)
	await _key(KEY_TAB)
	close.grab_focus()
	await _key(KEY_ENTER)
	_check(not _dialogue.is_log_open() and _dialogue._answers.is_empty(), "Enter activates the focused log Close")
	if _dialogue.is_log_open():
		await _pad(JOY_BUTTON_B)
	await _key(KEY_TAB)
	close.grab_focus()
	await _key(KEY_SPACE)
	_check(not _dialogue.is_log_open() and _dialogue._answers.is_empty(), "Space activates the focused log Close")
	if _dialogue.is_log_open():
		await _pad(JOY_BUTTON_B)
	await _pad(JOY_BUTTON_BACK)
	await _pad(JOY_BUTTON_B)
	_check(not _dialogue.is_log_open() and not _game._paused, "B closes only the log")
	await _key(KEY_TAB)
	_check(_dialogue.is_log_open(), "Tab opens the log from focused choices")
	await _key(KEY_ESCAPE)
	_check(not _dialogue.is_log_open() and not _game._paused, "Esc closes only the log")

	await _pad(JOY_BUTTON_START)
	_check(_game._pause.visible, "Start pauses during a choice")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_check(_game._notes.visible, "A opens Notes from pause")
	await _pad(JOY_BUTTON_B)
	_check(not _game._notes.visible and _game._pause.visible, "B returns from Notes to pause")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_check(_game._settings.visible, "A opens Settings from pause")
	await _pad(JOY_BUTTON_START)
	_check(_game._settings.visible, "Start leaves Settings open")
	await _pad(JOY_BUTTON_B)
	_check(not _game._settings.visible and _game._pause.visible, "B returns from Settings to pause")
	await _pad(JOY_BUTTON_START)
	_check(not paused and _choice_focused(1), "Start resumes with the previous choice focused")
	await _pad(JOY_BUTTON_START)
	await _pad(JOY_BUTTON_B)
	_check(not paused and _choice_focused(1), "B resumes with the previous choice focused")
	await _pad(JOY_BUTTON_B)
	_check(not paused and _dialogue._answers.is_empty(), "B in dialogue neither pauses nor picks a choice")
	await _pad(JOY_BUTTON_A)
	_check(_dialogue._answers.get("opening_tea", -1) == 1, "A chooses the focused answer")

	await _key(KEY_ESCAPE)
	_check(paused, "Esc pauses outside a modal")
	await _key(KEY_ESCAPE)
	_check(not paused, "Esc resumes from pause")
	for i in 6:
		await _key(KEY_E)
	await _key(KEY_KP_ENTER)
	_check(_dialogue._current.get("key", "") == "opening_room" and not _dialogue._revealing,
		"E and keypad Enter reach and reveal the next choice")
	await _key(KEY_1)
	return _check(_dialogue._answers.get("opening_room", -1) == 0, "Number key 1 picks the first answer")


func _lightbox() -> bool:
	for line in 12:
		if not _dialogue.active:
			break
		await _key(KEY_E)
	if not _check(not _dialogue.active, "Cambridge dialogue finishes before opening the lightbox"):
		return false
	await _key(KEY_ENTER)
	var desk: Control = _game._stage._desk
	if not _check(desk.visible, "Enter opens the lightbox from the study"):
		return false
	Engine.time_scale = 1.0
	var nudge := InputEventKey.new()
	nudge.keycode = KEY_D
	var normal := await _nudge_speed(desk, nudge)
	_check(normal > 0.3, "WASD pans the tracing")
	await _key(KEY_R)
	_check(desk.offset == Vector2.ZERO, "R resets the tracing")
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.pressed = true
	await _input_event(shift)
	nudge.keycode = KEY_RIGHT
	nudge.shift_pressed = true
	var fine := await _nudge_speed(desk, nudge)
	shift.pressed = false
	await _input_event(shift)
	_check(fine > normal * 0.20 and fine < normal * 0.30, "Shift and an arrow pan at about quarter speed")
	await _key(KEY_Q)
	_check(is_equal_approx(desk.angle_deg, -0.5), "Q rotates the tracing left")
	await _key(KEY_E)
	_check(is_zero_approx(desk.angle_deg), "E rotates the tracing right")
	await _key(KEY_F)
	_check(desk.flipped, "F flips the tracing")
	await _key(KEY_R)
	_check(not desk.flipped and desk.offset == Vector2.ZERO, "R resets flip and pan")
	await _key(KEY_L)
	var loupe_start: Vector2 = desk._loupe_point
	var up := InputEventKey.new()
	up.keycode = KEY_UP
	await _press(up, 0.18)
	_check(desk._loupe.visible and desk._loupe_point.y < loupe_start.y - 20.0
		and desk.offset == Vector2.ZERO, "L enables the loupe and arrows move it without moving the paper")
	await _pad(JOY_BUTTON_X)
	_check(not desk._loupe.visible, "X toggles the loupe off")

	await _stick(JOY_AXIS_LEFT_X, 1.0, 0.18)
	_check(desk.offset.x > 0.04, "Left stick pans the tracing")
	var dpad := InputEventJoypadButton.new()
	dpad.button_index = JOY_BUTTON_DPAD_LEFT
	normal = absf(await _nudge_speed(desk, dpad))
	var shoulder := InputEventJoypadButton.new()
	shoulder.button_index = JOY_BUTTON_LEFT_SHOULDER
	shoulder.pressed = true
	await _input_event(shoulder)
	fine = absf(await _nudge_speed(desk, dpad))
	shoulder.pressed = false
	await _input_event(shoulder)
	_check(normal > 0.3 and fine > normal * 0.20 and fine < normal * 0.30, "LB and the D-pad pan at about quarter speed")
	await _pad(JOY_BUTTON_BACK)
	_check(desk.offset == Vector2.ZERO and desk.visible, "Back resets the tracing without opening the log")
	await _pad(JOY_BUTTON_X)
	await _aim_loupe(desk, desk._paper_point(desk.COPY_NUMBER))
	_check(desk._log.text.contains(L.t("v2.cambridge.lightbox.mirrored_number")), "Right stick reveals the copy number")
	var north: Vector2 = ((desk.NORTH_TAIL + desk.NORTH_TIP) * 0.5).rotated(deg_to_rad(desk.OverlayMath.SOURCE_TILT_DEG))
	await _aim_loupe(desk, desk._plate_point(north))
	_check(desk._log.text.contains(L.t("v2.cambridge.lightbox.tilted_arrow")), "Right stick reveals the north arrow")
	_check(desk.offset == Vector2.ZERO, "Right stick leaves the paper in place")
	await _pad(JOY_BUTTON_Y)
	_check(desk.flipped, "Y flips the tracing")
	await _stick(JOY_AXIS_LEFT_X, 1.0, 0.18)
	await _stick(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_check(is_equal_approx(desk.angle_deg, -0.5), "Left trigger rotates the tracing left")
	for step in 7:
		await _stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_check(is_equal_approx(desk.angle_deg, 3.0) and not desk.aligned,
		"The correct angle alone does not align an offset tracing (angle %.1f°)" % desk.angle_deg)
	shoulder.button_index = JOY_BUTTON_RIGHT_SHOULDER
	shoulder.pressed = true
	await _input_event(shoulder)
	await _aim_axis(JOY_AXIS_LEFT_X, func(): return desk.offset.x, 0.0, 0.008, 0.04)
	shoulder.pressed = false
	await _input_event(shoulder)
	if not _check(desk.aligned and desk._status.text == L.t("v2.cambridge.lightbox.aligned")
			and _focused("v2.cambridge.lightbox.report"),
			"Fine pan aligns all seventeen stars and focuses Report (offset %s)" % str(desk.offset)):
		Engine.time_scale = 8.0
		return false
	await _aim_loupe(desk, desk._plate_point(desk.OverlayMath.speck_point()))
	_check(desk.speck_found and desk._log.text.contains(L.t("v2.cambridge.lightbox.faint_speck")), "Right stick reveals the aligned speck")
	await _pad(JOY_BUTTON_A)
	Engine.time_scale = 8.0
	return _check(not desk.visible and _dialogue.active, "A submits Report without any mouse input")


func _nudge_speed(desk: Control, event: InputEvent) -> float:
	await process_frame
	var start: float = desk.offset.x
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var held := 0.0
	while held < 0.18:
		held += desk.get_process_delta_time()
		await process_frame
	event = event.duplicate()
	event.pressed = false
	await _input_event(event)
	return (desk.offset.x - start) / held


func _aim_loupe(desk: Control, target: Vector2) -> void:
	for component in 2:
		var axis := JOY_AXIS_RIGHT_X if component == 0 else JOY_AXIS_RIGHT_Y
		await _aim_axis(axis, func(): return desk._loupe_point[component], target[component], 3.0, 80.0)


func _aim_axis(axis: JoyAxis, position: Callable, target: float, tolerance: float, ramp: float) -> void:
	var remaining := target - float(position.call())
	var deadline := Time.get_ticks_msec() + 6500
	while absf(remaining) > tolerance and Time.get_ticks_msec() < deadline:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = signf(remaining) * lerpf(0.5, 1.0, minf(absf(remaining) / ramp, 1.0))
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		remaining = target - float(position.call())
	var release := InputEventJoypadMotion.new()
	release.axis = axis
	await _input_event(release)


func _lightbox_hints() -> void:
	var previous_locale := L.current()
	var previous_scale := GameSettings.text_scale
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	GameSettings.text_scale = 1.2
	for locale in L.LOCALES:
		L.apply(locale)
		var desk := preload("res://scenes/v2/desk_lightbox.tscn").instantiate() as Control
		viewport.add_child(desk)
		desk.open_desk(_game._audio)
		await process_frame
		await process_frame
		var hint: Label = desk._status
		var size_720p := Rect2(Vector2.ZERO, Vector2(viewport.size))
		_check(size_720p.encloses(hint.get_global_rect()) and hint.get_line_count() == 2,
			"%s lightbox controls fit at 1280x720 and text scale 1.2" % locale)
		if locale == "en":
			var loupe_key := InputEventKey.new()
			loupe_key.keycode = KEY_L
			loupe_key.pressed = true
			viewport.push_input(loupe_key, true)
			var motion := InputEventMouseMotion.new()
			motion.position = Vector2(640, 320)
			motion.relative = Vector2(10, 10)
			viewport.push_input(motion, true)
			await process_frame
			await process_frame
			_check(desk._loupe.visible and desk._loupe_by_mouse and desk._loupe_point == desk.get_local_mouse_position(),
				"Mouse motion takes over the loupe from keyboard control")
		desk.free()
	viewport.free()
	GameSettings.text_scale = previous_scale
	L.apply(previous_locale)


func _voyage() -> void:
	for press in 60:
		if not _dialogue.active:
			break
		await _pad(JOY_BUTTON_A)
	if not await _arrive("interlude_voyage", "Cambridge completion mounts Voyage"):
		return
	var voyage: Control = _game._stage
	await _pad(JOY_BUTTON_B)
	_check(voyage._index == 0 and not paused, "B leaves the voyage card in place")
	for card in range(1, 5):
		await _pad(JOY_BUTTON_A)
		_check(voyage._index == card, "A continues to voyage card %d" % (card + 1))
		await create_timer(0.45).timeout
	await _pad(JOY_BUTTON_A)
	if not await _arrive("act2_principe", "A continues from the last card to Príncipe"):
		return
	await _pad(JOY_BUTTON_START)
	for i in 3:
		await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	if not await _arrive("title_screen", "Pause menu returns to title using the pad"):
		return
	await _stick(JOY_AXIS_LEFT_Y, 1.0)
	_check(_focused("v2.title.start_eclipse"), "Left stick reaches the Príncipe title button")
	await _pad(JOY_BUTTON_A)
	await _arrive("act2_principe", "A starts Príncipe from the title")


func _arrive(scene: String, label: String) -> bool:
	var expected := "res://scenes/v2/%s.tscn" % scene
	for frame in 180:
		if _game._stage.scene_file_path == expected and not _game._transitioning:
			return _check(true, label)
		await process_frame
	return _check(false, label)


func _focused(caption: String) -> bool:
	var focused := root.gui_get_focus_owner() as Button
	return focused != null and focused.text == L.t(caption)


func _choice_focused(index: int) -> bool:
	return _dialogue._choice_buttons.size() > index and root.gui_get_focus_owner() == _dialogue._choice_buttons[index]


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	await _press(event)


func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	await _press(event)


func _press(event: InputEvent, seconds := 0.0) -> void:
	event.pressed = true
	await _input_event(event)
	if seconds > 0.0:
		await create_timer(seconds).timeout
	var release := event.duplicate() as InputEvent
	release.pressed = false
	await _input_event(release)


func _stick(axis: JoyAxis, value: float, seconds := 0.0) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	await _input_event(event)
	if seconds > 0.0:
		await create_timer(seconds).timeout
	var release := InputEventJoypadMotion.new()
	release.axis = axis
	await _input_event(release)


func _input_event(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	await process_frame


func _check(ok: bool, label: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
	print(("PASS: " if ok else "FAIL: ") + label)
	return ok
