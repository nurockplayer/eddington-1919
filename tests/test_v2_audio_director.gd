extends SceneTree

const AudioDirector := preload("res://scripts/v2/audio_director.gd")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var audio := AudioDirector.new()
	root.add_child(audio)

	audio.set_mood("cambridge", 0.1)
	await create_timer(0.15).timeout
	for i in 20:
		var mood := "principe_prep" if i % 2 == 0 else "cambridge"
		audio.set_mood(mood, 0.45 if mood == "principe_prep" else 0.1)
		await process_frame
	await create_timer(0.55).timeout
	_check_player(audio._active_music, true, -12.0, "Score after 20 fast mood switches")
	_check_player(audio._rain_player, true, -15.5, "Rain after 20 fast mood switches")

	_check(audio.toggle_gramophone(), "First toggle turns the gramophone on")
	await create_timer(0.9).timeout
	_check_player(audio._gramophone, true, -9.0, "Gramophone on")
	_check_player(audio._active_music, true, -26.0, "Score ducked")
	_check(not audio.toggle_gramophone(), "Second toggle turns the gramophone off")
	await create_timer(0.1).timeout
	_check(audio.toggle_gramophone(), "Third toggle reverses the unfinished fade-out")
	await create_timer(0.9).timeout
	_check_player(audio._gramophone, true, -9.0, "Gramophone survives the old stop callback")
	_check_player(audio._active_music, true, -26.0, "Score ducked after rapid toggles")
	audio.stop_gramophone()
	await create_timer(0.6).timeout
	_check_player(audio._gramophone, false, -80.0, "Gramophone stopped")
	_check_player(audio._active_music, true, -12.0, "Score recovered")

	var birds: AudioStreamPlayer = audio._beds["birds"]
	var full_bird_bed := birds.stream
	audio.set_mood("principe_prep", 0.1)
	await create_timer(0.2).timeout
	audio.set_mood("principe_lead_in", 0.1)
	await create_timer(0.2).timeout
	_check(birds.stream != full_bird_bed, "Station lead-in must use the filtered bird recording")
	_check_player(birds, true, -12.0, "Birds before second contact")
	_check_player(audio._beds["surf"], true, -17.0, "Surf before second contact")
	audio.set_mood("totality_hush")
	await create_timer(1.7).timeout
	_check_player(audio._beds["birds"], false, -80.0, "Birds at second contact")
	_check_player(audio._beds["surf"], true, -38.0, "Surf at second contact")

	audio.set_mood("principe_prep")
	await process_frame
	audio.set_mood("totality_hush")
	await process_frame
	audio.set_mood("totality_active")
	await create_timer(3.35).timeout
	_check(not audio._music_a.playing and not audio._music_b.playing,
		"totality_active must not use departure_promise or any other score")
	_check_player(audio._beds["insects"], true, -32.0, "Faint insects during totality")
	_check_player(audio._beds["surf"], true, -38.0, "Faint surf during totality")

	audio.set_mood("principe_prep", 0.1)
	await create_timer(0.2).timeout
	_check(birds.stream == full_bird_bed, "C3 return must restore the original bird recording")
	_check_player(birds, true, -12.0, "Birds returning after third contact")

	audio.set_mood("darkroom")
	audio.play_morse_burst()
	_check_player(audio._morse_player, true, -20.0, "Darkroom telegraph")

	await audio.stop_and_drain()
	audio.free()
	print("AudioDirector: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(1 if _failures else 0)


func _check_player(player: AudioStreamPlayer, playing: bool, db: float, label: String) -> void:
	_check(player.playing == playing and is_equal_approx(player.volume_db, db),
		"%s expected playing=%s at %.1f dB, got playing=%s at %.1f dB" %
		[label, playing, db, player.playing, player.volume_db])


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)
