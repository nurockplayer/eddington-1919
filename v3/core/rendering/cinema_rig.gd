extends RefCounted
## Shared Forward+ look and warm-work/cool-sky lighting for the five acts.

enum Tier { BASELINE, HIGH }

const WORKING_KELVIN := 2650.0
const WORKING_STRENGTH := 1.95
const WORKING_RANGE := 0.67
const BOUNCE_RANGE := 0.47
const SKY_KELVIN := 9000.0
const SKY_STRENGTH := 0.25
const GLOW_THRESHOLD := 3.4


static func apply(environment: Environment, tier: Tier = Tier.BASELINE) -> CameraAttributesPractical:
	var high := tier == Tier.HIGH
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 1.0
	environment.glow_enabled = true
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_intensity = 0.24
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = GLOW_THRESHOLD
	environment.glow_hdr_scale = 1.0
	for level: int in range(7):
		environment.set_glow_level(level, 0.30 if level == 0 else 0.0)

	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.002 if high else 0.001
	environment.volumetric_fog_length = 8.0
	environment.ssao_enabled = true
	environment.ssao_radius = 0.25
	environment.ssao_intensity = 1.5
	environment.ssil_enabled = high
	environment.ssil_radius = 0.8
	environment.ssil_intensity = 0.5
	environment.ssr_enabled = high
	environment.ssr_max_steps = 48

	var attributes := CameraAttributesPractical.new()
	attributes.exposure_multiplier = 1.0
	attributes.auto_exposure_enabled = false
	return attributes


## Reserve HDR glow for the v22 emitters. Shader materials can use the same threshold.
static func enable_emissive_glow(material: StandardMaterial3D, color: Color) -> void:
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 8.0


static func configure_lights(
		working: SpotLight3D, sky: DirectionalLight3D,
		working_kelvin: float = WORKING_KELVIN, working_strength: float = WORKING_STRENGTH,
		sky_kelvin: float = SKY_KELVIN, sky_strength: float = SKY_STRENGTH) -> void:
	working.light_temperature = working_kelvin
	working.light_color = Color(1.0, 0.81, 0.58)
	working.light_energy = working_strength
	_set_sky_light(sky, sky_kelvin, sky_strength)
	working.light_size = 0.062
	working.light_specular = 0.30
	working.shadow_enabled = true
	working.shadow_bias = 0.024
	working.shadow_normal_bias = 0.15
	working.shadow_opacity = 0.67
	working.spot_range = WORKING_RANGE
	working.spot_angle = 57.0
	working.spot_angle_attenuation = 0.55
	working.spot_attenuation = 1.15


static func configure_bounce(bounce: OmniLight3D) -> void:
	bounce.light_color = Color(1.0, 0.85, 0.69)
	bounce.light_energy = 0.21
	bounce.light_specular = 0.0
	bounce.omni_range = BOUNCE_RANGE
	bounce.omni_attenuation = 0.98


static func _set_sky_light(light: DirectionalLight3D, kelvin: float, strength: float) -> void:
	light.light_temperature = kelvin
	light.light_energy = strength
	# Unitless Godot lights ignore the temperature property when shading.
	# Convert to sRGB using the Tanner Helland blackbody approximation.
	var t := kelvin / 100.0
	if t <= 66.0:
		light.light_color = Color(1.0,
			clampf(0.39008 * log(t) - 0.63184, 0.0, 1.0),
			clampf(0.54321 * log(maxf(t - 10.0, 1.0)) - 1.19625, 0.0, 1.0))
	else:
		light.light_color = Color(clampf(1.29294 * pow(t - 60.0, -0.13320), 0.0, 1.0),
			clampf(1.12989 * pow(t - 60.0, -0.07551), 0.0, 1.0), 1.0)
