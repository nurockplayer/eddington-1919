extends SceneTree

const SaveState := preload("res://v3/director/scripts/save_state.gd")
const TITLE := "res://v3/director/scenes/title_cosmos.tscn"
const CAMBRIDGE := "res://v3/acts/act1_cambridge/act1_dome.tscn"
const LONDON := "res://v3/acts/act5_london/scenes/burlington_hall.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := OS.get_temp_dir().path_join("eddington_launch_%d.cfg" % OS.get_process_id())
	OS.set_environment("EDD_SETTINGS_PATH", settings)
	OS.unset_environment("EDD_LOCALE")
	# Exercise normal startup locale selection instead of its --script locale.
	L.apply(L._startup_locale([], [], "", "zh_TW"))
	if not await _launch():
		return
	if not _expect(current_scene.get_node("%Begin").text == "開始遠征",
			"fresh title uses the detected zh_TW locale"):
		return
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	var fresh_continue := current_scene.get_node("%Continue") as Button
	var fresh_select := current_scene.get("_select") as Button
	if not _expect(fresh_continue.disabled, "fresh profile disables Continue"):
		return
	_press(tab)
	if not _expect(root.gui_get_focus_owner() == fresh_select,
			"one Tab from Begin Expedition focuses Select Act when Continue is disabled"):
		return
	_press(tab)
	print("PASS: fresh title uses the detected zh_TW locale")

	SaveState.new(settings).set_locale("en")
	if not await _launch():
		return
	if not _expect(current_scene.get_node("%Begin").text == "Begin Expedition",
			"saved English choice overrides the detected zh_TW locale"):
		return
	print("PASS: saved English choice overrides the detected zh_TW locale")
	print("PASS: normal launch focuses Begin Expedition on the v3 title")

	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	_press(enter)
	if not await _expect_act(CAMBRIDGE, "Enter starts Act I Cambridge"):
		return

	var progress_path := settings.get_basename() + "_progress.cfg"
	DirAccess.remove_absolute(progress_path)
	if not await _launch():
		return
	var pad_a := InputEventJoypadButton.new()
	pad_a.button_index = JOY_BUTTON_A
	_press(pad_a)
	if not await _expect_act(CAMBRIDGE, "pad A starts Act I Cambridge"):
		return

	if not await _launch("%Continue"):
		return
	_press(pad_a)
	if not await _expect_act(CAMBRIDGE, "pad A resumes Act I Cambridge from focused Continue"):
		return

	# Advancing after Act IV persists Act V as the latest unlocked act.
	SaveState.new(settings).unlock_act(4)
	if not await _launch("%Continue"):
		return
	var saved_select := current_scene.get("_select") as Button
	_press(tab)
	if not _expect(root.gui_get_focus_owner() == current_scene.get_node("%Begin"),
			"Tab from Continue focuses Begin Expedition"):
		return
	_press(tab)
	if not _expect(root.gui_get_focus_owner() == saved_select and saved_select.text == "Select Act (I–V)",
			"second Tab from Continue focuses the saved-act menu, Select Act (I–V)"):
		return
	_press(enter)
	_press(enter)
	if not await _expect_act(LONDON, "resuming the saved expedition loads Act V London"):
		return

	# Match the progress written by the previous release after the Act IV reading.
	var legacy := "[expedition]\n\ndeflection_arcsec=1.61\nunlocked_act=4\n"
	var file := FileAccess.open(progress_path, FileAccess.WRITE)
	if not _expect(file != null, "open the old-format save fixture"):
		return
	file.store_string(legacy)
	file.close()
	if not await _launch(""):
		return
	var resume := current_scene.get_node("%Continue") as Button
	var enabled := _expect(not resume.disabled, "old-format save enables Continue")
	var focused := _expect(root.gui_get_focus_owner() == resume, "old-format save focuses Continue")
	var unchanged := _expect(FileAccess.get_file_as_bytes(progress_path) == legacy.to_utf8_buffer(),
		"reaching the title leaves the old-format save byte-for-byte unchanged")
	if not (enabled and focused and unchanged):
		DirAccess.remove_absolute(settings)
		DirAccess.remove_absolute(progress_path)
		return
	print("PASS: old-format save enables and focuses Continue without rewriting the file")
	_press(pad_a)
	if not await _expect_act(LONDON, "pad A resumes the old-format save in Act V London"):
		return

	DirAccess.remove_absolute(settings)
	DirAccess.remove_absolute(progress_path)
	if not await _launch():
		return
	print("PASS: 12 normal-launch checks before synthetic close")
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	# A timer can expire in this same frame, before Godot acts on quit().
	await process_frame
	_expect(false, "synthetic window close quits the configured title")


func _launch(expected_focus := "%Begin") -> bool:
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	if not _expect(change_scene_to_file(entry) == OK, "load configured main scene: " + entry):
		return false
	await scene_changed
	return (_expect(current_scene.scene_file_path == TITLE, "Boot configured main scene")
		and (expected_focus.is_empty() or _expect(root.gui_get_focus_owner() == current_scene.get_node(expected_focus),
			"the title focuses " + expected_focus)))


func _press(event: InputEvent) -> void:
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _expect_act(path: String, label: String) -> bool:
	var director := current_scene
	var deadline := get_frame() + 600
	while director.phase == director.Phase.INTERLUDE and get_frame() < deadline:
		await process_frame
	if not _expect(director.phase == director.Phase.ACT and director.active_scene.scene_file_path == path,
			label):
		return false
	print("PASS: " + label)
	return true


func _expect(condition: bool, label: String) -> bool:
	if not condition:
		push_error("FAIL: " + label)
		quit(1)
	return condition
