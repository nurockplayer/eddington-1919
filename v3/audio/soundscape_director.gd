extends Node
## The scene director owns the act and contact clocks. Cue C2 and C3 at the
## actual contacts so the brass tick stays continuous through all 302 seconds.

const CROSSFADE_SECONDS := 1.25
const CUE_FADE_SECONDS := 0.45
const CONTACT_FADE_SECONDS := 0.12
const ScorePlayer := preload("res://scripts/audio/score_player.gd")

const STEMS := {
	"dome_wind": preload("stems/dome_wind.wav"),
	"pendulum": preload("stems/pendulum.wav"),
	"clockwork": preload("stems/clockwork.wav"),
	"atlantic": preload("stems/atlantic.wav"),
	"hull": preload("stems/hull.wav"),
	"lamp_chain": preload("stems/lamp_chain.wav"),
	"storm": preload("stems/storm.wav"),
	"insects": preload("stems/insects.wav"),
	"chronometer": preload("stems/chronometer.wav"),
	"awe": preload("stems/awe.wav"),
	"night_rain": preload("stems/night_rain.wav"),
	"pen": preload("stems/pen.wav"),
	"micrometer": preload("stems/micrometer.wav"),
	"morse": preload("stems/morse.wav"),
	"hall": preload("stems/hall.wav"),
	"applause": preload("stems/applause.wav"),
	"theme": preload("stems/theme.wav"),
}
const ONE_SHOTS := ["pen", "micrometer", "morse", "applause", "theme"]
const ACTS := {
	1: ["dome_wind", "pendulum", "clockwork"],
	2: ["atlantic", "hull", "lamp_chain"],
	3: ["storm", "insects", "chronometer"],
	4: ["night_rain"],
	5: ["hall"],
}
const CUES := {
	3: {
		&"storm_cleared": ["insects", "chronometer"],
		&"c2": ["chronometer", "awe"],
		&"c3": ["insects", "chronometer"],
	},
	4: {
		&"write": ["night_rain", "pen"],
		&"measure": ["night_rain", "micrometer"],
		&"telegram": ["night_rain", "morse"],
	},
	5: {
		&"wait": [],
		&"release": ["applause", "theme"],
	},
}

var _act := 0
var _players: Dictionary[String, AudioStreamPlayer] = {}
var _fade: Tween
var _mix_level := 1.0
var use_diegetic_buses := false


func _ready() -> void:
	GameSettings.ensure_sfx_bus()
	ScorePlayer.ensure_bus()
	if use_diegetic_buses:
		for name in [&"Ambience", &"Foley"]:
			if AudioServer.get_bus_index(name) == -1:
				AudioServer.add_bus()
				AudioServer.set_bus_name(AudioServer.bus_count - 1, name)
	# The existing game startup adds makeup gain for its quieter v2 assets.
	for index in AudioServer.get_bus_effect_count(0):
		var effect := AudioServer.get_bus_effect(0, index)
		if effect is AudioEffectHardLimiter and AudioServer.is_bus_effect_enabled(0, index):
			_mix_level = db_to_linear(-effect.pre_gain_db)
			break
	for stem: String in STEMS:
		var stream: AudioStreamWAV = STEMS[stem].duplicate()
		var player := AudioStreamPlayer.new()
		if stem in ONE_SHOTS:
			player.max_polyphony = 8
		else:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		player.name = stem
		player.stream = stream
		player.bus = &"Music" if stem == "theme" else &"SFX"
		if use_diegetic_buses:
			player.bus = &"Foley" if stem in ONE_SHOTS else &"Ambience"
		player.volume_linear = 0.0
		add_child(player)
		_players[stem] = player


func play_act(act: int) -> void:
	_act = act
	_transition([] if act == 0 else ACTS[act], CROSSFADE_SECONDS)


func cue(beat: StringName) -> void:
	var seconds := CONTACT_FADE_SECONDS if beat == &"c2" else CUE_FADE_SECONDS
	_transition(CUES[_act][beat], seconds)


func _transition(stems: Array, seconds: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()
	for stem in _players:
		var player := _players[stem]
		if stem in stems and stem in ONE_SHOTS:
			player.volume_linear = _mix_level
			player.play()
		elif stem in stems:
			if not player.playing:
				player.play()
			_fade.tween_property(player, "volume_linear", _mix_level, seconds)
		elif player.playing:
			_fade.tween_property(player, "volume_linear", 0.0, seconds)
	_fade.tween_callback(_stop_inactive.bind(stems)).set_delay(seconds)


func _stop_inactive(stems: Array) -> void:
	for stem in _players:
		if stem not in stems:
			_players[stem].stop()
