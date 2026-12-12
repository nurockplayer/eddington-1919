extends SceneTree

const SaveState := preload("res://v3/director/scripts/save_state.gd")
const READING := 1.57
const BOOK := "ExpeditionJournal"
const SIZE := Vector2i(1920, 1080)

var _output := OS.get_environment("EDD_CAPTURE_DIR")
var _rows := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	root.size = SIZE
	var settings := GameSettings.settings_path()
	if _output.is_empty() or settings != _output.path_join("settings.cfg"):
		_fail("Run through the isolated windowed capture launcher", ERR_INVALID_PARAMETER)
		return
	var save := SaveState.new(settings)
	save.set_reduced_motion(false)
	for locale in ["en", "zh_TW"]:
		OS.set_environment("EDD_LOCALE", locale)
		save.start_new_game()
		save.set_locale(locale)
		# Stage separate saves at the completed Cambridge and Darkroom checkpoints.
		save.unlock_act(1)
		var director := await _launch()
		await _open_after(director, 0)
		if locale == "en":
			print("CAPTURE draw expected")
		if not await _still("after-act-i", locale):
			return
		if locale == "en":
			print("CAPTURE first frame saved")

		save.unlock_act(4)
		save.record_deflection(READING)
		director = await _launch()
		await _open_after(director, 3)
		if not await _still("after-act-iv", locale):
			return

		director.get_node(BOOK).get_node("BookAction").pressed.emit()
		while director.phase != director.Phase.ACT:
			await process_frame
		director.active_scene.get_node("HUD/BoardAction").pressed.emit()
		while director.phase != director.Phase.CODA:
			await process_frame
		director._act_journal.pressed.emit()
		if not await _still("coda-act-v", locale):
			return

	var args := OS.get_cmdline_user_args()
	var receipt_dir := args[0]
	var error := DirAccess.make_dir_recursive_absolute(receipt_dir)
	if error != OK:
		_fail("Creating receipt directory", error)
		return
	var receipt := FileAccess.open(receipt_dir.path_join("index.md"), FileAccess.WRITE)
	if receipt == null:
		_fail("Opening the capture receipt", FileAccess.get_open_error())
		return
	receipt.store_line("# Field journal in the five-act flow")
	receipt.store_line("")
	receipt.store_line("Plate W limb reading at the Darkroom checkpoint: %.2f″." % READING)
	receipt.store_line("")
	receipt.store_line("Launcher command `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.store_line("Godot command `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	receipt.store_line("")
	receipt.store_line("| State | Locale | Size | Text scale | Reduced motion | Time | File |")
	receipt.store_line("| --- | --- | --- | --- | --- | --- | --- |")
	receipt.store_string("\n".join(_rows) + "\n")
	receipt.close()
	var marker := FileAccess.open(_output.get_base_dir().path_join(".archive-pr"), FileAccess.WRITE)
	if marker == null:
		_fail("Opening the PR archive marker", FileAccess.get_open_error())
		return
	marker.store_line(args[1])
	marker.close()
	print("CAPTURE done")
	quit()


func _launch() -> Node:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	return current_scene


func _open_after(director: Node, index: int) -> void:
	await director.enter_act(index)
	director._act_next.pressed.emit()
	while not director.has_node(BOOK):
		await process_frame


func _still(state: String, locale: String) -> bool:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != SIZE:
		_fail("Expected 1920×1080, got %s" % image.get_size(), ERR_INVALID_DATA)
		return false
	var filename := "%s-%s.png" % [locale, state]
	var path := _output.path_join(filename)
	var error := image.save_png(path)
	if error != OK:
		_fail("Saving " + filename, error)
		return false
	_rows.append("| %s | %s | 1920×1080 | %s | %s | %s JST | [%s](%s) |" % [
		state, locale, GameSettings.text_scale, GameSettings.reduced_motion,
		Time.get_datetime_string_from_system(false, true), filename, path])
	return true


func _fail(action: String, error: Error) -> void:
	printerr("CAPTURE ERROR: %s: %s" % [action, error_string(error)])
	quit(1)
