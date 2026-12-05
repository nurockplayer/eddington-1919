extends SceneTree

const CAMP := preload("camp.tscn")
const CAPTURE_SIZE := Vector2i(1920, 1080)
const CAPTURE_NAMES := [
	"01-golden-morning", "02-cortie-refractor", "03-shadow-bands",
	"04-totality", "05-two-instruments", "06-cortie-sharp", "07-astrograph-warped",
]

func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		root.title = "The Sobral Eclipse · 29 May 1919"
		root.min_size = Vector2i(960, 540)
		root.add_child(CAMP.instantiate())
		return
	if args.size() != 2 or args[0] != "--capture-dir" or args[1].is_empty():
		push_error("Usage: play.sh [--capture-dir <path>]")
		quit(2)
		return
	if DisplayServer.get_name() == "headless":
		push_error("Sobral PNG capture requires a Forward+ display")
		quit(2)
		return

	var directory := ProjectSettings.globalize_path(args[1])
	if not directory.is_absolute_path():
		directory = OS.get_environment("PWD").path_join(directory)
	var status := DirAccess.make_dir_recursive_absolute(directory)
	if status != OK:
		push_error("Could not create %s (%s)" % [directory, error_string(status)])
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = CAPTURE_SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camp := CAMP.instantiate()
	viewport.add_child(camp)
	print("CAPTURE staging ", directory)
	for index in CAPTURE_NAMES.size():
		if index < 5:
			camp.select_preset(index)
		else:
			camp.set_eyepiece(true, index - 5)
		# Allow the static sky reflection and the viewport to settle after the cut.
		for frame in 3:
			await RenderingServer.frame_post_draw
		var filename := directory.path_join(CAPTURE_NAMES[index] + ".png")
		status = _write_capture(viewport.get_texture().get_image(), filename)
		if status != OK:
			push_error("Could not save %s (%s)" % [filename, error_string(status)])
			quit(1)
			return
		print("CAPTURE saved ", filename)
	quit()


static func _write_capture(image: Image, filename: String) -> Error:
	var staging := filename.get_base_dir().path_join(".sobral-" + Crypto.new().generate_random_bytes(12).hex_encode())
	var status := DirAccess.make_dir_absolute(staging)
	if status != OK:
		return status

	var staged_png := staging.path_join("frame.png")
	status = image.save_png(staged_png)
	if status == OK:
		# Rename within the capture filesystem to replace the directory entry.
		status = DirAccess.rename_absolute(staged_png, filename)
	if status != OK and FileAccess.file_exists(staged_png):
		DirAccess.remove_absolute(staged_png)
	var cleanup := DirAccess.remove_absolute(staging)
	if cleanup != OK:
		push_error("Could not remove capture staging directory %s (%s)" % [staging, error_string(cleanup)])
	return status if status != OK else cleanup
