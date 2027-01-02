extends SceneTree

const CAMPAIGN := preload("res://v3/campaign/campaign.tscn")
const RIDGE := "res://v3/ridge/trail.tscn"
# The activity solvers suggest actions. Only the controller drives the viewport.
const BUTTONS := {KEY_ENTER: JOY_BUTTON_A, KEY_TAB: JOY_BUTTON_B, KEY_SPACE: JOY_BUTTON_X,
	KEY_T: JOY_BUTTON_Y, KEY_LEFT: JOY_BUTTON_DPAD_LEFT, KEY_RIGHT: JOY_BUTTON_DPAD_RIGHT}
var game
var device := 2
var failures := 0
var paths := {}
var scene_count := 0


# Observe the actual cover and pause page without a window or screenshots.
class Page extends "res://v3/campaign/view.gd":
	var copy := ""

	func _text(x: float, y: float, s: String, px := 24, tint := CREAM, font: Font = TYPE) -> void:
		copy += s + "\n"
		super._text(x, y, s, px, tint, font)


func _initialize() -> void:
	var folder := "/private/tmp" if OS.get_name() == "macOS" else OS.get_cache_dir()
	var base := folder.path_join("edd-pad-%d" % OS.get_process_id())
	paths = {"EDD_SETTINGS_PATH": base + ".cfg", "EDD_EXPEDITION_SAVE": base + ".dat"}
	for name in paths:
		OS.set_environment(name, paths[name])
	scene_changed.connect(_scene_changed)
	_play.call_deferred()


func _finalize() -> void:
	for path in paths.values():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)


func _press(button: JoyButton, hold := false) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	if not hold:
		event.pressed = false
		root.push_input(event)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _click(point: Vector2) -> void:
	var ui = game.get_node("Glass/Instruments")
	var zoom := minf(ui.size.x / 1600.0, ui.size.y / 900.0)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = (ui.size - Vector2(1600, 900) * zoom) * 0.5 + point * zoom
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _scene_changed() -> void:
	scene_count += 1


func _wait_scene_change(old_id: int) -> bool:
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.get_instance_id() != old_id:
			return true
	return false


func _resume_with(id: int) -> void:
	device = id
	Input.joy_connection_changed.emit(device, true)
	if game.paused:
		_press(JOY_BUTTON_START)
	check(not game.paused, "Start resumes the campaign")


func _cover() -> void:
	# Reuse synthesized audio on restart just as the real ridge transfer does.
	if game:
		set_meta("ridge_samples", {"rain": game.audio._rain_player.stream, "foley": game.audio._foley_bank})
	change_scene_to_packed(CAMPAIGN)
	await scene_changed
	game = current_scene
	game.set_process(false)


func _page() -> String:
	var ui = game.get_node("Glass/Instruments")
	ui.set_script(Page)
	ui.game = game
	ui.queue_redraw()
	await process_frame
	await process_frame
	return ui.copy


func _ridge_loading() -> void:
	game.set_process(true)
	await process_frame
	await process_frame
	var old_id: int = game.get_instance_id()
	var before_idle: float = game.idle
	var before_sfx: int = game.audio._sfx_idx
	scene_count = 0
	_press(JOY_BUTTON_DPAD_DOWN)
	var stays: bool = is_instance_valid(game) and current_scene != null \
		and current_scene.get_instance_id() == old_id
	check(stays, "Cover stays current while the ridge loads")
	if not stays:
		game = null
		await _wait_scene_change(old_id)
		await _cover()
		return
	check(game.message_left > 0 and "山雨之後" in game.message, "Ridge press shows the cover hint at once")
	check(game.audio._sfx_idx != before_sfx, "Ridge press plays a sound at once")
	check(game.chapter == game.Chapter.DOME and not game.excursion and game.dialog == "" and not game.journal, "Ridge press leaves cover state alone")
	_key(KEY_G)
	_key(KEY_T)
	_key(KEY_ENTER)
	_key(KEY_R)
	_press(JOY_BUTTON_DPAD_DOWN)
	_press(JOY_BUTTON_Y)
	_press(JOY_BUTTON_A)
	_press(JOY_BUTTON_DPAD_UP)
	_click(Vector2(1100, 800))
	_click(Vector2(300, 800))
	_press(JOY_BUTTON_DPAD_DOWN)
	check(is_instance_valid(game) and current_scene != null and current_scene.get_instance_id() == old_id and game.get("ridge_loading") == true, "Cover stays while inputs arrive during a load")
	check(not game.excursion and game.dialog == "" and not game.journal and game.chapter == game.Chapter.DOME and scene_count == 0, "Inputs during a ridge load start nothing else")
	var cover_frames := 0
	var processed := false
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.get_instance_id() != old_id:
			break
		cover_frames += 1
		if is_instance_valid(game) and game.idle > before_idle:
			processed = true
	check(current_scene != null and current_scene.get_instance_id() != old_id, "Ridge opens after loading in the background")
	if current_scene == null or current_scene.get_instance_id() == old_id:
		return
	game = current_scene
	check(game.scene_file_path == RIDGE, "Background load opens the ridge")
	check(scene_count == 1, "Ridge opens exactly once")
	check(game.pad and game.controller.device == device, "Ridge receives the cover's input device")
	check(cover_frames >= 1 and processed, "Cover processed frames while the ridge loaded")
	_press(JOY_BUTTON_START)
	check(game.pause, "Start pauses the ridge after a background load")
	_press(JOY_BUTTON_B)
	await scene_changed # Passage
	await scene_changed # Cover
	game = current_scene
	game.set_process(false)
	check(game.scene_file_path == CAMPAIGN.resource_path and game.chapter == game.Chapter.DOME and game.pad, "B returns to pad cover after a background load")


func _ridge_paused() -> void:
	game.set_process(true)
	await process_frame
	await process_frame
	var old_id: int = game.get_instance_id()
	var lost := device
	scene_count = 0
	_press(JOY_BUTTON_DPAD_DOWN)
	check(is_instance_valid(game) and current_scene != null and current_scene.get_instance_id() == old_id and game.get("ridge_loading") == true, "Ridge press starts loading on the cover")
	Input.joy_connection_changed.emit(lost, false)
	check(game.paused, "Lost pad pauses the cover while the ridge loads")
	for i in 1200:
		await process_frame
		if current_scene == null or current_scene.get_instance_id() != old_id:
			break
		var thread = game.get("ridge_thread")
		if thread == null or not thread.is_alive():
			for j in 6:
				await process_frame
			break
	var stayed: bool = is_instance_valid(game) and current_scene != null \
		and current_scene.get_instance_id() == old_id
	check(stayed, "Paused cover stays current after the ridge finishes loading")
	if not stayed:
		game = null
		await _wait_scene_change(old_id)
		await _cover()
		return
	check(game.paused and scene_count == 0, "Paused cover keeps a finished ridge load closed")
	device = 5
	Input.joy_connection_changed.emit(device, true)
	check(game.paused, "Reconnecting does not resume the paused cover")
	_press(JOY_BUTTON_START)
	check(not game.paused, "Start resumes the cover after a finished ridge load")
	if not await _wait_scene_change(old_id):
		check(false, "Resumed cover opens the ridge")
		return
	game = current_scene
	check(game.scene_file_path == RIDGE, "Resumed cover opens the ridge")
	check(scene_count == 1, "Paused ridge load opens once on resume")
	check(game.pad and game.controller.device == device, "Ridge opens with the resumed input device")
	_press(JOY_BUTTON_START)
	check(game.pause, "Start pauses the ridge opened after resume")
	_press(JOY_BUTTON_B)
	await scene_changed # Passage
	await scene_changed # Cover
	game = current_scene
	game.set_process(false)
	check(game.scene_file_path == CAMPAIGN.resource_path and game.chapter == game.Chapter.DOME and game.pad, "B returns to pad cover after a paused load")


func _ridge() -> void:
	var pending := FileAccess.get_file_as_bytes(game.save_path)
	check(not pending.is_empty(), "Five-act save exists before climbing")
	game.set_process(true)
	await process_frame
	var old_id: int = game.get_instance_id()
	_press(JOY_BUTTON_DPAD_DOWN)
	check(current_scene != null and current_scene.get_instance_id() == old_id, "Down keeps the cover while the ridge loads")
	if not await _wait_scene_change(old_id):
		check(false, "Down opens the ridge")
		return
	game = current_scene
	check(game.scene_file_path == RIDGE and game.pad, "Ridge opens with pad prompts")
	check(game.controller.device == device, "Ridge keeps the input device")
	_press(JOY_BUTTON_A, true)
	_press(JOY_BUTTON_X, true)
	check(game.jump_time > 0 and game.tap, "Jump and use are pending")
	Input.joy_connection_changed.emit(7, false)
	check(not game.pause and game.tap, "Unused pad leaves ridge alone")
	var before: float = game.elapsed
	Input.joy_connection_changed.emit(device, false)
	await physics_frame
	await physics_frame
	check(game.pause and game.elapsed == before, "Disconnect freezes the ridge")
	check(not game.tap and game.jump_time == 0 and not game.help, "Ridge releases pending actions")
	device = 4
	Input.joy_connection_changed.emit(device, true)
	_press(JOY_BUTTON_START)
	check(not game.pause and game.elapsed == before, "Replacement pad resumes in place")
	_press(JOY_BUTTON_START)
	check(game.pause, "Start pauses on ridge")
	Input.joy_connection_changed.emit(device, false)
	check(game.pause, "A paused ridge stays paused")
	Input.joy_connection_changed.emit(device, true)
	_press(JOY_BUTTON_B)
	await scene_changed # Passage
	await scene_changed # Cover
	game = current_scene
	game.set_process(false)
	check(game.scene_file_path == CAMPAIGN.resource_path and game.chapter == game.Chapter.DOME and game.pad, "B returns to pad cover")
	check(FileAccess.get_file_as_bytes(game.save_path) == pending, "Ridge leaves save bytes unchanged")


func _complete(id: String) -> void:
	var solver = load("res://v3/campaign/solve_%s.gd" % id) if id in game.TASKS else null
	check(game.segment == id, "Reached " + id)
	for i in 1000:
		if game.segment != id:
			return
		if id == "rain" and game.activity.s.page == 1:
			_press(JOY_BUTTON_DPAD_RIGHT)
		_press(BUTTONS[solver.next_key(game.activity)] if solver else JOY_BUTTON_A)
	check(false, "Blocked in " + id)


func _totality_and_ending() -> void:
	_press(JOY_BUTTON_X)
	for i in game.target:
		_press(JOY_BUTTON_DPAD_RIGHT)
	_press(JOY_BUTTON_A)
	for id in ["invitation", "cambridge", "passage", "voyage"]:
		_complete(id)
	_press(JOY_BUTTON_A)
	_complete("shore")
	_press(JOY_BUTTON_A)
	_complete("island")
	for i in 6:
		_press(JOY_BUTTON_DPAD_LEFT)
	_press(JOY_BUTTON_A)
	game._process(16.0)
	var before: float = game.book.clock
	check(game.phase == game.Phase.WATCH and before > 0, "Reached totality")
	_press(JOY_BUTTON_LEFT_SHOULDER, true)
	Input.joy_connection_changed.emit(device, false)
	game._process(20.0)
	check(game.paused and game.held.is_empty() and game.book.clock == before, "Disconnect freezes totality and releases LB")
	_resume_with(6)
	game._process(0.1)
	check(game.book.clock > before and game.book.clock < before + 1, "Same observation resumes")
	game._process(325.0)
	for id in ["rain", "oxford", "laboratory", "winter", "variables", "signals"]:
		_complete(id)
	_press(JOY_BUTTON_A)
	_press(JOY_BUTTON_A)
	_complete("brazil")
	_complete("hearing")
	_press(JOY_BUTTON_A)
	_complete("hearth")
	check(game.chapter == game.Chapter.CODA, "Reached ending")
	_press(JOY_BUTTON_DPAD_DOWN)
	check(game.chapter == game.Chapter.ISLAND and game.seed_number == 1920, "Down still starts new weather")


func _play() -> void:
	await _cover()
	Input.joy_connection_changed.emit(device, true)
	check(game.pad, "Connected at startup shows pad prompts before any press")
	var cover := await _page()
	check("↓　山雨之後" in cover and "G　山雨之後" not in cover, "Cover advertises Down")
	_press(JOY_BUTTON_START)
	check(game.paused, "Start pauses on cover")
	var page := await _page()
	check("觀測暫停" in page and "翻閱觀測簿" not in page and "提示" not in page, "Pause gives no false notebook or hint instructions")
	check("RB  疊影" in page and "Y  離開" in page, "Pause names overlay and exit")
	Input.joy_connection_changed.emit(device, false)
	check(game.paused, "Disconnect keeps pause open")
	Input.joy_connection_changed.emit(device, true)
	_press(JOY_BUTTON_DPAD_LEFT)
	check(is_equal_approx(GameSettings.volumes.Master, 0.9), "Left lowers volume")
	_press(JOY_BUTTON_DPAD_RIGHT)
	check(is_equal_approx(GameSettings.volumes.Master, 1.0), "Right restores volume")
	_press(JOY_BUTTON_B)
	_press(JOY_BUTTON_X)
	_press(JOY_BUTTON_A)
	_press(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.paused and GameSettings.reduced_motion and GameSettings.slower_totality and GameSettings.fullscreen and game.assisted, "B motion, X pace, A fullscreen, RB overlay")
	_press(JOY_BUTTON_X)
	_press(JOY_BUTTON_START)
	_press(JOY_BUTTON_A)
	check(game.chapter == game.Chapter.TRACE, "A begins the five acts")
	_press(JOY_BUTTON_X, true)
	check(game.blink and not game.held.is_empty(), "Hold X to compare")
	Input.joy_connection_changed.emit(7, true)
	Input.joy_connection_changed.emit(7, false)
	check(not game.paused and game.blink, "Unused pad leaves comparison alone")
	Input.joy_connection_changed.emit(device, false)
	check(game.paused and not game.blink and game.held.is_empty(), "Lost pad pauses and releases comparison")
	_resume_with(3)
	await _cover()
	await _ridge_loading()
	await _ridge_paused()
	await _ridge()
	_press(JOY_BUTTON_X)
	check(game.dialog == "new", "X still offers a new expedition")
	_press(JOY_BUTTON_B)
	_press(JOY_BUTTON_Y)
	check(game.excursion and game.segment == "lantern", "Y opens the short crossing")
	await _cover()
	_press(JOY_BUTTON_DPAD_UP)
	check(game.chapter == game.Chapter.TRACE, "Up resumes the five acts")
	_totality_and_ending()
	await _cover()
	game.set_process(true)
	_press(JOY_BUTTON_DPAD_DOWN)
	check(is_instance_valid(game) and current_scene == game and game.get("ridge_loading") == true, "Cover stays while the ridge loads before quitting")
	_press(JOY_BUTTON_START)
	check(game.paused, "Start pauses while the ridge loads")
	_press(JOY_BUTTON_Y)
	check(game.closing, "Y exits from pause")
	print("Pad story: %d failures" % failures)
	if failures:
		quit(1)
