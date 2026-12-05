extends Node3D

signal light_observed

const G := 9.81
# This deliberately slowed ray makes the displacement readable on a tabletop.
const C_EFF := 3.8
const SPAN := 0.595
const PINHOLE := Vector3(-0.295, 0.19, 0.025)
const CABIN_TRAVEL := 0.157
const INK := Color("#281d12")

@export var desk_font: Font

@onready var camera: Camera3D = $SeatedView
@onready var cabin := find_child("Cabin") as Node3D
@onready var lever := find_child("Lever") as Node3D
@onready var letter := find_child("Letter") as Node3D
@onready var fold := find_child("Fold") as Node3D
@onready var wax_left := find_child("WaxLeft") as Node3D
@onready var wax_right := find_child("WaxRight") as Node3D

var accelerating := false
var letter_open := false
var lever_hit: Area3D
var letter_hit: Area3D
var spot := MeshInstance3D.new()
var note: Label3D
var box_motion: Tween
var letter_motion: Tween

var _reduced_motion := false
var _rest_height: float
var _box_pose := 0.0
var _ray := ImmediateMesh.new()
var _pose_label: Label3D
var _seal_origin_left: Vector3
var _seal_origin_right: Vector3


func _ready() -> void:
	if get_tree().current_scene == self:
		GameSettings.load_settings()
	_reduced_motion = GameSettings.reduced_motion
	camera.look_at(Vector3(-0.04, 0.29, 0.01))
	_rest_height = cabin.position.y
	_seal_origin_left = wax_left.position
	_seal_origin_right = wax_right.position
	lever_hit = _hitbox(lever, Vector3(0.079, 0.052, 0.01), Vector3(0.14, 0.15, 0.10))
	letter_hit = _hitbox(letter, Vector3(0, 0.019, 0.030), Vector3(0.46, 0.035, 0.23))

	_inscribe(self, "EINSTEIN'S ENCLOSED BOX", Vector3(-0.255, 0.065, 0.258), Vector3.ZERO, 0.016)
	_pose_label = _inscribe(self, "AT REST  ·  a = 0", Vector3(-0.255, 0.050, 0.258),
		Vector3.ZERO, 0.011)
	_inscribe(self, "RAY DEFLECTION ENLARGED", Vector3(-0.255, 0.037, 0.258),
		Vector3.ZERO, 0.008)
	_inscribe(cabin, "0", Vector3(0.327, 0.190, 0.054), Vector3(0, -PI / 4, 0), 0.016)
	_inscribe(cabin, "−12 cm", Vector3(0.327, 0.070, 0.054), Vector3(0, -PI / 4, 0), 0.011)

	_inscribe(fold, "BERLIN  ·  1915", Vector3(0, 0.0035, 0.083), Vector3(-PI / 2, 0, 0), 0.028)
	_inscribe(fold, "Cambridge Observatory", Vector3(0, 0.0035, 0.127),
		Vector3(-PI / 2, 0, 0), 0.021)
	_inscribe(fold, "EDDINGTON’S WORKING NOTE\nOn Einstein’s Berlin paper · 1915",
		Vector3(0, -0.0035, 0.162), Vector3(PI / 2, 0, 0), 0.021)
	_inscribe(fold, "Mercury: 43″ extra per century.", Vector3(0, -0.0035, 0.07),
		Vector3(PI / 2, 0, 0), 0.023)
	note = _inscribe(letter, "Starlight at the Sun’s limb: 1.75″.\nCompare an eclipse plate with\nthe same stars away from the Sun.",
		Vector3(0, 0.0035, -0.012), Vector3(-PI / 2, 0, 0), 0.022)
	note.hide()
	_inscribe(letter, "Reconstructed note", Vector3(0, 0.0035, 0.075),
		Vector3(-PI / 2, 0, 0), 0.015)

	var ray_material := StandardMaterial3D.new()
	ray_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ray_material.albedo_color = Color("#ffdb9a")
	var beam := MeshInstance3D.new()
	beam.mesh = _ray
	beam.material_override = ray_material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabin.add_child(beam)
	var bead := SphereMesh.new()
	bead.radius = 0.007
	bead.height = 0.014
	spot.mesh = bead
	spot.scale.x = 0.67
	spot.material_override = ray_material
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabin.add_child(spot)
	_pose_box(0)


func beam_y(x: float, acceleration: float) -> float:
	return -0.5 * acceleration * pow(x / C_EFF, 2)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_release_lever()
	elif (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_L, KEY_K]
			or event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X):
		_break_seal()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var start := camera.project_ray_origin(event.position)
		var ray := PhysicsRayQueryParameters3D.create(start, start + camera.project_ray_normal(event.position) * 4)
		ray.collide_with_areas = true
		ray.collide_with_bodies = false
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.get("collider") == lever_hit:
			_release_lever()
		elif hit.get("collider") == letter_hit:
			_break_seal()


func _release_lever() -> void:
	accelerating = not accelerating
	if accelerating:
		light_observed.emit()
	_pose_label.text = "ACCELERATING UPWARD  ·  a = g" if accelerating else "AT REST  ·  a = 0"
	var target := 1.0 if accelerating else 0.0
	if _reduced_motion:
		_pose_box(target)
		return
	if box_motion:
		box_motion.kill()
	box_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	box_motion.tween_method(_pose_box, _box_pose, target, 1.1)


func _pose_box(amount: float) -> void:
	_box_pose = amount
	cabin.position.y = _rest_height + CABIN_TRAVEL * amount
	lever.rotation.z = -0.67 * amount
	var acceleration := amount * G
	var end := PINHOLE + Vector3(SPAN, beam_y(SPAN, acceleration), 0)
	spot.position = end
	_ray.clear_surfaces()
	const SAMPLES := 40
	const SIDES := 8
	const RADIUS := 0.0024
	_ray.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for side in SIDES:
		for segment in SAMPLES + 1:
			var x := SPAN * float(segment) / SAMPLES
			var center := PINHOLE + Vector3(x, beam_y(x, acceleration), 0)
			var angle := TAU * float(side) / SIDES
			var next := TAU * float(side + 1) / SIDES
			var edge := center + Vector3(0, cos(angle), sin(angle)) * RADIUS
			var next_edge := center + Vector3(0, cos(next), sin(next)) * RADIUS
			# Repeated vertices join the strips without spanning the length of the ray.
			if segment == 0 and side > 0:
				_ray.surface_add_vertex(edge)
			_ray.surface_add_vertex(edge)
			_ray.surface_add_vertex(next_edge)
			if segment == SAMPLES and side < SIDES - 1:
				_ray.surface_add_vertex(next_edge)
	_ray.surface_end()


func _break_seal() -> void:
	if letter_open:
		return
	letter_open = true
	note.show()
	if _reduced_motion:
		_crack_wax(1)
		fold.rotation.x = -PI
		return
	letter_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	letter_motion.tween_method(_crack_wax, 0.0, 1.0, 0.23)
	letter_motion.tween_property(fold, "rotation:x", -PI, 0.76)


func _crack_wax(amount: float) -> void:
	var loft := sin(PI * amount) * 0.014 - 0.008 * amount
	wax_left.position = _seal_origin_left + Vector3(-0.070 * amount, loft, 0.029 * amount)
	wax_right.position = _seal_origin_right + Vector3(0.062 * amount, loft, 0.033 * amount)
	wax_left.rotation.y = -0.38 * amount
	wax_right.rotation.y = 0.49 * amount


func _hitbox(parent: Node3D, point: Vector3, size: Vector3) -> Area3D:
	var area := Area3D.new()
	area.position = point
	var bounds := BoxShape3D.new()
	bounds.size = size
	var shape := CollisionShape3D.new()
	shape.shape = bounds
	area.add_child(shape)
	parent.add_child(area)
	return area


func _inscribe(parent: Node3D, text: String, point: Vector3, angles: Vector3, size: float) -> Label3D:
	var label := Label3D.new()
	label.font = desk_font
	label.font_size = 56
	label.pixel_size = size / label.font_size
	label.modulate = INK
	label.outline_size = 0
	label.double_sided = false
	label.text = text
	label.position = point
	label.rotation = angles
	parent.add_child(label)
	return label
