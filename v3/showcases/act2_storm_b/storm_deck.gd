extends Node3D

const SHOTS := [
	["Promenade Deck & Storm Sea Wide", Vector3(-8.1, 2.46, 1.90), Vector3(6.5, 2.37, 6.1), 61.0],
	["Glowing Brass Binnacle Macro", Vector3(-5.95, 2.24, 2.35), Vector3(-3.65, 1.45, 2.51), 41.0],
	["Warm Cabin Window & Rain", Vector3(-7.0, 1.87, 2.51), Vector3(-1.3, 1.52, -3.80), 49.0],
	["Mast & Parting Starry Clouds", Vector3(14.4, 2.38, 2.57), Vector3(28.0, 8.6, 3.66), 48.0],
	["Lashing Crates & Atlantic Swell", Vector3(4.45, 1.59, 1.34), Vector3(8.95, 1.02, 3.05), 49.0],
]
const ASSETS := "res://v3/showcases/act2_storm_b/assets/"
const OCEAN := preload("atlantic.gdshader")
const SKY := preload("sky.gdshader")
const WET_TEAK := preload("wet_teak.gdshader")
const AUDIO_RATE := 22050.0
const OIL := Color("#ffb770")
const LIGHTNING_COLOR := Color("#aecfff")
const STENCIL_COLOR := Color("#c5e1e8")
const BINNACLE := Vector3(-3.65, 0.0, 2.52)

var _ship: Node3D
var _camera: Camera3D
var _gimbal: Node3D
var _ocean: ShaderMaterial
var _sky: ShaderMaterial
var _wet_deck: ShaderMaterial
var _strike: Node3D
var _strike_light: DirectionalLight3D
var _sight: Control
var _shot_label: Label
var _controls: Label
var _playback: AudioStreamGeneratorPlayback
var _audio: AudioStreamPlayer
var _random := RandomNumberGenerator.new()
var _rolling_time := 0.0
var _flash_time := 2.0
var _next_strike := 12.0
var _reduced_motion := false
var _rumble_age := 4.0
var _rumble_noise := 0.0
var _capture := false


func _ready() -> void:
	_make_weather()
	_make_ship()
	_make_lightning()
	_make_hud()
	if DisplayServer.get_name() != "headless":
		var thunder := AudioStreamGenerator.new()
		thunder.mix_rate = AUDIO_RATE
		thunder.buffer_length = 0.12
		_audio = AudioStreamPlayer.new()
		_audio.stream = thunder
		add_child(_audio)
	_camera.make_current()
	set_shot(0)
	advance(0.0)


func _make_weather() -> void:
	_sky = ShaderMaterial.new()
	_sky.shader = SKY
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = _sky
	env.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#9fb8d5")
	env.ambient_light_energy = 0.43
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.glow_enabled = true
	env.glow_intensity = 0.71
	env.glow_bloom = 0.09
	env.ssr_enabled = true
	env.ssr_max_steps = 40
	env.fog_enabled = true
	env.fog_light_color = Color("#334a62")
	env.fog_density = 0.0014
	env.fog_sky_affect = 0.14
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-29.0, -126.0, 0.0)
	moon.light_color = Color("#90bcec")
	moon.light_energy = 0.92
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 85.0
	add_child(moon)

	_ocean = ShaderMaterial.new()
	_ocean.shader = OCEAN
	var grid := PlaneMesh.new()
	grid.size = Vector2(1100, 1100)
	grid.subdivide_width = 360
	grid.subdivide_depth = 360
	var sea := MeshInstance3D.new()
	sea.name = "Atlantic"
	sea.mesh = grid
	sea.material_override = _ocean
	sea.position = Vector3(0.0, -5.45, 85.0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.extra_cull_margin = 5.0
	add_child(sea)

	_particles("Rain", Vector3(5, 7.1, 10.2), Vector3(25, 6.5, 8.31),
		3800, 0.96, Vector3(.34, -1.0, .16), Vector2(15.0, 23.0), false)
	_particles("Runoff", Vector3(1, 3.03, 1.84), Vector3(19, .02, .08),
		256, 0.58, Vector3(.17, -1.0, .12), Vector2(4.5, 7.0), false)
	_particles("Spray", Vector3(7, -3.45, 11), Vector3(18, .9, 5.8),
		1100, 1.36, Vector3(.53, .9, -.29), Vector2(1.5, 5.5), true)


func _particles(
	label: String, center: Vector3, bounds: Vector3, count: int, lifetime: float,
	direction: Vector3, velocity: Vector2, spray: bool
) -> void:
	var particles := GPUParticles3D.new()
	particles.name = label
	particles.position = center
	particles.amount = count
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	particles.visibility_aabb = AABB(-bounds - Vector3(10, 18, 10), (bounds + Vector3(10, 18, 10)) * 2.0)
	var movement := ParticleProcessMaterial.new()
	movement.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	movement.emission_box_extents = bounds
	movement.direction = direction.normalized()
	movement.spread = 37.0 if spray else 3.5
	movement.initial_velocity_min = velocity.x
	movement.initial_velocity_max = velocity.y
	movement.gravity = Vector3(0, -5.4 if spray else -9.8, 0)
	movement.particle_flag_align_y = true
	movement.scale_min = 0.27 if spray else 0.55
	movement.scale_max = 1.26
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.66, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, .63), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	movement.color_ramp = ramp
	particles.process_material = movement
	var droplets := BoxMesh.new()
	droplets.size = Vector3(.040, .13, .040) if spray else Vector3(.013, .51, .013)
	var sheen := StandardMaterial3D.new()
	sheen.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sheen.vertex_color_use_as_albedo = true
	sheen.albedo_color = Color(.68, .85, .90, .36) if spray else Color(.61, .78, .91, .31)
	droplets.material = sheen
	particles.draw_pass_1 = droplets
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)


func _make_ship() -> void:
	_ship = Node3D.new()
	_ship.name = "Ship"
	add_child(_ship)
	var promenade := _model("promenade")
	_apply_wet_teak(promenade)
	_model("binnacle").position = BINNACLE
	_model("cargo").position = Vector3(-0.52, 0, 2.36)
	_gimbal = Node3D.new()
	_gimbal.name = "BinnacleGimbal"
	_ship.add_child(_gimbal)
	_gimbal.position = BINNACLE + Vector3(0, 1.596, 0)
	_model("compass_rose").reparent(_gimbal, false)

	for x: float in [-10.50, -5.48, 2.22, 6.64, 11.02, 15.45, 20.1]:
		_lamp(Vector3(x, 2.51, -3.50), OIL, 1.62, 7.7)
	_lamp(Vector3(-2.48, 1.98, -3.77), Color("#ff9b53"), 1.7, 6.7, true)
	_lamp(BINNACLE + Vector3(-.10, 1.85, 0), Color("#ffc57a"), .92, 1.38)
	_lamp(Vector3(-4.65, 2.62, 1.12), Color("#ffbc78"), 1.13, 4.1)
	_lamp(Vector3(5.6, 2.65, 1.25), Color("#ffce90"), 1.39, 6.5)
	_lamp(Vector3(22, 10.2, -.15), LIGHTNING_COLOR, 1.05, 5.1)

	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.near = 0.06
	_camera.far = 880.0
	_ship.add_child(_camera)


func _model(file: String) -> Node3D:
	var scene := load(ASSETS + file + ".glb") as PackedScene
	var model := scene.instantiate() as Node3D
	_ship.add_child(model)
	return model


func _apply_wet_teak(node: Node) -> void:
	var instance := node as MeshInstance3D
	if instance != null:
		for index in instance.mesh.get_surface_count():
			var surface := instance.get_active_material(index) as StandardMaterial3D
			if surface.resource_name == "Rainwashed_teak":
				_wet_deck = ShaderMaterial.new()
				_wet_deck.shader = WET_TEAK
				_wet_deck.set_shader_parameter("grain", surface.albedo_texture)
				_wet_deck.set_shader_parameter("normal_grain", surface.normal_texture)
				_wet_deck.set_shader_parameter("packed_roughness", surface.roughness_texture)
				instance.set_surface_override_material(index, _wet_deck)
	for child in node.get_children():
		_apply_wet_teak(child)


func _lamp(at: Vector3, color: Color, energy: float, reach: float, shadows := false) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = shadows
	_ship.add_child(light)


func _make_lightning() -> void:
	_strike = Node3D.new()
	_strike.name = "Lightning"
	add_child(_strike)
	_strike.visible = false
	var forks := [
		[Vector3(151, 63, 112), Vector3(150, 55, 108), Vector3(152, 49, 102),
		 Vector3(149, 43, 106), Vector3(151, 36, 110), Vector3(150, 31, 106),
		 Vector3(149, 25, 100), Vector3(148, 19, 101), Vector3(151, 13, 97),
		 Vector3(151, 8, 99), Vector3(153, 3, 97), Vector3(155, -4.2, 96)],
		[Vector3(149, 43, 106), Vector3(153, 37, 113), Vector3(152, 33, 118),
		 Vector3(153, 27, 121), Vector3(153, 23, 126), Vector3(154, 17, 129)],
		[Vector3(149, 25, 100), Vector3(144, 20, 97), Vector3(146, 16, 94),
		 Vector3(144, 12, 91), Vector3(146, 7, 88)],
		[Vector3(152, 49, 102), Vector3(154, 43, 99), Vector3(150, 41, 93),
		 Vector3(152, 38, 89), Vector3(152, 32, 85)],
	]
	var bolt_material := StandardMaterial3D.new()
	bolt_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bolt_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	bolt_material.albedo_color = Color(3.1, 4.9, 8.5)

	var halo_material := bolt_material.duplicate() as StandardMaterial3D
	halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_material.albedo_color = Color(.33, .55, 1.02, .18)
	for index in forks.size():
		var thickness := 0.30 if index == 0 else 0.12
		_bolt(forks[index], thickness * 5.0, halo_material)
		_bolt(forks[index], thickness, bolt_material)
	_strike_light = DirectionalLight3D.new()
	_strike_light.light_color = LIGHTNING_COLOR
	_strike_light.light_energy = 0.0
	_strike_light.rotation_degrees = Vector3(-16, 55, 0)
	add_child(_strike_light)


func _bolt(points: Array, width: float, material: Material) -> void:
	var ribbon := ImmediateMesh.new()
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material)
	for index in points.size():
		var point: Vector3 = points[index]
		var edge := Vector3(-0.57, 0.0, 0.82) * width * lerpf(1.0, 0.21, float(index) / (points.size() - 1))
		ribbon.surface_add_vertex(point - edge)
		ribbon.surface_add_vertex(point + edge)
	ribbon.surface_end()
	var instance := MeshInstance3D.new()
	instance.mesh = ribbon
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strike.add_child(instance)


func _make_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	add_child(hud)
	var screen := Control.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Baskerville", "Georgia", "Liberation Serif"])
	var title := _label(screen, "RMS Anselm", 34, Color("#f6debc"))
	title.add_theme_font_override("font", serif)
	title.position = Vector2(42, 31)
	var date := _label(screen, "NORTH ATLANTIC  /  MARCH 1919", 13, STENCIL_COLOR)
	date.position = Vector2(45, 78)

	_shot_label = _label(screen, "", 23, Color("#f6debc"))
	_shot_label.add_theme_font_override("font", serif)
	_shot_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_shot_label.offset_left = 43
	_shot_label.offset_top = -78
	_controls = _label(screen, "", 14, STENCIL_COLOR)
	_controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_controls.offset_left = 45
	_controls.offset_top = -44
	_refresh_controls()

	_sight = Control.new()
	_sight.name = "Sextant"
	_sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_sight)
	_sight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sight.draw.connect(_draw_sight)
	_sight.hide()


func _label(parent: Control, copy: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = copy
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.014, 0.033, 0.053, .97))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _draw_sight() -> void:
	var center := _sight.size * Vector2(.53, .455)
	var radius := minf(_sight.size.x, _sight.size.y) * .225
	var lower := center + Vector2(0, radius + 61)
	var ink := Color(0.65, 0.89, 0.92, .84)
	var faint := Color(0.65, 0.89, 0.92, .44)
	_sight.draw_circle(center, radius, Color(.015, .087, .12, .18), true, -1.0, true)
	_sight.draw_arc(center, radius, 0, TAU, 128, faint, 1.5, true)
	_sight.draw_arc(center, radius + 9, -PI * .86, -PI * .14, 64, ink, 2, true)
	for tick in range(-9, 10):
		var angle := -PI / 2.0 + tick * PI / 24.0
		var axis := Vector2.from_angle(angle)
		var length_px := 15.0 if tick % 3 == 0 else 6.0
		_sight.draw_line(center + axis * (radius - length_px), center + axis * (radius + 3.0), ink, 1.5, true)
		if tick % 3 == 0:
			var angle_label := "%d°" % (tick * 5)
			_sight.draw_string(ThemeDB.fallback_font, center + axis * (radius + 20.0) + Vector2(-12, 4),
				angle_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
	_sight.draw_line(center - Vector2(radius * .78, 0), center + Vector2(radius * .78, 0), faint, 1, true)
	_sight.draw_line(center - Vector2(0, radius * .78), center + Vector2(0, radius * .78), faint, 1, true)
	_sight.draw_circle(center, 12, ink, false, 1.5, true)

	var card := Rect2(lower - Vector2(208, 22), Vector2(416, 94))
	_sight.draw_rect(card, Color(.014, .041, .055, .87))
	_sight.draw_rect(card, faint, false, 1)
	var font := ThemeDB.fallback_font
	_sight.draw_string(font, lower + Vector2(-185, 4), "CELESTIAL SEXTANT  /  COURSE TO THE EQUATOR",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	_sight.draw_line(lower + Vector2(-182, 23), lower + Vector2(182, 23), faint, 1.5, true)
	for x: float in [-182, -91, 0, 91, 182]:
		_sight.draw_line(lower + Vector2(x, 19), lower + Vector2(x, 27), ink, 1.3, true)
	_sight.draw_string(font, lower + Vector2(-183, 53), "52°N Cambridge  →  1°N Príncipe",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)


func _refresh_controls() -> void:
	_controls.text = "1–5  Views     T  Lightning     C  Sextant     M  Reduced motion %s" % (
		"on" if _reduced_motion else "off")


func set_shot(index: int) -> void:
	var shot: Array = SHOTS[index]
	_camera.position = shot[1]
	_camera.look_at(_ship.to_global(shot[2]), _ship.global_basis.y)
	_camera.fov = shot[3]
	_shot_label.text = shot[0]


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or _capture:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			set_shot(event.keycode - KEY_1)
		KEY_T:
			trigger_lightning()
		KEY_C:
			_sight.visible = not _sight.visible
		KEY_M:
			_reduced_motion = not _reduced_motion
			_refresh_controls()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_rolling_time += delta
	_flash_time += delta
	if _rolling_time >= _next_strike:
		trigger_lightning()
		_next_strike += 17.8
	var roll := 0.16 if _reduced_motion else 1.0
	_ship.rotation = Vector3(sin(_rolling_time * 1.13) * .035, 0,
		sin(_rolling_time * 0.81 + .42) * .017) * roll
	_gimbal.basis = _ship.basis.inverse() * Basis(Vector3.UP, .12 + .045 * sin(_rolling_time * .43))
	_ocean.set_shader_parameter("storm_time", _rolling_time)
	_sky.set_shader_parameter("storm_time", _rolling_time)
	_wet_deck.set_shader_parameter("storm_time", _rolling_time)
	_update_flash()
	_fill_thunder(delta)


func trigger_lightning() -> void:
	if _playback != null:
		_audio.stop()
		_playback = null
	_flash_time = 0.0
	_rumble_age = -.31
	_update_flash()


func _update_flash() -> void:
	var a := _flash_time
	var flash := clampf(exp(-a * 14.0) + .82 * exp(-pow((a - .17) * 22.0, 2.0))
		+ .31 * exp(-pow((a - .36) * 12.0, 2.0)), 0.0, 1.0)
	_strike.visible = flash > .16
	_strike_light.light_energy = flash * 3.9
	_ocean.set_shader_parameter("lightning", flash)
	_sky.set_shader_parameter("lightning", flash)


func _fill_thunder(delta: float) -> void:
	if _rumble_age < 0.0:
		_rumble_age = minf(0.0, _rumble_age + delta)
		if _rumble_age == 0.0 and _audio != null and not _capture:
			_audio.play()
			_playback = _audio.get_stream_playback() as AudioStreamGeneratorPlayback
	if _playback == null:
		return
	for index in _playback.get_frames_available():
		var t := _rumble_age
		var envelope := minf(t * 4.2, 1.0) * exp(-t * .95)
		_rumble_noise = lerpf(_rumble_noise, _random.randf_range(-1.0, 1.0), .075)
		var rumble := (sin(TAU * (43.0 * t - 2.4 * t * t)) * .10
			+ sin(TAU * 27.0 * t) * .067 + _rumble_noise * .62) * envelope
		_playback.push_frame(Vector2(rumble, rumble * .93))
		_rumble_age += 1.0 / AUDIO_RATE
	if _rumble_age > 3.8:
		_audio.stop()
		_playback = null


func stage_capture(shot: int, seconds: float, flash: bool) -> void:
	_capture = true
	set_process(false)
	advance(seconds)
	set_shot(shot)
	if flash:
		trigger_lightning()
		advance(.024)
