extends SceneTree

const Sim := preload("res://scripts/eclipse_sim.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("CAPTURE staging")
	var out := OS.get_environment("EDD_CAPTURE_DIR")
	var game = load("res://scenes/v2/game_root.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var act = game._mount(load("res://scenes/v2/act3_darkroom.tscn"))
	act.notes_requested.connect(game._open_notes)
	act._audio = game._audio
	act._sim = Sim.new(77)
	act._bet = 1
	var plate: Dictionary = act._sim.develop({"duration": 40.0, "clear": 28.0, "cloudy": 12.0, "sunlit": false}, 0)
	plate.read = true
	plate.included = true
	plate.reading = act._sim.reading_for_value(1.42)
	act._sim.plates.append(plate)
	act._telegram = {"id": "hopeful", "text": "THROUGH CLOUD. HOPEFUL."}
	act._show_epilogue()
	await process_frame
	print("CAPTURE draw expected")
	await RenderingServer.frame_post_draw
	var epilogue := root.get_texture().get_image()
	assert(epilogue.save_png(out.path_join("38-london-epilogue.png")) == OK)
	print("CAPTURE first frame saved")
	act.notes_requested.emit()
	await process_frame
	await RenderingServer.frame_post_draw
	var notes := root.get_texture().get_image()
	assert(notes.save_png(out.path_join("39-london-notes.png")) == OK)
	var receipt := FileAccess.open(out.path_join("receipt.md"), FileAccess.WRITE)
	receipt.store_string("state: London epilogue and Historical Notes opened from London\nlocale: " + TranslationServer.get_locale() + "\ntext_scale: " + str(GameSettings.text_scale) + "\nreduced_motion: " + str(GameSettings.reduced_motion) + "\nsize: " + str(root.get_viewport().get_visible_rect().size) + "\ntime: " + Time.get_datetime_string_from_system(false, true) + " JST\n")
	receipt.close()
	print("CAPTURE done")
	game._audio.stop_all_audio()
	quit()
