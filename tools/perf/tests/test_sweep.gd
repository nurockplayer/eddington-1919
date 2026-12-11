extends SceneTree

const SWEEP := "res://tools/perf/sweep.gd"
const SCENES := ["title", "act1_cambridge", "act2_voyage", "act3_principe",
	"act4_darkroom", "act5_london"]
const METRICS := ["p50_ms", "p95_ms", "p99_ms", "worst_ms", "first_frame_ms",
	"draw_compile_hitch_ms", "draw_compiles", "draw_calls", "primitives", "gpu_p95_ms",
	"worst_observed_ms"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var output := OS.get_temp_dir().path_join("eddington-perf-test-%d" % OS.get_process_id())
	var log: Array = []
	var status := OS.execute(OS.get_executable_path(), ["--headless", "--path", ".",
		"--script", SWEEP, "--", "--dry-run", output], log, true)
	var problem := _check(output, status, log)
	for filename in ["perf.json", "perf.md"]:
		if FileAccess.file_exists(output.path_join(filename)):
			DirAccess.remove_absolute(output.path_join(filename))
	if DirAccess.dir_exists_absolute(output):
		DirAccess.remove_absolute(output)
	if not problem.is_empty():
		push_error(problem)
		quit(1)
		return
	print("PASS: six v3 scenes and Príncipe totality dry-run checkpoints, JSON schema, Markdown output")
	quit()


func _check(output: String, status: int, log: Array) -> String:
	if status != 0 or str(log).contains("SCRIPT ERROR"):
		return "Benchmark dry run failed (%d): %s" % [status, log]
	if not FileAccess.file_exists(output.path_join("perf.json")):
		return "Benchmark dry run did not write perf.json: %s" % log
	var report: Variant = JSON.parse_string(FileAccess.get_file_as_string(output.path_join("perf.json")))
	if not report is Dictionary or report.schema_version != 1 or report.mode != "dry-run" 			or report.resolution != [1920.0, 1080.0] or report.seconds_per_rep < 20 			or report.rep_count < 3 or report.scenes.size() != SCENES.size():
		return "Invalid benchmark report header"
	var table := FileAccess.get_file_as_string(output.path_join("perf.md"))
	for index in SCENES.size():
		var scene: Dictionary = report.scenes[index]
		if scene.id != SCENES[index] or scene.scene_path.is_empty() or scene.camera.is_empty() 				or not scene.reps.is_empty() or not table.contains(scene.label):
			return "Invalid dry-run scene receipt: %s" % scene
		for metric in METRICS:
			if not scene.metrics.has(metric) or scene.metrics[metric] != null:
				return "%s must be null in the dry run for %s" % [metric, scene.id]
	if report.scenes[3].checkpoints != ["daylight", "C2 ingress", "mid-totality"]:
		return "Dry run did not exercise the daylight and totality checkpoints"
	return ""
