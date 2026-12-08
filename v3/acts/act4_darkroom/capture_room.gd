extends SceneTree

const TITLE := preload("res://v3/director/scenes/title_cosmos.tscn")
const ROOM := preload("res://v3/acts/act4_darkroom/room.gd")
const SIZE := Vector2i(1920, 1080)

var _output := OS.get_environment("EDD_CAPTURE_DIR")
var _bench: Node3D
var _camera: Camera3D
var _receipt: FileAccess
var _masks := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	root.size = SIZE
	GameSettings.load_settings()
	var director := TITLE.instantiate()
	director.save_path = GameSettings.settings_path()
	root.add_child(director)
	director.set_locale("en")
	director.state.unlock_act(3)
	print("CAPTURE draw expected")
	await director.enter_act(3)
	var room: Node3D = director.active_scene.get_node("Room")
	# Match the moving rain at the same instant in both checkouts.
	room.set_process(false)
	room.get_node("RainGlass").material_override.set_shader_parameter("rain_time", 0.5)
	_bench = director.active_scene.get_node("BenchMount/Bench")
	var rig := _bench.get_node("Rig")
	_camera = rig.get_node("Camera3D")
	_receipt = FileAccess.open(_output.path_join("index.md"), FileAccess.WRITE)
	_receipt.store_line("# Act IV · Cambridge Observatory, late August 1919\n")
	_receipt.store_line("Commit `%s`\n" % OS.get_cmdline_user_args()[0])
	_receipt.store_line("Launcher `%s`\n" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	_receipt.store_line("Godot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	_receipt.store_line("1920×1080 at fixed 60 fps · locale %s · text scale %s · reduced motion %s · rain clock fixed at 0.5 s\n" %
		[TranslationServer.get_locale(), GameSettings.text_scale, GameSettings.reduced_motion])
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	if not _save("bench-entry", "Bench, Plate W untouched"):
		quit(1)
		return
	print("CAPTURE first frame saved")

	_use_prop()
	await create_timer(0.6).timeout
	_use_prop()
	await create_timer(1.4).timeout
	_use_prop()
	await create_timer(0.9).timeout
	var instrument := _bench.get_node("Attachments/ComparatorBase/Comparator")
	_turn_to(instrument, 15)
	_use_prop()
	await process_frame
	_turn_to(instrument, 0)
	await create_timer(1.8).timeout
	await RenderingServer.frame_post_draw
	if not is_equal_approx(float(director.state.deflection_arcsec), 1.75) or not _camera.transform.is_equal_approx(
			(rig.get_node("Poses/Ledger") as Marker3D).transform):
		push_error("Act IV capture did not reach the ledger after the 1.75 arcsecond measurement")
		quit(1)
		return
	if not _save("ledger", "Ledger, reading written after the 1.75 arcsecond measurement"):
		quit(1)
		return
	_receipt.close()
	var masks := FileAccess.open(_output.path_join("regions.json"), FileAccess.WRITE)
	masks.store_string(JSON.stringify(_masks))
	masks.close()
	print("CAPTURE done")
	quit()


func _save(shot: String, state: String) -> bool:
	var image := root.get_texture().get_image()
	var path := _output.path_join(shot + ".png")
	if image.get_size() != SIZE or image.save_png(path) != OK:
		push_error("Could not save native 1920×1080 frame: " + path)
		return false
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600)
	_receipt.store_line("- [%s](<%s>) · %s · %s JST" % [path.get_file(), path, state, jst])
	var shade := _bench.get_node("Lamp/Shade") as Node3D
	var ledger := _bench.get_node("Attachments/LedgerSpread/Ledger") as Node3D
	var labels := []
	for centre: Vector3 in [Vector3(-1.006, 0.333, -2.325), Vector3(-0.546, 0.333, -2.295),
			Vector3(-0.286, 0.333, -2.315), Vector3(0.214, 0.333, -2.325),
			Vector3(-0.796, 0.613, -2.345), Vector3(0.284, 0.613, -2.315)]:
		labels.append(_project(Transform3D(Basis.IDENTITY, centre), Vector3(0.079, 0.031, 0.005)))
	_masks[shot] = {
		"Telegram": [_project(Transform3D(Basis(Vector3.UP, deg_to_rad(-11.0)),
			ROOM.WINDOW + Vector3(0.46, -0.495, 0.173)), Vector3(0.190, 0.038, 0.119))],
		"Sheet": [_project(Transform3D(Basis(Vector3.UP, deg_to_rad(-9.0)),
			ROOM.ENVELOPE), Vector3(0.207, 0.009, 0.200))],
		"Ledger shadow": [_project(ledger.global_transform.translated_local(Vector3(0, 0.016, 0)),
			Vector3(0.360, 0.032, 0.255))],
		"Box labels": labels,
		"Bulb and filament": [_project(shade.global_transform.translated_local(Vector3(0, -0.098, 0)),
			Vector3(0.038, 0.118, 0.038))],
	}
	return true


func _project(transform_: Transform3D, size_: Vector3) -> Array:
	var points := PackedVector2Array()
	# Camera projection is in the root's 1600×900 canvas coordinates.
	var native_scale := Vector2(SIZE) / Vector2(root.content_scale_size)
	for index in 8:
		var corner := AABB(-size_ * 0.5, size_).get_endpoint(index)
		var world := transform_ * corner
		if _camera.is_position_behind(world):
			return []
		points.append(_camera.unproject_position(world) * native_scale)
	var polygon := []
	for point in Geometry2D.convex_hull(points):
		polygon.append([roundi(point.x), roundi(point.y)])
	return polygon


func _use_prop() -> void:
	_press(KEY_TAB)
	_press(KEY_ENTER)


func _turn_to(instrument: Node, steps: int) -> void:
	var delta: int = steps - instrument.setting_steps
	for index in absi(delta):
		_press(KEY_RIGHT if delta > 0 else KEY_LEFT)


func _press(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
