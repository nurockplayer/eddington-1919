extends Node3D

signal expedition_split_confirmed

const TIN := preload("res://v3/acts/madeira_harbor/assets/plate_canister.glb")
const TAG := preload("res://v3/acts/madeira_harbor/assets/chronometer_tag.glb")
const HIT_LAYER := 2
const LOOSE := 2
const REGISTER_TRAVEL := 0.245
const INK := Color("#302921")

@export var reduced_motion := false:
	set(value):
		reduced_motion = value
		if is_node_ready():
			_water.set_shader_parameter("motion", not value)

@onready var _water: ShaderMaterial = $Water.material_override
@onready var _seat: Camera3D = $Seat
@onready var _ruler: Node3D = $Ruler
@onready var _ruler_rest := _ruler.position
@onready var _crates: Array[Node3D] = [$Sobral, $Principe]

var _owners: Array[int] = [LOOSE, LOOSE, LOOSE, LOOSE]
var _cargo: Array[Node3D] = []
var _selected := -1
var _inspected := false
var _signed := false
var _dragging := false
var _grip := 0.0
var _ruler_tween: Tween
var _instruction: Label3D
var _tally: Label3D


func _ready() -> void:
	var settings := ConfigFile.new()
	settings.load(GameSettings.settings_path())
	reduced_motion = reduced_motion or GameSettings.reduced_motion \
		or bool(settings.get_value("ui", "reduced_motion", false)) \
		or OS.get_cmdline_user_args().has("--reduced-motion")
	_water.set_shader_parameter("motion", not reduced_motion)

	_hotspot($Chart, Vector3(0, 0.004, 0), Vector3(1.13, 0.012, 0.67), &"chart")
	_hotspot(_ruler, Vector3(0, 0.014, 0), Vector3(0.48, 0.040, 0.108), &"ruler")
	for i in range(_crates.size()):
		var crate := _crates[i]
		_hotspot(crate, Vector3(0, 0.021, 0), Vector3(0.34, 0.02, 0.31), &"crate", i)
		var nameplate := crate.get_node("Titled shipping ticket/Ticket stock") as MeshInstance3D
		var bounds := nameplate.get_aabb()
		_hotspot(nameplate, bounds.get_center(), bounds.size, &"crate", i)
		for j in range(2):
			var reserve: Node3D = (TIN if j == 0 else TAG).instantiate()
			$Cargo.add_child(reserve)
			reserve.position = crate.position + Vector3(-0.065 + j * 0.133, 0.032, -0.068)

	for i in range(_owners.size()):
		var is_tin := i < 2
		var piece: Node3D = (TIN if is_tin else TAG).instantiate()
		$Cargo.add_child(piece)
		_cargo.append(piece)
		_hotspot(piece, Vector3(0, 0.031 if is_tin else 0.008, 0),
			Vector3(0.064, 0.067 if is_tin else 0.025, 0.068), &"cargo", i)
		_inscription(self, str(i + 1), Vector3(0.522 + i * 0.149, 0.778, 0.157), 25, Color("#d1b996"))
	_place_cargo()

	_inscription($Chart, "SOUTH ATLANTIC", Vector3(0, 0.009, -0.295), 51)
	_inscription($Chart, "TOTAL ECLIPSE   ·   29 MAY 1919", Vector3(0, 0.009, -0.258), 29)
	_inscription($Chart, "SOBRAL  ·  BRAZIL", Vector3(-0.359, 0.009, 0.026), 27)
	_inscription($Chart, "PRÍNCIPE", Vector3(0.358, 0.009, 0.018), 28)
	_inscription($Chart, "WEST AFRICA", Vector3(0.363, 0.009, 0.043), 23)
	_inscription($Chart, "PATH OF TOTALITY", Vector3(-0.015, 0.009, -0.110), 24)
	_inscription(self, "│  SIGN HERE", Vector3(-0.151, 0.789, 0.180), 24)
	_inscription($Orders, "DEPARTURE ORDERS   ·   FUNCHAL, MARCH 1919", Vector3(0, 0.004, -0.090), 36)
	_inscription($Orders, "Reconstructed working copy   ·   Spare tins / chronometer tags", Vector3(0, 0.004, -0.058), 25)
	_instruction = _inscription($Orders, "", Vector3(0, 0.004, -0.015), 34)
	_tally = _inscription($Orders, "", Vector3(0, 0.004, 0.034), 32)
	_inscription($Orders, "ANSELM  →  BRAZIL, MARCH     ·     PORTUGAL  →  PRÍNCIPE, 9 APRIL", Vector3(0, 0.004, 0.070), 26)
	_inscription($Orders, "Crommelin & Davidson                                    Eddington & Cottingham", Vector3(0, 0.004, 0.095), 23)
	_update_orders()


## Rows are Sobral, Príncipe and loose cargo. Each row lists tins, then tags.
func manifest() -> Array:
	var totals := [[1, 1], [1, 1], [0, 0]]
	for i in range(_owners.size()):
		totals[_owners[i]][int(i >= 2)] += 1
	return totals


func _unhandled_input(event: InputEvent) -> void:
	if _signed:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_inspect()
			KEY_1, KEY_2, KEY_3, KEY_4:
				_select(event.keycode - KEY_1)
			KEY_S:
				_assign(0)
			KEY_P:
				_assign(1)
			KEY_RIGHT:
				_sign_off()
			KEY_ESCAPE:
				_select(_selected)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pick(event.position)
		elif _dragging:
			_dragging = false
			if _travel(event.position) >= REGISTER_TRAVEL - 0.02:
				_sign_off()
			else:
				_set_ruler(0.0)
	elif event is InputEventMouseMotion and _dragging and not reduced_motion:
		_ruler.position.x = _ruler_rest.x + _travel(event.position)


func _pick(at: Vector2) -> void:
	var from := _seat.project_ray_origin(at)
	var to := from + _seat.project_ray_normal(at) * 5.0
	var query := PhysicsRayQueryParameters3D.create(from, to, HIT_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var body: StaticBody3D = hit.collider
	match body.get_meta(&"action"):
		&"chart":
			_inspect()
		&"ruler":
			if _can_sign():
				if _ruler_tween:
					_ruler_tween.kill()
				_grip = at.x - (_ruler.position.x - _ruler_rest.x) / REGISTER_TRAVEL * _screen_span()
				_dragging = true
		&"cargo":
			_select(body.get_meta(&"index"))
		&"crate":
			_assign(body.get_meta(&"index"))


func _inspect() -> void:
	_inspected = true
	$Chart/DysonNote.show()
	_update_orders()


func _select(index: int) -> void:
	if not _inspected:
		return
	_selected = -1 if index == _selected else index
	_place_cargo()
	_update_orders()


func _assign(crate: int) -> void:
	if _selected == -1:
		return
	_owners[_selected] = crate
	_select(_selected)


func _place_cargo() -> void:
	for i in range(_cargo.size()):
		var owner := _owners[i]
		var at := Vector3(0.522 + i * 0.149, 0.775, 0.090)
		if owner != LOOSE:
			at = _crates[owner].position + Vector3(-0.064 + (i % 2) * 0.128, 0.032,
				-0.006 if i < 2 else 0.067)
		at.y += 0.022 if i == _selected else 0.0
		_cargo[i].position = at


func _can_sign() -> bool:
	return _inspected and not _owners.has(LOOSE) and not _signed


func _sign_off() -> void:
	if not _can_sign():
		return
	_signed = true
	_dragging = false
	_selected = -1
	_place_cargo()
	_set_ruler(REGISTER_TRAVEL)
	_update_orders()
	$AnselmWhistle.play()
	get_tree().create_timer(0.68).timeout.connect($PortugalWhistle.play)
	expedition_split_confirmed.emit()


func _screen_span() -> float:
	var start := _seat.unproject_position(to_global(_ruler_rest))
	var end := _seat.unproject_position(to_global(_ruler_rest + Vector3.RIGHT * REGISTER_TRAVEL))
	return end.x - start.x


func _travel(at: Vector2) -> float:
	return clampf((at.x - _grip) / _screen_span(), 0.0, 1.0) * REGISTER_TRAVEL


func _set_ruler(travel: float) -> void:
	if _ruler_tween:
		_ruler_tween.kill()
	if reduced_motion:
		_ruler.position.x = _ruler_rest.x + travel
	else:
		_ruler_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_ruler_tween.tween_property(_ruler, "position:x", _ruler_rest.x + travel, 0.18)


func _update_orders() -> void:
	var counts := manifest()
	_tally.text = "SOBRAL  %d / %d    ·    PRÍNCIPE  %d / %d    ·    LOOSE  %d / %d" % (
		counts[0] + counts[1] + counts[2])
	if _signed:
		_instruction.text = "Signed. Both expedition reserves entered."
	elif not _inspected:
		_instruction.text = "Inspect the chart. Click it or press Enter."
	elif _selected != -1:
		_instruction.text = "Allocate %s %d. Click a crate or press S / P." % [
			"tin" if _selected < 2 else "tag", _selected + 1]
	elif _can_sign():
		_instruction.text = "Slide the ruler right to sign, or press →."
	else:
		_instruction.text = "Pick a tin or tag (1–4), then a crate (S / P)."


func _hotspot(parent: Node3D, at: Vector3, size: Vector3, action: StringName, index := 0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = HIT_LAYER
	body.collision_mask = 0
	body.position = at
	body.set_meta(&"action", action)
	body.set_meta(&"index", index)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)


func _inscription(parent: Node3D, text: String, at: Vector3, size: int, color := INK) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.outline_size = 0
	label.pixel_size = 0.00060
	label.position = at
	label.rotation.x = -PI / 2.0
	label.modulate = color
	parent.add_child(label)
	return label
