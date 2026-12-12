extends RefCounted

const LOCALES := ["en", "ja", "zh_TW", "ko"]
const PROGRESS_VERSION := 1

var locale := L.current()
var reduced_motion := false
var deflection_arcsec: Variant = null
var plates: Dictionary = {}
var unlocked_act := 0
var last_act := -1
var journey_completed := false

var _preferences_path: String
var _progress_path: String
var _legacy_progress: ConfigFile


func _init(path: String, fallback_progress := "") -> void:
	_preferences_path = path
	_progress_path = path.get_basename() + "_progress.cfg"
	var preferences := _load_config(_preferences_path)
	if preferences != null:
		var saved_locale: String = preferences.get_value("ui", "language", "")
		if saved_locale in LOCALES:
			locale = saved_locale
		reduced_motion = preferences.get_value("ui", "reduced_motion", false)
		if preferences.has_section("expedition"):
			_legacy_progress = ConfigFile.new()
			for key in preferences.get_section_keys("expedition"):
				_legacy_progress.set_value("expedition", key, preferences.get_value("expedition", key))

	if _legacy_progress == null and not fallback_progress.is_empty() and not FileAccess.file_exists(_progress_path):
		var earlier := ConfigFile.new()
		if earlier.load(fallback_progress) == OK and earlier.has_section("expedition"):
			_legacy_progress = earlier

	var progress := _load_config(_progress_path)
	if progress != null:
		unlocked_act = progress.get_value("expedition", "unlocked_act", 0)
		journey_completed = progress.get_value("expedition", "journey_completed", false)
		# A completed legacy journey is known to have reached its unlocked final act.
		last_act = progress.get_value("expedition", "last_act", unlocked_act if journey_completed else -1)
		if progress.has_section_key("expedition", "deflection_arcsec"):
			deflection_arcsec = progress.get_value("expedition", "deflection_arcsec")
		var saved_plates: Variant = progress.get_value("expedition", "plates", {})
		if saved_plates is Dictionary:
			plates = saved_plates
		# Older saves recorded unlocks, the reading, and completion without recording act entry.
		var has_legacy_progress := unlocked_act > 0 or deflection_arcsec != null or journey_completed
		last_act = progress.get_value("expedition", "last_act", unlocked_act if has_legacy_progress else -1)


func set_locale(value: String) -> void:
	locale = value
	_save_value(_preferences_path, "ui", "language", value)


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	_save_value(_preferences_path, "ui", "reduced_motion", value)


func record_deflection(arcsec: float) -> void:
	deflection_arcsec = arcsec
	_save_value(_progress_path, "expedition", "deflection_arcsec", arcsec)


func record_plates(snapshot: Dictionary) -> void:
	plates = snapshot.duplicate()
	_save_value(_progress_path, "expedition", "plates", plates)


func complete_journey() -> void:
	journey_completed = true
	_save_value(_progress_path, "expedition", "journey_completed", true)


func start_new_game() -> void:
	var config := _load_config(_progress_path)
	if config == null:
		return
	unlocked_act = 0
	last_act = -1
	deflection_arcsec = null
	plates.clear()
	journey_completed = false
	config.set_value("expedition", "unlocked_act", unlocked_act)
	config.set_value("expedition", "last_act", last_act)
	config.set_value("expedition", "deflection_arcsec", null)
	config.set_value("expedition", "plates", null)
	config.set_value("expedition", "journey_completed", journey_completed)
	_save_config(config, _progress_path)


func reach_act(index: int) -> void:
	last_act = index
	_save_value(_progress_path, "expedition", "last_act", index)


func unlock_act(index: int) -> void:
	unlocked_act = index
	var config := _load_config(_progress_path)
	if config == null:
		return
	unlocked_act = maxi(index, config.get_value("expedition", "unlocked_act", 0))
	config.set_value("expedition", "unlocked_act", unlocked_act)
	_save_config(config, _progress_path)


func _save_value(path: String, section: String, key: String, value: Variant) -> void:
	var config := _load_config(path)
	if config == null:
		return
	# Keep an old combined save recoverable until its own progress file has been written.
	if path == _preferences_path and config.has_section("expedition") and FileAccess.file_exists(_progress_path):
		config.erase_section("expedition")
	config.set_value(section, key, value)
	_save_config(config, path)


func _load_config(path: String) -> ConfigFile:
	var config := ConfigFile.new()
	var error := config.load(path)
	if error == ERR_FILE_NOT_FOUND and path == _progress_path and _legacy_progress != null:
		return _legacy_progress
	if error == OK and path == _progress_path:
		var version: int = config.get_value("expedition", "version", 0)
		if version not in [0, PROGRESS_VERSION]:
			push_error("Unsupported expedition save version %d at %s" % [version, path])
			return null
	if error == OK or error == ERR_FILE_NOT_FOUND:
		return config
	push_error("Cannot load expedition state at %s: %s" % [path, error_string(error)])
	return null


func _save_config(config: ConfigFile, path: String) -> void:
	if path == _progress_path:
		config.set_value("expedition", "version", PROGRESS_VERSION)
	var temporary := "%s.%d.tmp" % [path, OS.get_process_id()]
	var contents := config.encode_to_text().to_utf8_buffer()
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	var error := FileAccess.get_open_error()
	if file != null:
		var written := file.store_buffer(contents)
		file.close()
		# Buffered writes can fail on close, so verify the bytes before replacing the save.
		if not written or FileAccess.get_file_as_bytes(temporary) != contents:
			error = ERR_FILE_CANT_WRITE
	if error == OK:
		error = DirAccess.rename_absolute(temporary, path)
	if error != OK:
		if FileAccess.file_exists(temporary):
			DirAccess.remove_absolute(temporary)
		push_error("Cannot save expedition state at %s: %s" % [path, error_string(error)])
