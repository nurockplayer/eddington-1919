extends SceneTree

const Act := preload("res://v3/acts/act3_principe/act3.tscn")
const SIZE := Vector2i(1920, 1080)

var output := OS.get_environment("EDD_CAPTURE_DIR")
var viewport: SubViewport
var act: Node3D
var receipt := PackedStringArray()
var settings := ConfigFile.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	if settings.load(OS.get_environment("EDD_SETTINGS_PATH")) != OK:
		printerr("Could not read isolated Act 3 capture settings")
		quit(1)
		return
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var display := SubViewportContainer.new()
	root.add_child(display)
	display.add_child(viewport)
	act = Act.instantiate()
	act.playing = false
	viewport.add_child(act)

	receipt.append("# Príncipe sky gates")
	receipt.append("")
	receipt.append("Launcher: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.append("")
	receipt.append("Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	receipt.append("")
	receipt.append("| Still | State | Locale | Text scale | Reduced motion | Size | Time |")
	receipt.append("| --- | --- | --- | --- | --- | --- | --- |")

	print("CAPTURE draw expected")
	await _still("storm-daylight-wide", "Storm daylight, broken", -150.0)
	print("CAPTURE first frame saved")
	await _still("totality-wide", "Mid-totality, broken", act.c3 * 0.5)
	act.get_node("Stage/Contact").make_current()
	# Twenty one-second samples across the half-open 20-second interval.
	for second in range(-10, 10):
		var name := "c2-%s-%02d" % ["minus" if second < 0 else "plus", absi(second)]
		await _still(name, "C2 %+d s, broken" % second, float(second))
	act.get_node("Stage/Wide").make_current()
	for cloud in range(3):
		var label: String = ["thin", "broken", "thick"][cloud]
		act.cloud_state = cloud
		await _still("totality-cloud-" + label, "Late totality, " + label, act.c3 * 0.85)

	var index: String = OS.get_cmdline_user_args()[0]
	var status := DirAccess.make_dir_recursive_absolute(index.get_base_dir())
	if status == OK:
		status = _write_receipt(index)
	if status == OK:
		status = _write_receipt(output.path_join("index.md"))
	if status != OK:
		printerr("Could not write Act 3 capture receipt: %s" % error_string(status))
		quit(1)
		return
	print("CAPTURE done")
	quit()


func _still(name: String, state: String, seconds: float) -> void:
	act.seek(seconds)
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	var path := output.path_join(name + ".png")
	var status := picture.save_png(path)
	if status != OK:
		printerr("Could not save %s: %s" % [path, error_string(status)])
		quit(1)
		return
	receipt.append("| [%s.png](<%s>) | %s | %s | %s | %s | %s | %s JST |" % [
		name, path, state, settings.get_value("ui", "language"),
		settings.get_value("ui", "text_scale"), settings.get_value("ui", "reduced_motion"),
		picture.get_size(), Time.get_datetime_string_from_system(false, true),
	])


func _write_receipt(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string("\n".join(receipt) + "\n")
	return file.get_error()
