extends "res://v3/director/capture_journal_flow.gd"

const RIGHT := "View/World/PaperRight/Ink"


func _run() -> void:
	print("CAPTURE staging")
	root.size = SIZE
	var args := OS.get_cmdline_user_args()
	var settings := GameSettings.settings_path()
	if args.size() != 2 or _output.is_empty() or settings != _output.path_join("settings.cfg"):
		_fail("Run through the isolated windowed launcher with receipt directory and PR number", ERR_INVALID_PARAMETER)
		return
	var save := SaveState.new(settings)
	save.set_reduced_motion(true)
	for locale in ["en", "zh_TW"]:
		OS.set_environment("EDD_LOCALE", locale)
		save.start_new_game()
		save.unlock_act(2)
		save.set_locale(locale)
		var director := await _launch()
		await director.enter_act(2)
		var eclipse: Node = director.active_scene
		eclipse.playing = false
		eclipse.seek(16.0)
		while not eclipse.cloud_deck.effect.enabled or not eclipse.mirror_cloud_deck.effect.enabled:
			await process_frame
		eclipse.playing = true
		for plate in range(1, 4):
			eclipse.cloud_state = [0, 2, 1][plate - 1]
			_accept()
			if plate == 1:
				var number: Label = director._slide_number
				if not number.is_visible_in_tree() or not number.text.contains("1"):
					_fail("The visible slide prompt must name plate 1", ERR_INVALID_DATA)
					return
				if locale == "en":
					print("CAPTURE draw expected")
				if not await _still("slide-prompt", locale):
					return
				if locale == "en":
					print("CAPTURE first frame saved")
			for frame in 18:
				await process_frame
			_accept()

		eclipse.seek(eclipse.c3 - 0.05)
		while not director._act_next.has_focus():
			await process_frame
		_accept()
		while not director.has_node(BOOK):
			await process_frame
		var book := director.get_node(BOOK)
		var ink := book.get_node(RIGHT)
		for row in 16:
			var expected := row < 3
			if not ink.plate_row(row).all(func(cell: String) -> bool: return (not cell.is_empty()) == expected):
				_fail("Expected the first three rows alone to be inked", ERR_INVALID_DATA)
				return
		if book.spread_index != 2:
			_fail("Expected the Act III spread", ERR_INVALID_DATA)
			return
		if not await _still("act-iii-register", locale):
			return

	var receipt_dir := args[0]
	var error := DirAccess.make_dir_recursive_absolute(receipt_dir)
	if error != OK:
		_fail("Creating receipt directory", error)
		return
	var receipt := FileAccess.open(receipt_dir.path_join("index.md"), FileAccess.WRITE)
	if receipt == null:
		_fail("Opening the capture receipt", FileAccess.get_open_error())
		return
	receipt.store_string("# Act III plate register\n\nLauncher command `%s`\n\nGodot command `%s`\n\n" % [
		OS.get_environment("EDD_CAPTURE_COMMAND"), OS.get_environment("EDD_CAPTURE_GODOT_COMMAND")])
	receipt.store_string("| State | Locale | Size | Text scale | Reduced motion | Time | File |\n")
	receipt.store_string("| --- | --- | --- | --- | --- | --- | --- |\n" + "\n".join(_rows) + "\n")
	receipt.close()
	var marker := FileAccess.open(_output.get_base_dir().path_join(".archive-pr"), FileAccess.WRITE)
	if marker == null:
		_fail("Opening the PR archive marker", FileAccess.get_open_error())
		return
	marker.store_line(args[1])
	marker.close()
	print("CAPTURE done")
	quit()


func _accept() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
