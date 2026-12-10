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
	if not await _launch():
		return
	print("PASS: normal launch focuses Begin Expedition on the v3 title")

	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	_press(enter)
	if not await _expect_act(CAMBRIDGE, "Enter starts Act I Cambridge"):
		return

	if not await _launch():
		return
	var pad_a := InputEventJoypadButton.new()
	pad_a.button_index = JOY_BUTTON_A
	_press(pad_a)
	if not await _expect_act(CAMBRIDGE, "pad A starts Act I Cambridge"):
		return

	# Advancing after Act IV persists Act V as the latest unlocked act.
	SaveState.new(settings).unlock_act(4)
	var launched := await _launch()
	DirAccess.remove_absolute(settings.get_basename() + "_progress.cfg")
	if not launched:
		return
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	_press(tab)
	if not _expect((root.gui_get_focus_owner() as Button).text == "Select Act (I–V)",
			"Tab from Begin Expedition focuses the saved-act menu"):
		return
	_press(enter)
	_press(enter)
	if not await _expect_act(LONDON, "resuming the saved expedition loads Act V London"):
		return

	print("PASS: 4 normal-launch checks")
	quit()


func _launch() -> bool:
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	if not _expect(change_scene_to_file(entry) == OK, "load configured main scene: " + entry):
		return false
	await scene_changed
	return (_expect(current_scene.scene_file_path == TITLE,
			"configured main scene should launch the v3 title, got " + current_scene.scene_file_path)
		and _expect(root.gui_get_focus_owner() == current_scene.get_node("%Begin"),
			"the title focuses Begin Expedition"))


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
