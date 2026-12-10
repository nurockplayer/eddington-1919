extends SceneTree
## Keep both capture entry points pinned to the v2 game root.

const V2_ROOT := "res://scenes/v2/game_root.tscn"
const CAPTURE_TOOLS := ["res://tools/v2_locales/capture.gd", "res://tools/telegram_810/capture.gd"]


func _initialize() -> void:
	var packed := load(V2_ROOT) as PackedScene
	var game := packed.instantiate()
	var failures := 0
	for path in CAPTURE_TOOLS:
		var source := FileAccess.get_file_as_string(path)
		if not source.contains(V2_ROOT):
			printerr("%s does not load pinned v2 root %s" % [path, V2_ROOT])
			failures += 1
	if game.get_node_or_null("StageContainer") == null:
		printerr("v2 root lacks StageContainer")
		failures += 1
	if game.get_node_or_null("DialogueBar") == null:
		printerr("v2 root lacks DialogueBar")
		failures += 1
	if not game.has_method("_show_darkroom") or game.get_node_or_null("AudioDirector") == null:
		printerr("v2 root lacks telegram capture methods or audio")
		failures += 1
	game.free()
	print("v2 capture boot test: %d failures" % failures)
	quit(1 if failures else 0)
