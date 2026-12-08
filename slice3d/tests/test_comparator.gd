extends SceneTree

const Bench := preload("res://slice3d/scenes/bench.tscn")
const Machine := preload("res://slice3d/scenes/comparator.tscn")
const Instrument := preload("res://slice3d/scripts/instrument.gd")
const GlassPlate := preload("res://slice3d/scripts/glass_plate.gd")
const OPTICS := "res://slice3d/scenes/eyepiece.tscn"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(ResourceLoader.exists(OPTICS), "Eyepiece comparison scene exists")
	if _failures:
		_finish()
		return

	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.own_world_3d = true
	root.add_child(viewport)
	var bench := Bench.instantiate()
	# Exercise the optics with the mounted props and without the bench's input/ledger director.
	bench.set_script(null)
	viewport.add_child(bench)
	var base := bench.get_node("Attachments/ComparatorBase")
	var machine := base.get_node("Comparator") as Instrument
	var eclipse := bench.get_node("Principe") as GlassPlate
	var oxford := machine.get_node("Carriage/OxfordSlot/Oxford") as GlassPlate
	var rig := bench.get_node("Rig")
	var camera := rig.get_node("Camera3D") as Camera3D
	var optics := camera.get_node("OpticalComparison")
	oxford.get_node("EdgePick").collision_layer = 0
	optics.configure(rig, machine, eclipse, oxford)
	var reticle := optics.get_node("Reticle") as MeshInstance3D
	var material := reticle.material_override as ShaderMaterial
	var eclipse_readings: Array[int] = []
	var reference_readings: Array[Vector3] = []
	var throws: Array[bool] = []
	optics.eclipse_centered.connect(func(steps: int) -> void: eclipse_readings.append(steps))
	optics.comparison_measured.connect(
		func(steps: int, shift: int, arcsec: float) -> void:
			reference_readings.append(Vector3(steps, shift, arcsec)))
	machine.thrown.connect(func(blinked: bool) -> void: throws.append(blinked))

	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://slice3d/assets/plates/principe_oxford.json"))
	var star: Dictionary = data.star_a
	var cal: Dictionary = data.calibration
	var axis := Vector2(star.radial_axis_xy[0], star.radial_axis_xy[1])
	var star_index := int(star.index)
	var ref := Vector2(data.reference_centroids_px[star_index][0],
		data.reference_centroids_px[star_index][1])
	var eclipsed := Vector2(data.eclipse_centroids_px[star_index][0],
		data.eclipse_centroids_px[star_index][1])
	var graduation: float = cal.graduation_px
	var reference_steps := 0
	var eclipse_steps := roundi((eclipsed - ref).dot(axis) / graduation)
	var quantum: float = graduation * star.distance_solar_radii / cal.px_per_local_arcsec
	_check(machine.setting_steps != 0, "Drum has a non-zero initial offset")
	_check(absi(reference_steps) < Instrument.MAX_STEPS and absi(eclipse_steps) < Instrument.MAX_STEPS,
		"Both fixture centres lie within drum travel")

	_check(not _has_dof(camera) and not reticle.is_visible_in_tree(), "Bench rest is sharp without the field")
	var pull: Tween = rig.move_to(&"Eyepiece")
	pull.pause()
	var tick := 1.0 / Engine.physics_ticks_per_second
	var blurred := 0.0
	var elapsed := 0.0
	var moving := true
	while elapsed <= 1.0 and moving:
		moving = pull.custom_step(tick)
		elapsed += tick
		if _has_dof(camera):
			blurred += tick
	_check(absf(blurred - 0.6) <= tick + 0.000001 and absf(elapsed - 0.6) <= tick + 0.000001,
		"Eyepiece DOF lasts 0.6 s within one physics frame (DOF %.4f s, pull %.4f s)" % [blurred, elapsed])
	_check(not _has_dof(camera) and reticle.is_visible_in_tree(), "Eyepiece rest is sharp with the field")
	var frame := viewport.get_visible_rect()
	var field_center: Vector2 = material.get_shader_parameter("field_center") * frame.size
	var field_radius: float = material.get_shader_parameter("field_radius") * frame.size.y
	var half_quad := (reticle.mesh as QuadMesh).size * 0.5
	var top_left := camera.unproject_position(reticle.to_global(Vector3(-half_quad.x, half_quad.y, 0)))
	var bottom_right := camera.unproject_position(reticle.to_global(Vector3(half_quad.x, -half_quad.y, 0)))
	var projected_quad := Rect2(top_left, bottom_right - top_left)
	var disc := Rect2(field_center - Vector2.ONE * field_radius, Vector2.ONE * field_radius * 2.0)
	_check(frame.size == Vector2(1920, 1080) and frame.encloses(projected_quad)
		and projected_quad.encloses(disc) and not camera.is_position_behind(reticle.global_position),
		"The projected quad covers the full disc in the 1920×1080 frame, beyond the near plane")
	_check(material.get_shader_parameter("negative") == eclipse.get_density_texture(),
		"The scope starts on the Príncipe density texture")

	_turn_to(machine, eclipse_steps - 3)
	_check(absf((eclipsed - ref).dot(axis) / graduation - machine.setting_steps) > 1.0
		and eclipse_readings.is_empty() and not machine.get("blink_armed"),
		"A miss beyond one graduation leaves the eclipse unlatched and the lever unarmed")
	machine.throw()
	_check(throws.is_empty() and not machine.blink_state, "Unarmed lever does not throw")

	_turn_to(machine, eclipse_steps)
	_check(eclipse_readings == [eclipse_steps] and machine.get("blink_armed"),
		"The nearest eclipse setting emits once and arms the lever")
	var centered: Vector2 = material.get_shader_parameter("sample_center_uv")
	_check(centered.distance_to(eclipsed / float(cal.plate_span_px)) <= graduation * 0.5 / cal.plate_span_px,
		"The sampled star moves under the fixed reticle")
	var negative: Texture2D = material.get_shader_parameter("negative")
	var image := Image.new()
	_check(image.load_png_from_buffer(FileAccess.get_file_as_bytes(negative.resource_path)) == OK,
		"The bound Príncipe texture has readable source pixels")
	var plate_size := Vector2(image.get_size())
	var field_radius_uv: float = material.get_shader_parameter("field_radius_uv")
	var glass := image.get_pixelv(Vector2i((centered + Vector2(0.015, 0.0)) * plate_size))
	var visible_stars := 0
	var visible_centroids_px: Array[Vector2] = []
	for centroid in data.eclipse_centroids_px:
		var star_uv := Vector2(centroid[0], centroid[1]) / float(cal.plate_span_px)
		if centered.distance_to(star_uv) <= field_radius_uv:
			var density := image.get_pixelv(Vector2i(star_uv * plate_size))
			if density.get_luminance() < glass.get_luminance() * 0.6:
				visible_stars += 1
				visible_centroids_px.append(Vector2(centroid[0], centroid[1]))
	_check(visible_stars == 1, "The clear eyepiece field contains Star A")
	_check(visible_centroids_px.size() == 1 and visible_centroids_px[0].distance_to(eclipsed) <= 2.0,
		"The visible centroid is Star A within 2 px")
	_turn_to(machine, eclipse_steps + 1)
	_turn_to(machine, eclipse_steps)
	_check(eclipse_readings == [eclipse_steps], "Revisiting the eclipse centre does not emit again")

	await physics_frame
	await physics_frame
	var drum := machine.get_node("Drum") as Node3D
	var lever := machine.get_node("BlinkLever") as Node3D
	_check_pick(camera, material, drum.global_position + Vector3(0.062, 0.023, 0.024),
		drum.get_node("Pick"), "Exposed knurled drum edge")
	_check_pick(camera, material, lever.to_global(Vector3(0, 0.081, 0.014)),
		lever.get_node("Pick"), "Lever tip")

	var fixed_reticle := reticle.global_transform
	_check(optics.get_child_count() == 1 and material.shader.code.count("sampler2D") == 1
		and not material.shader.code.contains("ALPHA"),
		"One opaque mesh with one texture sampler supplies the optical field")
	machine.throw()
	_check(material.get_shader_parameter("negative") == oxford.get_density_texture(),
		"The first frame after the throw takes the whole Oxford texture")
	_check(material.get_shader_parameter("settle_uv") != Vector2.ZERO,
		"The first Oxford frame has a mechanical settle")
	RenderingServer.force_draw(false)
	_check(material.get_shader_parameter("settle_uv") == Vector2.ZERO
		and material.get_shader_parameter("negative") == oxford.get_density_texture(),
		"The optical shift has settled after one render boundary")
	_check(reticle.global_transform == fixed_reticle, "The reticle transform is identical across the blink")

	machine.throw()
	_check(throws == [true] and reference_readings.is_empty(),
		"Throwing again without turning does not latch the reference")
	_turn_to(machine, reference_steps)
	_check(reference_readings.size() == 1, "The nearest Oxford setting latches the reference once")
	if reference_readings.size() == 1:
		var reading := reference_readings[0]
		_check(reading.x == reference_steps and reading.y == eclipse_steps - reference_steps
			and absf(reading.z - float(data.limb_shift_arcsec)) <= quantum
			and is_equal_approx(reading.z / quantum, reading.y),
			"The outward difference is signed, within one quantum, and in whole graduations")

	optics.free()
	oxford.reparent(bench)
	machine.free()
	machine = Machine.instantiate() as Instrument
	base.add_child(machine)
	optics = (load(OPTICS) as PackedScene).instantiate()
	camera.add_child(optics)
	optics.configure(rig, machine, eclipse, oxford)
	var reenter: Tween = rig.move_to(&"Eyepiece")
	reenter.custom_step(0.61)
	var adjusted_differences: Array[int] = []
	optics.comparison_measured.connect(func(_steps: int, difference: int, _arcsec: float) -> void:
		adjusted_differences.append(difference))
	_turn_to(machine, eclipse_steps)
	machine.turn_drum(1)
	machine.throw()
	_turn_to(machine, reference_steps)
	_check(adjusted_differences == [eclipse_steps + 1 - reference_steps],
		"The eclipse reading uses the drum setting at the throw after a one-division adjustment")

	viewport.free()
	_finish()


func _turn_to(machine: Instrument, steps: int) -> void:
	machine.turn_drum(steps - machine.setting_steps)


func _check_pick(camera: Camera3D, material: ShaderMaterial, point: Vector3, pick: Area3D,
		label: String) -> void:
	var size := camera.get_viewport().get_visible_rect().size
	var pixel := camera.unproject_position(point)
	var center: Vector2 = material.get_shader_parameter("field_center")
	var radius: float = material.get_shader_parameter("field_radius")
	var origin := camera.project_ray_origin(pixel)
	var direction := camera.project_ray_normal(pixel)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + direction)
	ray.collide_with_areas = true
	var hit: Node3D = camera.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")
	_check(not camera.is_position_behind(point) and Rect2(Vector2.ZERO, size).has_point(pixel)
		and pixel.distance_to(center * size) > radius * size.y and hit == pick,
		"%s is visible outside the field and ray-pickable (pixel %s of %s, hit %s)" % [
			label, pixel, size, hit])


func _has_dof(camera: Camera3D) -> bool:
	var focus := camera.attributes as CameraAttributesPractical
	return focus.dof_blur_near_enabled or focus.dof_blur_far_enabled


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)


func _finish() -> void:
	print("comparator suite: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)
