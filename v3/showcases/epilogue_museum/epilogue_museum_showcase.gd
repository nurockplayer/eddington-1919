extends SceneTree

const MUSEUM := preload("res://v3/showcases/epilogue_museum/museum.gd")
const CAPTURE_SIZE := Vector2i(1920, 1080)


func _initialize() -> void:
	_open.call_deferred()


func _open() -> void:
	var args := OS.get_cmdline_user_args()
	var museum := MUSEUM.new()
	if args.is_empty():
		root.add_child(museum)
		return
	if args.size() != 2 or args[0] != "--capture-dir":
		printerr("Usage: play.sh [--capture-dir <path>]")
		museum.free()
		quit(2)
		return

	var destination := ProjectSettings.globalize_path(args[1])
	if destination.is_relative_path():
		destination = ProjectSettings.globalize_path("res://" + destination)
	destination = destination.simplify_path()
	var paths := PackedStringArray()
	for i in range(MUSEUM.FILM_NAMES.size()):
		var path := destination.path_join("%02d_%s.png" % [i + 1, MUSEUM.FILM_NAMES[i]])
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			printerr("Refusing to overwrite %s. Choose a different --capture-dir." % path)
			museum.free()
			quit(1)
			return
		paths.append(path)
	if DisplayServer.get_name() == "headless":
		printerr("PNG capture requires a Forward+ display.")
		museum.free()
		quit(2)
		return

	var error := DirAccess.make_dir_recursive_absolute(destination)
	if error != OK:
		printerr("Could not create capture folder %s (%s)" % [destination, error_string(error)])
		museum.free()
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = CAPTURE_SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	viewport.add_child(museum)
	var presentation := TextureRect.new()
	presentation.texture = viewport.get_texture()
	presentation.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	root.add_child(presentation)
	presentation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in range(paths.size()):
		museum.select_preset(i, true)
		for settle in range(10 if i == 0 else 3):
			await RenderingServer.frame_post_draw
		var frame := viewport.get_texture().get_image()
		var path := paths[i]
		error = frame.save_png(path)
		if error != OK:
			printerr("Could not save %s (%s)" % [path, error_string(error)])
			quit(1)
			return
		print("CAPTURE ", path)
	quit()
