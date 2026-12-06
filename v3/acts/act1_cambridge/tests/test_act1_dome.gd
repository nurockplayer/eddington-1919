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
	_check(january_view.is_equal_approx(february_view), "both dates use the same establishing camera")
	print("Act 1 dome: %s" % ("PASS (2 skies, 14 star positions, establishing rays, lighting and exposure)" if failures == 0 else "%d failures" % failures))
	quit(int(failures != 0))


func _exercise(scene: PackedScene, moonlit: bool, expected: Dictionary) -> Transform3D:
	var dome = scene.instantiate()
	dome.moonlit = moonlit
	root.add_child(dome)
	var roof := dome.get_node("Roof") as Node3D
	var animation := dome.get_node("ShutterAnimation") as AnimationPlayer
	var wide := root.get_camera_3d()
	var camera := dome.get_node("Cameras/Slit") as Camera3D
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
	var warm := dome.get_node("Desk/Lamp/Shade/Key") as SpotLight3D
	var cool := dome.get_node("SkyLight") as Light3D
	_check(warm.light_color.r > warm.light_color.b and warm.light_energy > 0.0
		and cool.light_color.b > cool.light_color.r and cool.light_energy > 0.0,
		"both the warm lamp and the cool sky illuminate the open room")
	for pose: Camera3D in dome.get_node("Cameras").get_children():
		_check(_vertical_fov(pose) <= 70.0, "%s has at most 70° vertical FOV" % pose.name)
	if moonlit:
		_check(dome.find_children("*", "Light3D", true, false).size() == 2,
			"moonlit room contains only the lamp and sky light")
	else:
		_establishing(dome)
		_adaptation(dome, warm, cool)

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
	var view := wide.global_transform
	dome.free()
	return view


func _vertical_fov(camera: Camera3D) -> float:
	var inverse := camera.get_camera_projection().inverse()
	var top := inverse * Vector4(0, 1, 0.5, 1)
	var bottom := inverse * Vector4(0, -1, 0.5, 1)
	return rad_to_deg(Vector3(top.x, top.y, top.z).angle_to(Vector3(bottom.x, bottom.y, bottom.z)))


func _establishing(dome: Node3D) -> void:
	var camera := dome.get_node_or_null("Cameras/Establishing") as Camera3D
	_check(camera != null, "establishing pose exists")
	if camera == null:
		return
	var eye := camera.global_position
	var fov := _vertical_fov(camera)
	print("Establishing eye %.2f m, vertical FOV %.2f°" % [eye.y, fov])
	_check(fov >= 50.0 and fov <= 65.0 and eye.y >= 1.5 and eye.y <= 1.7
		and camera.global_basis.y.is_equal_approx(Vector3.UP), "standing, level, 50–65° establishing lens")
	var size := camera.get_viewport().get_visible_rect().size
	var inset := Rect2(size * 0.05, size * 0.90)
	var lower_third := Rect2(Vector2(inset.position.x, size.y * 2.0 / 3.0),
		Vector2(inset.size.x, size.y * (0.95 - 2.0 / 3.0)))
	var desk := dome.get_node("Desk") as Node3D
	for x in [-0.775, 0.775]:
		for z in [-0.37, 0.37]:
			var corner := desk.to_global(Vector3(x, 0.793, z))
			_check(not camera.is_position_behind(corner) and lower_third.has_point(camera.unproject_position(corner)),
				"the full tabletop bounds the pool in the lower third")
	var pool_and_ledger := [Vector3(0.015, 0.815, 0.03), Vector3(-0.136, 0.812, -0.214),
		Vector3(0.226, 0.812, 0.038)]
	var slot := dome.get_node("Desk/OrrerySlot") as Node3D
	for x in [-0.20, 0.20]:
		for z in [-0.20, 0.20]:
			pool_and_ledger.append(slot.position + Vector3(x, 0.002, z))
	var mount := dome.get_node("Telescope") as Node3D
	for local_point: Vector3 in pool_and_ledger:
		var point := desk.to_global(local_point)
		_check(not camera.is_position_behind(point)
			and lower_third.has_point(camera.unproject_position(point))
			and not _blocked(mount, eye, eye.direction_to(point), eye.distance_to(point)),
			"pool, ledger and orrery place are unobstructed in the lower third: %s" % local_point)
	var tube := mount.get_node("SquareTube") as MeshInstance3D
	for length in [-2.45, 0.0, 2.45]:
		var tube_sample := tube.to_global(Vector3(0, length, 0))
		_check(_visible_mount_point(mount, camera, inset, tube, tube_sample),
			"tube is visible inside the margin at %+.2f m" % length)
	var south := Vector3(0, 0.43, 2.89)
	var north := south + _direction(Vector2(52.2145, 0)) * 6.90
	var visible_crossbars := 0
	for part: MeshInstance3D in mount.get_children():
		for fraction in [0.18, 0.36, 0.72, 0.89]:
			var point := mount.to_global(south.lerp(north, fraction))
			if part.global_position.is_equal_approx(point) and _visible_mount_point(mount, camera, inset, part, point):
				visible_crossbars += 1
	_check(visible_crossbars >= 3, "at least three crossbars bound two visible polar-frame bays")
	var roof := dome.get_node("Roof") as Node3D
	var curb := Vector3(0, dome.CURB_Y, sqrt(dome.CURB_RADIUS ** 2 - (dome.SLIT_WIDTH * 0.5) ** 2))
	var belt := Vector3(0, dome.BELT_Y, sqrt(dome.BELT_RADIUS ** 2 - (dome.SLIT_WIDTH * 0.5) ** 2))
	var first := Vector3.ZERO
	var span := 0.0
	var half_width := Vector3.RIGHT * float(dome.SLIT_WIDTH) * 0.5
	for index in 33:
		var local_point := curb.lerp(belt, index / 32.0)
		var point := roof.to_global(local_point)
		var ray := eye.direction_to(point)
		if inset.has_point(camera.unproject_position(roof.to_global(local_point - half_width))) \
				and inset.has_point(camera.unproject_position(roof.to_global(local_point + half_width))) \
				and not _blocked(dome, eye, ray):
			if first == Vector3.ZERO:
				first = ray
			span = maxf(span, rad_to_deg(first.angle_to(ray)))
		else:
			first = Vector3.ZERO
	_check(span >= 20.0, "at least 20° of continuous open slit inside the margin: %.2f°" % span)
	print("Establishing open slit: %.2f°, %d polar crossbars" % [span, visible_crossbars])
	var star_vertices: PackedVector3Array = dome.stars.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var star_in_slit := false
	for index in range(0, star_vertices.size(), 6):
		var ray := (star_vertices[index] + star_vertices[index + 2]).normalized()
		var point := eye + ray * 120.0
		if not camera.is_position_behind(point) and inset.has_point(camera.unproject_position(point)) \
				and not _blocked(dome, eye, ray):
			star_in_slit = true
			break
	_check(star_in_slit, "a catalogue star is visible through the slit inside the margin")


func _visible_mount_point(mount: Node3D, camera: Camera3D, inset: Rect2,
		part: MeshInstance3D, point: Vector3) -> bool:
	var eye := camera.global_position
	var ray := eye.direction_to(point)
	var hit := _hit_distance(part, eye, ray)
	return not camera.is_position_behind(point) and inset.has_point(camera.unproject_position(point)) \
		and hit < eye.distance_to(point) and not _blocked(mount, eye, ray, hit, part)


func _adaptation(dome: Node3D, key: SpotLight3D, cool: Light3D) -> void:
	var bounce := dome.get_node_or_null("Desk/Bounce") as OmniLight3D
	var environment: Environment = dome.environment
	_check(dome.find_children("*", "Light3D", true, false).size() == 3
		and bounce != null and bounce.light_color.r > bounce.light_color.b and bounce.light_energy > 0.0
		and cool.shadow_enabled, "only the warm key and pool bounce plus the shadowed cool slit light")
	_check(environment.ambient_light_energy <= 0.09 / 3.0 + 0.00001, "moonless ambient at most one third")
	_check(environment.tonemap_mode == Environment.TONE_MAPPER_AGX
		and is_equal_approx(environment.tonemap_exposure, 1.0), "act environment uses AgX at exposure 1.0")
	var key_energy := key.light_energy
	var bounce_energy := bounce.light_energy if bounce else 1.0
	var adaptation: Tween = dome.dim_lamp()
	_check(is_equal_approx(environment.tonemap_exposure, 1.0), "exposure starts at 1.0 when lamp goes down")
	_check(bounce != null and key.light_energy < key_energy
		and is_equal_approx(bounce.light_energy / bounce_energy, key.light_energy / key_energy),
		"key and bounce dim together")
	_check(adaptation != null, "dimming starts the adaptation tween")
	if adaptation == null:
		return
	adaptation.pause()
	var exposure := environment.tonemap_exposure
	var settled_at := 0.0
	var intermediate: Array[float] = [exposure]
	for step in 24:
		adaptation.custom_step(0.25)
		_check(environment.tonemap_exposure >= exposure, "exposure never falls during adaptation")
		if environment.tonemap_exposure > exposure:
			settled_at = (step + 1) * 0.25
		exposure = environment.tonemap_exposure
		if (step + 1) % 8 == 0:
			intermediate.append(exposure)
	adaptation.custom_step(1.0)
	_check(settled_at >= 4.0 and settled_at <= 6.0 and is_equal_approx(environment.tonemap_exposure, exposure)
		and exposure >= 2.0 and exposure <= pow(2.0, 1.5), "adaptation settles by 4–6 s at +1–1.5 stops")
	_check(intermediate[0] < intermediate[1] and intermediate[1] < intermediate[2]
		and intermediate[2] < intermediate[3], "exposure progresses across the 0/2/4/6 s capture points")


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


func _blocked(group: Node, origin: Vector3, direction: Vector3, limit := INF,
		exclude: MeshInstance3D = null) -> bool:
	for part: MeshInstance3D in group.find_children("*", "MeshInstance3D", true, false):
		if part != exclude and part.name != "StarField" and _hit_distance(part, origin, direction) < limit:
			return true
	return false


func _hit_distance(part: MeshInstance3D, origin: Vector3, direction: Vector3) -> float:
	var local_origin := part.to_local(origin)
	var local_direction := part.global_basis.inverse() * direction
	var nearest := INF
	var faces := part.mesh.get_faces()
	for index in range(0, faces.size(), 3):
		var hit = Geometry3D.ray_intersects_triangle(local_origin, local_direction,
			faces[index], faces[index + 1], faces[index + 2])
		if hit != null:
			nearest = minf(nearest, origin.distance_to(part.to_global(hit)))
	return nearest


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)
