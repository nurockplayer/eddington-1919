extends SceneTree
## A minute of keyboard play, followed by viewport readbacks in a fresh bench.

const BENCH := preload("res://slice3d/scenes/bench.tscn")
const SIZE := Vector2i(1920, 1080)
const SECONDS := 60
const TARGET_FPS := 60
const US_PER_SECOND := 1_000_000
const STALL_US := 16_670

var _headless := DisplayServer.get_name() == "headless"
var _stage_only := "--stage" in OS.get_cmdline_user_args()
var _output := OS.get_environment("EDD_CAPTURE_DIR")
var _bench: Node3D
var _rig
var _glass
var _machine
var _ledger
var _pose := "Bench"
var _tag := "Bench"
var _routing := true
var _readings := 0
var _start_us := -1
var _last_us := -1
var _frames: Array[Array] = []
var _receipt: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	root.content_scale_size = SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.scaling_3d_scale = 1.0
	if _stage_only:
		await _capture_stage()
		return
	var viewport := root.get_viewport_rid()
	var sample: Callable
	if not _headless:
		if not _require(not _output.is_empty(), "EDD_CAPTURE_DIR is required for readback"):
			return
		sample = _begin_sampling(viewport, RenderingServer)
		RenderingServer.frame_post_draw.connect(sample)

	_spawn()
	_mark("Bench")
	if _headless:
		await process_frame
		_start_us = Time.get_ticks_usec()
	else:
		await RenderingServer.frame_post_draw
		if not _require(root.get_texture().get_size() == Vector2(SIZE), "bench viewport must render at 1920×1080"):
			return

	if not await _seat_plate() or not await _look_through_eyepiece() or not await _centre_star():
		return
	await _at_second(35)
	_mark("Eyepiece/blink")
	_use_prop()
	if not _require(_machine.blink_state, "the armed lever must blink to Oxford"):
		return
	if not _headless:
		await RenderingServer.frame_post_draw
	_mark("Eyepiece/Oxford")
	await _at_second(44)
	_mark("Eyepiece/re-centre")
	while _machine.setting_steps != 0:
		_tap(KEY_LEFT if _machine.setting_steps > 0 else KEY_RIGHT)
		if _machine.setting_steps != 0:
			await create_timer(0.12).timeout
	await _rig.pose_reached
	var readout: PackedStringArray = _ledger.layout.entry
	var limb_by_language := {"en": "At the Sun’s limb 1.75″", "ja": "太陽の縁で 1.75″",
			"zh": "換算至太陽邊緣 1.75″", "ko": "태양 가장자리에서 1.75″"}
	var expected_limb: String = limb_by_language[TranslationServer.get_locale().get_slice("_", 0)]
	if not _require(_pose == "Ledger" and _readings == 1 and readout.size() == 3
			and readout[2] == expected_limb, "expected one Ledger entry at 1.75″"):
		return
	await create_timer(1.1).timeout
	_mark("Ledger/hold")
	print("CAPTURE ledger hold: %d entry · %s" % [_readings, readout[2]])
	await _at_second(SECONDS)
	if _headless:
		print("headless: no readback")
		quit()
		return

	await RenderingServer.frame_post_draw
	RenderingServer.frame_post_draw.disconnect(sample)
	RenderingServer.viewport_set_measure_render_time(viewport, false)
	_routing = false
	_bench.free()
	print("CAPTURE draw expected")
	_spawn()
	if not await _save_opening("A · Bench wide at rest"):
		return
	print("CAPTURE first frame saved")
	if not await _seat_plate(true) or not await _save_seated("B · Drum, glass seated"):
		return
	if not await _save_still("eyepiece-before-pull.png", "Drum · eye cup immediately before the focus pull"):
		return
	if not await _look_through_eyepiece() or not await _save_still(
			"eyepiece-first-view.png", "C · First eyepiece view, eight divisions off on Príncipe"):
		return
	if not await _centre_star() or not await _save_still(
			"eyepiece-star-a.png", "C · Eyepiece, Star A centred on the Príncipe plate before the blink"):
		return
	var reticle := _rig.get_node("Camera3D/OpticalComparison/Reticle") as MeshInstance3D
	var field := reticle.material_override as ShaderMaterial
	var sample_center: Vector2 = field.get_shader_parameter("sample_center_uv")
	var uv_per_pixel: float = field.get_shader_parameter("field_radius_uv") / (
		field.get_shader_parameter("field_radius") * SIZE.y)
	field.set_shader_parameter("sample_center_uv", sample_center - Vector2(0, 2.0 * uv_per_pixel))
	var probe_saved := await _save_still(
		"eyepiece-off-2px.png", "C · Technical probe, Star A two pixels below the reticle centre")
	field.set_shader_parameter("sample_center_uv", sample_center)
	if not probe_saved:
		return
	_use_prop()
	if not _require(_machine.blink_state, "the aligned lever must blink to Oxford for the still"):
		return
	# The first draw has the one-division plate kick. The readback waits for the next draw.
	await RenderingServer.frame_post_draw
	if not await _save_still("eyepiece-after-blink.png", "C · First settled frame after the blink to Oxford"):
		return
	var perf := _performance_summary()
	if not _write("perf.json", JSON.stringify(perf, "\t")) or not _write("index.md", "\n".join(_receipt)):
		return
	var exit_status := _capture_exit_status(perf)
	print("CAPTURE done")
	quit(exit_status)


func _capture_stage() -> void:
	_spawn()
	print("CAPTURE draw expected")
	if not await _save_opening("A · Boxed Príncipe, dark stage"):
		return
	print("CAPTURE first frame saved")
	if not await _seat_plate() or not await _save_seated("B · Príncipe seated, light box on") \
			or not _write("index.md", "\n".join(_receipt)):
		return
	print("CAPTURE done")
	quit()


func _capture_exit_status(perf: Dictionary) -> int:
	var total: Dictionary = perf.get("total", {})
	if total.get("frame_setup_cpu_p95_ms") == null:
		printerr("CAPTURE ERROR: no CPU frame-setup samples")
		return 1
	var cadence_samples := 0
	for window in perf.one_second_windows:
		if window.frame_intervals_ms.is_empty():
			printerr("CAPTURE ERROR: no cadence samples in second %d" % window.second)
			return 1
		cadence_samples += window.frame_intervals_ms.size()
	var minimum_cadence_samples := SECONDS * (TARGET_FPS - 1)
	if cadence_samples < minimum_cadence_samples:
		printerr("CAPTURE ERROR: too few cadence samples (%d/%d) for %d seconds at %d FPS"
				% [cadence_samples, minimum_cadence_samples, SECONDS, TARGET_FPS])
		return 1
	if perf.total.gpu_samples == 0:
		print("CAPTURE WARNING: viewport GPU timings unavailable from %s; recorded as unavailable in perf.json"
				% perf.capture.driver)
	return 0


func _spawn() -> void:
	_pose = "Bench"
	_bench = BENCH.instantiate()
	root.add_child(_bench)
	_rig = _bench.get_node("Rig")
	_glass = _bench.get_node("Principe")
	_machine = _bench.get_node("Attachments/ComparatorBase/Comparator")
	_ledger = _bench.get_node("Attachments/LedgerSpread/Ledger")
	_rig.pose_requested.connect(func(next: StringName) -> void: _mark("%s→%s" % [_pose, next]))
	_rig.pose_reached.connect(func(pose: StringName) -> void:
		_pose = String(pose)
		_mark("Ledger/ink" if pose == &"Ledger" else _pose))
	_rig.get_node("Camera3D/OpticalComparison").comparison_measured.connect(
		func(_reference: int, _difference: int, _limb_arcsec: float) -> void: _readings += 1)


func _seat_plate(save_move := false) -> bool:
	if not _stage_only:
		await _at_second(6)
	_mark("Bench/lift")
	_use_prop()
	await _glass.picked_up
	_mark("Bench/lifted")
	if not _stage_only:
		await _at_second(12)
	_mark("Bench/seat")
	_use_prop()
	if save_move and not await _save_dolly():
		return false
	await _rig.pose_reached
	return _require(_pose == "Drum" and _glass.get_parent() == _bench.get_node(
		"Attachments/ComparatorBase/Comparator/Carriage/Stage"), "expected the Drum pose and seated Príncipe glass")


func _look_through_eyepiece() -> bool:
	await _at_second(17)
	_use_prop()
	await _rig.pose_reached
	return _require(_pose == "Eyepiece", "expected the Eyepiece pose")


func _centre_star() -> bool:
	await _at_second(25)
	_mark("Eyepiece/centre")
	while not _machine.blink_armed:
		var before: int = _machine.setting_steps
		_tap(KEY_RIGHT)
		if not _require(_machine.setting_steps == before + 1, "right arrow must advance one drum division"):
			return false
		await create_timer(0.12).timeout
	_mark("Eyepiece/Star A")
	return true


func _use_prop() -> void:
	_tap(KEY_TAB)
	_tap(KEY_ENTER)


func _tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _mark(tag: String) -> void:
	if _routing:
		_tag = tag
		print("CAPTURE pose: ", tag)


func _at_second(second: int) -> void:
	while _routing and Time.get_ticks_usec() - _start_us < second * US_PER_SECOND:
		await process_frame


func _begin_sampling(viewport: RID, renderer: Object) -> Callable:
	renderer.viewport_set_measure_render_time(viewport, true)
	return _sample.bind(viewport, renderer)


func _sample(viewport: RID, renderer: Object) -> void:
	var now := Time.get_ticks_usec()
	if _start_us < 0:
		_start_us = now
	if _last_us >= _start_us + SECONDS * US_PER_SECOND:
		return
	var interval := 0 if _last_us < 0 else now - _last_us
	var gpu: float = renderer.viewport_get_measured_render_time_gpu(viewport)
	var cpu_setup: float = renderer.get_frame_setup_time_cpu()
	_frames.append([now - _start_us, _tag, interval, gpu, cpu_setup])
	_last_us = now


func _performance_summary() -> Dictionary:
	var buckets: Array[Array] = []
	for second in SECONDS:
		buckets.append([])
	var by_pose := {}
	var stalls := []
	for frame in _frames:
		# The first draw after 60 s closes the final interval, even if it stalled.
		var second := mini(floori(frame[0] / float(US_PER_SECOND)), SECONDS - 1)
		buckets[second].append(frame)
		if not by_pose.has(frame[1]):
			by_pose[frame[1]] = []
		by_pose[frame[1]].append(frame)
		if frame[2] > STALL_US:
			stalls.append({"elapsed_ms": frame[0] / 1000.0, "pose": frame[1], "interval_ms": frame[2] / 1000.0})
	var windows := []
	for second in SECONDS:
		var summary := _stats(buckets[second])
		var intervals := []
		for frame in buckets[second]:
			if frame[2] > 0:
				intervals.append(frame[2] / 1000.0)
		summary.merge({
			"second": second,
			"under_60_draws": summary.drawn_frames < 60,
			"frame_intervals_ms": intervals,
		})
		windows.append(summary)
	for pose in by_pose:
		by_pose[pose] = _stats(by_pose[pose])
	var total := _stats(_frames)
	return {
		"capture": _metadata(),
		"viewport_px": [SIZE.x, SIZE.y],
		"sample_seconds": SECONDS,
		"stall_budget_ms": STALL_US / 1000.0,
		"gpu_timing": "Latest completed viewport timing at each draw. GPU results can trail pose boundaries.",
		"gpu_timing_status": "measured" if total.gpu_samples > 0 else "unavailable",
		"total": total,
		"one_second_windows": windows,
		"by_pose": by_pose,
		"stalls": stalls,
	}


func _stats(frames: Array) -> Dictionary:
	var intervals: Array[float] = []
	var gpu_times: Array[float] = []
	var cpu_setup_times: Array[float] = []
	var poses := {}
	var draws := 0
	for frame in frames:
		poses[frame[1]] = true
		if frame[2] > 0:
			intervals.append(frame[2] / 1000.0)
		if frame[0] < SECONDS * US_PER_SECOND:
			draws += 1
			cpu_setup_times.append(frame[4])
			if frame[3] > 0.0:
				gpu_times.append(frame[3])
	intervals.sort()
	gpu_times.sort()
	cpu_setup_times.sort()
	return {
		"drawn_frames": draws,
		"poses": poses.keys(),
		"frame_interval_p95_ms": _p95(intervals),
		"frame_interval_worst_ms": null if intervals.is_empty() else intervals[-1],
		"gpu_samples": gpu_times.size(),
		"viewport_gpu_p95_ms": _p95(gpu_times),
		"viewport_gpu_peak_ms": null if gpu_times.is_empty() else gpu_times[-1],
		"frame_setup_cpu_p95_ms": _p95(cpu_setup_times),
		"frame_setup_cpu_peak_ms": null if cpu_setup_times.is_empty() else cpu_setup_times[-1],
	}


func _p95(sorted: Array[float]) -> Variant:
	return null if sorted.is_empty() else sorted[ceili(sorted.size() * 0.95) - 1]


func _metadata() -> Dictionary:
	return {
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"locale": TranslationServer.get_locale(),
		"text_scale": 1.0,
		"reduced_motion": false,
		"launcher_command": OS.get_environment("EDD_CAPTURE_COMMAND"),
		"godot_command": OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"),
	}


func _save_still(file: String, pose: String, frame_drawn := false) -> bool:
	if not frame_drawn:
		await RenderingServer.frame_post_draw
	var texture := root.get_texture()
	if not _require(texture.get_size() == Vector2(SIZE), "%s viewport must be 1920×1080" % file):
		return false
	var path := _output.path_join(file)
	var image := texture.get_image()
	if not _require(image.get_size() == SIZE and image.save_png(path) == OK
			and Image.load_from_file(path).get_size() == SIZE, "%s must save as a 1920×1080 PNG" % file):
		return false
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600, true)
	_receipt.append_array(["## %s" % file, "", "- Pose %s" % pose, "- Size 1920×1080", "- Time %s JST" % jst])
	var metadata := _metadata()
	for key in metadata:
		_receipt.append("- %s `%s`" % [key, metadata[key]])
	_receipt.append("")
	return true


func _save_dolly() -> bool:
	await _rig.pose_requested
	var dolly: Tween = _rig._dolly
	var duration: float = _rig.DOLLY_SECONDS
	for shot in range(1, 6):
		var target := duration * shot / 6.0
		while dolly.get_total_elapsed_time() < target - 0.00001:
			await RenderingServer.frame_post_draw
		var elapsed := dolly.get_total_elapsed_time()
		if not await _save_still("bench-to-drum-%02d.png" % shot,
				"Bench → Drum · seated Príncipe, %.0f ms into the move" % (1000.0 * elapsed), true):
			return false
	return true


func _save_opening(description: String) -> bool:
	if not await _save_still("bench-wide.png", description) or not _save_frame_a_regions():
		return false
	var opal := _machine.get_node("Carriage/Stage/OpalSheet").material_override as ShaderMaterial
	opal.set_shader_parameter("suppress_reflection", true)
	var saved := await _save_still("bench-stage-diffuse.png", "A · Technical probe, stage without lamp reflection")
	opal.set_shader_parameter("suppress_reflection", false)
	return saved


func _save_frame_a_regions() -> bool:
	var camera := _rig.get_node("Camera3D") as Camera3D
	var top := _bench.get_node("BenchTop") as MeshInstance3D
	var slab := top.get_aabb().grow(-0.008)
	var plate := _glass.get_node("Glass") as MeshInstance3D
	var field := plate.get_aabb()
	var opal := _machine.get_node("Carriage/Stage/OpalSheet") as MeshInstance3D
	var opal_bounds := opal.get_aabb()
	var lamp := _bench.get_node("Lamp") as Node3D
	var bell := lamp.get_node("Shade/EnamelBell") as MeshInstance3D
	var machine := _mesh_box(camera, _machine)
	var arm := _machine.get_node("Bed/Column") as MeshInstance3D
	var arrays := arm.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var stride := 0
	while uv[stride].y == 0.0:
		stride += 1
	var half_ring := stride >> 1
	var end := vertices.size() - stride
	var grip := _machine.get_node("Drum/DiamondGrip") as MeshInstance3D
	var diameter := grip.get_aabb().size.y
	var shade := _mesh_box(camera, bell)
	var box := _bench.get_node("PlateBox")
	var stage := opal.get_parent()
	var slot := _machine.get_node("Carriage/OxfordSlot") as Node3D
	var lid := box.get_node("Lid") as Node3D
	var regions := {
		"bench_top": _surface(camera, top, Vector2(slab.position.x, slab.position.z),
			Vector2(slab.end.x, slab.end.z), top.get_aabb().end.y),
		"plate_field": _surface(camera, plate, Vector2(field.position.x, field.position.z) + Vector2(0.001, 0.001),
			Vector2(field.end.x, field.end.z) - Vector2(0.001, 0.001), field.end.y),
		"plate_top": _surface(camera, plate, Vector2(field.position.x, field.position.z),
			Vector2(field.end.x, field.end.z), field.end.y),
		"plate_near_edge": [_project(camera, plate, Vector3(-0.071, 0, field.end.z)),
			_project(camera, plate, Vector3(0.071, 0, field.end.z)),
			_project(camera, plate, Vector3(0.071, field.end.y, field.end.z)),
			_project(camera, plate, Vector3(-0.071, field.end.y, field.end.z))],
		"opal_margin": _surface(camera, opal, Vector2(-0.060, field.end.z + 0.0007),
			Vector2(0.060, opal_bounds.end.z - 0.0007), opal_bounds.end.y),
		"moon": _surface(camera, plate, Vector2(-0.008, -0.008), Vector2(0.008, 0.008), field.end.y),
		"ledger_page": _surface(camera, _ledger, Vector2(-0.148, -0.102), Vector2(0.148, 0.102), 0.022),
		"left_page": _surface(camera, _ledger, Vector2(-0.090, -0.082), Vector2(-0.020, 0.082), 0.022),
		"right_page": _surface(camera, _ledger, Vector2(0.020, -0.082), Vector2(0.144, 0.082), 0.022),
		"box_front": _quad(camera, box.get_node("FrontWall"), Vector3(-0.072, -0.006, 0.0055),
			Vector3(0.144, 0, 0), Vector3(0, 0.018, 0)),
		"box_side": _quad(camera, box.get_node("RightWall"), Vector3(-0.004, 0.012, -0.006),
			Vector3(0, 0, 0.082), Vector3(0.008, 0, 0)),
		"box_lid": _quad(camera, lid.get_node("FoldedLeaf"), Vector3(-0.018, -0.018, 0.005),
			Vector3(0.060, 0, 0), Vector3(0, 0.048, 0)),
		"box_joint": _quad(camera, box.get_node("RightJoint"), Vector3(-0.004, -0.002, 0.0015),
			Vector3(0.008, 0, 0), Vector3(0, 0.004, 0)),
		"lit_wood": _surface(camera, _bench, Vector2(-0.161, 0.151), Vector2(-0.105, 0.185), 0.0),
		"falloff_wood": _surface(camera, _bench, Vector2(0.047, 0.184), Vector2(0.056, 0.192), 0.0),
		"stage": _surface(camera, opal, Vector2(-0.078, -0.078), Vector2(0.078, 0.078), opal_bounds.end.y),
		"stage_edge": [_project(camera, opal, Vector3(-0.070, -0.00095, opal_bounds.end.z)),
			_project(camera, opal, Vector3(0.070, -0.00095, opal_bounds.end.z)),
			_project(camera, opal, Vector3(0.070, -0.00055, opal_bounds.end.z)),
			_project(camera, opal, Vector3(-0.070, -0.00055, opal_bounds.end.z))],
		"lamp_enamel": _mesh_outline(camera, bell),
		"lamp_stem": _mesh_outline(camera, lamp.get_node("TurnedStem")),
		"lamp_foot": _mesh_outline(camera, lamp.get_node("Foot")),
		"lamp_arm": _mesh_outline(camera, lamp.get_node("Gooseneck")),
		"drum": _mesh_outline(camera, _machine.get_node("Drum")),
		"lever": _mesh_outline(camera, _machine.get_node("BlinkLever")),
	}
	var pool_edge: Array = []
	for point: Vector3 in [Vector3(-0.055, 0, 0.197), Vector3(0.358, 0, 0.187)]:
		var xy := camera.unproject_position(_bench.to_global(point))
		pool_edge.append([xy.x, xy.y])
	return _write("bench-wide.regions.json", JSON.stringify({
		"size": [SIZE.x, SIZE.y],
		"regions": regions,
		"lamp_pool_edge": pool_edge,
		"opal_back_edge": _surface(camera, opal, Vector2(-0.040, opal_bounds.position.z),
			Vector2(0.040, opal_bounds.position.z), opal_bounds.end.y).slice(0, 2),
		"bench_occluders": [machine, _mesh_box(camera, lamp),
			_mesh_box(camera, _ledger), _mesh_box(camera, box)],
		"other_regions": {
			"lamp shade": shade,
			"lamp foot": _mesh_box(camera, lamp.get_node("Foot")),
			"drum": _mesh_box(camera, _machine.get_node("Drum")),
		},
		"machine": machine,
		"arm_width_d": [
			vertices[0].distance_to(vertices[half_ring]) / diameter,
			vertices[end].distance_to(vertices[end + half_ring]) / diameter,
		],
		"shade": shade,
		"plate_box": _mesh_box(camera, box),
		"box_wall_cm": 100.0 * box.get_node("LeftWall").mesh.size.y,
		"lid_degrees": 90.0 - lid.rotation_degrees.x,
		"lid_thickness_cm": 100.0 * (lid.get_node("FoldedLeaf").position.z
			+ lid.get_node("Panel").mesh.size.z),
		"lid_outline": _mesh_outline(camera, lid),
		"lamp_inside": _lamp_inside(camera, lamp.get_node("Shade")),
		"oxford_edge": _mesh_box(camera, slot.get_node("GlassEdge")),
		"oxford_label": _mesh_box(camera, slot.get_node("Label")),
		"plate_at_rest": _glass.global_position.is_equal_approx(box.get_node("Rest").global_position),
		"stage_empty": not stage.is_ancestor_of(_glass),
		"dust": lamp.find_children("*Dust*", "MultiMeshInstance3D").size(),
		"lamp_left_rear": lamp.position.x < _machine.global_position.x and lamp.position.z < _machine.global_position.z,
		"pitch": -camera.global_rotation_degrees.x,
	}, "\t"))


func _save_seated(description: String) -> bool:
	if not await _save_still("drum-plate.png", description) or not _save_stage_regions():
		return false
	var caption := _bench.get_node("Caption") as CanvasLayer
	caption.hide()
	var saved := await _save_still("drum-surfaces.png", "B · Technical probe, 3D surfaces without caption")
	caption.show()
	return saved


func _save_stage_regions() -> bool:
	var camera := _rig.get_node("Camera3D") as Camera3D
	var plate := _glass.get_node("Glass") as MeshInstance3D
	var opal := _machine.get_node("Carriage/Stage/OpalSheet") as MeshInstance3D
	var shade := _bench.get_node("Lamp/Shade") as Node3D
	var bulb := shade.get_node("Bulb") as MeshInstance3D
	var lining := _bench.get_node("PlateBox/Lining") as MeshInstance3D
	var box := lining.get_aabb()
	var bounds := plate.get_aabb()
	var rim := opal.get_aabb()
	var engraving := _machine.get_node("Carriage/OxfordSlot/Engraving") as MeshInstance3D
	var letters := engraving.get_aabb()
	var cap_height := camera.unproject_position(engraving.to_global(Vector3.UP * letters.end.y)).distance_to(
		camera.unproject_position(engraving.to_global(Vector3.UP * letters.position.y)))
	var lining_region := _surface(camera, lining, Vector2(box.position.x, box.position.z) + Vector2(0.006, 0.006),
		Vector2(box.end.x, box.end.z) - Vector2(0.006, 0.006), box.end.y)
	var light_sources := {}
	for light: Light3D in _bench.find_children("*", "Light3D", true, false):
		if light.is_visible_in_tree() and light.light_energy > 0.0:
			var color := light.light_color
			light_sources[str(_bench.get_path_to(light))] = [color.r, color.g, color.b]
	return _write("drum-plate.regions.json", JSON.stringify({
		"size": [SIZE.x, SIZE.y],
		"plate_top": _surface(camera, plate, Vector2(bounds.position.x, bounds.position.z),
			Vector2(bounds.end.x, bounds.end.z), bounds.end.y),
		"plate_thickness": bounds.size.y,
		"light_box": _mesh_outline(camera, opal),
		"opal_margin": _surface(camera, opal, Vector2(-0.056, 0.081),
			Vector2(0.056, rim.end.z - 0.0004), rim.end.y),
		"slab_front": _quad(camera, opal, Vector3(-0.060, -0.001, rim.end.z),
			Vector3(0.120, 0, 0), Vector3(0, 0.002, 0)),
		"slab_right": _quad(camera, opal, Vector3(rim.end.x, -0.001, -0.060),
			Vector3(0, 0, 0.120), Vector3(0, 0.002, 0)),
		"left_page": _surface(camera, _ledger, Vector2(-0.090, -0.082), Vector2(-0.020, 0.082), 0.022),
		"right_page": _surface(camera, _ledger, Vector2(0.020, -0.082), Vector2(0.144, 0.082), 0.022),
		"bench_occluders": [_mesh_outline(camera, _machine), _mesh_outline(camera, _ledger),
			_mesh_outline(camera, _bench.get_node("PlateBox"))],
		"drum": _mesh_box(camera, _machine.get_node("Drum")),
		"objective": _mesh_outline(camera, _machine.find_child("Objective", true, false)),
		"liner": _mesh_outline(camera, shade.get_node("OpalLiner")),
		"rolled_rim": _mesh_triangles(camera, shade.get_node("RolledRim")),
		"shade": _mesh_outline(camera, shade.get_node("EnamelBell")),
		"bulb": _project(camera, bulb, Vector3.ZERO),
		"bulb_diameter": camera.unproject_position(bulb.to_global(Vector3.LEFT * 0.012)).distance_to(
			camera.unproject_position(bulb.to_global(Vector3.RIGHT * 0.012))),
		"lamp_inside": _lamp_inside(camera, shade),
		"box_lining": lining_region,
		"oxford_letter_height": cap_height,
		"light_sources": light_sources,
		"broad_surfaces": {
			"ledger pages": _surface(camera, _ledger, Vector2(-0.148, -0.102), Vector2(0.148, 0.102), 0.022),
			"bench top": _mesh_outline(camera, _bench.get_node("BenchTop")),
			"box lining": lining_region,
			"box lid": _mesh_outline(camera, _bench.get_node("PlateBox/Lid")),
			"lamp enamel": _mesh_outline(camera, shade.get_node("EnamelBell")),
			"lamp liner": _mesh_outline(camera, shade.get_node("OpalLiner")),
			"comparator bed": _mesh_outline(camera, _machine.get_node("Bed")),
			"comparator drum": _mesh_outline(camera, _machine.get_node("Drum")),
		},
	}, "\t"))


func _lamp_inside(camera: Camera3D, shade: Node3D) -> Dictionary:
	var bulb := shade.get_node("Bulb") as MeshInstance3D
	var rim := shade.get_node("RolledRim") as MeshInstance3D
	var bounds := _mesh_box(camera, bulb)
	return {
		"opening": _mesh_outline(camera, rim),
		"rim_mesh": _mesh_triangles(camera, rim),
		"holder": _mesh_outline(camera, shade.get_node("BulbHolder")),
		"holder_length_ratio": shade.get_node("BulbHolder").mesh.height / (2.0 * bulb.mesh.radius),
		"bulb": bounds,
		"bulb_outline": _mesh_outline(camera, bulb),
		"diameter": bounds[2] - bounds[0],
	}


func _mesh_triangles(camera: Camera3D, part: MeshInstance3D) -> Array:
	var surface := part.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	var pixels: Array = []
	for vertex in vertices:
		pixels.append(_project(camera, part, vertex))
	var triangles: Array = []
	for i in range(0, indices.size(), 3):
		triangles.append([pixels[indices[i]], pixels[indices[i + 1]], pixels[indices[i + 2]]])
	return triangles


func _project(camera: Camera3D, anchor: Node3D, point: Vector3) -> Array:
	var xy := camera.unproject_position(anchor.to_global(point))
	return [xy.x, xy.y]


func _quad(camera: Camera3D, anchor: Node3D, origin: Vector3, across: Vector3, up: Vector3) -> Array:
	return [_project(camera, anchor, origin), _project(camera, anchor, origin + across),
		_project(camera, anchor, origin + across + up), _project(camera, anchor, origin + up)]


func _surface(camera: Camera3D, anchor: Node3D, low: Vector2, high: Vector2, y: float) -> Array:
	var polygon: Array = []
	for corner: Vector2 in [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]:
		polygon.append(_project(camera, anchor, Vector3(corner.x, y, corner.y)))
	return polygon


func _mesh_box(camera: Camera3D, node: Node3D) -> Array:
	var low := Vector2(INF, INF)
	var high := -low
	for xy in _mesh_pixels(camera, node):
		low = low.min(xy)
		high = high.max(xy)
	return [low.x, low.y, high.x, high.y]


func _mesh_outline(camera: Camera3D, node: Node3D) -> Array:
	var points: Array = []
	for xy in Geometry2D.convex_hull(_mesh_pixels(camera, node)):
		points.append([xy.x, xy.y])
	return points


func _mesh_pixels(camera: Camera3D, node: Node3D) -> PackedVector2Array:
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	var points := PackedVector2Array()
	for mesh: MeshInstance3D in meshes:
		if not mesh.is_visible_in_tree():
			continue
		for i in range(mesh.mesh.get_surface_count()):
			var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				points.append(camera.unproject_position(mesh.to_global(vertex)))
	return points


func _write(file: String, contents: String) -> bool:
	var stream := FileAccess.open(_output.path_join(file), FileAccess.WRITE)
	return _require(stream != null and stream.store_string(contents), "could not write %s" % file)


func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error("Capture: " + message)
		quit(1)
	return condition
