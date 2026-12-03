extends "res://tests/test_v2_e2e.gd"

var _failures := 0


func _run() -> void:
	root.gui_embed_subwindows = true
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var game := current_scene
	var overlay: Control = game._settings
	_check(await _press(game._stage, L.t("v2.menu.settings")) and overlay.visible, "Settings opens from Title")
	_check_theme(overlay)
	if not "--style-only" in OS.get_cmdline_user_args():
		await _check_layout(game, overlay)
		_key(KEY_ESCAPE)
		Engine.time_scale = 8.0
		await _press(game._stage, L.t("v2.title.start_journey"))
		await _expect("Cambridge loads", func(): return not game._on_title and not game._transitioning)
		_joy(JOY_BUTTON_START)
		_check(await _press(game._pause, L.t("v2.menu.settings")) and overlay.visible, "Settings opens from pause")
		await _check_input(overlay)
	await game._audio.stop_and_drain()
	print("v2 Settings widgets: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures != 0))


func _check_theme(overlay: Control) -> void:
	var defaults := ThemeDB.get_default_theme()
	var button_states := ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]
	for widget: Control in overlay.find_children("*", "Control", true, false):
		var kind := widget.get_class()
		if kind == "HSlider" or kind == "CheckBox" or kind == "OptionButton":
			var states := ["slider", "grabber_area", "grabber_area_highlight", "focus"] if kind == "HSlider" else button_states
			for state in states:
				_check(widget.has_theme_stylebox(state) and widget.get_theme_stylebox(state) != defaults.get_stylebox(state, kind),
					"%s uses copperplate %s" % [kind, state])
		if widget is OptionButton:
			var popup: PopupMenu = widget.get_popup()
			for state in ["panel", "hover"]:
				_check(popup.get_theme_stylebox(state) != defaults.get_stylebox(state, "PopupMenu"),
					"%s popup uses copperplate %s" % [widget.text, state])


func _check_layout(game: Node, overlay: Control) -> void:
	for locale in ["en", "ja"]:
		game._set_language(L.LOCALES.find(locale))
		for dimensions in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			var scale := 1.2 if dimensions.y == 720 else 1.0
			game._set_text_scale(GameSettings.TEXT_SCALES.find(scale))
			root.size = dimensions
			await process_frame
			await process_frame
			var frame: Control = overlay.get_node("Center").get_child(0)
			var bounds := root.get_visible_rect().grow(0.5)
			var fits := bounds.encloses(frame.get_global_rect())
			for control: Control in frame.find_children("*", "Control", true, false):
				if not control.is_visible_in_tree():
					continue
				fits = fits and frame.get_global_rect().grow(0.5).encloses(control.get_global_rect())
				fits = fits and Rect2(Vector2.ZERO, control.size + Vector2(0.5, 0.5)).has_point(control.get_combined_minimum_size())
				if control is OptionButton:
					control.show_popup()
					await process_frame
					var menu: PopupMenu = control.get_popup()
					fits = fits and menu.visible and bounds.encloses(Rect2(menu.position, menu.size))
					menu.hide()
			_check(fits and root.size == dimensions, "Unclipped Settings and popups at %s %s %.1f×" % [locale, dimensions, scale])


func _check_input(overlay: Control) -> void:
	for slider: HSlider in overlay.find_children("*", "HSlider", true, false):
		var old := slider.value
		_click(slider.get_global_rect().position + slider.size * Vector2(0.5, 0.5))
		_check(slider.value != old, "Mouse changes slider")
		slider.grab_focus()
		old = slider.value
		_key(KEY_RIGHT)
		_check(slider.value > old, "Keyboard changes slider")
		old = slider.value
		_send(KEY_LEFT, JOY_BUTTON_DPAD_LEFT, true)
		_check(slider.value < old, "Joypad changes slider")
	for checkbox: CheckBox in overlay.find_children("*", "CheckBox", true, false):
		var old := checkbox.button_pressed
		_click(checkbox.get_global_rect().get_center())
		_check(checkbox.button_pressed != old, "Mouse toggles " + checkbox.text)
		checkbox.grab_focus()
		_key(KEY_ENTER)
		_check(checkbox.button_pressed == old, "Keyboard toggles " + checkbox.text)
		_send(KEY_ENTER, JOY_BUTTON_A, true)
		_check(checkbox.button_pressed != old, "Joypad toggles " + checkbox.text)
	for option: OptionButton in overlay.find_children("*", "OptionButton", true, false):
		var popup := option.get_popup()
		for joypad in [false, true]:
			var device := "Joypad" if joypad else "Keyboard"
			option.select(0)
			option.grab_focus()
			await process_frame
			_send(KEY_ENTER, JOY_BUTTON_A, joypad)
			await process_frame
			var opened := popup.visible
			_send(KEY_DOWN, JOY_BUTTON_DPAD_DOWN, joypad)
			var focused := popup.get_focused_item()
			await process_frame
			_send(KEY_ENTER, JOY_BUTTON_A, joypad)
			await process_frame
			_check(opened and focused == 1 and option.selected == 1 and not popup.visible,
				"%s selects %s (opened=%s, focused=%d, selected=%d, still open=%s)" %
				[device, option.text, opened, focused, option.selected, popup.visible])
			if popup.visible:
				popup.hide()
			await process_frame
		_click(option.get_global_rect().get_center())
		await process_frame
		var opened := popup.visible
		var panel := popup.get_theme_stylebox("panel")
		var first_row := Vector2(panel.get_margin(SIDE_LEFT) + 10, panel.get_margin(SIDE_TOP) + 12)
		_click(Vector2(popup.position) + first_row * popup.content_scale_factor)
		await process_frame
		_check(opened and option.selected == 0 and not popup.visible,
			"Mouse selects %s (opened=%s, selected=%d, still open=%s)" %
			[option.text, opened, option.selected, popup.visible])
		if popup.visible:
			popup.hide()
		await process_frame


func _click(point: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.position = root.get_final_transform() * point
	click.global_position = click.position
	click.button_index = MOUSE_BUTTON_LEFT
	_parse(click)


func _send(key: Key, button: JoyButton, joypad: bool) -> void:
	if joypad:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		_parse(event)
	else:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		_parse(event)


func _parse(event: InputEvent) -> void:
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(ok: bool, message: String) -> bool:
	_failures += int(not ok)
	return super._check(ok, message)
