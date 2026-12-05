extends Node3D

const DIR := "res://v3/showcases/act3_eclipse_a/"
const HUD_SIZE := Vector2(1920, 1080)
const DURATION := 60.0
const SECOND_CONTACT := 15.0
const THIRD_CONTACT := 55.0
const TOTALITY_SECONDS := 302.0
const SUN := Vector3(0.155012, 0.701055, -0.696055)
const MODEL_NAMES := ["astrograph_coelostat", "sundy_shelter", "basalt_palms", "metronome_plate_rack"]
const PRESET_TIMES := [0.0, 14.0, 32.0, 44.0, 50.0]
const PRESET_SLUGS := ["01-storm", "02-diamond-ring", "03-totality", "04-deflection", "05-plate-exposure"]
const PRESET_TITLES := ["The storm", "Second contact", "Totality", "The deflection of light", "The glass plate"]
const CAMERA_POSITIONS := [
	Vector3(4.7, 2.22, 6.1), Vector3(3.9, 2.42, 3.1), Vector3(2.95, 2.22, 4.31),
	Vector3(3.1, 2.7, 2.1), Vector3(0.73, 1.49, 2.63),
]
const CAMERA_VIEWS := [
	Vector3(-0.33, 0.085, -1), Vector3(0.05, 0.50, -1), Vector3(0.018, 0.391, -1),
	Vector3(0.075, 0.67, -1), Vector3(-0.91, -0.14, -1.32),
]
const CAMERA_FOVS := [59.0, 57.0, 63.0, 34.0, 44.0]
# J2000 right ascension, declination and relative visual brightness in Taurus.
# Gamma, delta 1/2/3, epsilon, theta 1/2, kappa 1/2, upsilon, 71/80/81 Tau, Aldebaran.
const TAURUS := [
	Vector3(64.94835, 15.62764, 0.53), Vector3(65.73375, 17.54252, 0.49),
	Vector3(65.85416, 17.44387, 0.21), Vector3(66.02406, 17.92791, 0.37),
	Vector3(67.15416, 19.18043, 0.62), Vector3(67.14312, 15.96222, 0.42),
	Vector3(67.16528, 15.87088, 0.68), Vector3(66.82274, 22.81358, 0.34),
	Vector3(66.86896, 22.99637, 0.20), Vector3(66.57675, 22.29398, 0.33),
	Vector3(67.11016, 15.73606, 0.24), Vector3(67.94412, 15.69194, 0.23),
	Vector3(68.02008, 15.85158, 0.17), Vector3(68.98016, 16.50930, 1.00),
]

var phase := 0.0
var totality := 0.0
var contact := 0.0
var lensing := false
var shutter_open := false
var exposures := 0
var flash := 0.0
var camera := Camera3D.new()
var plate: Node3D
var models: Array[Node3D] = []

var playing := false
var show_controls := true
var preset := 0
var time := 0.0
var weather_time := 0.0
var cloud_gap := 0.0
var plate_command := false
var plate_position := 0.0
var latent_exposure := false
var last_tick := -1
var plate_home: Vector3
var shutter: Node3D
var pendulum: Node3D
var crowns: Array[Node3D] = []
var sky_material := ShaderMaterial.new()
var sea_material := ShaderMaterial.new()
var rain_material := ShaderMaterial.new()
var environment := Environment.new()
var camera_settings := CameraAttributesPractical.new()
var sunlight := DirectionalLight3D.new()
var fill := OmniLight3D.new()
var sky_dial := Label.new()
var title := Label.new()
var detail := Label.new()
var controls := Label.new()
var exposure_flash := ColorRect.new()
var tick_audio := AudioStreamPlayer3D.new()
var shutter_audio := AudioStreamPlayer3D.new()
var sea_audio := AudioStreamPlayer.new()


@export var showcase_controls := false


func _ready() -> void:
	for model_name in MODEL_NAMES:
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if DisplayServer.get_name() == "headless":
			state.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_DISCARD_TEXTURES
		var error := document.append_from_file(DIR + "assets/" + model_name + ".glb", state)
		if error != OK:
			push_error("Cannot load %s: %s" % [model_name, error_string(error)])
			get_tree().quit(1)
			return
		var model := document.generate_scene(state) as Node3D
		models.append(model)
		add_child(model)

	plate = models[0].find_child("PlateHolder", true, false) as Node3D
	plate_home = plate.position
	shutter = models[0].find_child("Shutter", true, false) as Node3D
	pendulum = models[3].find_child("Pendulum", true, false) as Node3D
	for i in range(7):
		var crown := models[2].find_child("PalmCrown%d" % i, true, false) as Node3D
		crowns.append(crown)

	_build_environment()
	_build_ocean()
	_build_display()
	_build_sound()
	select_preset(0)


func _build_environment() -> void:
	sky_material.shader = preload("eclipse_sky.gdshader")
	sky_material.set_shader_parameter("sun_direction", SUN)
	sky_material.set_shader_parameter("hyades", _hyades_directions())
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = 0.28
	environment.glow_enabled = true
	environment.glow_intensity = 0.65
	environment.glow_strength = 0.93
	environment.glow_bloom = 0.042
	environment.glow_hdr_threshold = 0.72
	environment.ssr_enabled = true
	environment.ssr_max_steps = 24
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	add_child(sunlight)
	sunlight.position = SUN * 12.0
	sunlight.look_at(Vector3.ZERO)
	sunlight.shadow_enabled = true
	sunlight.directional_shadow_max_distance = 33.0

	fill.position = Vector3(1.12, 2.1, 0.62)
	fill.omni_range = 5.5
	fill.light_color = Color("#ffe0a4")
	add_child(fill)

	camera.attributes = camera_settings
	camera.far = 20000.0
	camera.near = 0.055
	add_child(camera)
	camera.make_current()
	camera_settings.dof_blur_far_distance = 2.3
	camera_settings.dof_blur_far_transition = 1.5
	camera_settings.dof_blur_near_distance = 0.63
	camera_settings.dof_blur_near_transition = 0.29
	camera_settings.dof_blur_amount = 0.106
	RenderingServer.camera_attributes_set_dof_blur_quality(
		RenderingServer.DOF_BLUR_QUALITY_MEDIUM, true
	)


func _hyades_directions() -> PackedVector4Array:
	# Project equatorial east and north onto the sky at 14:15 UT on Príncipe.
	var right := SUN.cross(Vector3.UP).normalized()
	var up := right.cross(SUN)
	var east := right * 0.35 + up * 0.937
	var north := right * 0.937 - up * 0.35
	var stars := PackedVector4Array()
	for entry in TAURUS:
		var ra := deg_to_rad(entry.x - 66.50)
		var dec := deg_to_rad(entry.y)
		var sun_dec := deg_to_rad(21.71)
		var direction := (SUN * (sin(sun_dec) * sin(dec) + cos(sun_dec) * cos(dec) * cos(ra))
			+ east * (cos(dec) * sin(ra))
			+ north * (cos(sun_dec) * sin(dec) - sin(sun_dec) * cos(dec) * cos(ra))).normalized()
		stars.append(Vector4(direction.x, direction.y, direction.z, entry.z))
	return stars


func _build_ocean() -> void:
	sea_material.shader = preload("atlantic.gdshader")
	sea_material.set_shader_parameter("sun_direction", SUN)
	var ocean := MeshInstance3D.new()
	ocean.name = "Atlantic"
	ocean.position.y = -148.0
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Dense around the cliff, coarse where haze absorbs distant crests.
	const SIDE := 173
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in range(SIDE):
		var v := 2.0 * float(z) / (SIDE - 1) - 1.0
		for x in range(SIDE):
			var u := 2.0 * float(x) / (SIDE - 1) - 1.0
			vertices.append(Vector3(signf(u) * pow(absf(u), 3.6), 0.0, signf(v) * pow(absf(v), 3.6)) * 11800.0)
			if z < SIDE - 1 and x < SIDE - 1:
				var a := z * SIDE + x
				indices.append_array(PackedInt32Array([a, a + 1, a + SIDE + 1, a, a + SIDE + 1, a + SIDE]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ocean.mesh = mesh
	ocean.material_override = sea_material
	add_child(ocean)


func _build_display() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var rain := ColorRect.new()
	rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rain_material.shader = preload("rain.gdshader")
	rain.material = rain_material
	canvas.add_child(rain)

	exposure_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exposure_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(exposure_flash)

	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Baskerville", "Georgia", "DejaVu Serif"])
	var sans := SystemFont.new()
	sans.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "DejaVu Sans"])
	var hud := Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hud)
	hud.add_child(title)
	title.position = Vector2(74, 862)
	title.add_theme_font_override("font", serif)
	title.add_theme_font_size_override("font_size", 64)
	hud.add_child(detail)
	detail.position = Vector2(79, 939)
	detail.add_theme_font_override("font", sans)
	detail.add_theme_font_size_override("font_size", 23)
	hud.add_child(controls)
	controls.position = Vector2(79, 1007)
	controls.add_theme_font_override("font", sans)
	controls.add_theme_font_size_override("font_size", 20)
	hud.add_child(sky_dial)
	sky_dial.position = Vector2(1515, 900)
	sky_dial.add_theme_font_override("font", serif)
	sky_dial.add_theme_font_size_override("font_size", 29)
	sky_dial.text = "●  1.75″  General relativity\n○  0.87″  Newtonian prediction"
	for label in [title, detail, controls, sky_dial]:
		label.add_theme_color_override("font_color", Color("#f8dfb1"))
		label.add_theme_color_override("font_shadow_color", Color("#080b13"))
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fit := func() -> void:
		var bounds := get_viewport().get_visible_rect().size
		var factor := minf(bounds.x / HUD_SIZE.x, bounds.y / HUD_SIZE.y)
		hud.scale = Vector2.ONE * factor
		hud.position = Vector2((bounds.x - HUD_SIZE.x * factor) / 2.0, bounds.y - HUD_SIZE.y * factor)
	get_viewport().size_changed.connect(fit)
	fit.call()


func _build_sound() -> void:
	pendulum.add_child(tick_audio)
	tick_audio.stream = _percussion(0.081, 940.0, 3)
	tick_audio.volume_db = -14.0
	tick_audio.max_distance = 12.0
	shutter.add_child(shutter_audio)
	shutter_audio.stream = _percussion(0.105, 340.0, 11)
	shutter_audio.volume_db = -6.0
	shutter_audio.max_distance = 13.0

	const RATE := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 302
	var pcm := PackedByteArray()
	pcm.resize(RATE * 6 * 2)
	var drift := 0.0
	var swell := 0.0
	for i in range(RATE * 6):
		var t := float(i) / RATE
		drift = lerpf(drift, rng.randf_range(-1.0, 1.0), 0.068)
		swell = lerpf(swell, drift, 0.028)
		var envelope := sin(PI * t / 6.0)
		var sample := (drift * 0.23 + swell * 0.52) * (0.62 + 0.38 * sin(t * TAU / 3.0))
		pcm.encode_s16(i * 2, int((sample + sin(TAU * 42.0 * t) * 0.04) * envelope * 32767.0))
	var bed := AudioStreamWAV.new()
	bed.mix_rate = RATE
	bed.format = AudioStreamWAV.FORMAT_16_BITS
	bed.data = pcm
	bed.loop_mode = AudioStreamWAV.LOOP_FORWARD
	bed.loop_end = pcm.size() / 2
	sea_audio.stream = bed
	add_child(sea_audio)
	sea_audio.play()


func _percussion(duration: float, pitch: float, seed: int) -> AudioStreamWAV:
	const RATE := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var frames := int(RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / RATE
		var envelope := exp(-t * 86.0) * minf(t * 1050.0, 1.0)
		var wave := sin(t * TAU * pitch) * 0.48 + sin(t * TAU * pitch * 2.28) * 0.20
		var texture := rng.randf_range(-0.48, 0.48) + wave
		pcm.encode_s16(i * 2, int(25200.0 * envelope * texture))
	var sound := AudioStreamWAV.new()
	sound.mix_rate = RATE
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.data = pcm
	return sound


func _unhandled_key_input(event: InputEvent) -> void:
	if showcase_controls and event is InputEventKey and event.pressed and not event.echo:
		handle_showcase_key(event.physical_keycode if event.physical_keycode != 0 else event.keycode)


func handle_showcase_key(key: Key) -> void:
	match key:
		KEY_SPACE:
			toggle_play()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			select_preset(key - KEY_1)
		KEY_E:
			toggle_plate()
		KEY_C:
			toggle_shutter()
		KEY_G:
			toggle_lensing()


func _process(delta: float) -> void:
	if playing:
		seek(time + delta)
		if time >= DURATION:
			playing = false
	advance(delta)


func select_preset(index: int) -> void:
	playing = false
	preset = index
	lensing = index == 3
	if index == 4:
		plate_command = true
	flash = 0.0
	weather_time = PRESET_TIMES[index]
	seek(PRESET_TIMES[index])
	_set_camera(index, 0.0)
	advance(0.0)


func toggle_play() -> void:
	if playing:
		playing = false
		return
	if time >= DURATION or time == PRESET_TIMES[preset]:
		select_preset(0)
		weather_time = 0.0
	playing = true


func seek(seconds: float) -> void:
	time = clampf(seconds, 0.0, DURATION)
	phase = time / DURATION
	var ingress := smoothstep(14.0, SECOND_CONTACT + 0.4, time)
	var egress := smoothstep(THIRD_CONTACT - 0.25, THIRD_CONTACT + 0.85, time)
	totality = ingress * (1.0 - egress)
	contact = maxf(exp(-pow((time - 14.05) / 0.54, 2.0)),
		0.92 * exp(-pow((time - 55.55) / 0.49, 2.0)))
	var thinning := smoothstep(8.0, 14.5, time) * (1.0 - smoothstep(56.8, 60.0, time))
	var wisp := 0.30 * exp(-pow((time - 37.5) / 2.0, 2.0))
	cloud_gap = 0.97 * thinning - wisp
	var darkness := smoothstep(5.4, 15.7, time) * (1.0 - smoothstep(55.8, 60.0, time))
	var moon_offset := -lerpf(1.86, 0.113, smoothstep(0.0, 14.0, time))
	moon_offset += 0.113 * smoothstep(14.0, 15.4, time)
	moon_offset += lerpf(0.0, 1.58, smoothstep(54.1, 60.0, time))
	sky_material.set_shader_parameter("moon_offset", moon_offset)
	sky_material.set_shader_parameter("cloud_gap", cloud_gap)
	sky_material.set_shader_parameter("contact", contact)
	sky_material.set_shader_parameter("totality", totality)
	sky_material.set_shader_parameter("darkness", darkness)
	sea_material.set_shader_parameter("darkness", darkness)
	sea_material.set_shader_parameter("storm", 1.0 - thinning)
	rain_material.set_shader_parameter("rain_strength", 1.0 - thinning)
	sunlight.light_energy = lerpf(0.65, 0.17, darkness) + contact * 1.6
	sunlight.light_color = Color("#baccdf").lerp(Color("#d4d8fb"), darkness).lerp(Color("#ffd2a2"), contact * 0.75)
	environment.ambient_light_color = Color("#a8c3df").lerp(Color("#9d9ccf"), darkness)
	environment.ambient_light_energy = lerpf(0.41, 0.25, darkness)
	sea_audio.volume_db = lerpf(-12.0, -24.0, thinning)
	if not playing:
		return

	var next := 0
	for i in range(1, PRESET_TIMES.size()):
		if time >= PRESET_TIMES[i] - 0.95:
			next = i
	if next != preset:
		lensing = next == 3
		if next == 4:
			plate_command = true
	preset = next
	if next == 4 and clear_window() and exposures == 0 and plate_position > 0.88:
		if shutter_open and time > 53.0:
			toggle_shutter()
		elif not shutter_open and time < 53.0:
			toggle_shutter()
	_set_camera(next, smoothstep(PRESET_TIMES[next] - 0.95, PRESET_TIMES[next] + 0.85, time))


func _set_camera(index: int, blend: float) -> void:
	var position: Vector3 = CAMERA_POSITIONS[index]
	var view: Vector3 = CAMERA_VIEWS[index]
	var fov: float = CAMERA_FOVS[index]
	if playing:
		var previous := maxi(index - 1, 0)
		position = (CAMERA_POSITIONS[previous] as Vector3).lerp(position, blend)
		view = (CAMERA_VIEWS[previous] as Vector3).lerp(view, blend)
		fov = lerpf(CAMERA_FOVS[previous], fov, blend)
		position.x += 0.12 * sin(time * 0.23)
		position.z -= 0.36 * smoothstep(1.0, 11.0, time) * float(index != 4)
	camera.position = position
	camera.look_at(position + view)
	camera.fov = fov
	camera_settings.dof_blur_far_enabled = index == 4
	camera_settings.dof_blur_near_enabled = index == 4
	fill.light_energy = 0.67 if index == 4 else 0.10


func toggle_plate() -> void:
	plate_command = not plate_command


func clear_window() -> bool:
	return totality > 0.9 and cloud_gap > 0.75


func toggle_shutter() -> void:
	shutter_open = not shutter_open
	var exposed := clear_window() and plate_position > 0.88
	if shutter_open:
		latent_exposure = exposed
	elif latent_exposure or exposed:
		exposures += 1
		flash = 0.54
		latent_exposure = false
	shutter_audio.play()


func toggle_lensing() -> void:
	lensing = not lensing


func advance(delta: float) -> void:
	weather_time += delta
	sky_material.set_shader_parameter("weather_time", weather_time)
	sky_material.set_shader_parameter("lensing", lensing)
	sea_material.set_shader_parameter("weather_time", weather_time)
	plate_position = lerpf(plate_position, float(plate_command), 1.0 - exp(-delta * 8.0))
	if absf(plate_position - float(plate_command)) < 0.001:
		plate_position = float(plate_command)

	plate.position = plate_home + Vector3(0.235 * (1.0 - plate_position), 0.0, 0.0)
	shutter.rotation.z = lerp_angle(shutter.rotation.z, -1.40 * float(shutter_open), 1.0 - exp(-delta * 20.0))
	if shutter_open and clear_window() and plate_position > 0.88:
		latent_exposure = true
	var rhythm := weather_time * TAU / 1.16
	pendulum.rotation.z = 0.46 * sin(rhythm)
	var tick := floori(weather_time / 0.58 + 0.5)
	if tick != last_tick:
		last_tick = tick
		if preset == 4:
			tick_audio.play()
	for i in range(crowns.size()):
		var sway := 0.026 + 0.031 * totality
		crowns[i].rotation.x = sway * sin(weather_time * 1.68 + i * 1.44)
		crowns[i].rotation.z = sway * cos(weather_time * 1.26 + i * 0.74)
	flash *= exp(-delta * 13.0)
	exposure_flash.color = Color(1.0, 0.89, 0.66, flash)
	_update_hud()


func _update_hud() -> void:
	title.visible = show_controls
	detail.visible = show_controls
	controls.visible = show_controls
	sky_dial.visible = lensing
	title.text = PRESET_TITLES[preset]
	if preset == 0:
		detail.text = "ROÇA SUNDY, PRÍNCIPE   ·   29 MAY 1919"
	elif preset == 4:
		var holder := "Plate seated" if plate_position > 0.88 else "Plate withdrawn"
		var latch := "Shutter open" if shutter_open else "Shutter closed"
		detail.text = "%s   /   %s   /   Exposures %02d" % [holder, latch, exposures]
	elif totality > 0.9:
		var elapsed := clampf((time - SECOND_CONTACT) / (THIRD_CONTACT - SECOND_CONTACT), 0.0, 1.0)
		detail.text = "%03d / %d seconds of totality   ·   HYADES, TAURUS" % [
			roundi(elapsed * TOTALITY_SECONDS), int(TOTALITY_SECONDS)]
	else:
		detail.text = "THE LAST LIGHT THROUGH THE LUNAR VALLEYS"
	controls.text = "SPACE  Play / pause     1–5  Views     E  Plate     C  Shutter     G  Deflection"
	if not showcase_controls:
		controls.text += "     F12  Stills"
