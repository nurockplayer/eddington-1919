extends SceneTree

const Hall := preload("hall.gd")
const CAPTURE_SIZE := Vector2i(1920, 1080)
const CAPTURE_NAMES := ["01-rotunda", "02-magic-lantern", "03-gallery", "04-verdict", "05-skylight", "06-einstein-ring"]


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	var capture_index := args.find("--capture-dir")
	if capture_index == -1:
		root.add_child(Hall.new())
	elif capture_index + 1 == args.size() or args[capture_index + 1].is_empty():
		printerr("Missing directory after --capture-dir")
		quit(2)
	else:
		await _capture(_capture_directory(args[capture_index + 1], OS.get_environment("PWD")))


static func _capture_directory(directory: String, caller: String) -> String:
	if directory.is_absolute_path():
		return directory
	return caller.path_join(directory).simplify_path()


func _capture(directory: String) -> void:
	for capture_name in CAPTURE_NAMES:
		var path := directory.path_join(capture_name + ".png")
		if FileAccess.file_exists(path):
			printerr("Cannot replace existing capture ", path)
			quit(1)
			return
	if DisplayServer.get_name() == "headless":
		printerr("PNG capture requires a windowed Forward+ renderer")
		quit(2)
		return
	var result := DirAccess.make_dir_recursive_absolute(directory)
	if result != OK:
		printerr("Cannot create capture directory %s (%s)" % [directory, error_string(result)])
		quit(1)
		return

	print("CAPTURE staging")
	var frame := SubViewport.new()
	frame.size = CAPTURE_SIZE
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var hall := Hall.new()
	frame.add_child(hall)
	hall.overlay.hide()
	hall.environment.volumetric_fog_temporal_reprojection_enabled = false
	hall.select_slide(3)
	print("CAPTURE draw expected")
	for shot in CAPTURE_NAMES.size():
		if shot < 5:
			hall.select_camera(shot)
		else:
			hall.reveal_skylight()
		for draw in range(4):
			await RenderingServer.frame_post_draw
		var path := directory.path_join(CAPTURE_NAMES[shot] + ".png")
		result = frame.get_texture().get_image().save_png(path)
		if result != OK:
			printerr("Cannot save %s (%s)" % [path, error_string(result)])
			quit(1)
			return
		if shot == 0:
			print("CAPTURE first frame saved")
	print("CAPTURE done")
	quit()
