extends VBoxContainer


func _ready() -> void:
	material = theme.get_meta("caption_shadow")
	# Group the actual glyph draws without changing the Control layout or focus paths.
	RenderingServer.canvas_item_set_canvas_group_mode(get_canvas_item(),
		RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT, 12.0, true, 12.0)
	for line: Control in get_children():
		GameSettings.track_font(line, theme.default_font_size)
	_refresh_face()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_face()


func _refresh_face() -> void:
	var face := localized_face(L.resolve(TranslationServer.get_locale()))
	for line: Control in get_children():
		if face:
			line.add_theme_font_override("font", face)
		else:
			line.remove_theme_font_override("font")


static func localized_face(locale: String) -> FontVariation:
	if not Fonts.SERIF_FACES.has(locale):
		return null
	var face := FontVariation.new()
	face.base_font = Fonts.SERIF_FACES[locale]
	face.fallbacks = [Fonts.for_locale(locale)]
	return face
