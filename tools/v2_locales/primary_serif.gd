extends SceneTree


func _initialize() -> void:
	var path := OS.get_cmdline_user_args()[0]
	var required: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var failures := 0
	for locale in L.LOCALES:
		L.apply(locale)
		var serif := V2Palette.serif_font() as FontVariation
		var supported := {}
		for character in serif.base_font.get_supported_chars():
			supported[character] = true
		var missing := ""
		for character in String(required[locale]):
			if not supported.has(character):
				missing += character
		print("primary serif %s: %d missing%s" % [locale, missing.length(),
			" (%s)" % missing if not missing.is_empty() else ""])
		failures += missing.length()
	quit(int(failures != 0))
