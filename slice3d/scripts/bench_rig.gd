extends Node3D

signal pose_requested(pose_name: StringName)
signal pose_reached(pose_name: StringName)

const DOLLY_SECONDS := 0.6

@onready var _camera := $Camera3D as Camera3D
@onready var _focus := _camera.attributes as CameraAttributesPractical

var _dolly: Tween


func move_to(pose_name: StringName) -> Tween:
	var pose := $Poses.get_node(NodePath(pose_name)) as Marker3D
	if _dolly:
		_dolly.kill()
	_clear_focus()

	_dolly = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_dolly.tween_property(_camera, "transform", pose.transform, DOLLY_SECONDS)
	_dolly.tween_property(_camera, "fov", pose.get_meta("fov"), DOLLY_SECONDS)
	var distance: float = pose.get_meta("focus_distance", 0.0)
	if distance > 0.0:
		_dolly.tween_method(_pull_focus.bind(distance), 0.0, 1.0, DOLLY_SECONDS).set_trans(Tween.TRANS_LINEAR)
		_dolly.chain().tween_callback(_clear_focus)
	_dolly.finished.connect(pose_reached.emit.bind(pose_name))
	pose_requested.emit(pose_name)
	return _dolly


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
