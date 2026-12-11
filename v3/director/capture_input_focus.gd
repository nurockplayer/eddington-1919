extends SceneTree

const SIZE := Vector2i(1920, 1080)

var _receipt: FileAccess


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	print("CAPTURE staging")
	root.size = SIZE
	OS.set_environment("EDD_LOCALE", "en_US")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[1])
	_receipt = FileAccess.open(args[1].path_join("index.md"), FileAccess.WRITE)
	_receipt.store_line("# Expedition input focus\n\nCommit `%s`\n" % args[0])
	_receipt.store_line("Launcher `%s`\n" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	_receipt.store_line("Godot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))

	print("CAPTURE draw expected")
	if not await _save("title-focus", "Title, New Game focused"):
		return
	print("CAPTURE first frame saved")
	_press(KEY_ENTER)
	while current_scene.phase == current_scene.Phase.INTERLUDE:
		await process_frame
	if not await _save("act-focus", "Cambridge, observatory interaction focused"):
		return
	_press(KEY_ESCAPE)
	_press(KEY_DOWN)
	_press(KEY_ENTER)
	await create_timer(0.5).timeout
	if not await _save("settings-focus", "Settings Case, Master knob focused"):
		return
	_receipt.close()
	print("CAPTURE done")
	quit()


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _save(name_: String, state: String) -> bool:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := OS.get_environment("EDD_CAPTURE_DIR").path_join(name_ + ".png")
	if image.get_size() != SIZE or image.save_png(path) != OK:
		push_error("Could not save a 1920×1080 frame at " + path)
		quit(1)
		return false
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600, true)
	_receipt.store_line("- [%s](<%s>) · %s · %s · %s · text scale %s · reduced motion %s · %s JST" % [
		path.get_file(), path, state, TranslationServer.get_locale(), image.get_size(),
		GameSettings.text_scale, GameSettings.reduced_motion, jst])
	return true
