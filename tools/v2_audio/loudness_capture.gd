extends SceneTree
## Replay the #870 seed-77 station capture in Movie Maker at 60 fps.

const AudioDirector := preload("res://scripts/v2/audio_director.gd")
const Sim := preload("res://scripts/eclipse_sim.gd")
const Station := preload("res://scenes/v2/desk_eclipse_station.tscn")
const FPS := 60

var _audio := AudioDirector.new()
var _station := Station.instantiate()
var _sim := Sim.new(77)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	L.apply("en")
	root.add_child(_audio)
	# Keep the live station logic and tweens without procedural redraws.
	_station.hide()
	root.add_child(_station)

	print("CAPTURE draw expected")
	await RenderingServer.frame_post_draw
	await process_frame
	print("CAPTURE first frame saved")

	# The Cambridge gramophone is still playing when the voyage score starts.
	_audio.set_mood("cambridge")
	await _seconds(2)
	_audio.toggle_gramophone()
	await _seconds(2)
	var departure := Engine.get_process_frames()
	_audio.set_mood("interlude")
	await _seconds(3)

	_audio.set_mood("principe_prep")
	_station.start_station(_sim, _audio)
	_sim.drive_error = 0.0
	await _until(func(): return _station._phase == _station.Phase.HUSH)
	var c2 := Engine.get_process_frames()
	await _until(func(): return _station._phase == _station.Phase.TOTALITY)
	var totality := Engine.get_process_frames()
	await _until(func(): return _station._t_game >= float(_sim.gaps[2].t) + 1.0)
	var opened: float = _station._t_game
	_station._toggle_shutter()
	await _until(func(): return _station._t_game >= opened + 9.0)
	_station._toggle_shutter()
	await _until(func(): return _station._phase == _station.Phase.FLASH)
	var c3 := Engine.get_process_frames()
	await _seconds(5.1)

	var output := OS.get_environment("EDD_CAPTURE_DIR")
	var markers := FileAccess.open(output.path_join("markers.json"), FileAccess.WRITE)
	markers.store_string(JSON.stringify({
		"departure": departure, "c2": c2, "totality": totality, "c3": c3,
	}))
	markers.close()
	print("CAPTURE done")
	quit()


func _seconds(seconds: float) -> void:
	for i in roundi(seconds * FPS):
		await process_frame


func _until(done: Callable) -> void:
	while not done.call():
		await process_frame
