extends SceneTree

const SaveState := preload("res://v3/director/scripts/save_state.gd")
const OPENING := "Príncipe · 29 May 1919. Rain in the morning."


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "user://act3_final_hold_caption_%d.cfg" % OS.get_process_id()
	var state := SaveState.new(path)
	state.set_locale("en")
	state.unlock_act(2)
	var entry: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	var director := entry.instantiate()
	director.save_path = path
	director.fade_seconds = 0.01
	director.card_seconds = 0.01
	root.add_child(director)
	await director.enter_act(2)
	var act: Node = director.active_scene
	var caption: Label = root.get_node("Soundscape/CinemaCaptions/Caption")
	var shown_at_entry := _opening_is_showing(caption)
	Engine.time_scale = 120.0
	while act._clock < act.c3 + act.C3_DAYLIGHT_RESTORED:
		await process_frame
	Engine.time_scale = 1.0
	var hidden_at_hold := not _opening_is_showing(caption)
	director.free()
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path.get_basename() + "_progress.cfg")
	if not shown_at_entry:
		printerr("FAIL: Act III opening caption was missing on entry")
	if not hidden_at_hold:
		printerr("FAIL: Act III opening caption was still visible at the C3 +30 s final hold")
	var passed := int(shown_at_entry) + int(hidden_at_hold)
	print("Act III final-hold caption: %d/2 passed" % passed)
	quit(int(passed != 2))


func _opening_is_showing(caption: Label) -> bool:
	return caption.is_visible_in_tree() and caption.text == OPENING
