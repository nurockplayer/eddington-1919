extends Node3D

signal eclipse_centered(setting_steps: int)
signal eclipse_uncentered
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
var _lever_arm: MeshInstance3D
var _lever_head: MeshInstance3D
var _reference_uv: Vector2
var _step_uv: Vector2
var _eclipse_center: int
var plate_w := false
var distance_solar_radii: float
var _graduation_px: float
var _px_per_local_arcsec: float
var _eclipse_steps: int
var _reference_measured := false
var _at_eyepiece := false

@onready var _reticle := $Reticle as MeshInstance3D
@onready var _field := _reticle.material_override as ShaderMaterial
@onready var _camera := get_parent() as Camera3D
@onready var _surround := _camera.get_node("FocusSurround").material_override as ShaderMaterial


func _ready() -> void:
	set_process(false)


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
	var eclipse_centroids := _plate_centroids(data.eclipse_centroids_px, span)
	if plate_w:
		# Calibrate Star A and the drum together so the historic shift still lands on division 15.
		var ratio: float = data.plate_w_limb_shift_arcsec / data.limb_shift_arcsec
		eclipsed = reference.lerp(eclipsed, ratio)
		eclipse_centroids[index] = eclipsed / span
		graduation *= ratio
	# Oxford defines the carriage zero. Each drum division scans one calibrated radial step.
	_reference_uv = reference / span
	_step_uv = axis * graduation / span
	_eclipse_center = roundi((eclipsed - reference).dot(axis) / graduation)
	distance_solar_radii = star.distance_solar_radii
	_graduation_px = graduation
	_px_per_local_arcsec = calibration.px_per_local_arcsec
	_field.set_shader_parameter("field_radius_uv", FIELD_RADIUS_PX / span)
	_field.set_shader_parameter("star_a", index)
	_field.set_shader_parameter("negative", eclipse.get_density_texture())
	_field.set_shader_parameter("star_centers", eclipse_centroids)
	_oxford = oxford.get_density_texture()
	_oxford_centroids = _plate_centroids(data.reference_centroids_px, span)

	_instrument = instrument
	_eye_pick = instrument.get_node("Eyepiece/Pick")
	_lever_arm = instrument.get_node("BlinkLever/Arm")
	_lever_head = instrument.get_node("BlinkLever/ThumbRest")
	_project_eye_cup(instrument.get_node("Eyepiece/EyeCup"))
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
	_at_eyepiece = false
	visible = pose == &"Eyepiece"
	_reticle.transparency = 1.0
	_field.render_priority = _surround.render_priority + 1
	set_process(visible)
	_lever_arm.show()
	_lever_head.show()
	# At the ocular, the camera looks through the click target used to enter this pose.
	_eye_pick.collision_layer = 0 if pose == &"Eyepiece" else 1


func _on_pose_reached(pose: StringName) -> void:
	set_process(false)
	_at_eyepiece = pose == &"Eyepiece"
	visible = _at_eyepiece
	if _at_eyepiece:
		_reticle.transparency = 0.0
		_field.render_priority = 0
		# The projection replaces these meshes in the defocused bench image.
		_lever_arm.hide()
		_lever_head.hide()
		_fit_field()


func _process(_delta: float) -> void:
	if _instrument == null:
		return
	var pull: float = _surround.get_shader_parameter("pull")
	# Blend over the surround until arrival restores the original opaque draw.
	_reticle.transparency = 1.0 - 0.99 * smoothstep(0.60, 1.0, pull)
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
	if _at_eyepiece:
		_project_lever()


func _project_eye_cup(cup: MeshInstance3D) -> void:
	var surface := cup.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV]
	var eye := cup.get_aabb().end.x + 0.022
	var profile := PackedFloat32Array()
	for i in vertices.size():
		if uv[i].x == 0.0:
			var point := vertices[i]
			profile.append(Vector2(point.y, point.z).length() / (eye - point.x))
	# Project the exposed bevel and lip coaxially around the magnified field.
	var scale := 0.393 / profile[3]
	_surround.set_shader_parameter("cup_bevel", Vector2(profile[5], profile[4]) * scale)
	_surround.set_shader_parameter("cup_radius", profile[3] * scale)


func _project_lever() -> void:
	var frame := get_viewport().get_visible_rect().size
	var center := frame * 0.5
	var head_px := _camera.unproject_position(_lever_head.global_position)
	var radius := _lever_head.get_aabb().size.z * 0.5
	var rim_px := _camera.unproject_position(_lever_head.global_position + _camera.global_basis.y * radius)
	var base := _lever_arm.get_aabb().get_center()
	base.y = _lever_arm.get_aabb().position.y
	_surround.set_shader_parameter("lever_head", (head_px - center) / frame.y)
	_surround.set_shader_parameter("lever_radius", head_px.distance_to(rim_px) / frame.y)
	_surround.set_shader_parameter("lever_base", (_camera.unproject_position(_lever_arm.to_global(base)) - center) / frame.y)


func _update_sample() -> void:
	_field.set_shader_parameter("sample_center_uv", _reference_uv + _step_uv * _instrument.setting_steps)


func _on_drum_clicked(_applied_steps: int) -> void:
	_update_sample()
	if not _at_eyepiece or not is_visible_in_tree() or _reference_measured:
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
	elif plate_w and _instrument.blink_armed and steps != _eclipse_center:
		_instrument.set_blink_armed(false)
		eclipse_uncentered.emit()


func _on_thrown(_blinked: bool) -> void:
	_eclipse_steps = _instrument.setting_steps
	_instrument.set_blink_armed(false)
	_field.set_shader_parameter("negative", _oxford)
	_field.set_shader_parameter("star_centers", _oxford_centroids)
	_project_lever()
	# The plate kicks one division for the first Oxford frame. The reticle stays fixed.
	_field.set_shader_parameter("settle_uv", -_step_uv)
	RenderingServer.frame_post_draw.connect(_settle, CONNECT_ONE_SHOT)


func _settle() -> void:
	_field.set_shader_parameter("settle_uv", Vector2.ZERO)
