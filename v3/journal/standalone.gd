extends SceneTree


func _initialize() -> void:
	GameSettings.load_settings()
	change_scene_to_file("res://v3/journal/scenes/expedition_journal.tscn")
