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
	if not act.cloud_deck.effect.enabled:
		await act.cloud_deck.textures_ready
	# The effect allocates its buffers on the first render callback.
	await _picture(-150.0)

	receipt.append("# Príncipe sky gates")
	receipt.append("")
	receipt.append("Launcher: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.append("")
	receipt.append("Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	receipt.append("")
	receipt.append("| Still | State | Locale | Text scale | Reduced motion | Size | Time |")
	receipt.append("| --- | --- | --- | --- | --- | --- | --- |")

	print("CAPTURE draw expected")
	await _still("storm-daylight-wide", "Storm daylight, thin", -150.0)
	print("CAPTURE first frame saved")
	await _still("totality-wide", "Mid-totality, thin", act.c3 * 0.5)
	act.get_node("Stage/Contact").make_current()
	# Twenty one-second samples across the half-open 20-second interval.
	for second in range(-10, 10):
		var name := "c2-%s-%02d" % ["minus" if second < 0 else "plus", absi(second)]
		await _still(name, "C2 %+d s, thin" % second, float(second))
	act.get_node("Stage/Wide").make_current()
	var late: float = act.c3 * 0.85
	var cloud_crops: Array[Image] = []
	for cloud in range(3):
		var label: String = ["thinnest", "thin", "thick"][cloud]
		act.cloud_state = cloud
		var picture := await _still("totality-cloud-" + label, "Late totality, " + label, late)
		cloud_crops.append(_sun_crop(picture))
	act.cloud_state = 1
	var repeat := _sun_crop(await _picture(late))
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

	act.get_node("Stage/Contact").make_current()
	for contact in [[-1.0, "C2 −1 s"], [act.c3, "C3"]]:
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


func _sun_crop(picture: Image) -> Image:
	var camera := viewport.get_camera_3d()
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	var centre := Vector2i(camera.unproject_position(camera.global_position + sun * 100.0))
	return picture.get_region(Rect2i(centre - Vector2i(48, 48), Vector2i(96, 96)))


func _still(name: String, state: String, seconds: float) -> Image:
	var picture := await _picture(seconds)
	var path := output.path_join(name + ".png")
	var status := picture.save_png(path)
	if status != OK:
		printerr("Could not save %s: %s" % [path, error_string(status)])
		quit(1)
		return picture
	receipt.append("| [%s.png](<%s>) | %s | %s | %s | %s | %s | %s JST |" % [
		name, path, state, settings.get_value("ui", "language"),
		settings.get_value("ui", "text_scale"), settings.get_value("ui", "reduced_motion"),
		picture.get_size(), Time.get_datetime_string_from_system(false, true),
	])
	return picture


func _write_receipt(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string("\n".join(receipt) + "\n")
	return file.get_error()
