extends Node

const SaveState := preload("res://v3/director/scripts/save_state.gd")


func _enter_tree() -> void:
	var state := SaveState.new(GameSettings.settings_path())
	var journal := $ExpeditionJournal
	var locale_override := OS.get_environment("EDD_LOCALE")
	journal.set_locale(state.locale if locale_override.is_empty() else L.resolve(locale_override))
	journal.reduced_motion = state.reduced_motion
	journal.update_expedition_data({
		"unlocked_act": state.unlocked_act,
		"deflection_arcsec": state.deflection_arcsec,
	})
