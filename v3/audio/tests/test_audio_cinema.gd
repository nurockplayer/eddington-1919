extends SceneTree

const DIRECTOR := "res://v3/audio/soundscape_director.gd"
const STEMS := "res://v3/audio/stems"
const BEDS := [
	["dome_wind", "pendulum", "clockwork"],
	["atlantic", "hull", "lamp_chain"],
	["storm", "insects", "chronometer"],
	["night_rain"],
	["hall"],
]

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ResourceLoader.exists(DIRECTOR):
		_expect(false, "The five-act soundscape director must load")
		quit(1)
		return

	var director: Node = load(DIRECTOR).new()
	var crossfade_seconds: float = load(DIRECTOR).CROSSFADE_SECONDS
	root.add_child(director)
	var files := DirAccess.get_files_at(STEMS)
	var stems_checked := 0
	var bytes := 0
	for file in files:
		if file.get_extension() not in ["wav", "ogg"]:
			continue
		stems_checked += 1
		var stem_path := STEMS.path_join(file)
		var source := FileAccess.open(stem_path, FileAccess.READ)
		bytes += source.get_length()
		_check_pcm(load(stem_path), file)
		_expect(director.has_node(file.get_basename()), "%s is routed to the mixer" % file)
	_expect(stems_checked == 17 and stems_checked == director.get_child_count(),
		"All 17 stems load and are routed")
	_expect(bytes <= 30_000_000, "Committed audio stays within 30 MB")

	director.play_act(1)
	_finish_fade()
	_expect_mix(director, BEDS[0])
	for act in [2, 3, 4, 5, 1]:
		var outgoing := _playing(director)
		director.play_act(act)
		var fade: Tween = get_processed_tweens().back()
		fade.custom_step(crossfade_seconds * 0.5)
		for stem in outgoing + BEDS[act - 1]:
			var player: AudioStreamPlayer = director.get_node(stem)
			_expect(player.playing and player.volume_linear > 0.0 and player.volume_linear < 1.0,
				"Act %d crossfades %s through an intermediate gain" % [act, stem])
		_finish_fade()
		_expect_mix(director, BEDS[act - 1])

	director.play_act(3)
	_finish_fade()
	var tick: AudioStreamPlayer = director.get_node("chronometer")
	tick.seek(1.25)
	var tick_playback_id := tick.get_stream_playback().get_instance_id()
	var before_c2 := tick.get_playback_position()
	_expect(before_c2 >= 1.25, "The test clock starts away from the loop boundary")
	director.cue(&"c2")
	_finish_fade()
	_expect_mix(director, ["chronometer", "awe"])
	var before_c3 := tick.get_playback_position()
	_expect(before_c3 >= before_c2 and tick.get_stream_playback().get_instance_id() == tick_playback_id,
		"C2 preserves the chronometer playback and position")
	_expect(tick.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Tick survives the full totality")
	_expect(director.get_node("awe").stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"Drone survives the full totality")
	director.cue(&"c3")
	_finish_fade()
	_expect_mix(director, ["insects", "chronometer"])
	_expect(tick.get_playback_position() >= before_c3
		and tick.get_stream_playback().get_instance_id() == tick_playback_id,
		"C3 preserves the chronometer playback and position")
	director.play_act(3)
	_finish_fade()
	director.cue(&"storm_cleared")
	_finish_fade()
	_expect_mix(director, ["insects", "chronometer"])
	director.play_act(4)
	director.cue(&"write")
	_finish_fade()
	_expect_mix(director, ["night_rain", "pen"])
	var micrometer: AudioStreamPlayer = director.get_node("micrometer")
	director.cue(&"measure")
	_expect(is_equal_approx(micrometer.volume_linear, 1.0), "The detent starts at its authored gain")
	_finish_fade()
	_expect_mix(director, ["night_rain", "micrometer"])
	micrometer.seek(1.4)
	_expect(micrometer.playing, "The first detent is still in its silent tail")
	var silent_tail_id := micrometer.get_stream_playback().get_instance_id()
	director.cue(&"measure")
	_expect(micrometer.playing and micrometer.get_stream_playback().get_instance_id() != silent_tail_id,
		"Turning the drum again during the silent tail starts a fresh detent")
	_finish_fade()
	_expect(micrometer.max_polyphony >= 8, "Rapid drum turns have separate voices")
	_expect(director.get_node("morse").max_polyphony >= 8, "Rapid relay clicks have separate voices")
	var first_click := micrometer.get_stream_playback()
	for step in 3:
		await create_timer(0.1).timeout
		director.cue(&"measure")
		_finish_fade()
	var overlap_position := first_click.get_playback_position()
	await create_timer(0.1).timeout
	_expect(first_click.get_playback_position() > overlap_position,
		"The first detent is still advancing after three rapid turns")
	first_click = null
	director.cue(&"telegram")
	_finish_fade()
	_expect_mix(director, ["night_rain", "morse"])
	director.play_act(5)
	_finish_fade()
	director.cue(&"wait")
	_finish_fade()
	_expect_mix(director, [])
	director.cue(&"release")
	_finish_fade()
	_expect_mix(director, ["applause", "theme"])

	director.queue_free()
	await process_frame
	print("Audio cinema: %d stems, 5 act crossfades, 8 cues, detent onset and overlap, clock continuity, %d failures" % [
		stems_checked, failures])
	quit(1 if failures else 0)


func _check_pcm(stream: AudioStream, file: String) -> void:
	if not (stream is AudioStreamWAV and stream.format == AudioStreamWAV.FORMAT_16_BITS):
		_expect(false, "%s loads as 16-bit PCM" % file)
		return
	var pcm: PackedByteArray = stream.data
	var peak := 0
	var power := 0.0
	for offset in range(0, pcm.size(), 2):
		var sample := pcm.decode_s16(offset)
		peak = maxi(peak, absi(sample))
		power += float(sample) * sample
	var rms := linear_to_db(sqrt(power / (pcm.size() / 2.0)) / 32768.0)
	_expect(peak < 29_205 and rms > -43.0 and rms < -14.0,
		"%s has safe peak and audible RMS (%.1f dBFS)" % [file, rms])
	if file == "micrometer.wav":
		var onset_peak := 0
		for offset in range(0, roundi(stream.mix_rate * 0.01) * 4, 2):
			onset_peak = maxi(onset_peak, absi(pcm.decode_s16(offset)))
		_expect(onset_peak > 300, "The micrometer clicks within the first 10 ms")


func _playing(director: Node) -> Array:
	var playing := []
	for player: AudioStreamPlayer in director.get_children():
		if player.playing:
			playing.append(String(player.name))
	return playing


func _expect_mix(director: Node, expected: Array) -> void:
	var playing := _playing(director)
	playing.sort()
	expected = expected.duplicate()
	expected.sort()
	_expect(playing == expected, "Playing %s, expected %s" % [playing, expected])
	for stem in playing:
		_expect(is_equal_approx(director.get_node(stem).volume_linear, 1.0),
			"%s reaches its authored mix level" % stem)


func _finish_fade() -> void:
	get_processed_tweens().back().custom_step(2.0)


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
