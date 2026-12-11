class_name V3Soundscape
extends Node

const CAPTIONS := preload("captions/cinema_captions.tscn")
const RainSource := preload("res://scripts/v2/audio_director.gd")
const TITLE := "res://v3/director/scenes/title_cosmos.tscn"
const TITLE_LEVEL := 0.08
const CROSSFADE := 0.75
const DAY_LEVEL := 1.35
const NIGHT_LEVEL := 0.36
const MOTIF := preload("res://assets/music/departure_motif.ogg")
const PROMISE := preload("res://assets/music/departure_promise.ogg")
const CODA := preload("res://assets/music/coda_resolution.ogg")
const MIXES := {
	EpicEventBus.Act.CAMBRIDGE: {"Cambridge": 0.60, "Rain": 0.65},
	EpicEventBus.Act.VOYAGE: {"Voyage": 0.45},
	EpicEventBus.Act.PRINCIPE: {"Principe": DAY_LEVEL},
	EpicEventBus.Act.DARKROOM: {"Darkroom": 0.16},
	EpicEventBus.Act.LONDON: {"London": 0.19},
}
const ACCENTS := {
	"act1.hyades": [PROMISE, 1.5, 0.26],
	"voyage.newton": [MOTIF, 0.0, 0.32],
	"voyage.comparison": [MOTIF, 4.0, 0.42],
	"act3.c3": [PROMISE, 6.0, 0.29],
}

var _director: Node
var _beds: Dictionary[String, AudioStreamPlayer] = {}
var _bed_fade: Tween
var _cue_fade: Tween
var _playing_act := false
var _playing_title := false
var _cue: AudioStreamPlayer
var _captions: CanvasLayer
var _voyage_caption: Label
var _caption_hold: Timer


static func attach(act: Node, bus: EpicEventBus, voyage_caption: Label = null,
		owns_captions := false) -> V3Soundscape:
	var parent := act.get_parent()
	var director := parent if parent.scene_file_path == TITLE else null
	var mix := (act.get_tree().root.get_node("Soundscape") if director
		else act.get_node_or_null("Soundscape")) as V3Soundscape
	if mix == null:
		mix = V3Soundscape.new()
		mix.name = "Soundscape"
		act.add_child(mix)
	mix._voyage_caption = voyage_caption
	if not voyage_caption and not owns_captions:
		if not mix._captions:
			mix._captions = CAPTIONS.instantiate()
		if not mix._captions.get_parent():
			mix.add_child(mix._captions)
	elif mix._captions and mix._captions.get_parent():
		mix.remove_child(mix._captions)
	if bus:
		bus.act_entered.connect(mix.play_act)
		if not owns_captions:
			bus.caption_requested.connect(mix._show_beat.unbind(1))
		bus.audio_cue_requested.connect(mix.cue.unbind(1))
	if director:
		act.tree_exiting.connect(mix._leave_act)
	return mix


func _ready() -> void:
	GameSettings.apply_audio()

	_add_ogg_bed("Cambridge", preload("res://assets/music/cambridge_rain.ogg"))
	_add_ogg_bed("Voyage", preload("res://assets/sfx/bed_surf.ogg"))
	_add_ogg_bed("Principe", preload("res://assets/sfx/bed_birds_lead_in.ogg"))
	_add_ogg_bed("PrincipeNight", preload("res://assets/sfx/bed_insects.ogg"))
	_add_ogg_bed("Darkroom", preload("stems/night_rain.ogg"))
	_add_ogg_bed("London", preload("stems/hall.ogg"))
	_add_ogg_bed("Title", preload("stems/dome_wind.ogg"))
	var rain := RainSource.new()
	rain._rng.seed = 19190529
	_beds["Rain"] = _player("BedRain", rain._synth_rain_loop())
	rain.free()
	_cue = _player("Cue", null)

	_caption_hold = Timer.new()
	_caption_hold.one_shot = true
	_caption_hold.wait_time = 5.0
	_caption_hold.timeout.connect(_clear_caption)
	add_child(_caption_hold)
	if get_parent() == get_tree().root:
		get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node.scene_file_path != TITLE:
		return
	_director = node
	node.ready.connect(func() -> void:
		GameSettings.apply_audio()
		GameSettings.refresh_fonts(get_tree())
		var wind := _beds["Title"]
		wind.volume_linear = TITLE_LEVEL
		wind.play()
		_playing_title = true, CONNECT_ONE_SHOT)


func _process(_delta: float) -> void:
	if not _director:
		return
	var at_title: bool = _director.phase == _director.Phase.TITLE
	if at_title and not _playing_title:
		_playing_act = false
		_playing_title = true
		_mix_beds({"Title": TITLE_LEVEL}, CROSSFADE)
	elif not at_title and _playing_title:
		_playing_title = false
		_mix_beds({"Rain": 0.20}, _director.fade_seconds)
	elif _playing_act and _director.current_act < 0:
		# The outgoing act has left the tree and the menu is fading back in.
		_playing_act = false
		_mix_beds({}, CROSSFADE)


func _exit_tree() -> void:
	if _captions and not _captions.get_parent():
		_captions.free()


func play_act(act: EpicEventBus.Act) -> void:
	_playing_act = true
	_mix_beds(MIXES[act], CROSSFADE)


func cue(contact: StringName) -> void:
	if contact == &"announcement":
		_start_cue(CODA, 0.0, 0.52)
		return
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
		_start_cue(accent[0], accent[1], accent[2])
		_cue_fade.tween_interval(2.48)
		_cue_fade.tween_property(_cue, "volume_linear", 0.0, 0.6)
		_cue_fade.tween_callback(_cue.stop)


func _start_cue(stream: AudioStream, offset: float, gain: float) -> void:
	if _cue_fade:
		_cue_fade.kill()
	_cue.stream = stream
	_cue.volume_linear = 0.0
	_cue.play(offset)
	_cue_fade = create_tween()
	_cue_fade.tween_property(_cue, "volume_linear", gain, 0.12)


func _clear_caption() -> void:
	if _voyage_caption:
		_voyage_caption.self_modulate.a = 0.0
	elif _captions and _captions.is_inside_tree():
		_captions.clear_caption()


func _leave_act() -> void:
	_caption_hold.stop()
	_clear_caption()
	_voyage_caption = null
	if _cue.playing and _cue.stream == CODA:
		_cue_fade.kill()
		_cue_fade = create_tween()
		_cue_fade.tween_property(_cue, "volume_linear", 0.0, CROSSFADE)
		_cue_fade.tween_callback(_cue.stop)
	else:
		_cue.stop()
