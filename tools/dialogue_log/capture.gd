extends SceneTree

const GAME := preload("res://scenes/v2/game_root.tscn")
const SIZE := Vector2i(1280, 720)

var _out := OS.get_environment("EDD_CAPTURE_DIR")
var _settings := OS.get_environment("EDD_SETTINGS_PATH")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	root.size = SIZE
	var baseline := "--baseline" in OS.get_cmdline_user_args()
	var receipt := FileAccess.open(_out.path_join("receipt.md"), FileAccess.WRITE)
	receipt.store_line("| File | State | Locale | Text scale | Reduced motion | Frame size | Time |")
	receipt.store_line("| --- | --- | --- | --- | --- | --- | --- |")
	print("CAPTURE draw expected")
	for locale: String in L.LOCALES:
		var first := await _frame(locale, 1.0)
		var tag := locale.replace("_", "-")
		var name := tag + ("-main-1.0x.png" if baseline else "-1.0x-vs-1.2x.png")
		var output := first
		if not baseline:
			var second := await _frame(locale, 1.2)
			output = Image.create_empty(SIZE.x * 2, SIZE.y, false, first.get_format())
			output.blit_rect(first, Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
			output.blit_rect(second, Rect2i(Vector2i.ZERO, SIZE), Vector2i(SIZE.x, 0))
		assert(output.save_png(_out.path_join(name)) == OK)
		receipt.store_line("| %s | Cambridge tea choice, Dialogue Log open at top | %s | %s | off | 1280×720 each | %s JST |" % [
			name, tag, "1.0×" if baseline else "1.0× left, 1.2× right",
			Time.get_datetime_string_from_system(false, true)])
		if locale == L.LOCALES[0]:
			print("CAPTURE first frame saved")
	receipt.close()
	print("CAPTURE done")
	quit()


func _frame(locale: String, scale: float) -> Image:
	var config := ConfigFile.new()
	config.set_value("video", "width", SIZE.x)
	config.set_value("video", "height", SIZE.y)
	config.set_value("ui", "text_scale", scale)
	assert(config.save(_settings) == OK)
	GameSettings.text_scale = 1.0
	L.apply(locale)
	var game := GAME.instantiate()
	root.add_child(game)
	game._start_game(true)
	while game._transitioning:
		await process_frame
	var dialogue: Control = game._dialogue
	while dialogue._current.get("key") != "opening_tea":
		dialogue._advance_or_reveal()
	dialogue._finish_reveal()
	dialogue.toggle_log(true)
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(frame.get_size() == SIZE, "Unexpected capture size: %s" % frame.get_size())
	await game._audio.stop_and_drain()
	game.free()
	return frame
