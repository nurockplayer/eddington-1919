extends Node3D

signal slide_projected(site: String)
signal epilogue_reached

const Settings = preload("res://scripts/settings.gd")
const NEGATIVES: Array[Texture2D] = [
	preload("res://v3/acts/act5_london/assets/principe.png"),
	preload("res://v3/acts/act5_london/assets/sobral.png"),
]
const PRINCIPE := 0
const SOBRAL := 1
const PRINCIPE_EXPOSED := 1 << PRINCIPE
const SOBRAL_EXPOSED := 1 << SOBRAL
const BOTH_EXPOSED := PRINCIPE_EXPOSED | SOBRAL_EXPOSED
const SLIDE_LAYER := 1 << 19
const CEILING := 9.81
const EPILOGUE_EYE := Vector3(0, 14.7, 3.7)

var reduced_motion := false
var principe_available := true
var current_slide := -1
var epilogue_complete := false
var slide_tween: Tween
var crane_tween: Tween
var _exposed := 0
var _closing := false
var _desk_positions: Array[Transform3D] = []
var _seat: Transform3D

@onready var _camera: Camera3D = $Camera
@onready var _slides: Array[Area3D] = [$Slides/Principe, $Slides/Sobral]
@onready var _slot: Marker3D = $Lantern/CarrierSlot
@onready var _optic: Marker3D = $Lantern/OpticalCentre
@onready var _beam: SpotLight3D = $ProjectorBeam
@onready var _window_dust: GPUParticles3D = $WindowDust
@onready var _beam_dust: GPUParticles3D = $ProjectorBeam/BeamDust
@onready var _screen: ShaderMaterial = $Screen.material_override
@onready var _sky: ShaderMaterial = $Cosmos/Sky.material_override
@onready var _mass: MeshInstance3D = $Cosmos/SolarMass


func _ready() -> void:
	if get_tree().current_scene == self:
		Settings.load_settings()
		reduced_motion = Settings.reduced_motion
	_seat = _camera.transform
	if not principe_available:
		_slides[PRINCIPE].hide()
		_slides[PRINCIPE].collision_layer = 0
	for plate in _slides:
		_desk_positions.append(plate.global_transform)
	for light: SpotLight3D in $Windows.get_children():
		light.look_at(light.global_position + Vector3(9.7, -5.27, -3.4))
	var window: SpotLight3D = $Windows/WestMiddle
	_window_dust.global_transform = window.global_transform.translated(-window.global_basis.z * 4.7)
	_window_dust.emitting = not reduced_motion
	_beam.look_at_from_position(_optic.global_position, $Screen.global_position)
	_screen.set_shader_parameter("optical_origin", _optic.global_position)
	_screen.set_shader_parameter("optical_axis", -_beam.global_basis.z)
	_sky.set_shader_parameter("solar_mass", _mass.global_position)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _closing:
			return
		var start := _camera.project_ray_origin(event.position)
		var end := start + _camera.project_ray_normal(event.position) * 3.0
		var query := PhysicsRayQueryParameters3D.create(start, end, SLIDE_LAYER)
		query.collide_with_areas = true
		query.collide_with_bodies = false
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit:
			insert_slide(_slides.find(hit.collider))
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1, KEY_2]:
		insert_slide(PRINCIPE if event.keycode == KEY_1 else SOBRAL)
	elif event.is_action_pressed("dlg_advance"):
		advance_projection()


func advance_projection() -> void:
	if principe_available and not (_exposed & PRINCIPE_EXPOSED):
		insert_slide(PRINCIPE)
	elif not (_exposed & SOBRAL_EXPOSED):
		insert_slide(SOBRAL)
	else:
		advance_to_epilogue()


func insert_slide(index: int) -> bool:
	if (index == PRINCIPE and not principe_available) or _closing or index == current_slide \
			or (slide_tween != null and slide_tween.is_running()):
		return false
	var old := current_slide
	var incoming := _slides[index]
	current_slide = index
	_set_shutter(false)
	if reduced_motion:
		if old >= 0:
			_slides[old].global_transform = _desk_positions[old]
		incoming.global_transform = _slot.global_transform
		_expose(index)
		return true

	var seated := _slot.global_transform
	var outside := seated.translated(seated.basis.x * 0.23)
	slide_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if old >= 0:
		slide_tween.tween_property(_slides[old], "global_transform", outside, 0.16)
		slide_tween.tween_property(_slides[old], "global_transform", _desk_positions[old], 0.23)
	slide_tween.tween_property(incoming, "global_transform", outside, 0.27)
	slide_tween.tween_property(incoming, "global_transform", seated, 0.19)
	slide_tween.tween_callback(_expose.bind(index))
	return true


func _expose(index: int) -> void:
	_screen.set_shader_parameter("negative", NEGATIVES[index])
	$Lantern/Shutter.play()
	_exposed |= 1 << index
	_set_shutter(true)
	slide_projected.emit("principe" if index == PRINCIPE else "sobral_4in")


func _set_shutter(open: bool) -> void:
	_screen.set_shader_parameter("aperture", 1.0 if open else 0.0)
	_beam.visible = open
	_beam_dust.emitting = open and not reduced_motion


func advance_to_epilogue() -> bool:
	var required := BOTH_EXPOSED if principe_available else SOBRAL_EXPOSED
	if _closing or _exposed != required or (slide_tween != null and slide_tween.is_running()):
		return false
	_closing = true
	$Cosmos.show()
	if reduced_motion:
		_crane_pose(1.0)
		_finish_epilogue()
		return true
	crane_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	crane_tween.tween_method(_crane_pose, 0.0, 1.0, 5.6)
	crane_tween.tween_callback(_finish_epilogue)
	return true


func _finish_epilogue() -> void:
	epilogue_complete = true
	epilogue_reached.emit()


func _crane_pose(progress: float) -> void:
	_camera.position = _seat.origin.lerp(EPILOGUE_EYE, progress)
	var end_pitch := atan2(_mass.position.y - EPILOGUE_EYE.y, EPILOGUE_EYE.z - _mass.position.z)
	var pitch := lerpf(_seat.basis.get_euler().x, end_pitch, progress)
	pitch += 0.78 * smoothstep(0.0, 0.40, progress) * (1.0 - smoothstep(0.60, 0.90, progress))
	_camera.rotation = Vector3(pitch, lerpf(_seat.basis.get_euler().y, 0.0, progress), 0.0)
	if _camera.position.y > CEILING:
		$RoomEnvironment.environment.volumetric_fog_enabled = false
	_sky.set_shader_parameter("exposure", smoothstep(0.64, 1.0, progress))
