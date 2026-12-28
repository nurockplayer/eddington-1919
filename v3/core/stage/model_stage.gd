extends Node3D

const Cinema := preload("res://v3/core/rendering/cinema_rig.gd")

enum Shot { WIDE, DETAIL, THREE_QUARTER }

const ARM_LENGTH := 0.60
const FRONT := Vector3(0.0, 0.38, 1.0)
const DETAIL := Vector3(0.22, 0.43, 0.896)
const THREE_QUARTER := Vector3(0.82, 0.48, 1.0)
const KEY_DIRECTION := Vector3(-0.46, 0.86, -0.25)
const MARKER_KEY_DIRECTION := Vector3(-0.46, 0.86, 0.25)
const BOUNCE_POSITION := Vector3(0.225, 0.275, -0.065)
# Lamp dimensions measured in the accepted bench stage, in metres.
const BENCH_DIAGONAL := 0.517
const BENCH_KEY_HEIGHT := 0.543
const BENCH_KEY_SIZE := 0.062

@onready var _camera: Camera3D = $Camera
@onready var _night: Environment = _camera.environment
@onready var _room: Environment = $WorldEnvironment.environment
@onready var _key: SpotLight3D = $WorkingLight
@onready var _bounce: OmniLight3D = $Bounce
@onready var _ground: MeshInstance3D = $Ground
@onready var _room_floor := _ground.get_active_material(0).duplicate() as BaseMaterial3D
@onready var _turntable: Node3D = $Turntable
@onready var _placement: Node3D = $Turntable/Placement
var bounds: AABB
var focus_markers: Array[Node3D] = []


func _ready() -> void:
	Cinema.configure_lights(_key, $SkyFill, Cinema.WORKING_KELVIN, Cinema.WORKING_STRENGTH,
		Cinema.SKY_KELVIN, 0.35)
	Cinema.configure_bounce(_bounce)
	_room_floor.disable_ambient_light = true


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
	focus_markers.clear()
	_placement.add_child(model)
	var meshes := _placement.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		model.free()
		return ERR_INVALID_DATA

	var stage_inverse := global_transform.affine_inverse()
	var lowest := Vector3(INF, INF, INF)
	var highest := -lowest
	var has_standard_metal := false
	for instance: MeshInstance3D in meshes:
		var transform_to_stage := stage_inverse * instance.global_transform
		for surface: int in range(instance.mesh.get_surface_count()):
			var material := instance.get_active_material(surface)
			if material is BaseMaterial3D and material.metallic > 0.0:
				has_standard_metal = true
			for vertex: Vector3 in instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var point := transform_to_stage * vertex
				lowest = lowest.min(point)
				highest = highest.max(point)
	for node: Node3D in _placement.find_children("*", "Node3D", true, false):
		if node.name == &"stage_ground":
			lowest.y = (stage_inverse * node.global_position).y
		elif node is Marker3D or (node.get_class() == "Node3D" and String(node.name).ends_with("_focus")):
			# Marker3D exports as an ordinary named transform in glTF.
			focus_markers.append(node)
	bounds = AABB(lowest, highest - lowest)
	var center := bounds.get_center()
	var shift := Vector3(-center.x, -bounds.position.y, -center.z)
	_placement.position = shift
	bounds.position += shift
	# Forward+ uses the active camera environment for the stage sky lighting.
	_camera.environment = _room if has_standard_metal else _night
	_ground.material_override = _room_floor if has_standard_metal else null
	if has_standard_metal:
		# Keep the stage lamps as the light source for standard non-metal surfaces.
		for instance: MeshInstance3D in meshes:
			for surface: int in range(instance.mesh.get_surface_count()):
				var material := instance.get_active_material(surface) as BaseMaterial3D
				if material != null and material.metallic == 0.0 and not material.disable_ambient_light:
					var stage_material := material.duplicate() as BaseMaterial3D
					stage_material.disable_ambient_light = true
					if instance.material_override != null:
						instance.material_override = stage_material
					else:
						instance.set_surface_override_material(surface, stage_material)

	# Preserve descendants and transforms when a model carries its own lighting or camera.
	for kind: String in ["Light3D", "Camera3D"]:
		for embedded: Node3D in _placement.find_children("*", kind, true, false):
			if embedded is Camera3D and embedded.get_viewport() != _camera.get_viewport():
				if embedded.environment == null and embedded.get_world_3d() == _camera.get_world_3d():
					embedded.environment = _camera.environment
				continue
			var anchor := Node3D.new()
			anchor.transform = embedded.transform
			embedded.replace_by(anchor)
			anchor.name = embedded.name
			embedded.free()

	pose(Shot.WIDE)
	return OK


func _fit_light_pool() -> void:
	var center := bounds.get_center()
	var diagonal := bounds.size.length()
	var light_distance := maxf(0.38, diagonal * 0.95)
	_key.position = center + KEY_DIRECTION.normalized() * light_distance
	_key.look_at(to_global(center * 0.5), global_basis.y)
	# Project the rotating bounds' farthest top edge along the key's rays to the floor.
	var height := _key.position.y
	var radius := Vector2(bounds.size.x, bounds.size.z).length() * 0.5
	var throw := (radius + Vector2(_key.position.x, _key.position.z).length()) \
		* height / (height - bounds.size.y)
	_key.spot_range = maxf(Cinema.WORKING_RANGE, Vector2(height, throw).length() * 1.05)
	var scale_to_model := maxf(1.0, diagonal / 0.50)
	_bounce.position = BOUNCE_POSITION * scale_to_model
	_bounce.omni_range = Cinema.BOUNCE_RANGE * scale_to_model
	_set_light_scale(maxf(1.0, height / BENCH_KEY_HEIGHT), maxf(1.0, diagonal / BENCH_DIAGONAL))


func _set_light_scale(key_scale: float, bounce_scale: float) -> void:
	# Match Godot's distance^(-attenuation) falloff for a proportionally larger pool.
	_key.light_energy = Cinema.WORKING_STRENGTH * pow(key_scale, _key.spot_attenuation)
	_key.light_size = BENCH_KEY_SIZE * key_scale
	_bounce.light_energy = 0.21 * pow(bounce_scale, _bounce.omni_attenuation)


func pose(shot: Shot, focus_index := 0) -> void:
	var direction := FRONT
	match shot:
		Shot.DETAIL: direction = DETAIL
		Shot.THREE_QUARTER: direction = THREE_QUARTER
	direction = direction.normalized()
	var radius := bounds.size.length() * 0.5
	var target := bounds.get_center()
	var marked_detail := shot == Shot.DETAIL and not focus_markers.is_empty()
	_camera.fov = 30.0 if shot == Shot.THREE_QUARTER else 35.0
	var distance := 0.0
	if marked_detail:
		var marker := focus_markers[focus_index]
		target = to_local(marker.global_position)
		var axes := (global_basis.inverse() * marker.global_basis).orthonormalized()
		var heading := Vector3(axes.z.x, 0, axes.z.z)
		if heading.is_zero_approx():
			heading = Vector3(-axes.x.z, 0, axes.x.x)
		var yaw := Basis.looking_at(-heading.normalized())
		# Keep the authored side and enough elevation for the entire shot to see the floor.
		var pitch := clampf(asin(axes.z.y), deg_to_rad(23.0), deg_to_rad(80.0))
		direction = yaw.z * cos(pitch) + Vector3.UP * sin(pitch)
		var extras: Dictionary = marker.get_meta(&"extras", {})
		distance = float(marker.get_meta(&"stage_distance", extras.get("stage_distance", ARM_LENGTH)))
		_camera.fov = 38.0
		_key.position = target + yaw * MARKER_KEY_DIRECTION.normalized() * 0.49
		_key.look_at(to_global(target - Vector3.UP * 0.124), global_basis.y)
		_key.spot_range = 1.092
		_bounce.position = target + yaw * Vector3(0.232, 0.160, -0.067)
		_bounce.omni_range = 0.485
		_set_light_scale(1.0, 1.0)
	elif shot == Shot.DETAIL:
		distance = ARM_LENGTH + bounds.size.dot(direction.abs()) * 0.5
		var diameter := rad_to_deg(2.0 * asin(minf(radius / distance, 1.0)))
		_camera.fov = clampf(diameter * 1.23, 10.0, 38.0)
	else:
		distance = _framing_distance(direction)
	if not marked_detail:
		_fit_light_pool()
	_camera.position = target + direction * distance
	_camera.look_at(to_global(target), global_basis.y)
	_camera.near = 0.02 if marked_detail else maxf(0.001, (distance - radius) * 0.5)
	_camera.far = distance + radius + maxf(5.0, distance * 2.0)
	_fit_floor()


func _framing_distance(direction: Vector3) -> float:
	var frame := _camera.get_viewport().get_visible_rect().size
	var view := Basis.looking_at(-direction)
	var slope := tan(deg_to_rad(_camera.fov * 0.5)) / 1.12
	var radius := Vector2(bounds.size.x, bounds.size.z).length() * 0.5
	var distance := 0.80
	# Keep the cylinder swept by the rotating bounds inside the side, top and bottom planes.
	for axis: Vector3 in [view.x * frame.y / frame.x, view.y, -view.y]:
		var limit := direction + axis / slope
		var extent := radius * Vector2(limit.x, limit.z).length() + bounds.size.y * 0.5 * absf(limit.y)
		distance = maxf(distance, extent)
	return distance


func _fit_floor() -> void:
	var frame := _camera.get_viewport().get_visible_rect().size
	var inverse := global_basis.inverse()
	var half := (_ground.mesh as PlaneMesh).size * 0.5
	var floor_scale := 1.0
	for corner: Vector2 in [Vector2.ZERO, Vector2(frame.x, 0), Vector2(0, frame.y), frame]:
		var ray := inverse * _camera.project_ray_normal(corner)
		var hit := _camera.position - ray * (_camera.position.y / ray.y)
		var depth := -_camera.to_local(to_global(hit)).z
		_camera.far = maxf(_camera.far, depth * 1.02)
		_camera.near = minf(_camera.near, depth * 0.98)
		floor_scale = maxf(floor_scale, 1.02 * maxf(absf(hit.x) / half.x, absf(hit.z) / half.y))
	_ground.scale = Vector3(floor_scale, 1.0, floor_scale)


func turntable(turns: float) -> void:
	_turntable.rotation.y = turns * TAU
