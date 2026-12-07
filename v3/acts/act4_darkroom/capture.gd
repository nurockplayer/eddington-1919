extends SceneTree

const ROOM := preload("res://v3/acts/act4_darkroom/scenes/darkroom_room.tscn")
const Set := preload("res://v3/acts/act4_darkroom/room.gd")
const Settings := preload("res://scripts/settings.gd")
const SIZE := Vector2i(1920, 1080)

var viewport := SubViewport.new()
var output := OS.get_environment("EDD_CAPTURE_DIR")
var receipt: FileAccess
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	Settings.load_settings()
	TranslationServer.set_locale(Settings.language)
	receipt = FileAccess.open(output.path_join("index.md"), FileAccess.WRITE)
	receipt.store_line("# Act IV · Cambridge Observatory, late August 1919")
	receipt.store_line("\nCommit `%s`" % OS.get_cmdline_user_args()[0])
	receipt.store_line("\nLauncher `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.store_line("\nGodot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))

	# Render the native acceptance viewport even when the desktop window is smaller.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	root.add_child(container)
	viewport.size = SIZE
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
	var room := ROOM.instantiate()
	viewport.add_child(room)

	var bench := room.get_node("BenchMount/Bench")
	var rig := bench.get_node("Rig")
	var camera := rig.get_node("Camera3D") as Camera3D
	var plate := bench.get_node("Attachments/ComparatorBase/Comparator/Carriage/Stage/Principe") as Node3D
	var ledger := bench.get_node("Attachments/LedgerSpread/Ledger") as Node3D
	(room.get_node("BenchFocus") as Control).grab_focus()

	print("CAPTURE draw expected")
	await RenderingServer.frame_post_draw
	for frame in range(601):
		await RenderingServer.frame_post_draw
		if frame % 60 != 0:
			continue
		var image := viewport.get_texture().get_image()
		if frame == 0:
			_save(image, "bench-wide", "Seated wide, plate W lit")
			_measure(image, camera, plate, ledger)
			print("CAPTURE first frame saved")
		_save(image, "rain-%02d" % (frame / 60.0), "Seated wide, rain at %d s" % (frame / 60.0))

	_use_prop()
	await plate.picked_up
	_use_prop()
	await rig.pose_reached
	await RenderingServer.frame_post_draw
	_save(viewport.get_texture().get_image(), "drum-plate", "Closest drum dolly, plate W seated")

	_use_prop()
	await rig.pose_reached
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_save(viewport.get_texture().get_image(), "eyepiece-first-view", "First optical field, before centring or blink")
	receipt.close()
	var index := output.path_join("index.md")
	failed = DirAccess.copy_absolute(index, output.get_base_dir().path_join("index.md")) != OK or failed
	print("CAPTURE done")
	quit(1 if failed else 0)


func _use_prop() -> void:
	for key in [KEY_TAB, KEY_ENTER]:
		for pressed in [true, false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = pressed
			viewport.push_input(event, true)


func _save(image: Image, name_: String, state: String) -> void:
	var path := output.path_join(name_ + ".png")
	if image.get_size() != SIZE or image.save_png(path) != OK:
		failed = true
		printerr("Could not save native 1920×1080 frame: ", path)
		return
	_record(path, state, "1920×1080")


func _record(path: String, state: String, size_: String) -> void:
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600)
	receipt.store_line("- [%s](<%s>) · %s · %s · locale %s · text_scale %s · reduced_motion %s · %s JST" %
		[path.get_file(), path, state, size_, TranslationServer.get_locale(), Settings.text_scale, Settings.reduced_motion, jst])


func _measure(image: Image, camera: Camera3D, plate: Node3D, ledger: Node3D) -> void:
	var regions := {
		"Lit plate field": plate.to_global(Vector3(-0.041, 0.0011, 0.032)),
		"Off-stage plate field": Set.ENVELOPE + Vector3(0.025, 0.005, 0.0),
		"Window sky": Set.WINDOW + Vector3(-0.21, 0.25, 0.0),
		"Wall at 3.3 m": Vector3(-0.39, 0.146, -2.503),
		"Ledger paper": ledger.to_global(Vector3(0.096, 0.024, 0.030)),
	}
	var path := output.path_join("luminance.tsv")
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_line("region\tx\ty\tmedian luma (0–255)\tmin\tmax\tfraction of lit field")
	var lit := 0.0
	for label: String in regions:
		var pixel := Vector2i(camera.unproject_position(regions[label]))
		var values := PackedFloat32Array()
		for y in range(pixel.y - 5, pixel.y + 6):
			for x in range(pixel.x - 5, pixel.x + 6):
				var rgb := image.get_pixel(x, y)
				values.append(255.0 * (rgb.r * 0.2126 + rgb.g * 0.7152 + rgb.b * 0.0722))
		values.sort()
		var median := values[60]
		if label == "Lit plate field":
			lit = median
		out.store_line("%s\t%d\t%d\t%.1f\t%.1f\t%.1f\t%.3f" %
			[label, pixel.x, pixel.y, median, values[0], values[-1], median / lit])
	out.close()
	_record(path, "Seated wide, 11×11 pixel regions, Rec. 709 luma", "%d bytes" % FileAccess.get_size(path))
