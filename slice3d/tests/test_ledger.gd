extends SceneTree

const LEDGER := "res://slice3d/scenes/ledger.tscn"

var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)
	return condition


func run() -> void:
	Engine.max_fps = 120
	var scene := load(LEDGER) as PackedScene
	if check(scene != null, "ledger scene loads"):
		await check_ledger(scene)
	print("Ledger checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)


func check_ledger(scene: PackedScene) -> void:
	var ledger = scene.instantiate()
	root.add_child(ledger)
	var page_mask = ledger.get_node("PageMask/Layout")
	var leaves := ledger.get_node("Leaves") as MeshInstance3D
	var material := leaves.mesh.surface_get_material(0) as ShaderMaterial
	check(page_mask.entry.is_empty(), "the spread starts without an entry")
	TranslationServer.set_locale("en")

	ledger.write_reading({"local_arcsec": 0.62, "limb_arcsec": 1.40})
	check(page_mask.entry == PackedStringArray([
		"Plate W · Star A", "Outward shift 0.62″", "At the Sun’s limb 1.40″",
	]), "one handwritten entry contains only the first measured values")
	check(is_equal_approx(material.get_shader_parameter("ink_roughness"), 0.16),
		"ink begins wet and glossy")
	var elapsed := 0.0
	while elapsed < 1.2 and material.get_shader_parameter("ink_roughness") < 0.82:
		await process_frame
		elapsed += root.get_process_delta_time()
	check(elapsed >= 0.8 and elapsed <= 1.2
		and is_equal_approx(material.get_shader_parameter("ink_roughness"), 0.82),
		"ink reaches matte between 0.8 s and 1.2 s of scene time")

	ledger.write_reading({"local_arcsec": 0.71, "limb_arcsec": 1.59})
	check(page_mask.entry == PackedStringArray([
		"Plate W · Star A", "Outward shift 0.71″", "At the Sun’s limb 1.59″",
	]), "the next call writes exactly one entry with the new measured values")
	check(page_mask.REFERENCES == [
		"1919 Príncipe reduction 1.61″ ± 0.30″ (probable error)",
		"Historical plates measured film to film",
	], "the printed historical result and measurement method are present")
	for locale in ["en", "ja", "zh_TW", "ko"]:
		TranslationServer.set_locale(locale)
		ledger.write_reading({"local_arcsec": 0.71, "limb_arcsec": 1.59})
		var widest := 0.0
		for line in page_mask.entry:
			widest = maxf(widest, page_mask.entry_font.get_string_size(
				line, HORIZONTAL_ALIGNMENT_LEFT, -1, page_mask.entry_size).x)
		check(widest <= 1456.0 - 869.0, "the %s entry fits its ruled column (%.0f px)" % [locale, widest])
	check(page_mask.entry == PackedStringArray([
		"건판 W · 별 A", "바깥쪽 이동 0.71″", "태양 가장자리에서 1.59″",
	]) and page_mask.entry_font != page_mask.HAND, "a Korean entry is inked in Korean in the serif face")
	TranslationServer.set_locale("en")

	var cover := ledger.get_node("Cover") as MeshInstance3D
	var bounds := cover.transform * cover.get_aabb()
	for part: MeshInstance3D in ledger.find_children("*", "MeshInstance3D"):
		bounds = bounds.merge(part.transform * part.mesh.get_aabb())
	check(is_zero_approx(bounds.position.y) and bounds.size.y > 0.005,
		"the ledger geometry rests on its origin")
