extends SceneTree

const Showcase := preload("title_cosmos_showcase.gd")
const FRAME_SIZE := Vector2i(1920, 1080)


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var launch_args := OS.get_cmdline_user_args()
	var destination := OS.get_environment("EDD_CAPTURE_DIR")
	var option := launch_args.find("--capture-dir")
	if option != -1 and option + 1 < launch_args.size():
		destination = launch_args[option + 1]
	if destination.is_empty():
		_fail("Pass --capture-dir <path>.")
		return
	var directory := ProjectSettings.globalize_path(destination)
	var receipt_path := directory.path_join("index.md")
	if FileAccess.file_exists(receipt_path):
		_fail("Capture index already exists: " + receipt_path)
		return
	if DisplayServer.get_name() == "headless":
		_fail("PNG rendering requires the Forward+ GPU driver. Use play.sh --capture-dir <path>.")
		return
	var created := DirAccess.make_dir_recursive_absolute(directory)
	if created != OK:
		_fail(error_string(created) + " creating " + directory)
		return

	print("CAPTURE staging")
	var viewport := SubViewport.new()
	viewport.size = FRAME_SIZE
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var showcase := Showcase.new()
	showcase.capture_mode = true
	viewport.add_child(showcase)
	root.mode = Window.MODE_MINIMIZED
	var command := OS.get_environment("EDD_CAPTURE_GODOT_COMMAND")
	if command.is_empty():
		var arguments := OS.get_cmdline_args()
		arguments.append("--")
		arguments.append_array(launch_args)
		command = OS.get_executable_path() + " " + " ".join(arguments)
	var receipt_lines := PackedStringArray(["# Cosmic title screen camera captures", "", "`%s`" % command, ""])
	print("CAPTURE draw expected")
	for i in Showcase.PRESETS.size():
		showcase.capture_frame(i)
		for warmup in 4:
			await process_frame
			RenderingServer.force_draw(false)
		var image := viewport.get_texture().get_image()
		var output := directory.path_join("camera-%d.png" % (i + 1))
		var result := image.save_png(output)
		if result != OK:
			_fail(error_string(result) + " saving " + output)
			return
		if i == 0:
			print("CAPTURE first frame saved")
		var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 32400, true)
		receipt_lines.append("- [Camera %d](camera-%d.png) · Title · zh-Hant · text_scale 1.0 · reduced_motion false · 1920×1080 · %s JST" % [i + 1, i + 1, jst])
		print("Saved ", output, " ", image.get_size())
	var receipt := FileAccess.open(receipt_path, FileAccess.WRITE)
	if receipt == null:
		_fail(error_string(FileAccess.get_open_error()) + " creating capture index")
		return
	receipt.store_string("\n".join(receipt_lines) + "\n")
	receipt.close()
	print("CAPTURE done")
	quit()


func _fail(message: String) -> void:
	printerr("CAPTURE ERROR: ", message)
	quit(1)
