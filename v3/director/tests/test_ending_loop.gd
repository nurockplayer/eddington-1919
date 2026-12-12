extends SceneTree

const SaveState := preload("res://v3/director/scripts/save_state.gd")
const ACTS := ["act1_cambridge", "act2_voyage", "act3_principe", "act4_darkroom", "act5_london"]
const MEASUREMENT := 1.684

var _checks := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	OS.set_environment("EDD_LOCALE", "en")
	if "--resume" in args:
		await _launch()
		_press(JOY_BUTTON_DPAD_RIGHT, true)
		_expect(root.gui_get_focus_owner() == current_scene.get_node("%Continue"),
			"the pad reaches the saved game's Continue on relaunch")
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
	_press(KEY_ENTER)
	await _wait_for_title()
	_expect(root.gui_get_focus_owner() == resume and not resume.disabled,
		"Return to Title focuses Continue")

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


func _launch() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	current_scene.fade_seconds = 0.01
	current_scene.card_seconds = 0.01
	current_scene.set_reduced_motion(true)


func _wait_for_act(index: int) -> void:
	var director := current_scene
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
