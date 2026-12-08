extends Node2D

const BenchCaption := preload("res://slice3d/scripts/caption.gd")

@onready var _line: Label = $"../Stack/Caption"


func set_opacity(opacity: float) -> void:
	_line.modulate.a = opacity


func show_hint(index: int) -> void:
	_line.visible = index >= 0
	if index >= 0:
		var language := TranslationServer.get_locale().get_slice("_", 0)
		_line.text = BenchCaption.HINTS.get(language, BenchCaption.HINTS.en)[index]
