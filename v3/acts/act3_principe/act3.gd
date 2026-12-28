extends Node3D

signal shelter_reflection_update_requested
signal dark_slide_availability_changed(available: bool)

const DATA := preload("res://v3/acts/act3_principe/sky_1919.json")
const CLOUD_DECK := preload("res://v3/acts/act3_principe/cloud_deck.gd")
const SKY_SHADER := preload("res://v3/acts/act3_principe/principe.gdshader")
const HORIZON_STRIP := preload("res://v3/acts/act3_principe/act3-horizon-strip-v1.png")
const HORIZON_PALE_MASKS := preload("res://v3/acts/act3_principe/act3-horizon-strip-v1-pale-v2-masks.png")
const START := -150.0
const C2 := 0.0
const CONTACT_FALL := -10.0
const C2_CROSSOVER := 1.25
const INGRESS_BEAD_GAINS := [5.5, 18.5, 1.0]
# Gaussian width, start of the outer taper and cutoff, in solar radii.
const INGRESS_FLARE_FALLOFF := Vector3(1.42, 2.2, 3.55)
const CORONA_ARRIVAL := 2.5
const TOTALITY_EXPOSURE := 4.2
const C3_CROSSOVER := 2.5
const C3_DAYLIGHT_RESTORED := 30.0
const STAGE_AZIMUTH := 319.0

@export var playing := true
@export_enum("Thinnest", "Thin", "Thick") var cloud_state := 1

var c3: float
var sky_material := ShaderMaterial.new()
var plate_exposure_seconds := 0.0
var environment := Environment.new()
var cloud_deck := CLOUD_DECK.new()
var mirror_cloud_deck := CLOUD_DECK.new()

var _data: Dictionary
var _c2_gmt: float
var _clock := START
var _slide_opened_at := -1.0
var _transmitted_seconds := 0.0
var _plates: Dictionary = {}
var _latitude: float
var _moon_at_c2: Vector2
var _moon_at_c3: Vector2
var _previous_msaa_3d: Viewport.MSAA
var _previous_screen_space_aa: Viewport.ScreenSpaceAA
var _reflection_phase_starts: PackedFloat64Array
var _reflection_phase := -1
var _reflection_cloud_state := -1

@onready var _sun: DirectionalLight3D = $Sun
@onready var _sea_material: ShaderMaterial = $Stage/Atlantic.material_override
@onready var _rig = $Stage/PrincipeRig
@onready var _dark_slide := _rig.find_child("dark_slide", true, false) as Node3D
@onready var _slide_rest := _dark_slide.position
@onready var _sea_opening: AreaLight3D = $Stage/SeaOpening
@onready var _shelter_reflections: ReflectionProbe = $Stage/ShelterReflections
@onready var _bus: EpicEventBus = $EpicEventBus


func _enter_tree() -> void:
	var viewport := get_viewport()
	_previous_msaa_3d = viewport.msaa_3d
	_previous_screen_space_aa = viewport.screen_space_aa
	# Match the art capture viewport so the cloud compositor uses its non-MSAA pass.
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED


func _exit_tree() -> void:
	for deck in [cloud_deck, mirror_cloud_deck]:
		var clouds: SunshineCloudsGD = deck.effect
		# Keep the effect alive until its render-thread resources are released.
		RenderingServer.call_on_render_thread(func() -> void:
			clouds.enabled = false
			clouds.clear_compute())
	var viewport := get_viewport()
	viewport.msaa_3d = _previous_msaa_3d
	viewport.screen_space_aa = _previous_screen_space_aa


func _ready() -> void:
	_data = DATA.data
	var contacts: Dictionary = _data["contact_gmt_seconds"]
	_c2_gmt = contacts["c2"]
	c3 = float(contacts["c3"]) - _c2_gmt
	_reflection_phase_starts = [-120.0, CONTACT_FALL, -C2_CROSSOVER, C2, C2_CROSSOVER,
		CORONA_ARRIVAL, 9.0, c3 * 2.0 / 3.0, c3, c3 + 1.25, c3 + C3_CROSSOVER,
		c3 + 10.0, c3 + 20.0, c3 + C3_DAYLIGHT_RESTORED]
	_latitude = deg_to_rad(_data["latitude_deg"])
	$Stage.rotation.y = -deg_to_rad(STAGE_AZIMUTH)

	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("horizon_strip", HORIZON_STRIP)
	_sea_material.set_shader_parameter("totality_water_gain", Vector2(0.38, 0.23))
	_sea_material.set_shader_parameter("glow_reflection", Vector2(0.43, 0.080))
	for material in [sky_material, _sea_material]:
		material.set_shader_parameter("horizon_pale_masks", HORIZON_PALE_MASKS)
	sky_material.set_shader_parameter("sun_radius", sin(deg_to_rad(_data["sun_semidiameter_deg"])))
	var moon_radius: float = _data["moon_to_sun_radius"]
	sky_material.set_shader_parameter("moon_radius", moon_radius)
	var contact_angles: Array = _data["moon_centre_pa_deg_at_contacts"]
	_moon_at_c2 = _position_angle(contact_angles[0]) * (moon_radius - 1.0)
	_moon_at_c3 = _position_angle(contact_angles[1]) * (moon_radius - 1.0)
	var corona: Dictionary = _data["corona_pa_deg"]
	sky_material.set_shader_parameter("coronal_axes", Vector4(
		deg_to_rad(corona["east_wing"]), deg_to_rad(corona["west_wing"]),
		deg_to_rad(corona["north_plumes"]), deg_to_rad(corona["south_streamer"])))
	sky_material.set_shader_parameter("prominence_pa", deg_to_rad(corona["prominence"]))

	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = 0.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.glow_enabled = true
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_hdr_threshold = 1.05
	environment.glow_intensity = 0.38
	$WorldEnvironment.environment = environment
	# March the main cloud field at 240 × 135 in the native view.
	cloud_deck.install($WorldEnvironment, 3)
	var interior_layer := _sea_opening.light_cull_mask
	for light: DirectionalLight3D in [_sun, $CoronaFill, $HorizonRim]:
		light.light_cull_mask &= ~interior_layer
	for mesh: MeshInstance3D in _rig.find_children("*", "MeshInstance3D", true, false):
		# Preserve the mirror cell's separate visibility in the reflected camera.
		if mesh.layers == 1:
			mesh.layers |= interior_layer
	var interior_materials := {}
	var fitting_materials := {}
	for part_name in ["painted_steel_tube", "wooden_breech", "plate_carrier",
			"rear_packing_case", "metronome_case"]:
		var part: Node3D = _rig.find_child(part_name, true, false)
		var receives_probe: bool = part_name in ["wooden_breech", "plate_carrier"]
		var materials := fitting_materials if receives_probe else interior_materials
		for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			mesh.layers = interior_layer
			for surface in range(mesh.mesh.get_surface_count()):
				var original := mesh.get_active_material(surface) as StandardMaterial3D
				var slide_oak := mesh.name == &"Drawn blade and grip" \
					and original.resource_name == "Oiled carrier and slide oak"
				var key: Variant = &"dark_slide_oak" if slide_oak else original
				if not materials.has(key):
					var material := original.duplicate() as StandardMaterial3D
					material.disable_ambient_light = not receives_probe
					# Forward+ uses diffuse ambient to occlude probe specular by default.
					material.disable_specular_occlusion = receives_probe
					match original.resource_name:
						"Oiled breech oak":
							material.albedo_color *= Color(1.10, 0.99, 0.64)
							material.metallic_specular = 0.12
						"Oiled carrier and slide oak":
							material.albedo_color *= Color(1.0, 0.83, 0.57)
							if slide_oak:
								material.albedo_color *= Color(0.73, 0.73, 0.73)
							material.metallic_specular = 0.12
						"Damp sawn pine":
							material.albedo_color *= Color(0.785, 0.71, 0.57)
							material.roughness = 0.78
							material.metallic_specular = 0.15
						"Dark hardwood":
							material.albedo_color *= Color(1.0, 0.96, 0.81)
						"Lacquered brass", "Handle-worn brass", "Tarnished brass between knurls":
							if receives_probe:
								material.albedo_color *= Color(1.11, 0.94, 0.64)
					materials[key] = material
				mesh.set_surface_override_material(surface, materials[key])
	# The cloud effect owns viewport-sized buffers. The reflected camera needs its own.
	mirror_cloud_deck.install(_rig.reflected_camera, 2)
	seek(START)
	V3Soundscape.attach(self, _bus)
	_bus.enter_act(EpicEventBus.Act.PRINCIPE)
	_bus.caption_requested.emit("act3.day", EpicEventBus.Act.PRINCIPE)


func _process(delta: float) -> void:
	if playing and _clock < c3 + 30.0:
		var previous := _clock
		if _slide_opened_at >= 0.0:
			var exposed := minf(delta, c3 - _clock)
			# The optical veil attenuates the corona's light by this fraction.
			var transmission := clampf(1.0 - cloud_conditions().x, 0.0, 1.0)
			_transmitted_seconds += exposed * transmission
		seek(_clock + delta)
		if previous < C2 and _clock >= C2:
			_bus.audio_cue_requested.emit(&"c2", {})
		if previous < c3 and _clock >= c3:
			if _slide_opened_at >= 0.0:
				_close_dark_slide()
			_bus.audio_cue_requested.emit(&"c3", {})
			_bus.complete_act(EpicEventBus.Act.PRINCIPE, {"plates": _plates.duplicate()})


func can_toggle_dark_slide() -> bool:
	return _clock >= C2 and _clock < c3 and _plates.size() < ExpeditionContext.PLATE_COUNT


func active_plate_number() -> int:
	return _plates.size() + 1


func toggle_dark_slide() -> void:
	if not can_toggle_dark_slide():
		return
	if _slide_opened_at >= 0.0:
		_close_dark_slide()
		if not can_toggle_dark_slide():
			dark_slide_availability_changed.emit(false)
	else:
		_slide_opened_at = _clock
		_transmitted_seconds = 0.0
		_dark_slide.position = _slide_rest + Vector3.BACK * 0.10


func _close_dark_slide() -> void:
	var duration := minf(_clock, c3) - _slide_opened_at
	if duration > 0.0:
		_plates[active_plate_number()] = _transmitted_seconds / duration
		plate_exposure_seconds += duration
	_slide_opened_at = -1.0
	_dark_slide.position = _slide_rest


func seek(seconds: float) -> void:
	var slide_was_available := can_toggle_dark_slide()
	_clock = clampf(seconds, START, c3 + C3_DAYLIGHT_RESTORED)
	_rig.set_clock_elapsed(_clock - c3 * 0.5)
	var gmt := _c2_gmt + _clock
	var totality := _clock >= C2 and _clock < c3
	var returning := _clock >= c3 and _clock < c3 + C3_CROSSOVER
	var return_time := pow(clampf((_clock - c3) / C3_CROSSOVER, 0.0, 1.0), 1.3)
	# Quintic easing leaves the return with zero slope at both ends.
	var light_return := return_time ** 3 * (10.0 + return_time * (-15.0 + 6.0 * return_time))
	var diamond := 0.0
	var ray := 0.0
	var daylight := 0.0
	var exposure := 1.0
	var moon_offset := _moon_at_c2.lerp(_moon_at_c3, _clock / c3)
	if _clock < C2:
		daylight = 1.0 - 0.32 * smoothstep(START, CONTACT_FALL, _clock)
		if _clock > CONTACT_FALL:
			var rim: float = sky_material.get_shader_parameter("moon_radius")
			var at_start := _moon_at_c2.lerp(_moon_at_c3, CONTACT_FALL / c3).length()
			var uncovered := _uncovered_sun(moon_offset.length(), rim) / _uncovered_sun(at_start, rim)
			var light_remaining := pow(uncovered, 0.65)
			daylight = lerpf(0.22, daylight, light_remaining)
			exposure = lerpf(0.27, 1.0, light_remaining)
		diamond = 0.72 + 0.14 * _clock if _clock >= -2.0 else 0.0
		ray = smoothstep(-120.0, -88.0, _clock) * (0.20 + 0.25 * smoothstep(-88.0, C2, _clock))
		ray *= daylight
	elif _clock >= c3:
		daylight = lerpf(0.38, 0.68, smoothstep(c3 + C3_CROSSOVER, c3 + C3_DAYLIGHT_RESTORED, _clock))
		diamond = 1.0 - smoothstep(c3, c3 + 1.25, _clock)
	ray += 0.38 * diamond

	var twilight := Vector3(0.007, 0.009, 0.019).lerp(Vector3(0.011, 0.013, 0.019),
		smoothstep(1.0, 9.0, _clock))
	var zenith := twilight if totality else Vector3(0.29, 0.36, 0.43) * daylight
	var horizon := Vector3(0.34, 0.135, 0.024) * 0.62 if totality else Vector3(0.55, 0.59, 0.61) * daylight
	var alt_az := _sun_alt_az(gmt)
	var alt := deg_to_rad(alt_az.x)
	var az := deg_to_rad(alt_az.y)
	var sun := Vector3(cos(alt) * sin(az), sin(alt), -cos(alt) * cos(az))
	var pole := Vector3(0.0, sin(_latitude), -cos(_latitude))
	var north := (pole - sun * pole.dot(sun)).normalized()
	var east := north.cross(sun)

	sky_material.set_shader_parameter("sky_zenith", zenith)
	sky_material.set_shader_parameter("sky_horizon", horizon)
	sky_material.set_shader_parameter("daylight", daylight)
	var weather := cloud_conditions()
	var adaptation := clampf((_clock - C2) / 9.0, 0.0, 1.0)
	var corona_scale := lerpf(0.25, 1.0, smoothstep(C2, CORONA_ARRIVAL, _clock)) if totality else 1.0
	sky_material.set_shader_parameter("totality", totality)
	sky_material.set_shader_parameter("corona_scale", corona_scale)
	sky_material.set_shader_parameter("corona_visibility",
		1.0 - smoothstep(c3 + 0.75, c3 + C3_CROSSOVER, _clock) if returning else 0.0)
	sky_material.set_shader_parameter("sun_direction", sun)
	sky_material.set_shader_parameter("celestial_east", east)
	sky_material.set_shader_parameter("celestial_north", north)
	sky_material.set_shader_parameter("moon_offset", moon_offset)

	var shadow_exposure := lerpf(0.85, TOTALITY_EXPOSURE, pow(adaptation, 0.75)) if totality \
		else (0.85 if _clock < C2 else TOTALITY_EXPOSURE)
	environment.tonemap_exposure = shadow_exposure if totality else exposure
	environment.ambient_light_energy = 0.010 if totality else 0.72 * daylight
	environment.ambient_light_color = Color("#a2b9ed") if totality else Color("#c7d8ed")
	var rim_light := 0.018 if totality else 0.0
	var corona_light := 0.048 * (1.0 - weather.x) if totality else 0.0
	var cloud_horizon := horizon if totality else Vector3.ZERO
	var cloud_daylight := daylight
	var cloud_day_gain := 1.0
	var sky_gain := 1.0
	if _clock > -C2_CROSSOVER and _clock < 9.0:
		# Hold the far bank at its existing grade while the upper sky adapts.
		var ingress := smoothstep(-C2_CROSSOVER, C2, _clock)
		var crossover := smoothstep(-C2_CROSSOVER, C2_CROSSOVER, _clock)
		var display_exposure := lerpf(exposure, 1.95, ingress) if _clock < C2 \
			else lerpf(1.95, TOTALITY_EXPOSURE, pow(adaptation, 0.80))
		environment.tonemap_exposure = display_exposure
		sky_gain = lerpf(1.0, display_exposure / shadow_exposure, ingress)
		var daylight_at_contact := daylight if _clock < C2 else 0.22
		var day_exposure := exposure if _clock < C2 else 0.27
		cloud_daylight = daylight_at_contact * (1.0 - smoothstep(C2, C2_CROSSOVER, _clock))
		cloud_day_gain = day_exposure / display_exposure
		var day_ambient := 0.72 * daylight_at_contact * cloud_day_gain
		environment.ambient_light_energy = lerpf(day_ambient, 0.010, crossover)
		environment.ambient_light_color = Color("#c7d8ed").lerp(Color("#a2b9ed"), crossover)
		rim_light = 0.018 * crossover
		corona_light = 0.048 * (1.0 - weather.x) * crossover
		cloud_horizon = Vector3(0.34, 0.135, 0.024) * 0.62 * crossover
		ray *= (1.0 - ingress) * cloud_day_gain
		diamond *= 1.0 - ingress
	elif returning:
		# Cross over in exposed light so changing the iris cannot flash the scene.
		var display_exposure := lerpf(shadow_exposure, exposure, light_return)
		environment.tonemap_exposure = display_exposure
		cloud_day_gain = exposure / display_exposure
		environment.ambient_light_energy = lerpf(0.010 * shadow_exposure, 0.72 * daylight * exposure,
			light_return) / display_exposure
		environment.ambient_light_color = Color("#a2b9ed").lerp(Color("#c7d8ed"), light_return)
		rim_light = 0.018 * shadow_exposure * (1.0 - light_return) / display_exposure
		corona_light = 0.048 * (1.0 - weather.x) * shadow_exposure * (1.0 - light_return) / display_exposure
		# Egress packs the upper and lower cloud-shadow weights in red and green.
		cloud_horizon = Vector3(0.34 * 0.62, 1.0, 0.0) * (1.0 - light_return)
		cloud_daylight = daylight * light_return
		ray *= lerpf(0.025, 1.0, light_return) * cloud_day_gain
		diamond *= cloud_day_gain
	_grade_horizon(daylight * exposure, twilight, totality, adaptation, shadow_exposure, light_return, returning)
	var day_gain := cloud_day_gain if _clock < C2 or returning else 1.0
	sky_material.set_shader_parameter("arrival_sky_gain", Vector2(sky_gain, day_gain))
	# The inner corona arrives at C2 while the rest of the scene is still adapting.
	# Thick cloud retains the existing arrival grade.
	var inner_corona_gain := TOTALITY_EXPOSURE / environment.tonemap_exposure \
		if totality and adaptation < 1.0 and cloud_state < 2 else 1.0
	sky_material.set_shader_parameter("inner_corona_gain", inner_corona_gain)
	# Thin cloud attenuates the glint. Add a soft halo around the same limb point,
	# and fade the enhanced core and halo together before totality.
	var bead_gain := 1.0
	var flare_energy := 0.0
	if _clock < C2:
		var rise := smoothstep(-C2_CROSSOVER, -1.0, _clock)
		var fall := 1.0 - smoothstep(-0.5, C2, _clock)
		bead_gain = lerpf(1.0, INGRESS_BEAD_GAINS[cloud_state], rise * fall)
		if cloud_state == 1:
			flare_energy = 0.40 * diamond * (bead_gain - 1.0)
	sky_material.set_shader_parameter("diamond", diamond * bead_gain)
	sky_material.set_shader_parameter("ingress_flare", Vector4(flare_energy,
		INGRESS_FLARE_FALLOFF.x, INGRESS_FLARE_FALLOFF.y, INGRESS_FLARE_FALLOFF.z))
	_sun.look_at(-sun, Vector3.UP)
	_sun.light_energy = 0.52 * ray
	var sun_casts_shadows := _sun.light_energy > 0.0
	if _sun.shadow_enabled != sun_casts_shadows:
		_sun.shadow_enabled = sun_casts_shadows
	$CoronaFill.look_at(-sun, Vector3.UP)
	$CoronaFill.light_energy = corona_light
	$HorizonRim.look_at(Vector3(-sun.x, -0.09, -sun.z), Vector3.UP)
	$HorizonRim.light_energy = rim_light
	# Turn the same opening toward the working faces as the sky dims.
	var opening_twilight := smoothstep(-C2_CROSSOVER, C2_CROSSOVER, _clock) * (1.0 - light_return)
	_sea_opening.basis = Basis(Vector3.BACK, deg_to_rad(-29.0 * opening_twilight)) \
		* Basis(Vector3.UP, -PI / 2.0)
	_sea_opening.light_color = environment.ambient_light_color
	_sea_opening.light_specular = 0.045
	_sea_opening.light_energy = (3.9 * environment.ambient_light_energy + 10.6 * rim_light) \
		* lerpf(4.75, 3.275, opening_twilight) \
		* (1.0 - lerpf(0.30, 0.22, opening_twilight) * (weather.x - 0.91))
	$Stage.set_sea_light(zenith * day_gain, horizon * day_gain, sun, _clock)
	var reflection_phase := _reflection_phase_starts.bsearch(_clock, false)
	if reflection_phase != _reflection_phase or cloud_state != _reflection_cloud_state:
		_reflection_phase = reflection_phase
		_reflection_cloud_state = cloud_state
		# Reapplying UPDATE_ONCE marks the Godot probe dirty without changing its mode.
		_shelter_reflections.update_mode = ReflectionProbe.UPDATE_ONCE
		shelter_reflection_update_requested.emit()
	var limb := moon_offset.normalized() * sin(deg_to_rad(_data["sun_semidiameter_deg"]))
	var bead := (sun - (east * limb.x + north * limb.y)).normalized()
	for deck in [cloud_deck, mirror_cloud_deck]:
		deck.seek(_clock, c3, weather, sun, cloud_daylight, cloud_horizon,
			Vector4(bead.x, bead.y, bead.z, -corona_scale if corona_scale < 1.0 else diamond),
			cloud_day_gain, _clock > -C2_CROSSOVER and _clock < CORONA_ARRIVAL, returning)
	var slide_available := can_toggle_dark_slide()
	if slide_available != slide_was_available:
		dark_slide_availability_changed.emit(slide_available)


func _grade_horizon(sunlight: float, twilight: Vector3, totality: bool, adaptation: float,
		shadow_exposure: float, light_return: float, returning: bool) -> void:
	var closure := clampf((_clock - START) / (-20.0 - START), 0.0, 1.0)
	var egress := smoothstep(c3, c3 + 2.0, _clock)
	var strip_opacity := adaptation if totality else 0.0
	var egress_grade := 1.0 - egress if _clock >= c3 else 0.0
	var egress_edge := 1.0 - clampf((_clock - c3) / 0.2, 0.0, 1.0) if _clock >= c3 else 0.0
	var exposure := environment.tonemap_exposure
	# Blend the air in display light too, so the iris change cannot flash at the horizon.
	var shadow := smoothstep(C2 - 1.0, C2, _clock) * (1.0 - light_return)
	var shadow_gain := shadow_exposure / exposure
	# Preserve the v45 bank. 0.094 is the daylight × exposure just before ingress (C2−1).
	var day := clampf(inverse_lerp(0.094, 1.0, sunlight), 0.0, 1.0) if _clock < C2 else 0.0
	var bank := Color8(27, 28, 32).srgb_to_linear().lerp(Color8(126, 130, 137).srgb_to_linear(), day)
	# As the bank closes, the shrinking patch of sky is brighter relative to it.
	var pale_peak := Color8(178, 172, 158).lerp(Color8(212, 200, 174), smoothstep(-75.0, -20.0, _clock))
	var pale_light := clampf(inverse_lerp(0.094, 0.68, sunlight), 0.0, 1.0) if _clock < C2 else 0.0
	var opening := Color8(78, 72, 61).lerp(pale_peak, pale_light)
	if _clock >= c3:
		bank = Color8(64, 67, 74).srgb_to_linear()
		opening = Color8(154, 145, 124)
	for material in [sky_material, _sea_material]:
		material.set_shader_parameter("horizon_closure", closure)
		material.set_shader_parameter("horizon_strip_opacity", strip_opacity)
		material.set_shader_parameter("horizon_egress_grade", egress_grade)
		material.set_shader_parameter("horizon_egress_edge", egress_edge)
		material.set_shader_parameter("horizon_returning", returning)
		material.set_shader_parameter("horizon_bank_tint", Vector3(bank.r, bank.g, bank.b))
		material.set_shader_parameter("horizon_opening_tint", Vector3(opening.r, opening.g, opening.b))
		material.set_shader_parameter("horizon_exposure", exposure)
		material.set_shader_parameter("horizon_shadow", Vector2(shadow, shadow_gain))
		material.set_shader_parameter("horizon_twilight", twilight)


func cloud_conditions() -> Vector2:
	# Optical veil, then a transient clear patch advected in after egress.
	var late_thinning := smoothstep(c3 * 2.0 / 3.0, c3, _clock)
	var veil := 0.72 + 0.19 * cloud_state - 0.10 * late_thinning
	var clearing := smoothstep(c3 + 2.0, c3 + 15.0, _clock) * (1.0 - smoothstep(c3 + 21.0, c3 + 30.0, _clock))
	return Vector2(veil, clearing)


func sky_colour(direction: Vector3) -> Color:
	# The unoccluded air gradient used by the sky shader, in linear RGB.
	var zenith: Vector3 = sky_material.get_shader_parameter("sky_zenith")
	var horizon: Vector3 = sky_material.get_shader_parameter("sky_horizon")
	var rgb := zenith.lerp(horizon, exp(-maxf(direction.y, 0.0) * 24.0))
	return Color(rgb.x, rgb.y, rgb.z)


func _uncovered_sun(separation: float, moon_radius: float) -> float:
	# Circle intersection in solar radii near internal tangency.
	var chord := (separation * separation + 1.0 - moon_radius * moon_radius) / (2.0 * separation)
	var moon_chord := separation - chord
	var overlap := acos(clampf(chord, -1.0, 1.0))
	overlap += moon_radius * moon_radius * acos(clampf(moon_chord / moon_radius, -1.0, 1.0))
	overlap -= separation * sqrt(maxf(0.0, 1.0 - chord * chord))
	return maxf(0.0, 1.0 - overlap / PI)


func _sun_alt_az(gmt: float) -> Vector2:
	var samples: Array = _data["sun_samples_gmt_alt_az_deg"]
	var index := 0 if gmt <= float(samples[1][0]) else 1
	var a: Array = samples[index]
	var b: Array = samples[index + 1]
	return Vector2(a[1], a[2]).lerp(Vector2(b[1], b[2]), inverse_lerp(a[0], b[0], gmt))


func plate_star_directions(plate: String) -> Dictionary:
	var star_directions := {}
	var mid := _sun_alt_az(_c2_gmt + c3 * 0.5)
	var alt := deg_to_rad(mid.x)
	var az := deg_to_rad(mid.y)
	var sun := Vector3(cos(alt) * sin(az), sin(alt), -cos(alt) * cos(az))
	var pole := Vector3(0.0, sin(_latitude), -cos(_latitude))
	var north := (pole - sun * pole.dot(sun)).normalized()
	var east := north.cross(sun)
	for star_number in _data["measured_plates"][plate]:
		var offsets: Array = _data["plate_star_offsets_arcmin"][str(int(star_number))]
		var east_offset := tan(deg_to_rad(float(offsets[0]) / 60.0))
		var north_offset := tan(deg_to_rad(float(offsets[1]) / 60.0))
		star_directions[int(star_number)] = (sun + east * east_offset + north * north_offset).normalized()
	return star_directions


func _position_angle(degrees: float) -> Vector2:
	var radians := deg_to_rad(degrees)
	return Vector2(sin(radians), cos(radians))
