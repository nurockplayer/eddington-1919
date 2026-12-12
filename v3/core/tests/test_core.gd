extends SceneTree

const FIXTURE := "res://v3/core/tests/fixture.glb"
const COMPARATOR := "res://slice3d/scenes/comparator.tscn"
const BRASS_PROOF := "res://v3/core/stage/brass_proof.tscn"
const TALL := "res://v3/core/tests/stage_tall.tscn"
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
		_expect(environment.tonemap_mode == Environment.TONE_MAPPER_AGX
			and is_equal_approx(environment.tonemap_exposure, 1.0)
			and is_equal_approx(camera_attributes.exposure_multiplier, 1.0)
			and not camera_attributes.auto_exposure_enabled
			and not camera_attributes.dof_blur_near_enabled
			and not camera_attributes.dof_blur_far_enabled, "AgX, fixed exposure and sharp focus")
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
	var stage_scene := load("res://v3/core/stage/model_stage.tscn") as PackedScene
	var stage = stage_scene.instantiate()
	viewport.add_child(stage)
	var stage_camera := stage.get_node("Camera") as Camera3D
	var night := stage_camera.environment
	var ground := stage.get_node("Ground") as MeshInstance3D
	var bench_floor := ground.get_active_material(0) as BaseMaterial3D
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
		_check_floor(stage, viewport, "small fixture")
		stage.pose(stage.Shot.DETAIL)

	var lights: Array[Node] = stage.find_children("*", "Light3D", true, false)
	var working := stage.get_node("WorkingLight") as SpotLight3D
	var bounce := stage.get_node("Bounce") as OmniLight3D
	var fill := stage.get_node("SkyFill") as DirectionalLight3D
	_expect(lights.size() == 3 and working.visible and bounce.visible and fill.visible,
		"the stage has the working key, bounce and sky fill")
	_expect(is_equal_approx(working.light_temperature, 2650.0)
		and working.light_color.is_equal_approx(Color(1.0, 0.81, 0.58))
		and is_equal_approx(working.light_energy, 1.95)
		and is_equal_approx(working.spot_attenuation, 1.15)
		and is_equal_approx(working.spot_range, 0.67)
		and is_equal_approx(working.spot_angle, 57.0)
		and is_equal_approx(working.spot_angle_attenuation, 0.55)
		and working.shadow_enabled, "stage key matches the accepted bench spotlight")
	_expect(bounce.light_color.is_equal_approx(Color(1.0, 0.85, 0.69))
		and is_equal_approx(bounce.light_energy, 0.21)
		and is_equal_approx(bounce.omni_range, 0.47)
		and is_equal_approx(bounce.omni_attenuation, 0.98), "stage bounce matches the bench")
	_expect(is_equal_approx(fill.light_temperature, 9000.0)
		and fill.light_color.b > fill.light_color.r
		and is_equal_approx(fill.light_energy, 0.35) and not fill.shadow_enabled,
		"sky fill must be cool and faint")
	var room: Environment = stage.get_node("WorldEnvironment").environment
	_expect(stage.load_model(BRASS_PROOF) == OK and stage_camera.environment == room
		and room.background_mode == Environment.BG_SKY
		and room.ambient_light_source == Environment.AMBIENT_SOURCE_BG
		and room.reflected_light_source == Environment.REFLECTION_SOURCE_BG
		and room.tonemap_mode == Environment.TONE_MAPPER_AGX
		and (ground.get_active_material(0) as BaseMaterial3D).disable_ambient_light,
		"the room sky lights the brass without adding ambient fill to the stage floor")
	_expect(night.tonemap_mode == Environment.TONE_MAPPER_AGX
		and is_equal_approx(night.tonemap_exposure, 1.0)
		and not night.ssao_enabled and not night.ssil_enabled and not night.ssr_enabled,
		"the stage uses bench tone mapping with no screen-space lighting effects")
	_expect(stage.load_model(COMPARATOR) == OK and stage.has_node(
		"Turntable/Placement/Comparator/Drum/ScaleBand"), "the stage loads the bench comparator scene")
	_expect(stage_camera.environment == night and ground.get_active_material(0) == bench_floor
		and not bench_floor.disable_ambient_light,
		"the comparator restores the bench camera environment and floor material")
	_check_floor(stage, viewport, "comparator")
	_check_embedded_cameras(stage, viewport)
	stage.free()
	_check_tall_stage(stage_scene, viewport)
	_check_glb_focus_distance(stage_scene, viewport)
	_check_large_light_range(stage_scene, viewport)
	_check_rotated_wheel_ground(stage_scene, viewport)
	_check_large_model_clip_planes(stage_scene, viewport)
	print("cinema core: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check_floor(stage: Node3D, viewport: SubViewport, label: String) -> void:
	var camera := stage.get_node("Camera") as Camera3D
	var ground := stage.get_node("Ground") as MeshInstance3D
	var size := viewport.get_visible_rect().size
	var floor_rect := ground.mesh.get_aabb()
	for shot: int in [stage.Shot.WIDE, stage.Shot.DETAIL, stage.Shot.THREE_QUARTER]:
		stage.pose(shot)
		var covered := true
		for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
			var ray := camera.project_ray_normal(corner)
			var hit: Variant = Plane(Vector3.UP, ground.global_position.y).intersects_ray(camera.global_position, ray)
			if hit == null:
				covered = false
				continue
			var local := ground.to_local(hit)
			var depth := -camera.to_local(hit).z
			covered = covered and absf(local.x) <= floor_rect.size.x * 0.5 \
				and absf(local.z) <= floor_rect.size.z * 0.5 and depth >= camera.near and depth <= camera.far
		_expect(covered, "%s floor must cover all four frame corners in pose %d" % [label, shot])


func _check_tall_stage(stage_scene: PackedScene, viewport: SubViewport) -> void:
	var stage = stage_scene.instantiate()
	viewport.add_child(stage)
	_expect(stage.load_model(TALL) == OK and stage.bounds.size.y >= 2.0, "load the tall stand-in")
	var key := stage.get_node("WorkingLight") as SpotLight3D
	var bounce := stage.get_node("Bounce") as OmniLight3D
	_expect(key.spot_range > 0.67 and key.light_energy > 2.0 * 1.95,
		"the wide key must scale both reach and energy with the bounds")
	_expect(bounce.omni_range > 0.47 and bounce.light_energy > 0.21,
		"the wide bounce must scale both reach and energy with the bounds")
	var placed: Node3D = stage.get_node("Turntable/Placement/TallHero")
	_expect(is_zero_approx(placed.get_node("stage_ground").global_position.y)
		and placed.get_node("Pit").global_position.y < 0.0, "declared ground seats the model with the pit below")
	_check_floor(stage, viewport, "tall stand-in")
	stage.pose(stage.Shot.DETAIL)
	var camera := stage.get_node("Camera") as Camera3D
	var focus: Vector3 = placed.get_node("eyepiece_focus").global_position
	var eye := camera.global_position - focus
	_expect(is_equal_approx(eye.length(), 0.6) and eye.x > 0.5 and
		(-camera.global_basis.z).is_equal_approx(-eye.normalized()), "detail aims at the named eyepiece from its authored side")
	_expect(is_equal_approx(key.light_energy, 1.95) and is_equal_approx(bounce.light_energy, 0.21),
		"marked detail uses the unscaled bench light strengths")
	for index: int in range(stage.focus_markers.size()):
		stage.pose(stage.Shot.DETAIL, index)
		var marker: Node3D = stage.focus_markers[index]
		var offset := key.global_position - marker.global_position
		_expect(offset.dot(marker.global_basis.z) > 0.0
			and key.global_basis.z.dot(offset.normalized()) > cos(deg_to_rad(key.spot_angle))
			and offset.length() < key.spot_range,
			"%s face must receive the working key from its outward side" % marker.name)
		_expect(absf(offset.length() - 0.49) <= 0.05 and offset.y > 0.0,
			"%s key must be 0.49 m ± 0.05 from the marker and above it" % marker.name)
	stage.free()


func _check_glb_focus_distance(stage_scene: PackedScene, viewport: SubViewport) -> void:
	var model := MeshInstance3D.new()
	model.name = "Rig"
	model.mesh = BoxMesh.new()
	var focus := Node3D.new()
	focus.name = "mirror_focus"
	focus.set_meta(&"extras", {"stage_distance": 1.0})
	model.add_child(focus)
	var stage := _stage_mesh(stage_scene, viewport, model)
	if stage == null:
		return
	var marker := stage.get_node("Turntable/Placement/Rig/mirror_focus") as Node3D
	stage.pose(stage.Shot.DETAIL)
	var camera := stage.get_node("Camera") as Camera3D
	_expect(is_equal_approx(camera.global_position.distance_to(marker.global_position), 1.0),
		"GLB detail uses the focus distance from node extras")
	stage.free()


func _check_embedded_cameras(stage: Node3D, viewport: SubViewport) -> void:
	var result: Error = stage.load_model("res://v3/core/tests/viewport_camera.tscn")
	_expect(result == OK, "load the model with an embedded mirror viewport")
	if result != OK:
		return
	var model := stage.get_node("Turntable/Placement/ViewportCameraModel")
	_expect(not model.get_node("MainCamera") is Camera3D
		and viewport.get_camera_3d() == stage.get_node("Camera"), "only the stage camera drives its viewport")
	_expect(model.has_node("Mirror"), "the model retains its mirror viewport")
	if not model.has_node("Mirror"):
		return
	var mirror := model.get_node("Mirror") as SubViewport
	_expect(mirror.has_node("MirrorCamera"), "the mirror viewport retains its camera")
	if not mirror.has_node("MirrorCamera"):
		return
	var camera := mirror.get_node("MirrorCamera") as Camera3D
	_expect(camera != null and mirror.get_camera_3d() == camera,
		"the model's mirror camera still drives its own viewport")


func _check_large_light_range(stage_scene: PackedScene, viewport: SubViewport) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(4, 4, 4)
	var cube := MeshInstance3D.new()
	cube.mesh = box
	var stage = _stage_mesh(stage_scene, viewport, cube)
	if stage == null:
		return
	_expect(stage.bounds.size.is_equal_approx(box.size), "load the 4 m cube")
	var light := stage.get_node("WorkingLight") as SpotLight3D
	var farthest := 0.0
	for corner: int in range(8):
		var point: Vector3 = stage.to_global(stage.bounds.get_endpoint(corner))
		farthest = maxf(farthest, light.global_position.distance_to(point))
	_expect(farthest < light.spot_range, "the key must reach the entire 4 m cube (%.2f m needs > %.2f m range)"
		% [light.spot_range, farthest])
	stage.free()


func _check_rotated_wheel_ground(stage_scene: PackedScene, viewport: SubViewport) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.15
	cylinder.bottom_radius = 0.15
	cylinder.height = 0.04
	cylinder.radial_segments = 32
	var wheel := MeshInstance3D.new()
	wheel.mesh = cylinder
	wheel.basis = Basis(Vector3.BACK, PI / 4) * Basis(Vector3.RIGHT, PI / 2)
	var stage = _stage_mesh(stage_scene, viewport, wheel)
	if stage == null:
		return
	var placed := stage.get_node("Turntable/Placement").find_children(
		"*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var lowest := INF
	for vertex: Vector3 in placed.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		lowest = minf(lowest, placed.to_global(vertex).y)
	_expect(absf(lowest) < 0.0001, "rotated wheel's lowest vertex must touch the ground (y=%.4f)" % lowest)
	stage.free()


func _check_large_model_clip_planes(stage_scene: PackedScene, viewport: SubViewport) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(7.8, 3.9, 7.8)
	var dome_bounds := MeshInstance3D.new()
	dome_bounds.mesh = box
	var stage = _stage_mesh(stage_scene, viewport, dome_bounds)
	if stage == null:
		return
	stage.pose(stage.Shot.THREE_QUARTER)
	var camera := stage.get_node("Camera") as Camera3D
	var framed := true
	for corner: int in range(8):
		framed = framed and camera.is_position_in_frustum(stage.bounds.get_endpoint(corner))
	_expect(framed, "the 7.8 m model must fit between the three-quarter clip planes (%.2f–%.2f m)"
		% [camera.near, camera.far])
	stage.free()


func _stage_mesh(stage_scene: PackedScene, viewport: SubViewport, mesh: MeshInstance3D) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var result := document.append_from_scene(mesh, state)
	var path := "user://cinema-core-%d.glb" % OS.get_process_id()
	if result == OK:
		result = document.write_to_filesystem(state, path)
	mesh.free()
	_expect(result == OK, "export the test mesh: %s" % error_string(result))
	if result != OK:
		return null

	var stage = stage_scene.instantiate()
	viewport.add_child(stage)
	result = stage.load_model(path)
	DirAccess.remove_absolute(path)
	_expect(result == OK, "load the test mesh: %s" % error_string(result))
	if result != OK:
		stage.free()
		return null
	return stage
