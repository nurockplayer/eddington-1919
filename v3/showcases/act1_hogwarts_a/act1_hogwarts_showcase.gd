extends Node3D

const NIGHT_SKY := preload("night_sky.gdshader")
const MOON_SHAFT := preload("moon_shaft.gdshader")
const RESOLUTION := Vector2i(1920, 1080)
const CAPTURE_RESERVATION := ".capture-in-progress"
const CAPTURE_INDEX := "index.md"
const SUN_POSITION := Vector3(-1.30, 2.40, -0.76)
const LAMP_POSITION := Vector3(-4.67, 1.85, -1.98)
const SLIT_LIGHT := Vector3(-0.12, 8.97, -6.76)
const MOON_POOL := Vector3(-2.55, 0.04, 0.34)
const TOUR_DWELL := 8.0
const PRESETS := [
	{"title": "Grand Cathedral Wide", "slug": "01-grand-cathedral-wide",
		"eye": Vector3(4.45, 1.28, 6.15), "aim": Vector3(-0.36, 3.59, -1.84), "fov": 59.0, "dof": 0.0},
	{"title": "Brass Orrery Macro", "slug": "02-brass-orrery-macro",
		"eye": Vector3(-0.46, 2.07, 1.92), "aim": Vector3(-1.30, 2.04, -0.69), "fov": 42.0, "dof": 0.145},
	{"title": "Mezzanine Gallery Overlook", "slug": "03-mezzanine-gallery-overlook",
		"eye": Vector3(6.73, 5.32, 0.84), "aim": Vector3(-2.67, 1.43, -1.37), "fov": 50.0, "dof": 0.0},
	{"title": "Moonlit Dome Slit Silhouette", "slug": "04-moonlit-dome-slit-silhouette",
		"eye": Vector3(4.31, 2.05, 2.42), "aim": Vector3(0.38, 4.58, -4.25), "fov": 47.0, "dof": 0.0},
	{"title": "Einstein's 1915 Desk", "slug": "05-einsteins-1915-desk",
		"eye": Vector3(-2.56, 2.51, 0.07), "aim": Vector3(-3.83, 1.48, -1.48), "fov": 41.0, "dof": 0.125},
]

@onready var camera: Camera3D = $Camera
@onready var shutter: Node3D = $Dome.find_child("Shutter", true, false)
@onready var azimuth: Node3D = $Telescope.find_child("TelescopeAzimuth", true, false)
@onready var rotor: Node3D = $Orrery.find_child("OrreryRotor", true, false)
@onready var earth: Node3D = $Orrery.find_child("EarthCarrier", true, false)
@onready var mercury: Node3D = $Orrery.find_child("MercuryCarrier", true, false)

var preset_index := 0
var camera_eye := Vector3.ZERO
var camera_aim := Vector3.ZERO
var orbit_offset := Vector2.ZERO
var dolly := 1.0
var elapsed := 0.0
var tour := false
var tour_left := TOUR_DWELL
var shutter_closed := false
var fast_spin := false
var spin_rate := 0.075
var phase_goal := 0.0
var phase := 0.0
var dragging := false
var dragging_orrery := false
var capturing := false
var optics := CameraAttributesPractical.new()
var caption := Label.new()


func _ready() -> void:
	_make_atmosphere()
	_make_lights()
	_make_moonbeams()
	_make_particles()
	_make_caption()
	camera.attributes = optics
	get_viewport().msaa_3d = Viewport.MSAA_2X
	_select_preset(0, true)
	var args := OS.get_cmdline_user_args()
	var capture_arg := args.find("--capture-dir")
	if capture_arg >= 0:
		if capture_arg + 1 == args.size() or args[capture_arg + 1].is_empty():
			push_error("Supply a destination after --capture-dir.")
			get_tree().quit(2)
		else:
			_capture_all.call_deferred(args[capture_arg + 1])


func _make_atmosphere() -> void:
	var world := WorldEnvironment.new()
	world.name = "Atmosphere"
	var night := ShaderMaterial.new()
	night.shader = NIGHT_SKY
	var sky := Sky.new()
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.sky_material = night
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.08
	environment.tonemap_white = 5.0
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.html("879ac1")
	environment.ambient_light_energy = 0.53
	environment.ambient_light_sky_contribution = 0.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	environment.glow_strength = 0.75
	environment.glow_bloom = 0.035
	environment.glow_hdr_threshold = 1.45
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.012
	environment.volumetric_fog_albedo = Color.html("acb9d0")
	environment.volumetric_fog_ambient_inject = 0.022
	environment.volumetric_fog_length = 36.0
	environment.ssao_enabled = true
	environment.ssao_radius = 0.44
	environment.ssao_intensity = 1.05
	world.environment = environment
	add_child(world)

	var reflection := ReflectionProbe.new()
	reflection.name = "DomeReflection"
	reflection.position = Vector3(-1.5, 2.8, -0.4)
	reflection.size = Vector3(14.0, 15.0, 15.0)
	reflection.max_distance = 24.0
	reflection.intensity = 0.70
	reflection.interior = true
	add_child(reflection)


func _make_lights() -> void:
	var moon := SpotLight3D.new()
	moon.name = "MoonKey"
	moon.position = SLIT_LIGHT
	moon.light_color = Color.html("9fbcff")
	moon.light_energy = 9.8
	moon.light_volumetric_fog_energy = 1.15
	moon.light_size = 0.17
	moon.spot_range = 18.0
	moon.spot_angle = 26.0
	moon.spot_attenuation = 1.35
	moon.spot_angle_attenuation = 1.1
	moon.shadow_enabled = true
	add_child(moon)
	moon.look_at(MOON_POOL)

	var rim := DirectionalLight3D.new()
	rim.name = "WinterSkyRim"
	rim.position = Vector3(0.9, 9.2, -8.8)
	rim.light_color = Color.html("a5b8ff")
	rim.light_energy = 0.62
	rim.light_volumetric_fog_energy = 0.08
	rim.shadow_enabled = true
	rim.directional_shadow_max_distance = 37.0
	add_child(rim)
	rim.look_at(Vector3(-1.1, 1.4, 0.85))

	var dome_fill := _omni("DomeBounce", Vector3(1.1, 5.20, 1.3), Color.html("7b96d6"), 1.22, 15.0, false)
	dome_fill.light_volumetric_fog_energy = 0.07
	var floor_fill := _omni("SlateBounce", Vector3(-0.7, 0.85, 3.3), Color.html("8498c5"), 0.54, 9.8, false)
	floor_fill.light_volumetric_fog_energy = 0.02

	for name_pattern in ["Sun_SunGold", "*_LampGlass", "*_Flame", "*_FlameHalo", "*_WindowGlass"]:
		var mesh := find_child(name_pattern, true, false) as MeshInstance3D
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sun := _omni("OrrerySunLight", SUN_POSITION, Color.html("ffb363"), 5.60, 14.4, true)
	sun.light_size = 0.105
	sun.omni_attenuation = 1.06
	sun.light_volumetric_fog_energy = 0.29
	var lamp := _omni("LampLight", LAMP_POSITION, Color.html("ffbe7c"), 3.9, 5.2, true)
	lamp.light_size = 0.09
	lamp.omni_attenuation = 1.22
	lamp.light_volumetric_fog_energy = 0.28
	var desk_fill := _omni("DeskBounce", Vector3(-3.46, 2.1, -0.62), Color.html("e9b183"), 0.46, 4.4, false)
	desk_fill.light_volumetric_fog_energy = 0.035


func _omni(label: String, at: Vector3, tint: Color, energy: float, reach: float, shadows: bool) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = label
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = shadows
	add_child(light)
	return light


func _make_moonbeams() -> void:
	var beams := Node3D.new()
	beams.name = "Moonbeams"
	add_child(beams)
	var axis := (SLIT_LIGHT - MOON_POOL).normalized()
	var across := Vector3.FORWARD.cross(axis).normalized()
	var forward := across.cross(axis).normalized()
	var basis := Basis(across, axis, forward).orthonormalized()
	for i in range(3):
		var layer := MeshInstance3D.new()
		layer.name = "LightShaft%d" % (i + 1)
		var volume := CylinderMesh.new()
		volume.top_radius = 0.27 + 0.14 * i
		volume.bottom_radius = 0.73 + 0.48 * i
		volume.height = SLIT_LIGHT.distance_to(MOON_POOL)
		volume.radial_segments = 64
		volume.rings = 12
		volume.cap_top = false
		volume.cap_bottom = false
		var rays := ShaderMaterial.new()
		rays.shader = MOON_SHAFT
		rays.set_shader_parameter("density", [0.095, 0.061, 0.043][i])
		rays.set_shader_parameter("streak", [7.0, 13.0, 17.0][i])
		layer.mesh = volume
		layer.material_override = rays
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.transform = Transform3D(basis, (SLIT_LIGHT + MOON_POOL) * 0.5 + across * ((i - 1) * 0.13))
		beams.add_child(layer)


func _make_particles() -> void:
	_particles("MoonDust", SLIT_LIGHT.lerp(MOON_POOL, 0.55), Vector3(1.15, 2.18, 1.76),
		Color.html("e9c38c"), 170, false)
	_particles("LampDust", LAMP_POSITION + Vector3(0.49, 0.18, 0.14), Vector3(0.62, 0.49, 0.63),
		Color.html("ffd38c"), 38, false)
	for i in range(4):
		var angle := TAU * i / 4.0
		_particles("WindowSleet%d" % (i + 1), Vector3(sin(angle) * 9.3, 5.05, cos(angle) * 9.3),
			Vector3(7.8, 2.6, 1.0) if i % 2 == 0 else Vector3(1.0, 2.6, 7.8),
			Color.html("aeccee"), 118, true)


func _particles(label: String, at: Vector3, extents: Vector3, tint: Color, number: int, snow: bool) -> void:
	var emitter := GPUParticles3D.new()
	emitter.name = label
	emitter.position = at
	emitter.amount = number
	emitter.lifetime = 6.0 if snow else 10.0
	emitter.preprocess = emitter.lifetime
	emitter.visibility_aabb = AABB(-extents - Vector3(2, 7, 2), 2 * extents + Vector3(4, 9, 4))
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = extents
	motion.direction = Vector3(0.31, -1, 0.14) if snow else Vector3(0.60, 0.18, -0.42)
	motion.spread = 17.0 if snow else 49.0
	motion.gravity = Vector3(0.10, -0.12, 0.02) if snow else Vector3(-0.012, 0.006, 0.005)
	motion.initial_velocity_min = 0.46 if snow else 0.055
	motion.initial_velocity_max = 0.85 if snow else 0.165
	motion.scale_min = 0.42
	motion.scale_max = 1.45
	var life := Gradient.new()
	life.set_color(0, Color(0.03, 0.03, 0.03))
	life.set_color(1, Color(0.03, 0.03, 0.03))
	life.add_point(0.22, Color.WHITE)
	life.add_point(0.72, Color.WHITE)
	var ramp := GradientTexture1D.new()
	ramp.gradient = life
	motion.color_ramp = ramp
	emitter.process_material = motion
	var grain := SphereMesh.new()
	grain.radius = 0.010 if snow else 0.006
	grain.height = grain.radius * (3.4 if snow else 2.0)
	grain.radial_segments = 6
	grain.rings = 2
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.albedo_color = tint * (0.73 if snow else 1.30)
	grain.material = glow
	emitter.draw_pass_1 = grain
	add_child(emitter)


func _make_caption() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "ControlsCaption"
	add_child(canvas)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	caption.position = Vector2(28.0, -45.0)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_color_override("font_color", Color.html("dbcebb"))
	caption.add_theme_color_override("font_shadow_color", Color(0.025, 0.022, 0.019, 0.9))
	caption.add_theme_constant_override("shadow_offset_y", 2)
	caption.add_theme_font_size_override("font_size", 16)
	canvas.add_child(caption)


func _select_preset(index: int, cut := false) -> void:
	preset_index = posmod(index, PRESETS.size())
	orbit_offset = Vector2.ZERO
	dolly = 1.0
	tour_left = TOUR_DWELL
	caption.text = "%s    •    1–5 Views    Space Tour    R Shutter    O Orrery    F12 Capture" % PRESETS[preset_index]["title"]
	if cut:
		_update_camera(1.0, false)


func _process(delta: float) -> void:
	if capturing:
		return
	elapsed += delta
	if tour:
		tour_left -= delta
		if tour_left <= 0.0:
			_select_preset(preset_index + 1)
	spin_rate = lerpf(spin_rate, 0.72 if fast_spin else 0.075, 1.0 - exp(-delta * 1.7))
	phase_goal += spin_rate * delta
	phase = lerpf(phase, phase_goal, 1.0 - exp(-delta * 4.2))
	_pose_orrery(phase)
	var damper := 1.0 - exp(-delta * 2.5)
	shutter.rotation.x = lerpf(shutter.rotation.x, -0.62 if shutter_closed else 0.0, damper)
	azimuth.rotation.y = lerpf(azimuth.rotation.y, 0.245 if shutter_closed else 0.0, damper)
	_update_camera(1.0 - exp(-delta * 1.85), true)


func _pose_orrery(angle: float) -> void:
	rotor.rotation.y = angle
	earth.rotation.y = angle * 1.31
	mercury.rotation.y = -angle * 2.13


func _update_camera(weight: float, sway: bool) -> void:
	var shot: Dictionary = PRESETS[preset_index]
	var target: Vector3 = shot["aim"]
	var eye: Vector3 = shot["eye"]
	var offset := (eye - target).rotated(Vector3.UP, orbit_offset.x)
	var side := offset.cross(Vector3.UP).normalized()
	offset = offset.rotated(side, orbit_offset.y)
	var desired := target + offset * dolly
	var floor_offset := Vector2(desired.x, desired.z).limit_length(7.72)
	desired = Vector3(floor_offset.x, clampf(desired.y, 0.48, 7.35), floor_offset.y)
	camera_eye = camera_eye.lerp(desired, weight)
	camera_aim = camera_aim.lerp(target, weight)
	var breathing := Vector3(sin(elapsed * 0.86), sin(elapsed * 1.14 + 0.4), 0.0) * 0.013 if sway else Vector3.ZERO
	camera.look_at_from_position(camera_eye + breathing, camera_aim)
	camera.fov = lerpf(camera.fov, shot["fov"], weight)
	var focus := camera_eye.distance_to(camera_aim)
	optics.dof_blur_amount = lerpf(optics.dof_blur_amount, shot["dof"], weight)
	optics.dof_blur_far_enabled = optics.dof_blur_amount > 0.008
	optics.dof_blur_near_enabled = optics.dof_blur_far_enabled
	optics.dof_blur_far_distance = focus + 0.44
	optics.dof_blur_far_transition = 1.52
	optics.dof_blur_near_distance = maxf(0.16, focus - 0.62)
	optics.dof_blur_near_transition = 0.68


func _unhandled_input(event: InputEvent) -> void:
	if capturing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				tour = false
				_select_preset(event.keycode - KEY_1)
			KEY_SPACE:
				tour = not tour
				tour_left = TOUR_DWELL
			KEY_R:
				shutter_closed = not shutter_closed
			KEY_O:
				fast_spin = not fast_spin
			KEY_F12:
				var stamp := Time.get_datetime_string_from_system(true).replace(":", "-") + "Z"
				_capture_all.call_deferred(OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
					.path_join("Cambridge Observatory").path_join(stamp))
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				dragging = event.pressed
				dragging_orrery = dragging and event.button_index == MOUSE_BUTTON_LEFT and _points_at_orrery(event.position)
				if dragging:
					tour = false
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var step := 0.925 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.081
					dolly = clampf(dolly * step, 0.70, 1.20)
	elif event is InputEventMouseMotion and dragging:
		if dragging_orrery:
			phase_goal += event.relative.x * 0.018 + event.relative.y * 0.009
		else:
			orbit_offset.x = clampf(orbit_offset.x - event.relative.x * 0.0045, -0.78, 0.78)
			orbit_offset.y = clampf(orbit_offset.y - event.relative.y * 0.0045, -0.39, 0.44)


func _points_at_orrery(pointer: Vector2) -> bool:
	var origin := camera.project_ray_origin(pointer)
	var ray := camera.project_ray_normal(pointer)
	var to_sun := SUN_POSITION - origin
	var depth := to_sun.dot(ray)
	return depth > 0.0 and (to_sun - ray * depth).length_squared() < 1.21


func _capture_all(directory: String) -> void:
	if capturing:
		return
	capturing = true
	var destination := ProjectSettings.globalize_path(directory)
	if not destination.is_absolute_path():
		destination = OS.get_environment("PWD").path_join(destination)
	var error := DirAccess.make_dir_recursive_absolute(destination)
	if error != OK:
		push_error("Cannot create capture directory %s: %s" % [destination, error_string(error)])
		get_tree().quit(1)
		return
	var folder := DirAccess.open(destination)
	if folder == null:
		push_error("Cannot open capture directory %s: %s" % [destination, error_string(DirAccess.get_open_error())])
		get_tree().quit(1)
		return
	error = folder.make_dir(CAPTURE_RESERVATION)
	if error != OK:
		push_error("Cannot reserve capture directory %s: %s" % [destination, error_string(error)])
		get_tree().quit(1)
		return
	var output_names := PackedStringArray([CAPTURE_INDEX])
	for shot in PRESETS:
		output_names.append(shot["slug"] + ".png")
	for filename in output_names:
		if folder.file_exists(filename) or folder.dir_exists(filename) or folder.is_link(filename):
			push_error("Capture would overwrite %s. Choose a fresh capture directory." % destination.path_join(filename))
			_finish_capture(folder, 1)
			return
	if DisplayServer.get_name() == "headless":
		push_error("Captures require a windowed Forward+ renderer.")
		_finish_capture(folder, 2)
		return

	print("CAPTURE staging")
	caption.hide()
	var viewport := SubViewport.new()
	viewport.size = RESOLUTION
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.world_3d = get_viewport().world_3d
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.use_taa = true
	viewport.positional_shadow_atlas_size = 4096
	add_child(viewport)
	var lens := Camera3D.new()
	lens.near = camera.near
	lens.far = camera.far
	lens.attributes = optics
	viewport.add_child(lens)
	lens.make_current()
	get_viewport().disable_3d = true

	print("CAPTURE draw expected")
	var receipt := PackedStringArray(["# Cambridge Observatory · capture receipt", "",
		"Command `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"), "",
		"Godot `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"), "",
		"| State | Locale | Text scale | Reduced motion | Size | Captured |",
		"| --- | --- | --- | --- | --- | --- |"])
	for i in range(PRESETS.size()):
		_select_preset(i, true)
		_pose_orrery(0.12 + i * 0.173)
		lens.global_transform = camera.global_transform
		lens.fov = camera.fov
		for frame_index in range(20 if i == 0 else 12):
			await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		var filename: String = PRESETS[i]["slug"] + ".png"
		error = image.save_png(destination.path_join(filename))
		if error != OK:
			push_error("Cannot save %s: %s" % [filename, error_string(error)])
			_finish_capture(folder, 1)
			return
		if i == 0:
			print("CAPTURE first frame saved")
		receipt.append("| [%s](%s) | en | 1.0 | off | %d × %d | %s UTC |" %
			[PRESETS[i]["title"], filename, image.get_width(), image.get_height(),
				Time.get_datetime_string_from_system(true).replace("T", " ")])
		print("%s %d×%d" % [filename, image.get_width(), image.get_height()])
	var index := FileAccess.open(destination.path_join(CAPTURE_INDEX), FileAccess.WRITE)
	if index == null:
		push_error("Cannot write capture receipt: %s" % error_string(FileAccess.get_open_error()))
		_finish_capture(folder, 1)
		return
	index.store_string("\n".join(receipt) + "\n")
	index.close()
	_finish_capture(folder, 0)


func _finish_capture(folder: DirAccess, exit_code: int) -> void:
	var error := folder.remove(CAPTURE_RESERVATION)
	if error != OK:
		push_error("Cannot release capture directory %s: %s" % [folder.get_current_dir(), error_string(error)])
		get_tree().quit(1)
		return
	if exit_code == 0:
		print("CAPTURE done")
	get_tree().quit(exit_code)
