extends RefCounted

const LOCALES := ["en", "ja", "zh_TW", "ko"]

var locale := "en"
var reduced_motion := false
var deflection_arcsec: Variant = null
var unlocked_act := 0

var _path: String


func _init(path: String) -> void:
	_path = path
	var config := _load_config()
	if config == null:
		return
	var saved_locale: String = config.get_value("ui", "language", "en")
	if saved_locale in LOCALES:
		locale = saved_locale
	reduced_motion = config.get_value("ui", "reduced_motion", false)
	unlocked_act = config.get_value("expedition", "unlocked_act", 0)
	if config.has_section_key("expedition", "deflection_arcsec"):
		deflection_arcsec = config.get_value("expedition", "deflection_arcsec")


func set_locale(value: String) -> void:
	locale = value
	_save_value("ui", "language", value)


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	_save_value("ui", "reduced_motion", value)


func record_deflection(arcsec: float) -> void:
	deflection_arcsec = arcsec
	_save_value("expedition", "deflection_arcsec", arcsec)


func unlock_act(index: int) -> void:
	unlocked_act = index
	var config := _load_config()
	if config == null:
		return
	unlocked_act = maxi(index, config.get_value("expedition", "unlocked_act", 0))
	config.set_value("expedition", "unlocked_act", unlocked_act)
	_save_config(config)


func _save_value(section: String, key: String, value: Variant) -> void:
	var config := _load_config()
	if config == null:
		return
	config.set_value(section, key, value)
	_save_config(config)


func _load_config() -> ConfigFile:
	var config := ConfigFile.new()
	var error := config.load(_path)
	if error == OK or error == ERR_FILE_NOT_FOUND:
		return config
	push_error("Cannot load expedition state at %s: %s" % [_path, error_string(error)])
	return null


func _save_config(config: ConfigFile) -> void:
	var error := config.save(_path)
	if error != OK:
		push_error("Cannot save expedition state at %s: %s" % [_path, error_string(error)])
