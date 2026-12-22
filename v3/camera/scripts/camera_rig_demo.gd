extends Node3D

const Presets := preload("res://v3/camera/data/act_camera_presets.gd")
const Rig := preload("res://v3/camera/scripts/cinema_camera_rig.gd")
const BRASS := Color("ad8b57")
const IRON := Color("383f47")
const SKY := Color("6084a9")

@onready var _rig: Rig = $CinemaCameraRig
@onready var _label: Label = $Overlay/Controls
@onready var _set: Node3D = $Set

var _shots: Array[Array] = []
var _act := -1
var _shot := 0


func _ready() -> void:
	for act_index in Presets.ACTS.size():
		var poses := Presets.for_act(act_index)
		_shots.append(poses.keys())
		for pose_name: StringName in poses:
			_rig.register_pose(pose_name, poses[pose_name])
	_select_act(0)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			_select_act(event.keycode - KEY_1)
		elif event.keycode == KEY_R:
			_rig.reduced_motion = not _rig.reduced_motion
			_update_label()


func _select_act(act_index: int) -> void:
	if act_index == _act:
		_shot = (_shot + 1) % _shots[_act].size()
	else:
		_act = act_index
		_shot = 0
		_stage_act()
	_rig.transition_to(_shots[_act][_shot])
	_update_label()


func _update_label() -> void:
	var motion := "On" if _rig.reduced_motion else "Off"
	_label.text = "%s\n1–5  Select act / cycle shot     R  Reduced motion: %s" % [_shots[_act][_shot], motion]


func _stage_act() -> void:
	for child in _set.get_children():
		child.queue_free()
	match _act:
		0:
			_cylinder(Vector3(-0.29, 1.03, 0), 0.22, 0.12, BRASS)
			_cylinder(Vector3(-0.29, 1.15, 0), 0.065, 0.16, BRASS)
			_box(Vector3(0.42, 2.52, -4), Vector3(0.60, 3.0, 0.06), SKY)
		1:
			_box(Vector3(-0.29, 1.06, 0), Vector3(0.24, 0.18, 0.20), BRASS)
			_cylinder(Vector3(0.40, 1.64, -2.83), 0.53, 0.10, BRASS, PI / 2.0)
			_cylinder(Vector3(0.40, 1.64, -2.76), 0.46, 0.03, SKY, PI / 2.0)
		2:
			_cylinder(Vector3(-0.30, 1.08, -0.94), 0.13, 2.0, IRON, PI / 2.0)
			_box(Vector3(-0.30, 1.06, 0.08), Vector3(0.31, 0.28, 0.14), BRASS)
			_cylinder(Vector3(0.68, 2.84, -5), 0.20, 0.03, SKY, PI / 2.0)
		3:
			_cylinder(Vector3(-0.32, 1.04, 0), 0.15, 0.22, IRON, PI / 2.0)
			_cylinder(Vector3(0.10, 1.13, 0.03), 0.073, 0.18, BRASS, PI / 2.0)
			_cylinder(Vector3(0.10, 1.13, 0.126), 0.052, 0.01, IRON, PI / 2.0)
			_box(Vector3(0.14, 1.68, -4), Vector3(1.02, 1.15, 0.06), SKY)
		4:
			_box(Vector3(-0.30, 1.10, 0.04), Vector3(0.32, 0.27, 0.34), IRON)
			_cylinder(Vector3(-0.30, 1.12, -0.19), 0.084, 0.16, BRASS, PI / 2.0)
			_box(Vector3(0.05, 1.62, -4), Vector3(2.45, 1.55, 0.06), SKY)


func _box(center: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_prop(mesh, center, color, 0.0)


func _cylinder(center: Vector3, radius: float, height: float, color: Color, tilt := 0.0) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	_prop(mesh, center, color, tilt)


func _prop(mesh: PrimitiveMesh, center: Vector3, color: Color, tilt: float) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	var prop := MeshInstance3D.new()
	prop.mesh = mesh
	prop.position = center
	prop.rotation.x = tilt
	_set.add_child(prop)
