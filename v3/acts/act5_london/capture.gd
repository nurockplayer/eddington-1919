extends SceneTree

const HALL := preload("scenes/burlington_hall.tscn")
const Hall := preload("burlington_hall.gd")
const SIZE := Vector2i(1920, 1080)
const METER := ["screen field", "vent glow", "wall", "column", "nearest head",
	"portrait face", "portrait coat"]

var _viewport := SubViewport.new()
var _output := OS.get_environment("EDD_CAPTURE_DIR")
var _receipt: FileAccess
var _luminance: FileAccess


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	print("CAPTURE staging")
	var args := OS.get_cmdline_user_args()
	var receipt_path := args[1].path_join("index.md")
	DirAccess.make_dir_recursive_absolute(receipt_path.get_base_dir())
	_receipt = FileAccess.open(receipt_path, FileAccess.WRITE)
	_luminance = FileAccess.open(_output.path_join("luminance.tsv"), FileAccess.WRITE)
	if _receipt == null or _luminance == null:
		printerr("CAPTURE ERROR: could not open the Act 5 receipt or luminance sidecar")
		quit(1)
		return
	_receipt.store_line("# Act 5 · The darkened meeting room\n")
	_receipt.store_line("Commit: `%s`\n" % args[0])
	_receipt.store_line("Command: `%s`\n" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	_receipt.store_line("Godot: `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	_luminance.store_line("view\tpatch\tx_px\ty_px\tmean_R_255\tmean_G_255\tmean_B_255\tmean_luma_255\tR_over_B")

	GameSettings.load_settings()
	L.apply(GameSettings.language)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	root.add_child(container)
	_viewport.size = SIZE
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(_viewport)

	var hall := HALL.instantiate() as Hall
	_viewport.add_child(hall)
	(hall.get_node("HUD") as CanvasLayer).hide()
	var camera := hall.get_node("Seat") as Camera3D
	var seat := camera.transform
	var wide_fov := camera.fov
	print("CAPTURE draw expected")
	var wide := await _save("wide", "Standing behind the lantern before the slide change")
	print("CAPTURE first frame saved")
	for patch in METER:
		_meter(wide, camera, hall.meter_points[patch], "wide", patch)
	_pair(wide, args[2], "wide-beside-a", "Wide beside target A")

	# Trigger the same slide change as the in-game action and step its tween
	# manually so stills represent the same times on every GPU.
	var action := hall.get_node("HUD/BoardAction") as Button
	action.pressed.emit()
	var change := hall.slide_change
	if change != null:
		change.pause()
		change.custom_step(0.56)
	camera.position = Vector3(0.49, 1.58, 5.99)
	camera.look_at(Vector3(0.015, 1.46, 5.22))
	camera.fov = 50.0
	var close := await _save("hand-seating", _receipt_state(
		"Standing lean toward the slide as it enters the carrier at 0.56 s",
		"Standing lean toward the final seated slide", GameSettings.reduced_motion))
	_pair(close, args[3], "hand-beside-b", "Hand seating the slide beside target B")

	camera.transform = seat
	camera.fov = wide_fov
	_write_image(wide, "slide-change-00s", _receipt_state(
		"Slide change 0 s, blank lantern field with slide in hand",
		"Slide change final pose, slide seated", GameSettings.reduced_motion))
	if change != null:
		change.custom_step(0.44)
	for second in range(1, 11):
		if change != null and second > 1 and second <= 3:
			change.custom_step(1.0)
		var frame := await _save("slide-change-%02ds" % second, _receipt_state(
			"Slide change at %d s" % second, "Slide change final pose at %d s" % second,
			GameSettings.reduced_motion))
		_meter(frame, camera, hall.meter_points["screen field"], "slide-change-%02ds" % second, "screen field")

	camera.look_at(Vector3(-1.18, 2.80, -5.94))
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(wide_fov) * 0.5) * 0.5))
	var platform := await _save("screen-portrait-2x", "Standing wide position, projection and portrait at twice the focal length")
	for patch in ["screen field", "portrait face", "portrait coat"]:
		_meter(platform, camera, hall.meter_points[patch], "screen-portrait-2x", patch)

	_record(_output.path_join("luminance.tsv"), "Encoded Rec.709 luma, means over 7 × 7 pixel patches", "TSV")
	_luminance.close()
	_receipt.close()
	print("CAPTURE done")
	quit()


func _save(name: String, state: String) -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image.get_size() != SIZE:
		printerr("CAPTURE ERROR: expected a 1920×1080 render, got ", image.get_size())
		quit(1)
	_write_image(image, name, state)
	return image


static func _receipt_state(intermediate: String, final: String, reduced_motion: bool) -> String:
	return final if reduced_motion else intermediate


func _pair(image: Image, reference_path: String, name: String, state: String) -> void:
	var reference := Image.load_from_file(reference_path)
	if reference.is_empty():
		printerr("CAPTURE ERROR: could not read target ", reference_path)
		quit(1)
		return
	reference.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	reference.convert(Image.FORMAT_RGB8)
	var left := image.duplicate() as Image
	left.convert(Image.FORMAT_RGB8)
	var pair := Image.create_empty(SIZE.x * 2, SIZE.y, false, Image.FORMAT_RGB8)
	pair.blit_rect(left, Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
	pair.blit_rect(reference, Rect2i(Vector2i.ZERO, SIZE), Vector2i(SIZE.x, 0))
	_write_image(pair, name, state)


func _write_image(image: Image, name: String, state: String) -> void:
	var path := _output.path_join(name + ".png")
	if image.save_png(path) != OK:
		printerr("CAPTURE ERROR: could not save ", path)
		quit(1)
		return
	_record(path, state, "%d×%d" % [image.get_width(), image.get_height()])


func _record(path: String, state: String, dimensions: String) -> void:
	_receipt.store_line("- [%s](<%s>) — %s, %s, locale %s, text_scale %s, reduced_motion %s, %s JST" %
		[path.get_file(), path, state, dimensions, GameSettings.language, GameSettings.text_scale,
			GameSettings.reduced_motion, Time.get_datetime_string_from_system(false, true)])


func _meter(image: Image, camera: Camera3D, world: Vector3, view: String, patch: String) -> void:
	var center := Vector2i(camera.unproject_position(world))
	var sum := Vector3.ZERO
	for y in range(center.y - 3, center.y + 4):
		for x in range(center.x - 3, center.x + 4):
			var pixel := image.get_pixel(x, y)
			sum += Vector3(pixel.r, pixel.g, pixel.b)
	var mean := sum * (255.0 / 49.0)
	var luma := mean.dot(Vector3(0.2126, 0.7152, 0.0722))
	_luminance.store_line("%s\t%s\t%d\t%d\t%.2f\t%.2f\t%.2f\t%.2f\t%.3f" %
		[view, patch, center.x, center.y, mean.x, mean.y, mean.z, luma, mean.x / maxf(0.01, mean.z)])
