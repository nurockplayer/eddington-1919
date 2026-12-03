extends RefCounted

const P := preload("res://scripts/v2/theme_palette.gd")


static func make() -> Theme:
	var theme := Theme.new()
	var focus := P.panel_box(Color.TRANSPARENT, P.BRASS_DARK, 3, 0, 0, 3, 0)
	focus.draw_center = false
	focus.set_expand_margin_all(3)
	var pressed := P.panel_box(P.PAPER_DARK, P.BRASS_DARK, 2, 12, 5, 3, 0)
	for widget in [&"OptionButton", &"CheckBox"]:
		var normal := P.panel_box(P.PAPER_CARD, P.INK_MUTED, 1, 12, 5, 3, 0)
		if widget == &"CheckBox":
			normal.draw_center = false
			normal.set_border_width_all(0)
		theme.set_stylebox(&"normal", widget, normal)
		theme.set_stylebox(&"hover", widget, P.panel_box(P.PAPER_SOFT, P.BRASS_DARK, 1, 12, 5, 3, 0))
		theme.set_stylebox(&"pressed", widget, pressed)
		theme.set_stylebox(&"hover_pressed", widget, P.panel_box(P.BRASS_BRIGHT, P.BRASS_DARK, 2, 12, 5, 3, 0))
		theme.set_stylebox(&"disabled", widget, P.panel_box(P.PAPER_DARK, P.INK_MUTED, 1, 12, 5, 3, 0))
		theme.set_stylebox(&"focus", widget, focus)
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			theme.set_color(state, widget, P.INK)
		theme.set_color(&"font_disabled_color", widget, P.INK_MUTED)

	theme.set_stylebox(&"slider", &"HSlider", P.panel_box(P.PAPER_DARK, P.INK_MUTED, 1, 0, 4, 2, 0))
	theme.set_stylebox(&"grabber_area", &"HSlider", P.panel_box(P.BRASS_DARK, P.BRASS_DARK, 0, 0, 4, 2, 0))
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", P.panel_box(P.BRASS, P.BRASS_DARK, 1, 0, 4, 2, 0))
	theme.set_stylebox(&"focus", &"HSlider", focus)
	theme.set_icon(&"grabber", &"HSlider", _seal(P.BRASS, P.INK))
	theme.set_icon(&"grabber_highlight", &"HSlider", _seal(P.BRASS_BRIGHT, P.INK))
	theme.set_icon(&"grabber_disabled", &"HSlider", _seal(P.PAPER_DARK, P.INK_MUTED))
	theme.set_type_variation(&"SettingsSliderDragging", &"HSlider")
	var held := _seal(P.BRASS_DARK, P.INK)
	theme.set_icon(&"grabber", &"SettingsSliderDragging", held)
	theme.set_icon(&"grabber_highlight", &"SettingsSliderDragging", held)

	var checked := _check(P.BRASS_BRIGHT, P.INK, true)
	var unchecked := _check(P.PAPER, P.BRASS_DARK, false)
	var checked_disabled := _check(P.PAPER_DARK, P.INK_MUTED, true)
	var unchecked_disabled := _check(P.PAPER_DARK, P.INK_MUTED, false)
	for widget in [&"CheckBox", &"PopupMenu"]:
		theme.set_constant(&"h_separation", widget, 9)
		for prefix in ["", "radio_"] if widget == &"PopupMenu" else [""]:
			theme.set_icon(prefix + "checked", widget, checked)
			theme.set_icon(prefix + "unchecked", widget, unchecked)
			theme.set_icon(prefix + "checked_disabled", widget, checked_disabled)
			theme.set_icon(prefix + "unchecked_disabled", widget, unchecked_disabled)

	theme.set_icon(&"arrow", &"OptionButton", _icon(12, 12,
		'<path d="m2 4 4 4 4-4" fill="none" stroke="#ffffff" stroke-width="2"/>'))
	theme.set_constant(&"modulate_arrow", &"OptionButton", 1)
	theme.set_constant(&"arrow_margin", &"OptionButton", 10)
	theme.set_stylebox(&"panel", &"PopupMenu", P.panel_box(P.PAPER, P.BRASS_DARK, 2, 9, 7, 3, 4))
	theme.set_stylebox(&"hover", &"PopupMenu", P.panel_box(P.BRASS_DARK, P.INK, 1, 0, 0, 2, 0))
	theme.set_color(&"font_color", &"PopupMenu", P.INK)
	theme.set_color(&"font_hover_color", &"PopupMenu", P.PAPER)
	theme.set_color(&"font_disabled_color", &"PopupMenu", P.INK_MUTED)
	theme.set_constant(&"v_separation", &"PopupMenu", 8)
	update_text(theme)
	return theme


static func update_text(theme: Theme) -> void:
	for widget in [&"OptionButton", &"PopupMenu"]:
		theme.set_font(&"font", widget, P.sans_font())
		theme.set_font_size(&"font_size", widget, GameSettings.fs(18))


static func wire_slider(slider: HSlider) -> void:
	slider.focus_entered.connect(slider.queue_redraw)
	slider.focus_exited.connect(slider.queue_redraw)
	slider.draw.connect(func():
		if slider.has_focus():
			slider.draw_style_box(slider.get_theme_stylebox(&"focus"), Rect2(Vector2.ZERO, slider.size)))
	slider.drag_started.connect(func(): slider.theme_type_variation = &"SettingsSliderDragging")
	slider.drag_ended.connect(func(_changed: bool): slider.theme_type_variation = &"")


static func _seal(fill: Color, edge: Color) -> DPITexture:
	return _icon(18, 22, '<rect x="1" y="1" width="16" height="20" rx="3" fill="#%s" stroke="#%s" stroke-width="2"/><path d="M7 6v10m4-10v10" stroke="#%s"/>' %
		[fill.to_html(false), edge.to_html(false), edge.to_html(false)])


static func _check(fill: Color, edge: Color, checked: bool) -> DPITexture:
	var box := '<rect x="1" y="1" width="18" height="18" rx="2" fill="#%s" stroke="#%s" stroke-width="2"/>' % [fill.to_html(false), edge.to_html(false)]
	if checked:
		box += '<path d="m4 10 4 4 8-8" fill="none" stroke="#%s" stroke-width="2.5"/>' % edge.to_html(false)
	return _icon(20, 20, box)


static func _icon(width: int, height: int, shapes: String) -> DPITexture:
	return DPITexture.create_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">%s</svg>' %
		[width, height, shapes])
