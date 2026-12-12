extends SceneTree

const SIZE := Vector2i(1920, 1080)
const SIZE_4_3 := Vector2i(1600, 1200)
const SaveState := preload("res://v3/director/scripts/save_state.gd")

var _output := OS.get_environment("EDD_CAPTURE_DIR")
var _receipt: FileAccess


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	print("CAPTURE staging")
	root.size = SIZE
	OS.set_environment("EDD_LOCALE", "en")
	# Keep both title actions available using the launcher's isolated save.
	SaveState.new(GameSettings.settings_path()).reach_act(0)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var director := current_scene
	var begin := director.get_node("%Begin") as Button
	var resume := director.get_node("%Continue") as Button
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[1])
	_receipt = FileAccess.open(args[1].path_join("index.md"), FileAccess.WRITE)
	_receipt.store_line("# Expedition input focus\n\nCommit `%s`\n" % args[0])
	_receipt.store_line("Launcher `%s`\n" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	_receipt.store_line("Godot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))

	print("CAPTURE draw expected")
	if not _require(resume.has_focus(), "Expected Continue focused on a saved launch"):
		return
	_press(KEY_LEFT)
	if not _require(begin.has_focus() and not resume.disabled, "Expected Begin focused and Continue available"):
		return
	if not await _save("title-focus", "Title, Begin Expedition focused"):
		return
	print("CAPTURE first frame saved")
	_press(KEY_RIGHT)
	if not _require(resume.has_focus(), "Right did not focus Continue"):
		return
	root.size = SIZE_4_3
	if not await _save("title-focus-4x3", "Title, Continue focused", SIZE_4_3):
		return
	root.size = SIZE
	_press(KEY_SPACE)
	for frame in 720:
		if director.phase == director.Phase.ACT:
			break
		await process_frame
	if not _require(director.phase == director.Phase.ACT and director.current_act == 0
			and director._act_actions.has_focus(), "Continue did not reach the focused Cambridge controls"):
		return
	_press(KEY_TAB)
	if not _require(director._act_title.has_focus(), "Tab did not focus Return to Title in Cambridge"):
		return
	if not await _save("act-focus", "Cambridge, Return to Title focused"):
		return

	_press(KEY_ESCAPE)
	if not _require(director._resume.has_focus(), "Escape did not open the pause menu at Resume"):
		return
	await process_frame
	_press(KEY_DOWN)
	if not _require(director._settings.has_focus(), "Down did not focus Settings"):
		return
	_press(KEY_SPACE)
	var settings := director.get_node_or_null("SettingsCase")
	if not _require(settings != null, "Confirm did not open Settings"):
		return
	await create_timer(0.5).timeout
	if not _require(settings.is_case_open() and root.get_camera_3d() == settings.get_node("Camera3D")
			and settings._rims[0].material_override == settings._selected_brass,
			"Settings camera and Master knob highlight must be active"):
		return
	if not await _save("settings-focus", "Settings Case, Master knob focused"):
		return
	_receipt.close()
	var archive := FileAccess.open(_output.get_base_dir().path_join(".archive-pr"), FileAccess.WRITE)
	archive.store_line("1310")
	archive.close()
	print("CAPTURE done")
	quit()


func _press(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _require(condition: bool, message: String) -> bool:
	if not condition:
		printerr("CAPTURE ERROR: " + message)
		quit(1)
	return condition


func _save(name_: String, state: String, dimensions := SIZE) -> bool:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _output.path_join(name_ + ".png")
	if not _require(image.get_size() == dimensions and image.save_png(path) == OK,
			"Could not save a %s frame at %s (got %s)" % [dimensions, path, image.get_size()]):
		return false
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600, true)
	_receipt.store_line("- [%s](<%s>) · %s · %s · %s · text scale %s · reduced motion %s · %s JST" % [
		path.get_file(), path, state, TranslationServer.get_locale(), image.get_size(),
		GameSettings.text_scale, GameSettings.reduced_motion, jst])
	return true
