extends SceneTree

const FIXTURE := "res://v3/core/tests/fixture.glb"
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	if not ResourceLoader.exists("res://v3/core/rendering/cinema_rig.gd") \
			or not ResourceLoader.exists("res://v3/core/stage/model_stage.tscn"):
		push_error("The cinema rig and model stage must exist.")
		quit(1)
		return

	var rig = load("res://v3/core/rendering/cinema_rig.gd")
	var environment := Environment.new()
	for tier: int in [rig.Tier.HIGH, rig.Tier.BASELINE]:
		var high: bool = tier == rig.Tier.HIGH
		var camera_attributes: CameraAttributesPractical = rig.apply(environment, tier)
		_expect(environment.tonemap_mode == Environment.TONE_MAPPER_ACES
			and is_equal_approx(environment.tonemap_exposure, 1.0)
			and is_equal_approx(camera_attributes.exposure_multiplier, 1.0)
			and not camera_attributes.auto_exposure_enabled
			and not camera_attributes.dof_blur_near_enabled
			and not camera_attributes.dof_blur_far_enabled, "ACES, fixed exposure and sharp focus")
		_expect(environment.glow_enabled and is_zero_approx(environment.glow_bloom)
			and is_equal_approx(environment.glow_hdr_threshold, 3.4)
			and is_equal_approx(environment.glow_intensity, 0.24)
			and environment.glow_blend_mode == Environment.GLOW_BLEND_MODE_ADDITIVE
			and is_equal_approx(environment.get_glow_level(0), 0.30), "selective HDR glow")
		_expect(environment.volumetric_fog_enabled and is_equal_approx(
			environment.volumetric_fog_density, 0.002 if high else 0.001)
			and is_equal_approx(environment.volumetric_fog_length, 8.0), "thin tier fog")
		_expect(environment.ssao_enabled and environment.ssil_enabled == high
			and environment.ssr_enabled == high
			and is_equal_approx(environment.ssao_radius, 0.25)
			and is_equal_approx(environment.ssao_intensity, 1.5)
			and is_equal_approx(environment.ssil_radius, 0.8)
			and is_equal_approx(environment.ssil_intensity, 0.5)
			and environment.ssr_max_steps == 48, "tier screen-space effects")
	var emitter := StandardMaterial3D.new()
	rig.enable_emissive_glow(emitter, Color.WHITE)
	_expect(emitter.emission_enabled and emitter.emission_energy_multiplier > 3.4,
		"explicit emitter opt-in")

	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.own_world_3d = true
	root.add_child(viewport)
	var stage = load("res://v3/core/stage/model_stage.tscn").instantiate()
	viewport.add_child(stage)
	var error: Error = stage.load_model(FIXTURE)
	_expect(error == OK, "the stage must load the GLB from its source file")
	if error == OK:
		var camera := stage.get_node("Camera") as Camera3D
		for shot: int in [stage.Shot.WIDE, stage.Shot.DETAIL, stage.Shot.THREE_QUARTER]:
			stage.pose(shot)
			var frame := viewport.get_visible_rect().grow(-4)
			var framed := true
			for corner: int in range(8):
				var point: Vector3 = stage.bounds.get_endpoint(corner)
				framed = framed and camera.is_position_in_frustum(point) \
					and frame.has_point(camera.unproject_position(point))
			_expect(framed, "fixture bounds must fit camera pose %d" % shot)
		stage.pose(stage.Shot.DETAIL)
		_expect(camera.position.distance_to(stage.bounds.get_center()) > 0.5
			and camera.position.distance_to(stage.bounds.get_center()) < 0.7,
			"small fixture detail pose must be at arm's length")

	var lights: Array[Node] = stage.find_children("*", "Light3D", true, false)
	var working := stage.get_node("WorkingLight") as SpotLight3D
	var fill := stage.get_node("SkyFill") as DirectionalLight3D
	_expect(lights.size() == 2 and working.visible and fill.visible, "only the key and fill")
	_expect(is_equal_approx(working.light_temperature, 2650.0)
		and working.light_color.r > working.light_color.b
		and is_equal_approx(working.light_energy, 1.0)
		and is_equal_approx(working.spot_attenuation, 1.15)
		and is_equal_approx(working.spot_range, 5.0)
		and is_equal_approx(working.spot_angle, 45.0)
		and working.shadow_enabled, "stage key matches the accepted bench spotlight")
	_expect(is_equal_approx(fill.light_temperature, 9000.0)
		and fill.light_color.b > fill.light_color.r
		and is_equal_approx(fill.light_energy, 0.08) and not fill.shadow_enabled,
		"sky fill must be cool and faint")
	print("cinema core: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
