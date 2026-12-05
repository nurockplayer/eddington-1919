extends Node3D

signal ready_for_burlington_house
signal kit_letter_read

const COPY := preload("res://v3/acts/october_court/october_court_copy.gd").LOCALES
const STANCES := ["set_aside", "equal", "discard", "remeasure"]
# HISTORICAL_RECORD, published deflections at the solar limb. Mercury's
# 43″ per century is a separate check on the theory, in different units.
const PRINCIPE := 1.61
const SOBRAL_4_INCH := 1.98
const EINSTEIN := 1.75
const NEWTONIAN := 0.87
# DISPUTED, gives 1.52″ under a different plate scale assumption.
const ASTROGRAPH_FITTED_SCALE := 0.93

@export_enum("set_aside", "equal", "discard", "remeasure") var astro_weight: String = "set_aside"
@export var reduced_motion := false
@export var locale := ""

@onready var camera: Camera3D = $Camera
@onready var desk: Node3D = $Desk
@onready var summary: Node3D = $Desk/Summary
@onready var letter: Area3D = $Desk/Letter
@onready var cover: Area3D = $Desk/Cover
@onready var opener: Area3D = $Desk/Opener
@onready var pen: Area3D = $Desk/Pen
@onready var telegram: Area3D = $Desk/Telegram
@onready var hint: Label = $Captions/Hint
@onready var letter_caption: Label = $Captions/Letter
@onready var focus_marker: Label = $Captions/Focus

var placed: Dictionary[Area3D, Area3D] = {}
var letter_opened := false
var signed := false
var _copy: Dictionary
var _font: Font
var _ink_lines: Array[Node3D] = []
var _cards: Array[Area3D] = []
var _slots: Array[Area3D] = []
var _held: Area3D
var _focused: Area3D
var _motion: Tween
var _click := Vector2.INF
var _pointer := Vector2.INF
var _result: Label3D
var _stance_note: Label3D
var _address: Label3D
var _signature: Label3D


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--october-court"):
		GameSettings.load_settings()
		reduced_motion = GameSettings.reduced_motion
	if locale.is_empty():
		locale = L.current()
	_copy = COPY.get(locale, COPY.en)
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Baskerville", "Georgia", "serif"])
	face.fallbacks = [Fonts.for_locale(locale)]
	_font = face
	for caption: Label in [$Captions/Date, hint, letter_caption]:
		caption.add_theme_font_override("font", _font)
	$Captions/Date.text = _copy.study
	for i in range(3):
		_cards.append(desk.get_node("Card%d" % i))
		_slots.append(desk.get_node("Slot%d" % i))

	_print_on(summary, _copy.heading, Vector3(0, 0.003, -0.175), 40)
	_print_on(summary, _copy.mercury, Vector3(0, 0.003, -0.137), 34)
	_print_on(summary, _copy.principe, Vector3(0, 0.003, -0.108), 34)
	_print_on(summary, _copy.sobral, Vector3(0, 0.003, -0.079), 34)
	_print_on(summary, _copy.errors, Vector3(0, 0.003, -0.052), 32)
	for i in range(3):
		_ink_lines.append(_ink_line(i))
	_print_on(summary, _copy.comparison, Vector3(0, 0.003, 0.054), 39)
	_result = _print_on(summary, "", Vector3(0, 0.003, 0.090), 41)
	_result.name = "Result"
	_print_on(summary, _copy.astrograph, Vector3(0, 0.003, 0.131), 34)
	_stance_note = _print_on(summary, "", Vector3(0, 0.003, 0.161), 34)

	_print_on(telegram, _copy.telegram, Vector3(0, 0.0085, 0.030), 28)
	_address = _print_on(letter, _copy.kit_envelope, Vector3(0, 0.011, 0.05), 36)
	_print_on(cover, _copy.joint, Vector3(0, 0.005, -0.052), 32)
	_signature = _print_on(cover, "A. S. Eddington", Vector3(0, 0.005, 0.063), 53)
	_signature.visible = false

	# FICTION, Kit's reply. The two lines rest on the two leaves of the sheet.
	var lines := str(_copy.letter).split("\n")
	_print_on($Desk/Letter/Paper, lines[0], Vector3(0, 0.004, -0.045), 27)
	_print_on($Desk/Letter/Fold, lines[1], Vector3(0, 0.004, 0.046), 27)
	_refresh_summary()
	_instruct()


static func weighted_summary(stance: String) -> float:
	# Simple reading of the selected series for this desk, not a historical fit.
	var principal := PRINCIPE + SOBRAL_4_INCH
	return (principal + ASTROGRAPH_FITTED_SCALE) / 3.0 if stance == "equal" else principal / 2.0


func is_busy() -> bool:
	return _motion != null and _motion.is_running()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer = event.position
		_focused = null
		focus_marker.hide()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click = event.position
	elif event.is_action_pressed("ui_focus_next") or (
			event is InputEventJoypadButton and event.is_action_pressed("ui_right")):
		_advance_focus()
	elif _focused != null and event.is_action_pressed("ui_accept"):
		_use(_focused)


func _physics_process(_delta: float) -> void:
	if _click != Vector2.INF:
		var target := _target_at(_click)
		_click = Vector2.INF
		if target != null:
			_use(target)
	if _pointer != Vector2.INF:
		var pointing := not is_busy() and not signed and _target_at(_pointer) != null
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if pointing else Input.CURSOR_ARROW)


func _target_at(point: Vector2) -> Area3D:
	var from := camera.project_ray_origin(point)
	var to := from + camera.project_ray_normal(point) * 4.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 2)
	query.collide_with_areas = true
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider") as Area3D


func _advance_focus() -> void:
	var targets: Array[Area3D] = []
	for card in _cards:
		if not placed.has(card):
			targets.append(card)
	for slot in _slots:
		if not placed.values().has(slot):
			targets.append(slot)
	if not letter_opened:
		targets.append_array([opener, letter])
	targets.append_array([telegram, pen, cover])
	_focused = targets[(targets.find(_focused) + 1) % targets.size()]
	focus_marker.position = camera.unproject_position(_focused.global_position) - Vector2(12, 40)
	focus_marker.show()


func _use(target: Area3D) -> void:
	if signed or is_busy():
		return
	if target in _cards or target in [opener, pen]:
		_hold(target)
	elif target in _slots:
		if _held in _cards:
			_seat_card(target)
		else:
			hint.text = _copy.pick_card
	elif target == letter and not letter_opened:
		if _held == opener:
			_unseal()
		else:
			hint.text = _copy.slit
	elif target == telegram:
		astro_weight = STANCES[(STANCES.find(astro_weight) + 1) % STANCES.size()]
		_refresh_summary()
		hint.text = _copy[astro_weight]
	elif target == cover:
		if placed.size() < 3 or not letter_opened:
			hint.text = _copy.locked
		elif _held == pen:
			_sign_cover()
		else:
			hint.text = _copy.pen


func _hold(target: Area3D) -> void:
	if _held != null:
		_held.get_node("Model").position.y = 0.0
	_held = target
	_held.get_node("Model").position.y = 0.024
	_instruct()


func _seat_card(slot: Area3D) -> void:
	if placed.values().has(slot):
		return
	var card := _held
	_held = null
	card.get_node("Model").position.y = 0.0
	placed[card] = slot
	card.collision_layer = 0
	slot.collision_layer = 0
	var line := _ink_lines[_cards.find(card)]
	line.show()
	if reduced_motion:
		card.global_transform = slot.global_transform
	else:
		line.scale.z = 0.01
		_motion = create_tween().set_trans(Tween.TRANS_CUBIC)
		_motion.tween_property(card, "global_position:y", card.global_position.y + 0.075, 0.13)
		_motion.tween_property(card, "global_position", slot.global_position, 0.31)
		_motion.parallel().tween_property(card, "global_rotation", slot.global_rotation, 0.31)
		_motion.tween_property(line, "scale:z", 1.0, 0.22)
		_motion.tween_callback(_refresh_summary)
	if reduced_motion:
		_refresh_summary()
	_instruct()


func _unseal() -> void:
	var knife: Node3D = opener.get_node("Model")
	var flap: Node3D = letter.get_node("Flap")
	var leaf: Node3D = letter.get_node("Paper")
	var fold: Node3D = letter.get_node("Fold")
	_held = null
	if reduced_motion:
		flap.rotation.x = -0.37
		fold.rotation.x = 0.0
		_finish_letter()
		return
	knife.global_rotation = Vector3(0.0, letter.rotation.y, 0.03)
	_motion = create_tween().set_trans(Tween.TRANS_CUBIC)
	_motion.tween_property(knife, "global_position", letter.to_global(Vector3(-0.229, 0.021, -0.078)), 0.22)
	_motion.tween_property(knife, "global_position", letter.to_global(Vector3(0.007, 0.013, -0.078)), 0.25)
	_motion.tween_property(flap, "rotation:x", -0.37, 0.19)
	_motion.parallel().tween_property(knife, "position", Vector3.ZERO, 0.19)
	_motion.parallel().tween_property(knife, "rotation", Vector3.ZERO, 0.19)
	_motion.tween_callback(_reveal_letter)
	_motion.tween_property(fold, "rotation:x", 0.0, 0.46)
	_motion.parallel().tween_property(leaf, "position:y", 0.034, 0.46)
	_motion.parallel().tween_property(fold, "position:y", 0.038, 0.46)
	_motion.tween_callback(_finish_letter)


func _reveal_letter() -> void:
	_address.hide()
	$Desk/Letter/Paper.show()
	$Desk/Letter/Fold.show()


func _finish_letter() -> void:
	opener.get_node("Model").position.y = 0.0
	_reveal_letter()
	letter_opened = true
	letter_caption.text = _copy.letter
	kit_letter_read.emit()
	_instruct()


func _sign_cover() -> void:
	var nib: Node3D = pen.get_node("Model")
	_held = null
	letter_caption.text = ""
	if reduced_motion:
		nib.position.y = 0.0
		_finish_signing()
		return
	_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_motion.tween_property(nib, "global_position", cover.to_global(Vector3(-0.190, 0.023, 0.066)), 0.26)
	_motion.parallel().tween_property(nib, "global_rotation", Vector3(0.04, cover.rotation.y, -0.18), 0.26)
	_motion.tween_property(nib, "global_position", cover.to_global(Vector3(-0.018, 0.024, 0.066)), 0.42)
	_motion.tween_callback(_signature.show)
	_motion.tween_property(nib, "position", Vector3.ZERO, 0.20)
	_motion.parallel().tween_property(nib, "rotation", Vector3.ZERO, 0.20)
	_motion.tween_callback(_finish_signing)


func _finish_signing() -> void:
	signed = true
	_signature.show()
	focus_marker.hide()
	hint.text = _copy.signed
	ready_for_burlington_house.emit()


func _instruct() -> void:
	if _held in _cards:
		hint.text = _copy.slot
	elif _held == opener:
		hint.text = _copy.knife
	elif _held == pen:
		hint.text = _copy.cover
	elif placed.size() < 3:
		hint.text = _copy.place
	elif not letter_opened:
		hint.text = _copy.slit
	else:
		hint.text = _copy.pen


func _refresh_summary() -> void:
	_stance_note.text = _copy[astro_weight]
	if placed.size() == 3:
		var mean := weighted_summary(astro_weight)
		var nearer := "einstein" if absf(mean - EINSTEIN) < absf(mean - NEWTONIAN) else "newton"
		_result.text = _copy.result % ["%.2f" % mean, _copy[nearer]]


func _print_on(parent: Node3D, content: String, at: Vector3, size: int) -> Label3D:
	var label := Label3D.new()
	label.font = _font
	label.text = content
	label.font_size = size
	label.pixel_size = 0.00046
	label.modulate = Color("#332a23")
	label.outline_size = 0
	label.shaded = true
	label.rotation.x = -PI / 2
	parent.add_child(label)
	label.position = at
	return label


func _ink_line(index: int) -> Node3D:
	var start := Vector3((index - 1) * 0.162, 0.0024, -0.027)
	var end := Vector3(0, 0.0024, 0.031)
	var delta := end - start
	var line := Node3D.new()
	line.name = "Line%d" % index
	summary.get_node("Ink").add_child(line)
	line.position = start
	line.rotation.y = atan2(-delta.x, -delta.z)
	var brush := BoxMesh.new()
	brush.size = Vector3(0.0023, 0.0004, delta.length())
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("#352a23")
	brush.material = ink
	var stroke := MeshInstance3D.new()
	stroke.mesh = brush
	line.add_child(stroke)
	stroke.position.z = -delta.length() / 2.0
	line.hide()
	return line
