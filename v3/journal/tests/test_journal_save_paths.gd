extends SceneTree

const TEST := "res://v3/journal/tests/test_journal_save_paths.gd"
const CAPTURE := "res://v3/journal/capture.gd"
const READING := 1.73125
const DEFAULT_PROGRESS := "user://settings_progress.cfg"
const EPIC_PROGRESS := "user://epic_v3_progress.cfg"
const PLAYER_SAVE := "[expedition]\n\nunlocked_act=3\ndeflection_arcsec=1.80\n"
const SCRATCH_PREFIX := "edd-journal-paths"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var marker := args[1] if args.size() > 1 else ""
		var scratch_real := _real_path(marker.get_basename())
		var user_real := _real_path(OS.get_user_data_dir())
		if not marker.get_file().begins_with(SCRATCH_PREFIX) or not FileAccess.file_exists(marker) \
				or scratch_real.is_empty() or not user_real.begins_with(scratch_real + "/"):
			printerr("FAIL: user:// is outside the scratch directory created by this test")
			quit(1)
			return
	match args[0] if not args.is_empty() else "":
		"seed":
			var outside_path := ""
			var symlink_path := ""
			if args.has("symlink"):
				outside_path = args[args.find("symlink") + 1]
			var paths := [DEFAULT_PROGRESS, EPIC_PROGRESS]
			if args.has("normal"):
				paths = [DEFAULT_PROGRESS]
			elif args.has("epic-only"):
				paths = [EPIC_PROGRESS]
			if args.has("symlink"):
				symlink_path = ProjectSettings.globalize_path(DEFAULT_PROGRESS)
				DirAccess.make_dir_recursive_absolute(symlink_path.get_base_dir())
				DirAccess.open(symlink_path.get_base_dir()).create_link(outside_path, symlink_path)
			for path in paths:
				if DirAccess.open("user://").is_link(path.trim_prefix("user://")):
					printerr("Refusing to seed symlinked save file: " + path)
					if args.has("symlink"):
						DirAccess.remove_absolute(symlink_path)
					quit(1)
					return
				var file := FileAccess.open(path, FileAccess.WRITE)
				file.store_string(PLAYER_SAVE)
			quit()
			return
		"verify":
			_check(FileAccess.get_file_as_bytes(DEFAULT_PROGRESS) == PLAYER_SAVE.to_utf8_buffer(),
				"Capture leaves the pre-existing player save byte-identical")
			_check(FileAccess.get_file_as_bytes(EPIC_PROGRESS) == PLAYER_SAVE.to_utf8_buffer(),
				"Capture leaves the pre-existing epic save byte-identical")
			quit(int(_failures > 0))
			return
		"load":
			if current_scene == null:
				change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
				await scene_changed
			_check(current_scene.state.unlocked_act == 3 and current_scene.state.deflection_arcsec == 1.8,
				"The director loads unlocks and the reading already saved at the normal-launch default")
			quit(int(_failures > 0))
			return
		"record":
			if current_scene == null:
				await scene_changed
			current_scene.set_reduced_motion(true)
			current_scene.state.unlock_act(3)
			current_scene.record_deflection(READING)
			var progress := ConfigFile.new()
			_check(progress.load(DEFAULT_PROGRESS) == OK
				and progress.get_value("expedition", "deflection_arcsec") == READING
				and progress.get_value("expedition", "unlocked_act") == 3
				and FileAccess.file_exists(EPIC_PROGRESS) == args.has("epic-only"),
				"The epic director writes the new reading to the shared default progress file only")
			if args.has("epic-only"):
				_check(FileAccess.get_file_as_bytes(EPIC_PROGRESS) == PLAYER_SAVE.to_utf8_buffer(),
					"Falling back leaves the old epic progress file byte-identical")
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
			var expected := "1.80″" if args.has("normal") else "1.73″"
			_check(journal.spread_index == 3 and journal.get_node("View/World/PaperRight/Ink").note() == expected,
				"The default journal launcher shows %s on Act IV" % expected)
			quit(int(_failures > 0))
			return

	var scratch_marker := FileAccess.create_temp(FileAccess.WRITE, SCRATCH_PREFIX, "tmp")
	var marker := scratch_marker.get_path_absolute()
	var scratch := marker.get_basename()
	DirAccess.make_dir_recursive_absolute(scratch)
	var godot := [OS.get_executable_path(), "--headless", "--path", "."]
	var outside_path := scratch + "_outside.cfg"
	var outside_file := FileAccess.open(outside_path, FileAccess.WRITE)
	outside_file.store_string("outside sentinel")
	outside_file.close()
	_child(scratch, godot + ["--script", TEST, "--", "seed", marker, "symlink", outside_path],
		"Seed refuses a symlinked save filename", "", "", 1)
	_check(FileAccess.get_file_as_string(outside_path) == "outside sentinel",
		"Seed mode leaves a symlink target outside scratch unchanged")
	for settings: String in ["", "user://epic_v3.cfg"]:
		if not _child(scratch, godot + ["--script", TEST, "--", "seed", marker], "Seed the isolated player saves"):
			break
		_child(scratch, godot + ["--script", CAPTURE, "--quit-after", "5", "--", scratch],
			"Capture stages its reading with EDD_SETTINGS_PATH=%s" % settings, settings, "CAPTURE draw expected")
		_child(scratch, godot + ["--script", TEST, "--", "verify", marker], "Player saves survive capture unchanged")
	var defaults := scratch.path_join("defaults")
	DirAccess.make_dir_absolute(defaults)
	var epic := ["v3/director/play_epic_v3.sh", "--headless", "--script", TEST, "--"]
	var journal := ["v3/journal/play_journal.sh", "--headless", "--script", TEST, "--"]
	_child(defaults, godot + ["--script", TEST, "--", "seed", marker, "normal"],
		"Seed only the normal-launch default progress file")
	_child(defaults, godot + ["--script", TEST, "--", "load", marker], "Normal launch resumes existing progress")
	_child(defaults, epic + ["load", marker], "Epic launcher resumes existing normal-launch progress")
	_child(defaults, journal + ["read", marker, "normal"], "Journal shows the pre-existing normal-launch reading")
	_child(defaults, epic + ["record", marker],
		"Write a reading through the epic launcher")
	_child(defaults, journal + ["read", marker],
		"Read the epic director's reading through the journal launcher")
	var fallback := scratch.path_join("fallback")
	DirAccess.make_dir_absolute(fallback)
	_child(fallback, godot + ["--script", TEST, "--", "seed", marker, "epic-only"],
		"Seed only the old epic launcher progress file")
	_child(fallback, epic + ["load", marker], "Epic launcher reads old epic progress when the default has none")
	_child(fallback, epic + ["record", marker, "epic-only"],
		"The next save after the fallback goes to the default path")
	OS.execute("/bin/rm", ["-rf", scratch])
	DirAccess.remove_absolute(outside_path)
	print("Journal save paths: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(int(_failures > 0))


func _child(scratch: String, command: Array, description: String, settings := "", expected := "", expected_exit := 0) -> bool:
	# Godot resolves user:// via HOME on macOS and XDG_DATA_HOME on Linux.
	var args := ["-u", "EDD_SETTINGS_PATH", "HOME=" + scratch, "XDG_DATA_HOME=" + scratch,
		"TMPDIR=" + scratch, "EDD_CAPTURE_DIR=" + scratch, "EDD_TEST_DEADLINE=15", "EDD_LOCALE=en"]
	if not settings.is_empty():
		args.append("EDD_SETTINGS_PATH=" + settings)
	var output := []
	var result := OS.execute("/usr/bin/env", args + command, output, true)
	var passed := result == expected_exit and (expected.is_empty() or String(output[0]).contains(expected))
	_check(passed, description)
	if not passed:
		printerr(output[0])
	return passed


func _real_path(path: String) -> String:
	# Follow symlinks through the deepest existing ancestor; the user-data dir may not exist yet.
	var tail := ""
	while not path.is_empty() and path != "/":
		var output := []
		if OS.execute("/usr/bin/env", ["realpath", path], output) == 0:
			return String(output[0]).strip_edges() + tail
		tail = "/" + path.get_file() + tail
		path = path.get_base_dir()
	return ""


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)
