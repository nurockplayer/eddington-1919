extends SceneTree

const SCENE := "res://v3/settings/scenes/settings_case.tscn"
const VOLUMES := ["Master", "Ambience", "Foley"]
const LOCALES := ["en", "ja", "zh_TW", "ko"]

class IncompleteSaveCase extends "res://v3/settings/settings_case_controller.gd":
	func _stage_preferences(_config: ConfigFile, temporary_path: String) -> Error:
		var file := FileAccess.open(temporary_path, FileAccess.WRITE)
		if file == null:
			return FileAccess.get_open_error()
		return OK if file.store_string("[audio]\n") else ERR_FILE_CANT_WRITE


var case: Node3D
var prefs_path := "user://epic_v3_prefs_test_%d.cfg" % OS.get_process_id()
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	check(ResourceLoader.exists(SCENE), "the physical settings case is available")
	if failures:
		finish()
		return

	case = mount_case()
	for bus in ["Ambience", "Foley"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var changes: Array[Dictionary] = []
	var closes: Array[bool] = []
	case.settings_changed.connect(func(prefs: Dictionary): changes.append(prefs))
	case.case_closed.connect(func(): closes.append(true))
	var dolly := case.get_node("Dolly") as Node3D
	var parked := dolly.position
	check(not case.is_case_open(), "case starts closed")
	key(KEY_ESCAPE)
	check(case.is_case_open() and dolly.position == parked, "Esc starts the normal-motion dolly")
	await create_timer(0.45).timeout
	check(dolly.position == Vector3.ZERO, "the normal-motion dolly arrives at the desk")

	for i in VOLUMES.size():
		var bus: String = VOLUMES[i]
		for step in 30:
			key(KEY_LEFT)
		check(case.get_preferences().volumes[bus] == 0.0, "%s clamps at zero" % bus)
		for step in 30:
			key(KEY_UP)
		check(case.get_preferences().volumes[bus] == 1.0, "%s clamps at one" % bus)
		for step in i:
			key(KEY_DOWN)
		key(KEY_TAB)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")) == false,
		"turning Master back up unmutes the audio bus")

	for locale in LOCALES:
		check(case.get_preferences().locale == locale, "language detent %s" % locale)
		key(KEY_ENTER)
	root.notify_mouse_entered()
	var grip := case.find_child("Selector thumb grip", true, false) as MeshInstance3D
	var bounds := grip.get_aabb()
	var top_center := bounds.get_center()
	top_center.y = bounds.end.y
	var grip_center := grip.to_global(top_center)
	check(case.get_preferences().locale == "en", "raised grip starts in English")
	mouse_button(MOUSE_BUTTON_LEFT, project(grip_center.x, grip_center.z, grip_center.y))
	check(case.get_preferences().locale == "ja", "clicking the raised language grip advances to Japanese")
	key(KEY_TAB)
	key(KEY_ENTER)
	check(case.get_preferences().reduced_motion, "Enter flips the reduced-motion switch")
	key(KEY_TAB)
	for scale in [1.0, 1.1, 1.2]:
		check(case.get_preferences().text_scale == scale, "caption detent %s" % scale)
		key(KEY_ENTER)
	key(KEY_RIGHT)
	key(KEY_TAB, true)
	key(KEY_LEFT)
	check(not case.get_preferences().reduced_motion, "Shift+Tab returns to the switch")

	var master := project(-0.205, -0.088)
	mouse_button(MOUSE_BUTTON_WHEEL_DOWN, master)
	check(case.get_preferences().volumes.Master < 1.0, "scroll turns Master")
	mouse_button(MOUSE_BUTTON_LEFT, master)
	var drag := InputEventMouseMotion.new()
	drag.position = master + Vector2(0, 75)
	drag.relative = Vector2(0, 75)
	root.push_input(drag, true)
	mouse_button(MOUSE_BUTTON_LEFT, drag.position, false)
	check(case.get_preferences().volumes.Master < 0.9, "drag turns Master beyond a scroll step")
	check(not AudioServer.is_bus_mute(0)
		and is_equal_approx(AudioServer.get_bus_volume_db(0),
			linear_to_db(case.get_preferences().volumes.Master)), "live Master bus tracks the knob")
	var ambience := AudioServer.get_bus_index("Ambience")
	var foley := AudioServer.get_bus_index("Foley")
	for step in 2:
		mouse_button(MOUSE_BUTTON_WHEEL_DOWN, project(0, -0.088))
	check(is_equal_approx(AudioServer.get_bus_volume_db(ambience), linear_to_db(0.85)),
		"turning the Ambience knob changes the Ambience bus")
	check(is_equal_approx(AudioServer.get_bus_volume_db(foley), linear_to_db(0.9)),
		"turning the Ambience knob leaves the Foley bus alone")
	mouse_button(MOUSE_BUTTON_WHEEL_UP, project(0.205, -0.088))
	check(is_equal_approx(AudioServer.get_bus_volume_db(foley), linear_to_db(0.95)),
		"turning the Foley knob changes the Foley bus")
	check(is_equal_approx(AudioServer.get_bus_volume_db(ambience), linear_to_db(0.85)),
		"turning the Foley knob leaves the Ambience bus alone")
	mouse_button(MOUSE_BUTTON_LEFT, project(-0.252, 0.179))
	check(case.get_preferences().locale == "ko", "clicking the Korean engraving selects Korean from Japanese")
	mouse_button(MOUSE_BUTTON_LEFT, project(-0.153, 0.119, 0.0781))
	check(case.get_preferences().locale == "ja", "clicking the 日本語 engraving selects Japanese")
	mouse_button(MOUSE_BUTTON_LEFT, project(0.03, 0.139))
	check(case.get_preferences().reduced_motion, "click flips the reduced-motion switch")
	mouse_button(MOUSE_BUTTON_LEFT, project(0.253, 0.156))
	check(case.get_preferences().text_scale == 1.2, "click seats the caption lever at 1.2×")

	key(KEY_ESCAPE)
	check(not case.is_case_open() and closes.size() == 1 and dolly.position == parked,
		"reduced-motion Esc closes instantly and emits once")
	check(not FileAccess.file_exists("%s.%d.tmp" % [prefs_path, OS.get_process_id()]), "rename consumes the temporary file")
	var saved: Dictionary = case.get_preferences()
	check(not changes.is_empty() and changes.back() == saved, "settings_changed carries saved preferences")
	case.free()
	case = mount_case(IncompleteSaveCase)
	check(case.get_preferences() == saved, "new case reloads every preference from disk")
	key(KEY_ESCAPE)
	check(case.is_case_open() and (case.get_node("Dolly") as Node3D).position == Vector3.ZERO,
		"saved reduced motion opens instantly")
	var original := FileAccess.get_file_as_bytes(prefs_path)
	key(KEY_LEFT)
	check(case.get_preferences() == saved, "incomplete save leaves live preferences intact")
	check(FileAccess.get_file_as_bytes(prefs_path) == original,
		"incomplete save preserves the previous preferences file")
	var temporary_path := "%s.%d.tmp" % [prefs_path, OS.get_process_id()]
	if FileAccess.file_exists(temporary_path):
		DirAccess.remove_absolute(temporary_path)
	case.free()
	check(DirAccess.remove_absolute(prefs_path) == OK, "isolated test preferences can be removed")
	finish()


func mount_case(controller: Script = null) -> Node3D:
	var instance := (load(SCENE) as PackedScene).instantiate() as Node3D
	if controller:
		instance.set_script(controller)
	instance.preferences_path = prefs_path
	root.add_child(instance)
	return instance


func project(x: float, z: float, height := 0.106) -> Vector2:
	var camera := case.get_node("Camera3D") as Camera3D
	return camera.unproject_position(Vector3(x, height, z))


func key(code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.shift_pressed = shift
	root.push_input(event)


func mouse_button(button: MouseButton, position: Vector2, pressed := true) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", label)


func finish() -> void:
	print("Diegetic settings: %d/%d passed" % [checks - failures, checks])
	quit(1 if failures else 0)
