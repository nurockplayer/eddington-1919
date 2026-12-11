extends Control

signal act_finished(bet_1917: int)

const StoryScript := preload("res://scripts/v2/story_script_zh.gd")
const LAMP_ENERGY := 0.32

var _dialogue: Node
var _audio: Node
var _lightbox_hotspot: Button
var _lamp: PointLight2D
var _approach: Tween
var _dolly := 0.0
var _lamp_time := 0.0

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
	_stage.set_atmosphere(0.28, Color(0.06, 0.05, 0.04, 0.13))
	_add_study_lamp()
	_lightbox_hotspot = _stage.add_hotspot("lightbox", Vector2(0.50, 0.56), "v2.cambridge.hotspot.lightbox", "", true, V2StageView.MIDDLE_DEPTH)
	_stage.engrave_lightbox()
	_stage.add_hotspot("gramophone", Vector2(0.065, 0.62), "v2.cambridge.hotspot.gramophone", "", false, V2StageView.FOREGROUND_DEPTH)
	_stage.add_hotspot("kit", Vector2(0.83, 0.60), "v2.cambridge.hotspot.kit", "", false, V2StageView.FOREGROUND_DEPTH)
	_stage.add_hotspot("empty_desk", Vector2(0.86, 0.72), "v2.cambridge.hotspot.empty_desk", "", false, V2StageView.FOREGROUND_DEPTH)
	_stage.set_hotspots_interactive(false)
	_desk.use_study_backdrop()
	_stage.hotspot_clicked.connect(_on_hotspot)
	_desk.completed.connect(_on_desk_completed)
	_desk.closed_early.connect(_on_desk_closed)
	_desk.deflection_completed.connect(_on_deflection_completed)


func _add_study_lamp() -> void:
	var plate := _stage._depth_layers[2]
	var paper_and_wood := CanvasTexture.new()
	paper_and_wood.diffuse_texture = preload("res://assets/art/depth/cambridge-lamp-receiver.png")
	paper_and_wood.normal_texture = preload("res://assets/art/depth/cambridge-lamp-normal.png")
	var receiver := Sprite2D.new()
	receiver.texture = paper_and_wood
	receiver.centered = false
	receiver.position = Vector2(472, 321)
	receiver.light_mask = 2
	var relief := ShaderMaterial.new()
	relief.shader = preload("res://shaders/v2/cambridge_lamp.gdshader")
	receiver.material = relief
	plate.add_child(receiver)

	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var pool := GradientTexture2D.new()
	pool.gradient = falloff
	pool.width = 436
	pool.height = 244
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(0.46, 0.41)
	pool.fill_to = Vector2(0.98, 0.41)
	_lamp = PointLight2D.new()
	_lamp.texture = pool
	_lamp.position = Vector2(672, 407)
	_lamp.color = Color(1.0, 0.88, 0.69)
	_lamp.energy = LAMP_ENERGY
	_lamp.range_item_cull_mask = 2
	plate.add_child(_lamp)


func _process(delta: float) -> void:
	if GameSettings.reduced_motion:
		_lamp.energy = LAMP_ENERGY
	else:
		_lamp_time += delta
		_lamp.energy = LAMP_ENERGY + 0.014 * sin(_lamp_time * 4.6)


func _set_approach(progress: float) -> void:
	_dolly = progress
	_stage.set_cambridge_dolly(progress)
	_desk.modulate.a = smoothstep(0.72, 1.0, progress)


func _move_study(target: float, arrive: Callable) -> void:
	if _approach:
		_approach.kill()
	if GameSettings.reduced_motion or is_equal_approx(_dolly, target):
		_set_approach(target)
		arrive.call()
		return
	_approach = create_tween().set_trans(Tween.TRANS_SINE)
	_approach.tween_method(_set_approach, _dolly, target, 0.86 * absf(target - _dolly))
	_approach.tween_callback(arrive)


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
			_set_approach(_dolly)
			_desk.open_desk(_audio)
			_move_study(1.0, _desk.focus_controls)
		"gramophone":
			_play_study_dialogue(StoryScript.act1_gramophone(_audio.toggle_gramophone()))
		"kit":
			_play_study_dialogue(StoryScript.act1_kit_hint(_desk.aligned, _desk.speck_found))
		"empty_desk":
			_play_study_dialogue(StoryScript.act1_empty_desk())


func _on_desk_closed() -> void:
	_move_study(0.0, func():
		_dialogue.set_process_unhandled_input(true)
		_show_hotspots({}))


func _on_desk_completed(_aligned: bool, speck_found: bool) -> void:
	if _approach:
		_approach.kill()
	_dialogue.set_process_unhandled_input(true)
	_dialogue.finished.connect(_show_deflection, CONNECT_ONE_SHOT)
	_dialogue.play(StoryScript.act1_climax_clash(speck_found))


func _show_deflection(_answers: Dictionary) -> void:
	_dialogue.set_process_unhandled_input(false)
	_set_approach(1.0)
	_desk.open_deflection()


func _on_deflection_completed() -> void:
	_set_approach(0.0)
	_dialogue.set_process_unhandled_input(true)
	_dialogue.finished.connect(_record_bet, CONNECT_ONE_SHOT)
	_dialogue.play(StoryScript.act1_ledger())


func _record_bet(answers: Dictionary) -> void:
	var bet_idx: int = answers.get("bet_1917", 3)
	_story.bet_1917 = {"pick": bet_idx, "sure": 1}
	act_finished.emit(bet_idx)
