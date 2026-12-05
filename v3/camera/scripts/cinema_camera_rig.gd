class_name CinemaCameraRig
extends Camera3D

const Pose := preload("res://v3/camera/scripts/camera_pose_3d.gd")
const SWAY_LIMIT := Vector2(deg_to_rad(1.2), deg_to_rad(0.8))

signal transition_started(from: StringName, to: StringName)
signal transition_finished(pose_name: StringName)

@export var reduced_motion := false:
	set(value):
		reduced_motion = value
		if value and is_node_ready():
			_mouse_offset = Vector2.ZERO
			_sway = Vector2.ZERO
			_trauma = 0.0
			if _target != null:
				_arrive()
			else:
				_apply_transform()

var current_pose: StringName

var _poses: Dictionary[StringName, Pose] = {}
var _optics: CameraAttributesPractical
var _base: Transform3D
var _from_transform: Transform3D
var _from_fov: float
var _from_focus: float
var _target: Pose
var _target_name: StringName
var _duration := 0.0
var _elapsed := 0.0
var _pull_duration := 0.0
var _focus_distance := 2.0
var _mouse_offset := Vector2.ZERO
var _sway := Vector2.ZERO
var _trauma := 0.0


func _ready() -> void:
	_base = transform
	_optics = attributes as CameraAttributesPractical
	_set_focus(_focus_distance, 0.0)


func register_pose(pose_name: StringName, pose: Pose) -> void:
	_poses[pose_name] = pose


## First placement cuts in. Later moves start from the current framing, even mid-dolly.
func transition_to(pose_name: StringName, duration_override: float = -1.0) -> void:
	assert(_poses.has(pose_name), "Unknown camera pose: %s" % pose_name)
	_target = _poses[pose_name]
	_target_name = pose_name
	_from_transform = _base
	_from_fov = fov
	_from_focus = _focus_distance
	_elapsed = 0.0
	_duration = _target.transition_duration if duration_override < 0.0 else clampf(duration_override, 0.4, 1.2)
	_pull_duration = 0.0
	if _target.focus_pull_duration > 0.0:
		_pull_duration = clampf(_target.focus_pull_duration, 0.4, minf(0.8, _duration))
	_set_focus(_focus_distance, 0.0)
	var cut := reduced_motion or current_pose.is_empty()
	transition_started.emit(current_pose, pose_name)
	if cut:
		_arrive()


func set_mouse_offset(offset: Vector2) -> void:
	if not reduced_motion:
		_mouse_offset = offset.clamp(-Vector2.ONE, Vector2.ONE)


func add_trauma(amount: float) -> void:
	if not reduced_motion:
		_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var viewport_rect := get_viewport().get_visible_rect()
		set_mouse_offset((event.position - viewport_rect.position) * 2.0 / viewport_rect.size - Vector2.ONE)


func _process(delta: float) -> void:
	if reduced_motion:
		return
	_sway = _sway.lerp(-_mouse_offset * SWAY_LIMIT, 1.0 - exp(-12.0 * delta))
	_trauma = move_toward(_trauma, 0.0, 3.0 * delta)
	if _target != null:
		_elapsed += delta
		if _elapsed >= _duration:
			_arrive()
			return
		var progress := _elapsed / _duration
		var weight := smoothstep(0.0, 1.0, progress)
		if _target.easing_curve != null:
			weight = clampf(_target.easing_curve.sample(progress), 0.0, 1.0)
		_base = _from_transform.interpolate_with(_target.transform, weight)
		fov = lerpf(_from_fov, _target.fov, weight)
		_update_pull()
	_apply_transform()


func _update_pull() -> void:
	# The transient ends as the dolly arrives, even when the dolly takes longer.
	var remaining := _duration - _elapsed
	if remaining < _pull_duration:
		var phase := 1.0 - remaining / _pull_duration
		var distance := lerpf(_from_focus, _target.focus_distance, smoothstep(0.0, 1.0, phase))
		var blur := sin(PI * phase) * minf(1.0, 1.0 / _target.aperture)
		_set_focus(distance, blur)


func _arrive() -> void:
	_base = _target.transform
	fov = _target.fov
	_set_focus(_target.focus_distance, 0.0)
	_apply_transform()
	current_pose = _target_name
	_target = null
	transition_finished.emit(current_pose)


func _apply_transform() -> void:
	var impulse := Vector2(sin(24.0 * _trauma), cos(31.0 * _trauma)) * _trauma * _trauma * SWAY_LIMIT * 0.3
	var angle := (_sway + impulse).clamp(-SWAY_LIMIT, SWAY_LIMIT)
	transform = _base * Transform3D(Basis.from_euler(Vector3(angle.y, angle.x, 0.0)), Vector3.ZERO)


func _set_focus(distance: float, blur: float) -> void:
	_focus_distance = maxf(distance, 0.04)
	var half_width := clampf(_focus_distance * 0.12, 0.01, 0.24)
	_optics.dof_blur_near_distance = _focus_distance - half_width
	_optics.dof_blur_far_distance = _focus_distance + half_width
	_optics.dof_blur_near_transition = maxf(_focus_distance * 0.25, 0.06)
	_optics.dof_blur_far_transition = _optics.dof_blur_near_transition
	_optics.dof_blur_near_enabled = blur > 0.0
	_optics.dof_blur_far_enabled = blur > 0.0
	_optics.dof_blur_amount = blur
