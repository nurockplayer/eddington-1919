extends RefCounted

const LOCALES := ["en", "ja", "zh_TW", "ko"]

var locale := "en"
var reduced_motion := false
var deflection_arcsec: Variant = null
var unlocked_act := 0

var _config := ConfigFile.new()
var _path: String


func _init(path: String) -> void:
	_path = path
	var error := _config.load(path)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("Cannot load expedition state at %s: %s" % [path, error_string(error)])
		return
	var saved_locale: String = _config.get_value("ui", "language", "en")
	if saved_locale in LOCALES:
		locale = saved_locale
	reduced_motion = _config.get_value("ui", "reduced_motion", false)
	unlocked_act = _config.get_value("expedition", "unlocked_act", 0)
	if _config.has_section_key("expedition", "deflection_arcsec"):
		deflection_arcsec = _config.get_value("expedition", "deflection_arcsec")


func save() -> void:
	_config.set_value("ui", "language", locale)
	_config.set_value("ui", "reduced_motion", reduced_motion)
	_config.set_value("expedition", "unlocked_act", unlocked_act)
	if deflection_arcsec != null:
		_config.set_value("expedition", "deflection_arcsec", deflection_arcsec)
	var error := _config.save(_path)
	if error != OK:
		push_error("Cannot save expedition state at %s: %s" % [_path, error_string(error)])
