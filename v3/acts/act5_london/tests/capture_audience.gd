extends SceneTree

const HALL := preload("../scenes/burlington_hall.tscn")
const Hall := preload("../burlington_hall.gd")
const SIZE := Vector2i(1920, 1080)
const LUMA := Vector3(0.2126, 0.7152, 0.0722)
const MASK_CODE := """
shader_type spatial;
render_mode unshaded, fog_disabled;
varying vec3 seat_data;
void vertex() {
	seat_data = vec3(VERTEX.y, INSTANCE_CUSTOM.a, NORMAL.z);
}
void fragment() {
	float region = UV2.x;
	float view_angle = dot(NORMAL, VIEW);
	bool back = abs(region - 0.5) < 0.01 && seat_data.x > 0.85 && seat_data.z > 0.45;
	bool rim = region < 0.3 && seat_data.x > seat_data.y && view_angle > 0.06 && view_angle < 0.50;
	ALBEDO = vec3(float(back), float(rim), 0.0);
}
"""

var _viewport := SubViewport.new()
var _active: Node3D
var _output := OS.get_environment("EDD_CAPTURE_DIR")


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	print("CAPTURE staging")
	var args := OS.get_cmdline_user_args()
	var receipt := FileAccess.open(args[2].path_join("index.md"), FileAccess.WRITE)
	var perf := FileAccess.open(_output.path_join("performance.tsv"), FileAccess.WRITE)
	receipt.store_line("# Act 5 seated audience\n\nCandidate `%s`, baseline `%s`\n" % [args[0], args[1]])
	receipt.store_line("Command: `%s`\n" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.store_line("Godot: `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	GameSettings.load_settings()
	L.apply(GameSettings.language)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	root.add_child(container)
	container.add_child(_viewport)
	_viewport.size = SIZE
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var viewport_rid := _viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)

	var after := HALL.instantiate() as Hall
	var before := HALL.instantiate()
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(args[3])
	var error := script.reload()
	if error != OK:
		printerr("CAPTURE ERROR: baseline source failed to compile: ", error)
		before.free()
		after.free()
		quit(1)
		return
	before.set_script(script)

	print("CAPTURE draw expected")
	await _mount(after)
	var wide := _viewport.get_texture().get_image()
	if not _save(wide, "wide", "Play camera after the eclipse slide seats", receipt):
		before.free()
		quit(1)
		return
	print("CAPTURE first frame saved")

	perf.store_line("pair\tstate\tforced_wall_ms\tviewport_gpu_ms\tvisible_draw_calls\tvisible_triangles")
	for pair in range(1, 4):
		var order := [after, before] if pair == 2 else [before, after]
		for hall: Node3D in order:
			await _mount(hall)
			await process_frame
			var times := _force_frames()
			var stats := _render_counts()
			perf.store_line("%d\t%s\t%.3f\t%.3f\t%d\t%d" %
				[pair, "before" if hall == before else "after", times.x, times.y, stats.x, stats.y])

	await _mount(after)
	before.free()
	var audience := after.get_node("Audience") as Node3D
	var with_audience := _render_counts()
	audience.hide()
	await _draw()
	var audience_counts := with_audience - _render_counts()
	audience.show()
	perf.store_line("all\taudience delta\t\t\t%d\t%d" % [audience_counts.x, audience_counts.y])
	perf.close()

	var camera := after.get_node("Seat") as Camera3D
	var row_sizes := {}
	for figure: Dictionary in audience.figures:
		if not row_sizes.has(figure.row):
			row_sizes[figure.row] = []
		row_sizes[figure.row].append(camera.unproject_position(figure.chin).y -
			camera.unproject_position(figure.crown).y)
	for row in range(1, 7):
		receipt.store_line("- Row %d (front to back), head height %.1f–%.1f px" %
			[row, row_sizes[row].min(), row_sizes[row].max()])
	receipt.store_line("- Audience visible pass delta, %d draw calls and %d triangles" %
		[audience_counts.x, audience_counts.y])
	_record(_output.path_join("performance.tsv"), "Three paired forced draws and visible-pass counters", "TSV", receipt)

	var seat := camera.transform
	camera.position = Vector3(2.05, 1.75, 5.02)
	camera.look_at(Vector3(2.31, 1.19, 2.52))
	await _draw()
	var close := _viewport.get_texture().get_image()
	if not _save(close, "nearest-rows", "Rear close of the nearest occupied benches", receipt):
		quit(1)
		return
	camera.transform = seat
	var meter := await _measure_wide(after, audience, wide)
	receipt.store_line("- Mean Rec.709 encoded luma on the wide, backs/shoulders %.2f (%d px), head rims %.2f (%d px)" %
		[meter.x, int(meter.z), meter.y, int(meter.w)])
	receipt.close()
	print("Audience GPU: %d calls, %d triangles. Luma: backs %.2f, rims %.2f." %
		[audience_counts.x, audience_counts.y, meter.x, meter.y])
	print("CAPTURE done")
	quit(0 if audience_counts.x <= 12 and audience_counts.y <= 120000
		and meter.x >= 8.0 and meter.y >= 17.0 and meter.y <= 31.0 else 1)


func _mount(hall: Node3D) -> void:
	if _active != hall:
		if _active != null:
			_viewport.remove_child(_active)
		_viewport.add_child(hall)
		_active = hall
		(hall.get_node("HUD") as CanvasLayer).hide()
		(hall.get_node("Seat") as Camera3D).make_current()
		hall._show_slide_change(hall.SEATING_SECONDS)
	await _draw()


func _draw() -> void:
	for i in 3:
		await RenderingServer.frame_post_draw


func _force_frames() -> Vector2:
	var wall: Array[float] = []
	var gpu: Array[float] = []
	var rid := _viewport.get_viewport_rid()
	for i in 9:
		var started := Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		# The readback fences the forced draw equally for both versions.
		_viewport.get_texture().get_image()
		if i >= 2:
			wall.append((Time.get_ticks_usec() - started) / 1000.0)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	wall.sort()
	gpu.sort()
	return Vector2(wall[3], gpu[3])


func _render_counts() -> Vector2i:
	return Vector2i(
		_viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		_viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))


func _measure_wide(hall: Hall, audience: Node3D, wide: Image) -> Vector4:
	# The diagnostic pass keeps the same depth occlusion and marks only actual
	# audience pixels. Red is rear coat above the waist, green is a grazing head.
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	for child: Node in hall.find_children("*", "GeometryInstance3D", true, false):
		(child as GeometryInstance3D).material_override = black
	var shader := Shader.new()
	shader.code = MASK_CODE
	var mask_material := ShaderMaterial.new()
	mask_material.shader = shader
	for batch: MultiMeshInstance3D in audience.get_children():
		batch.material_override = mask_material
	await _draw()
	var mask := _viewport.get_texture().get_image()
	mask.convert(Image.FORMAT_RGB8)
	wide.convert(Image.FORMAT_RGB8)
	var pixels := wide.get_data()
	var flags := mask.get_data()
	var sums := Vector2.ZERO
	var counts := Vector2i.ZERO
	for i in range(0, flags.size(), 3):
		var region := 0 if flags[i] > 127 else (1 if flags[i + 1] > 127 else -1)
		if region >= 0:
			sums[region] += Vector3(pixels[i], pixels[i + 1], pixels[i + 2]).dot(LUMA)
			counts[region] += 1
	return Vector4(sums.x / counts.x, sums.y / counts.y, counts.x, counts.y)


func _save(image: Image, name: String, state: String, receipt: FileAccess) -> bool:
	var path := _output.path_join(name + ".png")
	if image.get_size() != SIZE or image.save_png(path) != OK:
		printerr("CAPTURE ERROR: could not save native ", name)
		return false
	_record(path, state, "1920×1080", receipt)
	return true


func _record(path: String, state: String, dimensions: String, receipt: FileAccess) -> void:
	receipt.store_line("- [%s](<%s>) — %s, %s, locale %s, text_scale %s, reduced_motion %s, %s JST" %
		[path.get_file(), path, state, dimensions, GameSettings.language, GameSettings.text_scale,
			GameSettings.reduced_motion, Time.get_datetime_string_from_system(false, true)])
