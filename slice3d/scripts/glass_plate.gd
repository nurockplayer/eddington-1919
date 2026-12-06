extends Node3D

signal picked_up(plate: Node3D)

enum PlateKind { PRINCIPE, OXFORD }

const PRINCIPE_TEXTURE := preload("res://slice3d/assets/plates/principe.png")
const OXFORD_TEXTURE := preload("res://slice3d/assets/plates/oxford.png")

@export var plate_kind: PlateKind = PlateKind.PRINCIPE

var backlight_energy := 0.10
var _motion: Tween

@onready var glass_face: ShaderMaterial = $Glass.top_material
@onready var emulsion_face: ShaderMaterial = $Glass.bottom_material


func _ready() -> void:
	var density := get_density_texture()
	glass_face.set_shader_parameter("negative", density)
	emulsion_face.set_shader_parameter("negative", density)
	set_backlit(false)


func get_density_texture() -> Texture2D:
	return PRINCIPE_TEXTURE if plate_kind == PlateKind.PRINCIPE else OXFORD_TEXTURE


func pick_up(grip: Node3D) -> Tween:
	set_backlit(false)
	var motion := begin_move(grip, Tween.EASE_OUT)
	if $LiftFoley.stream != null:
		$LiftFoley.play()
	motion.tween_property(self, "transform", Transform3D.IDENTITY, 0.32)
	motion.tween_callback(picked_up.emit.bind(self))
	return motion


func begin_move(parent: Node3D, ease: Tween.EaseType) -> Tween:
	if _motion:
		_motion.kill()
	reparent(parent)
	_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(ease)
	return _motion


func set_backlit(lit: bool) -> void:
	glass_face.set_shader_parameter("backlight", backlight_energy if lit else 0.0)
