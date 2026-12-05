extends SceneTree

const PERF := "res://v3/release/scripts/perf_probe.gd"
const TRAILER := "res://v3/release/scripts/trailer_director.gd"
var failures := 0
var checks := 0


func _initialize() -> void:
	_check(ResourceLoader.exists(PERF), "perf probe exists")
	_check(ResourceLoader.exists(TRAILER), "trailer director exists")
	if failures == 0:
		_test_perf(load(PERF))
		var director := load(TRAILER) as GDScript
		_test_trailer(director)
		await _test_trailer_clock(director)
	_test_audit()
	print("Release kit: %d/%d checks passed." % [checks - failures, checks])
	quit(1 if failures else 0)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)


func _test_perf(probe: GDScript) -> void:
	var samples := PackedFloat64Array()
	for frame in range(100, 0, -1):
		samples.append(float(frame))
	var report: Dictionary = probe.summarize(samples, 312, 1048576)
	_check(report.frame_ms == {"p50": 50.0, "p95": 95.0, "p99": 99.0}, "nearest-rank percentiles on unsorted frames")
	_check(report.hitches.size() == 67 and report.hitches.back().sample == 67, "hitches preserve the original frame order")
	_check(report.max_draw_calls == 312 and report.peak_texture_bytes == 1048576, "rendering metrics survive summarization")
	var edge: Dictionary = probe.summarize(PackedFloat64Array([16.67, 33.3, 33.301]), 1, 1)
	_check(edge.hitches == [{"sample": 3, "frame_ms": 33.301}] and not edge.passed, "hitch threshold is strictly above 33.3 ms")
	var passing: Dictionary = probe.summarize(PackedFloat64Array([16.67]), 1, 1)
	_check(passing.passed and passing.hitches.is_empty(), "16.67 ms meets the 60 fps gates")
	var over: Dictionary = probe.summarize(PackedFloat64Array([16.671]), 1, 1)
	_check(not over.passed and over.hitches.is_empty(), "frames over budget fail without requiring a hitch")


func _test_trailer(director: GDScript) -> void:
	var shots: Array = director.read_shots()
	_check(director.validate(shots).is_empty(), "shotlist dry run validates")
	var starts := [0, 4000, 8500, 12500, 19500, 24000]
	var acts := [1, 1, 2, 3, 4, 5]
	for index in range(starts.size()):
		var start: int = starts[index]
		var shot: Dictionary = shots[index]
		_check(shot.act == acts[index] and director.shot_at(shots, start) == index, "shot %d switches at its exact timestamp" % (index + 1))
		if index > 0:
			_check(director.shot_at(shots, start - 1) == index - 1, "previous shot holds up to the cut")
	_check(director.shot_at(shots, 29999) == 5 and director.shot_at(shots, 30000) == -1, "trailer ends at exactly 30.000 s")
	var broken := shots.duplicate(true)
	broken[1].start_ms = 3999
	_check(not director.validate(broken).is_empty(), "overlap is rejected")
	broken[1].start_ms = 4001
	_check(not director.validate(broken).is_empty(), "gap is rejected")
	broken[1].start_ms = 4000
	broken[5].taglines.erase("ko")
	_check(not director.validate(broken).is_empty(), "missing locale breaks tagline parity")


func _test_trailer_clock(director: GDScript) -> void:
	var shots: Array = director.read_shots()
	shots[0].end_ms = 250
	shots[1].start_ms = 250
	var cuts: Array[String] = []
	await process_frame
	director.play(self, shots, "en", func(camera_pose: String, _audio_cue: String) -> void:
		cuts.append(camera_pose)
		if cuts.size() == 1:
			OS.delay_msec(400)
	)
	await process_frame
	await create_timer(0.0).timeout
	_check(cuts == ["cambridge_dome_slit_opening", "brass_orrery_mercury_scale"], "250 ms cut plays on the first frame after a 400 ms stall")


func _test_audit() -> void:
	var python := OS.get_environment("HOME").path_join(".local/bin/python3")
	var fixture := ProjectSettings.globalize_path("res://v3/release/tests/audit_fixture.py")
	var output: Array = []
	var status := OS.execute(python, [fixture], output, true)
	_check(status == 0, "Python audit fixture: " + "".join(output).strip_edges())
