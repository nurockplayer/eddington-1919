extends SceneTree

const CHECKER = preload("res://tools/check_release_pack.gd")

func _initialize() -> void:
	for path in ["res://tools/example.gd", "res://tests/example.gd"]:
		var errors := CHECKER.violations(PackedStringArray([path]))
		if not errors.has("Forbidden release path: " + path):
			push_error("Expected forbidden release path: " + path)
			quit(1)
			return
	print("Forbidden release paths: PASS")
	quit()
