extends "res://slice3d/tests/capture.gd"


class TestRenderer extends RefCounted:
	var calls: Array[Array] = []
	var gpu_ms := 0.0

	func viewport_set_measure_render_time(viewport: RID, enabled: bool) -> void:
		RenderingServer.viewport_set_measure_render_time(viewport, enabled)
		calls.append(["enable", viewport, enabled])

	func viewport_get_measured_render_time_gpu(viewport: RID) -> float:
		calls.append(["sample", viewport])
		return gpu_ms

	func get_frame_setup_time_cpu() -> float:
		return 2.5


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var empty_status := _capture_exit_status(_performance_summary())
	var renderer := TestRenderer.new()
	var viewport := root.get_viewport_rid()
	var sample := _begin_sampling(viewport, renderer)
	sample.call()
	if not _require(renderer.calls == [["enable", viewport, true], ["sample", viewport]],
			"enable timing on the sampled viewport before the first sample"):
		return
	var perf := _performance_summary()
	var total: Dictionary = perf.total
	if not _require(perf.gpu_timing_status == "unavailable" and total.drawn_frames == 1
			and total.gpu_samples == 0
			and total.viewport_gpu_p95_ms == null and total.viewport_gpu_peak_ms == null
			and total.frame_setup_cpu_p95_ms == 2.5, "keep CPU evidence when the GPU reports zero"):
		return
	renderer.gpu_ms = 3.0
	sample.call()
	perf = _performance_summary()
	total = perf.total
	if not _require(perf.gpu_timing_status == "measured" and total.gpu_samples == 1
			and total.viewport_gpu_p95_ms == 3.0
			and total.viewport_gpu_peak_ms == 3.0, "summarize real GPU timings without treating zero as measured"):
		return
	_frames.clear()
	var sampled_fps := 59
	var last_us := 0
	for frame in range(SECONDS * sampled_fps + 1):
		var elapsed_us := floori(frame * US_PER_SECOND / float(sampled_fps))
		_frames.append([elapsed_us, "Bench", elapsed_us - last_us, 0.0, 2.5])
		last_us = elapsed_us
	perf = _performance_summary()
	perf.capture.driver = "metal"
	var complete_status := _capture_exit_status(perf)
	var no_cpu := perf.duplicate(true)
	no_cpu.total.frame_setup_cpu_p95_ms = null
	no_cpu.total.frame_setup_cpu_peak_ms = null
	var no_cpu_status := _capture_exit_status(no_cpu)
	_frames.resize((SECONDS - 1) * sampled_fps)
	var short_status := _capture_exit_status(_performance_summary())
	_frames.clear()
	var sparse_last_us := 0
	for frame in range(SECONDS * sampled_fps + 1):
		var elapsed_us := floori(frame * US_PER_SECOND / float(sampled_fps))
		var interval := elapsed_us - sparse_last_us if frame % sampled_fps == 1 else 0
		_frames.append([elapsed_us, "Bench", interval, 0.0, 2.5])
		sparse_last_us = elapsed_us
	var sparse_status := _capture_exit_status(_performance_summary())
	var checks := [
		_require(empty_status != 0, "empty capture evidence must fail"),
		_require(short_status != 0, "an unsampled second must fail"),
		_require(sparse_status != 0, "too few cadence samples across the capture window must fail"),
		_require(no_cpu_status != 0, "missing CPU frame-setup evidence must fail"),
		_require(complete_status == 0, "complete 59 FPS evidence must pass on Metal without GPU timings"),
	]
	if checks.has(false):
		return
	print("capture timing suite: 8 checks, 0 failures")
	quit()
