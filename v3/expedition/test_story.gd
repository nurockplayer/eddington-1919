extends "res://v3/cloudbreak/test_journey.gd"

const GAME := "res://v3/expedition/expedition.tscn"
var capture := OS.get_environment("EDD_CAPTURE_DIR")
var story_save := OS.get_cache_dir().path_join("edd-story-%d.dat" % OS.get_process_id())


func _initialize() -> void:
	OS.set_environment("EDD_EXPEDITION_SAVE", story_save)
	super._initialize()


func _finalize() -> void:
	if FileAccess.file_exists(story_save):
		DirAccess.remove_absolute(story_save)


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 145000:
		printerr("Expedition story timed out")
		quit(1)
	return false


func _play() -> void:
	change_scene_to_file(GAME)
	await scene_changed
	game = current_scene
	game.set_process(false)
	game._process(1.0)
	await _frame("01-dome")
	_pad(JOY_BUTTON_A)
	check(game.pad and game.chapter == game.Chapter.TRACE, "Controller opens the ledger")
	_key(KEY_ENTER)
	check(game.chapter == game.Chapter.TRACE, "No skipping the moving star")
	_key(KEY_SPACE, true)
	await _frame("02-trace")
	_key(KEY_SPACE, false)
	for i in game.target:
		_key(KEY_RIGHT)
	_key(KEY_ENTER)
	check(game.chapter == game.Chapter.VOYAGE, "Found the moving star")
	_mouse_action(KEY_LEFT)
	check(game.near_star, "Set the dividers")
	game._process(3.5)
	await _frame("03-voyage")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	game._process(3.0)
	await _frame("04-island")
	_key(KEY_RIGHT)
	check(root.get_camera_3d().name == "SeaGlance", "Visit the lookout")
	_key(KEY_SPACE)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	check(game.phase == game.Phase.DRIVE, "Must set the drive")
	for i in 6:
		_key(KEY_LEFT)
	await _frame("05-drive")
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	game._process(70.0)
	check(game.book.clock == -14.0, "Pause freezes time")
	_key(KEY_ESCAPE)
	game._process(13.8)
	await _frame("06-diamond")
	game._process(2.9)
	await _frame("07-corona")
	var book = game.book
	game._process(4)
	check(game._pace(book.clock) > 1, "Skip only the heavy bank")
	_key(KEY_TAB)
	await _frame("08-wide")
	_key(KEY_TAB)
	for gap in book.sim.gaps:
		if gap.depth > 0.35:
			continue
		var at: float = gap.t + (gap.d * 0.5 + 3.0 if gap.has("seam") else 0.0)
		while book.clock < at - 0.001:
			var rate: float = game._pace(book.clock)
			game._process(minf(0.5, (at - book.clock) / rate))
		for click in 12:
			if book.aligned():
				break
			_key(KEY_LEFT if book.sim.drive_error > 0 else KEY_RIGHT)
		_key(KEY_SPACE)
		game._process(6.2)
		if book.sim.plates.is_empty():
			await _frame("09-exposure")
		game._process(1.8)
		_key(KEY_SPACE)
		check(not game.message.contains("星點"), "Sealed glass gives no diagnosis")
	check(book.sim.plates.size() == 2 and book.sim.plates.all(func(p): return p.usable), "Two usable photographs")
	while book.clock < 307.0:
		game._process(0.5)
	check(game.phase == game.Phase.TRAY, "Real exposures reach tray")
	_key(KEY_ENTER)
	for i in 2:
		_key(KEY_LEFT, true)
		for j in 30:
			game._process(0.1)
		_key(KEY_LEFT, false)
		if i == 0:
			await _frame("10-develop")
		check(game.bath < 1.0, "Both edges must be wetted")
		_key(KEY_RIGHT, true)
		for j in 30:
			game._process(0.1)
		_key(KEY_RIGHT, false)
		if i == 0:
			await _frame("11-plate")
		_key(KEY_ENTER)
	check(game.phase == game.Phase.DESK, "Comparator loaded")
	game._process(0.8)
	await _frame("12-desk")
	for i in 2:
		var p: Dictionary = book.sim.plates[i]
		_key(KEY_ENTER)
		for s in 2:
			_key(KEY_ENTER)
			check(p.samples.size() == s, "Cannot submit a reading without a comparison")
			_key(KEY_SPACE, true)
			check(game.machine.blink_state, "3D lever engages")
			_key(KEY_SPACE, false)
			var count := roundi(book.displacement(p, s, p.value) * 10)
			for j in absi(count):
				_key(KEY_RIGHT if count > 0 else KEY_LEFT)
			check(game.machine.setting_steps == count * 5, "Micrometer and carriage agree")
			game._process(3.2)
			if not i and not s:
				await _frame("13-loupe")
			_key(KEY_ENTER)
		if not i:
			check(book.verdict() == "ambiguous", "One reading is provisional")
			_key(KEY_RIGHT)
	check(book.sim.combined().n == 2, "Readings combined")
	print("Two measured plates ", book.sim.combined(), " ", book.verdict())
	change_scene_to_file(GAME)
	await scene_changed
	game = current_scene
	game.set_process(false)
	_key(KEY_R)
	game._process(0.9)
	check(game.phase == game.Phase.DESK and game.book.sim.combined() == book.sim.combined(), "Checkpoint round trip")
	_key(KEY_T)
	for i in game.CLAIMS.find(game.book.verdict()):
		_key(KEY_RIGHT)
	await _frame("14-wire")
	_key(KEY_ENTER)
	game._process(1.2)
	await _frame("15-lantern")
	game._process(5.0)
	await _frame("16-projection")
	_key(KEY_RIGHT)
	check(game.set_piece._projection.get_shader_parameter("negative") == game.negatives[1], "Actual negative projected")
	_key(KEY_ENTER)
	for i in game.reason():
		_key(KEY_RIGHT)
	await _frame("17-defence")
	_key(KEY_ENTER)
	check(game.accepted and game.reply == game.reason(), "Claim and defence match measurements")
	await _frame("18-finale")
	_key(KEY_N)
	check(game.seed_number == 1920 and game.book.sim.plates.is_empty(), "Replay has fresh weather and plates")
	_key(KEY_ENTER)
	for i in 6:
		_key(KEY_LEFT)
	_key(KEY_ENTER)
	game._process(325)
	check(game.phase == game.Phase.WIRE, "No fabricated glass")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	check(not game.accepted and not game.set_piece._slide.visible, "No projection or prediction without a photograph")
	print("Expedition story: %d failures" % failures)
	await game._quit_game()
	quit(int(failures != 0))


func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _mouse_action(code: Key) -> void:
	var ui = game.get_node("Glass/Instruments")
	var buttons: Array = ui.buttons()
	for i in buttons.size():
		if buttons[i][0] == code:
			var event := InputEventMouseButton.new()
			var zoom := minf(ui.size.x / 1600.0, ui.size.y / 900.0)
			var origin: Vector2 = (ui.size - Vector2(1600, 900) * zoom) * 0.5
			event.position = origin + ui.button_frame(i, buttons.size()).get_center() * zoom
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = true
			root.push_input(event, true)
			event.pressed = false
			root.push_input(event, true)
			return
	check(false, "Missing mouse action")


func _frame(label: String) -> void:
	await process_frame
	await process_frame
	if not capture.is_empty() and DisplayServer.get_name() != "headless":
		if is_instance_valid(game.sky) and not game.sky.cloud_deck.effect.enabled:
			await game.sky.cloud_deck.textures_ready
		for i in 24:
			await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		check(img.save_png(capture.path_join(label + ".png")) == OK, label)
		if label == "08-wide":
			await _timing()
	print("Scene ", label)


func _timing() -> void:
	var before: float = game.book.clock
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in 144:
		game.book.clock = 85.0 + i / 60.0
		game.sky.seek(game.book.clock)
		game.get_node("Glass/Instruments").queue_redraw()
		await RenderingServer.frame_post_draw
		if i >= 24:
			times.append((Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
		await process_frame
	times.sort()
	print("Expedition wide frame interval ms median=", times[60], " p95=", times[113])
	game.book.clock = before
	game._watch(0.0)
