extends Node3D

const STORM_A = "res://v3/showcases/act2_storm_a/"
const MODELS = ["stateroom", "gimbal_lantern", "lensing_comparator", "atlantic_chart"]
const PRESETS = [
	["Cabin Wide & Porthole Storm", "01-cabin-wide", Vector3(2.93, 1.83, 1.95), Vector3(-0.42, 1.59, -1.92), 52.0],
	["Porthole Raindrops & Lightning Macro", "02-porthole-storm", Vector3(-1.49, 1.98, -0.83), Vector3(-1.62, 1.92, -2.40), 46.0],
	["Brass Lensing Apparatus Close-up", "03-lensing-comparator", Vector3(1.97, 1.57, -0.25), Vector3(1.59, 1.20, -1.60), 37.0],
	["Swinging Gimbal Lantern & Bulkhead", "04-gimbal-lantern", Vector3(1.33, 2.35, 0.95), Vector3(0.51, 2.37, -0.71), 35.0],
	["Atlantic Chart & Sextant Overhead", "05-atlantic-chart", Vector3(-0.16, 2.26, -0.98), Vector3(-0.205, 0.99, -1.53), 45.0],
]

var ship := Node3D.new()
var camera := Camera3D.new()
var outer: Node3D
var inner: Node3D
var lamp: Node3D
var prism: Node3D
var rain: Array[ShaderMaterial] = []
var sea: ShaderMaterial
var clouds: ShaderMaterial
var lightning: DirectionalLight3D
var window_flash: OmniLight3D
var flame: OmniLight3D
var thunder: AudioStreamPlayer
var beam_in: MeshInstance3D
var beam_out: MeshInstance3D
var receiver: MeshInstance3D

var preset_index := 0
var einstein := false
var reduced_motion := false
var storm_time := 2.3
var lightning_age := 99.0
var next_lightning := 13.0
var gust := 0.0
var flash_strength := 0.0
var _swing := Vector2.ZERO
var _swing_velocity := Vector2.ZERO
var _roll_gain := 1.0
var _lens_position := -0.136
var _deflection := 0.87
var _thunder_delay := -1.0


@export var showcase_controls := false


func _unhandled_key_input(event: InputEvent) -> void:
	if showcase_controls and event is InputEventKey and event.pressed and not event.echo:
		handle_showcase_key(event.keycode)


func handle_showcase_key(key: Key) -> void:
	match key:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			select_preset(key - KEY_1)
		KEY_G:
			einstein = not einstein
		KEY_T:
			trigger_storm()


func _ready() -> void:
	_build_environment()
	add_child(ship)
	var shell: Node3D = _model(MODELS[0], ship, Vector3.ZERO)
	shell.name = "Anselm stateroom"
	for i in 2:
		var x := [-1.64, 0.05][i] as float
		var pane := QuadMesh.new()
		pane.size = Vector2.ONE * 0.984
		var glass := _shader("rain_glass")
		glass.set_shader_parameter("pane_seed", 12.0 + i * 17.0)
		rain.append(glass)
		_mesh(ship, pane, glass, Vector3(x, 1.91, -2.461 + 0.028 * x * x), 0)

	var fittings := _model(MODELS[1], ship, Vector3(0.56, 2.85, -0.53))
	outer = fittings.find_child("Outer", true, false)
	inner = fittings.find_child("Inner", true, false)
	lamp = fittings.find_child("Lamp", true, false)
	inner.reparent(outer, false)
	lamp.reparent(inner, false)
	flame = _omni(lamp, Vector3(0.035, -0.603, 0.039), Color("#ffad59"), 3.6, 5.2, true)
	_omni(ship, Vector3(2.3, 1.73, -0.54), Color("#edb57d"), 0.73, 2.5, false)
	_omni(ship, Vector3(-2.05, 2.0, -2.30), Color("#6fb3d8"), 0.97, 3.7, true)
	_omni(ship, Vector3(0.05, 1.93, -2.31), Color("#82bcdc"), 0.62, 3.30, true)
	window_flash = _omni(ship, Vector3(-0.92, 1.94, -2.31), Color("#a8d1ff"), 0.0, 4.60, true)

	var apparatus := _model(MODELS[2], ship, Vector3(1.63, 0.971, -1.60))
	prism = apparatus.find_child("Prism", true, false)
	_build_optics(apparatus)
	_model(MODELS[3], ship, Vector3(-0.177, 0.973, -1.570))

	ship.add_child(camera)
	camera.near = 0.040
	camera.far = 150.0
	camera.current = true
	select_preset(0)
	if DisplayServer.get_name() != "headless":
		var wind := _audio_player(_storm_audio(false), -22.0)
		wind.play()
		thunder = _audio_player(_storm_audio(true), -8.0)
	advance(0.0)


func _model(label: String, parent: Node3D, location: Vector3) -> Node3D:
	var model: Node3D = (load(STORM_A + "assets/" + label + ".glb") as PackedScene).instantiate()
	parent.add_child(model)
	model.position = location
	return model


func _shader(label: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(STORM_A + "shaders/" + label + ".gdshader")
	return material


func _mesh(parent: Node3D, geometry: Mesh, material: Material, location: Vector3, shadow: int) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	instance.material_override = material
	instance.position = location
	instance.cast_shadow = shadow
	parent.add_child(instance)
	return instance


func _omni(parent: Node3D, location: Vector3, color: Color, energy: float, radius: float, shadows: bool) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = location
	light.light_color = color
	light.light_energy = energy
	light.omni_range = radius
	light.shadow_enabled = shadows
	light.shadow_blur = 2.0
	parent.add_child(light)
	return light


func _build_environment() -> void:
	var stage := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	clouds = _shader("storm_sky")
	sky.sky_material = clouds
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#7d8d9e")
	environment.ambient_light_energy = 0.48
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = true
	environment.glow_bloom = 0.12
	environment.glow_intensity = 0.48
	environment.glow_hdr_threshold = 0.82
	stage.environment = environment
	add_child(stage)

	var ocean := PlaneMesh.new()
	ocean.size = Vector2(97, 78)
	ocean.subdivide_width = 196
	ocean.subdivide_depth = 210
	sea = _shader("atlantic")
	var waves := _mesh(self, ocean, sea, Vector3(0, 0.53, -43.50), 0)
	waves.layers = 2
	waves.extra_cull_margin = 2.6

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-21, -29, 0)
	moon.light_color = Color("#93bbd9")
	moon.light_energy = 0.98
	moon.light_cull_mask = 2
	add_child(moon)
	lightning = DirectionalLight3D.new()
	lightning.rotation_degrees = Vector3(-27, 35, 0)
	lightning.light_color = Color("#b4d5ff")
	lightning.light_energy = 0.0
	lightning.light_cull_mask = 2
	add_child(lightning)


func _build_optics(parent: Node3D) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(2.7, 1.08, 0.33)
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.0036
	cylinder.bottom_radius = 0.0047
	cylinder.height = 1.0
	cylinder.radial_segments = 10
	beam_in = _mesh(parent, cylinder, material, Vector3.ZERO, 0)
	beam_out = _mesh(parent, cylinder, material, Vector3.ZERO, 0)
	var spot := SphereMesh.new()
	spot.radius = 0.009
	spot.height = 0.018
	receiver = _mesh(parent, spot, material, Vector3.ZERO, 0)


func _point_beam(beam: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var direction := (to - from).normalized()
	var side := direction.cross(Vector3.BACK)
	beam.transform = Transform3D(Basis(side.normalized(), direction, side.cross(direction).normalized()).scaled_local(
		Vector3(1.0, from.distance_to(to), 1.0)), (from + to) * 0.5)


func select_preset(index: int) -> void:
	preset_index = index
	var preset: Array = PRESETS[index]
	camera.position = preset[2]
	camera.fov = preset[4]
	camera.look_at(ship.to_global(preset[3]))


func deflection_text() -> String:
	return "Einstein  1.75″" if einstein else "Newton  0.87″"


func trigger_storm() -> void:
	lightning_age = 0.0
	_thunder_delay = 1.20


func advance(delta: float) -> void:
	storm_time += delta
	if storm_time >= next_lightning:
		trigger_storm()
		next_lightning += 17.0 + 5.0 * sin(next_lightning * 0.73)
	lightning_age += delta
	var a := lightning_age
	flash_strength = 0.85 * exp(-pow((a - 0.055) * 18.0, 2.0))
	flash_strength += 0.95 * exp(-pow((a - 0.22) * 14.0, 2.0))
	flash_strength += 0.28 * exp(-pow((a - 0.52) * 7.0, 2.0))
	gust = smoothstep(0.0, 0.24, a) * (1.0 - smoothstep(0.45, 3.9, a))
	if _thunder_delay >= 0.0:
		_thunder_delay -= delta
		if _thunder_delay < 0.0 and thunder:
			thunder.play()

	_roll_gain = lerpf(_roll_gain, 0.20 if reduced_motion else 1.0, 1.0 - exp(-4.6 * delta))
	var t := storm_time
	ship.rotation.x = (sin(t * 0.86) * 0.025 + gust * sin(t * 2.0) * 0.012) * _roll_gain
	ship.rotation.z = (sin(t * 0.73 + 0.73) * 0.048 + sin(t * 1.19) * 0.015 + gust * sin(t * 2.7) * 0.016) * _roll_gain
	var force := Vector2(ship.rotation.z * 0.48, -ship.rotation.x * 0.46)
	_swing_velocity += ((force - _swing) * 11.0 - _swing_velocity * 3.4) * delta
	_swing += _swing_velocity * delta
	var plumb := ship.global_basis.inverse() * Vector3(_swing.x, 1.0, _swing.y).normalized()
	outer.rotation.x = atan2(plumb.z, plumb.y)
	inner.rotation.z = asin(-plumb.x)
	flame.light_energy = 3.75 + 0.21 * sin(t * 10.7) + 0.12 * sin(t * 21.3) - 0.33 * gust

	var blend := 1.0 - exp(-8.0 * delta)
	_lens_position = lerpf(_lens_position, 0.146 if einstein else -0.136, blend)
	_deflection = lerpf(_deflection, 1.75 if einstein else 0.87, blend)
	prism.position.x = _lens_position
	var lens := Vector3(_lens_position, 0.378, 0.0)
	receiver.position = Vector3(0.479, 0.378 + _deflection * 0.033, 0.029 * _deflection)
	_point_beam(beam_in, Vector3(-0.449, 0.378, 0), lens)
	_point_beam(beam_out, lens, receiver.position)
	lightning.light_energy = flash_strength * 4.1
	window_flash.light_energy = flash_strength * 3.65
	for material in rain + [sea, clouds]:
		material.set_shader_parameter("storm_time", t)
		material.set_shader_parameter("flash", flash_strength)
	sea.set_shader_parameter("gust", gust)
	for pane in rain:
		pane.set_shader_parameter("gust", gust)


func _process(delta: float) -> void:
	advance(minf(delta, 0.05))


func _audio_player(stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player


func _storm_audio(is_thunder: bool) -> AudioStreamWAV:
	const RATE := 22050
	var seconds := 5 if is_thunder else 6
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = RATE
	var buffer := PackedByteArray()
	buffer.resize(RATE * seconds * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 191903 if is_thunder else 1919
	var slow := 0.0
	var mid := 0.0
	for i in RATE * seconds:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		slow = lerpf(slow, noise, 0.019)
		mid = lerpf(mid, noise, 0.14)
		var swell := 0.66 + 0.23 * cos(t * TAU / 3.0) + 0.11 * cos(t * TAU / 6.0)
		var sample := (slow * 0.9 + mid * 0.30 + noise * 0.13) * swell
		if is_thunder:
			var envelope := smoothstep(0.0, 0.06, t) * (exp(-t * 1.39) + 0.37 * exp(-pow((t - 0.72) * 3.9, 2)))
			sample = (slow * 2.1 + mid * 0.55 + sin(t * 157 + 4.0 * mid) * 0.14) * envelope
		buffer.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 28000.0))
	audio.data = buffer
	if not is_thunder:
		audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
		audio.loop_end = RATE * seconds
	return audio
