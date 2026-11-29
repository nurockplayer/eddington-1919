extends SceneTree

const Sim := preload("res://scripts/eclipse_sim.gd")
const Judgment := preload("res://scripts/judgment.gd")

var _output := OS.get_environment("EDD_CAPTURE_DIR")
var _size: Vector2i
var _receipt: FileAccess


func _initialize() -> void:
	_run.call_deferred()


func _finish_dialogue(dialogue: Control) -> void:
	while dialogue.active:
		dialogue._advance_or_reveal()


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	var release := InputEventKey.new()
	release.keycode = code
	root.push_input(release)


func _frame(name: String, state: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_size() == _size, "capture must match the requested window size")
	assert(image.save_png(_output.path_join(name + ".png")) == OK)
	_receipt.store_line("| %s.png | %s | %s |" % [name, state,
		Time.get_datetime_string_from_system(false, true) + " JST"])


func _run() -> void:
	print("CAPTURE staging")
	var pixels := OS.get_cmdline_user_args()[0].split("x")
	_size = Vector2i(int(pixels[0]), int(pixels[1]))
	_receipt = FileAccess.open(_output.path_join("frames.md"), FileAccess.WRITE)
	var game := preload("res://scenes/v2/game_root.tscn").instantiate()
	root.add_child(game)
	await process_frame
	assert(L.current() == "en", "Capture locale must match the English survey")
	_receipt.store_line("Locale: %s · text scale: %s · reduced motion: %s · window: %s" % [
		TranslationServer.get_locale(), GameSettings.text_scale, GameSettings.reduced_motion, _size])
	_receipt.store_line("\n| Frame | State | Captured |\n| --- | --- | --- |")

	# Follow the survey's seeded late-clear-gap exposure, using the same station
	# controls and sim setup as the v2 slice fixture.
	var sim := Sim.new(77)
	var station = game._mount(preload("res://scenes/v2/desk_eclipse_station.tscn"))
	station.start_station(sim, game._audio, true)
	station._begin_totality()
	sim.drive_wound = true
	sim.drive_error = 0.0
	station._t_game = float(sim.gaps[2].t) + 1.0
	station._toggle_shutter()
	for i in 36:
		station._advance_totality(0.1)
	station._toggle_shutter()
	assert(sim.plates.size() == 1 and sim.plates[0].usable, "Late-gap exposure must produce one usable plate")

	game._sim = sim
	game._bet_1917 = 0
	game._show_darkroom()
	var act = game._stage
	_finish_dialogue(game._dialogue)
	act._skip_develop()
	_finish_dialogue(game._dialogue)

	print("CAPTURE draw expected")
	await _frame("33-darkroom-measurement", "Comparator after development dialogue")
	print("CAPTURE first frame saved")
	_key(KEY_Z)
	assert(act._zoom.button_pressed, "Z must engage the comparator's ×2 zoom")
	await _frame("33b-darkroom-zoom", "Comparator at ×2 via Z")
	_key(KEY_Z)
	act._dial.value = sim.plates[0].value
	act._record_reading()
	await _frame("34-darkroom-reading", "Recorded plate reading and combined estimate")
	await act._lock_result()
	await _frame("35-darkroom-telegram", "Telegram form after locking the estimate")

	var form: Control = act._send.get_parent()
	var reason: String = Judgment.reasons_for(sim)[1].text
	var telegram: String = Judgment.TELEGRAMS[1].text
	for control in form.find_children("*", "Button", true, false):
		var button := control as Button
		if button.text.begins_with(telegram) or button.text == reason:
			button.button_pressed = true
			button.pressed.emit()
	assert(act._telegram.get("id") == "hopeful" and act._reason_id == "uncertain" and not act._send.disabled,
		"Selecting the hopeful wire and uncertainty reason must enable the send key")
	await _frame("36-darkroom-telegram-ready", "Through Cloud, Hopeful and uncertainty reason selected")
	_receipt.close()
	print("CAPTURE done")
	quit()
