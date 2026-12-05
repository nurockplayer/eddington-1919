extends Node3D

signal stance_recorded(record: Dictionary)
signal instrument_inspected(aperture_inches: int)

enum PlateSet { CORTIE, ASTROGRAPH }

# Historical results from Dyson, Eddington & Davidson (1920), §§22–25.
const CORTIE_DEFLECTION := 1.98
const CORTIE_PROBABLE_ERROR := 0.12
const ASTROGRAPH_DEFLECTION := 0.93
# Reconstruction only. The 0.93″ reduction has no reliable historical error bar.
const ASSUMED_ASTROGRAPH_PROBABLE_ERROR := 0.12
const WEIGHT_TRAVEL := 0.44

var astro_weight := 0.0
var plate_set := PlateSet.CORTIE
var july := false
var ledger_record: Dictionary = {}

var _dragging := false
var _drag_offset := 0.0
@onready var _negative := $Lightbox/Negative.material_override as ShaderMaterial
@onready var _camera: Camera3D = $Seat
@onready var _register: StaticBody3D = $Register


func _ready() -> void:
	_show_plate()
	_show_ledger()


func combined_measurement() -> Vector2:
	# Probable error is 0.67449 sigma. The shared factor cancels in the
	# weighted mean and converts the combined error back to probable error.
	var cortie_precision := 1.0 / (CORTIE_PROBABLE_ERROR ** 2.0)
	var astro_precision := astro_weight / (ASSUMED_ASTROGRAPH_PROBABLE_ERROR ** 2.0)
	var total := cortie_precision + astro_precision
	var deflection := (cortie_precision * CORTIE_DEFLECTION
		+ astro_precision * ASTROGRAPH_DEFLECTION) / total
	return Vector2(deflection, 1.0 / sqrt(total))


func methodological_stance() -> StringName:
	if astro_weight == 0.0:
		return &"rigorous_exclusion"
	if astro_weight == 1.0:
		return &"all_plates_equal"
	return &"partial_weight"


func set_astro_weight(value: float) -> void:
	astro_weight = clampf(value, 0.0, 1.0)
	_show_ledger()


func _show_ledger() -> void:
	var weight := $Register/Weight as StaticBody3D
	weight.position.x = lerpf(-WEIGHT_TRAVEL, WEIGHT_TRAVEL, astro_weight)
	weight.force_update_transform()
	var result := combined_measurement()
	$Calculation.text = ("Astrograph weight     %.2f\nCombined deflection     %.3f″\n"
		+ "Probable error     ±%.3f″") % [astro_weight, result.x, result.y]
	var action := "Give the astrograph partial weight"
	if astro_weight == 0.0:
		action = "Set aside the astrograph"
	elif astro_weight == 1.0:
		action = "Give both series equal weight"
	$Stance.text = action + "\nBoth sets stay in the archive."
	$File/Stamp.text = "FILE FOR BURLINGTON HOUSE  [ENTER]"
	if ledger_record.get("astro_weight") == astro_weight:
		$File/Stamp.text = "FILED FOR BURLINGTON HOUSE"


func _record_stance() -> void:
	var result := combined_measurement()
	ledger_record = {
		"astro_weight": astro_weight,
		"stance": methodological_stance(),
		"deflection_arcsec": result.x,
		"probable_error_arcsec": result.y,
	}
	_show_ledger()
	stance_recorded.emit(ledger_record.duplicate())


func _select_plate(selected: PlateSet) -> void:
	plate_set = selected
	_show_plate()
	instrument_inspected.emit(4 if selected == PlateSet.CORTIE else 13)


func _blink_plate() -> void:
	july = not july
	_show_plate()


func _show_plate() -> void:
	var astrograph := plate_set == PlateSet.ASTROGRAPH
	_negative.set_shader_parameter("astrograph", astrograph)
	_negative.set_shader_parameter("july", july)
	var exposure := "July comparison" if july else "May eclipse"
	var optics := "13-in Astrograph" if astrograph else "4-in Cortie"
	$Lightbox/Exposure.text = "%s  ·  %s" % [optics, exposure]
	var detail := "Sharp star images"
	if astrograph:
		detail = "Sharp again · same focus setting" if july else "Diffuse star images · scale uncertain"
	$Lightbox/FocusNote.text = detail


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: _select_plate(PlateSet.CORTIE)
			KEY_2: _select_plate(PlateSet.ASTROGRAPH)
			KEY_SPACE: _blink_plate()
			KEY_LEFT: set_astro_weight(snappedf(astro_weight - 0.05, 0.05))
			KEY_RIGHT: set_astro_weight(snappedf(astro_weight + 0.05, 0.05))
			KEY_ENTER, KEY_KP_ENTER: _record_stance()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed and _press_object(event.position)
	elif event is InputEventMouseMotion and _dragging:
		_move_weight(event.position)


func _press_object(screen_position: Vector2) -> bool:
	var origin := _camera.project_ray_origin(screen_position)
	var direction := _camera.project_ray_normal(screen_position)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + direction * 6.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return false
	match hit.collider.name:
		&"Cortie": _select_plate(PlateSet.CORTIE)
		&"Astrograph": _select_plate(PlateSet.ASTROGRAPH)
		&"Lightbox": _blink_plate()
		&"File": _record_stance()
		&"Register":
			_drag_offset = 0.0
			_move_weight(screen_position)
			return true
		&"Weight":
			var grip_x := lerpf(-WEIGHT_TRAVEL, WEIGHT_TRAVEL, astro_weight)
			_drag_offset = grip_x - _register.to_local(_rail_hit(screen_position)).x
			return true
	return false


func _move_weight(screen_position: Vector2) -> void:
	var hit: Variant = _rail_hit(screen_position)
	if hit != null:
		var x := _register.to_local(hit).x + _drag_offset
		set_astro_weight(inverse_lerp(-WEIGHT_TRAVEL, WEIGHT_TRAVEL, x))


func _rail_hit(screen_position: Vector2) -> Variant:
	var rail := Plane(Vector3.UP, _register.global_position.y + 0.075)
	return rail.intersects_ray(_camera.project_ray_origin(screen_position),
		_camera.project_ray_normal(screen_position))
