extends SceneTree

const Palette := preload("res://scripts/v2/theme_palette.gd")

var _output := OS.get_environment("EDD_CAPTURE_DIR")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	L.apply("zh_TW")
	var game := preload("res://scenes/v2/game_root.tscn").instantiate()
	root.add_child(game)
	game._start_game(true)
	while game._transitioning:
		await process_frame
	_finish_dialogue(game._dialogue)
	game._stage._on_hotspot("lightbox")
	var desk: Control = game._stage._desk
	desk._flip()
	for step in 6:
		desk._rotate(0.5)
	assert(desk.aligned, "Plate 14 must be aligned for Report")
	desk._report()
	_finish_dialogue(game._dialogue)
	assert(desk._preview_row.is_visible_in_tree(), "Report must reach the preview")

	var frames := PackedStringArray()
	print("CAPTURE draw expected")
	for pixels: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = pixels
		for index in 3:
			var filename := "%dp-detent-%d.png" % [pixels.y, index]
			frames.append(await _capture(desk, pixels, index, filename))
			if frames.size() == 1:
				print("CAPTURE first frame saved")

	var small_window := Vector2i(1280, 720)
	root.size = small_window
	GameSettings.text_scale = 1.2
	GameSettings.refresh_fonts(self)
	for locale in ["en", "ko"]:
		L.apply(locale)
		Palette.refresh_captions(desk)
		frames.append(await _capture(desk, small_window, 2, "%s-720p-detent-2.png" % locale))

	var receipt := FileAccess.open(_output.get_base_dir().path_join("index.md"), FileAccess.WRITE)
	receipt.store_line("# Aligned Plate 14 deflection preview")
	receipt.store_line("\nReduced motion is %s.\n" % GameSettings.reduced_motion)
	receipt.store_line("| Frame | Detent | Locale | Window | Text scale | Captured |")
	receipt.store_line("| --- | --- | --- | --- | --- | --- |")
	receipt.store_line("\n".join(frames))
	receipt.store_line("\n```sh\n%s\n```" % OS.get_cmdline_user_args()[0])
	receipt.close()
	await game._audio.stop_and_drain()
	print("CAPTURE done")
	quit()


func _capture(desk: Control, pixels: Vector2i, index: int, filename: String) -> String:
	var button: Button = desk._detents[index]
	button.grab_focus()
	_confirm()
	assert(desk._preview_index == index, "The focused detent must be selected")
	for frame in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_size() == pixels, "Capture must match the requested window size")
	assert(image.save_png(_output.path_join(filename)) == OK)
	var link := "[%s](%s/%s)" % [filename, _output.get_file(), filename]
	return "| %s | %s | %s | %s | %s | %s |" % [link, button.text, L.current(), pixels,
		GameSettings.text_scale, Time.get_datetime_string_from_system(false, true) + " JST"]


func _confirm() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.pressed = pressed
		root.push_input(event)


func _finish_dialogue(dialogue: Control) -> void:
	while dialogue.active:
		dialogue._finish_reveal()
		if dialogue._choice_buttons.is_empty():
			dialogue._advance_or_reveal()
		else:
			dialogue._pick_choice(0)
