extends SceneTree

const SCENE := preload("res://v3/journal/scenes/standalone.tscn")
const SaveState := preload("res://v3/director/scripts/save_state.gd")
const READING := 1.624875

var _output := OS.get_environment("EDD_CAPTURE_DIR")
var _rows := PackedStringArray()
var _scratch: FileAccess


func _initialize() -> void:
	_run.call_deferred()


func _finalize() -> void:
	if _scratch != null:
		DirAccess.remove_absolute(_scratch.get_path_absolute().get_basename() + "_progress.cfg")


func _run() -> void:
	print("CAPTURE staging")
	_scratch = FileAccess.create_temp(FileAccess.WRITE, "edd-journal-capture", "cfg")
	if _scratch == null:
		_fail("Creating the capture save", FileAccess.get_open_error())
		return
	var settings := _scratch.get_path_absolute()
	var save := SaveState.new(settings)
	save.unlock_act(3)
	save.record_deflection(READING)
	save.set_reduced_motion(false)

	var args := OS.get_cmdline_user_args()
	var closed_only := args.has("--closed-only")
	for locale in (["en"] if closed_only else ["en", "zh_TW"]):
		OS.set_environment("EDD_LOCALE", locale)
		save.set_locale(locale)
		var standalone := SCENE.instantiate()
		standalone.save_path = settings
		root.add_child(standalone)
		var book := standalone.get_node("ExpeditionJournal")
		if locale == "en":
			print("CAPTURE draw expected")
		if not await _still("closed", locale):
			return
		if locale == "en":
			print("CAPTURE first frame saved")
		if closed_only:
			standalone.free()
			break

		book.open_journal()
		await book._pose_tween.finished
		for page in range(3):
			book.turn_next()
			await book._turn_tween.finished
		if not await _still("act-iv", locale):
			return

		await process_frame
		book.turn_prev()
		for frame in range(19):
			await process_frame
		book._turn_tween.pause()
		var progress: float = book._curl.get_shader_parameter("progress")
		if not book._leaf.visible or absf(progress - 0.5) > 0.06:
			_fail("Staging the lifted leaf at mid-turn (progress %.3f)" % progress, ERR_INVALID_DATA)
			return
		print("Journal mid-turn (%s): leaf progress %.3f" % [locale, progress])
		if not await _still("mid-turn", locale):
			return
		standalone.free()

	var receipt_dir := args[0]
	var error := DirAccess.make_dir_recursive_absolute(receipt_dir)
	if error != OK:
		_fail("Creating the receipt directory", error)
		return
	var receipt := FileAccess.open(receipt_dir.path_join("index.md"), FileAccess.WRITE)
	if receipt == null:
		_fail("Opening the capture receipt", FileAccess.get_open_error())
		return
	receipt.store_line("# Expedition journal")
	receipt.store_line("")
	receipt.store_line("Act IV capture save reading: %s″" % var_to_str(READING))
	receipt.store_line("")
	receipt.store_line("Launcher: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.store_line("Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	receipt.store_line("")
	receipt.store_line("| State | Locale | Size | Text scale | Reduced motion | Time | File |")
	receipt.store_line("| --- | --- | --- | --- | --- | --- | --- |")
	receipt.store_string("\n".join(_rows) + "\n")
	receipt.close()
	print("CAPTURE done")
	quit()


func _still(state: String, locale: String) -> bool:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var filename := "%s-%s.png" % [locale, state]
	var path := _output.path_join(filename)
	var error := image.save_png(path)
	if error != OK:
		_fail("Saving " + filename, error)
		return false
	_rows.append("| %s | %s | %d×%d | 1.0 | false | %s JST | [%s](%s) |" % [
		state, locale, image.get_width(), image.get_height(),
		Time.get_datetime_string_from_system(false, true), filename, path])
	return true


func _fail(action: String, error: Error) -> void:
	printerr("CAPTURE ERROR: %s: %s" % [action, error_string(error)])
	quit(1)
