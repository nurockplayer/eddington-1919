extends SceneTree
## Replay the #870 seed-77 station capture at real-time fixed steps.

const AudioDirector := preload("res://scripts/v2/audio_director.gd")
const Sim := preload("res://scripts/eclipse_sim.gd")
const Station := preload("res://scenes/v2/desk_eclipse_station.tscn")
const FPS := 60

var _audio := AudioDirector.new()
var _station := Station.instantiate()
var _sim := Sim.new(77)
var _capture := AudioEffectCapture.new()
var _pcm: FileAccess
var _rate: int
var _frame := 0
var _start_us: int


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	L.apply("en")
	root.add_child(_audio)
	# Keep the live station logic and tweens without the console's procedural redraws.
	_station.hide()
	root.add_child(_station)

	var output := OS.get_cmdline_user_args()[0]
	_pcm = FileAccess.open(output.path_join("master.f32"), FileAccess.WRITE)
	_rate = int(AudioServer.get_mix_rate())
	_capture.buffer_length = 2.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), _capture)
	print("Master capture: %s at %d Hz" % [AudioServer.get_driver_name(), _rate])

	# The Cambridge gramophone is still playing when the voyage score starts.
	_start_us = Time.get_ticks_usec()
	_audio.set_mood("cambridge")
	await _seconds(2)
	_audio.toggle_gramophone()
	await _seconds(2)
	var departure := _capture.get_pushed_frames()
	print("Gramophone/departure at %.2f s" % (float(departure) / _rate))
	_audio.set_mood("interlude")
	await _seconds(3)

	_audio.set_mood("principe_prep")
	_station.start_station(_sim, _audio)
	_sim.drive_error = 0.0
	await _until(func(): return _station._phase == _station.Phase.HUSH)
	var c2 := _capture.get_pushed_frames()
	print("C2 hush at %.2f s" % (float(c2) / _rate))
	await _until(func(): return _station._phase == _station.Phase.TOTALITY)
	var totality := _capture.get_pushed_frames()
	print("Totality at %.2f s" % (float(totality) / _rate))
	await _until(func(): return _station._t_game >= float(_sim.gaps[2].t) + 1.0)
	var opened: float = _station._t_game
	_station._toggle_shutter()
	await _until(func(): return _station._t_game >= opened + 9.0)
	_station._toggle_shutter()
	await _until(func(): return _station._phase == _station.Phase.FLASH)
	var c3 := _capture.get_pushed_frames()
	print("C3 return at %.2f s" % (float(c3) / _rate))
	await _seconds(5.5)

	_pcm.close()
	var markers := FileAccess.open(output.path_join("markers.json"), FileAccess.WRITE)
	markers.store_string(JSON.stringify({
		"sample_rate": _rate, "departure": departure, "c2": c2, "totality": totality, "c3": c3,
	}))
	markers.close()
	var discarded := _capture.get_discarded_frames()
	await _audio.stop_and_drain()
	if discarded:
		printerr("FAIL: Master capture dropped %d sample frames" % discarded)
	quit(int(discarded > 0))


func _seconds(seconds: float) -> void:
	var end_frame := _frame + roundi(seconds * FPS)
	await _until(func(): return _frame >= end_frame)


func _until(done: Callable) -> void:
	while not done.call():
		await process_frame
		_frame += 1
		# The mixer runs independently. Pace the simulation with the host clock
		# and use captured sample counts to locate the beats in the PCM.
		var delay := _start_us + roundi(_frame * 1000000.0 / FPS) - Time.get_ticks_usec()
		if delay > 0:
			OS.delay_usec(delay)
		var available := _capture.get_frames_available()
		_pcm.store_buffer(_capture.get_buffer(available).to_byte_array())
