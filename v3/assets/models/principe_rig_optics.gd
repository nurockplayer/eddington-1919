extends Node3D

const REFLECTION := preload("res://v3/assets/models/principe_rig_reflection.gdshader")
const CELL_LAYER := 1 << 19
const MIRROR_RADIUS := 0.2032
const TRACKING_RATE := TAU / (2.0 * 86164.0905)

@onready var cell := find_child("mirror_cell", true, false) as Node3D
@onready var mirror := find_child("mirror_surface", true, false) as MeshInstance3D
@onready var pinion := find_child("drive_pinion", true, false) as Node3D
@onready var mid_totality_cell := cell.quaternion
@onready var mid_totality_pinion := pinion.quaternion

var reflection_view := SubViewport.new()
var reflected_camera := Camera3D.new()
var source_environment: Environment


func _ready() -> void:
	for part in cell.get_children():
		if part is MeshInstance3D:
			part.layers = CELL_LAYER
	reflection_view.world_3d = get_world_3d()
	reflection_view.size = Vector2i(768, 768)
	reflection_view.use_hdr_2d = true
	reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(reflection_view)
	reflection_view.add_child(reflected_camera)
	reflected_camera.make_current()

	var silver := ShaderMaterial.new()
	silver.shader = REFLECTION
	silver.set_shader_parameter("reflection", reflection_view.get_texture())
	mirror.material_override = silver


## Drive time follows the scene's observing clock, with zero at mid-totality.
func set_clock_elapsed(seconds_from_mid_totality: float) -> void:
	var angle := -seconds_from_mid_totality * TRACKING_RATE
	cell.quaternion = mid_totality_cell * Quaternion(Vector3.UP, angle)
	pinion.quaternion = mid_totality_pinion * Quaternion(Vector3.UP, -angle * 90.0 / 32.0)


func _process(_delta: float) -> void:
	var viewer := get_viewport().get_camera_3d()
	var face := mirror.to_global(Vector3(0.0, 0.00025, 0.0))
	var normal := mirror.global_basis.y.normalized()
	if viewer == null or not mirror.is_visible_in_tree():
		reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var eye := viewer.get_camera_transform().origin - face
	var plane_distance := eye.dot(normal)
	if plane_distance <= 0.0:
		reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	var right := mirror.global_basis.x.normalized()
	var up := mirror.global_basis.z.normalized()
	var reflected_origin := face + eye.bounce(normal)
	reflected_camera.global_transform = Transform3D(Basis(right, up, -normal), reflected_origin)
	# The glass bounds define an off-axis camera whose near plane is the glass itself.
	var offset := -Vector2(eye.dot(right), eye.dot(up))
	reflected_camera.set_frustum(2.0 * MIRROR_RADIUS, offset, plane_distance, viewer.far)
	reflected_camera.cull_mask = viewer.cull_mask & ~CELL_LAYER

	var environment := viewer.environment if viewer.environment else get_world_3d().environment
	if environment != source_environment:
		source_environment = environment
		# Apply the active camera's tonemapping only once, after compositing the reflected view.
		reflected_camera.environment = environment.duplicate() if environment else null
		if reflected_camera.environment:
			reflected_camera.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			reflected_camera.environment.tonemap_exposure = 1.0
			reflected_camera.environment.glow_enabled = false

	reflection_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
