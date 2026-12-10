class_name V3Soundscape
extends Node

const CAPTIONS := preload("captions/cinema_captions.tscn")
const RainSource := preload("res://scripts/v2/audio_director.gd")
const TITLE := "res://v3/director/scenes/title_cosmos.tscn"
const CROSSFADE := 0.75
const DAY_LEVEL := 1.35
const NIGHT_LEVEL := 0.36
const MOTIF := preload("res://assets/music/departure_motif.ogg")
const PROMISE := preload("res://assets/music/departure_promise.ogg")
const MIXES := {
	EpicEventBus.Act.CAMBRIDGE: {"Cambridge": 0.60, "Rain": 0.65},
	EpicEventBus.Act.VOYAGE: {"Voyage": 0.45},
	EpicEventBus.Act.PRINCIPE: {"Principe": DAY_LEVEL},
}
const ACCENTS := {
	"act1.hyades": [PROMISE, 1.5],
	"voyage.newton": [MOTIF, 0.0],
	"voyage.comparison": [MOTIF, 4.0],
	"act3.c3": [PROMISE, 6.0],
}

var _director: Node
var _beds: Dictionary[String, AudioStreamPlayer] = {}
var _bed_fade: Tween
var _cue_fade: Tween
var _playing_act := false
var _cue: AudioStreamPlayer
var _captions: CanvasLayer
var _voyage_caption: Label
var _caption_hold: Timer


static func attach(act: Node, bus: EpicEventBus, voyage_caption: Label = null) -> void:
	var parent := act.get_parent()
	var director := parent if parent.scene_file_path == TITLE else null
	var host := director if director else act
	var mix := host.get_node_or_null("Soundscape") as V3Soundscape
	if mix == null:
		mix = V3Soundscape.new()
		mix.name = "Soundscape"
		mix._director = director
		mix._voyage_caption = voyage_caption
		host.add_child(mix)
	else:
		mix._voyage_caption = voyage_caption
		if voyage_caption and mix._captions:
			mix.remove_child(mix._captions)
		elif not voyage_caption and (not mix._captions or not mix._captions.get_parent()):
			if not mix._captions:
				mix._captions = CAPTIONS.instantiate()
			mix.add_child(mix._captions)
	bus.act_entered.connect(mix.play_act)
	bus.caption_requested.connect(mix._show_beat.unbind(1))
	bus.audio_cue_requested.connect(mix.cue.unbind(1))
	act.tree_exiting.connect(mix._leave_act)


func _ready() -> void:
	if _director:
		GameSettings.load_settings(_director.save_path)
		GameSettings.refresh_fonts(get_tree())
	GameSettings.apply_audio()

	_add_ogg_bed("Cambridge", preload("res://assets/music/cambridge_rain.ogg"))
	_add_ogg_bed("Voyage", preload("res://assets/sfx/bed_surf.ogg"))
	_add_ogg_bed("Principe", preload("res://assets/sfx/bed_birds_lead_in.ogg"))
	_add_ogg_bed("PrincipeNight", preload("res://assets/sfx/bed_insects.ogg"))
	var rain := RainSource.new()
	rain._rng.seed = 19190529
	_beds["Rain"] = _player("BedRain", rain._synth_rain_loop())
	rain.free()
	_cue = _player("Cue", null)

	if not _voyage_caption:
		_captions = CAPTIONS.instantiate()
		add_child(_captions)
	_caption_hold = Timer.new()
	_caption_hold.one_shot = true
	_caption_hold.wait_time = 5.0
	_caption_hold.timeout.connect(_clear_caption)
	add_child(_caption_hold)


func _process(_delta: float) -> void:
	# Carry the outgoing bed through the director's intertitle until the new act enters.
	if _playing_act and _director and (_director.current_act < 0 or _director.current_act >= MIXES.size()):
		_playing_act = false
		_mix_beds({}, CROSSFADE)


func play_act(act: EpicEventBus.Act) -> void:
	_playing_act = true
	_mix_beds(MIXES[act], CROSSFADE)


func cue(contact: StringName) -> void:
	var ingress := contact == &"c2"
	_mix_beds({"PrincipeNight": NIGHT_LEVEL} if ingress else {"Principe": DAY_LEVEL},
		0.12 if ingress else 0.65)
	_show_beat("act3." + contact)


func _add_ogg_bed(id: String, source: AudioStreamOggVorbis) -> void:
	var stream := source.duplicate() as AudioStreamOggVorbis
	stream.loop = true
	_beds[id] = _player("Bed" + id, stream)


func _player(id: String, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = id
	player.stream = stream
	player.bus = &"Music"
	player.volume_linear = 0.0
	add_child(player)
	return player


func _mix_beds(levels: Dictionary, seconds: float) -> void:
	if _bed_fade:
		_bed_fade.kill()
	_bed_fade = create_tween().set_parallel()
	for id in _beds:
		var player := _beds[id]
		var gain: float = levels.get(id, 0.0)
		if gain > 0.0 and not player.playing:
			player.play()
		if player.playing:
			_bed_fade.tween_property(player, "volume_linear", gain, seconds)
			if gain == 0.0:
				_bed_fade.tween_callback(player.stop).set_delay(seconds)


func _show_beat(key: String) -> void:
	if _voyage_caption:
		_voyage_caption.self_modulate.a = 1.0
	else:
		_captions.show_caption(key)
	_caption_hold.start()
	if key in ACCENTS:
		var accent: Array = ACCENTS[key]
		if _cue_fade:
			_cue_fade.kill()
		_cue.stream = accent[0]
		_cue.volume_linear = 0.0
		_cue.play(accent[1])
		_cue_fade = create_tween()
		_cue_fade.tween_property(_cue, "volume_linear", 0.32, 0.12)
		_cue_fade.tween_interval(2.48)
		_cue_fade.tween_property(_cue, "volume_linear", 0.0, 0.6)
		_cue_fade.tween_callback(_cue.stop)


func _clear_caption() -> void:
	if _voyage_caption:
		_voyage_caption.self_modulate.a = 0.0
	else:
		_captions.clear_caption()


func _leave_act() -> void:
	_caption_hold.stop()
	_clear_caption()
	_voyage_caption = null
	_cue.stop()
