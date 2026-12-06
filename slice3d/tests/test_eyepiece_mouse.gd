extends "res://slice3d/tests/test_flow.gd"


func _run() -> void:
	var w := await _spawn("eyepiece mouse")
	if w.ok:
		var edge = _pick_px(w, w.plate.get_node("EdgePick"), "plate edge")
		if edge != null:
			await _click(edge)
			await _wait(0.8)
		var stage = _pick_px(w, w.stage.get_node("Pick"), "stage")
		if stage != null:
			await _click(stage)
		_check(await _until(func() -> bool: return _pose(w) == "Drum", 3.0),
			"mouse seats the plate and reaches the Drum pose")
		var center := root.get_visible_rect().get_center()
		var before: int = w.machine.setting_steps
		await _move(center)
		await _wheel(true)
		await _drag(center, Vector2(0, 24))
		_check(w.machine.setting_steps == before, "wheel and drag away from the drum do not turn it at the Drum pose")

		var eye = _pick_px(w, w.machine.get_node("Eyepiece/Pick"), "eyepiece")
		if eye != null:
			await _click(eye)
		_check(await _until(func() -> bool: return _pose(w) == "Eyepiece", 3.0),
			"mouse reaches the Eyepiece pose")
		before = w.machine.setting_steps
		await _move(center)
		await _wheel(true)
		_check(w.machine.setting_steps == before + 1, "wheel up over the optical field advances one graduation")
		before = w.machine.setting_steps
		await _drag(center, Vector2(0, -24))
		_check(w.machine.setting_steps == before - 1, "upward drag over the optical field retreats one graduation")
	await _drop(w)
	print("eyepiece mouse suite: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)
