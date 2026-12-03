class_name V2LocaleMatrix
extends "res://tests/test_v2_e2e.gd"
## Run with --main-loop so the engine boots the main scene and reads saved language.

var _failures := 0
var _ja_choice_seen := false
var _seen := {}
var _glyphs := {}
var _raw_id := RegEx.create_from_string(r"\bv2\.[A-Za-z_][\w-]*(?:\.[\w-]+)*")
var _bold := RegEx.create_from_string(r"(?s)\[b\](.*?)\[/b\]")


func _run() -> void:
	Engine.time_scale = 8.0
	var args := OS.get_cmdline_user_args()
	var locale := args[1]
	var game = current_scene
	if args[0] == "voyage-overflow":
		if _check(await _reach_voyage(), "Reach Voyage from Title"):
			if await _press(_stages, L.t("v2.voyage.continue")):
				await _expect("Voyage crossing page settles", func(): return not game._stage._turning)
				await _check_voyage_diagram(game._stage, true)
	elif args[0] == "select":
		if _check(await _press(game._stage, L.t("v2.menu.settings")), "Open title language selector"):
			var language: OptionButton = game._language_option
			language.get_popup().index_pressed.emit(L.LOCALES.find(locale))
			_check(L.current() == locale, "Title language selector applies " + locale)
	else:
		if _check(L.current() == locale and GameSettings.language == locale, "Relaunch restores " + locale):
			var catalog := load("res://locale/%s.po" % locale) as Translation
			_check_catalog(catalog)
			var usable := args[0] == "usable"
			_check(await _play_route(catalog, usable, 2 if usable else 1), "Title → London " + args[0])
			_failures += _london_failures
			if locale == "ja":
				_check(_ja_choice_seen, "The Japanese dialogue and choice checkpoint was reached")
	await game._audio.stop_and_drain()
	print("v2 locale %s %s: %d checks, %d failures" % [locale, args[0], _checks, _failures])
	quit(int(_failures != 0))


func _check_catalog(catalog: Translation) -> void:
	var source := load("res://locale/zh_TW.po") as Translation
	var problems: Array[String] = []
	for id in source.get_message_list():
		if not id.begins_with("v2."):
			continue
		if id == "v2.telegram.reason.measured_readout":
			for count in [1, 2]:
				var form := String(catalog.get_plural_message(id, id, count))
				if form.is_empty() or form == id or L.tn(id, count) != form:
					problems.append("%s (%d)" % [id, count])
		else:
			var direct := String(catalog.get_message(id))
			if direct.is_empty() or direct == id or L.t(id) != direct:
				problems.append(id)
	_check(problems.is_empty(), "Active translations match the direct %s catalog: %s" % [catalog.locale, problems])


func _observe(state := "") -> void:
	var game = current_scene
	for control: Control in game.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree():
			continue
		if control is RichTextLabel:
			# The v2 rich text uses the normal face for italics and a separate bold face.
			var normal := _bold.sub(control.text, "", true)
			if normal == control.text:
				_text(control.get_parsed_text(), control.get_theme_font("normal_font"), control)
			else:
				for span in _bold.search_all(control.text):
					_text(_dialogue._strip_bbcode(span.get_string(1)), control.get_theme_font("bold_font"), control)
				_text(_dialogue._strip_bbcode(normal), control.get_theme_font("normal_font"), control)
		elif control is Label or control is Button:
			_text(control.text, control.get_theme_font("font"), control, control == game._language_option)
			if control is OptionButton:
				for i in control.item_count:
					_text(control.get_item_text(i), control.get_popup().get_theme_font("font"), control,
						control == game._language_option)
		if not control.tooltip_text.is_empty():
			_text(control.tooltip_text, control.get_theme_font("font", "TooltipLabel"), control)
	match state:
		"title":
			if L.current() == "en":
				_check(game._stage.heading.text == "Beyond the Clouds", "Literal English title")
		"dialogue-choice":
			if L.current() == "ja":
				_ja_choice_seen = true
				_check(_dialogue._body_lbl.get_parsed_text() == "はい、どうぞ。配給の砂糖はスプーン半分しか残っていなくて、全部そっちに入れたの。熱いうちに飲んで。"
					and _dialogue._choice_buttons[0].text == "1.  「じゃあ、甘さが長く残るように、ゆっくり飲もう。」", "Literal Japanese dialogue and choice")
		"lightbox":
			var desk: Control = game._stage._desk
			_text("14N", desk._font, desk)
		"voyage-deflection":
			await _check_voyage_diagram(game._stage)
		"station":
			var station: Control = game._stage._station
			_text("0123456789+-", station._engraving_font, station)
			if L.current() == "en":
				_check(station._lever.text == "Close shutter [Space]", "Literal English shutter input")
			if L.current() == "ko":
				var catalog := load("res://locale/ko.po") as Translation
				var readout := String(catalog.get_message("v2.station.exposure.readout"))
				var risk := String(catalog.get_message("v2.station.exposure.risk"))
				var hangul := RegEx.create_from_string("[가-힣]")
				_check(hangul.search(readout) != null and hangul.search(risk) != null
					and station._exposure_note.text == (readout % [9.0, risk]), "Korean long exposure readout matches the catalog")
		"measurement":
			var darkroom: Control = game._stage
			var captions: Dictionary = darkroom._chart_captions(darkroom._sim.included_usable())
			for caption in captions.references + captions.ticks + captions.rows + [captions.combined]:
				_text(caption, V2Palette.sans_font(), darkroom._chart)
		"notes":
			if L.current() == "zh_TW":
				_check(game._notes._body_rich.get_parsed_text().contains("英國皇家天文學會與皇家學會派出兩支觀測隊。"),
					"Literal Traditional Chinese expedition Notes body")


func _check_voyage_diagram(voyage: Control, overflow := false) -> void:
	var diagram = voyage.find_child("DeflectionPlate", true, false)
	if not _check(diagram != null, "Crossing page has a deflection plate"):
		return
	var catalog := load("res://locale/%s.po" % L.current()) as Translation
	for i in diagram.buttons.size():
		var button: Button = diagram.buttons[i]
		var caption := String(catalog.get_message(diagram.MODES[i]))
		_check(not caption.is_empty() and button.text == caption, "Localized diagram mode " + caption)
	if overflow:
		diagram.buttons[0].get_parent().add_theme_constant_override("separation", 280)

	var original_size := root.size
	var original_scale := GameSettings.text_scale
	var card: Control = voyage._card
	var fit: Control = card.get_child(0)
	var text_column: Control = card.get_node("PageCopy")
	for layout in [[Vector2i(1280, 720), 1.0], [Vector2i(1280, 720), 1.2], [Vector2i(1920, 1080), 1.2]]:
		root.size = layout[0]
		GameSettings.text_scale = layout[1]
		GameSettings.refresh_fonts(self)
		await process_frame
		await process_frame
		var slot := Rect2(card.global_position, card.size * Vector2(fit.anchor_right, 1.0))
		var bounds: Rect2 = diagram.get_global_rect()
		var clear := slot.grow(0.5).encloses(bounds) and not bounds.intersects(text_column.get_global_rect())
		for control: Control in diagram.find_children("*", "Control", true, false):
			clear = clear and bounds.grow(0.5).encloses(control.get_global_rect())
			var slack := control.size - control.get_combined_minimum_size()
			clear = clear and minf(slack.x, slack.y) >= -0.5
		_check(root.size == layout[0] and clear, "Unclipped Voyage plate at %s %s %.1f×" % [L.current(), layout[0], layout[1]])
	root.size = original_size
	GameSettings.text_scale = original_scale
	GameSettings.refresh_fonts(self)
	await process_frame
	await process_frame
	if overflow:
		return

	var previous_motion := GameSettings.reduced_motion
	GameSettings.reduced_motion = true
	var angles := PackedFloat64Array()
	angles.resize(3)
	for mode in [1, 2, 0]:
		await _press(diagram, diagram.buttons[mode].text)
		var ray: PackedVector2Array = diagram.ray_points()
		angles[mode] = (ray[1] - ray[0]).angle_to(ray[-1] - ray[-2])
		_check(diagram.buttons[mode].button_pressed, "Mouse selects Voyage mode %d" % mode)
	_check(is_zero_approx(angles[0]) and angles[1] > 0.0 and is_equal_approx(angles[2] / angles[1], 2.0),
		"Drawn ray deflection switches immediately under reduced motion (%.4f°, %.4f°, %.4f°)" %
		[rad_to_deg(angles[0]), rad_to_deg(angles[1]), rad_to_deg(angles[2])])
	for gamepad in [false, true]:
		voyage._next.grab_focus()
		if gamepad:
			await _voyage_pad(JOY_BUTTON_DPAD_UP)
		else:
			_key(KEY_UP)
		for mode in range(3):
			var device := "Gamepad" if gamepad else "Keyboard"
			if not diagram.buttons[mode].has_focus():
				_check(false, "%s reaches Voyage mode %d" % [device, mode])
				break
			if gamepad:
				await _voyage_pad(JOY_BUTTON_A)
			else:
				_key(KEY_ENTER)
			if not _check(voyage._card == card, "%s selection stays on the crossing page" % device):
				GameSettings.reduced_motion = previous_motion
				return
			_check(diagram.buttons[mode].button_pressed and diagram.buttons[mode].has_focus(),
				"%s selects Voyage mode %d" % [device, mode])
			if mode < 2:
				if gamepad:
					await _voyage_pad(JOY_BUTTON_DPAD_RIGHT)
				else:
					_key(KEY_RIGHT)
	GameSettings.reduced_motion = previous_motion


func _voyage_pad(button: JoyButton) -> void:
	# Directional GUI navigation reads just-pressed actions from Input.
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		await process_frame


func _text(value: String, font: Font, control: Control, autonym := false) -> void:
	if value.is_empty():
		return
	var key := [value, font.get_instance_id(), autonym]
	if _seen.has(key):
		return
	_seen[key] = true
	var location := "%s %s %s" % [L.current(), current_scene._stage.scene_file_path.get_file(), control.name]
	var raw := _raw_id.search(value)
	if raw:
		_check(false, "%s displays raw ID %s" % [location, raw.get_string()])
	var reject_cjk := L.current() == "en" and not (autonym and value in L.NAMES.values())
	if not _glyphs.has(font):
		_glyphs[font] = _bundled_chars(font)
	var chars: Dictionary = _glyphs[font]
	for glyph in value:
		var codepoint: int = glyph.unicode_at(0)
		if reject_cjk and _is_cjk(codepoint):
			_check(false, "%s displays CJK: %s (U+%04X) in %s" % [location, glyph, codepoint, value])
			reject_cjk = false
		if codepoint > 32 and not chars.has(glyph):
			_check(false, "%s lacks bundled glyph %s (U+%04X) in %s" % [location, glyph, codepoint, value])
			chars[glyph] = true # Report a missing glyph once for this face.


func _is_cjk(codepoint: int) -> bool:
	# CJK letters, punctuation and width forms. Shared marks such as U+00B7
	# and the dialogue log's ideographic space can also be used in English.
	return codepoint != 0x3000 and (
		(codepoint >= 0x2E80 and codepoint <= 0x9FFF)
		or (codepoint >= 0x1100 and codepoint <= 0x11FF)
		or (codepoint >= 0xA960 and codepoint <= 0xA97F)
		or (codepoint >= 0xAC00 and codepoint <= 0xD7FF)
		or (codepoint >= 0xF900 and codepoint <= 0xFAFF)
		or (codepoint >= 0xFF00 and codepoint <= 0xFFEF)
		or (codepoint >= 0x1B000 and codepoint <= 0x1B16F)
		or (codepoint >= 0x20000 and codepoint <= 0x323AF)
	)


func _bundled_chars(font: Font) -> Dictionary:
	var chars := {}
	if font is FontFile:
		for glyph in font.get_supported_chars():
			chars[glyph] = true
	elif font is FontVariation:
		chars.merge(_bundled_chars(font.base_font))
	for fallback in font.fallbacks:
		chars.merge(_bundled_chars(fallback))
	return chars


func _check(ok: bool, message: String) -> bool:
	if not ok:
		_failures += 1
	return super._check(ok, message)
