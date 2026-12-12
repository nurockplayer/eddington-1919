extends "../capture.gd"


func _initialize() -> void:
	var passed := 0
	passed += int(_check(_brightens(true, true), "Slowly brightening scene with a caption through C2 +4 s passes"))
	passed += int(_check(not _brightens(false, true), "Flat scene with a caption through C2 +4 s fails"))
	passed += int(_check(_brightens(true, false), "Brightening scene without a caption passes"))
	print("Act III C2 luma: %d/3 passed" % passed)
	quit(int(passed != 3))


func _brightens(rising: bool, caption: bool) -> bool:
	var picture := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	var previous := -INF
	for second in range(10):
		picture.fill(Color8(48, 48, 48))
		# One RGB level per second across a quarter of the scene.
		var level := 48 + second if rising else 48
		picture.fill_rect(Rect2i(0, 0, SIZE.x / 4, SIZE.y), Color8(level, level, level))
		if caption and second < 5:
			picture.fill_rect(Rect2i(864, 984, 192, 32), Color.WHITE)
		var luma := _frame_luma(picture)
		if luma <= previous:
			return false
		previous = luma
	return true


func _check(condition: bool, message: String) -> bool:
	if not condition:
		printerr("FAIL: " + message)
	return condition
