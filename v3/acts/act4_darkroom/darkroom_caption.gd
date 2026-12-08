extends Node2D

const BenchCaption := preload("res://slice3d/scripts/caption.gd")
const LEDGER_HINTS := {
	"en": "Return to the ledger.",
	"ja": "台帳に戻る。",
	"zh": "回到登記簿。",
	"ko": "측정 장부로 돌아가세요.",
}

@onready var _line: Label = $"../Stack/Caption"


func set_opacity(opacity: float) -> void:
	_line.modulate.a = opacity


func show_hint(index: int) -> void:
	_line.visible = index >= 0
	if index >= 0:
		var language := TranslationServer.get_locale().get_slice("_", 0)
		_line.text = BenchCaption.HINTS.get(language, BenchCaption.HINTS.en)[index]


func show_ledger_hint() -> void:
	var language := TranslationServer.get_locale().get_slice("_", 0)
	_line.text = LEDGER_HINTS.get(language, LEDGER_HINTS.en)
	_line.show()
