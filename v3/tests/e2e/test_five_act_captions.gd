extends SceneTree

const MANIFEST := preload("res://v3/director/data/acts_manifest.json")
const THEME_PATH := "res://v3/director/scenes/caption_theme.tres"
const CREAM := Color(0.94, 0.84, 0.67)

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	GameSettings.text_scale = GameSettings.TEXT_SCALES.back()
	GameSettings.reduced_motion = true
	root.size = Vector2i(1280, 720)
	var shared := ResourceLoader.load(THEME_PATH, "Theme") as Theme if ResourceLoader.exists(THEME_PATH) else null
	var latin_face: Font = shared.default_font if shared != null else null
	var latin_base: Font = latin_face.base_font if latin_face is FontVariation else latin_face
	_expect(latin_base is FontFile and _has_bundled_faces(latin_face)
		and not latin_base.allow_system_fallback,
		"the shared Latin caption face comes from a bundled font file without system fallback")
	var locales := ["en", "ja", "zh_TW", "ko", "en"]
	for index in [1, 3, 4]:
		var act: Dictionary = MANIFEST.data[index]
		var locale: String = locales[index]
		L.apply(locale)
		var packed: PackedScene = load(act.scene)
		var scene := packed.instantiate()
		root.add_child(scene)
		await process_frame
		await process_frame

		var captions := scene.find_children("Caption", "Label", true, false)
		captions.append_array(scene.find_children("*Action", "Button", true, false))
		_expect(captions.size() == (2 if index in [1, 4] else 1),
			"%s has all in-scene captions and prompts" % act.id)
		for caption: Control in captions:
			var name_ := "%s/%s" % [act.id, caption.name]
			var stack := caption.get_parent() as Control
			_expect(shared != null and stack != null and stack.theme == shared,
				"%s inherits the shared theme resource" % name_)
			_expect(shared != null and stack != null and shared.has_meta("caption_shadow")
				and stack.material == shared.get_meta("caption_shadow"),
				"%s uses the theme's shadow material" % name_)
			_expect(not caption.text.is_empty() and caption.is_visible_in_tree(),
				"%s is present at scene entry" % name_)
			_expect(caption.get_theme_color("font_color") == CREAM
				and caption.get_theme_font_size("font_size") == GameSettings.fs(26),
				"%s uses cream text at maximum scale" % name_)
			var font := caption.get_theme_font("font")
			_expect(font == shared.default_font if shared != null and locale == "en"
				else font is FontVariation and font.base_font == Fonts.SERIF_FACES.get(locale),
				"%s uses its locale's caption face" % name_)
			var frame := caption.get_viewport_rect().size
			var rect := caption.get_global_rect()
			_expect(absf(rect.get_center().x - frame.x * 0.5) <= 1.0
				and rect.position.x >= frame.x * 0.1 - 1.0
				and rect.end.y <= frame.y - 18.0 and rect.position.y > frame.y * 0.7,
				"%s fits inside the bottom-centre margins (%s in %s)" % [name_, rect, frame])
			if caption is Button:
				_expect(caption.get_theme_stylebox("normal") is StyleBoxEmpty
					and caption.get_theme_stylebox("hover") is StyleBoxEmpty,
					"%s has no button box" % name_)
		scene.free()

	for locale in ["en", "ja", "zh_TW", "ko"]:
		for index in [1, 3, 4]:
			await _check_caption_glyphs(index, locale)

	print("Five-act captions: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_caption_glyphs(index: int, locale: String) -> void:
	L.apply(locale)
	var act: Dictionary = MANIFEST.data[index]
	var packed: PackedScene = load(act.scene)
	var scene := packed.instantiate()
	if index == 4:
		scene.deflection_arcsec = 1.75
	root.add_child(scene)
	await process_frame
	await process_frame
	var caption: Label = scene.find_children("Caption", "Label", true, false)[0]
	var context := "%s/%s" % [locale, act.id]
	_check_line(caption, context)
	match index:
		1:
			var action: Button = scene.get_node("HUD/Controls/ChartAction")
			_check_line(action, context)
			action.pressed.emit()
			_check_line(caption, context)
			_check_line(action, context)
			action.pressed.emit()
			_check_line(caption, context)
		3:
			var hint: Node = scene.get_node("BenchMount/Bench/Caption/Hint")
			for state in preload("res://slice3d/scripts/caption.gd").HINTS.en.size():
				hint.show_hint(state)
				_check_line(caption, context)
		4:
			var action: Button = scene.get_node("HUD/BoardAction")
			_check_line(action, context)
			action.pressed.emit()
			_expect(caption.text.contains("″"), context + " shows the deflection result")
			_check_line(caption, context)
	scene.free()


func _check_line(line: Control, context: String) -> void:
	var font := line.get_theme_font("font")
	var missing := {}
	for character in line.text:
		if character == "\n":
			continue
		var codepoint: int = character.unicode_at(0)
		if not font.has_char(codepoint):
			missing["U+%04X %s" % [codepoint, character]] = true
	_expect(_has_bundled_faces(font) and not line.text.is_empty() and missing.is_empty(),
		"%s/%s lacks %s in %s" % [context, line.name, missing.keys(), line.text])


func _has_bundled_faces(font: Font) -> bool:
	if font is FontVariation:
		return _has_bundled_faces(font.base_font) and font.fallbacks.all(_has_bundled_faces)
	return font is FontFile and font.resource_path.begins_with("res://") \
		and FileAccess.file_exists(font.resource_path + ".import") and font.fallbacks.all(_has_bundled_faces)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + description)
