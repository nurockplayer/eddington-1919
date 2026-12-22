extends SceneTree

const DECK := preload("storm_deck.gd")
const CAPTURE_SIZE := Vector2i(1920, 1080)
const CAPTURES := [
	"01_promenade.png", "02_binnacle.png", "03_cabin.png", "04_southern_cross.png", "05_crates.png",
]


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	root.title = "RMS Anselm · Act 2"
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		root.add_child(DECK.new())
		return
	if args.size() != 2 or args[0] != "--capture-dir" or args[1].is_empty():
		printerr("Usage: play.sh [--capture-dir PATH]")
		quit(2)
		return

	var directory := args[1]
	if not directory.is_absolute_path():
		directory = ProjectSettings.globalize_path("res://").path_join(directory)
	for filename in CAPTURES:
		if _reject_existing_output(directory.path_join(filename)):
			return
	if DisplayServer.get_name() == "headless":
		printerr("PNG capture needs the Forward+ display renderer.")
		quit(2)
		return

	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		printerr("Can't create capture directory ", directory, ": ", error_string(error))
		quit(1)
		return

	print("CAPTURE staging ", directory)
	var frame := SubViewport.new()
	frame.size = CAPTURE_SIZE
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	frame.msaa_3d = Viewport.MSAA_2X
	root.add_child(frame)
	var deck := DECK.new()
	frame.add_child(deck)
	var monitor := TextureRect.new()
	monitor.texture = frame.get_texture()
	monitor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	monitor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root.add_child(monitor)
	monitor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	print("CAPTURE draw expected ", CAPTURES.size())
	for shot in CAPTURES.size():
		deck.stage_capture(shot, .70 if shot == 0 else 1.23, shot in [0, 4])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var path := directory.path_join(CAPTURES[shot])
		var image := frame.get_texture().get_image()
		if _reject_existing_output(path):
			return
		error = image.save_png(path)
		if error != OK:
			printerr("Can't write ", path, ": ", error_string(error))
			quit(1)
			return
		if shot == 0:
			print("CAPTURE first frame saved ", path)
	print("CAPTURE done ", CAPTURES.size(), " PNGs at 1920×1080")
	quit()


func _reject_existing_output(path: String) -> bool:
	if not (FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)):
		return false
	printerr("Capture output already exists: ", path)
	quit(1)
	return true
