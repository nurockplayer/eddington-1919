extends SceneTree

const BENCH := "res://slice3d/scenes/bench.tscn"

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene := load(BENCH) as PackedScene
	_check(scene != null, "Bench scene can be loaded")
	if scene == null:
		_finish()
		return

	var bench := scene.instantiate() as Node3D
	root.add_child(bench)

	var shadowed: Array[Light3D] = []
	for light: Light3D in bench.find_children("*", "Light3D", true, false):
		if light.shadow_enabled:
			shadowed.append(light)
	var lamp_key := bench.get_node("Lamp/Shade/Key") as SpotLight3D
	var comparator_key := bench.get_node("ComparatorKey") as SpotLight3D
	_check(shadowed.size() == 2 and shadowed.has(lamp_key) and shadowed.has(comparator_key),
		"Only the lamp and comparator spotlights cast shadows")
	var visible_shadowed := shadowed.filter(func(light: Light3D) -> bool: return light.is_visible_in_tree())
	_check(visible_shadowed.size() == 1 and visible_shadowed[0] == lamp_key,
		"Only the lamp casts shadows at rest")
	if visible_shadowed.size() == 1:
		_check(visible_shadowed[0].light_temperature >= 2400.0 and visible_shadowed[0].light_temperature <= 2700.0,
			"Key temperature is 2400–2700 K")

	var environment: Environment = bench.get_node("WorldEnvironment").environment
	_check(not environment.sdfgi_enabled, "SDFGI off")
	_check(not environment.volumetric_fog_enabled, "Volumetric fog off")
	_check(not environment.ssr_enabled, "SSR off")
	_check(bench.find_children("*", "ReflectionProbe", true, false).is_empty(), "No reflection probes")
	_check(bench.find_children("*", "Camera3D", true, false).size() == 1, "One camera")

	var rig := bench.get_node("Rig")
	var poses := rig.get_node("Poses")
	var camera := rig.get_node("Camera3D") as Camera3D
	_check(poses.get_child_count() == 4, "Four pose markers")
	_check(not _has_dof(camera), "DOF off on initial bench pose")
	for pose_name in [&"Drum", &"Eyepiece", &"Ledger", &"Bench"]:
		var marker := poses.get_node(NodePath(pose_name)) as Marker3D
		var move: Tween = rig.move_to(pose_name)
		move.custom_step(0.3)
		_check(_has_dof(camera) == (pose_name == &"Eyepiece" or pose_name == &"Ledger"),
			"%s has the intended DOF during the move" % pose_name)
		move.custom_step(0.31)
		_check(camera.global_transform.is_equal_approx(marker.global_transform), "%s reachable" % pose_name)
		if pose_name == &"Eyepiece":
			_check(is_equal_approx(camera.fov, 106.0), "Eyepiece FOV is 106°")
		else:
			_check(camera.fov >= 35.0 and camera.fov <= 45.0, "%s FOV is 35–45°" % pose_name)
		_check(not _has_dof(camera), "%s sharp at rest" % pose_name)

	for marker_path in ["ComparatorBase", "ComparatorBase/ShaftAxis", "LedgerSpread"]:
		_check(bench.get_node_or_null("Attachments/" + marker_path) is Marker3D,
			"Attachment marker %s exists" % marker_path)
	_check(bench.has_node("Attachments/ComparatorBase/Comparator/Carriage/Stage/Pick"),
		"The plate destination belongs to the comparator carriage")

	var top := bench.get_node("BenchTop") as MeshInstance3D
	var bench_y := (top.global_transform * top.get_aabb()).end.y
	for path in ["Lamp", "PlateBox", "Attachments/ComparatorBase", "Attachments/LedgerSpread"]:
		var prop := bench.get_node(path)
		var lowest := INF
		for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
			lowest = minf(lowest, (mesh.global_transform * mesh.get_aabb()).position.y)
		_check(absf(lowest - bench_y) <= 0.002, "%s rests within 2 mm of bench top" % prop.name)

	bench.free()
	_finish()


func _has_dof(camera: Camera3D) -> bool:
	var attributes := camera.attributes as CameraAttributesPractical
	return attributes.dof_blur_near_enabled or attributes.dof_blur_far_enabled


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)


func _finish() -> void:
	print("test_bench: %d/%d passed" % [checks - failures, checks])
	quit(1 if failures else 0)
