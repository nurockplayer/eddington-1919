extends Node3D

signal seated(plate: Node3D)

const GlassPlate := preload("res://slice3d/scripts/glass_plate.gd")
# The leading edge clears the mouths of both guides before the plate drops.
const ENTRY_Z := 0.165

var _seated_plate: GlassPlate

@onready var landing: Marker3D = $Seat


func get_seated_plate() -> GlassPlate:
	if is_instance_valid(_seated_plate) and _seated_plate.get_parent() == self:
		return _seated_plate
	return null


func seat(plate: GlassPlate) -> Tween:
	_seated_plate = null
	var entry := landing.position + Vector3(0.0, 0.0, ENTRY_Z)
	var raised := entry + Vector3.UP * 0.026
	var motion := plate.begin_move(self, Tween.EASE_IN_OUT)
	motion.tween_property(plate, "transform", Transform3D(Basis.IDENTITY, raised), 0.28)
	motion.tween_property(plate, "position", entry, 0.12)
	motion.tween_property(plate, "position", landing.position, 0.24)
	motion.tween_callback(_finish_seat.bind(plate))
	return motion


func _finish_seat(plate: GlassPlate) -> void:
	_seated_plate = plate
	plate.set_backlit(true)
	if $SeatFoley.stream != null:
		$SeatFoley.play()
	seated.emit(plate)
