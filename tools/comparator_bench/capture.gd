extends SceneTree
## Run through tools/comparator_bench/capture.sh in the GPU window.

const BenchScene := "res://scenes/v2/comparator_bench.tscn"
const BenchSize := Vector2i(1920, 1080)
const DialStep := 0.02

class SilentBenchAudio extends Node:
	func play_sfx(_cue: String, _gain := 0.0, _pitch := 1.0) -> void:
		pass

var _out := OS.get_environment("EDD_CAPTURE_DIR")
var _bench: Node2D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	get_root().size = BenchSize
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	L.apply("en")
	GameSettings.text_scale = 1.0
	GameSettings.reduced_motion = false
	await _open_candidate()

	DirAccess.make_dir_absolute(_out.path_join("frames"))
	print("CAPTURE draw expected")
	var tray: Vector2 = _bench.to_global(_bench.TRAY)
	var seat: Vector2 = _bench.to_global(_bench.SEAT)
	var dial: float = snappedf(_bench._sim.plates.front().value, DialStep)
	for frame in 720:
		match frame:
			58: _mouse(tray, true)
			145: _mouse(seat, false)
			255, 330: _click(_center(_bench._blink_button))
			377: _mouse(_wheel_point(0.0), true)
			516: _mouse(_wheel_point(dial), false)
			565: _click(_center(_bench._record_button))
		if frame > 58 and frame < 145:
			_motion(tray.lerp(seat, smoothstep(58.0, 145.0, frame)))
		if frame > 377 and frame < 516:
			_motion(_wheel_point(dial * smoothstep(377.0, 515.0, frame)))
		await RenderingServer.frame_post_draw
		var image := _image(BenchSize)
		assert(image.save_jpg(_out.path_join("frames/%04d.jpg" % frame), 0.94) == OK)
		if frame == 0:
			print("CAPTURE first frame saved")
	assert(is_equal_approx(_bench._recorded.value, dial))
	await _still("recorded-en.png", BenchSize)

	GameSettings.reduced_motion = true
	await _open_candidate()
	_bench._seat()
	_bench._set_dial(dial)
	_bench._record()
	await _still("reduced-en.png", BenchSize)

	root.size = Vector2i(1280, 720)
	L.apply("ja")
	GameSettings.text_scale = 1.2
	GameSettings.reduced_motion = false
	await _open_candidate()
	_bench._seat()
	_bench._blink()
	await _frames(29)
	await _still("comparison-ja.png", Vector2i(1280, 720))
	_bench._blink()
	_bench._set_dial(dial)
	_bench._record()
	await _frames(54)
	await _still("recorded-ja.png", Vector2i(1280, 720))

	root.size = BenchSize
	L.apply("en")
	GameSettings.text_scale = 1.0
	await _pairs(dial)
	print("CAPTURE done")
	quit()


func _open_candidate() -> void:
	assert(GameSettings.save_settings() == OK)
	if is_instance_valid(_bench):
		_bench.free()
	_bench = load(BenchScene).instantiate()
	root.add_child(_bench)
	await _frames(2)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _image(size: Vector2i) -> Image:
	var image := root.get_texture().get_image()
	assert(image.get_size() == size, "Expected native %s, got %s" % [size, image.get_size()])
	return image


func _still(filename: String, size: Vector2i) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	assert(_image(size).save_png(_out.path_join(filename)) == OK)


func _pairs(dial: float) -> void:
	var baseline: Control = load("res://scenes/v2/act3_darkroom.tscn").instantiate()
	root.add_child(baseline)
	baseline._sim = _bench.Sim.new(_bench.SEED)
	_bench.load_plate(baseline._sim)
	baseline._audio = SilentBenchAudio.new()
	baseline.add_child(baseline._audio)
	baseline._bet = -1
	baseline._backdrop.set_atmosphere(0.55, Color(0.18, 0.03, 0.025, 0.56), Vector2(0.28, 0.35), Color(0.95, 0.32, 0.22), 0.55, 0.08)
	baseline._show_measure()
	baseline._blink_spoken = true
	baseline._blink.button_pressed = true
	baseline._blink.button_pressed = false
	baseline._dial.value = dial
	baseline._record_reading()
	_bench.hide()
	await _frames(75)
	await _still("main-recorded-en.png", BenchSize)

	baseline.hide()
	await _open_candidate()
	_bench._seat()
	_bench._set_dial(dial)
	_bench._record()
	await _frames(54)

	var file := FileAccess.open(_out.path_join("perf.tsv"), FileAccess.WRITE)
	file.store_line("pair\tmain_load\tmain_p95_ms\tcandidate_load\tcandidate_p95_ms")
	for pair in range(1, 4):
		_bench.hide()
		baseline.show()
		await _frames(2)
		var main_load := _load()
		var main_p95 := _p95()
		baseline.hide()
		_bench.show()
		await _frames(2)
		var candidate_load := _load()
		var candidate_p95 := _p95()
		file.store_line("%d\t%.2f\t%.3f\t%.2f\t%.3f" % [pair, main_load, main_p95, candidate_load, candidate_p95])
	file.close()


func _load() -> float:
	var lines: Array = []
	assert(OS.execute("/usr/sbin/sysctl", ["-n", "vm.loadavg"], lines) == 0)
	return float(String(lines[0]).strip_edges().trim_prefix("{").strip_edges().get_slice(" ", 0))


func _p95() -> float:
	for frame in 30:
		RenderingServer.force_draw(false)
	var samples := PackedFloat64Array()
	for frame in 180:
		var start := Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		samples.append((Time.get_ticks_usec() - start) / 1000.0)
	samples.sort()
	return samples[ceili(samples.size() * 0.95) - 1]


func _center(control: Control) -> Vector2:
	return control.get_global_transform() * (control.size * 0.5)


func _wheel_point(dial: float) -> Vector2:
	return _bench.to_global(_bench.WHEEL + Vector2.from_angle(_bench.WHEEL_SWEEP * dial / 3.5) * 50.0)


func _click(point: Vector2) -> void:
	_mouse(point, true)
	_mouse(point, false)


func _mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)


func _motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)
