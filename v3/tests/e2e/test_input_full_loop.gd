extends SceneTree

var _pad := false
var _route := ""
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	Engine.max_fps = 60
	for route in [["en_US", false], ["zh_TW", false], ["en_US", true]]:
		_pad = route[1]
		_route = "%s %s" % [route[0], "pad" if _pad else "keyboard"]
		var passed_before := _passed
		var failed_before := _failed
		var path := OS.get_temp_dir().path_join("edd_input_%d_%d.cfg" % [OS.get_process_id(), _passed + _failed])
		var preferences := ConfigFile.new()
		preferences.set_value("audio", "master_db", 0.5)
		preferences.save(path)
		OS.set_environment("EDD_SETTINGS_PATH", path)
		OS.set_environment("EDD_LOCALE", route[0])
		await _journey()
		print("%s: %d passed, %d failed" % [_route, _passed - passed_before, _failed - failed_before])
		Engine.time_scale = 1.0
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path.get_basename() + "_progress.cfg")
	print("Input full loop: %d passed, %d failed" % [_passed, _failed])
	quit(int(_failed != 0))


func _journey() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var director := current_scene
	director.fade_seconds = 0.025
	director.card_seconds = 0.1
	var begin := director.get_node("%Begin")
	_expect(root.gui_get_focus_owner() == begin, "New Game starts focused")
	_expect(L.current() == ("zh_TW" if _route.begins_with("zh_TW") else "en"), "requested locale is active")
	await _screen("Title")
	_press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	_expect(root.gui_get_focus_owner() != begin, "Down leaves New Game")
	_press(KEY_UP, JOY_BUTTON_DPAD_UP)
	_expect(root.gui_get_focus_owner() == begin, "Up returns to New Game")
	_press(KEY_ENTER, JOY_BUTTON_A)
	if not await _arrive(0):
		return

	_accept()
	_expect(root.get_camera_3d().name == &"ArmLength", "Cambridge approaches the instrument")
	await _screen("Cambridge desk")
	_accept()
	_expect(root.get_camera_3d().name == &"Slit", "Cambridge looks through the dome slit")
	var dome: Node = director.active_scene
	Engine.time_scale = 30.0
	var opened := await _until(func() -> bool: return dome.opening_progress >= 1.0, "Cambridge shutter opens")
	Engine.time_scale = 1.0
	if not opened:
		return
	_accept()
	await _screen("Cambridge observation")
	_expect(not director._act_next.disabled, "observing Hyades unlocks Voyage")
	_accept()
	if not await _arrive(1):
		return

	var voyage: Node = director.active_scene
	if not _pad:
		_press(KEY_TAB, JOY_BUTTON_DPAD_DOWN)
	_press(KEY_TAB, JOY_BUTTON_DPAD_DOWN)
	_expect(root.gui_get_focus_owner() == voyage.get_node("HUD/Controls/ChartAction"),
		"navigation reaches the chart")
	_accept()
	await _screen("Voyage dividers")
	_expect(voyage._step == 1, "Voyage measures on the chart")
	_accept()
	await _screen("Voyage measurement")
	_expect(not director._act_next.disabled, "the chart measurement unlocks Príncipe")
	_accept()
	if not await _arrive(2):
		return

	if not await _pause_and_settings():
		return
	var principe: Node = director.active_scene
	Engine.time_scale = 45.0
	var totality := await _until(func() -> bool: return principe._clock >= 0.0, "second contact arrives")
	Engine.time_scale = 1.0
	if not totality:
		return
	_accept()
	await _screen("Príncipe exposure")
	_expect(principe._dark_slide.position != principe._slide_rest,
		"confirm at totality withdraws the dark slide")
	_accept()
	_expect(principe.plate_exposure_seconds > 0.0 and principe._dark_slide.position == principe._slide_rest,
		"confirm seats the slide and records the glass plate exposure")
	Engine.time_scale = 65.0
	var contact := await _until(func() -> bool: return not director._act_next.disabled, "third contact unlocks Darkroom")
	Engine.time_scale = 1.0
	if not contact:
		return
	_accept()
	if not await _arrive(3):
		return
	if not await _bench():
		return

	_accept()
	if not await _arrive(4):
		return
	_accept()
	if not await _until(func() -> bool: return director.phase == director.Phase.CODA, "London seats its slide and opens the ending"):
		return
	await _screen("London ending")
	var board: Label3D = director.active_scene.get_node("Board/Results")
	_expect(board.text.get_slice("\n", 4).contains("1.57″") and director.state.journey_completed,
		"London shows the player's reading and completes the expedition")
	_accept()
	if await _until(func() -> bool: return director.phase == director.Phase.TITLE, "Return to Title"):
		await _screen("Returned title")
		_expect(root.gui_get_focus_owner() == director.get_node("%Continue"), "Continue is focused")


func _arrive(index: int) -> bool:
	var director := current_scene
	# One 10 s intertitle budget, counted from the handoff: New Game's start, or the journal's Close.
	var start := get_frame()
	if await _close_journal_between_acts(director, index):
		start = get_frame()
	if director.phase == director.Phase.INTERLUDE:
		var left := maxf(10.0 - float(get_frame() - start) / Engine.max_fps, 0.0)
		if await _until(func() -> bool: return director.get_node("%PreviewCard").visible, "Act %d intertitle" % (index + 1), left):
			await _screen("Act %d intertitle" % (index + 1), false)
	if not await _until(func() -> bool:
			return director.phase == director.Phase.ACT and director.current_act == index,
			"Act %d opens" % (index + 1), 45.0):
		printerr("Director phase %d, current Act %d" % [director.phase, director.current_act + 1])
		return false
	await _screen("Act %d entry" % (index + 1))
	return true


func _pause_and_settings() -> bool:
	var before_focus := root.gui_get_focus_owner()
	_press(KEY_ESCAPE, JOY_BUTTON_START)
	var resume := current_scene.find_child("PauseResume", true, false) as Button
	if not _expect(resume != null and resume.is_visible_in_tree() and resume.has_focus(), "pause focuses Resume"):
		return false
	await _screen("Pause")
	_press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	_accept()
	var settings := current_scene.get_node_or_null("SettingsCase")
	if not _expect(settings != null, "pause opens the Settings Case"):
		return false
	await _screen("Settings", false)
	_expect(settings._rims[0].material_override == settings._selected_brass, "Settings highlights the focused slider")
	var volume: float = GameSettings.volumes.Master
	var motion := GameSettings.reduced_motion
	if _pad:
		_press(KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
		_expect(is_equal_approx(GameSettings.volumes.Master, volume + 0.05), "D-pad adjusts the Settings slider")
		volume = GameSettings.volumes.Master
		_axis(-0.8)
		for frame in 30:
			await process_frame
		_axis(0.0)
		var plain_step: float = volume - GameSettings.volumes.Master
		volume = GameSettings.volumes.Master
		_button(JOY_BUTTON_RIGHT_SHOULDER, true)
		_axis(-0.8)
		for frame in 30:
			await process_frame
		var fine_step: float = volume - GameSettings.volumes.Master
		_expect(plain_step > 0.0 and fine_step > 0.0 and fine_step < plain_step
			and absf(fine_step - plain_step * (0.10 / 0.50)) <= 0.01,
			"the shoulder modifier scales the stick step by the configured 0.10 / 0.50 ratio")
		_axis(0.0)
		_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	else:
		_key(KEY_SHIFT, true)
		_key(KEY_RIGHT, true, true)
		_key(KEY_RIGHT, false, true)
		_key(KEY_SHIFT, false)
		_expect(is_equal_approx(GameSettings.volumes.Master, volume + 0.01), "Shift fine-adjusts the Settings slider")
	for index in 4:
		_press(KEY_TAB, JOY_BUTTON_DPAD_DOWN)
	_accept()
	_expect(GameSettings.reduced_motion != motion, "Settings toggle changes by input")
	await _screen("Settings after changes", false)
	if not _pad:
		_press(KEY_TAB, JOY_BUTTON_DPAD_DOWN)
		_press(KEY_TAB, JOY_BUTTON_DPAD_DOWN)
		_expect(root.gui_get_focus_owner() == settings.get_node("HUD/Close"), "Tab reaches the Settings Close button")
	_press(KEY_ESCAPE, JOY_BUTTON_B)
	if not await _until(func() -> bool: return current_scene.get_node_or_null("SettingsCase") == null, "Settings closes"):
		return false
	_expect(resume.is_visible_in_tree() and root.gui_get_focus_owner() != null, "Settings returns focus to pause")
	_press(KEY_ESCAPE, JOY_BUTTON_B)
	_expect(not resume.is_visible_in_tree() and root.gui_get_focus_owner() == before_focus,
		"unpausing restores the previous Act III focus")
	return true


func _bench() -> bool:
	var director := current_scene
	var bench: Node = director.active_scene.get_node("BenchMount/Bench")
	var drum: Node = bench.get_node("Attachments/ComparatorBase/Comparator")
	for pose in [&"Bench", &"Drum", &"Eyepiece"]:
		_press(KEY_TAB, JOY_BUTTON_DPAD_DOWN)
		_accept()
		var ready := func() -> bool:
			return bench._lifted and not bench._moving and not bench._busy and bench.POSES[bench._pose] == pose
		if not await _until(ready, "Darkroom reaches " + pose):
			return false
		await _screen("Darkroom " + pose)

	if _pad:
		var previous: int = drum.setting_steps
		_button(JOY_BUTTON_LEFT_SHOULDER, true)
		_axis(0.8)
		var turned := await _until(func() -> bool: return drum.setting_steps > previous, "stick turns the drum")
		_axis(0.0)
		_button(JOY_BUTTON_LEFT_SHOULDER, false)
		if not turned:
			return false
	for index in absi(15 - drum.setting_steps):
		var go_right: bool = drum.setting_steps < 15
		_press(KEY_RIGHT if go_right else KEY_LEFT, JOY_BUTTON_DPAD_RIGHT if go_right else JOY_BUTTON_DPAD_LEFT)
	_expect(drum.blink_armed, "centring the eclipse plate arms the blink lever")
	_press(KEY_TAB, JOY_BUTTON_DPAD_DOWN)
	_accept()
	_expect(drum.blink_state, "Darkroom blinks to the reference plate")
	await _screen("Darkroom reference plate")
	for index in absi(drum.setting_steps):
		var go_right: bool = drum.setting_steps < 0
		_press(KEY_RIGHT if go_right else KEY_LEFT, JOY_BUTTON_DPAD_RIGHT if go_right else JOY_BUTTON_DPAD_LEFT)
	_expect(director.state.deflection_arcsec is float and is_equal_approx(director.state.deflection_arcsec, 1.57),
		"centring the reference saves the real comparator reading")
	if not await _until(func() -> bool: return bench.POSES[bench._pose] == &"Ledger" and not bench._moving,
			"the comparator opens the ledger"):
		return false
	await _screen("Darkroom ledger")
	return true


func _screen(name_: String, needs_focus := true) -> void:
	await process_frame
	await process_frame
	var focused := root.gui_get_focus_owner()
	if needs_focus:
		_expect(focused != null and focused.is_visible_in_tree() and focused.focus_mode == Control.FOCUS_ALL,
			name_ + " has keyboard and pad focus")
	for node in current_scene.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var interactive := control is BaseButton or control is Range or control.has_method("_gui_input") 			or not control.get_signal_connection_list(&"gui_input").is_empty()
		if interactive and control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			_expect(control.focus_mode == Control.FOCUS_ALL, "%s is not mouse-only: %s" % [name_, control.get_path()])
		if control is Label and not control.text.is_empty():
			_check_glyphs(control.text, control.get_theme_font("font"), name_, control)
			var longest := 0.0
			for line in control.text.split("\n"):
				longest = maxf(longest, control.get_theme_font("font").get_string_size(line,
					HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x)
			_expect(control.get_line_count() == control.get_visible_line_count()
				and (control.autowrap_mode != TextServer.AUTOWRAP_OFF or longest <= control.size.x + 1.0)
				and control.get_viewport_rect().grow(1.0).encloses(control.get_global_rect()),
				"%s label fits its rect: %s" % [name_, control.text])
		elif control is RichTextLabel and not control.text.is_empty():
			_check_glyphs(control.get_parsed_text(), control.get_theme_font("normal_font"), name_, control)
			_expect(control.get_content_width() <= control.size.x + 1.0 and control.get_content_height() <= control.size.y + 1.0,
				"%s rich label fits its rect: %s" % [name_, control.get_parsed_text()])
		elif control is Button and not control.text.is_empty():
			_check_glyphs(control.text, control.get_theme_font("font"), name_, control)
	for node in current_scene.find_children("*", "Label3D", true, false):
		var label := node as Label3D
		if label.is_visible_in_tree() and not label.text.is_empty():
			_check_glyphs(label.text, label.font if label.font else ThemeDB.fallback_font, name_, label)


func _check_glyphs(words: String, font: Font, screen: String, node: Node) -> void:
	var missing := []
	for character in words:
		if not character in ["\n", "\r", "\t"] and not font.has_char(character.unicode_at(0)) and not character in missing:
			missing.append(character)
	_expect(missing.is_empty(), "%s %s has missing glyphs %s in %s" % [screen, node.get_path(), missing, words])


func _accept() -> void:
	_press(KEY_SPACE, JOY_BUTTON_A)


func _press(key: Key, pad: JoyButton) -> void:
	if _pad:
		_button(pad, true)
		_button(pad, false)
	else:
		_key(key, true)
		_key(key, false)


func _key(key: Key, pressed: bool, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = pressed
	event.shift_pressed = shift
	_send(event)


func _button(index: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	_send(event)


func _axis(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _until(predicate: Callable, label: String, seconds := 10.0) -> bool:
	# Count game frames so synchronous asset loads don't consume the input deadline.
	var deadline := get_frame() + roundi(seconds * Engine.max_fps)
	while not predicate.call() and get_frame() < deadline:
		await process_frame
	return _expect(predicate.call(), label)


func _expect(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL %s: %s" % [_route, label])
	return condition


func _close_journal_between_acts(director: Node, index: int) -> bool:
	# #1340 option A: Continue opens the finished act's journal; Close reaches the next act.
	# Stop at the destination's intertitle too, so its card checks still run (New Game opens no journal).
	# Returns true when a journal was closed, so the caller restarts its intertitle budget there.
	await _until(func() -> bool:
			return director.has_node("ExpeditionJournal") or (director.current_act == index
				and director.phase in [director.Phase.INTERLUDE, director.Phase.PREVIEW, director.Phase.ACT]),
			"Act %d handoff or journal" % (index + 1))
	var book := director.get_node_or_null("ExpeditionJournal")
	if book and book.is_open:
		book.close_journal()
		return true
	return false
