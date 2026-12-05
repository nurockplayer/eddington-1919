extends SceneTree

const Cosmos := preload("cosmos.gd")
const CAPTURES := ["01-meridian.png", "02-polar-table.png", "03-solar-limb.png", "04-grazing-rays.png"]


func _initialize() -> void:
	call_deferred("open")


func open() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		root.add_child(Cosmos.new())
		return
	if args.size() != 2 or args[0] != "--capture-dir" or args[1].is_empty():
		printerr("Usage: play.sh [--capture-dir <path>]")
		quit(2)
		return
	var path := args[1]
	if not path.is_absolute_path():
		path = ProjectSettings.globalize_path("res://" + path)
	for filename in CAPTURES:
		if reject_existing_capture(path.path_join(filename)):
			return
	if DisplayServer.get_name() == "headless":
		printerr("PNG capture requires a windowed Forward+ renderer.")
		quit(2)
		return
	var status := DirAccess.make_dir_recursive_absolute(path)
	if status != OK:
		printerr("Could not create %s: %s" % [path, error_string(status)])
		quit(1)
		return
	capture(path)


func reject_existing_capture(target: String) -> bool:
	if FileAccess.file_exists(target) or DirAccess.dir_exists_absolute(target):
		printerr("Capture would overwrite existing output: " + target)
		quit(1)
		return true
	return false


func capture(path: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = Cosmos.FRAME
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var showcase := Cosmos.new()
	viewport.add_child(showcase)
	showcase.set_process(false)
	showcase.audio_player.stop()
	showcase.advance(1.42)
	for index in CAPTURES.size():
		showcase.set_preset(index)
		showcase.update_shot()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var target := path.path_join(CAPTURES[index])
		if reject_existing_capture(target):
			return
		var status := viewport.get_texture().get_image().save_png(target)
		if status != OK:
			printerr("Could not save %s: %s" % [target, error_string(status)])
			quit(1)
			return
		print(target)
	quit()
