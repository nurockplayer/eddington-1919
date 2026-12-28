extends SceneTree

const MANIFEST := preload("res://v3/director/data/acts_manifest.json")
const LABELS := ["Title", "I Cambridge", "II Voyage", "III Príncipe", "IV Darkroom", "V London"]
const SIZE := Vector2i(1920, 1080)
const SECONDS := 22.0
const REPS := 3
const SETTLE_FRAMES := 20
const CHECKPOINTS := ["daylight", "C2 ingress", "mid-totality"]
const METRICS := ["p50_ms", "p95_ms", "p99_ms", "worst_ms", "first_frame_ms",
	"draw_compile_hitch_ms", "draw_compiles", "draw_calls", "primitives", "gpu_p95_ms"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var dry := args.size() == 2 and args[0] == "--dry-run"
	if not (dry or args.size() == 1) or dry != (DisplayServer.get_name() == "headless") \
			or "--fixed-fps" in OS.get_cmdline_args():
		_fail("Usage: godot [--headless] --path . --script tools/perf/sweep.gd -- [--dry-run] OUTPUT_DIR. Timing requires a GPU and no --fixed-fps.")
		return
	var output := args[-1]
	var error := DirAccess.make_dir_recursive_absolute(output)
	if error != OK:
		_fail("Cannot create %s: %s" % [output, error_string(error)])
		return
	# A separate settings file keeps the live save and preferences out of the sweep.
	OS.set_environment("EDD_SETTINGS_PATH", output.path_join("benchmark-settings.cfg"))
	OS.set_environment("EDD_LOCALE", "en")
	GameSettings.load_settings()
	L.apply("en")
	root.size = SIZE
	RenderingServer.render_loop_enabled = false
	var viewport := root.get_viewport_rid()
	if not dry:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		if RenderingServer.get_current_rendering_method() != "forward_plus":
			_fail("The benchmark requires Forward+.")
			return
		RenderingServer.viewport_set_measure_render_time(viewport, true)

	var report := {
		"schema_version": 1, "mode": "dry-run" if dry else "gpu",
		"resolution": [SIZE.x, SIZE.y], "seconds_per_rep": SECONDS, "rep_count": REPS,
		"engine": Engine.get_version_info().string, "os": OS.get_name(),
		"os_version": OS.get_version(), "cpu": OS.get_processor_name(),
		"gpu": null if dry else RenderingServer.get_video_adapter_name(),
		"driver": null if dry else RenderingServer.get_current_rendering_driver_name(),
		"locale": L.current(), "text_scale": GameSettings.text_scale,
		"reduced_motion": GameSettings.reduced_motion, "scenes": [],
	}
	var title_path: String = ProjectSettings.get_setting("application/run/main_scene")
	for index in LABELS.size():
		var act: Dictionary = {} if index == 0 else MANIFEST.data[index - 1]
		var scene_id: String = act.get("id", "title")
		var path: String = act.get("scene", title_path)
		var row := {"id": scene_id, "label": LABELS[index], "scene_path": path,
			"camera": "", "checkpoints": [], "reps": [], "metrics": {}}
		var packed := load(path) as PackedScene
		if packed == null:
			_fail("Cannot load " + path)
			return
		for rep in (1 if dry else REPS):
			seed(1919)
			var scene := packed.instantiate()
			if index == 3:
				scene.playing = false
			if index == 5:
				scene.deflection_arcsec = 1.75
			var compile_start := _draw_compiles() if not dry else 0
			root.add_child(scene)
			var camera := root.get_camera_3d()
			if camera == null:
				_fail("No active 3D camera in " + path)
				return
			row.camera = str(scene.get_path_to(camera))
			if dry:
				var base_offset := camera.h_offset
				for seconds: float in [0.0, 8.0, 15.0]:
					_pose(scene, camera, base_offset, index, seconds)
					if index == 3:
						row.checkpoints.append(_eclipse_checkpoint(scene))
					await process_frame
			else:
				if index == 3:
					row.checkpoints = CHECKPOINTS
				print("PERF begin %s rep %d" % [scene_id, rep + 1])
				var measured := await _measure(scene, camera, index, viewport, compile_start)
				if measured.is_empty():
					return
				row.reps.append(measured)
			root.remove_child(scene)
			scene.free()
		var valid: bool = row.reps.all(func(rep: Dictionary) -> bool: return rep.valid)
		for key: String in METRICS:
			var values := PackedFloat64Array()
			for rep: Dictionary in row.reps:
				if valid and rep[key] != null:
					values.append(rep[key])
			row.metrics[key] = null if values.is_empty() else _median(values)
		row.metrics.worst_observed_ms = null
		if not dry and valid:
			row.metrics.worst_observed_ms = maxf(row.reps[0].worst_ms,
				maxf(row.reps[1].worst_ms, row.reps[2].worst_ms))
		report.scenes.append(row)

	if not _write(output.path_join("perf.json"), JSON.stringify(report, "  ") + "\n") \
			or not _write(output.path_join("perf.md"), _markdown(report)):
		return
	print("PERF %s complete: %s" % [report.mode, output])
	quit()


func _pose(scene: Node, camera: Camera3D, base_offset: float, index: int, seconds: float) -> void:
	# One repeatable, small tracking move around each scene's authored view.
	camera.h_offset = base_offset + 0.10 * sin(TAU * seconds / SECONDS)
	if index == 3:
		if seconds < 7.0:
			scene.seek(lerpf(-35.0, -1.0, seconds / 7.0))
		elif seconds < 12.0:
			scene.seek(lerpf(-1.0, 9.0, (seconds - 7.0) / 5.0))
		else:
			scene.seek(scene.c3 * 0.5 + seconds - 12.0)


func _eclipse_checkpoint(scene: Node) -> String:
	if scene._clock < -1.0:
		return "daylight"
	if scene._clock < 9.0:
		return "C2 ingress"
	if scene._clock >= scene.C2 and scene._clock < scene.c3:
		return "mid-totality"
	return "after totality"


func _measure(scene: Node, camera: Camera3D, index: int, viewport: RID, compile_start: int) -> Dictionary:
	var base_offset := camera.h_offset
	_pose(scene, camera, base_offset, index, 0.0)
	var draw_start := Time.get_ticks_usec()
	_draw()
	var first := (Time.get_ticks_usec() - draw_start) / 1000.0
	# The Window's ViewportTexture size includes canvas stretch. Read the pixels
	# outside the timed draw to verify the backing buffer dimensions.
	var rendered_size := root.get_texture().get_image().get_size()
	if rendered_size != SIZE:
		_fail("Expected a 1920×1080 render target, got %s." % rendered_size)
		return {}
	var worst := first
	var last_compiles := _draw_compiles()
	var compile_hitch: Variant = first if last_compiles > compile_start else null
	for frame in SETTLE_FRAMES:
		await process_frame
		draw_start = Time.get_ticks_usec()
		_draw()
		var elapsed := (Time.get_ticks_usec() - draw_start) / 1000.0
		worst = maxf(worst, elapsed)
		var compiles := _draw_compiles()
		if compiles > last_compiles:
			compile_hitch = maxf(elapsed, 0.0 if compile_hitch == null else compile_hitch)
		last_compiles = compiles

	var times := PackedFloat64Array()
	var gpu := PackedFloat64Array()
	var calls := PackedFloat64Array()
	var primitives := PackedFloat64Array()
	var render_pass_us := {}
	var profile_frames := 0
	var device := RenderingServer.get_rendering_device()
	await process_frame
	var start := Time.get_ticks_usec()
	var frame_start := start
	var seconds := 0.0
	var checkpoint := -1
	while seconds < SECONDS:
		if index == 3:
			var current := 0 if seconds < 7.0 else (1 if seconds < 12.0 else 2)
			if current != checkpoint:
				checkpoint = current
				print("PERF phase %s" % CHECKPOINTS[checkpoint])
		_pose(scene, camera, base_offset, index, seconds)
		# Draw after node processing, then measure through the next frame boundary.
		await create_timer(0.0).timeout
		_draw()
		var compiles := _draw_compiles()
		var gpu_ms := RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		if gpu_ms > 0.0:
			gpu.append(gpu_ms)
		calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if (times.size() + 1) % 30 == 0 and _sample_render_passes(device, render_pass_us):
			profile_frames += 1
		await process_frame
		var frame_end := Time.get_ticks_usec()
		var elapsed := (frame_end - frame_start) / 1000.0
		times.append(elapsed)
		worst = maxf(worst, elapsed)
		if compiles > last_compiles:
			compile_hitch = maxf(elapsed, 0.0 if compile_hitch == null else compile_hitch)
		last_compiles = compiles
		frame_start = frame_end
		seconds = (frame_end - start) / 1000000.0

	var draw_calls := _percentile(calls, 0.95)
	if draw_calls <= 0.0 or (index == 3 and checkpoint != 2):
		_fail("Missing rendered draw calls or totality checkpoint in " + scene.scene_file_path)
		return {}
	var cpu_render_pass_ms := {}
	for pass_name: String in render_pass_us:
		cpu_render_pass_ms[pass_name] = render_pass_us[pass_name] / (1000.0 * profile_frames)
	return _rep_coverage(times, seconds).merged({
		"samples": times.size(), "seconds": seconds, "p50_ms": _percentile(times, 0.5),
		"p95_ms": _percentile(times, 0.95), "p99_ms": _percentile(times, 0.99),
		"worst_ms": worst, "first_frame_ms": first,
		"draw_compile_hitch_ms": compile_hitch, "draw_compiles": last_compiles - compile_start,
		"draw_calls": draw_calls, "primitives": _percentile(primitives, 0.95),
		"gpu_p95_ms": null if gpu.is_empty() else _percentile(gpu, 0.95),
		"cpu_render_pass_ms": cpu_render_pass_ms, "profile_frames": profile_frames,
	})


static func _rep_coverage(times: PackedFloat64Array, wall_s: float) -> Dictionary:
	var sampled_ms := 0.0
	for elapsed in times:
		sampled_ms += elapsed
	var sampled_s := sampled_ms / 1000.0
	return {"wall_s": wall_s, "sampled_s": sampled_s, "valid": sampled_s >= 0.9 * wall_s}


func _sample_render_passes(device: RenderingDevice, totals: Dictionary) -> bool:
	var count := device.get_captured_timestamps_count()
	for index in range(count - 1):
		var pass_name := device.get_captured_timestamp_name(index)
		if pass_name.begins_with("<") or pass_name.begins_with(">") or pass_name.begins_with("vp_"):
			continue
		var elapsed := device.get_captured_timestamp_cpu_time(index + 1) \
			- device.get_captured_timestamp_cpu_time(index)
		totals[pass_name] = totals.get(pass_name, 0) + elapsed
	return count > 1


func _draw() -> void:
	RenderingServer.force_draw(false, root.get_process_delta_time())
	RenderingServer.force_sync()


func _draw_compiles() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)


func _percentile(values: PackedFloat64Array, quantile: float) -> float:
	values.sort()
	return values[ceili(values.size() * quantile) - 1]


func _median(values: PackedFloat64Array) -> float:
	values.sort()
	var upper := values.size() >> 1
	return (values[upper] + values[(values.size() - 1) >> 1]) * 0.5


static func _markdown(report: Dictionary) -> String:
	var table := "# v3 scene benchmark\n\n"
	if report.mode == "dry-run":
		table += "Headless scene-load check. No GPU measurements.\n\n"
	else:
		table += "%s %s · %s · %s (%s) · Godot %s · 1920×1080 Forward+\n\n" % [
			report.os, report.os_version, report.cpu, report.gpu, report.driver, report.engine]
		table += "Median of three 22 s reps. Frame time is the full uncapped main-loop interval with forced draw and no buffer presentation. GPU p95 uses root viewport timestamps when available. Draw calls and primitives are p95 across all viewports. Worst includes sampled frames and warm-up draws. Compile hitch is the median of reps with a draw-time pipeline compilation. First draw may use cached shaders. Scenes with an invalid rep have no summary.\n\n"
	table += "| Scene | p50 ms | p95 ms | p99 ms | Worst ms | First draw ms | Compile hitch ms | Draw compiles | Draw calls | Primitives | GPU p95 ms |\n"
	table += "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|\n"
	for scene: Dictionary in report.scenes:
		var cells := PackedStringArray([scene.label])
		for key: String in METRICS:
			var metric: Variant = scene.metrics.get("worst_observed_ms") if key == "worst_ms" else scene.metrics[key]
			cells.append("—" if metric == null else ("%d" if key in ["draw_compiles", "draw_calls", "primitives"] else "%.2f") % metric)
		table += "| " + " | ".join(cells) + " |\n"
	if report.mode == "gpu":
		table += "\nFrame-time coverage (sampled seconds / wall seconds)\n\n"
		for scene: Dictionary in report.scenes:
			for index in scene.reps.size():
				var rep: Dictionary = scene.reps[index]
				table += "- %s rep %d: %.1f%%%s\n" % [scene.label, index + 1,
					100.0 * rep.sampled_s / rep.wall_s, "" if rep.valid else " (invalid)"]
	return table


func _write(path: String, content: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null or not file.store_string(content):
		_fail("Cannot write " + path)
		return false
	file.close()
	return true


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
