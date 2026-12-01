extends SceneTree
## Record the live v2 mix on a short, scripted listening route.

const AudioDirector := preload("res://scripts/v2/audio_director.gd")
const Settings := preload("res://scripts/settings.gd")
const FPS := 60.0

var _audio := AudioDirector.new()
var _start_us: int
var _frame := 0
var _sections: Array[Dictionary] = []


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	print("CAPTURE staging")
	var output := OS.get_environment("EDD_CAPTURE_DIR")
	Settings.load_settings()
	root.add_child(_audio)
	var recorder := AudioEffectRecord.new()
	var master := AudioServer.get_bus_index("Master")
	AudioServer.add_bus_effect(master, recorder)
	print("CAPTURE draw expected")
	await RenderingServer.frame_post_draw

	recorder.set_recording_active(true)
	_start_us = Time.get_ticks_usec()
	_section("Cambridge", "cambridge")
	await _wait(2.0)
	print("CAPTURE first frame saved")
	_audio.toggle_gramophone()
	await _wait(4.0)
	_audio.stop_gramophone()
	await _wait(2.0)

	_section("Príncipe lead-in", "principe_prep")
	await _wait(4.0)
	_section("Second contact", "totality_hush")
	await _wait(2.2)
	_section("Totality", "totality_active")
	_audio.play_sfx("diamond_ring")
	await _wait(3.0)
	_audio.play_sfx("shutter_open")
	await _wait(2.0)
	_audio.play_sfx("shutter_close")
	await _wait(3.0)

	_section("Darkroom", "darkroom")
	await _wait(1.0)
	_audio.play_sfx("slosh")
	await _wait(3.0)
	_audio.play_morse_burst()
	await _wait(4.0)
	_section("London", "epilogue")
	await _wait(8.0)

	recorder.set_recording_active(false)
	var error := recorder.get_recording().save_to_wav(output.path_join("route.wav"))
	if error != OK:
		printerr("Could not write route.wav: " + error_string(error))
		quit(1)
		return
	var sections := FileAccess.open(output.path_join("sections.json"), FileAccess.WRITE)
	sections.store_string(JSON.stringify(_sections))
	sections.close()
	await _audio.stop_and_drain()
	print("CAPTURE done")
	quit()


func _section(label: String, mood: String) -> void:
	_sections.append({"label": label, "start": (Time.get_ticks_usec() - _start_us) / 1000000.0})
	_audio.set_mood(mood)


func _wait(seconds: float) -> void:
	# Fixed-FPS simulation still needs to run at the audio device's wall-clock pace.
	for i in roundi(seconds * FPS):
		await process_frame
		_frame += 1
		var delay := _start_us + roundi(_frame * 1000000.0 / FPS) - Time.get_ticks_usec()
		if delay > 0:
			OS.delay_usec(delay)
