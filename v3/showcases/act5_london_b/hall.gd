extends Node3D

const MODELS := [
	preload("assets/rotunda.glb"),
	preload("assets/newton.glb"),
	preload("assets/magic_lantern.glb"),
	preload("assets/screens.glb"),
]
const BEAM := preload("beam.gdshader")
const NIGHT_SKY := preload("skylight.gdshader")
const SLIDES := [
	["1915 Berlin Letter", "1915", "THE FIELD EQUATIONS · NOVEMBER 1915"],
	["Príncipe", "1.61″", "WEST AFRICA · DYSON, EDDINGTON & DAVIDSON"],
	["Sobral", "1.98″", "BRAZIL · 4-INCH OBJECTIVE · GREENWICH EXPEDITION"],
	["Relativity Confirmed", "1.75″", "GENERAL RELATIVITY · PREDICTION AT THE SOLAR LIMB"],
]
# Position, point of interest, vertical field of view.
const CAMERAS := [
	[Vector3(0, 3.45, 8.9), Vector3(0, 4.85, -7.35), 49.0],
	[Vector3(1.78, 1.78, 0.56), Vector3(-0.09, 1.84, 2.75), 43.0],
	[Vector3(-8.37, 3.15, 1.31), Vector3(-0.42, 4.55, -7.75), 47.0],
	[Vector3(0, 3.87, -0.75), Vector3(0, 3.96, -8.37), 55.0],
	[Vector3(0, 2.5, 3.70), Vector3(0.55, 9.98, -2.91), 65.0],
]
const INK := Color(0.077, 0.069, 0.080)
const FADED_INK := Color(0.205, 0.146, 0.128)
const GOLD := Color(0.93, 0.78, 0.53)

var slide_index := 0
var camera_index := 0
var finale := false
var camera := Camera3D.new()
var environment := Environment.new()
var sky_material := ShaderMaterial.new()
var skylight := DirectionalLight3D.new()
var reference_value: Label3D
var slide_title: Label3D
var slide_value: Label3D
var slide_note: Label3D
var overlay := CanvasLayer.new()
var serif := SystemFont.new()
var sans := SystemFont.new()


func _ready() -> void:
	serif.font_names = PackedStringArray(["Baskerville", "Georgia", "Liberation Serif"])
	sans.font_names = PackedStringArray(["Avenir Next", "DejaVu Sans"])
	for model in MODELS:
		add_child(model.instantiate())
	_build_environment()
	_build_lighting()
	_build_projection()
	_build_titles()
	_build_overlay()
	add_child(camera)
	camera.near = 0.08
	camera.far = 80.0
	camera.current = true
	select_camera(0)
	select_slide(0)


func _build_environment() -> void:
	sky_material.shader = NIGHT_SKY
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.49, 0.58, 0.77)
	environment.ambient_light_energy = 0.48
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = true
	environment.glow_intensity = 0.58
	environment.glow_bloom = 0.10
	environment.glow_hdr_threshold = 1.16
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.017
	environment.volumetric_fog_albedo = Color(0.38, 0.50, 0.75)
	environment.volumetric_fog_emission = Color(0.045, 0.080, 0.19)
	environment.volumetric_fog_emission_energy = 0.16
	environment.volumetric_fog_length = 40.0
	environment.volumetric_fog_ambient_inject = 0.38
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


func _spot(origin: Vector3, target: Vector3, tint: Color, energy: float, cone: float, shadows: bool) -> void:
	var light := SpotLight3D.new()
	add_child(light)
	light.position = origin
	light.look_at(target)
	light.light_color = tint
	light.light_energy = energy
	light.light_volumetric_fog_energy = 0.14
	light.spot_range = 21.0
	light.spot_angle = cone
	light.spot_angle_attenuation = 0.58
	light.shadow_enabled = shadows


func _lamp(origin: Vector3, tint: Color, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = origin
	light.light_color = tint
	light.light_energy = energy
	light.light_volumetric_fog_energy = 0.12
	light.omni_range = radius
	add_child(light)


func _build_lighting() -> void:
	_spot(Vector3(-4.35, 6.85, -5.0), Vector3(0, 4.65, -8.4),
		Color(1.0, 0.75, 0.49), 6.7, 25.0, true)
	_spot(Vector3(4.7, 7.4, -3.4), Vector3(0.8, 1.36, -6.3),
		Color(1.0, 0.66, 0.36), 4.8, 41.0, true)
	_spot(Vector3(-7.5, 5.9, 3.85), Vector3(0.0, 1.2, 2.68),
		Color(1.0, 0.73, 0.45), 3.1, 25.0, false)
	_spot(Vector3(7.4, 6.9, -0.35), Vector3(-4.35, 3.1, 5.0),
		Color(0.43, 0.60, 1.0), 5.4, 52.0, false)
	_spot(Vector3(-6.8, 4.6, 0.95), Vector3(-8.5, 10.2, -3.5),
		Color(0.44, 0.56, 1.0), 2.7, 44.0, false)
	for i in range(7):
		_lamp(Vector3(-4.42 + 8.84 * i / 6.0, 1.91, -5.36), Color(1.0, 0.78, 0.39), 0.72, 2.35)
	for x in [-8.55, -3.45, 3.45, 8.55]:
		_lamp(Vector3(x, 4.8, -7.88), Color(1.0, 0.49, 0.22), 1.16, 3.4)
	_lamp(Vector3(0, 2.13, 2.57), Color(1.0, 0.60, 0.21), 0.52, 2.2)
	add_child(skylight)
	skylight.look_at_from_position(Vector3(0.55, 10.48, -2.91), Vector3(0, 3.0, 3.7))
	skylight.light_color = Color(0.58, 0.69, 1.0)
	skylight.light_energy = 0.0
	skylight.light_volumetric_fog_energy = 0.78
	skylight.shadow_enabled = true


func _build_projection() -> void:
	var mote_material := StandardMaterial3D.new()
	mote_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mote_material.albedo_color = Color(1.0, 0.73, 0.36)
	mote_material.emission_enabled = true
	mote_material.emission = Color(1.0, 0.45, 0.15)
	mote_material.emission_energy_multiplier = 0.64
	var mote := SphereMesh.new()
	mote.radius = 0.011
	mote.height = 0.022
	mote.radial_segments = 4
	mote.rings = 2
	mote.material = mote_material
	for side in [-1.0, 1.0]:
		var lens := Vector3(side * 0.625, 2.106, 2.195)
		var screen := Vector3(side * 6.0, 3.55, -8.374)
		var suffix := "Left" if side < 0 else "Right"
		var beam := FogVolume.new()
		beam.name = "ProjectionBeam" + suffix
		beam.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		beam.position = lens.lerp(screen, 0.5)
		beam.size = (screen - lens).abs() + Vector3(4.2, 2.8, 2.3)
		var fog := ShaderMaterial.new()
		fog.shader = BEAM
		fog.set_shader_parameter("lens", lens)
		fog.set_shader_parameter("screen", screen)
		beam.material = fog
		add_child(beam)
		var dust := GPUParticles3D.new()
		dust.name = "ProjectionDust" + suffix
		dust.amount = 115
		dust.lifetime = 7.0
		dust.preprocess = 7.0
		dust.randomness = 0.57
		dust.fixed_fps = 30
		dust.local_coords = true
		dust.visibility_aabb = AABB(Vector3(-2, -7, -2), Vector3(4, 14, 4))
		dust.position = lens.lerp(screen, 0.65)
		dust.basis = Basis(Quaternion(Vector3.UP, lens.direction_to(screen)))
		var drift := ParticleProcessMaterial.new()
		drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		drift.emission_box_extents = Vector3(0.47, lens.distance_to(screen) * 0.25, 0.44)
		drift.gravity = Vector3(0.009, 0.003, -0.011)
		drift.initial_velocity_min = 0.012
		drift.initial_velocity_max = 0.077
		drift.scale_min = 0.24
		drift.scale_max = 0.85
		dust.process_material = drift
		dust.draw_pass_1 = mote
		add_child(dust)


func _title(text: String, at: Vector3, size: float, font: Font, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = font
	label.font_size = 96
	label.pixel_size = size / 96.0
	label.outline_size = 0
	label.modulate = tint
	label.position = at
	add_child(label)
	return label


func _rule(x: float, y: float) -> void:
	var bar := BoxMesh.new()
	bar.size = Vector3(3.92, 0.012, 0.004)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = FADED_INK
	bar.material = material
	var mark := MeshInstance3D.new()
	mark.mesh = bar
	mark.position = Vector3(x, y, -8.349)
	add_child(mark)


func _build_titles() -> void:
	for x in [-6.0, 6.0]:
		_rule(x, 4.31)
		_rule(x, 2.77)
	_title("N E W T O N I A N   D E F L E C T I O N", Vector3(-6, 4.57, -8.35), 0.141, sans, FADED_INK)
	_title("Sir Isaac Newton", Vector3(-6, 4.02, -8.35), 0.312, serif, INK)
	reference_value = _title("0.87″", Vector3(-6, 3.48, -8.35), 0.83, serif, INK)
	_title("CORPUSCULAR PREDICTION · SOLAR LIMB", Vector3(-6, 2.55, -8.35), 0.135, sans, FADED_INK)
	_title("E C L I P S E   E V I D E N C E", Vector3(6, 4.57, -8.35), 0.141, sans, FADED_INK)
	slide_title = _title("", Vector3(6, 4.02, -8.35), 0.312, serif, INK)
	slide_value = _title("", Vector3(6, 3.49, -8.35), 0.83, serif, INK)
	slide_note = _title("", Vector3(6, 3.03, -8.35), 0.104, sans, FADED_INK)
	_title("PRÍNCIPE  1.61″     /     SOBRAL  1.98″", Vector3(6, 2.55, -8.35), 0.143, sans, FADED_INK)
	_title("I.  N E W T O N", Vector3(0, 2.50, -8.25), 0.095, sans, INK)


func _build_overlay() -> void:
	add_child(overlay)
	var info := Label.new()
	info.text = "BURLINGTON HOUSE   /   6 NOVEMBER 1919\nRoyal Society & Royal Astronomical Society"
	info.position = Vector2(35, 26)
	info.add_theme_font_override("font", sans)
	info.add_theme_font_size_override("font_size", 17)
	info.add_theme_color_override("font_color", GOLD)
	info.add_theme_color_override("font_shadow_color", Color.BLACK)
	info.add_theme_constant_override("shadow_offset_y", 2)
	overlay.add_child(info)
	var controls := Label.new()
	controls.text = "← / →   Slides        Space   Next        1–5   Cameras        E   Skylight"
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	controls.offset_left = 35
	controls.offset_top = -52
	controls.add_theme_font_override("font", sans)
	controls.add_theme_font_size_override("font_size", 17)
	controls.add_theme_color_override("font_color", GOLD)
	controls.add_theme_color_override("font_shadow_color", Color.BLACK)
	controls.add_theme_constant_override("shadow_offset_y", 2)
	overlay.add_child(controls)


func select_slide(index: int) -> void:
	slide_index = posmod(index, SLIDES.size())
	var entry: Array = SLIDES[slide_index]
	slide_title.text = entry[0]
	slide_value.text = entry[1]
	slide_note.text = entry[2]


func select_camera(index: int) -> void:
	camera_index = index
	var pose: Array = CAMERAS[index]
	camera.look_at_from_position(pose[0], pose[1])
	camera.fov = pose[2]


func reveal_skylight() -> void:
	finale = true
	sky_material.set_shader_parameter("cosmic", true)
	skylight.light_energy = 1.55
	environment.volumetric_fog_density = 0.010
	select_camera(4)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE, KEY_RIGHT:
			select_slide(slide_index + 1)
		KEY_LEFT:
			select_slide(slide_index - 1)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			select_camera(event.keycode - KEY_1)
		KEY_E:
			reveal_skylight()
