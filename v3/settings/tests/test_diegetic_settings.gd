extends SceneTree

const CASE := preload("res://v3/settings/scenes/settings_case.tscn")
const BUSES := ["Master", "Music", "SFX"]
const RIMS := ["MasterRim", "AmbienceRim", "FoleyRim", "LanguageRim", "ReducedMotionRim", "TextScaleRim"]
const PATH_ENV := "EDD_SETTINGS_PATH"
const TRANSITION_TIMEOUT_MS := 2000

var case: Node3D
var settings_path := "user://v3_settings_case_test_%d.cfg" % OS.get_process_id()
var checks := 0
var failures := 0
var closes := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.set_environment(PATH_ENV, settings_path)
	GameSettings.volumes = {"Master": 0.65, "Music": 0.5, "SFX": 0.8}
	GameSettings.language = "en"
	GameSettings.text_scale = 1.0
	GameSettings.reduced_motion = false
	check(GameSettings.save_settings() == OK, "seed isolated GameSettings")
	GameSettings.volumes = {"Master": 1.0, "Music": 1.0, "SFX": 1.0}

	case = CASE.instantiate()
	root.add_child(case)
	var dolly := case.get_node("Dolly") as Node3D
	case.case_closed.connect(func(): closes += 1)
	check(case.is_case_open(), "instancing opens the case")
	check_bus_volumes([0.65, 0.5, 0.8], "opening loads settings")
	if failures:
		finish()
		return

	for index in BUSES.size():
		check_focus(index, "keyboard")
		key(KEY_LEFT)
		var expected := [0.65, 0.5, 0.8]
		for changed in range(index + 1):
			expected[changed] -= 0.05
		check_bus_volumes(expected, "keyboard turns %s" % BUSES[index])
		key(KEY_DOWN)

	var label := case.get_node("Dolly/Labels/Master") as Label3D
	check_focus(3, "keyboard")
	check(label.text == "Master", "case starts with English labels")
	for pair in [["ja", "マスター"], ["zh_TW", "主音量"], ["ko", "마스터"], ["en", "Master"]]:
		key(KEY_ENTER)
		check(GameSettings.language == pair[0] and L.current() == pair[0] and label.text == pair[1],
			"%s relabels the existing case immediately" % pair[0])
		check_focus(3, "language change")
	key(KEY_RIGHT)
	key(KEY_RIGHT)
	key(KEY_DOWN)
	check_focus(4, "keyboard")
	key(KEY_ENTER)
	check(GameSettings.reduced_motion, "keyboard toggles reduced motion")
	key(KEY_DOWN)
	check_focus(5, "keyboard")
	key(KEY_ENTER)
	check(GameSettings.text_scale == 1.2 and label.font_size == GameSettings.fs(48),
		"keyboard setting scales the case labels immediately")
	key(KEY_DOWN)
	check_focus(0, "keyboard wraps")
	key(KEY_UP)
	check_focus(5, "keyboard wraps backwards")
	key(KEY_ESCAPE)
	check(not case.is_case_open() and closes == 1, "keyboard back closes the reduced-motion case")

	case.open_case()
	for index in BUSES.size():
		check_focus(index, "pad")
		pad(JOY_BUTTON_DPAD_RIGHT)
		var expected := [0.6, 0.45, 0.75]
		for changed in range(index + 1):
			expected[changed] += 0.05
		check_bus_volumes(expected, "pad turns %s" % BUSES[index])
		pad(JOY_BUTTON_DPAD_DOWN)
	check_focus(3, "pad")
	pad(JOY_BUTTON_A)
	check(GameSettings.language == "ko" and label.text == "마스터", "pad confirms the language selector")
	pad(JOY_BUTTON_DPAD_DOWN)
	check_focus(4, "pad")
	pad(JOY_BUTTON_A)
	check(not GameSettings.reduced_motion, "pad confirms the reduced-motion switch")
	pad(JOY_BUTTON_DPAD_DOWN)
	check_focus(5, "pad")
	pad(JOY_BUTTON_A)
	check(GameSettings.text_scale == 0.85, "pad confirms the caption scale lever")
	pad(JOY_BUTTON_DPAD_DOWN)
	check_focus(0, "pad wraps")
	pad(JOY_BUTTON_DPAD_UP)
	check_focus(5, "pad wraps backwards")
	pad(JOY_BUTTON_B)
	await wait_for_transition(func(): return closes == 2)
	check(not case.is_case_open() and not dolly.visible and closes == 2,
		"pad back closes the animated case")

	case.open_case()
	await wait_for_transition(func(): return dolly.position == Vector3.ZERO)
	root.notify_mouse_entered()
	var camera := case.get_node("Camera3D") as Camera3D
	var music := camera.unproject_position(Vector3(0, 0.103, -0.088))
	mouse(MOUSE_BUTTON_WHEEL_DOWN, music)
	check_bus_volumes([0.65, 0.45, 0.8], "mouse turns Music")
	check_focus(1, "mouse")
	mouse(MOUSE_BUTTON_LEFT, camera.unproject_position(Vector3(-0.153, 0.0781, 0.119)))
	check(GameSettings.language == "ja", "mouse selects the Japanese detent")
	mouse(MOUSE_BUTTON_LEFT, camera.unproject_position(Vector3(0.253, 0.106, 0.156)))
	check(GameSettings.text_scale == 1.2, "mouse selects the 1.2 scale detent")
	mouse(MOUSE_BUTTON_LEFT, camera.unproject_position(Vector3(0.03, 0.106, 0.139)))
	check(GameSettings.reduced_motion, "mouse toggles reduced motion")
	var stored := ConfigFile.new()
	for starting in [false, true]:
		for target in [false, true]:
			GameSettings.reduced_motion = starting
			check(GameSettings.save_settings() == OK, "seed reduced motion %s" % starting)
			var name := "On" if target else "Off"
			var detent := case.get_node("Dolly/Labels/" + name) as Label3D
			var point := camera.unproject_position(detent.global_position)
			for click in range(1, 3):
				mouse(MOUSE_BUTTON_LEFT, point)
				mouse(MOUSE_BUTTON_LEFT, point, false)
				check(stored.load(settings_path) == OK and stored.get_value("ui", "reduced_motion") == target,
					"%s click %d from %s saves %s" % [name, click, starting, target])
	for detent in [["SmallScale", 0.85], ["NormalScale", 1.0], ["LargeScale", 1.2]]:
		var scale_label := case.get_node("Dolly/Labels/" + detent[0]) as Label3D
		var point := camera.unproject_position(scale_label.global_position)
		for click in range(1, 3):
			mouse(MOUSE_BUTTON_LEFT, point)
			mouse(MOUSE_BUTTON_LEFT, point, false)
			check(stored.load(settings_path) == OK and stored.get_value("ui", "text_scale") == detent[1],
				"%s click %d saves %s" % [detent[0], click, detent[1]])
	for detent in [["EN", "en"], ["繁中", "zh_TW"], ["한국어", "ko"], ["日本語", "ja"]]:
		var language_label := case.find_child(detent[0], true, false) as Node3D
		var point := camera.unproject_position(language_label.global_position)
		for click in range(1, 3):
			mouse(MOUSE_BUTTON_LEFT, point)
			mouse(MOUSE_BUTTON_LEFT, point, false)
			check(stored.load(settings_path) == OK and stored.get_value("ui", "language") == detent[1],
				"%s click %d saves %s" % [detent[0], click, detent[1]])
	var close_button := case.get_node("HUD/Close") as Button
	await process_frame
	var close_point := close_button.get_global_rect().get_center()
	mouse(MOUSE_BUTTON_LEFT, close_point)
	mouse(MOUSE_BUTTON_LEFT, close_point, false)
	check(not case.is_case_open() and not dolly.visible and closes == 3, "mouse closes the case")

	case.free()
	case = null
	GameSettings.volumes = {"Master": 1.0, "Music": 1.0, "SFX": 1.0}
	GameSettings.language = "en"
	GameSettings.reduced_motion = false
	GameSettings.text_scale = 1.0
	GameSettings.load_settings()
	check(GameSettings.volumes == {"Master": 0.65, "Music": 0.45, "SFX": 0.8},
		"GameSettings reload restores all three volumes")
	check(GameSettings.language == "ja" and GameSettings.reduced_motion and GameSettings.text_scale == 1.2,
		"GameSettings reload restores language, reduced motion and caption scale")
	await check_stick_disconnect()
	finish()


func check_stick_disconnect() -> void:
	case = CASE.instantiate()
	root.add_child(case)
	var device := 2
	Input.joy_connection_changed.emit(device, true)
	var starting: float = GameSettings.volumes.Master
	stick(device, -1.0)
	for frame in 12:
		await process_frame
	var at_disconnect: float = GameSettings.volumes.Master
	check(at_disconnect > 0.0 and at_disconnect < starting, "held stick moves Master before disconnect")

	Input.joy_connection_changed.emit(device, false)
	await process_frame
	check(GameSettings.volumes.Master == at_disconnect, "Master holds on the next frame")
	for frame in 120:
		await process_frame
	check(GameSettings.volumes.Master == at_disconnect, "a disconnected stick leaves Master unchanged")
	var stored := ConfigFile.new()
	check(stored.load(settings_path) == OK and stored.get_value("audio", "master_db") == at_disconnect,
		"Master on disk matches its value at disconnect")

	Input.joy_connection_changed.emit(device, true)
	stick(device, 1.0)
	for frame in 12:
		await process_frame
	check(GameSettings.volumes.Master > at_disconnect, "a reconnected stick adjusts Master again")
	stick(device, 0.0)


func stick(device: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	root.push_input(event)


func wait_for_transition(completed: Callable) -> void:
	# A SceneTree timer can time out before the tween is processed on the same frame.
	var deadline := Time.get_ticks_msec() + TRANSITION_TIMEOUT_MS
	while not completed.call() and Time.get_ticks_msec() < deadline:
		await process_frame


func check_bus_volumes(expected: Array, action: String) -> void:
	for index in BUSES.size():
		var bus := AudioServer.get_bus_index(BUSES[index])
		check(bus >= 0 and is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(expected[index])),
			"%s: %s bus is at %s" % [action, BUSES[index], expected[index]])


func check_focus(index: int, action: String) -> void:
	var highlighted: Array[String] = []
	for rim: String in RIMS:
		var mesh := case.find_child(rim, true, false) as MeshInstance3D
		if mesh.material_override:
			highlighted.append(rim)
	check(highlighted == [RIMS[index]], "%s focus is %s" % [action, RIMS[index]])


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)


func pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)


func mouse(button: MouseButton, position: Vector2, pressed := true) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", message)


func finish() -> void:
	if case:
		case.free()
	check(DirAccess.remove_absolute(settings_path) == OK, "remove isolated settings")
	print("Diegetic settings: %d/%d passed" % [checks - failures, checks])
	quit(1 if failures else 0)
