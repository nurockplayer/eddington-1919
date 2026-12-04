extends SceneTree

const SIZE := Vector2i(1920, 1080)
const FRAME_COUNT := 6 * 10
const Settings := preload("res://scripts/settings.gd")
const Stage := preload("res://v3/core/stage/model_stage.tscn")

var _viewport: SubViewport
var _output: String
var _receipt: PackedStringArray


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_output = OS.get_environment("EDD_CAPTURE_DIR")
	if args.size() != 1 or args[0].get_extension().to_lower() != "glb" or _output.is_empty():
		_fail("Supply one .glb path and set EDD_CAPTURE_DIR.")
		return
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		_fail("Stage capture requires windowed Forward+.")
		return

	print("CAPTURE staging")
	_viewport = SubViewport.new()
	_viewport.size = SIZE
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	var preview := TextureRect.new()
	preview.texture = _viewport.get_texture()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	root.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var stage = Stage.instantiate()
	_viewport.add_child(stage)
	var result: Error = stage.load_model(args[0])
	if result != OK:
		_fail("Cannot stage %s: %s" % [args[0], error_string(result)])
		return
	result = DirAccess.make_dir_recursive_absolute(_output)
	if result != OK:
		_fail("Cannot create %s: %s" % [_output, error_string(result)])
		return

	_receipt = ["# Hero model stage", "", "- Model `%s`" % args[0],
		"- Locale `%s`, text scale `%s`, reduced motion `%s`" % [
			TranslationServer.get_locale(), Settings.text_scale, Settings.reduced_motion],
		"- Launcher `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"),
		"- Godot `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"), "",
		"| File | Pose | Pixels | Time (JST) |", "| --- | --- | --- | --- |"]

	print("CAPTURE draw expected")
	var names := ["wide", "arm_length", "three_quarter"]
	for index: int in range(names.size()):
		stage.pose(index)
		if not await _save(names[index] + ".png", names[index]):
			return
		if index == 0:
			print("CAPTURE first frame saved")

	stage.pose(stage.Shot.WIDE)
	for index: int in range(FRAME_COUNT):
		stage.turntable(float(index) / FRAME_COUNT)
		if not await _save("turntable_%03d.png" % index, "turntable %.1f s" % (index / 10.0)):
			return

	var receipt := FileAccess.open(_output.path_join("index.md"), FileAccess.WRITE)
	if receipt == null:
		_fail("Cannot write capture receipt: %s" % error_string(FileAccess.get_open_error()))
		return
	receipt.store_string("\n".join(_receipt) + "\n")
	receipt.close()
	print("CAPTURE done")
	quit()


func _save(file: String, pose: String) -> bool:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image.get_size() != SIZE or image.save_png(_output.path_join(file)) != OK:
		_fail("Cannot save native 1920×1080 frame %s." % file)
		return false
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600, true)
	_receipt.append("| %s | %s | 1920×1080 | %s JST |" % [file, pose, jst])
	return true


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
