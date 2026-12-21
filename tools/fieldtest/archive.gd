extends SceneTree
## This external bootstrap must work without a project file in the working directory.
## Only after checking the shipping pack can we mount the input drivers.


func _initialize() -> void:
	var campaign := "res://v3/campaign/campaign.tscn"
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or ProjectSettings.get_setting("application/run/main_scene") != campaign:
		printerr("FAIL: expected the five-act edition and a driver archive")
		quit(1)
		return
	var archive := ZIPReader.new()
	if archive.open(args[0]) != OK:
		printerr("FAIL: could not open the test drivers")
		quit(1)
		return
	for path in archive.get_files():
		if ResourceLoader.exists("res://" + path):
			printerr("FAIL: test code present in the production archive ", path)
			quit(1)
			return
	archive.close()
	print("Playing production archive ", ProjectSettings.get_setting("application/config/custom_user_dir_name"))
	if not ProjectSettings.load_resource_pack(args[0], false):
		printerr("FAIL: could not mount the test drivers")
		quit(1)
		return
	var story = load("res://v3/campaign/test_campaign.gd")
	if not story or not story.can_instantiate():
		printerr("FAIL: could not start the external playthrough")
		quit(1)
		return
	# Switch outside this call stack so the unmodified test owns the scene tree.
	set_script.call_deferred(story)
	call_deferred("_initialize")
