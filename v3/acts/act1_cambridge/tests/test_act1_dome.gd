extends SceneTree

const SCENE := "res://v3/acts/act1_cambridge/act1_dome.tscn"
# HEASARC HIP identifiers and independent apparent altitude/azimuth checkpoints.
const JANUARY := {
	20205: Vector2(53.21009, 178.52683), 20455: Vector2(55.11265, 177.18725),
	20648: Vector2(55.47968, 176.09877), 20885: Vector2(53.48395, 174.97256),
	20889: Vector2(56.69835, 174.67200), 20894: Vector2(53.39200, 174.94487),
	21421: Vector2(53.91915, 171.93788),
}
const FEBRUARY := {
	20205: Vector2(51.79325, 200.51399), 20455: Vector2(53.82981, 200.02547),
	20648: Vector2(54.34123, 199.16082), 20885: Vector2(52.57063, 197.26323),
	20889: Vector2(55.72411, 198.36810), 20894: Vector2(52.48545, 197.20017),
	21421: Vector2(53.43412, 194.54720),
}

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ResourceLoader.exists(SCENE):
		_check(false, "Act 1 dome scene loads")
		quit(1)
		return
	var scene := load(SCENE) as PackedScene
	var january_view := _exercise(scene, false, JANUARY)
	var february_view := _exercise(scene, true, FEBRUARY)
	_check(january_view.is_equal_approx(february_view), "both dates use the same wide desk camera")
	print("Act 1 dome: %s" % ("PASS (2 skies, 14 star positions)" if failures == 0 else "%d failures" % failures))
	quit(int(failures != 0))


func _exercise(scene: PackedScene, moonlit: bool, expected: Dictionary) -> Transform3D:
	var dome = scene.instantiate()
	dome.moonlit = moonlit
	root.add_child(dome)
	var roof := dome.get_node("Roof") as Node3D
	var animation := dome.get_node("ShutterAnimation") as AnimationPlayer
	var camera := dome.get_node("Cameras/Desk") as Camera3D
	var stars := dome.get_node("StarField") as MeshInstance3D
	var direction := _direction(expected[21421])
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animation.seek(0.0, true)
	_check(_blocked(roof, camera.position, direction), "closed shutters hide Aldebaran")
	var lower := roof.get_node("LowerShutter") as Node3D
	var panel := lower.get_node("ZincPanel") as MeshInstance3D
	var lower_ray := (panel.to_global(panel.get_aabb().get_center()) - camera.position).normalized()
	animation.advance(1.0)
	_check(_blocked(roof, camera.position, lower_ray) and lower.basis.is_equal_approx(Basis.IDENTITY)
		and not is_zero_approx(roof.get_node("UpperShutter").rotation.x),
		"upper shutter opens first while the lower shutter remains closed")
	animation.advance(animation.current_animation_length - 1.0)
	_check(not _blocked(roof, camera.position, direction), "animation clears the slit")

	var width := _edge(roof, 1.0) - _edge(roof, -1.0)
	_check(absf(width / 0.0254 - 29.0) <= 1.0, "clear slit width in inches: %.2f" % (width / 0.0254))
	if not moonlit:
		var center := _direction(Vector2(54.5, 174.4))
		var across := center.cross(Vector3.UP).normalized()
		var strip := _angular_edge(roof, camera.position, center, across)
		strip += _angular_edge(roof, camera.position, center, -across)
		print("January desk sky strip: %.2f°" % strip)
		_check(absf(strip - 8.0) <= 1.0, "January sky strip at the desk: %.2f°" % strip)
	_check(not _blocked(roof, roof.to_global(Vector3(0, 0, -0.27)), Vector3.UP)
		and _blocked(roof, roof.to_global(Vector3(0, 0, -0.33)), Vector3.UP),
		"slit continues 0.30 m across the zenith")
	var lights := dome.find_children("*", "Light3D", true, false)
	_check(lights.size() == 2, "room contains two lights")
	var warm := dome.get_node("Desk/Lamp/Shade/Key") as SpotLight3D
	var cool := dome.get_node("SkyLight") as DirectionalLight3D
	_check(warm.light_color.r > warm.light_color.b and warm.light_energy > 0.0
		and cool.light_color.b > cool.light_color.r and cool.light_energy > 0.0,
		"both the warm lamp and the cool sky illuminate the open room")

	var vertices: PackedVector3Array = stars.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = stars.get_meta("hip_ids")
	for id: int in expected:
		var first := ids.find(id) * 6
		_check(first >= 0, "HIP %d is rendered" % id)
		if first < 0:
			continue
		var drawn := (vertices[first] + vertices[first + 2]).normalized()
		_check(rad_to_deg(drawn.angle_to(_direction(expected[id]))) <= 0.1,
			"HIP %d within 0.1° of the dated catalogue position" % id)
		_check(not _blocked(roof, camera.position, drawn)
			and not _blocked(dome.get_node("Telescope"), camera.position, drawn),
			"HIP %d visible through the slit at the desk" % id)
	var view := camera.global_transform
	dome.free()
	return view


func _direction(alt_az: Vector2) -> Vector3:
	var altitude := deg_to_rad(alt_az.x)
	var azimuth := deg_to_rad(alt_az.y)
	return Vector3(sin(azimuth) * cos(altitude), sin(altitude), -cos(azimuth) * cos(altitude))


func _edge(roof: Node3D, side: float) -> float:
	var inside := 0.0
	var outside := 0.65
	for step in 12:
		var midpoint := (inside + outside) * 0.5
		if _blocked(roof, roof.to_global(Vector3(side * midpoint, 0, 1.2)), Vector3.UP):
			outside = midpoint
		else:
			inside = midpoint
	return side * inside


func _angular_edge(roof: Node3D, eye: Vector3, center: Vector3, across: Vector3) -> float:
	var inside := 0.0
	var outside := 12.0
	for step in 12:
		var midpoint := (inside + outside) * 0.5
		var angle := deg_to_rad(midpoint)
		if _blocked(roof, eye, center * cos(angle) + across * sin(angle)):
			outside = midpoint
		else:
			inside = midpoint
	return inside


func _blocked(group: Node, origin: Vector3, direction: Vector3) -> bool:
	for part: MeshInstance3D in group.find_children("*", "MeshInstance3D", true, false):
		var local_origin := part.to_local(origin)
		var local_direction := part.global_basis.inverse() * direction
		var faces := part.mesh.get_faces()
		for index in range(0, faces.size(), 3):
			if Geometry3D.ray_intersects_triangle(local_origin, local_direction,
					faces[index], faces[index + 1], faces[index + 2]) != null:
				return true
	return false


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)
