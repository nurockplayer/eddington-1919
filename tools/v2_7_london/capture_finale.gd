extends SceneTree

const Sim := preload("res://scripts/eclipse_sim.gd")
const Judgment := preload("res://scripts/judgment.gd")

var _output := OS.get_environment("EDD_CAPTURE_DIR")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	var timings := {}
	for locale: String in ["en", "ja"]:
		L.apply(locale)
		var game := preload("res://scenes/v2/game_root.tscn").instantiate()
		root.add_child(game)
		# Start at the live darkroom with two already-read plates.
		var sim := Sim.new(74526)
		for i in 2:
			var plate := sim.develop({"duration": 12.0, "clear": 12.0, "cloudy": 0.0, "sunlit": false}, i)
			plate.read = true
			plate.included = true
			plate.reading = sim.reading_for_value(1.72 + i * 0.04)
			sim.plates.append(plate)
		game._sim = sim
		game._bet_1917 = 0
		game._from_cambridge = true
		game._kit_page = 1
		game._show_darkroom()
		var act: Control = game._stage
		var dialogue: Control = game._dialogue
		await _finish(dialogue, 0)
		act._skip_develop()
		await _finish(dialogue, 0)
		await act._lock_result()
		await _finish(dialogue, 0)
		act._choose_wire(Judgment.TELEGRAMS[1])
		act._choose_reason("measured")
		if locale == "en":
			print("CAPTURE draw expected")
			await RenderingServer.frame_post_draw
			_mark(timings, "telegram")
			print("CAPTURE first frame saved")
			await create_timer(3.0).timeout
		act._send.pressed.emit()
		await dialogue.line_shown
		await _finish(dialogue, 2.5 if locale == "en" else 0.0)
		assert(act._stage == act.Stage.HALL and not dialogue.active)
		if locale == "en":
			_mark(timings, "hall")
		else:
			await _still("ja-hall")
		while act._stage == act.Stage.HALL:
			await process_frame
		assert(act._stage == act.Stage.HEADLINE and not dialogue.active)
		if locale == "en":
			_mark(timings, "headline")
		else:
			await _still("ja-newspaper")
		while act._stage == act.Stage.HEADLINE:
			await process_frame
		assert(dialogue._current.get("t") == "v2.story.london.opening")
		if locale == "en":
			_mark(timings, "desk")
			await _finish(dialogue, 2.0)
			await create_timer(3.0).timeout
			_mark(timings, "end")
		await game._audio.stop_and_drain()
		game.free()
	var file := FileAccess.open(_output.path_join("timings.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(timings))
	file.close()
	print("CAPTURE done")
	quit()


func _mark(timings: Dictionary, state: String) -> void:
	timings[state] = Engine.get_process_frames() / 60.0


func _finish(dialogue: Control, hold: float) -> void:
	while dialogue.active:
		dialogue._finish_reveal()
		if hold > 0.0:
			await create_timer(hold).timeout
		if dialogue._current.has("choices"):
			dialogue._pick_choice(0)
		else:
			dialogue._advance_or_reveal()


func _still(state: String) -> void:
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_png(_output.path_join(state + ".png")) == OK)
