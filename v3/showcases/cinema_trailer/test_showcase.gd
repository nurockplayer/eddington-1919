extends SceneTree

const SCENE := "res://v3/showcases/cinema_trailer/cinema_trailer_showcase.tscn"
const CUTS := [0.0, 9.0, 18.0, 31.0, 40.0, 49.0, 60.0]
const TITLES := [
	["1915 · 柏林來信", "1915 · A LETTER FROM BERLIN", "1915 · ベルリンからの手紙", "1915 · 柏林来信"],
	["1919 · 橫渡大西洋", "1919 · ACROSS THE ATLANTIC", "1919 · 大西洋横断", "1919 · 横渡大西洋"],
	["302 秒 · 撕裂雲層的日全食", "302 SECONDS · THE ECLIPSE", "302秒 · 雲を裂く皆既日食", "302 秒 · 撕裂云层的日全食"],
	["兩張倖存的玻璃底片", "TWO SURVIVING GLASS PLATES", "生き残った二枚のガラス乾板", "两张幸存的玻璃底片"],
	["牛頓的宇宙，到此為止", "NEWTON'S UNIVERSE ENDS HERE", "ニュートンの宇宙はここまで", "牛顿的宇宙，到此为止"],
	["雲層之後：1919", "BEYOND THE CLOUDS: 1919", "雲の向こう：1919", "云层之后：1919"],
]

var failures := 0
var assertions := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	check(ResourceLoader.exists(SCENE), "the playable trailer scene exists")
	if failures:
		quit(1)
		return
	var trailer = load(SCENE).instantiate()
	root.add_child(trailer)
	trailer.set_process(false)
	check(trailer.running, "trailer autoplays")
	check(trailer.stages.size() == 6, "six stage models are resident")
	var total_triangles := 0
	for stage in trailer.stages:
		var count := triangles(stage.get_node("Model"))
		check(count > 15000, "%s has over 15,000 triangles (%d)" % [stage.name, count])
		total_triangles += count
	check(total_triangles > 15000, "over 15,000 Blender triangles in total")
	print("Blender triangles: %d" % total_triangles)
	check(trailer.LOCALES == ["zh_TW", "en", "ja", "zh_CN"], "locale order")

	for shot in 6:
		check(trailer.shot == shot, "timeline entered shot %d" % (shot + 1))
		var start_position: Vector3 = trailer.camera.position
		trailer.advance((CUTS[shot + 1] - CUTS[shot]) * 0.5)
		check(trailer.camera.position.distance_to(start_position) > 0.05, "shot %d dollies" % (shot + 1))
		for locale in 4:
			var title: String = TITLES[shot][locale]
			check(trailer.title.text == title, "shot %d locale %d: %s" % [shot + 1, locale, title])
			var font: Font = trailer.title.get_theme_font("font")
			for character in title:
				check(font.has_char(character.unicode_at(0)), "glyph for %s in %s" % [character, trailer.LOCALES[locale]])
			press(trailer, KEY_L)
		trailer.advance((CUTS[shot + 1] - CUTS[shot]) * 0.5)

	check(trailer.elapsed == 60.0 and not trailer.running, "trailer stops at exactly 60 seconds")
	press(trailer, KEY_R)
	check(trailer.elapsed == 0.0 and trailer.shot == 0 and trailer.running, "restart")
	press(trailer, KEY_SPACE)
	trailer.advance(2.0)
	check(trailer.elapsed == 0.0, "pause freezes the timeline")
	press(trailer, KEY_SPACE)
	trailer.advance(1.0)
	check(trailer.elapsed == 1.0, "resume advances the timeline")
	for shot in 6:
		press(trailer, KEY_1 + shot)
		check(trailer.elapsed == CUTS[shot] and trailer.shot == shot, "jump to shot %d" % (shot + 1))

	check(trailer.top_bar.visible and trailer.bottom_bar.visible, "letterbox defaults on")
	check(absf(trailer.picture_rect(Vector2(1920, 1080)).size.aspect() - 2.39) < 0.001, "2.39:1 aperture")
	press(trailer, KEY_B)
	check(not trailer.top_bar.visible and not trailer.bottom_bar.visible, "letterbox off")
	press(trailer, KEY_B)
	check(trailer.top_bar.visible and trailer.bottom_bar.visible, "letterbox restored")

	var generator: AudioStreamGenerator = trailer.score.stream
	check(generator.mix_rate == 22050.0, "procedural score generator")
	for time in [2.18, 12.43, 24.72, 34.20, 46.52, 54.89]:
		var stereo: Vector2 = trailer.score.sample_at(time, trailer.score.frame_at(time))
		check(stereo.is_finite() and stereo.length() > 0.001 and stereo.length() < 1.42, "audible bounded cue at %.2f s" % time)
	check(trailer.score.sample_at(60.0, trailer.score.frame_at(60.0)) == Vector2.ZERO, "score ends with the picture")

	var scratch := DirAccess.create_temp("cinema-trailer")
	var output := scratch.get_current_dir().path_join("nested/key-art")
	check(trailer._claim_capture_directory(output) == OK, "first capture claims a fresh nested directory")
	check(trailer._claim_capture_directory(output) == ERR_ALREADY_EXISTS, "second capture is refused before any PNG is written")

	print("Cinema trailer: %d passed, %d failed" % [assertions - failures, failures])
	quit(1 if failures else 0)


func triangles(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		for surface in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			count += floori(float(indices.size()) / 3.0)
	for child in node.get_children():
		count += triangles(child)
	return count


func press(trailer: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = key
	trailer._unhandled_key_input(event)


func check(condition: bool, expectation: String) -> void:
	assertions += 1
	if not condition:
		failures += 1
		push_error(expectation)
