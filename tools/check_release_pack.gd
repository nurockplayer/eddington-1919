extends SceneTree
## Read the PCK directory directly so only packaged paths are inventoried.

const MEDIA := [
	"bmp", "dds", "exr", "hdr", "icns", "ico", "jpeg", "jpg", "ktx", "ktx2",
	"png", "svg", "svgz", "tga", "webp", "gif", "avif", "psd",
	"flac", "mp3", "ogg", "wav", "opus", "aif", "aiff", "m4a",
	"fnt", "font", "otf", "ttc", "ttf", "woff", "woff2", "pfb", "pfm",
]
const IMPORTED_MEDIA := ["ctex", "ctexarray", "ctex3d", "fontdata", "mp3str", "oggvorbisstr", "sample"]
const REPLACEMENTS := [
	"assets/art/portraits/kit_engraving.jpg",
	"assets/art/depth/cambridge-front.png",
	"assets/art/plates/sobral_square.jpg",
]

static func read_paths(path: String) -> PackedStringArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 32 or file.get_32() != 0x43504447:
		push_error("Invalid PCK header: " + path)
		return []
	var version := file.get_32()
	var major := file.get_32()
	var minor := file.get_32()
	var patch := file.get_32()
	print("PCK format version %d (Godot %d.%d.%d)" % [version, major, minor, patch])
	if version != 2 and version != 3 and version != 4:
		push_error("Unsupported PCK format version: %d (expected 2, 3 or installed writer's 4)" % version)
		return []
	var pack_flags := file.get_32()
	file.get_64()  # Files-base offset; payloads are not needed for a directory listing.
	if pack_flags & 1:
		push_error("Encrypted PCK directory cannot be inspected")
		return []
	if pack_flags & ~2:
		push_error("Unsupported PCK flags: %d" % pack_flags)
		return []
	var directory_offset := 96  # V2: 32-byte header plus 16 reserved u32s.
	if version >= 3:
		if file.get_length() < 104:
			push_error("Truncated PCK v3/v4 header")
			return []
		directory_offset = file.get_64()  # V3/V4 skip reserved words and payloads.
	if directory_offset < (104 if version >= 3 else 96) or directory_offset > file.get_length() - 4:
		push_error("Invalid PCK directory offset")
		return []
	file.seek(directory_offset)
	var count := file.get_32()
	var paths := PackedStringArray()
	for _index in count:
		if file.get_position() + 4 > file.get_length():
			push_error("Truncated PCK path length")
			return []
		var path_length := file.get_32()
		var padded_length := (path_length + 3) & ~3
		if path_length == 0 or file.get_position() + padded_length + 36 > file.get_length():
			push_error("Truncated PCK directory entry")
			return []
		var bytes := file.get_buffer(padded_length)
		var terminator := bytes.find(0)
		if terminator >= 0:
			bytes = bytes.slice(0, terminator)
		var entry := bytes.get_string_from_utf8().trim_prefix("res://")
		paths.append(("res://" + entry).simplify_path())
		file.get_64()  # File offset.
		file.get_64()  # File size.
		file.get_buffer(16)  # MD5.
		file.get_32()  # File flags.
	return paths


static func violations(paths: PackedStringArray) -> PackedStringArray:
	var errors := PackedStringArray()
	for path in paths:
		if path.match("res://v3/campaign/solve_*.gd*") or path.match("res://v3/campaign/test_*.gd*") or path.match("res://v3/expedition/test_*.gd*") or path.match("res://v3/cloudbreak/test_*.gd*"):
			errors.append("Forbidden release path: " + path)
		if path.begins_with("res://assets/licensed/") or path.begins_with("res://tests/") or path.begins_with("res://tools/"):
			errors.append("Forbidden release path: " + path)
	for required in [
		"res://v3/astronomy/data/hyades_1919.json",
		"res://v3/acts/act2_voyage/field_1919.json",
		"res://THIRD_PARTY_NOTICES.md",
		"res://assets/fonts/OFL.txt",
		"res://assets/fonts/LXGWWenKaiTC-OFL.txt",
		"res://assets/fonts/NotoSerifTC-Variable-OFL.txt",
		"res://addons/SunshineClouds2/LICENSE",
		"res://slice3d/assets/ledger/IMFellEnglish-OFL.txt",
		"res://slice3d/assets/ledger/PinyonScript-OFL.txt",
	]:
		if not paths.has(required):
			errors.append("Release PCK lacks " + required)
	for locale in ["en", "ja", "ko"]:
		if not _has_translation(paths, locale):
			errors.append("Release PCK lacks locale/" + locale + ".po")
	return errors


## A .po file packs as its source path or through an import/remap, so match either.
static func _has_translation(paths: PackedStringArray, locale: String) -> bool:
	for path in paths:
		if path.contains("locale/" + locale + ".po") or path.contains("imported/" + locale + ".po"):
			return true
	return false


static func _import_paths(metadata: String) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(metadata) != OK:
		return {}
	var paths := {}
	for key in config.get_section_keys("remap"):
		if key == "path" or key.begins_with("path."):
			paths[key] = config.get_value("remap", key)
	return paths


static func _asset_violations(paths: PackedStringArray, pack: String, archive: String, root: String) -> PackedStringArray:
	var ledger := FileAccess.open(root.path_join("docs/ASSET_RIGHTS_V2.md"), FileAccess.READ)
	if ledger == null:
		return ["Cannot read docs/ASSET_RIGHTS_V2.md"]
	var cleared := {}
	for line in ledger.get_as_text().split("\n"):
		var cells := line.split("|")
		if cells.size() >= 7 and cells[0].is_empty():
			var verdict := cells[5].strip_edges()
			if verdict == "Covered" or verdict == "Cleared" or verdict.begins_with("Cleared — "):
				cleared[cells[1].strip_edges().trim_prefix("`").trim_suffix("`")] = true

	var zip := ZIPReader.new()
	if zip.open(archive) != OK:
		return ["Cannot read release ZIP: " + archive]
	if not ProjectSettings.load_resource_pack(pack):
		return ["Cannot mount release PCK: " + pack]

	var errors := PackedStringArray()
	var assets := {}
	var imports := {}
	var payloads := {}
	for entry in paths:
		var source := entry.trim_prefix("res://").trim_suffix(".import")
		if MEDIA.has(source.get_extension().to_lower()):
			assets[source] = true
			if entry.ends_with(".import"):
				var remaps := _import_paths(entry)
				imports[source] = remaps
				if remaps.is_empty():
					errors.append("No imported payload listed for " + source)
				for payload: String in remaps.values():
					payloads[payload] = true
					if not paths.has(payload):
						errors.append("Missing imported payload for " + source + ": " + payload)
		elif IMPORTED_MEDIA.has(entry.get_extension().to_lower()) and not entry.begins_with("res://.godot/imported/"):
			assets[source] = true
	for entry in paths:
		if entry.begins_with("res://.godot/imported/") and IMPORTED_MEDIA.has(entry.get_extension().to_lower()) and not payloads.has(entry):
			errors.append("Imported asset has no source mapping: " + entry)
	for entry in zip.get_files():
		if MEDIA.has(entry.get_extension().to_lower()) or IMPORTED_MEDIA.has(entry.get_extension().to_lower()):
			assets[entry] = true
	for asset: String in assets:
		if not cleared.has(asset):
			errors.append("No cleared rights row for " + asset)

	# REL-05 retired the original Kit portrait and replaced three shipped files.
	for asset: String in assets:
		if asset.get_file().to_lower() == "kit_neutral.jpg":
			errors.append("Retired Kit portrait shipped: " + asset)
	for source: String in REPLACEMENTS:
		var expected := root.path_join(source)
		if not assets.has(source):
			errors.append("Missing REL-05 replacement: " + source)
		if zip.file_exists(source) and zip.read_file(source) != FileAccess.get_file_as_bytes(expected):
			errors.append("Stale REL-05 replacement in ZIP: " + source)
		if paths.has("res://" + source) and FileAccess.get_sha256("res://" + source) != FileAccess.get_sha256(expected):
			errors.append("Stale REL-05 replacement in PCK: " + source)
		if imports.has(source):
			# The editor records the source digest alongside its imported payloads.
			var cache_name := "%s-%s.md5" % [source.get_file(), ("res://" + source).md5_text()]
			var import_hashes := ConfigFile.new()
			var source_md5 := FileAccess.get_md5(expected)
			if source_md5.is_empty() or import_hashes.load(root.path_join(".godot/imported").path_join(cache_name)) != OK or import_hashes.get_value("", "source_md5", "") != source_md5:
				errors.append("Stale or missing local import for REL-05 replacement: " + source)
				continue
			var expected_remaps := _import_paths(expected + ".import")
			for key: String in imports[source]:
				var actual_hash := FileAccess.get_sha256(imports[source][key])
				var expected_hash := FileAccess.get_sha256(root.path_join(str(expected_remaps.get(key, "")).trim_prefix("res://")))
				if actual_hash.is_empty() or actual_hash != expected_hash:
					errors.append("Stale REL-05 replacement in PCK: %s (%s)" % [source, key])
	if errors.is_empty():
		print("REL-05 PASS: %d shipped image/audio/font paths cleared, 3 replacement hashes match, retired Kit portrait absent" % assets.size())
	return errors


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 and args.size() != 3:
		push_error("Expected release PCK path [release ZIP path, project root]")
		quit(1)
		return
	var paths := read_paths(args[0])
	if paths.is_empty():
		quit(1)
		return
	var errors := violations(paths)
	if args.size() == 3:
		errors.append_array(_asset_violations(paths, args[0], args[1], args[2]))
	for error in errors:
		push_error(error)
	print("Release PCK: notices and OFL present, forbidden paths absent" if errors.is_empty() else "Release PCK rejected")
	quit(0 if errors.is_empty() else 1)
