extends Node3D

signal eclipse_centered(setting_steps: int)
signal comparison_measured(reference_steps: int, difference_steps: int, limb_arcsec: float)

const Rig := preload("res://slice3d/scripts/bench_rig.gd")
const Instrument := preload("res://slice3d/scripts/instrument.gd")
const GlassPlate := preload("res://slice3d/scripts/glass_plate.gd")
const FIXTURE := "res://slice3d/assets/plates/principe_oxford.json"
const INITIAL_STEPS := -8
const FIELD_RADIUS_PX := 23.0

var _instrument: Instrument
var _oxford: Texture2D
var _reference_uv: Vector2
var _step_uv: Vector2
var _eclipse_center: int
var distance_solar_radii: float
var _graduation_px: float
var _px_per_local_arcsec: float
var _eclipse_steps: int
var _reference_measured := false

@onready var _field := $Reticle.material_override as ShaderMaterial


func configure(rig: Rig, instrument: Instrument, eclipse: GlassPlate, oxford: GlassPlate) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var star: Dictionary = data.star_a
	var calibration: Dictionary = data.calibration
	var index := int(star.index)
	var axis := Vector2(star.radial_axis_xy[0], star.radial_axis_xy[1])
	var reference := Vector2(data.reference_centroids_px[index][0],
		data.reference_centroids_px[index][1])
	var eclipsed := Vector2(data.eclipse_centroids_px[index][0], data.eclipse_centroids_px[index][1])
	var span: float = calibration.plate_span_px
	var graduation: float = calibration.graduation_px
	# Oxford defines the carriage zero. Each drum division scans one calibrated radial step.
	_reference_uv = reference / span
	_step_uv = axis * graduation / span
	_eclipse_center = roundi((eclipsed - reference).dot(axis) / graduation)
	distance_solar_radii = star.distance_solar_radii
	_graduation_px = graduation
	_px_per_local_arcsec = calibration.px_per_local_arcsec
	_field.set_shader_parameter("field_radius_uv", FIELD_RADIUS_PX / span)
	_field.set_shader_parameter("negative", eclipse.get_density_texture())
	_oxford = oxford.get_density_texture()

	_instrument = instrument
	_instrument.set_blink_armed(false)
	_instrument.turn_drum(INITIAL_STEPS)
	_update_sample()
	_instrument.drum_clicked.connect(_on_drum_clicked)
	_instrument.thrown.connect(_on_thrown)
	rig.pose_requested.connect(func(_pose: StringName) -> void: hide())
	rig.pose_reached.connect(func(pose: StringName) -> void: visible = pose == &"Eyepiece")


func _update_sample() -> void:
	_field.set_shader_parameter("sample_center_uv", _reference_uv + _step_uv * _instrument.setting_steps)


func _on_drum_clicked(_applied_steps: int) -> void:
	_update_sample()
	if not is_visible_in_tree() or _reference_measured:
		return
	var steps := _instrument.setting_steps
	if _instrument.blink_state:
		if steps == 0:
			_reference_measured = true
			var difference := _eclipse_steps - steps
			var limb_arcsec := difference * _graduation_px * distance_solar_radii / _px_per_local_arcsec
			comparison_measured.emit(steps, difference, limb_arcsec)
	elif not _instrument.blink_armed and steps == _eclipse_center:
		_instrument.set_blink_armed(true)
		eclipse_centered.emit(steps)


func _on_thrown(_blinked: bool) -> void:
	_eclipse_steps = _instrument.setting_steps
	_instrument.set_blink_armed(false)
	_field.set_shader_parameter("negative", _oxford)
	# The plate kicks one division for the first Oxford frame. The reticle stays fixed.
	_field.set_shader_parameter("settle_uv", -_step_uv)
	RenderingServer.frame_post_draw.connect(_settle, CONNECT_ONE_SHOT)


func _settle() -> void:
	_field.set_shader_parameter("settle_uv", Vector2.ZERO)
