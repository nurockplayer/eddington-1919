extends SceneTree

const ROOT := "res://v3/showcases/act4_darkroom_b/"
const ASSETS := ["cellar", "inspection_rack", "blink_comparator", "telegraph"]

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var size := 0
	for asset: String in ASSETS:
		var path := ROOT + "assets/" + asset + ".glb"
		var file := FileAccess.open(path, FileAccess.READ)
		if not _check(file != null, asset + " exists"):
			continue
		size += file.get_length()
		_check(_triangles(file) > 15000, asset + " contains more than 15,000 triangles")
	_check(size <= 35000000, "binary assets fit the 35 MB budget")

	var scene := load(ROOT + "act4_darkroom_b_showcase.tscn") as PackedScene
	if not _check(scene != null, "showcase scene loads"):
		_finish()
		return
	var showcase := scene.instantiate()
	root.add_child(showcase)
	var heading_positions := {
		"ROÇA SUNDY   /   PRÍNCIPE": Vector2(61, 36),
		"16 Plates in the Ruby Glow": Vector2(57, 63),
		"29 MAY–2 JUNE 1919": Vector2(61, 147),
	}
	var positioned := 0
	for label: Label in showcase.find_children("*", "Label", true, false):
		if heading_positions.has(label.text) and label.position.is_equal_approx(heading_positions[label.text]):
			positioned += 1
	_check(positioned == heading_positions.size(), "opening headings use their configured positions")
	var negatives := 0
	for plate in showcase.plate_nodes:
		if plate is MeshInstance3D:
			negatives += 1
	_check(negatives == 16, "all sixteen glass negatives are present")
	var usable: Array[int] = []
	for plate in range(1, 17):
		if showcase.is_usable(plate):
			usable.append(plate)
	_check(usable == [14, 15], "exactly plates 14 and 15 are usable")
	_check(showcase.selected_plate == 14, "the rack opens on plate 14")
	_check(showcase.highlight.position.is_equal_approx(showcase.plate_center(14)), "highlight is on plate 14")
	_key(showcase, KEY_RIGHT)
	_check(showcase.selected_plate == 15, "Right selects plate 15")
	_key(showcase, KEY_P)
	_check(showcase.selected_plate == 16, "P advances to a clouded plate")
	_key(showcase, KEY_RIGHT)
	_check(showcase.selected_plate == 1, "inspection wraps from 16 to 1")
	_key(showcase, KEY_LEFT)
	_check(showcase.selected_plate == 16, "inspection wraps from 1 to 16")

	_key(showcase, KEY_B)
	_check(showcase.blink_on and showcase.blink_surface.visible, "B lights the comparator bed")
	var before: bool = showcase.blink_reference
	showcase._process(0.79)
	_check(showcase.blink_reference != before, "the bed alternates eclipse and reference")
	_key(showcase, KEY_B)
	_check(not showcase.blink_on and not showcase.blink_surface.visible, "B stops the comparator")

	_check(showcase.key_audio.stream is AudioStreamGenerator, "telegraph uses an AudioStreamGenerator")
	var lever: Node3D = showcase.lever
	_key(showcase, KEY_SPACE)
	_check(showcase.key_down and lever.rotation.x > 0.0, "Space depresses the brass key")
	var frames: PackedVector2Array = showcase.generate_morse_frames(256)
	_check(frames.size() == 256 and _peak(frames) > 0.05, "key-down writes audible samples")
	_key(showcase, KEY_SPACE, false)
	_check(not showcase.key_down and is_zero_approx(lever.rotation.x), "Space release lifts the key")
	_check(_peak(showcase.generate_morse_frames(256)) > 0.01, "release produces a sounder click")
	showcase.generate_morse_frames(4096)
	_check(_peak(showcase.generate_morse_frames(256)) < 0.0001, "audio settles to silence")

	var positions: Array[Vector3] = []
	for index in range(5):
		_key(showcase, KEY_1 + index)
		showcase._process(1.0)
		var camera: Camera3D = showcase.camera
		_check(showcase.camera_preset == index and camera.current and not positions.has(camera.position),
			"key %d selects a distinct camera pose" % (index + 1))
		positions.append(camera.position)
	showcase.set_camera_preset(2, true)
	var start: Vector3 = showcase.camera.position
	_key(showcase, KEY_LEFT)
	showcase._process(1.0)
	_check(not showcase.camera.position.is_equal_approx(start), "plate close-up follows the selection")
	showcase.queue_free()
	await process_frame
	_finish()


func _key(showcase: Node, code: int, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code as Key
	event.pressed = pressed
	showcase._unhandled_key_input(event)


func _triangles(file: FileAccess) -> int:
	file.seek(12)
	var length := file.get_32()
	file.get_32()
	var manifest: Dictionary = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	var count := 0
	for mesh: Dictionary in manifest.meshes:
		for primitive: Dictionary in mesh.primitives:
			count += int(manifest.accessors[primitive.indices].count) / 3
	return count


func _peak(frames: PackedVector2Array) -> float:
	var peak := 0.0
	for frame in frames:
		peak = maxf(peak, absf(frame.x))
	return peak


func _check(condition: bool, description: String) -> bool:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("FAIL ", description)
	return condition


func _finish() -> void:
	print("Act 4 Darkroom B: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
