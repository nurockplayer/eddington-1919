extends Node3D

const Cinema := preload("res://v3/core/rendering/cinema_rig.gd")

enum Shot { WIDE, DETAIL, THREE_QUARTER }

const ARM_LENGTH := 0.60
const FRONT := Vector3(0.0, 0.38, 1.0)
const DETAIL := Vector3(0.22, 0.43, 0.896)
const THREE_QUARTER := Vector3(0.82, 0.48, 1.0)

@onready var _camera: Camera3D = $Camera
@onready var _key: SpotLight3D = $WorkingLight
@onready var _bounce: OmniLight3D = $Bounce
@onready var _turntable: Node3D = $Turntable
@onready var _placement: Node3D = $Turntable/Placement
var bounds: AABB


func _ready() -> void:
	Cinema.configure_lights(_key, $SkyFill, Cinema.WORKING_KELVIN, Cinema.WORKING_STRENGTH,
		Cinema.SKY_KELVIN, 0.35)
	Cinema.configure_bounce(_bounce)


func load_model(path: String) -> Error:
	var model: Node
	if path.get_extension().to_lower() == "glb":
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var result := document.append_from_file(path, state)
		if result != OK:
			return result
		model = document.generate_scene(state)
	else:
		var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
		if scene == null:
			return ERR_CANT_OPEN
		model = scene.instantiate()
	if not model is Node3D:
		if model != null:
			model.free()
		return ERR_INVALID_DATA
	_turntable.rotation.y = 0.0
	_placement.position = Vector3.ZERO
	for previous: Node in _placement.get_children():
		previous.free()
	_placement.add_child(model)
	var meshes := _placement.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		model.free()
		return ERR_INVALID_DATA

	var stage_inverse := global_transform.affine_inverse()
	var lowest := Vector3(INF, INF, INF)
	var highest := -lowest
	for instance: MeshInstance3D in meshes:
		var transform_to_stage := stage_inverse * instance.global_transform
		for surface: int in range(instance.mesh.get_surface_count()):
			for vertex: Vector3 in instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var point := transform_to_stage * vertex
				lowest = lowest.min(point)
				highest = highest.max(point)
	bounds = AABB(lowest, highest - lowest)
	var center := bounds.get_center()
	var shift := Vector3(-center.x, -bounds.position.y, -center.z)
	_placement.position = shift
	bounds.position += shift

	# Preserve descendants and transforms when a model carries its own lighting or camera.
	for kind: String in ["Light3D", "Camera3D"]:
		for embedded: Node3D in _placement.find_children("*", kind, true, false):
			if embedded is Camera3D and embedded.get_viewport() != _camera.get_viewport():
				continue
			var anchor := Node3D.new()
			anchor.transform = embedded.transform
			embedded.replace_by(anchor)
			anchor.name = embedded.name
			embedded.free()

	_fit_light_pool()
	pose(Shot.WIDE)
	return OK


func _fit_light_pool() -> void:
	var center := bounds.get_center()
	var diagonal := bounds.size.length()
	var light_distance := maxf(0.38, diagonal * 0.95)
	_key.position = center + Vector3(-0.46, 0.86, -0.25).normalized() * light_distance
	_key.look_at(to_global(center * 0.5))
	# Project the rotating bounds' farthest top edge along the key's rays to the floor.
	var height := _key.position.y
	var radius := Vector2(bounds.size.x, bounds.size.z).length() * 0.5
	var throw := (radius + Vector2(_key.position.x, _key.position.z).length()) \
		* height / (height - bounds.size.y)
	_key.spot_range = maxf(Cinema.WORKING_RANGE, Vector2(height, throw).length() * 1.05)
	var scale_to_model := maxf(1.0, diagonal / 0.50)
	_bounce.position = Vector3(0.225, 0.275, -0.065) * scale_to_model
	_bounce.omni_range = Cinema.BOUNCE_RANGE * scale_to_model


func pose(shot: Shot) -> void:
	var direction := FRONT
	match shot:
		Shot.DETAIL: direction = DETAIL
		Shot.THREE_QUARTER: direction = THREE_QUARTER
	direction = direction.normalized()
	var radius := bounds.size.length() * 0.5
	_camera.fov = 30.0 if shot == Shot.THREE_QUARTER else 35.0
	# A sphere around the bounds keeps the whole model in frame through a full revolution.
	var distance := maxf(0.80, radius / sin(deg_to_rad(_camera.fov * 0.4)))
	if shot == Shot.DETAIL:
		distance = ARM_LENGTH + bounds.size.dot(direction.abs()) * 0.5
		var diameter := rad_to_deg(2.0 * asin(minf(radius / distance, 1.0)))
		_camera.fov = clampf(diameter * 1.23, 10.0, 38.0)
	var target := bounds.get_center()
	_camera.position = target + direction * distance
	_camera.look_at(to_global(target))
	# Include the full rotating bounds and keep some floor behind the model in view.
	_camera.near = maxf(0.001, (distance - radius) * 0.5)
	_camera.far = distance + radius + maxf(5.0, distance * 2.0)


func turntable(turns: float) -> void:
	_turntable.rotation.y = turns * TAU
