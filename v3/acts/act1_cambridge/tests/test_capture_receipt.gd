extends SceneTree

const CaptureScript := preload("res://v3/acts/act1_cambridge/capture.gd")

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

	var attempt_receipt: String = CaptureScript.receipt_path_for_attempt(attempt_dir)
	_check(attempt_receipt == attempt_dir.path_join("index.md"), "receipt belongs to this attempt")
	file = FileAccess.open(attempt_receipt, FileAccess.WRITE)
	file.store_string("partial failed attempt\n")
	file.close()
	_check(FileAccess.get_file_as_string(old_receipt) == sentinel,
		"a failed attempt leaves the previous receipt intact")
	_remove_tree(test_dir)
	print("Act 1 capture receipt: %s" % ("PASS (2 checks)" if failures == 0 else "%d failures" % failures))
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
