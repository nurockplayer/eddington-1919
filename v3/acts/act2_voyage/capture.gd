extends SceneTree

const VOYAGE := preload("scenes/voyage_cabin.tscn")
const SIZE := Vector2i(1920, 1080)
const WIDE_REGIONS := {
	"Shade inside": Vector3(-0.530, 1.519, -0.349),
	"Paper under the lamp": Vector3(-0.328, 0.947, -0.137),
	"Wall left of the coat": Vector3(0.982, 1.35, -2.109),
	"Wall right of the door": Vector3(2.978, 1.12, -1.22),
}
const DOOR_DECK := Vector3(3.35, -0.010, -3.55)
const SEA_RAY := Vector3(0.577, -0.076, -0.813)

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
	var luma := PackedStringArray([
		"# Act 2 seat frame luminance", "",
		"Mean Rec. 709 luma of rendered sRGB pixels, 0–255. R/B uses mean sRGB channels.", "",
		"| Surface | Frame | Patch centre (x, y) | Width (px) | Mean luma | R/B |",
		"| --- | --- | ---: | ---: | ---: | ---: |",
	])
	for label: String in WIDE_REGIONS:
		luma.append(_measure_patch(wide, camera, label, "wide",
			cabin.to_global(WIDE_REGIONS[label]), 4))
	_comparison(wide, reference_dir.path_join("c-deck-door.png"), "wide-beside-c", "Wide beside target C")

	var chart_action := voyage.get_node("HUD/Controls/ChartAction") as Button
	chart_action.pressed.emit()
	camera.look_at(cabin.to_global(Vector3(-0.03, 1.085, 0.01)), cabin.global_basis.y)
	camera.fov = 45.0
	var chart := await _save("chart-dividers-down", "Seat looking down at the chart and dividers")
	_comparison(chart, reference_dir.path_join("b-divider-close.png"), "chart-beside-b", "Chart beside target B")

	camera.look_at(cabin.to_global(Vector3(2.32, 1.45, -2.107)), cabin.global_basis.y)
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(wide_fov) * 0.5) * 0.5))
	var door := await _save("door-2x", "Seat aimed at the weather door, double the wide focal length")
	luma.append(_measure_patch(door, camera, "Deck below the rail", "door-2x",
		cabin.to_global(DOOR_DECK), 7))
	luma.append(_measure_patch(door, camera, "Sea", "door-2x",
		camera.global_position + SEA_RAY * 50.0, 7))
	var sky_material: ShaderMaterial = voyage.get_node("NightSea").material_override
	var moon: Vector3 = sky_material.get_shader_parameter("moon_direction")
	var unlit: Vector3 = -sky_material.get_shader_parameter("moon_sunward")
	var moon_radius: float = sky_material.get_shader_parameter("moon_radius")
	var dark_ray := (moon + unlit * moon_radius * 0.52).normalized()
	var sky_ray := dark_ray.rotated(Vector3.UP, moon_radius * 1.65 * signf(unlit.dot(Vector3.UP.cross(moon))))
	luma.append(_measure_patch(door, camera, "Moon unlit half", "door-2x",
		camera.global_position + dark_ray * 50.0, 1))
	luma.append(_measure_patch(door, camera, "Sky beside Moon", "door-2x",
		camera.global_position + sky_ray * 50.0, 1))
	var luma_path := output.path_join("luminance.md")
	_write(luma_path, "\n".join(luma) + "\n")
	_record(luma_path, "Seat frame luminance samples", "8 patches")

	camera.transform = seat
	camera.fov = wide_fov
	for second in range(11):
		voyage.show_roll_at(float(second))
		await _save("roll-%02ds" % second, "Wide at %d s, cabin roll %.2f°" %
			[second, rad_to_deg(cabin.rotation.z)])

	var receipt := "\n".join([
		"# Act 2 cabin, look step 2", "", "Commit `%s`" % head, "",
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


func _measure_patch(image: Image, camera: Camera3D, label: String, frame: String,
		point: Vector3, half_width: int) -> String:
	var centre := Vector2i(camera.unproject_position(point).round())
	var width := 2 * half_width + 1
	var corner := centre - Vector2i(half_width, half_width)
	assert(Rect2i(Vector2i.ZERO, SIZE).encloses(Rect2i(corner, Vector2i(width, width))),
		"Luma patch outside the frame: " + label)
	var rgb := Vector3.ZERO
	for y in range(corner.y, corner.y + width):
		for x in range(corner.x, corner.x + width):
			var pixel := image.get_pixel(x, y)
			rgb += Vector3(pixel.r, pixel.g, pixel.b)
	var luma := rgb.dot(Vector3(0.2126, 0.7152, 0.0722)) * 255.0 / (width * width)
	var red_blue := "%.2f" % (rgb.x / rgb.z) if rgb.z > 0.0 else "—"
	return "| %s | %s | %s | %d | %.1f | %s |" % [label, frame, centre, width, luma, red_blue]


func _record(path: String, state: String, dimensions: String) -> void:
	rows.append("- [%s](<%s>) · %s · %s · locale %s · text_scale %s · reduced_motion %s · %s JST" %
		[path.get_file(), path, state, dimensions, L.current(), GameSettings.text_scale,
		GameSettings.reduced_motion, Time.get_datetime_string_from_system(false, true)])


func _write(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file != null, "Could not write " + path)
	file.store_string(content)
