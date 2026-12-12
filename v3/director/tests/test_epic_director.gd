extends SceneTree

const TITLE := "res://v3/director/scenes/title_cosmos.tscn"
const FIXTURE := "res://v3/director/tests/act_fixture.tscn"
const IDS := ["act1_cambridge", "act2_voyage", "act3_principe", "act4_darkroom", "act5_london"]
const LOCALES := ["en", "ja", "zh_TW", "ko"]
const SUBTITLES := {
	"en": "A General Relativity Expedition",
	"ja": "一般相対性理論の遠征",
	"zh_TW": "廣義相對論遠征",
	"ko": "일반 상대성 이론 원정",
}
const ACT4_CARDS := {
	"en": "CAMBRIDGE DARKROOM · AUGUST 1919",
	"ja": "ケンブリッジの暗室 · 1919年8月",
	"zh_TW": "劍橋暗房 · 1919年8月",
	"ko": "케임브리지 암실 · 1919년 8월",
}

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_expect(ResourceLoader.exists(TITLE, "PackedScene"), "the standalone epic title loads")
	if _failed:
		_finish()
		return

	var save_path := "user://epic_director_test_%d.cfg" % OS.get_process_id()
	var progress_path := save_path.get_basename() + "_progress.cfg"
	var director: Node = load(TITLE).instantiate()
	director.save_path = save_path
	director.fade_seconds = 0.01
	director.card_seconds = 0.02
	root.add_child(director)

	var second_view := SubViewport.new()
	second_view.own_world_3d = true
	root.add_child(second_view)
	var second_window: Node = load(TITLE).instantiate()
	second_window.save_path = save_path
	second_view.add_child(second_window)

	var ids: Array = []
	for act: Dictionary in director.acts:
		ids.append(act.id)
		_expect(act.scene.begins_with("res://v3/acts/" + act.id + "/") and act.scene.ends_with(".tscn"),
			"scene path belongs to " + act.id)
		_expect(not act.coordinates.is_empty(), "coordinates for " + act.id)
		for locale: String in LOCALES:
			_expect(not act.cards[locale].is_empty(), "%s interlude for %s" % [locale, act.id])
			if act.id == "act4_darkroom":
				_expect(act.cards[locale] == ACT4_CARDS[locale], "Act 4 card names August 1919 in " + locale)
	_expect(ids == IDS, "five acts ordered by the manifest")

	var labels: Array[String] = []
	for locale: String in LOCALES:
		director.set_locale(locale)
		labels.append(director.get_node("%Begin").text)
		_expect(director.state.locale == locale and TranslationServer.get_locale() == locale,
			"locale applied to title and act translations: " + locale)
	_expect(labels == ["Begin Expedition", "遠征を始める", "開始遠征", "원정 시작"], "four localized title actions")
	await _check_title_menu(director)

	var camera: Camera3D = director.get_node("%ObservatoryCamera")
	var initial := camera.transform
	await process_frame
	await process_frame
	_expect(camera.transform != initial, "the observatory camera drifts")
	director.set_reduced_motion(true)
	var still := camera.transform
	await process_frame
	await process_frame
	_expect(camera.transform == still, "reduced motion freezes the observatory")

	await director.enter_act(4)
	_expect(director.current_act == -1, "a fresh expedition cannot select a locked act")

	# Substitute one real scene and one absent path regardless of which lanes are merged.
	director.acts[0].scene = FIXTURE
	for index: int in range(1, IDS.size()):
		director.acts[index].scene = "res://v3/director/tests/absent_act.tscn"
	director.get_node("%Begin").pressed.emit()
	_expect(director.phase == director.Phase.INTERLUDE, "begin enters the interlude")
	_expect(camera.transform == still and not director._card.visible,
		"reduced motion leaves by the existing fade without moving the camera")
	while director.phase == director.Phase.INTERLUDE:
		await process_frame
	_expect(director.phase == director.Phase.ACT and director.active_scene.name == &"ActFixture",
		"the director mounts the available scene")
	_expect(root.gui_get_focus_owner() == director._act_actions, "the act footer receives initial keyboard focus")
	_press_tab()
	_expect(root.gui_get_focus_owner() == director._act_title, "Tab reaches Return to Title")
	_press_tab()
	_expect(root.gui_get_focus_owner() == director._act_next, "Tab reaches Continue")
	_press_tab(true)
	_expect(root.gui_get_focus_owner() == director._act_title, "Shift+Tab returns to Return to Title")

	for index: int in range(1, IDS.size()):
		await director.advance()
		_expect(director.current_act == index and director.phase == director.Phase.PREVIEW,
			"act %d advances to its preview when absent" % (index + 1))
		_expect(director.active_scene == null and director.get_node("%PreviewCard").visible,
			"act %d shows the preview card in place of a scene" % (index + 1))
	_expect(director.state.unlocked_act == 4, "advancing unlocks all five acts")
	await director.advance()
	_expect(director.phase == director.Phase.TITLE and director.current_act == -1,
		"the final act fades back to the title")

	director.acts[3].scene = FIXTURE
	await director.enter_act(3)
	_expect(director.phase == director.Phase.ACT and director.current_act == 3, "Act IV loads its comparison scene")
	var optics := director.active_scene.get_node("BenchMount/Bench/Rig/Camera3D/OpticalComparison") as Node
	optics.emit_signal("comparison_measured", 0, 10, 1.61)
	await director.show_title()
	_expect(director.phase == director.Phase.TITLE, "the director returns to title after the Act IV reading")
	director.set_reduced_motion(false)

	var saved_progress := FileAccess.get_file_as_string(progress_path) if FileAccess.file_exists(progress_path) else ""
	second_window.set_reduced_motion(true)
	_expect(not saved_progress.is_empty() and FileAccess.get_file_as_string(progress_path) == saved_progress,
		"a preference update leaves the separate progress file untouched")
	var prefs := ConfigFile.new()
	_expect(prefs.load(save_path) == OK and not prefs.has_section("expedition"),
		"preferences contain no active expedition data")
	second_view.free()
	var reopened: Node = load(TITLE).instantiate()
	reopened.save_path = save_path
	director.free()
	root.add_child(reopened)
	_expect(reopened.state.locale == "ko", "locale survives reload")
	_expect(reopened.state.reduced_motion, "reduced motion survives reload")
	var reading: Variant = reopened.state.deflection_arcsec
	_expect(reading is float and is_equal_approx(reading, 1.61), "reading survives return to title and reload")
	_expect(reopened.state.unlocked_act == 4, "another window's preference toggle preserves unlocked acts")
	reopened.free()
	DirAccess.remove_absolute(save_path)
	if FileAccess.file_exists(progress_path):
		DirAccess.remove_absolute(progress_path)
	_finish()


func _check_title_menu(director: Node) -> void:
	director._menu.queue_sort()
	await process_frame
	var options: VBoxContainer = director._options
	var expedition_actions := (director._begin as Button).get_parent() as HBoxContainer
	var option_rows: Array[Control] = [
		expedition_actions, director._select, director._language.get_parent(), director._motion,
	]
	_expect(options.get_children() == option_rows,
		"the title has exactly the four main menu lines")
	_expect(expedition_actions != null and expedition_actions.get_children() == [director._begin, director._continue],
		"the first line holds the separate expedition actions")
	var heading := director._menu.get_child(0) as VBoxContainer
	_expect(heading != null and heading.get_child_count() == 3,
		"the title, year and subtitle form a three-level heading")
	_expect(director._menu.get_children() == [heading, options, director._picker],
		"there is no showcase hint line")
	for row: Control in option_rows:
		_expect(row.is_visible_in_tree() and _has_focusable_control(row),
			"each main menu line is visible and focusable")
	_expect(director._begin.is_visible_in_tree() and director._begin.focus_mode == Control.FOCUS_ALL,
		"Begin Expedition is visible and focusable")
	_expect(director._continue.is_visible_in_tree() and director._continue.focus_mode == Control.FOCUS_ALL,
		"Continue is visible and focusable")
	var heading_labels: Array[Label] = [director._heading, director._year, director._subtitle]
	for index in heading_labels.size():
		_expect(heading_labels[index].is_visible_in_tree(), "title heading line is visible: " + heading_labels[index].text)
		if index > 0:
			_expect(heading_labels[index].get_global_rect().position.y > heading_labels[index - 1].get_global_rect().position.y,
				"title heading lines appear top to bottom")
	for label: Label in heading_labels:
		_expect(label.get_global_rect().end.y <= option_rows[0].get_global_rect().position.y,
			"title heading line sits above the first menu option: " + label.text)
	_expect(_visible_content_controls(director._heading.get_parent(), false).size() == 3,
		"the title heading holds exactly three content controls, hidden or not")
	_expect(director._heading.text != "" and director._year.text == "1919" and director._subtitle.text != "",
		"the title, year and subtitle are present")
	var expected_content: Array[Control] = [
		director._heading, director._year, director._subtitle,
		director._begin, director._continue, director._select, director._language, director._motion,
	]
	expected_content.append_array(director._language_buttons)
	var visible_content := _visible_content_controls(director._menu)
	_expect(visible_content.size() == expected_content.size() and expected_content.all(visible_content.has),
		"the title menu contains exactly the expected visible content controls")
	var tab_hint := TabContainer.new()
	var tab_page := Control.new()
	tab_hint.add_child(tab_page)
	tab_hint.set_tab_title(0, "Hint")
	director._menu.add_child(tab_hint)
	_expect(_visible_content_controls(director._menu).has(tab_hint),
		"visible tab titles count as title menu content")
	director._menu.remove_child(tab_hint)
	tab_hint.free()
	var text_scale := GameSettings.text_scale
	GameSettings.text_scale = 1.2
	GameSettings.refresh_fonts(self)
	for locale in LOCALES:
		director.set_locale(locale)
		await process_frame
		_expect(director._year.text == "1919" and director._subtitle.text == SUBTITLES[locale],
			"only the year line names 1919 in " + locale)
		var title_font: Font = director._heading.get_theme_font("font")
		for label: Control in [director._begin, director._continue, director._select, director._language, director._motion] + director._language_buttons:
			_expect(label.get_theme_font("font") == title_font,
				"title menu text uses the heading serif in " + locale + ": " + label.text)
		var previous: Control
		for row: Control in options.get_children():
			if previous:
				var pitch := row.get_global_rect().get_center().y - previous.get_global_rect().get_center().y
				_expect(is_equal_approx(pitch, 56.0), "equal 56 px title menu pitch in " + locale)
			_expect(root.get_visible_rect().encloses(row.get_global_rect()),
				"the whole menu line fits at text scale 1.2 in " + locale)
			previous = row
	_expect(director._begin.get_theme_font_size("font_size") == GameSettings.fs(30),
		"the title menu uses the accessibility text scale")
	GameSettings.text_scale = text_scale
	GameSettings.refresh_fonts(self)
	director._select.pressed.emit()
	_expect(director._picker.visible and director._act_buttons.size() == 5
		and not director._act_buttons[0].disabled and director._act_buttons[4].disabled,
		"Select Act opens the five-act picker with unlocks applied")
	director._back.pressed.emit()
	_expect(options.visible and not director._picker.visible, "Back restores the title menu")
	director._language_buttons[0].pressed.emit()
	_expect(director.state.locale == "en", "the Language row switches locale")
	director._language_buttons[3].pressed.emit()
	director._motion.pressed.emit()
	_expect(director.state.reduced_motion, "the fourth menu line toggles Reduced Motion")
	var camera: Camera3D = director.get_node("%ObservatoryCamera")
	var still := camera.transform
	for key in [KEY_1, KEY_2, KEY_3, KEY_4]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		root.push_input(event)
	await process_frame
	_expect(camera.transform == still and root.get_camera_3d() == camera,
		"showcase camera keys leave the title camera unchanged")
	director._motion.pressed.emit()


func _visible_content_controls(node: Node, visible_only := true) -> Array[Control]:
	var controls: Array[Control] = []
	var container_draws_tabs := false
	if node is TabContainer and node.tabs_visible:
		for index in node.get_tab_count():
			if not node.is_tab_hidden(index) and node.get_tab_title(index) != "":
				container_draws_tabs = true
				break
	if node is Control and (not node is Container or container_draws_tabs) and (node.is_visible_in_tree() or not visible_only):
		controls.append(node)
	for child: Node in node.get_children():
		controls.append_array(_visible_content_controls(child, visible_only))
	return controls


func _has_focusable_control(node: Node) -> bool:
	if node is Control and node.focus_mode != Control.FOCUS_NONE:
		return true
	for child: Node in node.get_children():
		if _has_focusable_control(child):
			return true
	return false


func _press_tab(backwards := false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_TAB
	event.shift_pressed = backwards
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + description)


func _finish() -> void:
	print("Epic director: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)
