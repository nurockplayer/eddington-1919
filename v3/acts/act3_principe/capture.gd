extends SceneTree

const Act := preload("res://v3/acts/act3_principe/act3.tscn")
const SIZE := Vector2i(1920, 1080)

var output := OS.get_environment("EDD_CAPTURE_DIR")
var viewport: SubViewport
var act: Node3D
var receipt := PackedStringArray()
var settings := ConfigFile.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	if settings.load(OS.get_environment("EDD_SETTINGS_PATH")) != OK:
		printerr("Could not read isolated Act 3 capture settings")
		quit(1)
		return
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var display := SubViewportContainer.new()
	root.add_child(display)
	display.add_child(viewport)
	act = Act.instantiate()
	act.playing = false
	viewport.add_child(act)
	var clouds = act.cloud_deck.effect
	if not act.cloud_deck.effect.enabled:
		await act.cloud_deck.textures_ready
	# The first callback initializes the pipelines. The next one allocates and draws the cloud buffers.
	await RenderingServer.frame_post_draw
	var storm := await _picture(-150.0)
	var cloud_size: Vector2i = clouds.last_size / (1 << clouds.resolution_scale)
	if cloud_size != SIZE / 4 or storm.get_size() != SIZE:
		printerr("Expected %s quarter-resolution play cloud pixels, got %s" % [SIZE / 4, cloud_size])
		quit(1)
		return

	receipt.append("# Príncipe sky gates")
	receipt.append("")
	receipt.append("Launcher: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.append("")
	receipt.append("Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	receipt.append("")
	receipt.append("Play cloud raymarch: %s. Stills: %s." % [cloud_size, SIZE])
	receipt.append("")
	receipt.append("| Still | State | Locale | Text scale | Reduced motion | Size | Time |")
	receipt.append("| --- | --- | --- | --- | --- | --- | --- |")

	print("CAPTURE draw expected")
	var mid: float = act.c3 * 0.5
	var wide: Camera3D = act.get_node("Stage/Wide")
	var glance: Camera3D = act.get_node("Stage/Contact")
	var totality_wide := await _still("totality-wide", "Mid-totality, thin", mid)
	print("CAPTURE first frame saved")
	glance.make_current()
	await _still("totality-glance", "Mid-totality, thin", mid)
	# Twenty one-second samples across the half-open 20-second interval.
	var previous := Image.new()
	var last_luma := INF
	var luma_trace := PackedStringArray()
	for second in range(-10, 10):
		var name := "c2-%s-%02d" % ["minus" if second < 0 else "plus", absi(second)]
		var picture := await _still(name, "C2 %+d s, thin" % second, float(second))
		var luma := _frame_luma(picture)
		luma_trace.append("%d: %.3f" % [second, luma * 255.0])
		if (second <= 0 and luma >= last_luma) or (second > 0 and luma <= last_luma) \
				or picture.get_data() == previous.get_data():
			printerr("Rendered C2 exposure did not progress at %+d s: %s" % [second, ", ".join(luma_trace)])
			quit(1)
			return
		previous = picture
		last_luma = luma
	receipt.append("")
	receipt.append("C2 glance mean rendered luma (8-bit scale): " + ", ".join(luma_trace))
	var cloud_crops: Array[Image] = []
	var glance_ends: Array[Image] = []
	for view in ["wide", "glance"]:
		(wide if view == "wide" else glance).make_current()
		for cloud in range(3):
			var label: String = ["thinnest", "thin", "thick"][cloud]
			act.cloud_state = cloud
			var picture := await _still("cloud-%s-%s" % [view, label], "Mid-totality, %s, %s" % [view, label], mid)
			if view == "wide":
				cloud_crops.append(_sun_crop(picture))
			elif cloud != 1:
				glance_ends.append(picture)
	wide.make_current()
	act.cloud_state = 1
	var repeat := _sun_crop(await _picture(mid))
	if repeat.get_data() != cloud_crops[1].get_data():
		printerr("Cloud seek changed the pixels around the Sun at the same clock time")
		quit(1)
		return
	if cloud_crops[0].get_data() == cloud_crops[1].get_data() \
			or cloud_crops[1].get_data() == cloud_crops[2].get_data():
		printerr("Cloud variants rendered identical pixels around the Sun")
		quit(1)
		return
	receipt.append("")
	receipt.append("A repeat seek to the thin state after the thick state matched the 96 × 96 px Sun crop byte for byte.")
	print("CAPTURE cloud seek: repeated Sun crop is identical; adjacent coverage cases differ")

	_save_still(storm, "storm-daylight-wide", "Storm daylight wide, C2 −150 s")

	var difference := _variant_difference(glance_ends[0], glance_ends[1])
	var sky_mask := wide.cull_mask
	wide.cull_mask = 0
	var sky_only := await _draw_picture()
	clouds.enabled = false
	var cloudless := await _draw_picture()
	clouds.enabled = true
	wide.cull_mask = sky_mask
	var metrics := _wide_metrics(wide, totality_wide, sky_only, cloudless)
	var summary := ("Glance thick vs thinnest: %.2f%% differ by ≥ 12 RGB levels. "
		+ "Wide sky cloud cover: %.2f%%. Band: %d/255 maximum channel, %.2f° maximum height.") % [
		100.0 * difference, 100.0 * metrics.x, int(metrics.y), metrics.z]
	print("CAPTURE ", summary)
	if difference <= 0.10 or metrics.x < 0.50 or metrics.y >= 255 or metrics.z <= 0.0 or metrics.z > 3.0:
		printerr("Totality pixels did not meet the cloud or band thresholds")
		quit(1)
		return
	receipt.append("")
	receipt.append(summary)

	glance.make_current()
	for contact in [[-2.0, "C2 −2 s"], [-1.0, "C2 −1 s"], [act.c3, "C3"]]:
		var glint := await _contact_glint_delta(contact[0])
		var increase := glint.x
		if increase < 4.0 / 255.0:
			printerr("Contact bead is missing behind the cloud veil at %s (peak luma gain %.4f)" % [contact[1], increase])
			quit(1)
			return
		var result := "%s bead has a peak luma gain of %.4f through the veil." % [contact[1], increase]
		receipt.append("")
		receipt.append(result)
		print("CAPTURE ", result)
		if contact[0] == -1.0:
			var width := "C2 −1 s bead diameter at 20%% of peak: %.1f px." % glint.y
			print("CAPTURE ", width)
			if glint.y < 10.0 or glint.y > 20.0:
				printerr("C2 −1 s bead diameter must be 10–20 px")
				quit(1)
				return
			receipt.append(width)

	var index: String = OS.get_cmdline_user_args()[0]
	var status := DirAccess.make_dir_recursive_absolute(index.get_base_dir())
	if status == OK:
		status = _write_receipt(index)
	if status == OK:
		status = _write_receipt(output.path_join("index.md"))
	if status != OK:
		printerr("Could not write Act 3 capture receipt: %s" % error_string(status))
		quit(1)
		return
	print("CAPTURE done")
	quit()


func _picture(seconds: float) -> Image:
	act.seek(seconds)
	return await _draw_picture()


func _draw_picture() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _contact_glint_delta(seconds: float) -> Vector2:
	var contact := _sun_crop(await _picture(seconds))
	# Leave the clock, cloud veil and direct scene lighting at the same state.
	act.sky_material.set_shader_parameter("diamond", 0.0)
	RenderingServer.call_on_render_thread(func() -> void: act.cloud_deck.effect.contact_bead = Vector4.ZERO)
	var muted := _sun_crop(await _draw_picture())
	var peak := 0.0
	var gains := PackedFloat32Array()
	for y in range(contact.get_height()):
		for x in range(contact.get_width()):
			var increase := contact.get_pixel(x, y).get_luminance() - muted.get_pixel(x, y).get_luminance()
			gains.append(increase)
			peak = maxf(peak, increase)
	var area := 0
	for gain in gains:
		if gain > 0.20 * peak:
			area += 1
	return Vector2(peak, 2.0 * sqrt(area / PI))


func _variant_difference(first: Image, second: Image) -> float:
	first.convert(Image.FORMAT_RGB8)
	second.convert(Image.FORMAT_RGB8)
	var a := first.get_data()
	var b := second.get_data()
	var changed := 0
	for i in range(0, a.size(), 3):
		if absi(a[i] - b[i]) >= 12 or absi(a[i + 1] - b[i + 1]) >= 12 or absi(a[i + 2] - b[i + 2]) >= 12:
			changed += 1
	return float(changed) / (SIZE.x * SIZE.y)


func _wide_metrics(camera: Camera3D, frame: Image, sky: Image, clear: Image) -> Vector3:
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	var sky_pixels := 0
	var cloud_pixels := 0
	var band_peak := 0.0
	var band_height := 0.0
	for x in range(0, SIZE.x, 4):
		var base := INF
		var top := -INF
		for y in range(0, SIZE.y, 2):
			var ray := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5))
			var altitude := rad_to_deg(asin(ray.y))
			var pixel := frame.get_pixel(x, y)
			if altitude > 2.0 and ray.dot(sun) < cos(deg_to_rad(5.0)) and pixel.is_equal_approx(sky.get_pixel(x, y)):
				sky_pixels += 1
				if clear.get_pixel(x, y).get_luminance() - pixel.get_luminance() >= 6.0 / 255.0:
					cloud_pixels += 1
			if altitude > -4.0 and altitude < 12.0 and pixel.r > 0.38 and pixel.r - pixel.b > 0.14:
				base = minf(base, altitude)
				top = maxf(top, altitude)
				band_peak = maxf(band_peak, maxf(pixel.r, maxf(pixel.g, pixel.b)))
		band_height = maxf(band_height, top - base)
	return Vector3(float(cloud_pixels) / sky_pixels, roundf(band_peak * 255.0), band_height)


func _frame_luma(picture: Image) -> float:
	var sum := 0.0
	for y in range(0, SIZE.y, 8):
		for x in range(0, SIZE.x, 8):
			sum += picture.get_pixel(x, y).get_luminance()
	return sum / (SIZE.x * SIZE.y / 64.0)


func _sun_crop(picture: Image) -> Image:
	var camera := viewport.get_camera_3d()
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	var centre := Vector2i(camera.unproject_position(camera.global_position + sun * 100.0))
	return picture.get_region(Rect2i(centre - Vector2i(48, 48), Vector2i(96, 96)))


func _still(name: String, state: String, seconds: float) -> Image:
	var picture := await _picture(seconds)
	_save_still(picture, name, state)
	return picture


func _save_still(picture: Image, name: String, state: String) -> void:
	var path := output.path_join(name + ".png")
	var status := picture.save_png(path)
	if status != OK:
		printerr("Could not save %s: %s" % [path, error_string(status)])
		quit(1)
		return
	receipt.append("| [%s.png](<%s>) | %s | %s | %s | %s | %s | %s JST |" % [
		name, path, state, settings.get_value("ui", "language"),
		settings.get_value("ui", "text_scale"), settings.get_value("ui", "reduced_motion"),
		picture.get_size(), Time.get_datetime_string_from_system(false, true),
	])


func _write_receipt(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string("\n".join(receipt) + "\n")
	return file.get_error()
