extends SceneTree

const GAME := preload("res://scenes/v2/game_root.tscn")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "res://.godot/v2-dialogue-log-%d.cfg" % OS.get_process_id()
	OS.set_environment("EDD_SETTINGS_PATH", path)
	root.get_node("TestGuard").require_script_error_checks()
	root.size = Vector2i(1280, 720)
	Engine.time_scale = 8.0

	var game := GAME.instantiate()
	root.add_child(game)
	var body := await _open_cambridge_log(game)
	var normal_height := body.get_line_height(0)
	_check(normal_height > 0, "Cambridge log contains rendered text at 1.0x")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_button(game._pause, "v2.menu.settings").pressed.emit()
	for option: OptionButton in game._settings.find_children("*", "OptionButton", true, false):
		if option.get_parent().get_child(0).text == L.t("v2.settings.text_size"):
			option.select(GameSettings.TEXT_SCALES.find(1.2))
			option.item_selected.emit(option.selected)
			break
	_button(game._settings, "v2.menu.close").pressed.emit()
	_button(game._pause, "v2.pause.resume").pressed.emit()
	_key(KEY_TAB)
	await process_frame
	_check(body.get_line_height(0) > normal_height, "Reopened log body grows after Settings selects 1.2x")

	await game._audio.stop_and_drain()
	game.free()
	# A fresh process begins with the default static value before loading saved settings.
	GameSettings.text_scale = 1.0
	game = GAME.instantiate()
	root.add_child(game)
	body = await _open_cambridge_log(game)
	_check(GameSettings.text_scale == 1.2, "The game loads the saved text size")
	_check(body.get_line_height(0) > normal_height, "Cambridge log body grows with saved 1.2x on startup")
	_key(KEY_ESCAPE)
	var dialogue: Control = game._dialogue
	var opening: Array = dialogue.history.duplicate()
	for i in 30:
		dialogue.history.append_array(opening)
	_key(KEY_TAB)
	for i in 3:
		await process_frame
	var scroll := body.get_parent() as ScrollContainer
	var bar := scroll.get_v_scroll_bar()
	var bottom := int(bar.max_value - bar.page)
	scroll.scroll_vertical = bottom
	_check(bottom > 0 and scroll.scroll_vertical == bottom, "Long log scrolls to the bottom at 1.2x")
	_check(body.get_content_width() <= body.size.x, "Wrapped log text fits the body width at 1.2x")

	await game._audio.stop_and_drain()
	game.free()
	DirAccess.remove_absolute(path)
	print("v2 dialogue log suite: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _open_cambridge_log(game: Control) -> RichTextLabel:
	_button(game._stages, "v2.title.start_journey").pressed.emit()
	while game._transitioning:
		await process_frame
	_key(KEY_TAB)
	await process_frame
	_check(game._dialogue.is_log_open(), "Tab opens the Dialogue Log in Cambridge")
	return game._dialogue._log_rich


func _button(scope: Node, key: String) -> Button:
	for button: Button in scope.find_children("*", "Button", true, false):
		if button.text == L.t(key):
			return button
	return null


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if ok:
		print("PASS: " + message)
	else:
		_failures += 1
		printerr("FAIL: " + message)
