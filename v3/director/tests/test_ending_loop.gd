extends SceneTree

const SaveState := preload("res://v3/director/scripts/save_state.gd")
const ACTS := ["act1_cambridge", "act2_voyage", "act3_principe", "act4_darkroom", "act5_london"]
const MEASUREMENT := 1.684
const FRAMES := [Vector2i(1920, 1080), Vector2i(1600, 1200)]

var _checks := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	OS.set_environment("EDD_LOCALE", "en")
	if "--resume" in args:
		await _launch()
		_expect(root.gui_get_focus_owner() == current_scene.get_node("%Continue"),
			"a saved launch immediately focuses Continue")
		if _failed:
			quit(1)
			return
		await _check_title_layout()
		_press(JOY_BUTTON_A, true)
		await _wait_for_act(4)
		var board := current_scene.active_scene.get_node("Board/Results") as Label3D
		_expect(board.text.is_empty(),
			"Continue starts London before the slide is seated")
		_press(JOY_BUTTON_A, true)
		_expect(board.text.get_slice("\n", 4) == "Your measurement (plate W)  1.68″",
			"the measurement survives relaunch")
		_press(JOY_BUTTON_A, true)
		await _wait_for_title()
		_expect(root.gui_get_focus_owner() == current_scene.get_node("%Continue"),
			"pad accept returns to title and focuses Continue")
		_press(JOY_BUTTON_DPAD_LEFT, true)
		_press(JOY_BUTTON_A, true)
		await _wait_for_act(0)
		_expect(current_scene.state.deflection_arcsec == null and current_scene.state.unlocked_act == 0,
			"New Game starts fresh after a completed expedition")
	else:
		await _test_loop()
	print("Ending loop: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed else 0)


func _test_loop() -> void:
	var settings := OS.get_temp_dir().path_join("eddington_ending_%d.cfg" % OS.get_process_id())
	OS.set_environment("EDD_SETTINGS_PATH", settings)
	await _launch()
	var director := current_scene
	var begin := director.get_node("%Begin") as Button
	var resume := director.get_node_or_null("%Continue") as Button
	_expect(resume != null and resume.disabled and root.gui_get_focus_owner() == begin,
		"fresh profile disables Continue and focuses New Game")
	if resume == null:
		DirAccess.remove_absolute(settings)
		return
	await _check_title_layout()

	_press(KEY_ENTER)
	for index in range(ACTS.size()):
		await _wait_for_act(index)
		if index == 4:
			break
		if index == 3:
			var optics: Node = director.active_scene.get_node("BenchMount/Bench/Rig/Camera3D/OpticalComparison")
			optics.emit_signal("comparison_measured", 0, 10, MEASUREMENT)
		else:
			var bus := director.active_scene.get_node("EpicEventBus") as EpicEventBus
			bus.complete_act((index + 1) as EpicEventBus.Act, {})
		_press(KEY_ENTER)

	_press(KEY_ENTER)
	var coda := director.get_node("%Coda") as Label
	var board := director.active_scene.get_node("Board/Results") as Label3D
	_expect(board.text.get_slice("\n", 4) == "Your measurement (plate W)  1.68″",
		"London echoes the actual Act IV reading to two decimals")
	_expect(coda.visible and coda.modulate.a == 1.0 and coda.text.get_slice_count("\n") in [1, 2, 3],
		"the coda appears as a cut with reduced motion")
	_expect((root.gui_get_focus_owner() as Button).text == "Return to Title",
		"keyboard reaches the coda's Return to Title")
	await _check_coda_layout(coda)
	_press(KEY_ENTER)
	await _wait_for_title()
	_expect(root.gui_get_focus_owner() == resume and not resume.disabled,
		"Return to Title focuses Continue")
	await _check_title_layout()

	var output: Array = []
	var status := OS.execute(OS.get_executable_path(), ["--headless", "--path", ".",
		"--script", get_script().resource_path, "--", "--resume"], output, true)
	_expect(status == 0, "a new process resumes at the start of the last act: %s" % str(output))

	# A distinct profile takes the existing unlocked-act route without a plate W reading.
	var blank := settings.get_basename() + "_blank.cfg"
	OS.set_environment("EDD_SETTINGS_PATH", blank)
	SaveState.new(blank).unlock_act(4)
	await _launch()
	director = current_scene
	await director.enter_act(4)
	_press(JOY_BUTTON_A, true)
	board = director.active_scene.get_node("Board/Results")
	_expect(board.text.get_slice_count("\n") == 5 and board.text.get_slice("\n", 4).is_empty(),
		"London leaves the player reading line blank when no measurement exists")
	_expect((root.gui_get_focus_owner() as Button).text == "Return to Title",
		"pad reaches the coda's Return to Title")
	_press(JOY_BUTTON_B, true)
	await _wait_for_title()
	_expect(root.gui_get_focus_owner() == director.get_node("%Continue"),
		"pad cancel returns to title and focuses Continue")
	for path in [settings, blank]:
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path.get_basename() + "_progress.cfg")


func _check_title_layout() -> void:
	var director := current_scene
	var resume := director.get_node("%Continue") as Button
	for frame: Vector2i in FRAMES:
		root.size = frame
		for locale in ["en", "zh_TW"]:
			director.set_locale(locale)
			await process_frame
			await process_frame
			var controls := _visible_menu_controls(director._options)
			var context := "%s at %s (Continue disabled: %s)" % [locale, frame, resume.disabled]
			_expect(controls.has(resume), "Continue is drawn in " + context)
			var collisions: Array[String] = []
			for first in controls.size():
				for second in range(first + 1, controls.size()):
					if controls[first].get_global_rect().intersects(controls[second].get_global_rect()):
						collisions.append("%s / %s" % [controls[first].text, controls[second].text])
			_expect(collisions.is_empty(), "title controls are separate in %s: %s" % [context, collisions])
	director.set_locale("en")


func _visible_menu_controls(parent: Control) -> Array[Control]:
	var result: Array[Control] = []
	for child: Control in parent.get_children():
		if not child.is_visible_in_tree():
			continue
		if child is Button or child is Label:
			result.append(child)
		result.append_array(_visible_menu_controls(child))
	return result


func _check_coda_layout(coda: Label) -> void:
	var ledger := current_scene.active_scene.get_node("HUD/Caption") as Label
	for frame: Vector2i in FRAMES:
		root.size = frame
		for locale: String in SaveState.LOCALES:
			current_scene.set_locale(locale)
			await process_frame
			await process_frame
			var safe := Rect2(Vector2.ZERO, Vector2(frame)).grow(-48.0)
			var rect := root.get_stretch_transform() * coda.get_global_rect()
			_expect(safe.encloses(rect), "coda stays 48 px inside %s at %s: %s" % [frame, locale, rect])
			var coda_face := coda.get_theme_font("font") as FontVariation
			var ledger_face := ledger.get_theme_font("font") as FontVariation
			_expect(coda_face != null and ledger_face != null and coda_face.base_font == ledger_face.base_font
				and (locale == "en" or coda_face.fallbacks == [V2Palette.NOTO_SERIF])
				and coda.get_theme_font_size("font_size") == GameSettings.fs(24),
				"coda uses the London caption face at its existing size in " + locale)
	current_scene.set_locale("en")


func _launch() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	current_scene.fade_seconds = 0.01
	current_scene.card_seconds = 0.01
	current_scene.set_reduced_motion(true)


func _wait_for_act(index: int) -> void:
	var director := current_scene
	await _close_journal_between_acts(director, index)
	while director.phase == director.Phase.INTERLUDE:
		await process_frame
	_expect(director.current_act == index and director.phase == director.Phase.ACT
		and ACTS[index] in director.active_scene.scene_file_path,
		"the configured entry point reaches Act %d" % (index + 1))


func _wait_for_title() -> void:
	while current_scene.phase == current_scene.Phase.INTERLUDE:
		await process_frame
	_expect(current_scene.phase == current_scene.Phase.TITLE and current_scene.active_scene == null,
		"the director returns to title and dismisses London")


func _press(code: int, pad := false) -> void:
	var event: InputEvent
	if pad:
		event = InputEventJoypadButton.new()
		event.button_index = code
	else:
		event = InputEventKey.new()
		event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failed += 1
		printerr("FAIL: " + label)


func _close_journal_between_acts(director: Node, index: int) -> void:
	# #1340 option A: Continue opens the finished act's journal; Close reaches the next act.
	# Stop at the destination's intertitle too, so its card checks still run (New Game opens no journal).
	while not director.has_node("ExpeditionJournal") and not (director.current_act == index
			and director.phase in [director.Phase.INTERLUDE, director.Phase.PREVIEW, director.Phase.ACT]):
		await process_frame
	var book := director.get_node_or_null("ExpeditionJournal")
	if book and book.is_open:
		book.close_journal()
