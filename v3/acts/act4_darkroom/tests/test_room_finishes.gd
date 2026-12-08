extends SceneTree

const ROOM := preload("res://v3/acts/act4_darkroom/scenes/darkroom_room.tscn")

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = root.content_scale_size
	var scene := ROOM.instantiate()
	root.add_child(scene)
	_test_room_finishes(scene)
	scene.free()
	print("Act IV room finishes: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _test_room_finishes(scene: Node) -> void:
	var room := scene.get_node("Room")
	var telegram := room.get_node_or_null("TelegramFold/Telegram") as MeshInstance3D
	var print_finish := telegram.material_override as StandardMaterial3D if telegram else null
	var printed_band := false
	if print_finish != null and print_finish.albedo_texture != null:
		var image := Image.load_from_file(print_finish.albedo_texture.resource_path)
		printed_band = image.get_pixel(32, 25).get_luminance() < image.get_pixel(6, 6).get_luminance()
	_expect(telegram != null and telegram.mesh != null and printed_band,
		"the folded telegram has its own printed paper mesh")
	var labels := room.find_children("PlateBoxLabel*", "MeshInstance3D", false, false)
	var paper_count := 0
	for label: MeshInstance3D in labels:
		var finish := label.material_override as StandardMaterial3D
		var image := Image.load_from_file(finish.albedo_texture.resource_path)
		var x := roundi(image.get_width() * (finish.uv1_offset.x + finish.uv1_scale.x * 0.5))
		var y := roundi(image.get_height() * finish.uv1_offset.y) + 7
		if image.get_pixel(x, y).get_luminance() > 0.2:
			paper_count += 1
	_expect(paper_count == 6, "all six plate boxes have non-black paper labels")

	var bench := scene.get_node("BenchMount/Bench")
	var camera := bench.get_node("Rig/Camera3D") as Camera3D
	var shade := bench.get_node("Lamp/Shade/EnamelBell") as MeshInstance3D
	var shade_center := shade.to_global(shade.get_aabb().get_center())
	var frame_position := camera.unproject_position(shade_center) / root.get_visible_rect().size
	# The accepted shade sits above the left end of the bench in the wide view.
	var shade_region := Rect2(0.07, 0.16, 0.18, 0.29)
	_expect(shade.mesh != null and shade.is_visible_in_tree() and (shade.layers & camera.cull_mask) != 0
		and camera.is_position_in_frustum(shade_center) and shade_region.has_point(frame_position),
		"the lamp shade appears at the upper left of the bench-entry frame")
	var bulb := bench.get_node_or_null("Lamp/Shade/Bulb") as Node3D
	_expect(bulb == null or not bulb.is_visible_in_tree(),
		"the bulb assembly is hidden in this darkroom")
	var key := bench.get_node("Lamp/Shade/Key") as SpotLight3D
	var ledger_key := key.get_node_or_null("LedgerKey") as SpotLight3D
	var leaves := bench.get_node("Attachments/LedgerSpread/Ledger/Leaves") as MeshInstance3D
	var caster := bench.get_node_or_null("Attachments/ComparatorBase/Comparator/Carriage/LedgerShadow") as MeshInstance3D
	_expect(ledger_key != null and caster != null and ledger_key.shadow_enabled
		and ledger_key.light_cull_mask == leaves.layers and key.light_cull_mask & leaves.layers == 0
		and ledger_key.shadow_caster_mask == caster.layers and key.shadow_caster_mask & caster.layers == 0
		and caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		and ledger_key.light_size > key.light_size and ledger_key.light_energy == key.light_energy,
		"the ledger takes one soft geometrical shadow from the same desk lamp")


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + message)
