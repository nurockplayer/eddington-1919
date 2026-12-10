extends SceneTree

const CASE := preload("res://v3/settings/scenes/settings_case.tscn")
const MEASURE := preload("res://v3/settings/case_measurements.gd")
const SIZE := Vector2i(1920, 1080)

var output := OS.get_environment("EDD_CAPTURE_DIR")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	var args := OS.get_cmdline_user_args()
	var review_dir := args[1]
	var result := DirAccess.make_dir_recursive_absolute(review_dir)
	if result != OK:
		_fail(review_dir, result)
		return
	var receipt := FileAccess.open(output.path_join("index.md"), FileAccess.WRITE)
	if receipt == null:
		_fail("index.md", FileAccess.get_open_error())
		return
	receipt.store_line("# Settings case\n")
	receipt.store_line("Commit `%s`" % args[0])
	receipt.store_line("\nLauncher `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.store_line("\nGodot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	receipt.store_line("Clearance is the nearest plate edge or projected control silhouette, measured from glyph bounds. Heights are projected glyph bounds. Frame shares use the vertical spans of the six plate faces together and the lid lining. Brass readings are median RGB from 5×5 px patches along both exposed side strips of each plate. Fall is the difference between the lightest channels in the brightest and darkest patches.\n")

	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	var viewport := SubViewport.new()
	root.add_child(container)
	container.add_child(viewport)
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	print("CAPTURE draw expected")
	var first := true
	for locale in ["en", "zh_TW"]:
		for scale in [1.0, 1.2]:
			GameSettings.language = locale
			GameSettings.text_scale = scale
			result = GameSettings.save_settings()
			if result != OK:
				_fail("isolated GameSettings", result)
				return
			var case := CASE.instantiate()
			viewport.add_child(case)
			for frame in 26:
				await RenderingServer.frame_post_draw
			var name := "settings-case-%s-%.1f.png" % [locale, scale]
			var path := output.path_join(name)
			var still := viewport.get_texture().get_image()
			result = still.save_png(path)
			if result == OK:
				result = DirAccess.copy_absolute(path, review_dir.path_join(name))
			if result != OK:
				_fail(path, result)
				return
			if first:
				print("CAPTURE first frame saved")
				first = false
			receipt.store_line("## [%s](%s)\n\nCase open, locale %s, text_scale %.1f, reduced_motion %s, %d×%d, %s JST" %
				[name, name, locale, scale, GameSettings.reduced_motion, SIZE.x, SIZE.y,
				Time.get_datetime_string_from_system(false, true)])
			receipt.store_line("File size %d bytes." % FileAccess.open(path, FileAccess.READ).get_length())
			_record_measurements(receipt, case, still)
			case.free()

	receipt.close()
	result = DirAccess.copy_absolute(output.path_join("index.md"), review_dir.path_join("index.md"))
	if result != OK:
		_fail("index.md", result)
		return
	print("CAPTURE done")
	quit()


func _record_measurements(receipt: FileAccess, case: Node3D, still: Image) -> void:
	var camera := case.get_node("Camera3D") as Camera3D
	var instrument := case.get_node("Dolly/Instrument") as Node3D
	var labels := case.get_node("Dolly/Labels") as Node3D
	var lining := instrument.find_child("Lid velvet lining", true, false) as MeshInstance3D
	var lining_rect := MEASURE.bounds(camera, lining, MEASURE.face(lining))
	var parts: Array[Rect2] = []
	receipt.store_line("\n| Plate | Label clearances (px) | Language name heights (px) | Lightest RGB | Darkest RGB | Fall | Peak sampled channel |")
	receipt.store_line("| --- | --- | --- | --- | --- | ---: | ---: |")
	for i in MEASURE.PLATES.size():
		var plate := instrument.get_node(MEASURE.PLATES[i] + " escutcheon") as MeshInstance3D
		var surface := MEASURE.face(plate)
		var plate_rect := MEASURE.bounds(camera, plate, surface)
		parts.append(plate_rect)
		var outlines := MEASURE.control_outlines(camera, instrument, i)
		var gaps := PackedStringArray()
		var heights := PackedStringArray()
		for label_name in [MEASURE.TITLES[i]] + MEASURE.DETENTS[i]:
			var label := labels.get_node(label_name) as Label3D
			var ink := MEASURE.glyph_bounds(camera, label)
			gaps.append("%s %.1f" % [label.text, MEASURE.label_gap(plate_rect, ink, outlines)])
			if i == 3 and label_name in MEASURE.DETENTS[3]:
				heights.append("%s %.1f" % [label.text, ink.size.y])
		var readings := _plate_readings(still, camera, plate, surface)
		var light: Vector3i = readings[0]
		var dark: Vector3i = readings[1]
		receipt.store_line("| %s | %s | %s | %s | %s | %d | %d |" % [
			MEASURE.PLATES[i], ", ".join(gaps), ", ".join(heights), light, dark,
			_max_channel(light) - _max_channel(dark), readings[2]])
	receipt.store_line("\nPlates %.1f%% of frame height. Lid lining %.1f%%.\n" % [
		100.0 * (parts[5].end.y - parts[0].position.y) / SIZE.y,
		100.0 * lining_rect.size.y / SIZE.y])


func _plate_readings(still: Image, camera: Camera3D, plate: MeshInstance3D, surface: AABB) -> Array:
	var light := Vector3i.ZERO
	var dark := Vector3i(255, 255, 255)
	var peak := 0
	for side in [0.065, 0.935]:
		for depth in [0.16, 0.27, 0.38, 0.50, 0.62, 0.73, 0.84]:
			var point := surface.position + surface.size * Vector3(side, 0, depth)
			var pixel := Vector2i(camera.unproject_position(plate.to_global(point)).round())
			var patch: Array[Vector3i] = []
			for y in range(-2, 3):
				for x in range(-2, 3):
					var color := still.get_pixelv(pixel + Vector2i(x, y))
					var rgb := Vector3i(color.r8, color.g8, color.b8)
					patch.append(rgb)
					peak = maxi(peak, _max_channel(rgb))
			patch.sort_custom(func(a: Vector3i, b: Vector3i): return _max_channel(a) < _max_channel(b))
			var median := patch[12]
			if _max_channel(median) > _max_channel(light):
				light = median
			if _max_channel(median) < _max_channel(dark):
				dark = median
	return [light, dark, peak]


func _max_channel(rgb: Vector3i) -> int:
	return maxi(rgb.x, maxi(rgb.y, rgb.z))


func _fail(path: String, result: Error) -> void:
	printerr("CAPTURE ERROR: %s: %s" % [path, error_string(result)])
	quit(1)
