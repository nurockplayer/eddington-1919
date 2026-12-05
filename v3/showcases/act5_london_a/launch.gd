extends SceneTree

const Showcase := preload("res://v3/showcases/act5_london_a/act5_london_showcase.gd")
const SHOTS := ["hall", "lantern", "plate", "portrait", "vault"]
const PLATES := ["newton", "principe", "sobral", "verdict"]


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
	await capture_showcase(directory)


func capture_showcase(directory: String) -> void:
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
		if not await save_frame(view, directory.path_join("%02d-%s.png" % [i + 1, SHOTS[i]])):
			return

	stage.select_camera(2, true)
	for i in range(PLATES.size()):
		stage.select_slide(i)
		stage._process(0.25)
		if not await save_frame(view, directory.path_join("%02d-%s.png" % [i + 6, PLATES[i]])):
			return

	stage.advance_epilogue(Showcase.EPILOGUE_SECONDS)
	stage._process(0.25)
	if await save_frame(view, directory.path_join("10-epilogue.png")):
		print("ACT5 captured 10 PNGs at 1920×1080 in %s" % directory)
		quit()


func save_frame(view: SubViewport, path: String) -> bool:
	# The first frame renders the plate viewport. The next resolves its sample in 3D.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var result := image.save_png(path)
	if result != OK:
		printerr("Cannot save %s (%s)" % [path, error_string(result)])
		quit(1)
		return false
	return true
