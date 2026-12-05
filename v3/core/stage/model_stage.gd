extends Node3D

const Cinema := preload("res://v3/core/rendering/cinema_rig.gd")

enum Shot { WIDE, DETAIL, THREE_QUARTER }

const ARM_LENGTH := 0.60
const FRONT := Vector3(0.0, 0.38, 1.0)
const THREE_QUARTER := Vector3(0.82, 0.48, 1.0)

@onready var _camera: Camera3D = $Camera
@onready var _key: SpotLight3D = $WorkingLight
@onready var _turntable: Node3D = $Turntable
@onready var _placement: Node3D = $Turntable/Placement
var bounds: AABB


func _ready() -> void:
	var world: WorldEnvironment = $WorldEnvironment
	world.camera_attributes = Cinema.apply(world.environment, Cinema.Tier.HIGH)
	world.environment.volumetric_fog_enabled = false
	world.environment.glow_enabled = false
	Cinema.configure_lights(_key, $SkyFill, Cinema.WORKING_KELVIN, Cinema.WORKING_STRENGTH,
		Cinema.SKY_KELVIN, 0.08)


func load_model(path: String) -> Error:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var result := document.append_from_file(path, state)
	if result != OK:
		return result
	var model := document.generate_scene(state)
	if model == null:
		return ERR_INVALID_DATA
	_placement.add_child(model)
	var meshes := _placement.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		model.free()
		return ERR_INVALID_DATA

	var stage_inverse := global_transform.affine_inverse()
	for index: int in range(meshes.size()):
		var mesh := meshes[index] as MeshInstance3D
		var mesh_bounds := (stage_inverse * mesh.global_transform) * mesh.get_aabb()
		bounds = mesh_bounds if index == 0 else bounds.merge(mesh_bounds)
	var center := bounds.get_center()
	var shift := Vector3(-center.x, -bounds.position.y, -center.z)
	_placement.position = shift
	bounds.position += shift

	# Preserve descendants and transforms when a GLB includes its own lighting or camera.
	for kind: String in ["Light3D", "Camera3D"]:
		for embedded: Node3D in _placement.find_children("*", kind, true, false):
			var anchor := Node3D.new()
			anchor.transform = embedded.transform
			embedded.replace_by(anchor)
			anchor.name = embedded.name
			embedded.free()

	center = bounds.get_center()
	var diagonal := bounds.size.length()
	var light_distance := maxf(0.38, diagonal * 0.775)
	_key.position = center + Vector3(-0.60, 0.74, 0.36).normalized() * light_distance
	# Cover the model's bounding sphere with room for attenuation at its edge.
	_key.spot_range = maxf(5.0, light_distance + diagonal * 0.55)
	_key.look_at(to_global(center * 0.7))
	pose(Shot.WIDE)
	return OK


func pose(shot: Shot) -> void:
	var direction := (THREE_QUARTER if shot == Shot.THREE_QUARTER else FRONT).normalized()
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


func turntable(turns: float) -> void:
	_turntable.rotation.y = turns * TAU
