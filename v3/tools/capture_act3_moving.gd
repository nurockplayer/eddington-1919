extends SceneTree

const ACT := preload("res://v3/acts/act3_principe/act3.tscn")
const SIZE := Vector2i(1920, 1080)
const FPS := 60.0
const TURN := 10.0
const FRAMES := 20

var viewport: SubViewport
var act: Node3D
var output := OS.get_environment("EDD_CAPTURE_DIR")
var first_saved := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	GameSettings.load_settings(OS.get_environment("EDD_SETTINGS_PATH"))
	L.apply("en")
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var display := SubViewportContainer.new()
	root.add_child(display)
	display.add_child(viewport)
	act = ACT.instantiate()
	act.playing = false
	viewport.add_child(act)
	(act.get_node("Soundscape/CinemaCaptions") as CanvasLayer).hide()
	if not act.cloud_deck.effect.enabled:
		await act.cloud_deck.textures_ready
	if not act.mirror_cloud_deck.effect.enabled:
		await act.mirror_cloud_deck.textures_ready
	print("CAPTURE draw expected")

	var args := OS.get_cmdline_user_args()
	var expected := Vector2i(int(args[0]), int(args[1]))
	for scene in [["storm", -150.0, "Wide"], ["c2-minus-10", -10.0, "Contact"]]:
		var camera: Camera3D = act.get_node("Stage/" + scene[2])
		camera.make_current()
		var original_yaw := camera.rotation.y
		var layers := camera.cull_mask
		if not await _turn(camera, original_yaw, scene[1], scene[0], "scene", expected):
			quit(1)
			return
		if args[2] == "pre-1318":
			camera.cull_mask = 0
			if not await _turn(camera, original_yaw, scene[1], scene[0], "sky", expected):
				quit(1)
				return
			act.cloud_deck.effect.enabled = false
			if not await _turn(camera, original_yaw, scene[1], scene[0], "clear", expected):
				quit(1)
				return
			act.cloud_deck.effect.enabled = true
			camera.cull_mask = layers
		camera.rotation.y = original_yaw
	print("CAPTURE done")
	quit()


func _turn(camera: Camera3D, yaw: float, seconds: float, scene: String, pass_name: String,
		expected: Vector2i) -> bool:
	camera.rotation.y = yaw
	act.seek(seconds)
	for frame in range(16):
		await RenderingServer.frame_post_draw
	var effect = act.cloud_deck.effect
	var march_size: Vector2i = effect.last_size / (1 << effect.resolution_scale)
	if march_size != expected:
		printerr("Expected %s cloud march dimensions, got %s" % [expected, march_size])
		return false
	for frame in range(FRAMES):
		camera.rotation.y = yaw + deg_to_rad(TURN * frame / FPS)
		act.seek(seconds + frame / FPS)
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		var path := output.path_join("%s-%s-%02d.png" % [scene, pass_name, frame])
		if image.get_size() != SIZE or image.save_png(path) != OK:
			printerr("Could not save native-size frame at " + path)
			return false
		if not first_saved:
			first_saved = true
			print("CAPTURE first frame saved")
	return true
