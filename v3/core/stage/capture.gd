extends SceneTree

const SIZE := Vector2i(1920, 1080)
const FRAME_COUNT := 6 * 10
const COMPARATOR := "res://slice3d/scenes/comparator.tscn"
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
	if args.size() != 1 or args[0].get_extension().to_lower() not in ["glb", "tscn", "scn"] \
			or _output.is_empty():
		_fail("Supply one .glb, .tscn or .scn path and set EDD_CAPTURE_DIR.")
		return
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		_fail("Stage capture requires windowed Forward+.")
		return

	print("CAPTURE staging")
	_viewport = SubViewport.new()
	_viewport.size = SIZE
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	# The single shadow-casting spotlight gets a full 2048² map in this viewport.
	_viewport.positional_shadow_atlas_size = 4096
	_viewport.positional_shadow_atlas_16_bits = false
	_viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	_viewport.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED
	_viewport.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED
	_viewport.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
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
	# Let the one-shot room probe finish filtering before any still is saved.
	for frame: int in range(16):
		await process_frame
		await RenderingServer.frame_post_draw
	var names := ["wide", "arm_length", "three_quarter"]
	var arm_readouts: PackedStringArray
	for index: int in range(names.size()):
		stage.pose(index)
		var image := await _save(names[index] + ".png", names[index])
		if image == null:
			return
		if index == 0:
			print("CAPTURE first frame saved")
		if index == stage.Shot.DETAIL:
			arm_readouts = _measure_arm_length(image, stage, args[0])
			if not stage.focus_markers.is_empty():
				arm_readouts.append("- Primary focus: `%s`." % stage.focus_markers[0].name)

	for index: int in range(1, stage.focus_markers.size()):
		stage.pose(stage.Shot.DETAIL, index)
		var focus_name: StringName = stage.focus_markers[index].name
		if await _save("arm_length_%02d_%s.png" % [index, focus_name], "arm's length · %s" % focus_name) == null:
			return

	stage.pose(stage.Shot.WIDE)
	for index: int in range(FRAME_COUNT):
		stage.turntable(float(index) / FRAME_COUNT)
		if await _save("turntable_%03d.png" % index, "turntable %.1f s" % (index / 10.0)) == null:
			return

	_receipt.append_array(arm_readouts)
	var receipt := FileAccess.open(_output.path_join("index.md"), FileAccess.WRITE)
	if receipt == null:
		_fail("Cannot write capture receipt: %s" % error_string(FileAccess.get_open_error()))
		return
	receipt.store_string("\n".join(_receipt) + "\n")
	receipt.close()
	print("CAPTURE done")
	quit()


func _save(file: String, pose: String) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image.get_size() != SIZE or image.save_png(_output.path_join(file)) != OK:
		_fail("Cannot save native 1920×1080 frame %s." % file)
		return null
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600, true)
	_receipt.append("| %s | %s | 1920×1080 | %s JST |" % [file, pose, jst])
	return image


func _measure_arm_length(image: Image, stage: Node3D, model: String) -> PackedStringArray:
	var lines := PackedStringArray(["", "## Arm’s-length readouts", ""])
	if model == COMPARATOR:
		var band: MeshInstance3D = stage.get_node("Turntable/Placement/Comparator/Drum/ScaleBand")
		var camera: Camera3D = stage.get_node("Camera")
		# Sample the middle of the silver wall along the authored lamp stripe in metal.gdshader.
		var middle := Vector3(0.01275, 0, 0)
		var view := (band.to_local(camera.global_position) - middle).normalized()
		var radial := Vector2(view.y + 0.66 * 0.62, view.z - 0.66 * 0.37).normalized() * 0.03195
		var pixel := Vector2i(camera.unproject_position(band.to_global(middle + Vector3(0, radial.x, radial.y))))
		var rgb := _sample_rgb(image, pixel)
		lines.append("- Drum silver, lit stripe at %s: RGB %s, |R − B| = %d (target ≤10)."
			% [pixel, rgb, absi(rgb.x - rgb.z)])

	var left := Vector2i(8, int(SIZE.y * 0.90))
	var right := Vector2i(SIZE.x - 9, left.y)
	var left_rgb := _sample_rgb(image, left)
	var right_rgb := _sample_rgb(image, right)
	var luma := Vector3(0.2126, 0.7152, 0.0722)
	lines.append("- Ground at the lower left and right edges: RGB %s at %s and %s at %s,"
		% [left_rgb, left, right_rgb, right]
		+ " darker edge luma %.1f/255 (target ≥25)."
		% minf(Vector3(left_rgb).dot(luma), Vector3(right_rgb).dot(luma)))

	image.convert(Image.FORMAT_RGB8)
	var pixels := image.get_data()
	var clipped := 0
	for offset: int in range(0, pixels.size(), 3):
		if pixels[offset] == 255 or pixels[offset + 1] == 255 or pixels[offset + 2] == 255:
			clipped += 1
	lines.append("- Pixels with any RGB channel at 255: %d of %d." % [clipped, SIZE.x * SIZE.y])
	return lines


func _sample_rgb(image: Image, pixel: Vector2i) -> Vector3i:
	var total := Vector3.ZERO
	for y: int in range(pixel.y - 2, pixel.y + 3):
		for x: int in range(pixel.x - 2, pixel.x + 3):
			var color := image.get_pixel(x, y)
			total += Vector3(color.r, color.g, color.b)
	return Vector3i((total * (255.0 / 25.0)).round())


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
