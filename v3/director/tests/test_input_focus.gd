extends SceneTree

const SaveState := preload("res://v3/director/scripts/save_state.gd")

var _checks := 0
var _failures := 0
var _pad := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.set_environment("EDD_LOCALE", "en")
	for pad in [false, true]:
		_pad = pad
		var path := OS.get_temp_dir().path_join("edd_focus_%d_%d.cfg" % [OS.get_process_id(), int(pad)])
		OS.set_environment("EDD_SETTINGS_PATH", path)
		SaveState.new(path).reach_act(0)
		await _route()
		DirAccess.remove_absolute(path.get_basename() + "_progress.cfg")
	print("Title and Settings input: %d passed, %d failed" % [_checks - _failures, _failures])
	quit(int(_failures != 0))


func _route() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var director := current_scene
	director.fade_seconds = 0.025
	director.card_seconds = 0.1
	var begin := director.get_node("%Begin") as Button
	var resume := director.get_node("%Continue") as Button
	_expect(begin.has_focus() and not resume.has_focus() and not resume.disabled,
		"Begin Expedition alone starts focused with Continue available")
	_press(KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
	_expect(resume.has_focus() and not begin.has_focus(), "Right focuses only Continue")
	_press(KEY_LEFT, JOY_BUTTON_DPAD_LEFT)
	_expect(begin.has_focus() and not resume.has_focus(), "Left focuses only Begin Expedition")
	_press(KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
	_press(KEY_SPACE, JOY_BUTTON_A)
	for frame in 120:
		if director.phase == director.Phase.ACT:
			break
		await process_frame
	if not _expect(director.phase == director.Phase.ACT and director.current_act == 0,
			"Confirm on Continue enters Cambridge"):
		return
	var act_camera := root.get_camera_3d()
	var act_focus := root.gui_get_focus_owner()
	var act_caption := root.get_node("Soundscape/CinemaCaptions") as CanvasLayer
	_expect(act_caption.visible, "Cambridge captions are visible before pause")
	_press(KEY_ESCAPE, JOY_BUTTON_START)
	_expect(director._resume.has_focus(), "Pause focuses Resume in Cambridge")
	_press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	_expect(director._settings.has_focus(), "Down focuses Settings")
	_press(KEY_SPACE, JOY_BUTTON_A)
	var settings := director.get_node_or_null("SettingsCase")
	if not _expect(settings != null, "Confirm opens the Settings Case"):
		return
	var camera := settings.get_node("Camera3D") as Camera3D
	_expect(settings.is_case_open() and root.get_camera_3d() == camera and camera.environment != null,
		"the open Settings Case camera supplies its own environment")
	_expect(not act_caption.visible, "Cambridge captions stay off the Settings Case")
	_expect(_highlighted_controls(settings) == [0], "only Master is highlighted on entry")
	_press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	_expect(_highlighted_controls(settings) == [1], "Down moves the highlight to Ambience only")
	if not _pad:
		for step in 5:
			_press(KEY_TAB, JOY_BUTTON_DPAD_DOWN)
		_expect(settings.get_node("HUD/Close").has_focus() and _highlighted_controls(settings).is_empty(),
			"Tab moves focus to Close and clears the last knob highlight")
	_press(KEY_ESCAPE, JOY_BUTTON_B)
	for frame in 120:
		if not is_instance_valid(settings):
			break
		await process_frame
	_expect(root.get_camera_3d() == act_camera and director._settings.has_focus(),
		"Closing Settings restores the Act I camera and pause focus")
	_expect(act_caption.visible, "Closing Settings restores the Cambridge caption layer")
	_press(KEY_ESCAPE, JOY_BUTTON_B)
	_expect(root.gui_get_focus_owner() == act_focus, "Resuming restores the original Act I focus")


func _highlighted_controls(settings: Node) -> Array[int]:
	var highlighted: Array[int] = []
	for index in settings._rims.size():
		if settings._rims[index].material_override == settings._selected_brass:
			highlighted.append(index)
	return highlighted


func _press(key: Key, pad: JoyButton) -> void:
	for pressed in [true, false]:
		var event: InputEvent
		if _pad:
			var button := InputEventJoypadButton.new()
			button.button_index = pad
			event = button
		else:
			var keyboard := InputEventKey.new()
			keyboard.keycode = key
			event = keyboard
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _expect(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL %s: %s" % ["pad" if _pad else "keyboard", label])
	return condition
