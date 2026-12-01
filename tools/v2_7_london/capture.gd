extends SceneTree

const Sim := preload("res://scripts/eclipse_sim.gd")
const Judgment := preload("res://scripts/judgment.gd")

var _out := OS.get_environment("EDD_CAPTURE_DIR")
var _receipt: FileAccess


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	_receipt = FileAccess.open(_out.path_join("receipt.md"), FileAccess.WRITE)
	_receipt.store_line("| File | State | Locale | Text scale | Reduced motion | Size | Time |")
	_receipt.store_line("| --- | --- | --- | --- | --- | --- | --- |")
	var game := preload("res://scenes/v2/game_root.tscn").instantiate()
	root.add_child(game)
	var dialogue: Control = game._dialogue
	var sim := Sim.new(77)
	for i in 2:
		var plate := sim.develop({"duration": 12.0, "clear": 12.0, "cloudy": 0.0, "sunlit": false}, i)
		plate.read = true
		plate.included = true
		plate.reading = sim.reading_for_value(1.72 + i * 0.04)
		sim.plates.append(plate)

	for locale in ["en", "ja"]:
		L.apply(locale)
		dialogue.refresh_captions()
		var act = game._mount(load("res://scenes/v2/act3_darkroom.tscn"))
		act._audio = game._audio
		act._dialogue = dialogue
		act._sim = sim
		act._bet = 0
		act._kit_page = 1
		act._telegram = Judgment.TELEGRAMS[1]
		act._show_epilogue()
		if locale == "en":
			print("CAPTURE draw expected")
		await _capture(locale, "opening")
		if locale == "en":
			print("CAPTURE first frame saved")
		while dialogue._current.get("key") != "london_annotation":
			dialogue._finish_reveal()
			dialogue._advance_or_reveal()
		dialogue._finish_reveal()
		dialogue._choice_buttons[0].pressed.emit()
		await _capture(locale, "annotation-reply")
		while dialogue.active:
			dialogue._finish_reveal()
			dialogue._advance_or_reveal()
		await _capture(locale, "closing-actions")
		act._london_folios.get_child(0).pressed.emit()
		await _capture(locale, "newspaper-open")
	_receipt.close()
	await game._audio.stop_and_drain()
	print("CAPTURE done")
	quit()


func _capture(locale: String, state: String) -> void:
	for frame in 15:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var filename := "%s-%s.png" % [locale, state]
	assert(picture.save_png(_out.path_join(filename)) == OK)
	_receipt.store_line("| %s | %s | %s | %.1f | %s | %s | %s JST |" % [
		filename, state, locale, GameSettings.text_scale, GameSettings.reduced_motion,
		picture.get_size(), Time.get_datetime_string_from_system(false, true),
	])
