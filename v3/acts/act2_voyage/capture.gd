extends SceneTree

const VOYAGE := preload("scenes/voyage_cabin.tscn")
const SIZE := Vector2i(1920, 1080)
const REGIONS := {
	"Wall by lamp": Vector3(-0.799, 1.26, -0.68),
	"Wall beyond coat": Vector3(1.633, 1.34, -2.107),
	"Ceiling": Vector3(0.96, 2.154, -1.55),
	"Sea through door": Vector3(2.31, 1.30, -2.08),
}

var viewport := SubViewport.new()
var output := OS.get_environment("EDD_CAPTURE_DIR")
var rows := PackedStringArray()


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	print("CAPTURE staging")
	var arguments := OS.get_cmdline_user_args()
	var head := arguments[0]
	var reference_dir := arguments[1]
	var acceptance_dir := arguments[2]
	GameSettings.load_settings()
	L.apply(GameSettings.language)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	root.add_child(container)
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)

	var voyage = VOYAGE.instantiate()
	viewport.add_child(voyage)
	voyage.get_node("HUD").hide()
	voyage.set_process(false)
	var cabin := voyage.get_node("Cabin") as Node3D
	var camera := cabin.get_node("Camera3D") as Camera3D
	var seat := camera.transform
	var wide_fov := camera.fov
	voyage.show_roll_at(0.0)
	print("CAPTURE draw expected")
	# Let the lamp's bounced light converge before reading the wide.
	await create_timer(1.2).timeout
	var wide := await _save("wide", "Seat facing the weather door, roll at 0 s")
	print("CAPTURE first frame saved")
	_read_luminance(wide, camera, cabin)
	_comparison(wide, reference_dir.path_join("c-deck-door.png"), "wide-beside-c", "Wide beside target C")

	camera.look_at(cabin.to_global(Vector3(-0.22, 1.052, 0.09)), cabin.global_basis.y)
	camera.fov = 46.0
	var chart := await _save("chart-dividers-down", "Seat looking down at the chart and dividers")
	_comparison(chart, reference_dir.path_join("b-divider-close.png"), "chart-beside-b", "Chart beside target B")

	camera.look_at(cabin.to_global(Vector3(2.29, 1.126, -2.107)), cabin.global_basis.y)
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(wide_fov) * 0.5) * 0.5))
	await _save("door-2x", "Seat aimed at the weather door, double the wide focal length")

	camera.transform = seat
	camera.fov = wide_fov
	for second in range(11):
		voyage.show_roll_at(float(second))
		await _save("roll-%02ds" % second, "Wide at %d s, cabin roll %.2f°" %
			[second, rad_to_deg(cabin.rotation.z)])

	var receipt := "\n".join([
		"# Act 2 cabin, look step 1", "", "Commit `%s`" % head, "",
		"Launcher `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"), "",
		"Godot `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"), "", "",
	]) + "\n".join(rows) + "\n"
	_write(output.path_join("index.md"), receipt)
	assert(DirAccess.make_dir_recursive_absolute(acceptance_dir) == OK)
	_write(acceptance_dir.path_join("index.md"), receipt)
	print("CAPTURE done")
	quit()


func _save(label: String, state: String) -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	assert(image.get_size() == SIZE, "Capture viewport must be native 1920×1080")
	_save_image(image, label, state)
	return image


func _comparison(left: Image, target_path: String, label: String, state: String) -> void:
	var right := Image.load_from_file(target_path)
	assert(right != null, "Could not load target " + target_path)
	assert(right.get_size() == SIZE, "Target must be native 1920×1080")
	right.convert(left.get_format())
	var pair := Image.create_empty(SIZE.x * 2, SIZE.y, false, left.get_format())
	pair.blit_rect(left, Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
	pair.blit_rect(right, Rect2i(Vector2i.ZERO, SIZE), Vector2i(SIZE.x, 0))
	_save_image(pair, label, state)


func _save_image(image: Image, label: String, state: String) -> void:
	var path := output.path_join(label + ".png")
	assert(image.save_png(path) == OK, "Could not save " + path)
	_record(path, state, "%d×%d" % [image.get_width(), image.get_height()])


func _read_luminance(image: Image, camera: Camera3D, cabin: Node3D) -> void:
	var path := output.path_join("wide-luminance.md")
	var lines := PackedStringArray([
		"# Wide frame luminance", "",
		"Mean Rec. 709 luma of the rendered sRGB pixel values, 0–255. Each patch is 21×21 pixels.", "",
		"| Surface | Patch centre (x, y) | Mean luma |",
		"| --- | ---: | ---: |",
	])
	for label: String in REGIONS:
		var centre := Vector2i(camera.unproject_position(cabin.to_global(REGIONS[label])).round())
		assert(Rect2i(Vector2i.ZERO, SIZE).encloses(Rect2i(centre - Vector2i(10, 10),
			Vector2i(21, 21))), "Luma patch outside the wide: " + label)
		var total := 0.0
		for y in range(centre.y - 10, centre.y + 11):
			for x in range(centre.x - 10, centre.x + 11):
				var rgb := image.get_pixel(x, y)
				total += (0.2126 * rgb.r + 0.7152 * rgb.g + 0.0722 * rgb.b) * 255.0
		lines.append("| %s | %s | %.1f |" % [label, centre, total / 441.0])
	_write(path, "\n".join(lines) + "\n")
	_record(path, "Wide frame luma samples", "4 patches of 21×21 px")


func _record(path: String, state: String, dimensions: String) -> void:
	rows.append("- [%s](<%s>) · %s · %s · locale %s · text_scale %s · reduced_motion %s · %s JST" %
		[path.get_file(), path, state, dimensions, L.current(), GameSettings.text_scale,
		GameSettings.reduced_motion, Time.get_datetime_string_from_system(false, true)])


func _write(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file != null, "Could not write " + path)
	file.store_string(content)
