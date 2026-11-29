extends Node
## Unified v2 Audio Director: real sampled music/ambience beds, dramatic 2nd-contact
## silence curve, and crafted physical foley (paper, brass, shutter, plate slide,
## developer slosh, Morse key, rain).

const ScorePlayer := preload("res://scripts/audio/score_player.gd")
const Settings := preload("res://scripts/settings.gd")

const MUSIC_DIR := "res://assets/music/"
const SFX_DIR := "res://assets/sfx/"
const GRAMOPHONE_PATH := "res://assets/audio/gramophone_home_fires_1915.ogg"

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music: AudioStreamPlayer
var _gramophone: AudioStreamPlayer
var _beds := {}
var _foley_bank := {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx := 0
var _morse_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer
var _current_mood := ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 19190529
	Settings.ensure_sfx_bus()
	ScorePlayer.ensure_bus()
	Settings.apply_audio()

	_music_a = _make_player("Music")
	_music_b = _make_player("Music")
	_active_music = _music_a
	_gramophone = _make_player("Music")
	_gramophone.volume_db = -10.0

	for i in 8:
		_sfx_pool.append(_make_player("SFX"))

	_morse_player = _make_player("SFX")
	_rain_player = _make_player("SFX")

	_load_beds()
	_build_foley_bank()


func _make_player(bus_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	add_child(p)
	return p


func stop_and_drain() -> void:
	for player: AudioStreamPlayer in get_children():
		player.stop()
	# Leave two mix callbacks for Godot's 4,096-frame Dummy buffers (GH-76745).
	await get_tree().create_timer(0.25, true, false, true).timeout


func _load_beds() -> void:
	for key: String in ["birds", "insects", "surf"]:
		var path: String = SFX_DIR + "bed_" + key + ".ogg"
		var p := _make_player("SFX")
		p.volume_db = -80.0
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStreamOggVorbis:
				var copy := stream.duplicate() as AudioStreamOggVorbis
				copy.loop = true
				p.stream = copy
		_beds[key] = p
	# Gentle rain loop for Cambridge night.
	_rain_player.stream = _synth_rain_loop()
	_rain_player.volume_db = -80.0


func set_mood(mood: String, fade_s: float = 1.6) -> void:
	if mood == _current_mood:
		return
	_current_mood = mood
	stop_gramophone(0.6)
	match mood:
		"title":
			_crossfade_music("departure_motif.ogg", -11.0, true, fade_s)
			_fade_bed("birds", -80.0, fade_s)
			_fade_bed("insects", -80.0, fade_s)
			_fade_bed("surf", -26.0, fade_s)
			_fade_player(_rain_player, -80.0, fade_s)
		"cambridge":
			_crossfade_music("cambridge_rain.ogg", -12.0, true, fade_s)
			_fade_bed("birds", -80.0, fade_s)
			_fade_bed("insects", -80.0, fade_s)
			_fade_bed("surf", -80.0, fade_s)
			_fade_player(_rain_player, -15.5, fade_s)
		"interlude":
			_crossfade_music("departure_promise.ogg", -10.5, false, fade_s)
			_fade_bed("birds", -80.0, fade_s)
			_fade_bed("insects", -80.0, fade_s)
			_fade_bed("surf", -22.0, fade_s)
			_fade_player(_rain_player, -80.0, fade_s)
		"principe_prep":
			_crossfade_music("", -80.0, false, fade_s)
			_fade_bed("birds", -16.0, fade_s)
			_fade_bed("insects", -19.0, fade_s)
			_fade_bed("surf", -21.0, fade_s)
			_fade_player(_rain_player, -80.0, fade_s)
		"totality_hush":
			# Dramatic 2nd-contact silence: tropical birds & surf vanish!
			_crossfade_music("", -80.0, false, 1.2)
			_fade_bed("birds", -80.0, 1.4)
			_fade_bed("insects", -32.0, 1.6)
			_fade_bed("surf", -38.0, 1.4)
			_fade_player(_rain_player, -80.0, 0.8)
		"totality_active":
			_crossfade_music("departure_promise.ogg", -16.5, true, 3.2)
			_fade_bed("birds", -80.0, 0.5)
			_fade_bed("insects", -24.0, 2.5)
			_fade_bed("surf", -28.0, 3.0)
		"darkroom":
			_crossfade_music("", -80.0, false, fade_s)
			_fade_bed("birds", -80.0, fade_s)
			_fade_bed("insects", -20.0, fade_s)
			_fade_bed("surf", -25.0, fade_s)
			_fade_player(_rain_player, -80.0, fade_s)
		"epilogue":
			_crossfade_music("coda_resolution.ogg", -10.0, false, fade_s)
			_fade_bed("birds", -80.0, fade_s)
			_fade_bed("insects", -80.0, fade_s)
			_fade_bed("surf", -80.0, fade_s)
			_fade_player(_rain_player, -80.0, fade_s)


func toggle_gramophone() -> bool:
	if _gramophone.playing:
		stop_gramophone(0.5)
		return false
	if ResourceLoader.exists(GRAMOPHONE_PATH):
		_gramophone.stream = load(GRAMOPHONE_PATH)
		_gramophone.volume_db = -26.0
		_gramophone.play()
		var tw := create_tween()
		tw.tween_property(_gramophone, "volume_db", -9.0, 0.8)
		_fade_player(_active_music, -26.0, 0.8)
		return true
	return false


func stop_gramophone(fade_s: float = 0.5) -> void:
	if not _gramophone.playing:
		return
	var tw := create_tween()
	tw.tween_property(_gramophone, "volume_db", -80.0, fade_s)
	tw.tween_callback(_gramophone.stop)
	if _current_mood == "cambridge":
		_fade_player(_active_music, -12.0, fade_s)


func play_sfx(kind: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if not _foley_bank.has(kind):
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.stream = _foley_bank[kind]
	p.volume_db = vol_db
	p.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	p.play()


func play_morse_burst(dots_dashes: String = "-.-. .-.. --- ..- -..") -> void:
	_morse_player.stream = _synth_morse(dots_dashes)
	_morse_player.volume_db = -8.0
	_morse_player.play()


func _crossfade_music(filename: String, target_db: float, loop: bool, fade_s: float) -> void:
	var old_p := _active_music
	var new_p := _music_b if _active_music == _music_a else _music_a
	_active_music = new_p
	if old_p.playing:
		var tw_out := create_tween()
		tw_out.tween_property(old_p, "volume_db", -80.0, fade_s)
		tw_out.tween_callback(old_p.stop)
	if filename.is_empty():
		return
	var path := MUSIC_DIR + filename
	if not ResourceLoader.exists(path):
		return
	var stream := load(path)
	if stream is AudioStreamOggVorbis:
		var copy := stream.duplicate() as AudioStreamOggVorbis
		copy.loop = loop
		new_p.stream = copy
	else:
		new_p.stream = stream
	new_p.volume_db = -42.0
	new_p.play()
	var tw_in := create_tween()
	tw_in.tween_property(new_p, "volume_db", target_db, fade_s)


func _fade_bed(key: String, target_db: float, fade_s: float) -> void:
	if not _beds.has(key):
		return
	_fade_player(_beds[key], target_db, fade_s)


func _fade_player(p: AudioStreamPlayer, target_db: float, fade_s: float) -> void:
	if p.stream == null:
		return
	if target_db > -70.0 and not p.playing:
		p.volume_db = -60.0
		p.play()
	var tw := create_tween()
	tw.tween_property(p, "volume_db", target_db, maxf(fade_s, 0.05))
	if target_db <= -75.0:
		tw.tween_callback(p.stop)


# ---------------------------------------------------------------------------
# Crafted physical foley synthesis (warm, damped acoustic transients)

func _build_foley_bank() -> void:
	_foley_bank["ui_click"]     = _synth_wood_click(520.0, 0.045, 0.45)
	_foley_bank["paper_flip"]   = _synth_paper(0.24, 0.55)
	_foley_bank["brass_tick"]   = _synth_brass_click(1450.0, 0.032, 0.48)
	_foley_bank["shutter_open"] = _synth_shutter(true)
	_foley_bank["shutter_close"] = _synth_shutter(false)
	_foley_bank["plate_slide"]  = _synth_plate_slide()
	_foley_bank["metronome"]    = _synth_wood_click(860.0, 0.055, 0.62)
	_foley_bank["gear_slip"]    = _synth_gear_slip()
	_foley_bank["slosh"]        = _synth_slosh()
	_foley_bank["blink"]        = _synth_brass_click(980.0, 0.028, 0.42)
	_foley_bank["diamond_ring"] = _synth_chime(587.33, 1.35)
	_foley_bank["settle"]       = _synth_chime(440.0, 0.55)


func _pack_wav(samples: PackedFloat32Array, rate: int = 22050, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, clampi(int(samples[i] * 32000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	wav.loop_end = samples.size()
	wav.data = data
	return wav


func _synth_wood_click(freq: float, dur: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 72.0)
		var wn := _rng.randf_range(-1.0, 1.0)
		lp += 0.35 * (wn - lp)
		s[i] = gain * env * (0.68 * sin(TAU * freq * t) + 0.32 * sin(TAU * freq * 1.48 * t) + 0.25 * lp)
	return _pack_wav(s, rate)


func _synth_brass_click(freq: float, dur: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 110.0)
		s[i] = gain * env * (0.55 * sin(TAU * freq * t) + 0.35 * sin(TAU * freq * 2.13 * t) + 0.15 * sin(TAU * freq * 3.7 * t))
	return _pack_wav(s, rate)


func _synth_paper(dur: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var prev := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		var env := sin(PI * u) * (0.55 + 0.45 * sin(PI * clampf(u * 2.4, 0.0, 1.0)))
		var wn := _rng.randf_range(-1.0, 1.0)
		# Band-pass paper rustle.
		var hp := wn - prev * 0.82
		prev = wn
		lp += 0.28 * (hp - lp)
		s[i] = gain * env * lp
	return _pack_wav(s, rate)


func _synth_shutter(opening: bool) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.14
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var f0 := 340.0 if opening else 250.0
	var f1 := 1120.0 if opening else 780.0
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var thump := exp(-t * 48.0) * sin(TAU * f0 * t)
		var latch_t := maxf(t - 0.022, 0.0)
		var latch := (1.0 if t >= 0.022 else 0.0) * exp(-latch_t * 95.0) * sin(TAU * f1 * latch_t)
		var wn := _rng.randf_range(-1.0, 1.0)
		lp += 0.22 * (wn - lp)
		s[i] = 0.62 * (0.55 * thump + 0.45 * latch + 0.18 * lp * exp(-t * 36.0))
	return _pack_wav(s, rate)


func _synth_plate_slide() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.42
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var u := t / dur
		var wn := _rng.randf_range(-1.0, 1.0)
		lp += 0.14 * (wn - lp)
		var slide := sin(PI * clampf(u / 0.72, 0.0, 1.0)) * lp * 0.52
		var clack_t := maxf(t - 0.30, 0.0)
		var clack := (1.0 if t >= 0.30 else 0.0) * exp(-clack_t * 68.0) * (0.65 * sin(TAU * 420.0 * clack_t) + 0.35 * sin(TAU * 910.0 * clack_t))
		s[i] = clampf(slide + 0.58 * clack, -0.9, 0.9)
	return _pack_wav(s, rate)


func _synth_gear_slip() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.32
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / rate
		var pulse := pow(maxf(sin(TAU * 18.0 * t), 0.0), 4.0)
		var env := exp(-t * 7.5)
		s[i] = 0.48 * env * pulse * (0.7 * sin(TAU * 620.0 * t) + 0.3 * sin(TAU * 1290.0 * t))
	return _pack_wav(s, rate)


func _synth_slosh() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.35
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var u := float(i) / n
		var env := sin(PI * u)
		var wn := _rng.randf_range(-1.0, 1.0)
		lp1 += 0.07 * (wn - lp1)
		lp2 += 0.16 * (lp1 - lp2)
		s[i] = 0.55 * env * lp2
	return _pack_wav(s, rate)


func _synth_chime(freq: float, dur: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / rate
		var atk := minf(t / 0.025, 1.0)
		var env := atk * exp(-t * (3.2 / dur))
		s[i] = 0.35 * env * (0.7 * sin(TAU * freq * t) + 0.25 * sin(TAU * freq * 2.0 * t) + 0.08 * sin(TAU * freq * 3.0 * t))
	return _pack_wav(s, rate)


func _synth_morse(pattern: String) -> AudioStreamWAV:
	var rate := 22050
	var unit := 0.065
	var total := 0.1
	for ch in pattern:
		match ch:
			".": total += unit * 2.0
			"-": total += unit * 4.0
			" ": total += unit * 2.5
	var n := int(total * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var cursor := 0.04
	for ch in pattern:
		var dur := 0.0
		if ch == ".":
			dur = unit
		elif ch == "-":
			dur = unit * 2.8
		elif ch == " ":
			cursor += unit * 2.2
			continue
		var i0 := int(cursor * rate)
		var i1 := mini(int((cursor + dur) * rate), n)
		for i in range(i0, i1):
			var lt := float(i - i0) / rate
			var env := minf(lt / 0.008, 1.0) * minf((dur - lt) / 0.008, 1.0)
			s[i] = 0.42 * clampf(env, 0.0, 1.0) * sin(TAU * 760.0 * lt)
		cursor += dur + unit * 0.9
	return _pack_wav(s, rate)


func _synth_rain_loop() -> AudioStreamWAV:
	var rate := 22050
	var dur := 4.0
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var hp_prev := 0.0
	for i in n:
		var wn := _rng.randf_range(-1.0, 1.0)
		var hp := wn - hp_prev * 0.65
		hp_prev = wn
		lp += 0.16 * (hp - lp)
		# Soft raindrop taps scattered through the bed.
		var drop := 0.0
		if _rng.randf() < 0.0018:
			drop = _rng.randf_range(0.08, 0.22)
		s[i] = clampf(lp * 0.42 + drop, -0.6, 0.6)
	# Crossfade loop seam cleanly.
	var seam := int(0.15 * rate)
	for i in seam:
		var k := float(i) / seam
		s[i] = lerpf(s[n - seam + i], s[i], k)
	return _pack_wav(s, rate, true)
