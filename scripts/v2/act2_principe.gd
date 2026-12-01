extends Control

signal act_finished(sim, kit_page: int)

const EclipseStation := preload("res://scenes/v2/desk_eclipse_station.tscn")
const ScriptZH := preload("res://scripts/v2/story_script_zh.gd")
const Settings := preload("res://scripts/settings.gd")

@onready var _camp: V2StageView = $Camp
var _sim
var _dialogue: Node
var _audio: Node
var _coelostat: Button
var _station: Control
var _from_cambridge := false


func _ready() -> void:
	_camp.set_stage_texture("res://assets/art/stages/principe_camp.jpg")
	_camp.set_atmosphere(0.32, Color(0.18, 0.20, 0.22, 0.14))
	_coelostat = _camp.add_hotspot("coelostat", Vector2(0.45, 0.56), "v2.principe.hotspot.coelostat", "", true)
	_camp.add_hotspot("eddington", Vector2(0.72, 0.52), "v2.principe.hotspot.eddington")
	_camp.set_hotspots_interactive(false)
	_camp.hotspot_clicked.connect(_on_hotspot)


func start_act(p_sim, p_dialogue: Node, p_audio: Node, from_cambridge: bool) -> void:
	_sim = p_sim
	_dialogue = p_dialogue
	_audio = p_audio
	_from_cambridge = from_cambridge
	_audio.set_mood("principe_prep")
	_dialogue.play(ScriptZH.act2_arrival(from_cambridge))
	await _dialogue.finished
	_camp.set_hotspots_interactive(true)
	_coelostat.grab_focus()


func _on_hotspot(id: String) -> void:
	_camp.set_hotspots_interactive(false)
	if id == "eddington":
		_dialogue.play([{"s": ScriptZH.E, "t": "v2.story.principe.arrival.shutter_advice"}])
		await _dialogue.finished
		_camp.set_hotspots_interactive(true)
		_coelostat.grab_focus()
		return

	_station = EclipseStation.instantiate()
	_station.totality_finished.connect(_on_totality_finished)
	if not Settings.reduced_motion:
		_station.modulate.a = 0.0
	add_child(_station)
	if not Settings.reduced_motion:
		create_tween().tween_property(_station, "modulate:a", 1.0, 0.40)
	_station.start_station(_sim, _audio, false)


func _on_totality_finished(sim) -> void:
	var holder_changed: bool = _station.has_changed_holder()
	_station.hide()
	_station.queue_free()
	var good := 0
	var spoiled := 0
	for plate: Dictionary in sim.plates:
		good += int(plate.quality == "good")
		spoiled += int(plate.sunlit)
	_dialogue.play(ScriptZH.act2_post_totality(sim.plates.size(), good, spoiled, _from_cambridge, holder_changed))
	var answers: Dictionary = await _dialogue.finished
	act_finished.emit(sim, answers.kit_page)
