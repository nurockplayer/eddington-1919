extends SceneTree

const TEST := "res://v3/journal/tests/test_journal_save_paths.gd"
const CAPTURE := "res://v3/journal/capture.gd"
const READING := 1.73125
const LEGACY_PROGRESS := "user://settings_progress.cfg"
const EPIC_PROGRESS := "user://epic_v3_progress.cfg"
const PLAYER_SAVE := "[expedition]\n\nunlocked_act=3\ndeflection_arcsec=1.80\n"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	match args[0] if not args.is_empty() else "":
		"seed":
			if not OS.get_user_data_dir().begins_with(OS.get_environment("HOME") + "/"):
				printerr("FAIL: user:// is outside the isolated HOME")
				quit(1)
				return
			for path in [LEGACY_PROGRESS, EPIC_PROGRESS]:
				var file := FileAccess.open(path, FileAccess.WRITE)
				file.store_string(PLAYER_SAVE)
			quit()
			return
		"verify":
			_check(FileAccess.get_file_as_bytes(LEGACY_PROGRESS) == PLAYER_SAVE.to_utf8_buffer(),
				"Capture leaves the pre-existing player save byte-identical")
			_check(FileAccess.get_file_as_bytes(EPIC_PROGRESS) == PLAYER_SAVE.to_utf8_buffer(),
				"Capture leaves the pre-existing epic save byte-identical")
			quit(int(_failures > 0))
			return
		"record":
			if current_scene == null:
				await scene_changed
			current_scene.set_reduced_motion(true)
			current_scene.state.unlock_act(3)
			current_scene.record_deflection(READING)
			_check(FileAccess.file_exists(EPIC_PROGRESS), "The epic director writes its shipped progress file")
			quit(int(_failures > 0))
			return
		"read":
			if current_scene == null:
				await scene_changed
			var journal := current_scene.get_node("ExpeditionJournal")
			journal.reduced_motion = true
			journal.open_journal()
			for page in range(3):
				journal.turn_next()
			_check(journal.spread_index == 3 and journal.get_node("View/World/PaperRight/Ink").note() == "1.73125″",
				"The default journal launcher shows the epic director's reading on Act IV")
			quit(int(_failures > 0))
			return

	var scratch_marker := FileAccess.create_temp(FileAccess.WRITE, "edd-journal-paths", "tmp")
	var scratch := scratch_marker.get_path_absolute().get_basename()
	DirAccess.make_dir_recursive_absolute(scratch)
	var godot := [OS.get_executable_path(), "--headless", "--path", "."]
	for settings: String in ["", "user://epic_v3.cfg"]:
		if not _child(scratch, godot + ["--script", TEST, "--", "seed"], "Seed the isolated player saves"):
			break
		_child(scratch, godot + ["--script", CAPTURE, "--quit-after", "5", "--", scratch],
			"Capture stages its reading with EDD_SETTINGS_PATH=%s" % settings, settings, "CAPTURE draw expected")
		_child(scratch, godot + ["--script", TEST, "--", "verify"], "Player saves survive capture unchanged")
	var defaults := scratch.path_join("defaults")
	DirAccess.make_dir_absolute(defaults)
	_child(defaults, ["v3/director/play_epic_v3.sh", "--headless", "--script", TEST, "--", "record"],
		"Write a reading through the epic launcher")
	_child(defaults, ["v3/journal/play_journal.sh", "--headless", "--script", TEST, "--", "read"],
		"Read the epic director's reading through the journal launcher")
	OS.execute("/bin/rm", ["-rf", scratch])
	print("Journal save paths: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(int(_failures > 0))


func _child(scratch: String, command: Array, description: String, settings := "", expected := "") -> bool:
	# Godot resolves user:// via HOME on macOS and XDG_DATA_HOME on Linux.
	var args := ["-u", "EDD_SETTINGS_PATH", "HOME=" + scratch, "XDG_DATA_HOME=" + scratch,
		"TMPDIR=" + scratch, "EDD_CAPTURE_DIR=" + scratch, "EDD_TEST_DEADLINE=15", "EDD_LOCALE=en"]
	if not settings.is_empty():
		args.append("EDD_SETTINGS_PATH=" + settings)
	var output := []
	var result := OS.execute("/usr/bin/env", args + command, output, true)
	var passed := result == 0 and (expected.is_empty() or String(output[0]).contains(expected))
	_check(passed, description)
	if not passed:
		printerr(output[0])
	return passed


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)
