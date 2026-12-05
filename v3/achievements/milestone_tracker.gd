extends RefCounted

signal unlocked(id: String)

const SteamBridge := preload("res://v3/achievements/steam_bridge.gd")
const CATALOG := "res://v3/achievements/data/milestones.json"
const SAVE_PATH := "user://epic_v3_milestones.json"

var milestones: Dictionary
var _earned: Array[String] = []
var _save_path: String
var _steam: SteamBridge
var _load_error := OK
var _crates: Dictionary = {}
var _slides: Dictionary = {}
var _last_act := 0


func _init(save_path := SAVE_PATH, steam: SteamBridge = null) -> void:
	milestones = read_catalog()
	_save_path = save_path
	_steam = steam if steam != null else SteamBridge.new()
	_load_error = _load_save()
	if _load_error != OK:
		push_error("Cannot read milestone save %s (%s)" % [_save_path, error_string(_load_error)])


static func read_catalog() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CATALOG))


func localized(id: String, locale := TranslationServer.get_locale()) -> Dictionary:
	var language := locale.replace("-", "_").get_slice("_", 0)
	var key := "zh_TW" if language == "zh" else language
	var copy: Dictionary = milestones[id]["locales"]
	return copy.get(key, copy["en"])


func is_unlocked(id: String) -> bool:
	return id in _earned


## For one-to-one act events. Evidence-dependent milestones use the methods below.
func unlock(id: String) -> bool:
	if not milestones.has(id) or is_unlocked(id) or _load_error != OK:
		return false
	var next := _earned.duplicate()
	next.append(id)
	var error := _save(next)
	if error != OK:
		push_error("Cannot save milestone %s (%s)" % [id, error_string(error)])
		return false
	_earned = next
	_steam.publish(id)
	unlocked.emit(id)
	return true


func begin_run() -> void:
	_crates.clear()
	_slides.clear()
	_last_act = 0


func record_plate(number: int, measurable: bool, late_cloud_rift: bool) -> void:
	if number == 16 and measurable and late_cloud_rift:
		unlock("ten_seconds_in_clouds")


func record_totality(seconds: float, skipped: bool) -> void:
	if seconds >= 302.0 and not skipped:
		unlock("stillness_at_c2")


func record_expedition(all_cloud: bool, reading_count: int) -> void:
	if all_cloud and reading_count == 0:
		unlock("against_the_storm")


func record_micrometer(calibrated: bool, error_ticks: int) -> void:
	if calibrated and error_ticks == 0:
		unlock("crosshair_at_midpoint")


func inspect_sobral_crate(aperture_inches: int) -> void:
	_crates[aperture_inches] = true


func commit_astro_weight() -> void:
	if _crates.has(4) and _crates.has(13):
		unlock("honest_weight")


func project_slide(site: String) -> void:
	_slides[site] = true
	if _slides.has("principe") and _slides.has("sobral_4in"):
		unlock("under_newtons_gaze")


func finish_act(act: int) -> void:
	if act != _last_act + 1:
		return
	if act != 5 or unlock("after_the_clouds") or is_unlocked("after_the_clouds"):
		_last_act = act


func _load_save() -> Error:
	if not FileAccess.file_exists(_save_path):
		return OK
	var file := FileAccess.open(_save_path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Array:
		return ERR_FILE_CORRUPT
	for id in json.data:
		if not id is String or not milestones.has(id) or id in _earned:
			_earned.clear()
			return ERR_FILE_CORRUPT
		_earned.append(id)
	return OK


func _save(ids: Array[String]) -> Error:
	var temp := _save_path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	if not file.store_string(JSON.stringify(ids) + "\n"):
		return file.get_error()
	file.close()
	return DirAccess.rename_absolute(temp, _save_path)
