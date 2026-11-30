extends SceneTree

const SETTINGS_ID := "v2.menu.settings"
const TITLE_ID := "v2.title.heading"
const LANGUAGE_ID := "v2.settings.language"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var target: String = OS.get_cmdline_user_args()[0]
	var first: String = L.LOCALES[(L.LOCALES.find(target) + 1) % L.LOCALES.size()]
	var catalog := load("res://locale/%s.po" % target) as Translation
	var first_catalog := load("res://locale/%s.po" % first) as Translation
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var game := current_scene
	var title: Control = game._stage

	_press(title, SETTINGS_ID)
	var language: OptionButton = game._language_option
	var names: Array[String] = []
	for index in language.item_count:
		names.append(language.get_item_text(index))
	_check(game._settings.visible and paused, "Title Settings opens as a modal")
	_check(names == ["繁體中文", "English", "日本語", "한국어"], "Language names are self-identifying")
	_check(language.selected == L.LOCALES.find(L.current()), "Unset selection reflects the running locale")
	_select(language, L.LOCALES.find(first))
	_check(game._settings.visible and paused and game._stage == title, "Live switch keeps title Settings open")
	_check_caption(title.heading.text, first_catalog, TITLE_ID)
	_check_menu(game._settings, first_catalog)

	_select(game._resolution_option, 0)
	game._settings_done.pressed.emit()
	_check(not paused, "Closing title Settings unpauses")
	_press(title, "v2.title.start_journey")
	while game._transitioning:
		await process_frame
	var act: Node = game._stage
	var dialogue: Control = game._dialogue
	var current: Dictionary = dialogue._current

	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await process_frame
	_check(paused and game._pause.visible, "Escape opens pause during dialogue")
	_press(game._pause, SETTINGS_ID)
	_check(game._settings.visible and language.selected == L.LOCALES.find(first),
		"Pause Settings shows the chosen language")
	_select(language, L.LOCALES.find(target))
	_check(L.current() == target and game._settings.visible and paused and game._paused
		and not game._pause.visible and game._stage == act and dialogue._current == current,
		"Changing language preserves Settings, pause, act and current dialogue")
	_check_menu(game._settings, catalog)
	_check_caption(game._display_mode_option.text, catalog, "v2.settings.windowed")
	game._settings_done.pressed.emit()
	_check(game._pause.visible and paused, "Closing Settings returns to pause")
	_press(game._pause, SETTINGS_ID)
	_check(language.selected == L.LOCALES.find(target) and game._resolution_option.selected == 0,
		"Reopening Settings preserves language and resolution selection")
	game._settings_done.pressed.emit()
	_press(game._pause, "v2.pause.resume")
	_check(not paused, "Localized Resume unpauses the same act")
	dialogue._finish_reveal()
	dialogue._advance_or_reveal()
	_check_caption(dialogue._body_lbl.text, catalog, "v2.story.cambridge.opening.kit_enters")

	var saved := ConfigFile.new()
	_check(saved.load(GameSettings.settings_path()) == OK and saved.get_value("video", "width") == 1280,
		"Language changes preserve the saved display setting")
	await game._audio.stop_and_drain()
	print("v2 language UI %s: %d checks, %d failures" % [target, _checks, _failures])
	quit(int(_failures != 0))


func _select(option: OptionButton, index: int) -> void:
	option.get_popup().index_pressed.emit(index)


func _press(panel: Control, id: String) -> void:
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.get_meta("caption_id", "") == id:
			_check(button.is_visible_in_tree() and button.text == L.t(id), "Visible button: " + id)
			button.pressed.emit()
			return
	_check(false, "Missing button: " + id)


func _check_menu(panel: Control, catalog: Translation) -> void:
	var captions := [SETTINGS_ID, LANGUAGE_ID, "v2.menu.close"]
	for control: Control in panel.find_children("*", "Control", true, false):
		var id: String = control.get_meta("caption_id", "")
		if id in captions:
			_check_caption(control.text, catalog, id)
			captions.erase(id)
	_check(captions.is_empty(), "Settings contains its heading, language row and close button")


func _check_caption(actual: String, catalog: Translation, id: String) -> void:
	var expected := catalog.get_message(id)
	_check(not expected.is_empty() and actual == expected,
		"%s %s: expected %s, got %s" % [catalog.locale, id, expected, actual])


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)
