extends SceneTree

const SIZE := Vector2i(1920, 1080)
const Hall := preload("res://v3/acts/act5_london/burlington_hall.gd")

var _output := OS.get_environment("EDD_CAPTURE_DIR")
var _receipt: FileAccess


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	print("CAPTURE staging")
	root.size = SIZE
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var director := current_scene
	director.state.unlock_act(4)
	director.record_deflection(1.684)
	var args := OS.get_cmdline_user_args()
	var index := args[1].path_join("index.md")
	DirAccess.make_dir_recursive_absolute(index.get_base_dir())
	_receipt = FileAccess.open(index, FileAccess.WRITE)
	_receipt.store_line("# London ending and return\n")
	_receipt.store_line("Commit `%s`\n" % args[0])
	_receipt.store_line("Launcher `%s`\n" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	_receipt.store_line("Godot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))

	for locale in ["en", "zh_TW"]:
		director.set_locale(locale)
		await director.enter_act(4)
		var hall := director.active_scene as Hall
		(hall.get_node("HUD/BoardAction") as Button).pressed.emit()
		hall.slide_change.pause()
		hall.slide_change.custom_step(Hall.CHANGE_SECONDS - 0.01)
		if locale == "en":
			print("CAPTURE draw expected")
		await _save("london-" + locale, "London with the seeded plate W reading")
		if locale == "en":
			print("CAPTURE first frame saved")
		hall.slide_change.custom_step(0.02)
		if locale == "zh_TW":
			await create_timer(director.fade_seconds).timeout
			await _save("coda", "Coda with Return to Title focused")
		(root.gui_get_focus_owner() as Button).pressed.emit()
		while director.phase == director.Phase.INTERLUDE:
			await process_frame

	await _save("title-after-return", "Title with Continue focused")
	_receipt.close()
	print("CAPTURE done")
	quit()


func _save(name: String, state: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _output.path_join(name + ".png")
	if image.get_size() != SIZE or image.save_png(path) != OK:
		push_error("Could not save a 1920×1080 frame at " + path)
		quit(1)
		return
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600, true)
	_receipt.store_line("- [%s](<%s>) · %s · %s · %s · text scale %s · reduced motion %s · %s JST" % [
		path.get_file(), path, state, TranslationServer.get_locale(), image.get_size(),
		GameSettings.text_scale, GameSettings.reduced_motion, jst])
