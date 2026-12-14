extends SceneTree
## Run against a native scene with -- <scene.tscn> <report-directory>.

const SIZE := Vector2i(1920, 1080)
const WARMUP_FRAMES := 60
const SAMPLE_FRAMES := 600
const BUDGET_MS := 16.67
const HITCH_MS := 33.3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		printerr("Usage: run perf_probe.gd with native Forward+ and -- <scene.tscn> <report-directory>.")
		quit(2)
		return
	if change_scene_to_file(args[0]) != OK:
		printerr("Cannot load scene: " + args[0])
		quit(2)
		return
	await scene_changed
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.scaling_3d_scale = 1.0
	root.unresizable = true
	root.size = SIZE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for _frame in range(WARMUP_FRAMES):
		await RenderingServer.frame_post_draw
	if root.get_texture().get_size() != Vector2(SIZE):
		printerr("Cannot benchmark: the root render target is not 1920 × 1080.")
		quit(2)
		return

	var frames := PackedFloat64Array()
	var max_draw_calls := 0
	var peak_texture_bytes := 0
	var previous := Time.get_ticks_usec()
	for _frame in range(SAMPLE_FRAMES):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append((now - previous) / 1000.0)
		previous = now
		max_draw_calls = maxi(max_draw_calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		peak_texture_bytes = maxi(peak_texture_bytes, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	var report := summarize(frames, max_draw_calls, peak_texture_bytes)
	report.merge({"scene": args[0], "width": SIZE.x, "height": SIZE.y, "renderer": "forward_plus", "warmup_frames": WARMUP_FRAMES})
	var error := _write_reports(report, ProjectSettings.globalize_path(args[1]))
	if error != OK:
		printerr("Cannot write performance reports: " + error_string(error))
		quit(2)
		return
	print("Performance probe: %s (%s)" % [_status(report.passed), args[1]])
	quit(0 if report.passed else 1)


static func summarize(frames: PackedFloat64Array, max_draw_calls: int, peak_texture_bytes: int) -> Dictionary:
	var ordered := frames.duplicate()
	ordered.sort()
	var percentiles := {}
	var gates := {}
	for rank in [50, 95, 99]:
		var key := "p%d" % rank
		var ms := ordered[ceili(rank * ordered.size() / 100.0) - 1]
		percentiles[key] = ms
		gates[key + "_within_budget"] = ms <= BUDGET_MS
	var hitches: Array[Dictionary] = []
	for index in range(frames.size()):
		if frames[index] > HITCH_MS:
			hitches.append({"sample": index + 1, "frame_ms": frames[index]})
	gates.no_hitches = hitches.is_empty()
	return {
		"frame_count": frames.size(), "frame_ms": percentiles, "frame_budget_ms": BUDGET_MS,
		"max_draw_calls": max_draw_calls, "peak_texture_bytes": peak_texture_bytes,
		"hitch_threshold_ms": HITCH_MS, "hitches": hitches, "gates": gates,
		"passed": not gates.values().has(false),
	}


static func _status(passed: bool) -> String:
	return "PASS" if passed else "FAIL"


static func _write_reports(report: Dictionary, directory: String) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		return error
	var markdown := "# Native Forward+ 1920 × 1080 performance — %s\n\n" % _status(report.passed)
	markdown += "Scene `%s`. %d rendered-frame intervals after %d warm-up frames.\n\n" % [report.scene, report.frame_count, report.warmup_frames]
	markdown += "| Percentile | Frame time (ms) | %.2f ms budget |\n| --- | ---: | --- |\n" % report.frame_budget_ms
	for key: String in report.frame_ms:
		markdown += "| %s | %.3f | %s |\n" % [key.to_upper(), report.frame_ms[key], _status(report.gates[key + "_within_budget"])]
	markdown += "\n- Peak draw calls per frame %d\n- Peak texture VRAM %d bytes\n" % [report.max_draw_calls, report.peak_texture_bytes]
	markdown += "- Possible shader hitches above %.1f ms %d (%s)\n" % [report.hitch_threshold_ms, report.hitches.size(), _status(report.gates.no_hitches)]
	for hitch: Dictionary in report.hitches:
		markdown += "  - Sample %d at %.3f ms\n" % [hitch.sample, hitch.frame_ms]
	var files := {"perf_report.json": JSON.stringify(report, "\t") + "\n", "perf_report.md": markdown}
	for filename: String in files:
		var file := FileAccess.open(directory.path_join(filename), FileAccess.WRITE)
		if file == null:
			return FileAccess.get_open_error()
		if not file.store_string(files[filename]):
			return file.get_error()
	return OK
