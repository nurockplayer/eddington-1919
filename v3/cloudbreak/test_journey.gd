extends SceneTree

var game
var failures := 0


func _initialize() -> void:
	_play.call_deferred()


func _play() -> void:
	change_scene_to_file("res://v3/cloudbreak/cloudbreak.tscn")
	await scene_changed
	game = current_scene
	game.set_process(false)
	await _frame("camp")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	check(game.phase == game.Phase.DRIVE, "Uncalibrated drive stays at the telescope")
	for i in 6:
		_key(KEY_LEFT)
	await _frame("drive")
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	game._process(15.0)
	check(game.night.clock == -14.0, "Pause freezes exposure clock")
	_key(KEY_ESCAPE)
	game._process(16.0)
	await _frame("corona")
	_key(KEY_TAB)
	check(root.get_camera_3d().name == "Wide", "Camp view")
	_key(KEY_TAB)
	var run = game.night
	game._process(run.sim.gaps[2].t - run.clock)
	for correction in 10:
		if run.aligned():
			break
		_key(KEY_LEFT if run.sim.drive_error > 0 else KEY_RIGHT)
	_key(KEY_SPACE)
	game._process(8.0)
	await _frame("exposure")
	_key(KEY_SPACE)
	check(run.sim.plates.size() == 1 and run.sim.plates[0].usable, "An eight-second cloudbreak records stars")
	game._process(307.0 - run.clock)
	check(game.phase == game.Phase.TRAY, "Arrived at developing tray")
	_key(KEY_ENTER)
	check(game.phase == game.Phase.TRAY, "Cannot measure undeveloped glass")
	_key(KEY_SPACE, true)
	game.develop(3.6)
	_key(KEY_SPACE, false)
	await _frame("tray")
	_key(KEY_ENTER)
	await _frame("bench")
	_key(KEY_ENTER)
	await _frame("loupe")
	_key(KEY_SPACE, true)
	check(game.blink, "Oxford comparison")
	_key(KEY_SPACE, false)
	var plate: Dictionary = run.sim.plates[0]
	var clicks := roundi(run.sim.reading_for_value(plate.value) * 10)
	for i in absi(clicks):
		_key(KEY_RIGHT if clicks > 0 else KEY_LEFT)
	_key(KEY_ENTER)
	check(game.phase == game.Phase.DESK and run.sim.combined().n == 1, "Player dial accepted")
	_key(KEY_T)
	for i in game.CLAIMS.find(run.sim.evidence_class()):
		_key(KEY_RIGHT)
	await _frame("wire")
	_key(KEY_ENTER)
	check(game.phase == game.Phase.END and game.accepted, "Evidence and telegram agree")
	await _frame("end")
	_key(KEY_R)
	check(game.night.sim.gaps == run.sim.gaps and game.night.sim.plates.is_empty(), "Clean same-sky replay")
	_key(KEY_ENTER)
	for i in 6:
		_key(KEY_LEFT)
	_key(KEY_ENTER)
	game._process(322.0)
	check(game.phase == game.Phase.WIRE and game.night.sim.combined().n == 0, "Empty sky reaches telegram")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	check(not game.accepted, "Reject claiming a deflection without evidence")
	_key(KEY_N)
	check(game.night.sim.gaps != run.sim.gaps, "New sky")
	print("Cloudbreak journey: %d failures" % failures)
	quit(int(failures != 0))


func _frame(label: String) -> void:
	await process_frame
	await process_frame
	var path := OS.get_environment("EDD_CAPTURE_DIR")
	if not path.is_empty() and DisplayServer.get_name() != "headless":
		if game.sky and not game.sky.cloud_deck.effect.enabled:
			await game.sky.cloud_deck.textures_ready
		for frame in 18:
			await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(path.path_join(label + ".png")) == OK, label)
	print("Visited ", label)


func _key(code: Key, down = null) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true if down == null else down
	root.push_input(event)
	if down == null:
		event.pressed = false
		root.push_input(event)


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)
