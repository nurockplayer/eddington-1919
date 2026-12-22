extends SceneTree

const SHOWCASE := preload("../act1_hogwarts_showcase.tscn")


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var room := SHOWCASE.instantiate()
	root.add_child(room)
	room.call("_capture_all", OS.get_environment("EDD_CAPTURE_DIR"))
