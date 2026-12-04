extends Node3D

signal eclipse_centered(setting_steps: int)
signal comparison_measured(reference_steps: int, difference_steps: int, limb_arcsec: float)

const Rig := preload("res://slice3d/scripts/bench_rig.gd")
const Instrument := preload("res://slice3d/scripts/instrument.gd")
const GlassPlate := preload("res://slice3d/scripts/glass_plate.gd")
const FIXTURE := "res://slice3d/assets/plates/principe_oxford.json"
const STARTING_ERROR_STEPS := 8
const FIELD_RADIUS_PX := 21.0

var _instrument: Instrument
var _oxford: Texture2D
var _oxford_centroids: PackedVector2Array
var _eye_pick: Area3D
var _reference_uv: Vector2
var _step_uv: Vector2
var _eclipse_center: int
var distance_solar_radii: float
var _graduation_px: float
var _px_per_local_arcsec: float
var _eclipse_steps: int
var _reference_measured := false

@onready var _reticle := $Reticle as MeshInstance3D
@onready var _field := _reticle.material_override as ShaderMaterial
@onready var _camera := get_parent() as Camera3D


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
	_field.set_shader_parameter("star_centers", _plate_centroids(data.eclipse_centroids_px, span))
	_oxford = oxford.get_density_texture()
	_oxford_centroids = _plate_centroids(data.reference_centroids_px, span)

	_instrument = instrument
	_eye_pick = instrument.get_node("Eyepiece/Pick")
	_instrument.set_blink_armed(false)
	_instrument.turn_drum(_eclipse_center - STARTING_ERROR_STEPS)
	_update_sample()
	_instrument.drum_clicked.connect(_on_drum_clicked)
	_instrument.thrown.connect(_on_thrown)
	rig.pose_requested.connect(_on_pose_requested)
	rig.pose_reached.connect(_on_pose_reached)
	get_viewport().size_changed.connect(_fit_field)


func _plate_centroids(positions: Array, span: float) -> PackedVector2Array:
	var centroids := PackedVector2Array()
	for point in positions:
		centroids.append(Vector2(point[0], point[1]) / span)
	return centroids


func _on_pose_requested(pose: StringName) -> void:
	hide()
	# At the ocular, the camera looks through the click target used to enter this pose.
	_eye_pick.collision_layer = 0 if pose == &"Eyepiece" else 1


func _on_pose_reached(pose: StringName) -> void:
	visible = pose == &"Eyepiece"
	if visible:
		_fit_field()


func _fit_field() -> void:
	var frame := get_viewport().get_visible_rect().size
	var center: Vector2 = _field.get_shader_parameter("field_center") * frame
	var radius: float = _field.get_shader_parameter("field_radius") * frame.y
	var depth := -_reticle.position.z
	# Project both points through the camera, with a pixel for the shader's half-pixel snap.
	var middle := _camera.to_local(_camera.project_position(center, depth))
	var edge := _camera.to_local(_camera.project_position(center + Vector2(radius + 1.0, 0.0), depth))
	var mesh := _reticle.mesh as QuadMesh
	var scale_xy := 2.0 * (edge.x - middle.x) / mesh.size.x
	_reticle.position = Vector3(middle.x, middle.y, -depth)
	_reticle.scale = Vector3(scale_xy, scale_xy, 1.0)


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
	_field.set_shader_parameter("star_centers", _oxford_centroids)
	# The plate kicks one division for the first Oxford frame. The reticle stays fixed.
	_field.set_shader_parameter("settle_uv", -_step_uv)
	RenderingServer.frame_post_draw.connect(_settle, CONNECT_ONE_SHOT)


func _settle() -> void:
	_field.set_shader_parameter("settle_uv", Vector2.ZERO)
