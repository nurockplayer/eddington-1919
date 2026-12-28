extends Node3D

signal settings_changed(prefs: Dictionary)
signal case_closed()

const BUSES := ["Master", "Music", "SFX"]
# The names of the moving parts come from the imported model.
const CONTROLS := ["Master", "Ambience", "Foley", "Language", "ReducedMotion", "TextScale"]
const LOCALES := ["en", "ja", "zh_TW", "ko"]
const LABEL_NAMES := ["Master", "Music", "SFX", "Language", "ReducedMotion", "TextScale",
	"Off", "On", "SmallScale", "NormalScale", "LargeScale"]
const ENGRAVINGS := ["MASTER", "AMBIENCE", "FOLEY", "LANGUAGE", "REDUCED MOTION",
	"CAPTION SCALE", "OFF", "ON", "1.0×", "1.1×", "1.2×"]
const LANGUAGE_NAMES := ["EN", "日本語", "繁中", "한국어"]
const LANGUAGE_FACE := preload("res://assets/fonts/NotoSansKR-Regular.otf")
const CAPTIONS := {
	"en": ["Master", "Music", "SFX", "Language", "Reduced Motion", "Caption Scale", "Off", "On", "Close"],
	"ja": ["マスター", "音楽", "効果音", "言語", "動きの軽減", "字幕サイズ", "オフ", "オン", "閉じる"],
	"zh_TW": ["主音量", "音樂", "音效", "語言", "減少動態效果", "字幕大小", "關", "開", "關閉"],
	"ko": ["마스터", "음악", "효과음", "언어", "모션 줄이기", "자막 크기", "끔", "켬", "닫기"],
}
const TITLE_SIZE := 48
const DETENT_SIZE := 34
const PARKED_POSITION := Vector3(0, 0, 0.93)
const TRAVEL_TIME := 0.32
const VOLUME_STEP := 0.05
const REFERENCE_ASPECT := 16.0 / 9.0

@export var plate_brass: ShaderMaterial

var preferences_path := GameSettings.settings_path()
var initial_locale := ""
var _open := false
var _focus := 0
var _stick := 0.0
var _stick_device := -1
var _volume_delta := 0.0
var _dragging := -1
var _drag_origin: Vector2
var _drag_volume: float
var _motion: Tween
var _shafts: Array[Node3D] = []
var _rims: Array[MeshInstance3D] = []
var _labels: Array[Label3D] = []
var _selected_brass := StandardMaterial3D.new()

@onready var _dolly: Node3D = $Dolly
@onready var _camera: Camera3D = $Camera3D
@onready var _reference_fov := _camera.fov
@onready var _instrument: Node3D = $Dolly/Instrument
@onready var _hud: CanvasLayer = $HUD
@onready var _close_button: Button = $HUD/Close


func _ready() -> void:
	get_viewport().size_changed.connect(_frame_camera)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_frame_camera()
	plate_brass.set_shader_parameter("lamp_position", $DeskLight.global_position)
	for name_text in ["Master", "Ambience", "Foley", "Language", "Reduced Motion", "Caption Scale"]:
		_instrument.get_node(name_text + " escutcheon").material_override = plate_brass
	for control in CONTROLS:
		_shafts.append(_instrument.find_child(control, true, false) as Node3D)
		_rims.append(_instrument.find_child(control + "Rim", true, false) as MeshInstance3D)
	_selected_brass.albedo_color = Color(0.92, 0.78, 0.49)
	_selected_brass.metallic = 0.57
	_selected_brass.roughness = 0.27
	for i in ENGRAVINGS.size():
		var label := _engrave(ENGRAVINGS[i], LABEL_NAMES[i])
		if i < 3:
			label.position.z = -0.192
		elif i < 6:
			label.position.z = 0.071
		else:
			label.position.z = 0.179
		_labels.append(label)
	_instrument.get_node("JA").hide()
	_instrument.get_node("KO").hide()
	for i in LANGUAGE_NAMES.size():
		var label := _engrave(LANGUAGE_NAMES[i], LANGUAGE_NAMES[i])
		label.text = LANGUAGE_NAMES[i]
		label.font = LANGUAGE_FACE
		label.font_size = 63 if i == 0 else 54
		label.position.x = [-0.248, -0.145, -0.149, -0.255][i]
		label.position.z = [0.112, 0.112, 0.1738, 0.164][i]
	_close_button.pressed.connect(close_case)
	GameSettings.load_settings(preferences_path)
	if not initial_locale.is_empty():
		GameSettings.language = initial_locale
	GameSettings.apply_audio()
	GameSettings.track_font(_close_button, 24)
	L.apply(_locale())
	_update_controls()
	_dolly.position = PARKED_POSITION
	open_case()


func _frame_camera() -> void:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.aspect()
	if aspect <= REFERENCE_ASPECT:
		_camera.fov = _reference_fov
	else:
		# KEEP_WIDTH uses horizontal FOV. Widen it to retain the 16:9 vertical FOV.
		var half_width := tan(deg_to_rad(_reference_fov * 0.5))
		_camera.fov = rad_to_deg(2.0 * atan(half_width * aspect / REFERENCE_ASPECT))


func _engrave(anchor: String, label_name: String) -> Label3D:
	var engraving := _instrument.get_node(anchor.validate_node_name()) as Node3D
	var label := Label3D.new()
	label.name = label_name
	label.position = $Dolly.to_local(engraving.global_position) + Vector3.UP * 0.001
	label.rotation_degrees.x = -90.0
	label.pixel_size = 0.00032
	label.modulate = Color("#251c14")
	label.outline_size = 0
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	$Dolly/Labels.add_child(label)
	engraving.hide()
	return label


func get_preferences() -> Dictionary:
	return {
		"volumes": GameSettings.volumes.duplicate(),
		"locale": _locale(),
		"text_scale": GameSettings.text_scale,
		"reduced_motion": GameSettings.reduced_motion,
	}


func _locale() -> String:
	return GameSettings.language if GameSettings.language in LOCALES else L.current()


func is_case_open() -> bool:
	return _open


func open_case() -> void:
	if _open:
		return
	_open = true
	_select(0)
	_dolly.show()
	_hud.show()
	_move_case(Vector3.ZERO)


func close_case() -> void:
	if not _open:
		return
	_open = false
	_dragging = -1
	_stick = 0.0
	_hud.hide()
	_move_case(PARKED_POSITION)


func _move_case(destination: Vector3) -> void:
	if _motion:
		_motion.kill()
	if GameSettings.reduced_motion:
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
	if not _open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close_case()
	elif event.is_action_pressed("ui_focus_prev", true, true):
		_select(posmod(_focus - 1, CONTROLS.size() + 1))
	elif event.is_action_pressed("ui_focus_next", true, true):
		_select(posmod(_focus + 1, CONTROLS.size() + 1))
	elif event.is_action_pressed("ui_up", true):
		_select(posmod(_focus - 1, CONTROLS.size()))
	elif event.is_action_pressed("ui_down", true):
		_select(posmod(_focus + 1, CONTROLS.size()))
	elif _close_button.has_focus() and not event is InputEventMouse:
		return
	elif event.is_action("v3_adjust_left") or event.is_action("v3_adjust_right"):
		_stick_device = event.device
		_stick = event.get_action_strength("v3_adjust_right", true) - event.get_action_strength("v3_adjust_left", true)
		if is_zero_approx(_stick):
			_volume_delta = 0.0
	elif event.is_action_pressed("ui_left", true):
		_adjust(-1)
	elif event.is_action_pressed("ui_right", true):
		_adjust(1)
	elif event.is_action_pressed("ui_accept"):
		_adjust(1, true)
	elif not (event is InputEventMouse and _handle_mouse(event)):
		return
	get_viewport().set_input_as_handled()


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == _stick_device:
		_stick = 0.0
		_volume_delta = 0.0


func _process(delta: float) -> void:
	if not _open or is_zero_approx(_stick) or _focus >= BUSES.size():
		return
	var rate := 0.10 if Input.is_action_pressed("v3_fine_adjust") else 0.50
	_volume_delta += _stick * delta * rate
	var steps := int(_volume_delta * 100.0)
	if steps != 0:
		_volume_delta -= steps * 0.01
		_set_volume(_focus, GameSettings.volumes[BUSES[_focus]] + steps * 0.01)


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
		_drag_volume = GameSettings.volumes[BUSES[_focus]]
	elif raised:
		_adjust(1, true)
	elif _focus == 3 and Vector2(offset.x, offset.z).length() > 0.025:
		var detent := 0 if offset.x < 0.0 else 1
		if offset.z > 0.0:
			detent = 3 - detent
		_set_detent(3, detent)
	elif _focus == 4 and absf(offset.x) > 0.025:
		_set_detent(4, int(offset.x > 0.0))
	elif _focus == 5:
		_set_detent(5, clampi(roundi(offset.x / 0.048) + 1, 0, 2))
	else:
		_adjust(1, true)


func _select(index: int) -> void:
	if _focus < CONTROLS.size():
		_rims[_focus].material_override = null
	_focus = index
	_stick = 0.0
	_volume_delta = 0.0
	if _focus == CONTROLS.size():
		_close_button.grab_focus()
	else:
		_close_button.release_focus()
		_rims[_focus].material_override = _selected_brass


func _adjust(direction: int, activate := false) -> void:
	match _focus:
		0, 1, 2:
			var step := 0.01 if Input.is_action_pressed("v3_fine_adjust") else VOLUME_STEP
			_set_volume(_focus, GameSettings.volumes[BUSES[_focus]] + direction * step)
		3:
			_set_detent(3, posmod(LOCALES.find(_locale()) + direction, LOCALES.size()))
		4:
			_set_detent(4, int(not GameSettings.reduced_motion) if activate else int(direction > 0))
		5:
			var scales := GameSettings.TEXT_SCALES
			_set_detent(5, posmod(scales.find(GameSettings.text_scale) + direction, scales.size()))


func _set_volume(index: int, value: float) -> void:
	var bus: String = BUSES[index]
	var rounded := roundf(clampf(value, 0.0, 1.0) * 100.0) / 100.0
	if is_equal_approx(rounded, GameSettings.volumes[bus]):
		return
	_settings_changed(GameSettings.set_volume(bus, rounded, preferences_path))


func _set_detent(index: int, value: int) -> void:
	match index:
		3:
			GameSettings.language = LOCALES[value]
			L.apply(GameSettings.language)
			_settings_changed(GameSettings.save_language(preferences_path))
		4:
			GameSettings.reduced_motion = bool(value)
			_settings_changed(GameSettings.save_settings(preferences_path))
		5:
			GameSettings.text_scale = GameSettings.TEXT_SCALES[value]
			GameSettings.refresh_fonts(get_tree())
			_settings_changed(GameSettings.save_settings(preferences_path))


func _settings_changed(result: Error) -> void:
	if result != OK:
		push_error("Cannot save game settings: %s" % error_string(result))
	_update_controls()
	settings_changed.emit(get_preferences())


func _update_controls() -> void:
	for index in BUSES.size():
		_shafts[index].rotation_degrees.y = lerpf(135, -135, GameSettings.volumes[BUSES[index]])
	_shafts[3].rotation_degrees.y = 45.0 - 90.0 * LOCALES.find(_locale())
	_shafts[4].rotation_degrees.z = -28.0 if GameSettings.reduced_motion else 28.0
	_shafts[5].rotation_degrees.z = 37.0 * (1 - GameSettings.TEXT_SCALES.find(GameSettings.text_scale))

	var captions: Array = CAPTIONS[_locale()]
	var font := Fonts.for_locale(_locale())
	for index in _labels.size():
		var label := _labels[index]
		label.text = captions[index] if index < 8 else "%0.2f×" % GameSettings.TEXT_SCALES[index - 8]
		label.font = font
		label.font_size = GameSettings.fs(TITLE_SIZE if index < CONTROLS.size() else DETENT_SIZE)
	_close_button.add_theme_font_override("font", font)
	_close_button.text = captions[8]
