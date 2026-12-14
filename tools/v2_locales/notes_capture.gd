extends SceneTree

const GAME := preload("res://scenes/v2/game_root.tscn")

var _out := OS.get_environment("EDD_CAPTURE_DIR")
var _index: FileAccess
var _frames := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	var args := OS.get_cmdline_user_args()
	_index = FileAccess.open(_out.path_join("index.md"), FileAccess.WRITE)
	_index.store_line("# Historical notes stills")
	_index.store_line("\nCommit `%s`.\n\nCommand\n\n```sh\n%s\n```\n" % [args[0], args[1]])
	_index.store_line("| File | State | Locale | Size | Text scale | Reduced motion | Time |")
	_index.store_line("| --- | --- | --- | --- | --- | --- | --- |")
	var longest_locale := ""
	var longest_scroll := 0.0
	for dimensions in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		var scale := 1.2 if dimensions.y == 720 else 1.0
		for locale: String in L.LOCALES:
			var game := _open_notes(locale, dimensions, scale)
			var notes: Control = game._notes
			await _capture(notes, "starlight", dimensions)
			notes._tab_buttons[1].grab_focus()
			notes._tab_buttons[1].pressed.emit()
			await _capture(notes, "plates", dimensions)
			var bar: VScrollBar = notes._scroll.get_v_scroll_bar()
			var overflow := bar.max_value - bar.page
			if dimensions.y == 720 and overflow > longest_scroll:
				longest_locale = locale
				longest_scroll = overflow
			await game._audio.stop_and_drain()
			game.queue_free()
			await process_frame
	assert(not longest_locale.is_empty(), "The large-text plate card must exercise vertical scrolling")
	var game := _open_notes(longest_locale, Vector2i(1280, 720), 1.2)
	var notes: Control = game._notes
	notes._tab_buttons[1].pressed.emit()
	await process_frame
	await process_frame
	var bar: VScrollBar = notes._scroll.get_v_scroll_bar()
	notes._scroll.grab_focus()
	bar.value = bar.max_value
	assert(is_equal_approx(bar.value, bar.max_value - bar.page), "The last line must be reachable")
	await _capture(notes, "plates-end", Vector2i(1280, 720))
	await game._audio.stop_and_drain()
	_index.close()
	print("CAPTURE done")
	quit()


func _open_notes(locale: String, dimensions: Vector2i, scale: float) -> Control:
	L.apply(locale)
	var game := GAME.instantiate() as Control
	root.add_child(game)
	root.size = dimensions
	GameSettings.text_scale = scale
	GameSettings.reduced_motion = true
	GameSettings.refresh_fonts(self)
	var opener: Button
	for button: Button in game._stages.find_children("*", "Button", true, false):
		if button.get_meta("caption_id", "") == "v2.title.notes":
			opener = button
			break
	opener.grab_focus()
	opener.pressed.emit()
	return game


func _capture(notes: Control, state: String, dimensions: Vector2i) -> void:
	await process_frame
	await process_frame
	var bounds := notes.get_global_rect().grow(1.0)
	for button: Button in notes.find_children("*", "Button", true, false):
		assert(bounds.encloses(button.get_global_rect()), "Notes button clipped: " + button.text)
	assert(bounds.encloses(notes._scroll.get_global_rect()), "Notes scroll area clipped")
	if _frames == 0:
		print("CAPTURE draw expected")
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_size() == dimensions, "Unexpected frame size: %s" % image.get_size())
	var file := "%s-%dp-%s.png" % [L.current(), dimensions.y, state]
	assert(image.save_png(_out.path_join(file)) == OK, file)
	_index.store_line("| %s | %s | %s | %d×%d | %.1f | %s | %s JST |" % [file, state,
		L.current(), dimensions.x, dimensions.y, GameSettings.text_scale, GameSettings.reduced_motion,
		Time.get_datetime_string_from_system(false, true)])
	if _frames == 0:
		print("CAPTURE first frame saved")
	_frames += 1
