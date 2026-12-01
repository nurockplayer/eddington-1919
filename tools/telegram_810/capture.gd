extends "res://tests/test_v2_e2e.gd"
## Stage the real no-result form, then record its Send beat and the live mix.

var _out := OS.get_environment("EDD_CAPTURE_DIR")
var _windowed := DisplayServer.get_name() != "headless"
var _frames := 0
var _start_us: int
var _frame_us: int
var _clip_seconds := {}
var _scene_seconds := {}
var _states: Array[Dictionary] = []


func _run() -> void:
	print("CAPTURE staging")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var game := current_scene
	_stages = game.get_node("StageContainer")
	_dialogue = game.get_node("DialogueBar")
	game._sim = Sim.new()
	game._show_darkroom()
	var darkroom: Control = game._stage
	if not await _finish_dialogue("Darkroom introduction") \
			or not await _press(_stages, Judgment.TELEGRAMS[3].text) \
			or not await _press(_stages, Judgment.reasons_for(darkroom._sim)[1].text):
		quit(1)
		return
	for i in 90:
		await process_frame
	var recorder := AudioEffectRecord.new()
	if _windowed:
		AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), recorder)
		recorder.set_recording_active(true)
	_start_us = Time.get_ticks_usec()
	_frame_us = _start_us
	var player: AudioStreamPlayer = game._audio._morse_player
	player.finished.connect(func(): _mark("cue_finished"))
	_dialogue.line_shown.connect(func(_line): _mark("reply"), CONNECT_ONE_SHOT)
	await _pace(30)
	_mark("send")
	darkroom._send.grab_focus()
	_key(KEY_ENTER)
	print("CAPTURE draw expected")
	await _save(darkroom, "01-key-down")
	print("CAPTURE first frame saved")
	while player.stream == null:
		await _pace(1)
	_mark("cue_start")
	await _pace(30)
	await _save(darkroom, "02-mid-feed")
	await _pace(63)
	await _save(darkroom, "03-hold")
	await _pace(39)
	if _windowed:
		recorder.set_recording_active(false)
		if recorder.get_recording().save_to_wav(_out.path_join("send-beat.wav")) != OK:
			quit(1)
			return
	var receipt := FileAccess.open(_out.path_join("beat.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"locale": L.current(), "text_scale": GameSettings.text_scale,
		"reduced_motion": GameSettings.reduced_motion, "display": DisplayServer.get_name(),
		"size": [root.size.x, root.size.y], "scene_seconds": _scene_seconds,
		"clip_seconds": _clip_seconds, "states": _states}, "\t") + "\n")
	receipt.close()
	await game._audio.stop_and_drain()
	print("CAPTURE done")
	quit()


func _mark(label: String) -> void:
	_scene_seconds[label] = _frames / 60.0
	if _windowed:
		_clip_seconds[label] = (Time.get_ticks_usec() - _start_us) / 1000000.0


func _save(darkroom: Control, name: String) -> void:
	_states.append({"name": name, "at": _frames / 60.0, "key_down": darkroom._send.button_pressed,
		"tape_fraction": 1.0 + darkroom._tape.position.x / darkroom._tape.size.x,
		"cable": darkroom._tape_text.text, "reply_visible": _dialogue.active})
	if _windowed:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(_out.path_join(name + ".png")) == OK)


func _pace(frames: int) -> void:
	for i in frames:
		await process_frame
		_frames += 1
		if _windowed:
			var now := Time.get_ticks_usec()
			_frame_us = maxi(_frame_us + 16667, now)
			OS.delay_usec(_frame_us - now)
