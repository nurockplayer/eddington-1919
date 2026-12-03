@tool
extends Node3D
## Comparator mechanics. The shaft and carriage both use local +X.

signal drum_clicked(applied_steps: int)
signal thrown(state: bool)

const Model := preload("res://slice3d/assets/instrument/model.gd")
const DIVISIONS := 50
const PITCH_M := 0.00001 # 0.50 mm spindle lead / 50 divisions per turn.
const MAX_TURNS := 6
const MAX_STEPS := MAX_TURNS * DIVISIONS # ±3 mm of carriage travel.
const LEVER_DETENT := deg_to_rad(26.0)

var setting_steps: int:
	get:
		return _steps
var setting_m: float:
	get:
		return _steps * PITCH_M
var blink_state: bool:
	get:
		return _blink_state
var blink_armed: bool:
	get:
		return _blink_armed

var _steps := 0
var _blink_state := false
var _blink_armed := true
var _turn_counter: MeshInstance3D
var _tip_finish: ShaderMaterial

@onready var _carriage: Node3D = $Carriage
@onready var _drum: Node3D = $Drum
@onready var _lever: Node3D = $BlinkLever


func _ready() -> void:
	_turn_counter = Model.build(self, DIVISIONS, MAX_TURNS)
	_tip_finish = $BlinkLever/ThumbRest.material_override as ShaderMaterial


func turn_drum(steps: int) -> void:
	var applied := clampi(steps, -MAX_STEPS - _steps, MAX_STEPS - _steps)
	if applied == 0:
		return
	_steps += applied
	_carriage.position.x = setting_m
	_drum.rotation.x = TAU * float(_steps % DIVISIONS) / DIVISIONS
	# The fine scale reads 0–49 even below zero, so a negative fraction borrows a turn.
	var whole_turns := floori(float(_steps) / DIVISIONS)
	_turn_counter.rotation.x = TAU * whole_turns / (2 * MAX_TURNS + 1)
	drum_clicked.emit(applied)


func set_blink_armed(armed: bool) -> void:
	_blink_armed = armed
	_tip_finish.set_shader_parameter("detent_glint", float(armed))


func throw() -> void:
	if not _blink_armed:
		return
	_blink_state = not _blink_state
	_lever.rotation.z = -LEVER_DETENT if _blink_state else LEVER_DETENT
	thrown.emit(_blink_state)
