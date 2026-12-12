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
	var args := OS.get_cmdline_user_args()
	if (args.size() < 2 or args.size() > 3 or args[0].strip_edges().is_empty()
			or args[0].begins_with("--") or args[1].strip_edges().is_empty()
			or args[1].begins_with("--") or (args.size() == 3 and args[2] not in ["--short", "--wide-only"])):
		push_error("Usage: capture_ending.gd -- <commit> <receipt directory> [--short|--wide-only]")
		quit(1)
		return
	if not _has_isolated_settings():
		push_error("EDD_SETTINGS_PATH must name an isolated settings file outside the player profile.")
		quit(1)
		return
	if _output.is_empty() or not DirAccess.dir_exists_absolute(_output):
		push_error("EDD_CAPTURE_DIR must name an existing capture directory.")
		quit(1)
		return
	var short_capture := args.size() == 3 and args[2] == "--short"
	var wide_only := args.size() == 3 and args[2] == "--wide-only"
	var index := args[1].path_join("index.md")
	var receipt_error := DirAccess.make_dir_recursive_absolute(index.get_base_dir())
	if receipt_error != OK:
		push_error("Cannot create the capture receipt directory: " + error_string(receipt_error))
		quit(1)
		return
	_receipt = FileAccess.open(index, FileAccess.WRITE)
	if _receipt == null:
		push_error("Cannot open the capture receipt: " + index)
		quit(1)
		return

	print("CAPTURE staging")
	root.size = SIZE
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var director := current_scene
	director.state.unlock_act(4)
	director.record_deflection(1.57)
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
		if locale == "en" and not short_capture and not wide_only:
			root.size = SIZE_4_3
			if not await _save("coda-en-4x3", coda_state, SIZE_4_3):
				return
		(root.gui_get_focus_owner() as Button).pressed.emit()
		while director.phase == director.Phase.INTERLUDE:
			await process_frame
		if not short_capture:
			var returned_state := "Title after return with Continue focused"
			if locale == "en":
				if not wide_only and not await _save("title-after-return-en-4x3", returned_state, SIZE_4_3):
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


func _has_isolated_settings() -> bool:
	var override := OS.get_environment("EDD_SETTINGS_PATH")
	if not override.is_absolute_path() or override.get_file().is_empty():
		return false
	var settings := ProjectSettings.globalize_path(override)
	var parent := _real_directory(settings.get_base_dir())
	var profile := _real_directory(OS.get_user_data_dir())
	if parent.is_empty() or profile.is_empty():
		return false
	var directory := DirAccess.open(parent)
	if directory == null or directory.dir_exists(settings.get_file()):
		return false
	# Both writable files must be local to the isolated directory.
	var progress := settings.get_file().get_basename() + "_progress.cfg"
	if directory.is_link(settings.get_file()) or directory.is_link(progress):
		return false
	if OS.get_name() == "macOS":
		parent = parent.to_lower()
		profile = profile.to_lower()
	return parent != profile and not parent.begins_with(profile + "/")


func _real_directory(path: String) -> String:
	var output := []
	if OS.execute("/usr/bin/env", ["realpath", path], output) != 0:
		return ""
	return String(output[0]).strip_edges()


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
