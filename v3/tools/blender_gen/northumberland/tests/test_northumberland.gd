extends SceneTree

const MODEL := "res://v3/assets/models/northumberland.glb"
const Pose := preload("res://v3/tools/blender_gen/northumberland/pose.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene := load(MODEL) as PackedScene
	if scene == null:
		fail("cannot load " + MODEL)
		return

	var instrument := scene.instantiate() as Node3D
	for pivot_name in ["polar_axis", "dec_axis", "eyepiece_focus"]:
		var pivot := instrument.find_child(pivot_name, true, false) as Node3D
		if pivot == null or pivot.find_children("*", "MeshInstance3D", true, false).is_empty():
			instrument.free()
			fail("missing pivot or mesh children for " + pivot_name)
			return

	root.add_child(instrument)
	if not pose_readings_pass(instrument):
		instrument.free()
		return

	var lower := Vector3.INF
	var upper := -Vector3.INF
	var triangles := 0
	for child in instrument.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		var transform := instance.transform
		var parent := instance.get_parent() as Node3D
		while parent != instrument:
			transform = parent.transform * transform
			parent = parent.get_parent() as Node3D
		for surface in instance.mesh.get_surface_count():
			var arrays := instance.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			# A tilted truss's local box includes empty corners several metres from its vertices.
			for vertex in vertices:
				var point := transform * vertex
				lower = lower.min(point)
				upper = upper.max(point)
			@warning_ignore("integer_division")
			triangles += (indices.size() if not indices.is_empty() else vertices.size()) / 3
	instrument.free()

	var size := upper - lower
	var length_m := maxf(size.x, maxf(size.y, size.z))
	if length_m < 5.5 or length_m > 8.0:
		fail("overall length %.3f m is outside 5.5–8.0 m" % length_m)
		return
	if triangles <= 0 or triangles > 400_000:
		fail("triangle count %d is outside 1–400000" % triangles)
		return
	print("PASS Northumberland: 3 mesh pivots, %.3f m overall, %d triangles" % [length_m, triangles])
	quit()


func pose_readings_pass(instrument: Node3D) -> bool:
	var declination := instrument.find_child("Declination divisions", true, false) as MeshInstance3D
	var dec_index := instrument.find_child("Declination index", true, false) as Node3D
	var hour := instrument.find_child("Hour divisions", true, false) as MeshInstance3D
	var hour_index := instrument.find_child("Hour index", true, false) as Node3D
	if declination == null or dec_index == null or hour == null or hour_index == null:
		fail("missing separate, pose-readable scale or index geometry")
		return false

	# The preview points at azimuth 174.4°, altitude 54.5°, from latitude 52.2°.
	var altitude := deg_to_rad(54.5)
	var azimuth := deg_to_rad(174.4)
	var latitude := deg_to_rad(52.2)
	var east := cos(altitude) * sin(azimuth)
	var south := sin(latitude) * cos(altitude) * -cos(azimuth) + cos(latitude) * sin(altitude)
	var hyades_hour := atan2(-east, south)
	var hyades_dec := asin(sin(latitude) * sin(altitude) + cos(latitude) * cos(altitude) * cos(azimuth))
	for expected in [Vector3.ZERO, Vector3(hyades_dec, hyades_hour, 17)]:
		Pose.apply(instrument, expected.x, expected.y)
		var dec_tip := declination.to_local(dec_index.global_position)
		var dec_reading := rad_to_deg(atan2(dec_tip.x, dec_tip.z))
		if not tip_reaches_scale(declination, dec_tip, 0.0025) or absf(dec_reading - expected.z) > 1.0:
			fail("declination index reads %.2f° for %.2f° or misses the scale span"
				% [dec_reading, expected.z])
			return false
		var hour_tip := hour.to_local(hour_index.global_position)
		var hour_reading := atan2(-hour_tip.x, -hour_tip.z)
		# The engraved hour divisions are six minutes apart.
		if not tip_reaches_scale(hour, hour_tip, 0.012) or absf(wrapf(hour_reading - expected.y, -PI, PI)) > TAU / 480:
			fail("hour index reads %.2f h for %.2f h or misses the scale span"
				% [hour_reading * 24 / TAU, expected.y * 24 / TAU])
			return false
		print("Northumberland scales: declination %.2f°, hour angle %.3f h" %
			[dec_reading, hour_reading * 24 / TAU])
	Pose.apply(instrument, 0, 0)
	return true


func tip_reaches_scale(scale: MeshInstance3D, tip: Vector3, tolerance: float) -> bool:
	var vertices: PackedVector3Array = scale.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in vertices:
		if tip.distance_to(vertex) <= tolerance:
			return true
	return false


func fail(message: String) -> void:
	push_error("Northumberland: " + message)
	quit(1)
