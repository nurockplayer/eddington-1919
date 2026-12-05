extends SceneTree

const HUB := "res://v3/masterpiece_hub.tscn"
const ACTS := [
	["act1_dome.tscn", "enclosed_box_demo.tscn", "tribunal_desk.tscn"],
	["voyage_cabin.tscn", "madeira_table.tscn"],
	["act3.tscn", "principe_play.tscn"],
	["darkroom_room.tscn", "sobral_table.tscn", "october_court.tscn"],
	["burlington_hall.tscn"],
]
const LOCALES := ["zh_TW", "en", "ja", "zh_CN"]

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
	hub.storage_dir = storage
	hub.fade_seconds = 0.0
	hub.card_seconds = 0.0
	root.add_child(hub)
	_check(hub.current_act == -1 and root.get_camera_3d().name == "ObservatoryCamera",
		"starts in the 3D cosmos")

	for index in ACTS.size():
		_key(KEY_F1 + index)
		await _settle()
		_check(hub.current_act == index, "showcase jumps to act %d" % (index + 1))
		_check_scene(hub.active_scene, ACTS[index][0])
	_key(KEY_F6)
	await _settle()
	_check(hub.current_act == -1 and root.get_camera_3d().name == "ObservatoryCamera",
		"F6 returns to the cosmos")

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
	_key(KEY_J)
	_check(not journal.is_open, "J closes the journal")

	hub.set_reduced_motion(true)
	hub.get_node("%Begin").pressed.emit()
	await _settle()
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
				"burlington_hall.tscn":
					for step in 3:
						hub.advance()
					_check(hub.active_scene.epilogue_complete, "both slides lead into the epilogue")
			hub.advance()
			await _settle()
	_check(hub.current_act == -1, "full itinerary returns to the title")
	_check(hub._tracker.is_unlocked("after_the_clouds"), "all five completed acts earn the final medal")
	hub.queue_free()
	await process_frame
	for filename in DirAccess.get_files_at(storage):
		DirAccess.remove_absolute(storage.path_join(filename))
	DirAccess.remove_absolute(storage)
	_finish()


func _settle() -> void:
	for frame in 12:
		await process_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)


func _check_scene(scene: Node, expected: String) -> void:
	_check(scene != null and scene.scene_file_path.get_file() == expected, expected)


func _check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		printerr("FAIL: ", label)


func _finish() -> void:
	_check(_log.count() == 0, "%d engine errors" % _log.count())
	print("Masterpiece assembly: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
