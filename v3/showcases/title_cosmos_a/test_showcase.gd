extends SceneTree

const Showcase := preload("title_cosmos_showcase.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var showcase := Showcase.new()
	showcase.capture_mode = true
	root.add_child(showcase)
	await process_frame

	var triangles := 0
	for instance: MeshInstance3D in showcase.armillary.find_children("*", "MeshInstance3D", true, false):
		triangles += instance.mesh.get_faces().size() / 3
	_expect(triangles > 12000 and showcase.rings.size() == 4,
		"four-ring GLB has %d triangles" % triangles)
	var uniforms: Array[String] = []
	for uniform in showcase.lens.shader.get_shader_uniform_list():
		uniforms.append(uniform.name)
	_expect("star_field" in uniforms and "limb_radius" in uniforms and "dive_flash" in uniforms,
		"lensing shader compiles and exposes its optical inputs")

	var titles := ["雲層之後：\n1919", "BEYOND THE\nCLOUDS: 1919", "雲の彼方：\n1919", "云层之后：\n1919"]
	var subtitles := ["一九一九年廣義相對論遠征", "A 1919 General Relativity Expedition",
		"一九一九年、一般相対性理論の遠征", "一九一九年广义相对论远征"]
	for i in titles.size():
		_expect(showcase.title.text == titles[i] and showcase.subtitle.text == subtitles[i],
			"localized title and subtitle for " + Showcase.LOCALES[i])
		var font := showcase.title.get_theme_font("font")
		var missing := ""
		for glyph in "L I II III 1919 1–4 · " + " ".join(Showcase.COPY[i]):
			if not font.has_char(glyph.unicode_at(0)) and not missing.contains(glyph):
				missing += glyph
		_expect(missing.is_empty(), "font covers all showcase copy for " + Showcase.LOCALES[i]
			+ (" (missing " + missing + ")" if not missing.is_empty() else ""))
		_press(showcase, KEY_L)
	_expect(showcase.locale_index == 0, "L wraps after the fourth locale")
	var previous := Transform3D.IDENTITY
	for i in Showcase.PRESETS.size():
		_press(showcase, KEY_1 + i)
		showcase.capture_frame(showcase.preset_index)
		_expect(showcase.preset_index == i and showcase.camera.transform != previous,
			"key %d selects a distinct camera pose" % (i + 1))
		previous = showcase.camera.transform

	var start := showcase.camera.position
	_press(showcase, KEY_ENTER)
	_expect(showcase.state == Showcase.State.DIVING, "Enter starts the dive")
	showcase.advance_dive(Showcase.DIVE_DURATION * 0.5)
	_expect(showcase.camera.position.z < start.z and showcase.camera.position.z > 0.0,
		"dive approaches the armillary before crossing the eclipse")
	showcase.advance_dive(Showcase.DIVE_DURATION * 0.5)
	_expect(showcase.state == Showcase.State.ARRIVED and showcase.camera.position.z < 0.0
		and showcase.fade.color.a == 1.0, "dive passes the eclipse plane and fades into arrival")
	_press(showcase, KEY_ESCAPE)
	_expect(showcase.state == Showcase.State.TITLE and showcase.menu.modulate.a == 1.0,
		"Escape restores the title and its actions")

	showcase.action_buttons[1].pressed.emit()
	showcase.act_buttons[2].grab_focus()
	_press(showcase, KEY_ENTER)
	showcase.advance_dive(Showcase.DIVE_DURATION)
	_expect(showcase.state == Showcase.State.ARRIVED and showcase.act_index == 2
		and showcase.arrival_title.text == Showcase.COPY[showcase.locale_index][8],
		"Enter on the focused Totality button arrives at Totality")

	var frame_count := 4096
	var audio := showcase.overture.generate(frame_count)
	var peak := 0.0
	var stereo := 0.0
	var finite := true
	for frame in audio:
		finite = finite and frame.is_finite()
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
		stereo += absf(frame.x - frame.y)
	_expect(showcase.overture.is_inside_tree() and audio.size() == frame_count
		and finite and peak > 0.001 and peak < 0.95 and stereo > 0.01,
		"procedural overture generates a finite, audible stereo buffer")
	showcase.free()
	print("Showcase checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)


func _press(showcase: Showcase, key: int) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	showcase.get_viewport().push_input(event)
	event.pressed = false
	showcase.get_viewport().push_input(event)


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS ", description)
	else:
		failures += 1
		printerr("FAIL ", description)
