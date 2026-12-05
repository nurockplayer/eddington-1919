extends Node


func _enter_tree() -> void:
	GameSettings.load_settings()
