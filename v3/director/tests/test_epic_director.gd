extends SceneTree

const TITLE := "res://v3/director/scenes/title_cosmos.tscn"
const FIXTURE := "res://v3/director/tests/act_fixture.tscn"
const IDS := ["act1_cambridge", "act2_voyage", "act3_principe", "act4_darkroom", "act5_london"]
const LOCALES := ["en", "ja", "zh_TW", "ko"]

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
	_expect(ids == IDS, "five acts ordered by the manifest")

	var labels: Array[String] = []
	for locale: String in LOCALES:
		director.set_locale(locale)
		labels.append(director.get_node("%Begin").text)
		_expect(director.state.locale == locale and TranslationServer.get_locale() == locale,
			"locale applied to title and act translations: " + locale)
	_expect(labels == ["Begin Expedition", "遠征を始める", "開始遠征", "원정 시작"], "four localized title actions")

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
	director.enter_act(0)
	_expect(director.phase == director.Phase.INTERLUDE, "begin enters the interlude")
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

	director.acts[2].scene = "res://v3/acts/act3_principe/act3.tscn"
	await director.enter_act(2)
	var eclipse: Node = director.active_scene
	var max_fps := Engine.max_fps
	Engine.max_fps = 60
	eclipse.seek(eclipse.c3 - 0.01)
	Engine.time_scale = 120.0
	await create_timer(2.0).timeout
	Engine.time_scale = 1.0
	director.fade_seconds = 0.42
	var outgoing_camera := root.get_camera_3d()
	director._act_next.pressed.emit()
	await process_frame
	var first_alpha: float = director._veil.color.a
	_expect(director.active_scene == eclipse and outgoing_camera != null
		and root.get_camera_3d() == outgoing_camera and first_alpha < 1.0,
		"Act III's first outgoing frame keeps the eclipse camera visible through the veil")
	await process_frame
	_expect(director._veil.color.a > first_alpha and director._veil.color.a < 1.0,
		"Act III's outgoing fade darkens progressively")
	while director.phase == director.Phase.INTERLUDE:
		await process_frame
	_expect(director.current_act == 3, "Act III Continue reaches the Act IV interlude")
	director.fade_seconds = 0.01
	Engine.max_fps = max_fps
	await director.show_title()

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
