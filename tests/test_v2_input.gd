extends SceneTree
## Exercise the configured game's input routes with keyboard and gamepad events.

const Sim := preload("res://scripts/eclipse_sim.gd")
const Judgment := preload("res://scripts/judgment.gd")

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
		if await _lightbox() and await _deflection():
			await _voyage()
	for pad in [true, false]:
		await _game._audio.stop_and_drain()
		change_scene_to_file(main)
		await scene_changed
		_game = current_scene
		_dialogue = _game.get_node("DialogueBar")
		_dialogue.set_process(false)
		Engine.time_scale = 8.0
		await process_frame
		await _station_route(pad)
	await _lightbox_hints()
	await _game._audio.stop_and_drain()
	print("v2 input suite: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _station_route(pad: bool) -> bool:
	var device := "Gamepad" if pad else "Keyboard"
	await _route_press(pad, KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	await _route_press(pad, KEY_ENTER, JOY_BUTTON_A)
	if not await _arrive("act2_principe", device + " opens Príncipe"):
		return false
	if not await _route_dialogue(pad):
		return false
	await _route_press(pad, KEY_ENTER, JOY_BUTTON_A)
	var station: Control = _game._stage._station
	if not _check(station != null, "Coelostat opens the station"):
		return false
	_check(root.gui_get_focus_owner() == station._slower, "Warmup starts on the drive trim")
	Engine.time_scale = 1.0
	var sim: Sim = station._sim
	var initial := sim.drive_error
	if pad:
		await _stick(JOY_AXIS_LEFT_X, -1.0, 0.2)
	else:
		await _route_press(false, KEY_A, JOY_BUTTON_INVALID, 0.2)
	if not _check(sim.drive_error < initial, "First station action trims the drive"):
		return false
	if not await _center_station(pad, sim):
		return false
	Engine.time_scale = 8.0
	if not await _wait_for(func(): return station._ready_button.visible, "Drive settles in warmup"):
		return false
	_check(root.gui_get_focus_owner() == station._ready_button, "Ready gains focus when the drive settles")
	await _route_press(pad, KEY_ENTER, JOY_BUTTON_A)
	if not await _wait_for(func(): return not station._lever.disabled, "Begin opens totality"):
		return false
	_check(root.gui_get_focus_owner() == station._lever, "Totality starts on the shutter")
	var look := _route_event(pad, KEY_L, JOY_BUTTON_Y)
	look.pressed = true
	await _input_event(look)
	_check(station._looking_up and not station._console.visible, "Hold opens the sky view")
	look.pressed = false
	await _input_event(look)
	_check(not station._looking_up and station._console.visible, "Release restores the station")

	var gap: float = sim.gaps[2].t
	if not await _wait_for(func(): return station._t_game >= gap - 9.0, "Station approaches the clear gap", 35.0):
		return false
	Engine.time_scale = 1.0
	if not await _center_station(pad, sim):
		return false
	if not await _wait_for(func(): return station._t_game >= gap + 1.0, "Clear gap reaches the Sun"):
		return false
	await _route_press(pad, KEY_SPACE, JOY_BUTTON_A)
	if not _check(sim.is_exposing(), "Station opens the shutter"):
		return false
	if not await _wait_for(func(): return station._exposure >= 8.75, "Station takes a short exposure"):
		return false
	await _route_press(pad, KEY_SPACE, JOY_BUTTON_A)
	if not _check(not sim.is_exposing() and sim.plates.size() == 1 and sim.plates[0].usable,
			"Station closes a usable plate"):
		return false
	await _route_press(pad, KEY_R, JOY_BUTTON_X)
	Engine.time_scale = 8.0
	if not await _wait_for(func(): return station._holder == 1, "Station changes plate"):
		return false
	if not await _wait_for(func(): return _dialogue.active, "Totality reaches the debrief", 20.0):
		return false
	if not await _route_dialogue(pad) or not await _arrive("act3_darkroom", "Debrief opens the darkroom"):
		return false
	if not await _route_dialogue(pad):
		return false
	return await _darkroom_route(pad)


func _center_station(pad: bool, sim: Sim) -> bool:
	var fine := _route_event(pad, KEY_SHIFT, JOY_BUTTON_LEFT_SHOULDER)
	fine.pressed = true
	await _input_event(fine)
	var elapsed := 0.0
	while absf(sim.drive_error) > Sim.DRIVE_DEADBAND and elapsed < 8.0:
		var direction := signf(sim.drive_error)
		var trim: InputEvent
		var release: InputEvent
		if pad:
			var stick := InputEventJoypadMotion.new()
			stick.axis = JOY_AXIS_LEFT_X
			stick.axis_value = -direction
			trim = stick
			release = InputEventJoypadMotion.new()
		else:
			trim = _route_event(false, KEY_A if direction > 0.0 else KEY_D, JOY_BUTTON_INVALID)
			trim.pressed = true
			release = trim.duplicate()
			release.pressed = false
		Input.parse_input_event(trim)
		Input.flush_buffered_events()
		while direction * sim.drive_error > Sim.DRIVE_DEADBAND and elapsed < 8.0:
			await process_frame
			elapsed += root.get_process_delta_time()
		await _input_event(release)
	fine.pressed = false
	await _input_event(fine)
	return _check(absf(sim.drive_error) <= Sim.DRIVE_DEADBAND, "Fine trim centers the drive")


func _darkroom_route(pad: bool) -> bool:
	var darkroom: Control = _game._stage
	_check(root.gui_get_focus_owner() == darkroom._agitate, "Develop starts on the tray")
	await _route_press(pad, KEY_G, JOY_BUTTON_X, 2.3)
	if not _check(darkroom._progress == 1.0 and root.gui_get_focus_owner() == darkroom._next_plate,
			"Held agitation develops the plate and focuses Finish"):
		return false
	await _route_press(pad, KEY_ENTER, JOY_BUTTON_A)
	# Add a second exposure after developing the route's first plate.
	var sim: Sim = darkroom._sim
	sim.open_shutter(0.0)
	sim.accumulate(12.5, 0.0)
	var second_plate := sim.close_shutter()
	if not await _route_dialogue(pad):
		return false
	if not _check(root.gui_get_focus_owner() == darkroom._dial, "Measure starts on the micrometer"):
		return false
	Engine.time_scale = 1.0
	await _micrometer_holds(darkroom, pad)
	var value: float = darkroom._dial.value
	await _route_press(pad, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
	var right: float = darkroom._dial.value
	_check(is_equal_approx(right - value, darkroom._dial.step), "A right tap moves the micrometer one step")
	await _route_press(pad, KEY_LEFT, JOY_BUTTON_DPAD_LEFT)
	Engine.time_scale = 8.0
	_check(darkroom._dial.value < right, "ui_left moves the micrometer (%s → %s)" % [right, darkroom._dial.value])
	await _route_press(pad, KEY_B, JOY_BUTTON_X)
	_check(darkroom._blink.button_pressed, "Blink displays the reference plate")
	await _route_press(pad, KEY_Z, JOY_BUTTON_Y)
	_check(darkroom._zoom.button_pressed, "Loupe zooms the plate")
	var record := _caption_button(darkroom, L.t("v2.darkroom.viewer.record"))
	if not await _accept_control(pad, record):
		return false
	_check(sim.plates[0].read, "Records the first plate")
	value = darkroom._dial.value
	await _route_press(pad, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
	_check(darkroom._dial.value > value, "Right adjusts the micrometer after recording")
	var select_second: Button = darkroom._select_buttons[1]
	if not await _accept_control(pad, select_second):
		return false
	_check(darkroom._selected == 1, "Selects the second plate")
	value = darkroom._dial.value
	var reading_text: String = darkroom._dial_label.text
	await _route_press(pad, KEY_LEFT, JOY_BUTTON_DPAD_LEFT)
	var left: float = darkroom._dial.value
	_check(left < value and darkroom._dial_label.text != reading_text,
		"Left adjusts the micrometer with the second plate focused")
	await _route_press(pad, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
	right = darkroom._dial.value
	_check(right > left, "Right adjusts the micrometer with the second plate focused")
	_check(select_second.has_focus(), "Dial adjustment leaves focus on the second plate")
	if not await _accept_control(pad, record):
		return false
	_check(second_plate.read and is_equal_approx(sim.reading_value(second_plate), right),
		"Records the adjusted second reading")
	var include: CheckBox = darkroom._inclusions[0]
	if not await _accept_control(pad, include) or not await _route_dialogue(pad):
		return false
	_check(not include.button_pressed, "A focused checkbox excludes the measured plate")
	if not await _accept_control(pad, include):
		return false
	_check(include.button_pressed, "A focused checkbox includes the measured plate")
	if not await _accept_control(pad, _caption_button(darkroom, L.t("v2.darkroom.chart.lock"))) or not await _route_dialogue(pad):
		return false
	var wires := Judgment.telegram_choices()
	_check(root.gui_get_focus_owner() == _caption_button(darkroom, wires[0]), "Telegraph starts on the first cable")
	if not await _accept_control(pad, _caption_button(darkroom, wires[2])):
		return false
	var reason: String = Judgment.reasons_for(darkroom._sim)[1].text
	if not await _accept_control(pad, _caption_button(darkroom, reason)):
		return false
	if not _check(darkroom._telegram.id == "undecided" and darkroom._reason_id == "uncertain", "Telegraph selects a cable and reason"):
		return false
	if not await _accept_control(pad, darkroom._send):
		return false
	if not await _wait_for(func(): return _dialogue.active, "Telegram reply opens after sending") or not await _route_dialogue(pad):
		return false
	await _route_press(pad, KEY_ENTER, JOY_BUTTON_A)
	return _check(darkroom._stage == darkroom.Stage.EPILOGUE, "Sending the cable reaches London")


func _micrometer_holds(darkroom: Control, pad: bool) -> void:
	var dial: HSlider = darkroom._dial
	if not pad:
		var arrow := _route_event(false, KEY_RIGHT, JOY_BUTTON_INVALID) as InputEventKey
		arrow.pressed = true
		await _input_event(arrow)
		await create_timer(0.4).timeout
		_check(is_equal_approx(dial.value, dial.step), "Held keyboard arrow waits for key echo")
		arrow.echo = true
		await _input_event(arrow)
		_check(is_equal_approx(dial.value, 2.0 * dial.step), "Keyboard echo moves the micrometer one step")
		arrow.echo = false
		arrow.pressed = false
		await _input_event(arrow)
	else:
		var button := _route_event(true, KEY_NONE, JOY_BUTTON_DPAD_RIGHT)
		button.pressed = true
		var button_release := button.duplicate() as InputEvent
		button_release.pressed = false
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = 1.0
		var stick_release := InputEventJoypadMotion.new()
		stick_release.axis = JOY_AXIS_LEFT_X
		for input in [[button, button_release, "D-pad"], [stick, stick_release, "Left stick"]]:
			dial.value = 0.0
			Input.parse_input_event(input[0])
			Input.flush_buffered_events()
			var elapsed := 0.0
			while dial.value < 1.75 and elapsed < 3.0:
				await process_frame
				elapsed += root.get_process_delta_time()
			_check(dial.value >= 1.75, "%s hold reaches 1.75″ within 3 game seconds (%.2f″)" % [input[2], dial.value])
			var value := dial.value
			await _input_event(input[1])
			await create_timer(0.4).timeout
			_check(dial.value == value, "%s release stops the micrometer" % input[2])
	_check(dial.has_focus(), "Held horizontal input leaves focus on the micrometer")
	dial.value = 0.0


func _route_dialogue(pad: bool) -> bool:
	for i in 80:
		if not _dialogue.active:
			break
		await _route_press(pad, KEY_ENTER, JOY_BUTTON_A)
	return _check(not _dialogue.active, "Dialogue completes using the route device")


func _route_event(pad: bool, key: Key, button: JoyButton) -> InputEvent:
	if pad:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		return event
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	return event


func _route_press(pad: bool, key: Key, button: JoyButton, seconds := 0.0) -> void:
	await _press(_route_event(pad, key, button), seconds)


func _wait_for(ready: Callable, label: String, seconds := 8.0) -> bool:
	# Measure scene time so a host stall cannot use up the simulation budget.
	var elapsed := 0.0
	while not ready.call() and elapsed < seconds:
		await process_frame
		elapsed += root.get_process_delta_time() / Engine.time_scale
	return _check(ready.call(), label)


func _caption_button(scope: Node, caption: String) -> Button:
	for button: Button in scope.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text == caption:
			return button
	return null


func _accept_control(pad: bool, target: Control) -> bool:
	var focus := root.gui_get_focus_owner()
	if not _check(target != null and focus != null, "Target and starting focus are available"):
		return false
	var directions := [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]
	var buttons := [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN]
	var keys := [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]
	var paths := {focus: []}
	var pending: Array[Control] = [focus]
	while not pending.is_empty() and not paths.has(target):
		var current: Control = pending.pop_front()
		for i in directions.size():
			# The measurement desk links vertical focus and reserves horizontal input for the dial.
			if i in [0, 2] and (current is HSlider or not current.focus_neighbor_top.is_empty()):
				continue
			var next := current.find_valid_focus_neighbor(directions[i])
			if next != null and not paths.has(next):
				paths[next] = paths[current] + [i]
				pending.append(next)
	if not _check(paths.has(target), "Directional focus can reach " + target.text):
		return false
	for i: int in paths[target]:
		await _route_press(pad, keys[i], buttons[i])
	if not _check(target.has_focus(), "Focus reaches " + target.text):
		return false
	await _route_press(pad, KEY_ENTER, JOY_BUTTON_A)
	return true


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


func _deflection() -> bool:
	var desk: Control = _game._stage._desk
	var motion := GameSettings.reduced_motion
	GameSettings.reduced_motion = true
	if not await _route_dialogue(true) or not _check(desk._preview_row.is_visible_in_tree()
			and _dialogue._current.get("key") != "bet_1917", "Report with the speck returns to Plate 14 before the ledger"):
		GameSettings.reduced_motion = motion
		return false

	var references: Array[Vector2] = []
	for star: Vector2 in desk._stars:
		references.append(desk._plate_point(star))
	var row: HBoxContainer = desk._preview_row
	_check(row.get_child(0).text == L.t("v2.cambridge.deflection.stamp")
		and desk._detents.map(func(button: Button): return button.text) == ["0″", "0.87″", "1.75″"],
		"Plate 14 carries the localized scale stamp and three labeled detents")
	_check(_dot_positions(desk, references) == references, "Zero detent puts all 17 dots on their crosses")
	_check_empty_solar_disc(desk)
	await _key(KEY_RIGHT)
	_check(desk._detents[1].has_focus() and desk._preview_index == 0
		and desk._preview_prompt.text == L.t("v2.cambridge.deflection.keys"), "Arrow focuses Newton and switches to the keyboard prompt")
	var index: int = _game._audio._sfx_idx
	await _key(KEY_ENTER)
	_check(desk._preview_index == 1 and desk._preview_shift == 0.875 and desk._preview_tween == null,
		"Enter selects Newton and reduced motion snaps to 0.875″")
	_check(_deflection_tick(index), "Newton plays one brass tick")
	var half := _dot_positions(desk, references)
	_check_empty_solar_disc(desk)

	index = _game._audio._sfx_idx
	var click := InputEventMouseButton.new()
	click.position = desk._detents[2].get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)
	_check(desk._preview_index == 2 and desk._preview_shift == 1.75 and _deflection_tick(index),
		"Click selects Einstein at 1.75″ and plays one brass tick")
	_check_deflection_geometry(desk, references, half, _dot_positions(desk, references))
	_check_empty_solar_disc(desk)

	await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(desk._detents[1].has_focus() and desk._preview_index == 2
		and desk._preview_prompt.text == L.t("v2.cambridge.deflection.pad"), "D-pad moves focus and switches to the controller prompt")
	index = _game._audio._sfx_idx
	await _pad(JOY_BUTTON_A)
	_check(desk._preview_index == 1 and _deflection_tick(index), "A returns to Newton and plays one brass tick")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_A)
	_check(desk._preview_index == 2, "D-pad and A return to Einstein")
	GameSettings.reduced_motion = motion
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_A)
	if not _check(_dialogue.active and _dialogue._current.get("key") == "bet_1917",
			"Continue opens Ashby's ledger"):
		return false
	if _dialogue._revealing:
		await _key(KEY_E)
	await _key(KEY_2)
	return await _route_dialogue(true)


func _check_empty_solar_disc(desk: Control) -> void:
	var sun: Vector2 = desk._plate_point(desk.SUN_CENTER)
	var boundary: float = desk._solar_radius()
	var strokes: Dictionary = desk._preview_strokes()
	var clear := true
	for group: String in strokes:
		var points: PackedVector2Array = strokes[group]
		var stroke_radius := 1.5 if group == "glyphs" else (1.25 if group == "limb" else 1.0)
		for i in range(0, points.size(), 2):
			var nearest := Geometry2D.get_closest_point_to_segment(sun, points[i], points[i + 1])
			clear = clear and nearest.distance_to(sun) >= boundary + stroke_radius - 0.001
	_check(clear, "%s leaves the solar disc clear of every preview stroke" % desk._detents[desk._preview_index].text)


func _dot_positions(desk: Control, references: Array[Vector2]) -> Array[Vector2]:
	var dots: Array[Vector2] = []
	for reference in references:
		dots.append(desk._deflected_point(reference))
	return dots


func _deflection_tick(index: int) -> bool:
	var audio: Node = _game._audio
	return audio._sfx_idx == (index + 1) % audio._sfx_pool.size() and audio._sfx_pool[index].stream == audio._foley_bank.brass_tick


func _check_deflection_geometry(desk: Control, references: Array[Vector2], half: Array[Vector2], full: Array[Vector2]) -> void:
	var sun: Vector2 = desk._plate_point(desk.SUN_CENTER)
	var radii: Array[float] = []
	var products: Array[Vector2] = []
	var outward := true
	var doubled := true
	var gaps := {}
	for i in references.size():
		var radial := references[i] - sun
		var newton := half[i] - references[i]
		var einstein := full[i] - references[i]
		var radius := radial.length()
		outward = outward and newton.normalized().distance_to(radial.normalized()) < 0.001
		outward = outward and einstein.normalized().distance_to(radial.normalized()) < 0.001
		doubled = doubled and (einstein - newton * 2.0).length() < 0.001
		products.append(Vector2(newton.length(), einstein.length()) * radius)
		radii.append(radius)
		gaps[radius] = full[i].distance_to(half[i]) * 720.0 / desk.size.y
	_check(outward, "Both predictions move all 17 dots radially outward")
	_check(products.all(func(product: Vector2): return product.distance_to(products[0]) < 0.1),
		"Displacement times canvas radius is constant at each nonzero detent")
	_check(doubled, "Einstein's displacement is twice Newton's at every cross")
	radii.sort()
	_check(radii.slice(0, 3).all(func(radius: float): return gaps[radius] >= 12.0),
		"All three nearest stars separate by at least 12 px at 720p")


func _aim_loupe(desk: Control, target: Vector2) -> void:
	for component in 2:
		var axis := JOY_AXIS_RIGHT_X if component == 0 else JOY_AXIS_RIGHT_Y
		await _aim_axis(axis, func(): return desk._loupe_point[component], target[component], 3.0, 80.0)


func _aim_axis(axis: JoyAxis, position: Callable, target: float, tolerance: float, ramp: float) -> void:
	var remaining := target - float(position.call())
	# The game applies stick movement using frame delta.
	var elapsed := 0.0
	while absf(remaining) > tolerance and elapsed < 6.5:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = signf(remaining) * lerpf(0.5, 1.0, minf(absf(remaining) / ramp, 1.0))
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		elapsed += root.get_process_delta_time()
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
		var sim := Sim.new(77)
		sim.open_shutter(0.0)
		sim.accumulate(12.5, 0.0)
		sim.close_shutter()
		var station := preload("res://scenes/v2/desk_eclipse_station.tscn").instantiate() as Control
		viewport.add_child(station)
		station.start_station(sim, _game._audio, true)
		station._begin_totality()
		sim.drive_error = 0.0
		var darkroom := preload("res://scenes/v2/act3_darkroom.tscn").instantiate() as Control
		viewport.add_child(darkroom)
		darkroom._sim = sim
		darkroom._audio = _game._audio
		darkroom._show_develop()
		for pad in [false, true, false]:
			await _switch_prompt_family(viewport, pad)
			_check_prompt(desk._status, "v2.cambridge.lightbox.pad_align_prompt" if pad else
				"v2.cambridge.lightbox.align_prompt", 2)
			_check_prompt(station._drive_note, "v2.station.drive.pad" if pad else "v2.station.drive.keys", 1)
			_check_prompt(station._look_prompt, "v2.station.look.pad" if pad else "v2.station.look.keys", 1)
			_check_prompt(darkroom._prompt, "v2.darkroom.develop.pad" if pad else "v2.darkroom.develop.keys", 1)
		darkroom._show_measure()
		for pad in [true, false]:
			await _switch_prompt_family(viewport, pad)
			_check_prompt(darkroom._prompt, "v2.darkroom.measure.pad" if pad else "v2.darkroom.measure.keys", 1)
		darkroom.free()
		station.free()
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
		await _deflection_layout(desk, viewport)
		desk.free()
	viewport.free()
	GameSettings.text_scale = previous_scale
	L.apply(previous_locale)


func _deflection_layout(desk: Control, viewport: SubViewport) -> void:
	desk.open_deflection()
	var row: HBoxContainer = desk._preview_row
	for pixels in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		viewport.size = pixels
		for scale in [1.0, 1.2]:
			GameSettings.text_scale = scale
			GameSettings.refresh_fonts(self)
			for pad in [true, false]:
				await _switch_prompt_family(viewport, pad)
				var key := "v2.cambridge.deflection.pad" if pad else "v2.cambridge.deflection.keys"
				var bounds: Rect2 = desk._glass()
				var fits: bool = desk._preview_prompt.text == L.t(key)
				for control: Control in row.get_children():
					fits = fits and bounds.encloses(control.get_global_rect())
					fits = fits and is_equal_approx(control.get_global_rect().get_center().y, row.get_global_rect().get_center().y)
					fits = fits and control.autowrap_mode == TextServer.AUTOWRAP_OFF
					if control is Label:
						fits = fits and control.get_line_count() == 1 and control.get_visible_line_count() == 1
				_check(fits, "%s %s at %s× fits across Plate 14 (%s)" % [L.current(), pixels, scale, key])
	viewport.size = Vector2i(1280, 720)


func _switch_prompt_family(viewport: Viewport, pad: bool) -> void:
	var event: InputEvent
	if pad:
		var joy := InputEventJoypadButton.new()
		joy.pressed = true
		joy.button_index = JOY_BUTTON_RIGHT_STICK
		event = joy
	else:
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(640, 320)
		motion.relative = Vector2(5, 0)
		event = motion
	viewport.push_input(event, true)
	await process_frame
	await process_frame


func _check_prompt(label: Label, message: String, lines: int) -> void:
	var rect := Rect2(Vector2.ZERO, label.get_viewport().get_visible_rect().size)
	_check(label.text == L.t(message) and rect.encloses(label.get_global_rect())
		and label.get_line_count() == lines and label.get_visible_line_count() == lines,
		"%s %s fits at 1280×720 and text scale 1.2" % [L.current(), message])


func _voyage() -> void:
	for press in 60:
		if not _dialogue.active:
			break
		await _pad(JOY_BUTTON_A)
	if not await _arrive("interlude_voyage", "Cambridge completion mounts Voyage"):
		return
	_check(root.get_node("Story").bet_1917.pick == 1, "Previewing Einstein and signing Newton records pick 1 in Voyage")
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
