extends "res://v3/tests/e2e/test_input_full_loop.gd"

const JournalTest := preload("res://v3/journal/tests/test_recorded_journal.gd")
const BOOK := "ExpeditionJournal"
const RIGHT := "View/World/PaperRight/Ink"


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	Engine.max_fps = 60
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_pad = args.has("--pad")
		_route = args[0]
		if _route == "--record":
			await _record_and_quit()
		else:
			await _quit_during_replay()
		quit(1)
		return
	for locale in ["en", "zh_TW"]:
		_pad = locale == "zh_TW"
		_route = "%s %s" % [locale, "gamepad" if _pad else "keyboard"]
		var settings := FileAccess.create_temp(FileAccess.WRITE, "edd-plate-register", "cfg")
		var path := settings.get_path_absolute()
		var progress := path.get_basename() + "_progress.cfg"
		OS.set_environment("EDD_SETTINGS_PATH", path)
		OS.set_environment("EDD_LOCALE", locale)
		var prefs := ConfigFile.new()
		prefs.set_value("ui", "reduced_motion", true)
		prefs.save(path)
		await _check_persistence(progress)
		DirAccess.remove_absolute(progress)
		Engine.time_scale = 1.0
	print("Plate register: %d passed, %d failed (plus quit subprocess checks)" % [_passed, _failed])
	quit(int(_failed != 0))


func _record_and_quit() -> void:
	await _launch()
	var director := current_scene
	_press(KEY_ENTER, JOY_BUTTON_A)
	if not await _arrive(0):
		return
	for step in 2:
		_accept()
	var dome: Node = director.active_scene
	Engine.time_scale = 30.0
	var opened := await _until(func() -> bool: return dome.opening_progress >= 1.0, "Cambridge opens")
	Engine.time_scale = 1.0
	if not opened:
		return
	_accept()
	_accept()
	if not await _arrive(1):
		return
	if not _pad:
		_press(KEY_TAB, JOY_BUTTON_DPAD_DOWN)
	_press(KEY_TAB, JOY_BUTTON_DPAD_DOWN)
	_accept()
	_accept()
	_accept()
	if not await _arrive(2):
		return

	var eclipse: Node = director.active_scene
	eclipse.seek(10.0)
	var plate_label := "底片" if director.state.locale == "zh_TW" else "Plate"
	var means := {}
	for plate in range(1, 4):
		eclipse.cloud_state = 2 if plate == 2 else 0
		_accept()
		_expect(eclipse._dark_slide.position != eclipse._slide_rest, "Confirm opens plate %d" % plate)
		var number: Label = director.get("_slide_number")
		if _expect(number != null and number.is_visible_in_tree()
				and director._slide_prompt.is_visible_in_tree()
				and number.text == "%s %d ·" % [plate_label, plate],
				"the visible slide prompt names plate %d" % plate):
			_check_glyphs(number.text, number.get_theme_font("font"), "Slide prompt", number)
		var sum := 0.0
		for frame in 15:
			# Change weather mid-exposure to distinguish an interval mean from an endpoint sample.
			if plate == 1 and frame == 11:
				eclipse.cloud_state = 2
			sum += clampf(1.0 - eclipse.cloud_conditions().x, 0.0, 1.0)
			await process_frame
		means[plate] = sum / 15.0
		_accept()
		_expect(eclipse._dark_slide.position == eclipse._slide_rest, "Confirm closes plate %d" % plate)
	_expect(_saved_plates(director.save_path.get_basename() + "_progress.cfg").is_empty(),
		"individual closures leave the saved register alone")
	if not await _third_contact(eclipse):
		return
	var plates := _saved_plates(director.save_path.get_basename() + "_progress.cfg")
	if _expect(plates.size() == 3, "third contact saves exactly three exposures"):
		for plate in means:
			_expect(absf(plates.get(plate, -1.0) - means[plate]) <= 0.02, "plate %d matches its sampled mean" % plate)
		_expect(plates.get(2, 1.0) < plates.get(1, 0.0) and plates.get(2, 1.0) < plates.get(3, 0.0),
			"the thick-cloud exposure transmits less than the mixed and thinnest exposures")
	var book := await _open_book(2)
	if book:
		await _check_rows(book, means, true)
	await _quit_normally()


func _quit_during_replay() -> void:
	await _launch()
	var director := current_scene
	_press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	_expect(director._select.has_focus(), "Down reaches act selection")
	_accept()
	await process_frame
	await process_frame
	for step in director.state.unlocked_act - 2:
		_press(KEY_UP, JOY_BUTTON_DPAD_UP)
	if not _expect(director._act_buttons[2].has_focus(), "the picker selects Act III"):
		return
	_accept()
	if not await _arrive(2):
		return
	var eclipse: Node = director.active_scene
	eclipse.seek(10.0)
	eclipse.cloud_state = 2
	_accept()
	await process_frame
	_accept()
	_expect(eclipse.plate_exposure_seconds > 0.0 and eclipse._clock < eclipse.c3,
		"replay records a different exposure before quitting upstream of third contact")
	await _quit_normally()


func _check_persistence(progress: String) -> void:
	if not _child("--record"):
		return
	var original := _saved_plates(progress)
	await _launch()
	var director := current_scene
	_expect(director.get_node("%Continue").has_focus(), "Continue is focused after relaunch")
	_accept()
	if not await _arrive(3) or not await _bench():
		return
	var book := await _open_book(3)
	if book == null:
		return
	_expect(book.get_node(RIGHT).note() == "1.57″", "the Plate W bench reading is unchanged")
	_press(KEY_LEFT, JOY_BUTTON_DPAD_LEFT)
	_expect(book.spread_index == 2, "the Act III spread is reachable after relaunch")
	await _check_rows(book, original)
	_press(KEY_ESCAPE, JOY_BUTTON_B)
	if not await _arrive(4):
		return
	_accept()
	if not await _until(func() -> bool: return director.phase == director.Phase.CODA, "London reaches its verdict"):
		return
	var board: Label3D = director.active_scene.get_node("Board/Results")
	_expect(board.text.get_slice("\n", 4).contains("1.57″"), "London shows the same Plate W limb reading")

	if not _child("--leave-early"):
		return
	_expect(_saved_plates(progress) == original, "quitting before third contact preserves the register")
	await _launch()
	director = current_scene
	_accept()
	if not await _arrive(2):
		return
	var eclipse: Node = director.active_scene
	eclipse.cloud_state = 0
	eclipse.seek(eclipse.c3 - 0.05)
	var transmission := clampf(1.0 - eclipse.cloud_conditions().x, 0.0, 1.0)
	_accept()
	if not await _until(func() -> bool: return eclipse._clock >= eclipse.c3,
			"third contact closes the open slide"):
		return
	_expect(eclipse._dark_slide.position == eclipse._slide_rest, "third contact seats the slide")
	var replacement := _saved_plates(progress)
	_expect(replacement.size() == 1 and absf(replacement.get(1, -1.0) - transmission) <= 0.02,
		"finished replay replaces the register with its single exposure")
	_expect(is_equal_approx(director.state.deflection_arcsec, 1.57), "replay preserves the bench reading")
	book = await _open_book(2)
	if book == null:
		return
	await _check_rows(book, {1: transmission})
	await _launch()
	director = current_scene
	_press(KEY_LEFT, JOY_BUTTON_DPAD_LEFT)
	_expect(director.get_node("%Begin").has_focus(), "Left focuses Begin Expedition")
	_accept()
	if not await _arrive(0):
		return
	var cleared := _progress_config(progress)
	_expect(_saved_plates(progress).is_empty() and not cleared.has_section_key("expedition", "deflection_arcsec")
		and not cleared.get_value("expedition", "journey_completed"), "Begin Expedition clears the expedition records")

	var legacy := FileAccess.open(progress, FileAccess.WRITE)
	legacy.store_string("[expedition]\n\nunlocked_act=3\nlast_act=2\ndeflection_arcsec=0.0\n")
	legacy.close()
	await _launch()
	director = current_scene
	_accept()
	if not await _arrive(2):
		return
	_expect(director.state.deflection_arcsec == 0.0, "an older save without plates retains its bench reading")
	_press(KEY_TAB, JOY_BUTTON_DPAD_RIGHT)
	book = await _open_book(2)
	if book:
		await _check_rows(book, {})


func _launch() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	current_scene.fade_seconds = 0.025
	current_scene.card_seconds = 0.1


func _child(mode: String) -> bool:
	var args := ["--headless", "--fixed-fps", "60", "--path", ".", "--script", get_script().resource_path, "--", mode]
	if _pad:
		args.append("--pad")
	var output := []
	var status := OS.execute(OS.get_executable_path(), args, output, true)
	if not _expect(status == 0, "%s quits successfully: %s" % [mode, str(output)]):
		return false
	print(str(output[0]).strip_edges())
	return true


func _quit_normally() -> void:
	print("Plate register %s %s: %d passed, %d failed" % [L.current(), _route, _passed, _failed])
	if _failed == 0:
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		await process_frame


func _third_contact(eclipse: Node) -> bool:
	eclipse.seek(eclipse.c3 - 0.05)
	return await _until(func() -> bool:
		return eclipse._clock >= eclipse.c3 and current_scene._act_next.has_focus(),
		"third contact focuses Continue")


func _open_book(spread: int) -> Node:
	_accept()
	if not await _until(func() -> bool: return current_scene.has_node(BOOK), "Continue opens the journal"):
		return null
	var book := current_scene.get_node(BOOK)
	_expect(book.is_open and book.spread_index == spread, "the journal opens on spread %d" % spread)
	return book


func _progress_config(path: String) -> ConfigFile:
	var config := ConfigFile.new()
	_expect(config.load(path) == OK, "expedition progress loads from disk")
	return config


func _saved_plates(path: String) -> Dictionary:
	return _progress_config(path).get_value("expedition", "plates", {})


func _check_rows(book: Node, plates: Dictionary, check_glyphs := false) -> void:
	var ink := book.get_node(RIGHT)
	if check_glyphs:
		ink.set_script(JournalTest.FontProbe)
		ink.set_page(2, true, current_scene.state.locale, book._record)
		await process_frame
	for row in 16:
		var number := row + 1
		var expected: Array[String] = ["", ""]
		if plates.has(number):
			expected = ["%02d" % number, "%d%%" % roundi(float(plates[number]) * 100.0)]
		var actual: Array[String] = ink.plate_row(row)
		_expect(actual == expected, "row %d is %s (got %s)" % [number, expected, actual])
		if check_glyphs and plates.has(number):
			for value in actual:
				var face := ink.drawn_faces.get(value) as Font
				if _expect(face != null, "row %d draws %s" % [number, value]):
					_check_glyphs(value, face, "Plate register", ink)
