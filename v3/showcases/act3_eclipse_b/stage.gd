extends Node3D

const STORM_EYE := preload("storm_eye.gdshader")
const ATLANTIC := preload("atlantic.gdshader")
const WET_SURFACE := preload("wet_surface.gdshader")
const CANVAS := preload("canvas.gdshader")
const ASSETS := "res://v3/showcases/act3_eclipse_b/assets/"
const DURATION := 60.0

# Position, point of interest, vertical FOV, sequence time, shot name.
const SHOTS := [
	[Vector3(6.7, 3.1, 11.7), Vector3(0.8, 1.6, -6.2), 57.0, 0.0, "STORM FRONT"],
	[Vector3(2.55, 0.87, 4.0), Vector3(0.34, 1.95, -5.8), 48.0, 18.0, "BAILY’S BEADS"],
	[Vector3(1.95, 0.68, 5.05), Vector3(0.35, 2.50, -7.6), 50.0, 30.0, "TOTALITY"],
	[Vector3(-0.55, 1.02, 2.78), Vector3(-0.80, 2.18, -2.47), 46.0, 33.0, "GLASS PLATE"],
	[Vector3(7.1, -0.72, 6.7), Vector3(1.50, 2.45, -7.7), 57.0, 43.0, "THIRD CONTACT"],
]

var sun_direction := Vector3(0.138, 0.297, -0.945).normalized()
var load_error: Error = OK
var camera := Camera3D.new()
var environment := Environment.new()
var sky := ShaderMaterial.new()
var flash := OmniLight3D.new()
var plate: Node3D
var shutter: Node3D
var preset := 2
var elapsed := 30.0
var playing := false
var plate_loaded := false
var grid_visible := false
var exposure_age := 1.0
var exposure_made := false

var _brass: ShaderMaterial
var _deck: ShaderMaterial
var _sea: ShaderMaterial
var _key_light := DirectionalLight3D.new()
var _plate_rest: Vector3
var _shutter_rest: Vector3
var _plate_travel := 0.0
var _shutter_angle := 0.0


func _ready() -> void:
	var instrument := _asset("instrument")
	var platform := _asset("platform")
	_asset("promontory")
	if load_error != OK:
		set_process(false)
		return

	_build_environment()
	_build_water()
	_build_rain()
	plate = instrument.get_node("ExposurePlate")
	shutter = instrument.get_node("ShutterLever")
	_plate_rest = plate.position
	_shutter_rest = shutter.rotation

	for node in instrument.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var original := part.mesh.surface_get_material(0) as StandardMaterial3D
		if original.resource_name == "Machined Brass":
			if _brass == null:
				_brass = _wet_material(original, 0.88)
			part.material_override = _brass

	var boards := platform.get_node("Deck") as MeshInstance3D
	_deck = _wet_material(boards.mesh.surface_get_material(0) as StandardMaterial3D, 0.0)
	boards.material_override = _deck
	var fly := platform.get_node("CanvasFly") as MeshInstance3D
	var fly_source := fly.mesh.surface_get_material(0) as StandardMaterial3D
	var fabric := ShaderMaterial.new()
	fabric.shader = CANVAS
	fabric.set_shader_parameter("canvas_color", fly_source.albedo_texture)
	fabric.set_shader_parameter("canvas_normal", fly_source.normal_texture)
	fly.material_override = fabric

	flash.position = Vector3(-1.28, 1.52, 1.47)
	flash.omni_range = 7.0
	flash.light_color = Color(1.0, 0.82, 0.60)
	flash.light_energy = 0.0
	add_child(flash)

	camera.near = 0.075
	camera.far = 2800.0
	add_child(camera)
	camera.make_current()
	select_shot(preset)


func _asset(asset_name: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	var path := ASSETS + asset_name + ".glb"
	var result := document.append_from_file(path, state)
	if result != OK:
		load_error = result
		push_error("Cannot load %s (%s)" % [path, error_string(result)])
		return null
	var asset := document.generate_scene(state) as Node3D
	asset.name = asset_name
	add_child(asset)
	return asset


func _build_environment() -> void:
	sky.shader = STORM_EYE
	sky.set_shader_parameter("sun_direction", sun_direction)
	var dome := Sky.new()
	dome.radiance_size = Sky.RADIANCE_SIZE_128
	dome.process_mode = Sky.PROCESS_MODE_REALTIME
	dome.sky_material = sky
	environment.background_mode = Environment.BG_SKY
	environment.sky = dome
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.58, 0.70, 0.96)
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.glow_enabled = true
	environment.glow_intensity = 0.82
	environment.glow_strength = 0.91
	environment.glow_bloom = 0.025
	environment.glow_hdr_threshold = 1.05
	environment.ssr_enabled = true
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	_key_light.shadow_enabled = true
	_key_light.directional_shadow_max_distance = 42.0
	_key_light.light_angular_distance = 1.15
	add_child(_key_light)
	_key_light.look_at(-sun_direction)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-6.0, -142.0, 0.0)
	rim.light_color = Color(0.99, 0.44, 0.24)
	rim.light_energy = 0.45
	add_child(rim)
	var bounce := OmniLight3D.new()
	bounce.position = Vector3(0.45, 0.88, 3.9)
	bounce.light_color = Color(0.69, 0.79, 0.97)
	bounce.light_energy = 1.27
	bounce.omni_range = 7.5
	add_child(bounce)


func _build_water() -> void:
	var ocean := MeshInstance3D.new()
	ocean.name = "Atlantic"
	var surface := PlaneMesh.new()
	surface.size = Vector2(2900, 2900)
	surface.subdivide_width = 165
	surface.subdivide_depth = 165
	ocean.position.y = -10.9
	ocean.mesh = surface
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sea = ShaderMaterial.new()
	_sea.shader = ATLANTIC
	_sea.set_shader_parameter("sun_direction", sun_direction)
	ocean.material_override = _sea
	add_child(ocean)

func _build_rain() -> void:
	var drops := GPUParticles3D.new()
	drops.name = "Wind-driven Rain"
	drops.amount = 1200
	drops.lifetime = 0.92
	drops.preprocess = 0.92
	drops.position = Vector3(0.0, 5.7, 1.7)
	drops.visibility_aabb = AABB(Vector3(-18, -17, -18), Vector3(36, 24, 36))
	drops.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(12.0, 2.1, 11.0)
	fall.direction = Vector3(0.24, -1.0, -0.12).normalized()
	fall.spread = 5.0
	fall.initial_velocity_min = 12.0
	fall.initial_velocity_max = 17.0
	fall.gravity = Vector3(1.0, -6.2, 0.0)
	drops.process_material = fall
	var streak := BoxMesh.new()
	streak.size = Vector3(0.008, 0.29, 0.008)
	var water := StandardMaterial3D.new()
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.63, 0.75, 0.88, 0.25)
	streak.material = water
	drops.draw_pass_1 = streak
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)


func _wet_material(source: StandardMaterial3D, metal: float) -> ShaderMaterial:
	var wet := ShaderMaterial.new()
	wet.shader = WET_SURFACE
	wet.set_shader_parameter("wood_color", source.albedo_texture)
	wet.set_shader_parameter("wood_normal", source.normal_texture)
	wet.set_shader_parameter("surface_roughness", source.roughness_texture)
	wet.set_shader_parameter("sun_direction", sun_direction)
	wet.set_shader_parameter("metal", metal)
	return wet


func select_shot(index: int) -> void:
	preset = index
	playing = false
	var shot: Array = SHOTS[index]
	camera.position = shot[0]
	camera.look_at(shot[1])
	camera.fov = shot[2]
	sample_time(shot[3])


func sample_time(time: float) -> void:
	elapsed = clampf(time, 0.0, DURATION)
	var total := smoothstep(18.0, 23.0, elapsed) * (1.0 - smoothstep(43.0, 49.0, elapsed))
	var eye := 0.12 + 0.88 * smoothstep(5.0, 23.0, elapsed) - 0.64 * smoothstep(46.0, 60.0, elapsed)
	var beads := smoothstep(14.0, 18.0, elapsed) * (1.0 - smoothstep(18.0, 22.0, elapsed))
	beads += smoothstep(42.0, 46.0, elapsed) * (1.0 - smoothstep(46.0, 51.0, elapsed))
	var diamond := exp(-pow((elapsed - 21.0) / 0.95, 2.0)) + exp(-pow((elapsed - 43.0) / 0.95, 2.0))
	var moon := -0.116 * (1.0 - smoothstep(0.0, 24.0, elapsed)) + 0.116 * smoothstep(40.0, 60.0, elapsed)
	sky.set_shader_parameter("eye_open", eye)
	sky.set_shader_parameter("beads", beads)
	sky.set_shader_parameter("moon_offset", moon)
	for material in [sky, _sea, _deck, _brass]:
		material.set_shader_parameter("totality", total)
		material.set_shader_parameter("diamond", diamond)
	environment.ambient_light_energy = lerpf(0.56, 0.32, total)
	_key_light.light_color = Color(0.67, 0.78, 1.0).lerp(Color(1.0, 0.72, 0.44), diamond)
	_key_light.light_energy = lerpf(0.75, 0.36, total) + diamond * 1.35


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_5:
		select_shot(event.physical_keycode - KEY_1)
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			select_shot(event.keycode - KEY_1)
		KEY_SPACE:
			playing = true
			sample_time(0.0)
		KEY_E:
			plate_loaded = not plate_loaded
			exposure_made = false
		KEY_C:
			if plate_loaded and exposure_age >= 0.55:
				exposure_age = 0.0
				exposure_made = true
		KEY_G:
			grid_visible = not grid_visible
			sky.set_shader_parameter("show_grid", grid_visible)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if playing:
		sample_time(elapsed + delta)
		playing = elapsed < DURATION
	_plate_travel = lerpf(_plate_travel, 0.32 if plate_loaded else 0.0, 1.0 - exp(-13.0 * delta))
	plate.position.x = _plate_rest.x + _plate_travel

	exposure_age = minf(exposure_age + delta, 1.0)
	var aperture := smoothstep(0.0, 0.064, exposure_age) * (1.0 - smoothstep(0.16, 0.37, exposure_age))
	_shutter_angle = lerpf(_shutter_angle, aperture * 0.84, 1.0 - exp(-23.0 * delta))
	shutter.rotation = _shutter_rest + Vector3(0.0, 0.0, _shutter_angle)
	flash.light_energy = maxf(0.0, 4.0 * (1.0 - exposure_age / 0.21)) * aperture
