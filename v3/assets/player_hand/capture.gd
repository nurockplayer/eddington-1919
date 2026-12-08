extends SceneTree

const CABIN := preload("res://v3/acts/act2_voyage/scenes/voyage_cabin.tscn")
const ROOM := preload("res://v3/acts/act4_darkroom/scenes/darkroom_room.tscn")
const HALL := preload("res://v3/acts/act5_london/scenes/burlington_hall.tscn")
const HAND := preload("res://v3/assets/player_hand/player_hand.tscn")
const SIZE := Vector2i(1920, 1080)

var viewport := SubViewport.new()
var output := OS.get_environment("EDD_CAPTURE_DIR")
var receipt: FileAccess
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	GameSettings.load_settings(OS.get_environment("EDD_SETTINGS_PATH"))
	L.apply(GameSettings.language)
	var args := OS.get_cmdline_user_args()
	var review_dir := args[1]
	DirAccess.make_dir_recursive_absolute(review_dir)
	receipt = FileAccess.open(output.path_join("index.md"), FileAccess.WRITE)
	receipt.store_line("# Shared player hand\n")
	receipt.store_line("Commit `%s`" % args[0])
	receipt.store_line("\nLauncher `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.store_line("\nGodot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))

	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	root.add_child(container)
	container.add_child(viewport)
	viewport.size = SIZE
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	var voyage := CABIN.instantiate()
	viewport.add_child(voyage)
	voyage.set_process(false)
	voyage.show_roll_at(2.75)
	voyage.get_node("HUD").hide()
	voyage.get_node("HUD/Controls/ChartAction").pressed.emit()
	var cabin := voyage.get_node("Cabin") as Node3D
	var camera := cabin.get_node("Camera3D") as Camera3D
	camera.look_at(cabin.to_global(Vector3(-0.03, 1.085, 0.01)), cabin.global_basis.y)
	camera.fov = 45.0
	var lamp := cabin.get_node("Lamp").duplicate() as SpotLight3D
	var lamp_in_hand: Vector3 = voyage._grip.to_local(cabin.get_node("Lamp").global_position)

	print("CAPTURE draw expected")
	for frame in 32:
		await RenderingServer.frame_post_draw
	_save(viewport.get_texture().get_image(), "act2-chart-close.png", "Dividers placed on the chart")
	print("CAPTURE first frame saved")
	voyage.free()

	var room := ROOM.instantiate()
	viewport.add_child(room)
	var bench := room.get_node("BenchMount/Bench")
	camera = bench.get_node("Rig/Camera3D")
	camera.position = Vector3(0.38, 0.44, 0.68)
	camera.look_at(Vector3(0.12, 0.034, 0.13))
	camera.fov = 45.0
	await RenderingServer.frame_post_draw
	_save(viewport.get_texture().get_image(), "act4-desk-close.png", "Hand at the measuring desk with Plate W lit")
	room.free()

	var hall := HALL.instantiate()
	viewport.add_child(hall)
	hall.get_node("HUD").hide()
	hall.get_node("HUD/BoardAction").pressed.emit()
	hall.slide_change.pause()
	hall.slide_change.custom_step(0.56)
	camera = hall.get_node("Seat")
	camera.position = Vector3(0.49, 1.58, 5.99)
	camera.look_at(Vector3(0.015, 1.46, 5.22))
	camera.fov = 50.0
	await RenderingServer.frame_post_draw
	_save(viewport.get_texture().get_image(), "act5-hand-seating.png", "Lantern slide entering the carrier at 0.56 s")
	hall.free()

	await _turntable(lamp, lamp_in_hand)
	receipt.close()
	if DirAccess.copy_absolute(output.path_join("index.md"), review_dir.path_join("index.md")) != OK:
		printerr("CAPTURE ERROR: could not copy the capture receipt to ", review_dir)
		failed = true
	print("CAPTURE done")
	quit(1 if failed else 0)


func _turntable(lamp: SpotLight3D, lamp_in_hand: Vector3) -> void:
	var tile := SIZE / 2
	viewport.size = tile
	var hand := HAND.instantiate() as Node3D
	viewport.add_child(hand)
	hand.set_pose(&"Dividers")
	var focus := Vector3(-0.013, -0.006, -0.040)
	viewport.add_child(lamp)
	lamp.position = focus + focus.direction_to(lamp_in_hand) * 0.30
	lamp.look_at(focus)
	var camera := Camera3D.new()
	camera.fov = 39.0
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.026, 0.029, 0.034)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	camera.environment = environment
	viewport.add_child(camera)
	camera.make_current()

	var sheet := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	var views := [
		Vector3(-0.19, 0.38, 0.17), Vector3(0.20, 0.29, -0.27),
		Vector3(-0.33, 0.13, -0.05), Vector3(0.22, -0.36, 0.10),
	]
	for index in views.size():
		camera.position = focus + views[index]
		camera.look_at(focus)
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, tile),
			Vector2i(index % 2 * tile.x, (index / 2) * tile.y))
	_save(sheet, "act2-lamp-turntable.png", "Four views of the divider pose, with the cabin lamp fixed 30 cm away")


func _save(image: Image, filename: String, state: String) -> void:
	var path := output.path_join(filename)
	if image.get_size() != SIZE or image.save_png(path) != OK:
		printerr("CAPTURE ERROR: failed to save native 1920×1080 image ", path)
		failed = true
		return
	receipt.store_line("- [%s](%s) · %s · %s · 1920×1080 · text_scale %.2f · reduced_motion %s · %s JST"
		% [filename, path, state, GameSettings.language, GameSettings.text_scale,
			GameSettings.reduced_motion, Time.get_datetime_string_from_system()])
