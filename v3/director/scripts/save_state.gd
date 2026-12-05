extends RefCounted

const LOCALES := ["en", "ja", "zh_TW", "ko"]

var locale := "en"
var reduced_motion := false
var deflection_arcsec: Variant = null
var unlocked_act := 0

var _preferences_path: String
var _progress_path: String
var _legacy_progress: ConfigFile


func _init(path: String) -> void:
	_preferences_path = path
	_progress_path = path.get_basename() + "_progress.cfg"
	var preferences := _load_config(_preferences_path)
	if preferences != null:
		var saved_locale: String = preferences.get_value("ui", "language", "en")
		if saved_locale in LOCALES or saved_locale == "zh_CN":
			locale = saved_locale
		reduced_motion = preferences.get_value("ui", "reduced_motion", false)
		if preferences.has_section("expedition"):
			_legacy_progress = ConfigFile.new()
			for key in preferences.get_section_keys("expedition"):
				_legacy_progress.set_value("expedition", key, preferences.get_value("expedition", key))

	var progress := _load_config(_progress_path)
	if progress != null:
		unlocked_act = progress.get_value("expedition", "unlocked_act", 0)
		if progress.has_section_key("expedition", "deflection_arcsec"):
			deflection_arcsec = progress.get_value("expedition", "deflection_arcsec")
	for index in range(4, unlocked_act, -1):
		if FileAccess.file_exists(_unlock_path(index)):
			unlocked_act = index
			break


func set_locale(value: String) -> void:
	locale = value
	_save_value(_preferences_path, "ui", "language", value)


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	_save_value(_preferences_path, "ui", "reduced_motion", value)


func record_deflection(arcsec: float) -> void:
	deflection_arcsec = arcsec
	_save_value(_progress_path, "expedition", "deflection_arcsec", arcsec)


func unlock_act(index: int) -> void:
	if index <= unlocked_act:
		return
	# Separate, monotonic writes let a second preview save a reading or unlock a
	# different act without replacing this unlock.
	var config := ConfigFile.new()
	config.set_value("expedition", "unlocked_act", index)
	_save_config(config, _unlock_path(index))
	unlocked_act = index


func _unlock_path(index: int) -> String:
	return "%s_act_%d.cfg" % [_progress_path.get_basename(), index]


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
	if error == OK or error == ERR_FILE_NOT_FOUND:
		return config
	push_error("Cannot load expedition state at %s: %s" % [path, error_string(error)])
	return null


func _save_config(config: ConfigFile, path: String) -> void:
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
