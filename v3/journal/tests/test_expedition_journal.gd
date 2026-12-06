extends SceneTree

const SCENE := "res://v3/journal/scenes/expedition_journal.tscn"
const LOCALES := ["en", "ja", "zh_TW", "ko"]
const LEFT := NodePath("View/World/PaperLeft/Ink")
const RIGHT := NodePath("View/World/PaperRight/Ink")
const LEAF := NodePath("View/World/Book/Binding/TurnLeaf")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed := load(SCENE) as PackedScene
	_expect(packed != null, "The standalone journal scene loads")
	if packed == null:
		quit(1)
		return

	GameSettings.reduced_motion = true
	var journal = packed.instantiate()
	root.add_child(journal)
	await process_frame
	var left = journal.get_node(LEFT)
	var right = journal.get_node(RIGHT)
	var leaf := journal.get_node(LEAF) as MeshInstance3D
	var sun := Vector2(-12, 16)
	var ray: PackedVector2Array = left._limb_ray(sun)
	var incoming := (ray[1] - ray[0]).normalized()
	var outgoing := (ray[-1] - ray[-2]).normalized()
	var clearance := INF
	for point in ray:
		clearance = minf(clearance, point.distance_to(sun))
	_expect(outgoing.angle() > incoming.angle() and clearance >= 69.0,
		"The left-to-right ray bends down toward the Sun without crossing the disc")
	_expect(leaf.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() > 200, "The turn leaf is subdivided")
	_expect(leaf.material_override.shader.resource_path.ends_with("page_turn.gdshader"), "The leaf uses the physical page shader")

	_key(KEY_J)
	_expect(journal.is_open and not leaf.visible, "J opens immediately with reduced motion")
	var first_titles: Dictionary = {}
	for locale in LOCALES:
		journal.set_locale(locale)
		var titles: Array[String] = []
		journal.turn_prev()
		_expect(journal.spread_index == 0, "%s first spread is bounded" % locale)
		for spread in range(6):
			_expect(journal.spread_index == spread and not leaf.visible, "%s spread %d swaps instantly" % [locale, spread + 1])
			_expect(left.spread == spread and right.spread == spread and left.locale == locale and right.locale == locale,
				"%s spread %d reaches both ink canvases" % [locale, spread + 1])
			_expect(not left.heading().is_empty() and not right.heading().is_empty() and not right.note().is_empty(),
				"%s spread %d has copy on both pages" % [locale, spread + 1])
			titles.append(left.heading())
			journal.turn_next()
		_expect(journal.spread_index == 5, "%s last spread is bounded" % locale)
		for previous in range(5):
			journal.turn_prev()
		first_titles[titles[0]] = true
	_expect(first_titles.size() == 4, "All four locales have their own localized headings")

	journal.set_locale("en")
	for step in range(3):
		journal.turn_next()
	_expect(left.plate_row(0) == ["01", "—"] and right.plate_row(7) == ["16", "—"], "Unexposed plates have empty readings")
	_expect(right.is_highlighted(7) and not right.is_highlighted(6), "Only Plate 16 is highlighted")
	journal.update_expedition_data({"plates": {1: 0.0, 16: 0.72}})
	_expect(left.plate_row(0) == ["01", "0%"] and right.plate_row(7) == ["16", "72%"], "Exposed readings update in place, including zero transmission")
	journal.turn_next()
	_expect("—" in right.methodology(), "Unchosen methodology stays blank")
	journal.update_expedition_data({"astro_weight": "low"})
	_expect("low" in right.methodology(), "Player methodology updates in place")
	journal.turn_prev()
	_expect(right.plate_row(7)[1] == "72%", "A methodology update preserves exposed plates")

	GameSettings.reduced_motion = false
	journal.turn_next()
	_expect(leaf.visible and journal.spread_index == 3, "Forward turn starts on the current spread")
	await create_timer(0.8).timeout
	_expect(not leaf.visible and journal.spread_index == 4, "Forward turn settles on the next spread")
	journal.turn_prev()
	_expect(leaf.visible and is_equal_approx(float(leaf.material_override.get_shader_parameter("progress")), 1.0),
		"Reverse turn starts on the left")
	await create_timer(0.31).timeout
	var progress := float(leaf.material_override.get_shader_parameter("progress"))
	_expect(progress > 0.0 and progress < 1.0, "Reverse turn moves through the curl")
	await create_timer(0.5).timeout
	_expect(not leaf.visible and journal.spread_index == 3, "Reverse turn settles on the previous spread")

	GameSettings.reduced_motion = true
	_key(KEY_ESCAPE)
	_expect(not journal.is_open, "Escape closes the book")
	var book := journal.get_node("View/World/Book") as Node3D
	var camera := journal.get_node("View/World/Camera") as Camera3D
	var surface := journal.get_node("View") as SubViewportContainer
	var world := camera.get_viewport()
	var cover_pixel := camera.unproject_position(book.to_global(Vector3(0.09, 0.074, 0)))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = surface.get_global_transform_with_canvas() * (cover_pixel * surface.size / Vector2(world.size))
	root.push_input(click, true)
	_expect(journal.is_open, "The physical cover opens when clicked")
	journal.queue_free()
	await process_frame
	_check_launcher_locale()
	print("Expedition journal: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(1 if _failures else 0)


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key)


func _check_launcher_locale() -> void:
	var config := FileAccess.create_temp(FileAccess.WRITE, "edd-journal-settings", "cfg")
	config.store_string("[ui]\nlanguage=\"en\"\n")
	config.flush()
	var output: Array = []
	var status := OS.execute("/usr/bin/env", ["-u", "EDD_LOCALE",
		"EDD_SETTINGS_PATH=" + config.get_path_absolute(),
		"perl", "-e", "alarm shift; exec @ARGV", "1500",
		ProjectSettings.globalize_path("res://v3/journal/play_journal.sh"), "--headless", "--quit-after", "3"], output, true)
	_expect(status == 0 and "locale=en\n" in str(output[0]),
		"The launcher starts in saved English without an EDD_LOCALE override. Output: %s" % output[0])


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)
