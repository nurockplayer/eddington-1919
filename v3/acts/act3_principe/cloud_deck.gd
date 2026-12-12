extends RefCounted

signal textures_ready

const EFFECT := preload("res://addons/SunshineClouds2/SunshineClouds.gd")
const SETTLED_COMPUTE := preload("res://addons/SunshineClouds2/SunshineCloudsCompute.glsl")
const ARRIVAL_COMPUTE := preload("res://v3/acts/act3_principe/cloud_deck.glsl")
const HEIGHT := preload("res://v3/acts/act3_principe/cloud_height.tres")

const WIND := Vector3(0.48, 0.0, -0.877)
const LOWER_CENTRE := Vector3(-1330.0, 1510.0, -730.0)
const UPPER_CENTRE := Vector3(-3440.0, 3840.0, -1910.0)

var effect := EFFECT.new()
var _has_render_device := RenderingServer.get_rendering_device() != null


func install(target: Node, resolution_scale: int) -> void:
	effect.enabled = false
	effect.compute_shader = SETTLED_COMPUTE
	effect.accumulation_decay = 0.0
	effect.atmospheric_density = 0.0
	effect.cloud_floor = 650.0
	effect.cloud_ceiling = 5150.0
	effect.clouds_coverage = 0.86
	effect.minimum_cloud_shape = 0.14
	effect.clouds_sharpness = 0.5
	effect.clouds_detail_power = 0.70
	effect.clouds_powder = 0.5
	effect.clouds_anisotropy = 0.28
	effect.lighting_density = 0.82
	effect.lighting_sharpness = 0.50
	effect.large_noise_scale = 11000.0
	effect.medium_noise_scale = 4300.0
	effect.small_noise_scale = 1700.0
	effect.extra_large_noise_scale = 34000.0
	effect.curl_noise_strength = 380.0
	effect.wind_direction = WIND
	effect.wind_swept_range = 0.5
	effect.resolution_scale = resolution_scale
	effect.max_step_count = 120.0
	effect.max_lighting_steps = 10.0
	effect.min_step_distance = 75.0
	effect.max_step_distance = 220.0
	effect.lighting_travel_distance = 1600.0
	effect.blur_power = 0.7
	effect.ambient_occlusion_color = Color(0.26, 0.31, 0.42, 0.75)
	effect.height_gradient = HEIGHT
	var compositor := Compositor.new()
	compositor.compositor_effects = [effect]
	target.compositor = compositor

	if not _has_render_device:
		return
	# Loading these textures starts procedural noise generation even in headless runs.
	effect.extra_large_noise_patterns = load("res://addons/SunshineClouds2/NoiseTextures/ExtraLargeScaleNoise.tres")
	effect.large_scale_noise = load("res://addons/SunshineClouds2/NoiseTextures/LargeScaleNoise.tres")
	effect.medium_scale_noise = load("res://addons/SunshineClouds2/NoiseTextures/MediumScaleNoise.tres")
	effect.small_scale_noise = load("res://addons/SunshineClouds2/NoiseTextures/SmallScaleNoise.tres")
	var weather := effect.extra_large_noise_patterns
	if weather.get_image() == null:
		await weather.changed
	for volume in [effect.large_scale_noise, effect.medium_scale_noise, effect.small_scale_noise]:
		# Claim the placeholder before reading a volume that is still generating.
		volume.get_rid()
		if volume.get_data().size() != volume.get_depth():
			await volume.changed
	effect.enabled = true
	textures_ready.emit()


func seek(clock: float, c3: float, weather: Vector2, sun: Vector3, daylight: float,
		horizon: Vector3, bead: Vector4, day_gain: float, arriving: bool, returning: bool) -> void:
	var update := _apply_weather.bind(clock, c3, weather, sun, daylight, horizon, bead, day_gain, arriving, returning)
	if _has_render_device:
		RenderingServer.call_on_render_thread(update)
	else:
		update.call()


func _apply_weather(clock: float, c3: float, weather: Vector2, sun: Vector3, daylight: float,
		horizon: Vector3, bead: Vector4, day_gain: float, arriving: bool, returning: bool) -> void:
	var compute := ARRIVAL_COMPUTE if arriving or returning else SETTLED_COMPUTE
	if effect.compute_shader != compute:
		effect.compute_shader = compute
		effect.refresh_compute()
	var storm := 1.0 - smoothstep(-150.0, -10.0, clock)
	var veil_density := lerpf(0.013, 0.42, pow(clampf(inverse_lerp(0.65, 1.10, weather.x), 0.0, 1.0), 3.9))
	effect.cloud_floor = lerpf(390.0, 650.0, storm)
	effect.clouds_density = lerpf(veil_density, 0.205, storm)
	effect.clouds_coverage = lerpf(0.75, 0.86, storm)
	effect.storm_weight = storm
	effect.horizon_light = horizon
	effect.late_thinning = smoothstep(c3 * 2.0 / 3.0, c3, clock) if clock < c3 else 0.0
	effect.contact_bead = bead
	# The Act 3 compute shader uses ambient alpha for the daylight gain and its sign for egress.
	effect.cloud_ambient_color.a = -day_gain if returning else day_gain
	effect.extra_large_scale_clouds_position = Vector3(1040, 0, -2310) + WIND * clock * 12.0
	effect.large_scale_clouds_position = Vector3(3650, 810, 1300) + WIND * clock * 17.0
	effect.medium_scale_clouds_position = Vector3(-785, 270, 1400) + WIND * clock * 23.0
	effect.detail_clouds_position = WIND * clock * 28.0
	effect.wind_swept_strength = (clock + 150.0) * 11.0
	effect.cloud_ambient_tint = Color(0.047, 0.057, 0.075).lerp(Color(0.13, 0.15, 0.19), daylight)
	effect.directional_lights_data = [
		Vector4(sun.x, sun.y, sun.z, 10),
		Vector4(0.86, 0.91, 1.0, 0.13 + 0.38 * daylight),
	]

	# Two gaps in the weather volume drift across the site on the same wind.
	# Their positions never inherit the current Sun vector.
	var crossing := WIND * (clock - c3 - 17.0) * 43.0
	var lower := LOWER_CENTRE + crossing + WIND * effect.wind_swept_strength * 0.39
	var upper := UPPER_CENTRE + crossing
	effect.point_effector_data = [
		Vector4(lower.x, lower.y, lower.z, 810),
		Vector4(-1.6 * weather.y, 0, 0, 0),
		Vector4(upper.x, upper.y, upper.z, 1050),
		Vector4(-1.6 * weather.y, 0, 0, 0),
	]
	effect.lights_updated = true
