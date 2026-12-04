extends "res://tests/test_v2_e2e.gd"

const Palette := preload("res://scripts/v2/theme_palette.gd")


func _run() -> void:
	var scratch := "res://.godot/cambridge-vignette-%d.cfg" % OS.get_process_id()
	OS.set_environment("EDD_SETTINGS_PATH", scratch)
	Engine.time_scale = 8.0
	var failures := 0
	for locale in L.LOCALES:
		L.apply(locale)
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
		GameSettings.reduced_motion = false
		GameSettings.text_scale = 1.2
		GameSettings.refresh_fonts(self)
		if not await _vignette(locale):
			failures += 1
		await current_scene._audio.stop_and_drain()
	DirAccess.remove_absolute(scratch)
	print("v2 Cambridge vignette: %d checks, %d failures" % [_checks, failures])
	quit(int(failures != 0))


func _vignette(locale: String) -> bool:
	_stages = current_scene.get_node("StageContainer")
	_curtain = current_scene.get_node("FadeCurtain")
	_dialogue = current_scene.get_node("DialogueBar")
	if not await _arrive("Main scene → Title", "title_screen"):
		return false
	if not await _press(_stages, L.t("v2.title.start_journey")):
		return false
	if not await _arrive("Title → Cambridge", "act1_cambridge") or not await _finish_dialogue("Cambridge opening"):
		return false

	var act := _stages.get_node("Act1Cambridge")
	var hotspot := act.get_node("StageView").find_child("Hotspot_lightbox", true, false) as Button
	var slip := act.find_child("LightboxSlip", true, false) as PanelContainer
	var contour := hotspot.get_node_or_null("EngravingCue") as Control
	if not _check(slip != null and contour != null, locale + " lightbox has engraved cues"):
		return false
	var label := slip.get_child(0) as Label
	var catalog := load("res://locale/%s.po" % locale) as Translation
	if not _check(hotspot.tooltip_text.is_empty() and hotspot.has_focus() and slip.is_visible_in_tree()
		and contour.is_visible_in_tree() and label.get_theme_font("font") == Palette.serif_font()
		and label.text == catalog.get_message("v2.cambridge.hotspot.lightbox")
		and not label.text.begins_with("v2."), locale + " focus shows the translated serif paper slip"):
		return false
	_key(KEY_RIGHT)
	if not _check(not hotspot.has_focus(), "Right moves focus off the lightbox"):
		return false
	await process_frame
	var motion := InputEventMouseMotion.new()
	motion.position = hotspot.get_global_transform_with_canvas() * (hotspot.size * 0.5)
	root.push_input(motion, true)
	if not await _expect("Hover shows the contour and pointer without a slip",
		func(): return contour.is_visible_in_tree() and not slip.is_visible_in_tree()):
		return false

	hotspot.grab_focus()
	var art := act.get_node("StageView").get_child(0) as Control
	var wide := art.get_transform()
	_joy(JOY_BUTTON_A)
	# Sample the approach before a frame at 8× can advance past the composition.
	act._approach.custom_step(0.3)
	if not _check(art.scale.x > 1.0 and art.scale.x < 3.0,
			"Confirm travels through an intermediate room composition"):
		return false
	var desk := act.get_node("DeskLightbox") as Control
	var flip: Button = desk._actions.get_child(0)
	if not await _expect("Desk controls take focus on landing", flip.has_focus):
		return false
	var close := art.get_transform()
	_joy(JOY_BUTTON_B)
	if not await _expect("Back restores wide composition and lightbox focus",
		func(): return hotspot.has_focus() and art.get_transform().is_equal_approx(wide)):
		return false

	GameSettings.reduced_motion = true
	await process_frame
	await process_frame
	var stage = act.get_node("StageView")
	var rest: Vector2 = stage._depth_layers[2].position
	motion.position += Vector2(200, 30)
	root.push_input(motion, true)
	for frame in 4:
		await process_frame
	if not _check(stage._depth_layers[2].position == rest
		and stage._rain_mat.get_shader_parameter("motion_time") == 0.0
		and is_equal_approx(act._lamp.energy, act.LAMP_ENERGY), "Reduced motion fixes parallax, rain and lamp at rest"):
		return false
	_key(KEY_ENTER)
	if not _check(flip.has_focus() and art.get_transform().is_equal_approx(close), "Reduced motion snaps to the same desk"):
		return false
	if not await _press(desk, L.t("v2.cambridge.lightbox.leave")):
		return false
	if not _check(hotspot.has_focus() and art.get_transform().is_equal_approx(wide), "Reduced motion snaps back to the same room"):
		return false

	_key(KEY_ENTER)
	_key(KEY_F)
	for step in 6:
		_key(KEY_E)
	if not await _press(desk, L.t("v2.cambridge.lightbox.report")):
		return false
	if not await _finish_dialogue("Cambridge proposal"):
		return false
	return _check(desk.get_node("DeflectionControls").is_visible_in_tree(), "Reporting the tracing opens deflection")
