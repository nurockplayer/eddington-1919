extends "res://v3/expedition/test_story.gd"

const FULL_GAME := "res://v3/campaign/campaign.tscn"
const VIEWS := {
	"invitation": [0, 1, 2, 3], "cambridge": [0, 1, 2, 3, 4, 5],
	"passage": [0, 1], "voyage": [0, 1, 2, 3, 5, 6, 8, 9, 10], "shore": [0, 1, 2],
	"island": [0, 2, 3, 4, 7, 11, 12], "rain": [0, 1], "oxford": [0], "winter": [0], "laboratory": [3, 4],
	"variables": [0, 1, 2, 3, 5], "signals": ["splice", "read", "proof"],
	"brazil": [0, 1], "hearing": [0, 1, 2, 3, 4, 5, 6, 7, 8], "hearth": [0, 1, 2]}
var shots := {}
var inputs := 0


func _initialize() -> void:
	OS.set_environment("EDD_SETTINGS_PATH", OS.get_cache_dir().path_join("edd-options-%d.cfg" % OS.get_process_id()))
	super._initialize()


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 390000:
		printerr("Campaign story timed out")
		quit(1)
	return false


func _complete(id: String, alternate := false) -> void:
	check(game.segment == id, "Expected " + id + " got " + game.segment)
	var driver = load("res://v3/campaign/solve_%s.gd" % id) if id in game.TASKS else null
	var count := 0
	while game.segment == id and count < 1000:
		var task = game.activity
		var s: Dictionary = task.s
		var page = s.get("stage", s.get("page", s.get("step", s.get("case", 0))))
		var shot := id + "-" + str(page)
		if id == "voyage" and task.mode() == "choice":
			shot += "-" + s.choice
		if id == "voyage" and task.sighted() and s.x in [3, 7]:
			shot += "-lamp-" + str(s.x)
		if id == "rain" and alternate:
			shot += "-empty"
		if id == "hearing" and s.projected:
			shot += "-projected-" + str(s.round)
		if not shots.has(shot) and page in VIEWS.get(id, []):
			game._process(0.9)
			await _frame(shot)
			shots[shot] = true
		if alternate and id == "rain" and page == 1:
			_key(KEY_RIGHT)
		var command: Key = driver.next_key(task) if driver else KEY_ENTER
		if command == KEY_ENTER:
			_before_confirmation(id, task)
		_key(command)
		count += 1
		inputs += 1
	check(count > 0 and count < 1000, "Blocked in " + id)
	print("Completed ", id, " in ", count, " key events")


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


func _before_confirmation(_id: String, _task) -> void:
	pass


# Same sky, two exposures. The second plate cannot be fitted while
# the assistant changing it has his eye to the telescope.
func _opening_tradeoff() -> void:
	var results := []
	for share in [false, true]:
		var visit := preload("field_book.gd").new(1919)
		visit.fit({"cargo": "spring", "island_kit": "rack"})
		visit.trim(-6)
		visit.advance(22.25 - visit.clock)
		for i in 2:
			visit.shutter()
			visit.advance(5.75)
			visit.shutter()
			if i == 0:
				if share:
					check(visit.offer_lens(), "Can lend the eyepiece while loading")
					visit.advance(visit.TURN)
					check(visit.glimpse == "seen", "He saw the first gap")
					check(is_equal_approx(visit.loaded_at - visit.clock, 2.5), "The fresh plate still needs fitting")
				visit.advance(visit.loaded_at - visit.clock)
		var plates := visit.sim.plates
		check(plates.size() == 2 and plates[0].usable, "First exposure is safe in either case")
		results.append(plates.filter(func(photo): return photo.usable).size())
		print("First opening, shared ", share, " ", visit.proof_notes())
	check(results == [2, 1], "The first opening costs an exposure when the lens is lent")


func _short_crossing() -> void:
	var original: Dictionary = game.saved.duplicate(true)
	var original_disk := FileAccess.get_file_as_bytes(game.save_path)
	_mouse_action(KEY_T)
	check(game.excursion and game.segment == "lantern", "Excursion starts from title with a book present")
	_key(KEY_ENTER)
	for key in [KEY_ENTER, KEY_ENTER, KEY_ENTER, KEY_ENTER, KEY_RIGHT, KEY_ENTER, KEY_ENTER, KEY_LEFT, KEY_ENTER, KEY_ENTER, KEY_LEFT, KEY_ENTER]:
		_key(key)
	check(game.activity.s.get("choice") == "port", "Catch the early boat and collect the canvas")
	_key(KEY_ENTER)
	check(game.activity.s.page == 8 and game.activity.s.cloth == 1, "Carry the canvas onto the last chart")
	for i in 55:
		if game.segment != "voyage":
			break
		_key(preload("solve_voyage.gd").next_key(game.activity))
	check(game.segment == "landing" and not game.facts.beacon, "Finish the direct crossing")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	for i in 6:
		_key(KEY_LEFT)
	_key(KEY_ENTER)
	var visit = game.book
	check(game.phase == game.Phase.WATCH, "Excursion uses the real shutter")
	game._process(38.0)
	for i in 4:
		_key(KEY_SPACE)
		game._process(6.5)
		_key(KEY_SPACE)
		game._process(2.6)
	check(visit.stowed(), "Four holders packed")
	_key(KEY_ESCAPE)
	_key(KEY_SPACE)
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	check(is_equal_approx(visit.clock, 294.0) and game.message_left <= 0.0, "Skip to the last eight seconds in slow motion")
	_key(KEY_ESCAPE)
	_key(KEY_SPACE)
	_key(KEY_ESCAPE)
	_key(KEY_LEFT)
	check(visit.aligned(), "No correction after stowing the drive")
	game._process(8.3)
	_click(Vector2(1394, 219))
	check(is_equal_approx(visit.contact, 302.3), "The brass dial itself is clickable")
	game._process(5.0)
	check(game.segment == "postcard" and game.facts.proofs.size() == 4, "Four captions on the proof sheet")
	_key(KEY_ENTER)
	check(game.activity.picking_print(), "Choose an actual contact print")
	_click(Vector2(600, 560))
	check(game.activity.s.cursor == 3 and not game.activity.enlarged, "Select print four with the mouse")
	_pad(JOY_BUTTON_X)
	_pad(JOY_BUTTON_DPAD_LEFT)
	check(game.activity.enlarged and game.activity.s.cursor == 2, "Compare prints under the loupe")
	_key(KEY_ENTER)
	check(game.activity.picking_print(), "Do not confirm through a loupe")
	_key(KEY_SPACE)
	_key(KEY_ENTER)
	check(game.activity.evidence().kept_print == 2 and game.activity.s.page == 2, "Kit gets the selected print, even if faint")
	_key(KEY_ENTER)
	check(game.chapter == game.Chapter.DOME and not game.excursion, "Return to the cover")
	check(game.saved == original and original_disk == FileAccess.get_file_as_bytes(game.save_path), "Five-act journal is untouched, in memory and on disk")
	print("Short crossing: cape, four exposures, half-speed skip, stopped watch, unchanged journal")


func _play() -> void:
	_opening_tradeoff()
	change_scene_to_file(FULL_GAME)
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
	await _frame("invitation-0")
	shots["invitation-0"] = true
	_click(Vector2(482, 364))
	check(game.activity.enlarged, "Click print to inspect")
	await _frame("college-enlarged")
	_key(KEY_ENTER)
	check(game.activity.s.page == 0, "Inspecting print cannot turn page")
	_pad(JOY_BUTTON_X)
	check(not game.activity.enlarged, "Gamepad closes print")
	_key(KEY_ENTER)
	await _frame("invitation-1")
	_key(KEY_ENTER)
	_click(Vector2(1190, 635))
	check(game.activity.s.cursor == 1 and game.activity.s.page == 2, "Click a prediction without turning the page")
	_key(KEY_DOWN)
	check(game.activity.s.cursor == 2, "Vertical choices on the envelope")
	_key(KEY_UP)
	await _frame("pencil-choice")
	_click(Vector2(1150, 585))
	await _complete("invitation")
	check(game.facts.kit_word == 0, "Promised Kit six seconds")
	_mouse_action(KEY_H)
	check(game.help == 1, "Clickable hint")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.help == 2 and not game.example.is_empty(), "A worked example on request")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.help == 0, "Restore the objective")
	_pad(JOY_BUTTON_DPAD_UP)
	check(game.journal, "Controller journal")
	await _frame("field-book")
	_key(KEY_R)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	await _frame("wrong-turn")
	for i in 6:
		_key(KEY_LEFT)
	_key(KEY_ENTER)
	check(game.activity._trend() == 1 and game.activity.s.bet, "Double star now visibly closer")
	await _frame("one-notch")
	await _complete("cambridge")
	check(game.chapter == game.Chapter.VOYAGE, "Found the moving star")
	await _complete("passage")
	await _complete("voyage")
	_mouse_action(KEY_LEFT)
	check(game.near_star, "Set the dividers")
	game._process(3.5)
	await _frame("03-voyage")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	await _complete("shore")
	game._process(3.0)
	await _frame("04-island")
	_key(KEY_RIGHT)
	check(root.get_camera_3d().name == "SeaGlance", "Visit the lookout")
	_key(KEY_SPACE)
	_key(KEY_ENTER)
	_click(Vector2(534, 424))
	check(game.activity.s.positions[0] == 2, "Position a brass counterweight on the rail")
	_key(KEY_ENTER)
	await _frame("test-lamp")
	await _complete("island")
	_key(KEY_ENTER)
	check(game.phase == game.Phase.DRIVE, "Must set the drive")
	for i in 6:
		_key(KEY_LEFT)
	await _frame("05-drive")
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	_key(KEY_SPACE)
	check(game._pace(0.0) == 0.5, "Half-speed observation")
	_key(KEY_SPACE)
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
		game._process(4.0)
		if not book.aligned():
			await _frame("wind-in-the-lens")
			for click in 12:
				if book.aligned():
					break
				_key(KEY_LEFT if book.sim.drive_error > 0 else KEY_RIGHT)
		game._process(2.2)
		if book.sim.plates.is_empty():
			await _frame("09-exposure")
		game._process(1.8)
		_key(KEY_SPACE)
		check(not game.message.contains("星點"), "Sealed glass gives no diagnosis")
		if book.sim.plates.size() == 1:
			var began: float = book.clock
			var was_due: float = book.loaded_at
			_pad(JOY_BUTTON_RIGHT_SHOULDER)
			check(book.sharing() and game._pace(book.clock) == 1.0, "Hand over without skipping clouds")
			game._process(2.8)
			await _frame("kit-six")
			game._process(3.21)
			check(is_equal_approx(book.loaded_at, was_due + 6.0), "Reload paused across the handoff boundary")
			check(not book.sharing() and book.glimpse == "seen", "Kit saw the corona through the same gap")
			check(is_equal_approx(book.clock - began, 6.01) and book.sim.plates.size() == 1, "Six seconds cost time, never glass")
	check(book.sim.plates.size() == 2 and book.sim.plates.all(func(p): return p.usable), "Two usable photographs")
	while book.clock < 301.2999:
		game._process(minf(0.5, (301.3 - book.clock) / game._pace(book.clock)))
	await _frame("last-seconds")
	game._process(0.82)
	_pad(JOY_BUTTON_A)
	check(is_equal_approx(book.contact, 302.12), "Stop the watch on the first bead")
	await _frame("first-light")
	while book.clock < 307.0:
		game._process(0.5)
	check(game.phase == game.Phase.TRAY, "Real exposures reach tray")
	check(game.facts.glimpse == "seen" and game.facts.clear_looks >= 8, "Kit's drawing returns after the eclipse")
	check(is_equal_approx(game.facts.contact, book.contact) and "晚了 0.1 秒" in game.activity.pages[0][3], "Ink the two readings")
	await _complete("rain")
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
	var untouched: Array = book.sim.plates.duplicate(true)
	_key(KEY_RIGHT)
	await _complete("oxford")
	check(game.facts.kept_print == 1 and book.sim.plates == untouched, "Giving a copy changes no glass or readings")
	await _complete("laboratory")
	_key(KEY_T)
	check(game.dialog == "unread", "Unread plates are flagged")
	_key(KEY_TAB)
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
	change_scene_to_file(FULL_GAME)
	await scene_changed
	game = current_scene
	game.set_process(false)
	_key(KEY_ENTER)
	check(game.dialog == "new", "Old book is protected")
	_key(KEY_TAB)
	_short_crossing()
	_key(KEY_R)
	game._process(0.9)
	check(game.phase == game.Phase.DESK and game.book.sim.combined() == book.sim.combined(), "Checkpoint round trip")
	_key(KEY_T)
	await _complete("winter")
	await _complete("variables")
	await _complete("signals")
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
	await _complete("brazil")
	_key(KEY_RIGHT)
	_key(KEY_SPACE)
	_key(KEY_ENTER)
	await _frame("incomplete-pair")
	_key(KEY_SPACE)
	await _complete("hearing")
	for i in game.reason():
		_key(KEY_RIGHT)
	await _frame("17-defence")
	_key(KEY_ENTER)
	check(game.activity.kept_print == 1 and game.activity.impressions.size() == 2, "A personal print comes home to Cambridge")
	await _complete("hearth")
	check(game.chapter == game.Chapter.CODA and game.facts.has("revision"), "Revisit January's prediction")
	check(game.accepted and game.reply == game.reason(), "Claim and defence match measurements")
	await _frame("18-finale")
	_key(KEY_N)
	check(game.facts.kit_word == 0 and not game.facts.has("glimpse") and game.book.handoff < 0, "A new sky keeps the promise, not the experience")
	check(not game.facts.has("clear_looks") and not game.facts.has("contact") and game.book.contact < 0, "New sky, new time")
	check(game.seed_number == 1920 and game.book.sim.plates.is_empty(), "Replay has fresh weather and plates")
	_key(KEY_ENTER)
	for i in 6:
		_key(KEY_LEFT)
	_key(KEY_ENTER)
	game._process(325)
	check(game.facts.glimpse == "none", "Unused eyepiece on a second run")
	await _complete("rain", true)
	await _complete("oxford")
	await _complete("laboratory")
	await _complete("winter")
	await _complete("variables")
	await _complete("signals")
	check(game.phase == game.Phase.WIRE and game.book.sim.plates.is_empty(), "No fabricated glass")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	check(not game.accepted and not game.set_piece._slide.visible, "No projection or prediction without a photograph")
	check(not game.io_error, "Campaign autosave")
	print("Inputs in activities ", inputs)
	if not failures:
		await _quit_with_held_playback()
	print("Campaign story: %d failures" % failures)
	if failures:
		quit(1)


func _quit_with_held_playback() -> void:
	# Keep a playback alive even after the mixer has finished with it.
	game.audio._rain_player.play()
	var held: AudioStreamPlayback = game.audio._rain_player.get_stream_playback()
	var started := Time.get_ticks_msec()
	await game._quit_game()
	var elapsed := Time.get_ticks_msec() - started
	print("Quit with retained playback took %d ms" % elapsed)
	check(held != null and elapsed <= 3500, "bounded quit with retained playback")
