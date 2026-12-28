extends Node3D

signal pose_requested(pose_name: StringName)
signal pose_reached(pose_name: StringName)

const DOLLY_SECONDS := 0.6

@onready var _camera := $Camera3D as Camera3D
@onready var _focus := _camera.attributes as CameraAttributesPractical
@onready var _surround := $Camera3D/FocusSurround as MeshInstance3D

var _dolly: Tween
var _settled := false


func move_to(pose_name: StringName) -> Tween:
	var pose := $Poses.get_node(NodePath(pose_name)) as Marker3D
	if _dolly:
		_dolly.kill()
	_clear_focus()

	_settled = false
	_dolly = create_tween()
	var distance: float = pose.get_meta("focus_distance", 0.0)
	_surround.visible = pose_name == &"Eyepiece"
	if _surround.visible:
		_fade_surround(0.0)
	_dolly.tween_method(_dolly_frame.bind(_camera.transform, _camera.fov, pose, distance),
		0.0, 1.0, DOLLY_SECONDS)
	pose_requested.emit(pose_name)
	return _dolly


func _dolly_frame(progress: float, start: Transform3D, start_fov: float, pose: Marker3D,
		distance: float) -> void:
	if _settled:
		return
	var eased: float = Tween.interpolate_value(0.0, 1.0, progress, 1.0,
		Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
	if _surround.visible:
		_fade_surround(eased)
	var target_fov: float = pose.get_meta("fov")
	var frame := start.interpolate_with(pose.transform, eased)
	# A frame that has reached the pose must accept that pose's controls.
	if frame.is_equal_approx(pose.transform):
		_settled = true
		_camera.transform = pose.transform
		_camera.fov = target_fov
		if _surround.visible:
			_fade_surround(1.0)
		_clear_focus()
		pose_reached.emit(pose.name)
		return

	_camera.transform = frame
	_camera.fov = lerpf(start_fov, target_fov, eased)
	if distance > 0.0:
		_pull_focus(progress, distance)


func _fade_surround(progress: float) -> void:
	(_surround.material_override as ShaderMaterial).set_shader_parameter("pull", progress)


func _pull_focus(progress: float, distance: float) -> void:
	var focal_plane := lerpf(distance * 0.45, distance, smoothstep(0.0, 1.0, progress))
	_focus.dof_blur_near_distance = focal_plane * 0.82
	_focus.dof_blur_far_distance = focal_plane * 1.18
	_focus.dof_blur_amount = 0.11 * sin(progress * PI)
	_focus.dof_blur_near_enabled = true
	_focus.dof_blur_far_enabled = true


func _clear_focus() -> void:
	_focus.dof_blur_near_enabled = false
	_focus.dof_blur_far_enabled = false
