extends SceneTree

const Showcase := preload("res://v3/showcases/act5_london_a/act5_london_showcase.gd")
const SHOTS := ["01-hall.png", "02-lantern.png", "03-plate.png", "04-portrait.png", "05-vault.png"]
const PLATES := ["06-newton.png", "07-principe.png", "08-sobral.png", "09-verdict.png"]
const EPILOGUE := "10-epilogue.png"
const CAPTURE_LOCK := ".act5-capture"


func _initialize() -> void:
	start.call_deferred()


func start() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		root.title = "Burlington House · November 1919"
		root.add_child(Showcase.new())
		return
	if args.size() != 2 or args[0] != "--capture-dir" or args[1].is_empty():
		printerr("Usage: play.sh [--capture-dir <path>]")
		quit(2)
		return
	var directory := ProjectSettings.globalize_path(args[1])
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		printerr("Cannot create capture directory %s (%s)" % [directory, error_string(error)])
		quit(1)
		return
	var folder := DirAccess.open(directory)
	if folder == null:
		printerr("Cannot open capture directory %s (%s)" % [directory, error_string(DirAccess.get_open_error())])
		quit(1)
		return
	error = folder.make_dir(CAPTURE_LOCK)
	if error != OK:
		printerr("Cannot reserve capture directory %s (%s)" % [directory, error_string(error)])
		quit(1)
		return
	var saved := await capture_showcase(folder)
	error = folder.remove(CAPTURE_LOCK)
	if error != OK:
		printerr("Cannot release capture directory %s (%s)" % [directory, error_string(error)])
	quit(0 if saved and error == OK else 1)


func capture_showcase(folder: DirAccess) -> bool:
	for filename: String in SHOTS + PLATES + [EPILOGUE]:
		if not capture_path_available(folder, filename):
			return false
	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var stage := Showcase.new()
	view.add_child(stage)
	stage.set_process(false)
	for i in range(SHOTS.size()):
		stage.select_camera(i, true)
		if not await save_frame(view, folder, SHOTS[i]):
			return false

	stage.select_camera(2, true)
	for i in range(PLATES.size()):
		stage.select_slide(i)
		stage._process(0.25)
		if not await save_frame(view, folder, PLATES[i]):
			return false

	stage.advance_epilogue(Showcase.EPILOGUE_SECONDS)
	stage._process(0.25)
	if not await save_frame(view, folder, EPILOGUE):
		return false
	print("ACT5 captured 10 PNGs at 1920×1080 in %s" % folder.get_current_dir())
	return true


func capture_path_available(folder: DirAccess, filename: String) -> bool:
	if folder.is_link(filename) or folder.file_exists(filename) or folder.dir_exists(filename):
		printerr("Capture would overwrite %s" % folder.get_current_dir().path_join(filename))
		return false
	return true


func save_frame(view: SubViewport, folder: DirAccess, filename: String) -> bool:
	# The first frame renders the plate viewport. The next resolves its sample in 3D.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	if not capture_path_available(folder, filename):
		return false
	var path := folder.get_current_dir().path_join(filename)
	var result := image.save_png(path)
	if result != OK:
		printerr("Cannot save %s (%s)" % [path, error_string(result)])
		return false
	return true
