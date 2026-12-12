extends SceneTree

const SIZE := Vector2i(1920, 1080)
const SIZE_4_3 := Vector2i(1600, 1200)
const Hall := preload("res://v3/acts/act5_london/burlington_hall.gd")
const SaveState := preload("res://v3/director/scripts/save_state.gd")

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
	director.record_deflection(1.57)
	var args := OS.get_cmdline_user_args()
	var short_capture := "--short" in args
	var index := args[1].path_join("index.md")
	DirAccess.make_dir_recursive_absolute(index.get_base_dir())
	_receipt = FileAccess.open(index, FileAccess.WRITE)
	_receipt.store_line("# London ending and return\n")
	_receipt.store_line("Commit `%s`\n" % args[0])
	_receipt.store_line("Launcher `%s`\n" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	_receipt.store_line("Godot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))

	for locale: String in (SaveState.LOCALES if short_capture else ["en", "zh_TW"]):
		director.set_locale(locale)
		await director.enter_act(4)
		var hall := director.active_scene as Hall
		(hall.get_node("HUD/BoardAction") as Button).pressed.emit()
		hall.slide_change.pause()
		hall.slide_change.custom_step(Hall.CHANGE_SECONDS - 0.01)
		if locale == "en":
			print("CAPTURE draw expected")
		if not short_capture:
			if not await _save("london-" + locale, "London with the plate W reading (1.57″)"):
				return
			if locale == "en":
				print("CAPTURE first frame saved")
		hall.slide_change.custom_step(0.02)
		await create_timer(director.fade_seconds).timeout
		var coda_state := "Coda with Return to Title focused"
		var coda_file := "coda" if locale == "zh_TW" and not short_capture else "coda-" + locale
		if not await _save(coda_file, coda_state):
			return
		if locale == "en" and short_capture:
			print("CAPTURE first frame saved")
		if locale == "en" and not short_capture:
			root.size = SIZE_4_3
			if not await _save("coda-en-4x3", coda_state, SIZE_4_3):
				return
		(root.gui_get_focus_owner() as Button).pressed.emit()
		while director.phase == director.Phase.INTERLUDE:
			await process_frame
		if not short_capture:
			var returned_state := "Title after return with Continue focused"
			if locale == "en":
				if not await _save("title-after-return-en-4x3", returned_state, SIZE_4_3):
					return
				root.size = SIZE
			if not await _save("title-after-return-en" if locale == "en" else "title-after-return", returned_state):
				return

		# Reopen the actual entry scene with the progress file written by London.
		if not short_capture or locale == "en":
			change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
			await scene_changed
			director = current_scene
			if not await _save("title-saved-" + locale, "Title launched with a save and Continue focused"):
				return

	_receipt.close()
	var archive := FileAccess.open(_output.get_base_dir().path_join(".archive-pr"), FileAccess.WRITE)
	archive.store_line("1309")
	archive.close()
	print("CAPTURE done")
	quit()


func _save(name: String, state: String, dimensions := SIZE) -> bool:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _output.path_join(name + ".png")
	if image.get_size() != dimensions or image.save_png(path) != OK:
		push_error("Could not save a %s frame at %s (got %s)" % [dimensions, path, image.get_size()])
		quit(1)
		return false
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600, true)
	_receipt.store_line("- [%s](<%s>) · %s · %s · %s · text scale %s · reduced motion %s · %s JST" % [
		path.get_file(), path, state, TranslationServer.get_locale(), image.get_size(),
		GameSettings.text_scale, GameSettings.reduced_motion, jst])
	return true
