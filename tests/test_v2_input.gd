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
		await _voyage()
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
	await _pad(JOY_BUTTON_START)
	await _pad(JOY_BUTTON_A)
	_check(_dialogue.is_log_open() and not _game._paused and _dialogue._answers.is_empty(),
		"Start and A leave the log and underlying choice in place")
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


func _voyage() -> void:
	for line in 12:
		if not _dialogue.active:
			break
		await _key(KEY_E)
	if not _check(not _dialogue.active, "Cambridge dialogue finishes before entering Voyage"):
		return
	# Enter via Cambridge's completion signal. Lightbox input is a later pass.
	_game._stage.act_finished.emit(1)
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


func _press(event: InputEvent) -> void:
	event.pressed = true
	await _input_event(event)
	var release := event.duplicate() as InputEvent
	release.pressed = false
	await _input_event(release)


func _stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	await _input_event(event)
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
