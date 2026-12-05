extends Node3D

signal settings_changed(prefs: Dictionary)
signal case_closed()

const BUSES := ["Master", "Ambience", "Foley"]
const CONTROLS := ["Master", "Ambience", "Foley", "Language", "ReducedMotion", "TextScale"]
const LOCALES := ["en", "ja", "zh_TW", "ko"]
const TEXT_SCALES := [1.0, 1.1, 1.2]
const PARKED_POSITION := Vector3(0, 0, 0.93)
const TRAVEL_TIME := 0.32
const VOLUME_STEP := 0.05

@export var preferences_path := "user://epic_v3_prefs.cfg"
@export var language_detents := PackedStringArray(LOCALES)

var _prefs := {
	"volumes": {"Master": 1.0, "Ambience": 1.0, "Foley": 1.0},
	"locale": "en",
	"text_scale": 1.0,
	"reduced_motion": false,
}
var _open := false
var _focus := 0
var _dragging := -1
var _drag_origin: Vector2
var _drag_volume: float
var _motion: Tween
var _shafts: Array[Node3D] = []
var _rims: Array[MeshInstance3D] = []
var _selected_brass := StandardMaterial3D.new()

@onready var _dolly: Node3D = $Dolly
@onready var _camera: Camera3D = $Camera3D
@onready var _instrument: Node3D = $Dolly/Instrument


func _ready() -> void:
	for control in CONTROLS:
		_shafts.append(_instrument.find_child(control, true, false) as Node3D)
		_rims.append(_instrument.find_child(control + "Rim", true, false) as MeshInstance3D)
	_selected_brass.albedo_color = Color(0.92, 0.78, 0.49)
	_selected_brass.metallic = 0.57
	_selected_brass.roughness = 0.27
	_load_preferences()
	apply_audio_preferences()
	if language_detents[3] == "zh_CN":
		_read_simplified_engraving()
	_update_shafts()
	_select(0)
	_dolly.position = PARKED_POSITION
	_dolly.hide()


func get_preferences() -> Dictionary:
	return _prefs.duplicate(true)


func set_locale(locale: String) -> void:
	_set_detent(3, language_detents.find(locale))


func set_reduced_motion(enabled: bool) -> void:
	_set_detent(4, int(enabled))


func _read_simplified_engraving() -> void:
	var engraving := _instrument.find_child("KO", true, false) as Node3D
	engraving.hide()
	(_instrument.find_child("한국어", true, false) as Node3D).hide()
	var mark := Label3D.new()
	mark.text = "简中"
	mark.font = Fonts.TC
	mark.font_size = 32
	mark.pixel_size = 0.00036
	mark.modulate = Color("#393123")
	mark.rotation.x = -PI / 2.0
	engraving.add_child(mark)
	mark.reparent(engraving.get_parent())
	mark.global_position = engraving.global_position + Vector3.UP * 0.0003


func is_case_open() -> bool:
	return _open


func open_case() -> void:
	if _open:
		return
	_open = true
	_select(0)
	_dolly.show()
	_move_case(Vector3.ZERO)


func close_case() -> void:
	if not _open:
		return
	_open = false
	_dragging = -1
	_move_case(PARKED_POSITION)


func _move_case(destination: Vector3) -> void:
	if _motion:
		_motion.kill()
	if _prefs.reduced_motion:
		_dolly.position = destination
		if not _open:
			_finish_close()
		return
	_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_motion.tween_property(_dolly, "position", destination, TRAVEL_TIME)
	if not _open:
		_motion.tween_callback(_finish_close)


func _finish_close() -> void:
	_dolly.hide()
	case_closed.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE and not event.echo:
			if _open:
				close_case()
			else:
				open_case()
			get_viewport().set_input_as_handled()
		elif _open and _handle_key(event):
			get_viewport().set_input_as_handled()
	elif _open and event is InputEventMouse and _handle_mouse(event):
		get_viewport().set_input_as_handled()


func _handle_key(event: InputEventKey) -> bool:
	match event.keycode:
		KEY_TAB:
			_select(posmod(_focus + (-1 if event.shift_pressed else 1), CONTROLS.size()))
		KEY_LEFT, KEY_DOWN:
			_adjust(-1)
		KEY_RIGHT, KEY_UP:
			_adjust(1)
		KEY_ENTER, KEY_KP_ENTER:
			_adjust(1, true)
		_:
			return false
	return true


func _handle_mouse(event: InputEventMouse) -> bool:
	if event is InputEventMouseMotion and _dragging >= 0:
		var delta := event.position - _drag_origin
		_set_volume(_dragging, _drag_volume + (delta.x - delta.y) * 0.004)
		return true
	if not event is InputEventMouseButton:
		return false
	if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _dragging >= 0:
		_dragging = -1
		return true
	if not event.pressed or (_motion and _motion.is_running()):
		return false

	var origin := _camera.project_ray_origin(event.position)
	var direction := _camera.project_ray_normal(event.position)
	var index := _raised_control_at(origin, direction)
	var raised := index >= 0
	var offset := Vector3.ZERO
	if not raised:
		# Pick the engraved detents at the surface where their labels sit.
		var hit: Variant = Plane(Vector3.UP, _dolly.global_position.y + 0.0781).intersects_ray(
			origin, direction)
		if hit == null:
			return false
		var point := _instrument.to_local(hit)
		for candidate in CONTROLS.size():
			offset = point - _instrument.to_local(_shafts[candidate].global_position)
			var depth := 0.083 if candidate < BUSES.size() else 0.080
			if absf(offset.x) <= 0.092 and absf(offset.z) <= depth:
				index = candidate
				break
	if index < 0:
		return false
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if index >= BUSES.size():
			return false
		_select(index)
		_adjust(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		return true
	if event.button_index == MOUSE_BUTTON_LEFT:
		_select(index)
		_press_control(offset, event.position, raised)
		return true
	return false


func _raised_control_at(origin: Vector3, direction: Vector3) -> int:
	for index in _shafts.size():
		for part: MeshInstance3D in _shafts[index].get_children():
			var local := part.global_transform.affine_inverse()
			if part.get_aabb().intersects_ray(local * origin, local.basis * direction) != null:
				return index
	return -1


func _press_control(offset: Vector3, pointer: Vector2, raised: bool) -> void:
	if _focus < BUSES.size():
		_dragging = _focus
		_drag_origin = pointer
		_drag_volume = _prefs.volumes[BUSES[_focus]]
	elif raised:
		_adjust(1, true)
	elif _focus == 3 and Vector2(offset.x, offset.z).length() > 0.025:
		var detent := 0 if offset.x < 0.0 else 1
		if offset.z > 0.0:
			detent = 3 - detent
		_set_detent(3, detent)
	elif _focus == 5:
		_set_detent(5, clampi(roundi(offset.x / 0.048) + 1, 0, 2))
	else:
		_adjust(1, true)


func _select(index: int) -> void:
	_rims[_focus].material_override = null
	_focus = index
	_rims[_focus].material_override = _selected_brass


func _adjust(direction: int, activate := false) -> void:
	match _focus:
		0, 1, 2:
			_set_volume(_focus, _prefs.volumes[BUSES[_focus]] + direction * VOLUME_STEP)
		3:
			_set_detent(3, posmod(language_detents.find(_prefs.locale) + direction, language_detents.size()))
		4:
			_set_detent(4, int(not _prefs.reduced_motion) if activate else int(direction > 0))
		5:
			_set_detent(5, posmod(TEXT_SCALES.find(_prefs.text_scale) + direction, TEXT_SCALES.size()))


func _set_volume(index: int, value: float) -> void:
	var next := get_preferences()
	next.volumes[BUSES[index]] = roundf(clampf(value, 0.0, 1.0) * 100.0) / 100.0
	_commit_preferences(next)


func _set_detent(index: int, value: int) -> void:
	var next := get_preferences()
	match index:
		3: next.locale = language_detents[value]
		4: next.reduced_motion = bool(value)
		5: next.text_scale = TEXT_SCALES[value]
	_commit_preferences(next)


func _update_shafts() -> void:
	for index in BUSES.size():
		_shafts[index].rotation_degrees.y = lerpf(135, -135, _prefs.volumes[BUSES[index]])
	_shafts[3].rotation_degrees.y = 45.0 - 90.0 * language_detents.find(_prefs.locale)
	_shafts[4].rotation_degrees.z = -28.0 if _prefs.reduced_motion else 28.0
	_shafts[5].rotation_degrees.z = 37.0 * (1 - TEXT_SCALES.find(_prefs.text_scale))


func apply_audio_preferences() -> void:
	for bus in BUSES:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			var value: float = _prefs.volumes[bus]
			AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))
			AudioServer.set_bus_mute(index, value == 0.0)


func _load_preferences() -> void:
	var config := ConfigFile.new()
	var result := config.load(preferences_path)
	if result == ERR_FILE_NOT_FOUND:
		return
	if result != OK:
		push_error("Cannot read %s: %s" % [preferences_path, error_string(result)])
		return

	var next := get_preferences()
	for bus in BUSES:
		var value: Variant = config.get_value("audio", bus, next.volumes[bus])
		if not (value is float or value is int) or not is_finite(float(value)):
			push_error("Invalid %s volume in %s" % [bus, preferences_path])
			return
		next.volumes[bus] = clampf(float(value), 0.0, 1.0)
	for key in ["locale", "text_scale", "reduced_motion"]:
		next[key] = config.get_value("settings", key, next[key])
	if (next.locale not in language_detents or next.text_scale not in TEXT_SCALES
			or not next.reduced_motion is bool):
		push_error("Invalid settings detent in %s" % preferences_path)
		return
	_prefs = next


func _commit_preferences(next: Dictionary) -> void:
	if next == _prefs:
		return
	var config := ConfigFile.new()
	for bus in BUSES:
		config.set_value("audio", bus, next.volumes[bus])
	for key in ["locale", "text_scale", "reduced_motion"]:
		config.set_value("settings", key, next[key])
	var temporary_path := "%s.%d.tmp" % [preferences_path, OS.get_process_id()]
	var result := _stage_preferences(config, temporary_path)
	# ConfigFile.save can report success even when buffered writes fail on close.
	if (result == OK
			and FileAccess.get_file_as_bytes(temporary_path) != config.encode_to_text().to_utf8_buffer()):
		result = ERR_FILE_CANT_WRITE
	if result == OK:
		result = DirAccess.rename_absolute(temporary_path, preferences_path)
	if result != OK:
		push_error("Cannot atomically save %s: %s" % [preferences_path, error_string(result)])
		return
	var volume_changed: bool = next.volumes != _prefs.volumes
	_prefs = next
	if volume_changed:
		apply_audio_preferences()
	_update_shafts()
	settings_changed.emit(get_preferences())


func _stage_preferences(config: ConfigFile, temporary_path: String) -> Error:
	return config.save(temporary_path)
