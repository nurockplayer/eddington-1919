extends Control

signal act_finished(bet_1917: int)

const StoryScript := preload("res://scripts/v2/story_script_zh.gd")

var _dialogue: Node
var _audio: Node
var _lightbox_hotspot: Button

@onready var _stage: V2StageView = $StageView
@onready var _desk: Control = $DeskLightbox
@onready var _story: Node = get_node("/root/Story")


func _ready() -> void:
	_stage.set_depth_layers([
		preload("res://assets/art/depth/cambridge-back.png"),
		preload("res://assets/art/depth/cambridge-back-mid.png"),
		preload("res://assets/art/depth/cambridge-front-mid.png"),
		preload("res://assets/art/depth/cambridge-front.png"),
	])
	_stage.set_window_rain(preload("res://assets/art/depth/cambridge-glass.png"))
	_stage.set_atmosphere(0.45, Color(0.06, 0.05, 0.04, 0.25), Vector2(0.46, 0.45), Color(1.0, 0.78, 0.44), 0.42, 0.06)
	_lightbox_hotspot = _stage.add_hotspot("lightbox", Vector2(0.50, 0.56), "v2.cambridge.hotspot.lightbox", "", true, V2StageView.MIDDLE_DEPTH)
	_stage.add_hotspot("gramophone", Vector2(0.065, 0.62), "v2.cambridge.hotspot.gramophone", "", false, V2StageView.FOREGROUND_DEPTH)
	_stage.add_hotspot("kit", Vector2(0.83, 0.60), "v2.cambridge.hotspot.kit", "", false, V2StageView.FOREGROUND_DEPTH)
	_stage.add_hotspot("empty_desk", Vector2(0.86, 0.72), "v2.cambridge.hotspot.empty_desk", "", false, V2StageView.FOREGROUND_DEPTH)
	_stage.set_hotspots_interactive(false)
	_stage.hotspot_clicked.connect(_on_hotspot)
	_desk.completed.connect(_on_desk_completed)
	_desk.closed_early.connect(_on_desk_closed)
	_desk.deflection_completed.connect(_on_deflection_completed)


func start_act(p_dialogue: Node, p_audio: Node) -> void:
	_dialogue = p_dialogue
	_audio = p_audio
	_audio.set_mood("cambridge")
	_play_study_dialogue(StoryScript.act1_opening())


func _play_study_dialogue(entries: Array) -> void:
	_stage.set_hotspots_interactive(false)
	_dialogue.finished.connect(_show_hotspots, CONNECT_ONE_SHOT)
	_dialogue.play(entries)


func _show_hotspots(_answers: Dictionary) -> void:
	_stage.set_hotspots_interactive(true)
	_lightbox_hotspot.grab_focus()


func _on_hotspot(id: String) -> void:
	match id:
		"lightbox":
			_stage.set_hotspots_interactive(false)
			_dialogue.set_process_unhandled_input(false)
			_desk.open_desk(_audio)
		"gramophone":
			_play_study_dialogue(StoryScript.act1_gramophone(_audio.toggle_gramophone()))
		"kit":
			_play_study_dialogue(StoryScript.act1_kit_hint(_desk.aligned, _desk.speck_found))
		"empty_desk":
			_play_study_dialogue(StoryScript.act1_empty_desk())


func _on_desk_closed() -> void:
	_dialogue.set_process_unhandled_input(true)
	_stage.set_hotspots_interactive(true)
	_lightbox_hotspot.grab_focus()


func _on_desk_completed(_aligned: bool, speck_found: bool) -> void:
	_dialogue.set_process_unhandled_input(true)
	_dialogue.finished.connect(_show_deflection, CONNECT_ONE_SHOT)
	_dialogue.play(StoryScript.act1_climax_clash(speck_found))


func _show_deflection(_answers: Dictionary) -> void:
	_dialogue.set_process_unhandled_input(false)
	_desk.open_deflection()


func _on_deflection_completed() -> void:
	_dialogue.set_process_unhandled_input(true)
	_dialogue.finished.connect(_record_bet, CONNECT_ONE_SHOT)
	_dialogue.play(StoryScript.act1_ledger())


func _record_bet(answers: Dictionary) -> void:
	var bet_idx: int = answers.get("bet_1917", 3)
	_story.bet_1917 = {"pick": bet_idx, "sure": 1}
	act_finished.emit(bet_idx)
