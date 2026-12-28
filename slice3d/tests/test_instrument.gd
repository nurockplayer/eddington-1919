extends SceneTree

const SCENE := "res://slice3d/scenes/comparator.tscn"
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load(SCENE) as PackedScene
	if _check(scene != null, "comparator scene loads"):
		var instrument := scene.instantiate()
		root.add_child(instrument)
		_check_finishes(instrument)
		_check_drum(instrument)
		_check_turn_counter(instrument)
		_check_lever(instrument)
		var pick := instrument.get_node("Eyepiece/Pick") as Area3D
		_check(pick.input_ray_pickable and pick.get_node("CollisionShape3D").shape != null,
				"eyepiece has a ray-pickable region")
		instrument.free()
	print("instrument suite: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_finishes(instrument: Node) -> void:
	var sets := []
	for path in ["Bed/Plinth", "Carriage/Slide", "Drum/ScaleBand"]:
		var part := instrument.get_node(path) as MeshInstance3D
		var finish := part.material_override as ShaderMaterial
		sets.append([finish.get_shader_parameter("base_tint"), finish.get_shader_parameter("metallic_level")])
		var wear := finish.get_shader_parameter("wear_map") as Texture2D
		var roughness: Vector2 = finish.get_shader_parameter("roughness_range")
		_check(wear != null and roughness.x < roughness.y, path + " has mapped roughness")
	_check(sets[0] != sets[1] and sets[1] != sets[2] and sets[0] != sets[2],
			"iron, brass and silver use distinct albedo and metallic sets")
	for path in ["Drum/ScaleBand", "Vernier"]:
		var part := instrument.get_node(path) as MeshInstance3D
		var finish := part.material_override as ShaderMaterial
		var engraving := finish.get_shader_parameter("engraving") as Texture2D
		_check(engraving.get_image().has_mipmaps(), path + " engraving has mipmaps")
	var band := instrument.get_node("Drum/ScaleBand") as MeshInstance3D
	var vertices: PackedVector3Array = band.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rings := {}
	var segments := 0
	for vertex in vertices:
		if Vector2(vertex.y, vertex.z).length() > 0.025:
			var ring: Dictionary = rings.get_or_add(vertex.x, {})
			ring[Vector2(vertex.y, vertex.z).snapped(Vector2(0.000001, 0.000001))] = true
			segments = maxi(segments, ring.size())
	_check(segments >= 64, "drum rim is built with at least 64 segments")


func _check_drum(instrument) -> void:
	var carriage := instrument.get_node("Carriage") as Node3D
	var drum := instrument.get_node("Drum") as Node3D
	var rest := carriage.position
	var clicks: Array[int] = []
	instrument.drum_clicked.connect(func(applied: int) -> void: clicks.append(applied))
	_check(instrument.setting_steps == 0 and is_zero_approx(instrument.setting_m), "starts at zero")
	instrument.turn_drum(7)
	var pitch: float = instrument.PITCH_M
	_check(carriage.position.is_equal_approx(rest + Vector3(7 * pitch, 0, 0)),
			"7 steps move the carriage along X by 7 pitches")
	_check(instrument.setting_steps == 7 and is_equal_approx(instrument.setting_m, 7 * pitch),
			"reading is quantized to a graduation")
	_check(is_equal_approx(drum.rotation.x, 7 * TAU / instrument.DIVISIONS),
			"the drum turns one division per step")
	instrument.turn_drum(10_000)
	_check(instrument.setting_steps == instrument.MAX_STEPS
			and carriage.position.is_equal_approx(rest + Vector3(instrument.MAX_STEPS * pitch, 0, 0)),
			"positive travel clamps")
	instrument.turn_drum(1)
	instrument.turn_drum(-10_000)
	_check(instrument.setting_steps == -instrument.MAX_STEPS
			and carriage.position.is_equal_approx(rest - Vector3(instrument.MAX_STEPS * pitch, 0, 0)),
			"negative travel clamps")
	_check(clicks == [7, instrument.MAX_STEPS - 7, -2 * instrument.MAX_STEPS],
			"click hook reports applied travel and stays silent at a stop")


func _check_turn_counter(instrument) -> void:
	var counter := instrument.get_node_or_null("TurnCounter") as MeshInstance3D
	if not _check(counter != null and counter.mesh != null, "whole turns have a visible scale"):
		return
	instrument.turn_drum(-instrument.setting_steps)
	var drum := instrument.get_node("Drum") as Node3D
	var zero := counter.rotation.x
	var fine_zero := drum.rotation.x
	instrument.turn_drum(instrument.DIVISIONS - 1)
	_check(is_equal_approx(counter.rotation.x, zero), "a partial turn leaves the counter on zero")
	instrument.turn_drum(1)
	_check(is_equal_approx(drum.rotation.x, fine_zero) and counter.rotation.x > zero,
			"one revolution repeats the fine alignment and advances the visible counter")
	instrument.turn_drum(-instrument.DIVISIONS - 1)
	_check(counter.rotation.x < zero, "a negative setting borrows one whole turn")


func _check_lever(instrument) -> void:
	var lever := instrument.get_node("BlinkLever") as Node3D
	var states: Array[bool] = []
	instrument.thrown.connect(func(state: bool) -> void: states.append(state))
	var first := lever.rotation.z
	instrument.throw()
	var second := lever.rotation.z
	instrument.throw()
	_check(not is_equal_approx(first, second) and is_equal_approx(lever.rotation.z, first),
			"lever rests at two detents")
	instrument.throw()
	_check(is_equal_approx(lever.rotation.z, second), "second detent repeats exactly")
	_check(states == [true, false, true], "each throw emits one alternating state")


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
	return condition
