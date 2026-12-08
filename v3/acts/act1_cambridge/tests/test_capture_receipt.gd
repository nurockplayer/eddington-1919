extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var test_dir := OS.get_cache_dir().path_join("act1-capture-receipt-%d" % Time.get_ticks_usec())
	var attempt_dir := test_dir.path_join("attempt")
	DirAccess.make_dir_recursive_absolute(attempt_dir)
	var old_receipt := test_dir.path_join("index.md")
	var sentinel := "previous successful receipt\n"
	var file := FileAccess.open(old_receipt, FileAccess.WRITE)
	file.store_string(sentinel)
	file.close()

	OS.set_environment("EDD_CAPTURE_DIR", attempt_dir)
	OS.set_environment("EDD_CAPTURE_COMMAND", "receipt test capture")
	OS.set_environment("EDD_CAPTURE_GODOT_COMMAND", "godot --headless")
	var output: Array = []
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "v3/acts/act1_cambridge/capture.gd", "--", "receipt-test-commit", "receipt-test",
	])
	var exit_code := OS.execute(OS.get_executable_path(), args, output, true)
	_check(exit_code == 0, "capture entry point exits successfully: %s" % "\n".join(output))
	var receipt_path := attempt_dir.path_join("index.md")
	_check(FileAccess.file_exists(receipt_path), "capture entry point writes its receipt at the attempt path")
	if FileAccess.file_exists(receipt_path):
		var receipt := FileAccess.get_file_as_string(receipt_path)
		_check(receipt.contains("# Act 1 Cambridge dome"), "receipt contains the capture title")
		_check(receipt.contains("Commit: `receipt-test-commit`"), "receipt contains the commit field")
		_check(receipt.contains("Command: `receipt test capture`"), "receipt contains the command field")
		_check(receipt.contains("Godot: `godot --headless`"), "receipt contains the Godot command field")
		_check(receipt.contains("wide-a-moonless-on") and receipt.contains("1920×1080"),
			"receipt contains the captured still row and dimensions")
	_check(FileAccess.get_file_as_string(old_receipt) == sentinel,
		"a failed attempt leaves the previous receipt intact")
	_remove_tree(test_dir)
	print("Act 1 capture receipt: %s" % ("PASS (8 checks)" if failures == 0 else "%d failures" % failures))
	quit(int(failures > 0))


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _remove_tree(path: String) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		return
	directory.list_dir_begin()
	var name := directory.get_next()
	while not name.is_empty():
		if directory.current_is_dir():
			_remove_tree(path.path_join(name))
		else:
			directory.remove(name)
		name = directory.get_next()
	directory.list_dir_end()
	DirAccess.remove_absolute(path)
