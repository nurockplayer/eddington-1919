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
	clouds.resolution_scale = 0 # Raymarch every pixel of the still, independent of the window.
	if not act.cloud_deck.effect.enabled:
		await act.cloud_deck.textures_ready
	# The first callback initializes the pipelines. The next one allocates and draws the cloud buffers.
	await RenderingServer.frame_post_draw
	var storm := await _picture(-150.0)
	var cloud_size: Vector2i = clouds.last_size / (1 << clouds.resolution_scale)
	if cloud_size != SIZE or storm.get_size() != SIZE:
		printerr("Expected %s native cloud pixels, got %s" % [SIZE, cloud_size])
		quit(1)
		return

	receipt.append("# Príncipe sky gates")
	receipt.append("")
	receipt.append("Launcher: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.append("")
	receipt.append("Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	receipt.append("")
	receipt.append("Cloud raymarch and stills: %d × %d in the SubViewport." % [cloud_size.x, cloud_size.y])
	receipt.append("")
	receipt.append("| Still | State | Locale | Text scale | Reduced motion | Size | Time |")
	receipt.append("| --- | --- | --- | --- | --- | --- | --- |")

	print("CAPTURE draw expected")
	var mid: float = act.c3 * 0.5
	var wide: Camera3D = act.get_node("Stage/Wide")
	var glance: Camera3D = act.get_node("Stage/Contact")
	var sea: Camera3D = act.get_node("Stage/SeaGlance")
	await _still("totality-wide", "Mid-totality, thin", mid)
	print("CAPTURE first frame saved")
	glance.make_current()
	await _still("totality-glance", "Mid-totality, thin", mid)
	sea.make_current()
	await _still("totality-sea", "Mid-totality, WNW sea outlook, thin", mid)
	glance.make_current()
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
	for view in ["wide", "glance"]:
		(wide if view == "wide" else glance).make_current()
		for cloud in range(3):
			var label: String = ["thinnest", "thin", "thick"][cloud]
			act.cloud_state = cloud
			var picture := await _still("cloud-%s-%s" % [view, label], "Mid-totality, %s, %s" % [view, label], mid)
			if view == "wide":
				cloud_crops.append(_sun_crop(picture))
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

	var aureoles := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	for column in range(3):
		act.aureole_degrees = [1.5, 3.0, 5.5][column]
		for row in range(2):
			(wide if row == 0 else glance).make_current()
			var view := "wide" if row == 0 else "glance"
			var picture := await _still("aureole-%02d-%s" % [column + 1, view],
				"Mid-totality, %s, %.1f° aureole" % [view, act.aureole_degrees], mid)
			_place_tile(aureoles, picture, Vector2i(column * 640, 180 + row * 360))
	_save_still(aureoles, "grid-aureole", "1.5°, 3.0°, 5.5°, left to right. Wide above glance.")
	act.aureole_degrees = 3.0

	sea.make_current()
	var bands := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	for column in range(3):
		act.band_strength = [0.62, 1.0, 1.55][column]
		var picture := await _still("band-%02d" % [column + 1],
			"Mid-totality, sea outlook, %.2f× band" % act.band_strength, mid)
		_place_tile(bands, picture, Vector2i(column * 640, 360))
	_save_still(bands, "grid-band", "0.62×, 1.00×, 1.55×, left to right. Sea outlook.")
	act.band_strength = 1.0
	_save_still(storm, "storm-daylight-wide", "Storm daylight wide, C2 −150 s")

	glance.make_current()
	for contact in [[-2.0, "C2 −2 s"], [-1.0, "C2 −1 s"], [act.c3, "C3"]]:
		var increase := await _contact_glint_delta(contact[0])
		if increase < 4.0 / 255.0:
			printerr("Contact bead is missing behind the cloud veil at %s (peak luma gain %.4f)" % [contact[1], increase])
			quit(1)
			return
		var result := "%s bead has a peak luma gain of %.4f through the veil." % [contact[1], increase]
		receipt.append("")
		receipt.append(result)
		print("CAPTURE ", result)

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


func _contact_glint_delta(seconds: float) -> float:
	var contact := _sun_crop(await _picture(seconds))
	# Leave the clock, cloud veil and direct scene lighting at the same state.
	act.sky_material.set_shader_parameter("diamond", 0.0)
	var muted := _sun_crop(await _draw_picture())
	var peak := 0.0
	for y in range(contact.get_height()):
		for x in range(contact.get_width()):
			var increase := contact.get_pixel(x, y).get_luminance() - muted.get_pixel(x, y).get_luminance()
			peak = maxf(peak, increase)
	return peak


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


func _place_tile(grid: Image, picture: Image, at: Vector2i) -> void:
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	grid.blit_rect(picture, Rect2i(0, 0, 640, 360), at)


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
