extends SceneTree

const HUB := "res://v3/masterpiece_hub.tscn"
const SaveState := preload("res://v3/director/scripts/save_state.gd")
const ACTS := [
	["act1_dome.tscn", "enclosed_box_demo.tscn", "tribunal_desk.tscn"],
	["voyage_cabin.tscn", "madeira_table.tscn"],
	["act3.tscn", "principe_play.tscn"],
	["darkroom_room.tscn", "sobral_table.tscn", "october_court.tscn"],
	["burlington_hall.tscn"],
]
const LOCALES := ["zh_TW", "en", "ja", "zh_CN"]
const SHOWCASES := [
	["act1_hogwarts_a/act1_hogwarts_showcase.tscn", "act1_hogwarts_b/act1_hogwarts_b_showcase.tscn"],
	["act2_storm_a/act2_storm_showcase.tscn", "act2_storm_b/act2_storm_b_showcase.tscn"],
	["act3_eclipse_a/act3_eclipse_showcase.tscn", "act3_eclipse_b/act3_eclipse_b_showcase.tscn"],
	["act4_darkroom_a/act4_darkroom_showcase.tscn", "act4_darkroom_b/act4_darkroom_b_showcase.tscn"],
	["act5_london_a/act5_london_showcase.tscn", "act5_london_b/act5_london_b_showcase.tscn"],
	["title_cosmos_a/title_cosmos_showcase.tscn", "title_cosmos_b/title_cosmos_b_showcase.tscn"],
	["tactile_workbench/tactile_workbench_showcase.tscn"],
	["sobral_brazil_a/camp.tscn"],
	["epilogue_museum/epilogue_museum_showcase.tscn"],
	["cinema_trailer/cinema_trailer_showcase.tscn"],
]

class ErrorLog extends Logger:
	var errors := 0
	var mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			mutex.lock()
			errors += 1
			mutex.unlock()

	func count() -> int:
		mutex.lock()
		var total := errors
		mutex.unlock()
		return total

class InterleavedSave extends SaveState:
	var before_commit: Callable

	func _save_config(config: ConfigFile, path: String) -> void:
		if before_commit.is_valid():
			before_commit.call()
		super._save_config(config, path)

var checks := 0
var failures := 0
var _log := ErrorLog.new()


func _initialize() -> void:
	OS.add_logger(_log)
	create_timer(30.0).timeout.connect(func() -> void:
		_check(false, "assembly smoke timed out")
		_finish())
	_run.call_deferred()


func _run() -> void:
	var scene := load(HUB) as PackedScene
	_check(scene != null, "masterpiece entry point loads")
	if scene == null:
		_finish()
		return
	var hub = scene.instantiate()
	var storage := "user://masterpiece-smoke-%d" % OS.get_process_id()
	DirAccess.make_dir_absolute(storage)
	var save_path := storage.path_join("concurrent.cfg")
	var reader := InterleavedSave.new(save_path)
	var unlocker := SaveState.new(save_path)
	reader.before_commit = unlocker.unlock_act.bind(4)
	reader.record_deflection(1.61)
	var reopened := SaveState.new(save_path)
	_check(reopened.unlocked_act == 4 and reopened.deflection_arcsec == 1.61,
		"concurrent unlocking and measuring both survive reopening")
	hub.storage_dir = storage
	hub.fade_seconds = 0.0
	hub.card_seconds = 0.0
	root.add_child(hub)
	_check(hub.current_act == -1 and hub.active_scene.armillary != null,
		"starts in the 3D armillary title")
	_check_showcase(hub.active_scene, SHOWCASES[5][0])

	for index in range(KEY_F8 - KEY_F1 + 1):
		_key(KEY_F1 + index)
		await _settle(hub)
		_check(hub.current_act == (index if index < ACTS.size() else -1),
			"F%d jumps to its showcase" % (index + 1))
		_check_showcase(hub.active_scene, SHOWCASES[index][0])
		if SHOWCASES[index].size() == 2:
			_key(KEY_TAB)
			await _settle(hub)
			_check_showcase(hub.active_scene, SHOWCASES[index][1])
		_key(KEY_TAB)
		await _settle(hub)
		_check_showcase(hub.active_scene, SHOWCASES[index][0])
	_key(KEY_F6)
	await _settle(hub)
	_check_showcase(hub.active_scene, SHOWCASES[5][0])
	_check(hub.state.unlocked_act == 0, "showcase jumps leave expedition progress unchanged")

	var journal: Node = hub.get_node("Journal")
	var settings: Node = hub.get_node("PhysicalOverlays/Settings/World/Case")
	var drawer: Node = hub.get_node("PhysicalOverlays/Medals/World/Drawer")
	_check_scene(journal, "expedition_journal.tscn")
	_check_scene(settings, "settings_case.tscn")
	_check_scene(drawer, "medal_drawer.tscn")
	_key(KEY_J)
	_check(journal.is_open and not settings.is_case_open(), "J opens the journal")
	_key(KEY_ESCAPE)
	_check(settings.is_case_open() and not journal.is_open, "Esc replaces the journal with settings")
	_key(KEY_M)
	_check(drawer.get_parent().get_parent().visible and not settings.is_case_open(),
		"M replaces settings with the medal drawer")
	_key(KEY_J)
	_check(journal.is_open and not drawer.get_parent().get_parent().visible,
		"J replaces the drawer with the journal")

	for offset in LOCALES.size():
		_key(KEY_L)
		var expected: String = LOCALES[posmod(offset + 2, LOCALES.size())]
		_check(hub.bus.context.locale == expected and TranslationServer.get_locale() == expected,
			"L applies %s to the running session" % expected)
		var title: Label = hub.active_scene.title
		var font := title.get_theme_font("font")
		var missing := ""
		for glyph in " ".join(hub.active_scene.COPY[hub.active_scene.locale_index]):
			if not font.has_char(glyph.unicode_at(0)):
				missing += glyph
		_check(LOCALES[hub.active_scene.locale_index] == expected and missing.is_empty(),
			"the title uses %s with glyphs for all its copy (%s)" % [expected, missing])
		await _settle(hub)
	_key(KEY_J)
	_check(not journal.is_open, "J closes the journal")

	hub.set_reduced_motion(true)
	hub.active_scene.action_buttons[0].pressed.emit()
	await _settle(hub)
	for index in ACTS.size():
		for filename: String in ACTS[index]:
			_check_scene(hub.active_scene, filename)
			_check(root.get_camera_3d() != null, "%s has a camera" % filename)
			match filename:
				"act1_dome.tscn":
					_check(hub.active_scene.get_node("Desk/OrrerySlot").get_child_count() == 1,
						"dome uses the imported orrery")
					_key(KEY_R)
					_check(root.get_camera_3d().name == "ArmLength", "R frames the orrery")
					_key(KEY_RIGHT)
				"act3.tscn":
					_check(hub.active_scene.has_node("Stage/Tube/PrincipeRig"), "sky has the coelostat")
				"principe_play.tscn":
					var clock = hub.active_scene.get_node("EclipseCaptureController")
					_key(KEY_ENTER)
					clock.advance(302.0)
					_check(clock.completed and hub._tracker.is_unlocked("stillness_at_c2"),
						"302 seconds complete the eclipse and earn its medal")
				"darkroom_room.tscn":
					var bench: Node = hub.active_scene.get_node("BenchMount/Bench")
					_check(hub.bus.context.zero_reading_route and not bench.get_node("Principe").visible,
						"a blank eclipse leaves no Príncipe plate on the bench")
					var optics := bench.get_node("Rig/Camera3D/OpticalComparison")
					optics.emit_signal("comparison_measured", 0, 10, 1.61)
					_check(hub.state.deflection_arcsec == null, "the blank route saves no reading")
				"burlington_hall.tscn":
					_check(not hub.active_scene.insert_slide(0), "London cannot project an unmeasured Príncipe plate")
					for step in 2:
						hub.advance()
					_check(hub.active_scene.epilogue_complete, "Sobral alone leads into the epilogue")
			hub.advance()
			await _settle(hub)
	_check(hub.current_act == -1, "full itinerary returns to the title")
	_check(hub._tracker.is_unlocked("after_the_clouds"), "all five completed acts earn the final medal")

	hub.active_scene.action_buttons[1].pressed.emit()
	_check(hub._picker.visible and not hub._act_buttons[2].disabled,
		"the title picker exposes unlocked acts after the expedition")
	hub._act_buttons[2].pressed.emit()
	await _settle(hub)
	await hub.advance()
	var clock: Node = hub.active_scene.get_node("EclipseCaptureController")
	clock.begin_totality()
	clock.advance(240.0)
	clock.insert_plate()
	clock.open_slide()
	clock.advance(28.0)
	clock.start_exposure()
	clock.advance(16.0)
	clock.stop_exposure()
	clock.advance(18.0)
	_check(hub.bus.context.exposed_plates.size() == 1 and hub.bus.context.exposed_plates[0].measurable,
		"opening the shutter late yields a measurable player plate")
	await hub.advance()
	var bench: Node = hub.active_scene.get_node("BenchMount/Bench")
	_check(bench.get_node("Principe").visible and bench.get_node("PlateEnvelope/Lettering").text.ends_with("01"),
		"Darkroom mounts the recorded plate")
	bench.get_node("Rig/Camera3D/OpticalComparison").emit_signal("comparison_measured", 0, 10, 1.72)
	_check(hub.state.deflection_arcsec == 1.72, "a measurable plate's reading is saved")
	await hub.enter_act(4)
	_check(hub.active_scene.get_node("Slides/Principe/Stamp").text.ends_with("1.72″"),
		"London labels the projected slide with the player's reading")
	for step in 3:
		hub.advance()
	_check(hub.active_scene.epilogue_complete, "both slides lead into the epilogue")

	_key(KEY_F9)
	await _settle(hub)
	_check_showcase(hub.active_scene, SHOWCASES[8][0])
	_key(KEY_TAB)
	await _settle(hub)
	_check_showcase(hub.active_scene, SHOWCASES[8][0])
	_key(KEY_ESCAPE)
	_check(settings.is_case_open(), "Esc opens settings while hosting the museum")
	_key(KEY_L)
	_check(hub.active_scene.get(&"locale") == hub.state.locale, "L changes the museum plaques")
	_key(KEY_F10)
	await _settle(hub)
	_check_showcase(hub.active_scene, SHOWCASES[9][0])
	_check(not settings.is_case_open(), "F10 closes settings and mounts the trailer")
	_check(hub.active_scene.get(&"_locale") == LOCALES.find(hub.state.locale),
		"the trailer opens in the hub locale")
	_key(KEY_L)
	_check(hub.active_scene.get(&"_locale") == LOCALES.find(hub.state.locale),
		"L changes the trailer intertitles")
	_key(KEY_TAB)
	await _settle(hub)
	_check_showcase(hub.active_scene, SHOWCASES[9][0])
	_key(KEY_F6)
	await _settle(hub)
	_check_showcase(hub.active_scene, SHOWCASES[5][0])

	hub.queue_free()
	await process_frame
	hub = scene.instantiate()
	hub.storage_dir = storage
	hub.fade_seconds = 0.0
	hub.card_seconds = 0.0
	root.add_child(hub)
	hub.active_scene.action_buttons[1].pressed.emit()
	_check(not hub._act_buttons[4].disabled, "the reopened title picker offers Act V")
	hub._act_buttons[4].pressed.emit()
	await _settle(hub)
	_check_scene(hub.active_scene, "burlington_hall.tscn")
	_check(hub.active_scene.insert_slide(0) and hub.active_scene.get_node("Slides/Principe/Stamp").text == "Príncipe · 1.72″",
		"London projects the saved Príncipe reading after reopening")
	hub.queue_free()
	await process_frame
	for filename in DirAccess.get_files_at(storage):
		DirAccess.remove_absolute(storage.path_join(filename))
	DirAccess.remove_absolute(storage)
	_finish()


func _settle(hub: Node) -> void:
	await process_frame
	while hub.phase == hub.Phase.INTERLUDE:
		await process_frame
	await process_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)


func _check_scene(scene: Node, expected: String) -> void:
	_check(scene != null and scene.scene_file_path.get_file() == expected, expected)


func _check_showcase(scene: Node, expected: String) -> void:
	_check(scene != null and scene.scene_file_path == "res://v3/showcases/" + expected, expected)
	_check(scene != null and scene.is_ancestor_of(root.get_camera_3d()), expected + " owns the active camera")


func _check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		printerr("FAIL: ", label)


func _finish() -> void:
	_check(_log.count() == 0, "%d engine errors" % _log.count())
	print("Masterpiece assembly: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
