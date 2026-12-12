extends SceneTree

var _director: Node
var _sound: Node
var _passes := 0
var _failures := 0


func _initialize() -> void:
	node_added.connect(_time_principe_ready)
	_run.call_deferred()


func _time_principe_ready(node: Node) -> void:
	if node.name == &"PrincipeSky":
		var start := Time.get_ticks_usec()
		node.ready.connect(func() -> void:
			print("Príncipe _ready (including children): %.3f s" % ((Time.get_ticks_usec() - start) / 1e6)),
			CONNECT_ONE_SHOT)


func _run() -> void:
	var path := OS.get_temp_dir().path_join("edd_audio_%d.cfg" % OS.get_process_id())
	OS.set_environment("EDD_SETTINGS_PATH", path)
	OS.unset_environment("EDD_LOCALE")
	L.apply("en")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	_director = current_scene
	_sound = root.find_child("Soundscape", true, false)
	var title := _bed("Title")
	var deadline := Time.get_ticks_msec() + 2000
	while not _live(title) and Time.get_ticks_msec() < deadline:
		await process_frame
		_sound = root.find_child("Soundscape", true, false)
		title = _bed("Title")
	_check(_director.phase == _director.Phase.TITLE and _live(title) and title.bus == &"Music"
		and Time.get_ticks_msec() <= deadline, "cold-launch title plays ambience on Music within two seconds")
	_director.set_reduced_motion(true)
	var enter := _enter_pressed()
	root.push_input(enter)
	enter.pressed = false
	root.push_input(enter)
	while _director.phase == _director.Phase.INTERLUDE:
		await process_frame

	_sound = root.find_child("Soundscape", true, false)
	var cambridge := _bed("Cambridge")
	_check(_director.phase == _director.Phase.ACT and _director.current_act == 0
		and _live(cambridge) and cambridge.bus == &"Music",
		"New Game starts a Cambridge bed by the first visible frame with reduced motion on")
	if cambridge == null:
		_finish(path)
		return

	var captions: Label = _sound.get_node("CinemaCaptions/Caption")
	var cue: AudioStreamPlayer = _sound.get_node("Cue")
	_check(_visible(captions) and "Cambridge" in captions.text, "Cambridge has one arrival caption")
	var opening_line := captions.text
	var dome: Node = _director.active_scene
	dome.get_node("ShutterAnimation").advance(10.0)
	_check(_visible(captions) and captions.text != opening_line and "Hyades" in captions.text and cue.playing,
		"the shutter finish replaces the arrival caption and plays an accent")
	dome._unhandled_input(_enter_pressed())
	dome._unhandled_input(_enter_pressed())
	_check(not _director._act_next.disabled, "the dome interaction enables Continue")

	await _transition(cambridge, "Voyage", 1)
	# The existing timing checks (Cambridge -> Voyage, Voyage -> Príncipe, Príncipe -> title) run at
	# the shipped fade and card timing; the rest of the journey uses short ones to fit the deadline.
	var shipped_fade: float = _director.fade_seconds
	var shipped_card: float = _director.card_seconds
	var voyage: Node = _director.active_scene
	_check(_sound.get_node_or_null("CinemaCaptions") == null, "Voyage does not mount a second caption layer")
	var chart: Label = voyage.get_node("HUD/Controls/Caption")
	var action: Button = voyage.get_node("HUD/Controls/ChartAction")
	_check(_visible(chart) and not _visible(captions) and "Hyades" in chart.text,
		"Voyage reuses its one chart caption")
	action.pressed.emit()
	_check(_visible(chart) and "Aldebaran" in chart.text and "0.87″" not in chart.text and cue.playing,
		"setting the dividers captions why stars near the Sun matter and plays an accent")
	action.pressed.emit()
	_check(_visible(chart) and "0.87″" in chart.text and "1.75″" in chart.text and not _visible(captions)
		and cue.playing,
		"the comparison replaces the previous line with one caption and plays an accent")
	Engine.time_scale = 16.0
	await create_timer(5.1).timeout
	Engine.time_scale = 1.0
	_check(not _visible(chart), "the chart caption clears after its reading time")

	await _transition(_bed("Voyage"), "Principe", 2)
	_director.fade_seconds = 0.05
	_director.card_seconds = 0.05
	var eclipse: Node = _director.active_scene
	eclipse.playing = false
	var island := _bed("Principe")
	var day := island.volume_linear
	_check(_visible(captions) and "Príncipe" in captions.text, "Príncipe has one arrival caption")
	eclipse.seek(eclipse.C2 - 0.05)
	_check(is_equal_approx(island.volume_linear, day), "the bed stays at daylight level before C2")
	var daylight_rms := _music_rms(eclipse.C2 - eclipse.START - 10.0, 10.0)
	_tick_eclipse(eclipse)
	_check(_visible(captions) and "Second contact" in captions.text, "the simulator's C2 replaces the arrival line")
	await create_timer(0.3).timeout
	var totality_rms := _music_rms(5.0, eclipse.c3 - eclipse.C2 - 10.0)
	print("Príncipe Music RMS: %.2f dBFS before C2, %.2f dBFS during totality (%.2f dB drop)"
		% [daylight_rms, totality_rms, daylight_rms - totality_rms])
	_check(totality_rms >= -45.0 and totality_rms <= -32.0, "totality has an audible Music bed")
	_check(daylight_rms - totality_rms >= 6.0, "C2 drops the Music bed by at least 6 dB")
	eclipse.seek(eclipse.c3 - 0.05)
	_tick_eclipse(eclipse)
	_check(_visible(captions) and "third contact" in captions.text and cue.playing,
		"the simulator's C3 replaces the C2 line and plays an accent")
	await create_timer(1.0).timeout
	_check(is_equal_approx(island.volume_linear, day), "the C3 return restores the daylight bed")

	for localized: Array in [["ja", "第三接触"], ["zh_TW", "第三接觸"], ["ko", "제3접촉"], ["en", "third contact"]]:
		_director.set_locale(localized[0])
		await process_frame
		await process_frame
		_check(_visible(captions) and localized[1] in captions.text,
			"the current beat has one caption in " + localized[0])
	var size := captions.get_theme_font_size("font_size")
	GameSettings.cycle_text_scale(path)
	await process_frame
	await process_frame
	_check(captions.get_theme_font_size("font_size") > size, "caption follows GameSettings text scale")
	GameSettings.set_volume("Music", 0.0, path)
	_check(island.bus == &"Music" and AudioServer.is_bus_mute(AudioServer.get_bus_index(island.bus)),
		"GameSettings mutes the live bed immediately")
	GameSettings.set_volume("Music", 1.0, path)
	_director.fade_seconds = shipped_fade
	_director.card_seconds = shipped_card
	await _director.show_title()
	await create_timer(1.0).timeout
	_check(_director.phase == _director.Phase.TITLE and not island.playing and not _visible(captions),
		"returning from Príncipe to title clears the act sound and caption")
	_director.fade_seconds = 0.05
	_director.card_seconds = 0.05
	await _director.enter_act(2)
	await _ending(island, path)
	_finish(path)


func _ending(island: AudioStreamPlayer, path: String) -> void:
	await _transition(island, "Darkroom", 3)
	var darkroom := _bed("Darkroom")
	_check(_sound.get_node_or_null("CinemaCaptions") == null, "the darkroom owns its one caption")
	_check(_music_rms(0.0, 10.0) >= -50.0, "the darkroom hush carries audible room tone")
	var bench: Node = _director.active_scene.get_node("BenchMount/Bench")
	var instrument: Node = bench._machine
	var lift: AudioStreamPlayer3D = bench._plate.get_node("LiftFoley")
	var seat: AudioStreamPlayer3D = bench._stage.get_node("SeatFoley")
	var drum: AudioStreamPlayer3D = bench.get_node("Attachments/ComparatorBase/DrumClick")
	var lever: AudioStreamPlayer3D = bench.get_node("Attachments/ComparatorBase/LeverClick")
	var cue: AudioStreamPlayer = _sound.get_node("Cue")
	bench._activate(bench._plate_pick)
	_check(lift.playing and not cue.playing and lift.max_polyphony == 1, "lifting plays one glass foley")
	await create_timer(0.4).timeout
	bench._activate(bench._stage_pick)
	await bench._rig.pose_requested
	_check(seat.playing and not cue.playing and seat.max_polyphony == 1, "seating plays one glass foley")
	await bench._rig.pose_reached
	bench._activate(bench._eye_pick)
	await bench._rig.pose_reached
	instrument.turn_drum(15 - instrument.setting_steps)
	_check(drum.playing and not cue.playing, "turning plays the bench's drum foley without a soundscape cue")
	bench._activate(bench._lever_pick)
	_check(lever.playing and not cue.playing and lever.max_polyphony == 1, "switching plates plays one lever foley")
	var caption: Label = bench.get_node("Caption/Stack/Caption")
	_check(caption.text == "Turn the drum to move Star A on the Oxford plate halfway between the two fine lines.",
		"the darkroom's measurement caption is unchanged")
	var eyepiece_dolly: Tween = bench._rig._dolly
	instrument.turn_drum(-instrument.setting_steps)
	assert(bench._rig._dolly != eyepiece_dolly, "Centring the Oxford plate must start the move to the ledger")
	var ledger_bound: float = bench._rig.DOLLY_SECONDS + 0.25
	var ledger_move := await _pose_within(bench._rig, ledger_bound)
	_check(ledger_move <= ledger_bound, "the move to the ledger arrives within its %.2f s dolly (took %.3f s of game time)"
		% [bench._rig.DOLLY_SECONDS, ledger_move])
	_check(bench._ledger.layout.entry[-1] == "At the Sun’s limb 1.57″", "the measured reading is unchanged")
	await _transition(darkroom, "London", 4)
	var london := _bed("London")
	var hall: Node = _director.active_scene
	var announcement: Label = hall.get_node("HUD/Caption")
	var arrival := announcement.text
	_check(_music_rms(0.0, 10.0) >= -50.0, "London has audible hall tone before the announcement")
	_director.set_reduced_motion(false)
	hall.get_node("HUD/BoardAction").pressed.emit()
	_check(not cue.playing and arrival == announcement.text, "seating starts before the announcement cue")
	await create_timer(1.9).timeout
	_check(cue.playing and cue.stream == load("res://assets/music/coda_resolution.ogg")
		and arrival != announcement.text and _visible(announcement) and "1.57″" in announcement.text
		and _sound.get_node_or_null("CinemaCaptions") == null,
		"the seated slide announces the results with one caption and the closing cue")
	GameSettings.set_volume("Music", 0.0, path)
	_check(london != null and london.bus == &"Music" and cue.bus == &"Music"
		and AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")),
		"GameSettings immediately mutes the hall and the closing music")
	GameSettings.set_volume("Music", 1.0, path)
	await hall.slide_change.finished
	_director._act_next.pressed.emit()
	await create_timer(0.25).timeout
	_check(london != null and london.playing and cue.playing, "the final hall and score fade instead of cutting")
	await create_timer(0.7).timeout
	var title := _bed("Title")
	_check(_director.phase == _director.Phase.TITLE and _live(title),
		"returning to the title starts its own ambience within one second")
	await create_timer(0.65).timeout
	_check(london != null and not london.playing and not cue.playing,
		"London's hall and closing music have faded out within two seconds")
	_director._begin.pressed.emit()
	await create_timer(0.2).timeout
	_check(title != null and not title.playing, "New Game stops the title ambience during the opening fade")


func _transition(outgoing: AudioStreamPlayer, next: String, index: int) -> void:
	var previous_level := outgoing.volume_linear if outgoing else 0.0
	var longest_gap := 0.0
	var gap := 0.0
	var overlap := false
	var overlapping_levels: Array[Vector2] = []
	var elapsed := 0.0
	var incoming_elapsed := 0.0
	var journal_elapsed := 0.0
	var journal_samples := PackedStringArray()
	_director._act_next.pressed.emit()
	var incoming := _bed(next)
	while elapsed < 6.0:
		await process_frame
		var step := _director.get_process_delta_time()
		elapsed += step
		if _live(incoming) or _live(outgoing):
			gap = 0.0
		else:
			gap += step
			longest_gap = maxf(longest_gap, gap)
		if _live(incoming) and _live(outgoing):
			overlap = true
			overlapping_levels.append(Vector2(outgoing.volume_linear, incoming.volume_linear))
		if incoming != null and incoming.playing:
			incoming_elapsed += step
		if _director.phase == _director.Phase.JOURNAL:
			if journal_elapsed >= journal_samples.size() * 0.25:
				var levels := PackedStringArray()
				for child in _sound.get_children():
					var bed := child as AudioStreamPlayer
					if bed and bed.playing and String(bed.name).begins_with("Bed"):
						levels.append("%s=%.3f" % [bed.name, bed.volume_linear])
				journal_samples.append("%.2fs [%s]" % [journal_elapsed, ", ".join(levels)])
			if journal_elapsed >= 1.0:
				_director.get_node("ExpeditionJournal/BookAction").pressed.emit()
			else:
				journal_elapsed += step
		if _director.phase == _director.Phase.ACT and (outgoing == null or not outgoing.playing):
			break
	var both_full := false
	for levels in overlapping_levels:
		both_full = both_full or (levels.x >= previous_level * 0.99
			and levels.y >= incoming.volume_linear * 0.99)
	print("Journal before %s (playing beds, linear gains): %s; longest transition gap %.3fs"
		% [next, "; ".join(journal_samples), longest_gap])
	_check(journal_elapsed >= 1.0, "transition to " + next + " holds the journal open before Close")
	_check(_director.phase == _director.Phase.ACT and _director.current_act == index
		and _live(incoming) and outgoing != null and not outgoing.playing
		and overlap and not both_full and longest_gap <= 0.5 and incoming_elapsed <= 1.0,
		"transition to " + next + " overlaps beds without full-level stacking or a gap over 0.5 s")


## Waits for the rig's arrival signal, counting game time (the delta the tween itself runs on)
## rather than wall-clock. Returns the game seconds taken; it stops waiting once the bound is passed, so a late arrival reads above it.
func _pose_within(rig: Node, limit: float) -> float:
	var state := {"reached": false}
	rig.pose_reached.connect(func(_pose: StringName) -> void: state.reached = true, CONNECT_ONE_SHOT)
	var elapsed := 0.0
	while not state.reached and elapsed <= limit:
		await process_frame
		elapsed += rig.get_process_delta_time()
	print("pose move: %.3f s game time (bound %.2f s)" % [elapsed, limit])
	return elapsed


func _bed(id: String) -> AudioStreamPlayer:
	return _sound.get_node_or_null("Bed" + id) as AudioStreamPlayer if _sound else null


func _music_rms(start: float, seconds: float) -> float:
	# Render the settled Music mix offline so the full interval needs no wall-clock wait.
	var playbacks: Array[AudioStreamPlayback] = []
	var gains: Array[float] = []
	for node in _sound.get_children():
		var player := node as AudioStreamPlayer
		if player and player.playing and player.bus == &"Music":
			var playback := player.stream.instantiate_playback()
			playback.start(fposmod(start, player.stream.get_length()))
			playbacks.append(playback)
			gains.append(player.volume_linear)
	var bus := AudioServer.get_bus_index(&"Music")
	var gain := 0.0 if AudioServer.is_bus_mute(bus) else AudioServer.get_bus_volume_linear(bus)
	var frames := roundi(seconds * AudioServer.get_mix_rate())
	var power := 0.0
	for offset in range(0, frames, 4096):
		var count := mini(4096, frames - offset)
		var mix := PackedVector2Array()
		mix.resize(count)
		for i in playbacks.size():
			var samples := playbacks[i].mix_audio(1.0, count)
			for frame in samples.size():
				mix[frame] += samples[frame] * gains[i]
		for sample in mix:
			power += sample.length_squared()
	return linear_to_db(sqrt(power / (2.0 * frames)) * gain)


func _live(player: AudioStreamPlayer) -> bool:
	return player != null and player.playing and player.volume_linear > 0.001


func _visible(label: Label) -> bool:
	return label.is_visible_in_tree() and label.self_modulate.a > 0.0 and not label.text.is_empty()


func _tick_eclipse(eclipse: Node) -> void:
	eclipse.playing = true
	eclipse._process(0.1)
	eclipse.playing = false


func _enter_pressed() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	return event


func _check(ok: bool, message: String) -> void:
	if ok:
		_passes += 1
	else:
		_failures += 1
		printerr("FAIL: " + message)


func _finish(path: String) -> void:
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path.get_basename() + "_progress.cfg")
	print("Five-act audio: %d passed, %d failed" % [_passes, _failures])
	quit(int(_failures != 0))
