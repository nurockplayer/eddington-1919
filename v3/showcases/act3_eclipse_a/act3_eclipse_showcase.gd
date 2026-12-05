extends SceneTree

const Stage := preload("eclipse_stage.gd")
const SIZE := Vector2i(1920, 1080)

var stage: Node3D
var screen := SubViewport.new()
var capturing := false


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	var arguments := OS.get_cmdline_user_args()
	var argument := arguments.find("--capture-dir")
	var requested_dir := ""
	if argument >= 0:
		if argument + 1 >= arguments.size() or arguments[argument + 1].is_empty():
			push_error("--capture-dir requires a path")
			quit(2)
			return
		requested_dir = arguments[argument + 1]
	var directory := _capture_directory(OS.get_environment("EDD_CAPTURE_DIR"), requested_dir)
	if RenderingServer.get_current_rendering_method() != "forward_plus" or DisplayServer.get_name() == "headless":
		push_error("The Act 3 showcase needs a windowed Forward+ rendering device")
		quit(1)
		return

	if not directory.is_empty():
		print("CAPTURE staging")
	_configure_viewport()

	var presentation := TextureRect.new()
	presentation.texture = screen.get_texture()
	presentation.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	presentation.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	presentation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(presentation)
	stage = Stage.new()
	screen.add_child(stage)
	root.window_input.connect(_on_input)
	if not directory.is_empty():
		_capture(directory)


func _capture_directory(attempt_dir: String, requested_dir: String) -> String:
	return attempt_dir if not attempt_dir.is_empty() else requested_dir


func _configure_viewport() -> void:
	screen.size = SIZE
	screen.own_world_3d = true
	screen.audio_listener_enable_3d = true
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	screen.msaa_3d = Viewport.MSAA_2X
	root.add_child(screen)


func _on_input(event: InputEvent) -> void:
	if capturing or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_SPACE:
			stage.toggle_play()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			stage.select_preset(event.physical_keycode - KEY_1)
		KEY_E:
			stage.toggle_plate()
		KEY_C:
			stage.toggle_shutter()
		KEY_G:
			stage.toggle_lensing()
		KEY_F12:
			print("CAPTURE staging")
			_capture(ProjectSettings.globalize_path("user://act3-eclipse-captures"))
		KEY_ESCAPE:
			quit()


func _capture(directory: String) -> void:
	capturing = true
	var path := directory
	if not path.is_absolute_path():
		path = OS.get_environment("PWD").path_join(path).simplify_path()
	var error := DirAccess.make_dir_recursive_absolute(path)
	if error != OK:
		push_error("Cannot create capture directory %s: %s" % [path, error_string(error)])
		quit(1)
		return
	stage.set_process(false)
	stage.show_controls = false
	stage.plate_command = false
	stage.plate_position = 0.0
	stage.shutter_open = false
	stage.shutter.rotation.z = 0.0
	var command := OS.get_environment("EDD_CAPTURE_COMMAND")
	var receipt := "# Act 3 eclipse showcase A\n\n"
	receipt += "Locale en · text scale 1.0 · reduced motion off\n\n"
	receipt += "| State | File | Resolution | Captured |\n| --- | --- | --- | --- |\n"
	print("CAPTURE draw expected")
	for index in range(Stage.PRESET_SLUGS.size()):
		stage.select_preset(index)
		if index == 4:
			stage.advance(0.16)
		for frame in range(4):
			await process_frame
			await RenderingServer.frame_post_draw
		var image := screen.get_texture().get_image()
		var file := path.path_join(Stage.PRESET_SLUGS[index] + ".png")
		error = image.save_png(file)
		if error != OK:
			push_error("Cannot save %s: %s" % [file, error_string(error)])
			quit(1)
			return
		if index == 0:
			print("CAPTURE first frame saved")
		print("CAPTURE %s %dx%d" % [file, image.get_width(), image.get_height()])
		receipt += "| %s | [%s](%s) | %d × %d | %s %s |\n" % [
			Stage.PRESET_TITLES[index], file.get_file(), file.get_file(),
			image.get_width(), image.get_height(), Time.get_datetime_string_from_system(false, true),
			Time.get_time_zone_from_system().name,
		]
	if not command.is_empty():
		error = _write_capture_receipt(path, receipt + "\n```sh\n" + command + "\n"
			+ OS.get_environment("EDD_CAPTURE_GODOT_COMMAND") + "\n```\n")
		if error != OK:
			push_error("Cannot write the capture receipt: %s" % error_string(error))
			quit(1)
			return
	print("CAPTURE done")
	quit()


func _write_capture_receipt(path: String, receipt: String) -> Error:
	var index_file := FileAccess.open(path.path_join("index.md"), FileAccess.WRITE)
	if index_file == null:
		return FileAccess.get_open_error()
	index_file.store_string(receipt)
	return index_file.get_error()
