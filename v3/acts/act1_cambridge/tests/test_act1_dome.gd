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
	_check(not _is_test_only_diff(["act1_dome.tscn"]),
		"non-test render files invalidate stills receipts")
	_check(not _is_test_only_diff(["scripts/test_guard.gd"]),
		"a diff containing only scripts/test_guard.gd invalidates the stills receipt")
	_check(_is_test_only_diff(["v3/acts/act1_cambridge/tests/test_act1_dome.gd",
		"v3/acts/act1_cambridge/tests/helper_test.gd",
		"v3/acts/act1_cambridge/tests/fixtures/test_data.tres"]),
		"test-only changes can reuse stills receipts")
	if not ResourceLoader.exists(SCENE):
		_check(false, "Act 1 dome scene loads")
		quit(1)
		return
	var scene := load(SCENE) as PackedScene
	var arguments := OS.get_cmdline_user_args()
	var capture := arguments[0] if not arguments.is_empty() else ""
	var january_view := _exercise(scene, false, JANUARY, capture)
	var february_view := _exercise(scene, true, FEBRUARY)
	_check(january_view.is_equal_approx(february_view), "both dates use the same establishing camera")
	print("Act 1 dome: %s" % ("PASS (2 skies, 14 star positions, star sizing, establishing rays, shell, shutters, telescope placement, lighting and exposure)" if failures == 0 else "%d failures" % failures))
	quit(int(failures != 0))


func _exercise(scene: PackedScene, moonlit: bool, expected: Dictionary, capture := "") -> Transform3D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.own_world_3d = true
	root.add_child(viewport)
	var dome = scene.instantiate()
	dome.moonlit = moonlit
	viewport.add_child(dome)
	var roof := dome.get_node("Roof") as Node3D
	var animation := dome.get_node("ShutterAnimation") as AnimationPlayer
	var wide := viewport.get_camera_3d()
	var camera := dome.get_node("Cameras/Slit") as Camera3D
	if not moonlit:
		_check(is_zero_approx(camera.position.x) and is_equal_approx(camera.position.y, 1.50)
			and camera.position.z >= 0.2 and camera.position.z <= 1.0,
			"January slit eye stands between the trusses")
	var stars := dome.get_node("StarField") as MeshInstance3D
	var direction := _direction(expected[21421])
	if not moonlit:
		_check(animation.current_animation_length >= 8.0 and animation.current_animation_length <= 12.0,
			"moonless opening lasts 8–12 s")
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animation.seek(0.0, true)
	if not moonlit:
		_check(is_zero_approx(dome.get_node("SkyLight").light_energy)
			and is_zero_approx(dome.get_node("UpperSkyLight").light_energy),
			"closed slit admits no direct sky light")
	_check(_blocked(roof, camera.position, direction), "closed shutters hide Aldebaran")
	var lower := roof.get_node("LowerShutter") as Node3D
	var panel := lower.get_node("ZincPanel") as MeshInstance3D
	var lower_ray := (panel.to_global(panel.get_aabb().get_center()) - camera.position).normalized()
	animation.advance(1.0)
	_check(_blocked(roof, camera.position, lower_ray) and lower.basis.is_equal_approx(Basis.IDENTITY)
		and not is_zero_approx(roof.get_node("UpperShutter").rotation.x),
		"upper shutter opens first while the lower shutter remains closed")
	var slit_light := dome.get_node("SkyLight") as Light3D
	var opening_energy := slit_light.light_energy
	var upper_opening_energy := 0.0
	var upper_midway_energy := 0.0
	var upper_open_energy := 0.0
	if not moonlit:
		var upper_slit_light := dome.get_node("UpperSkyLight") as Light3D
		upper_opening_energy = upper_slit_light.light_energy
		animation.advance(animation.current_animation_length * 0.25 - 1.0)
		upper_midway_energy = upper_slit_light.light_energy
		animation.advance(animation.current_animation_length * 0.25)
		upper_open_energy = upper_slit_light.light_energy
		animation.advance(animation.current_animation_length * 0.25)
	else:
		animation.advance(animation.current_animation_length - 1.0)
	var midway_energy := slit_light.light_energy
	if not moonlit:
		animation.advance(animation.current_animation_length * 0.25)
	var open_energy := slit_light.light_energy
	if not moonlit:
		_check(opening_energy < midway_energy and midway_energy < open_energy,
			"slit light energy rises monotonically during opening: %.3f, %.3f, %.3f" % [opening_energy, midway_energy, open_energy])
		_check(upper_opening_energy < upper_midway_energy and upper_midway_energy < upper_open_energy,
			"upper slit light energy rises monotonically during opening: %.3f, %.3f, %.3f" % [upper_opening_energy, upper_midway_energy, upper_open_energy])
	_check(not _blocked(roof, camera.position, direction), "animation clears the slit")

	var width := _edge(roof, 1.0) - _edge(roof, -1.0)
	_check(absf(width / 0.0254 - 29.0) <= 1.0, "clear slit width in inches: %.2f" % (width / 0.0254))
	if not moonlit:
		var center := _direction(Vector2(54.5, 174.4))
		var across := center.cross(Vector3.UP).normalized()
		var strip := _angular_edge(roof, camera.position, center, across)
		strip += _angular_edge(roof, camera.position, center, -across)
		print("January standing sky strip: %.2f°" % strip)
		_check(absf(strip - 8.0) <= 1.0, "January standing slit has a 7–9° sky strip: %.2f°" % strip)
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
		_check(pose.projection == Camera3D.PROJECTION_PERSPECTIVE and pose.frustum_offset == Vector2.ZERO
			and is_zero_approx(pose.h_offset) and is_zero_approx(pose.v_offset),
			"%s uses an unshifted perspective lens" % pose.name)
	if moonlit:
		_check(dome.find_children("*", "Light3D", true, false).size() == 2,
			"moonlit room contains only the lamp and sky light")
	else:
		_telescope_clearances(dome)
		_establishing(dome)
		_shell_counts(dome, wide)
		_adaptation(dome, warm, cool)
		_observing_book(dome)

	var vertices: PackedVector3Array = stars.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = stars.get_meta("hip_ids")
	if not moonlit:
		_star_pixels(stars, wide, camera, ids)
	for id: int in expected:
		var first := ids.find(id) * 6
		_check(first >= 0, "HIP %d is rendered" % id)
		if first < 0:
			continue
		var drawn := (vertices[first] + vertices[first + 2]).normalized()
		_check(rad_to_deg(drawn.angle_to(_direction(expected[id]))) <= 0.1,
			"HIP %d within 0.1° of the dated catalogue position" % id)
		_check(not _blocked(dome, camera.position, drawn),
			"%s standing slit has a clear ray to HIP %d" % ["February" if moonlit else "January", id])
	if not moonlit and not capture.is_empty():
		_shell_stills(capture, wide)
	var view := wide.global_transform
	viewport.free()
	return view


func _telescope_clearances(dome: Node3D) -> void:
	var scope := dome.get_node("Telescope") as Node3D
	var polar := scope.find_child("polar_axis", true, false) as Node3D
	var axis := polar.global_basis.y.normalized()
	var azimuth := rad_to_deg(atan2(axis.x, -axis.z))
	var altitude := rad_to_deg(asin(axis.y))
	print("Northumberland origin offset %.3f m, polar azimuth %.2f°, altitude %.2f°" %
		[scope.position.length(), azimuth, altitude])
	_check(scope.position.length() <= 0.05 and absf(azimuth) <= 0.5 and absf(altitude - 52.2) <= 0.05,
		"centred Northumberland points its polar axis north at altitude 52.2°")
	var north := scope.find_child("North timber bearing and paired masonry piers", true, false) as MeshInstance3D
	var north_bounds := north.transform * north.get_aabb()
	_check(absf(north_bounds.get_center().x) <= 0.01, "the northern piers mirror each other")
	var optic := scope.find_child("Optical axis", true, false) as Node3D
	var roof := dome.get_node("Roof")
	var hyades := _direction(Vector2(54.5, 174.4))
	_check(scope.global_basis.get_scale().is_equal_approx(Vector3.ONE)
		and optic.global_basis.y.is_equal_approx(hyades)
		and not _blocked(roof, optic.global_position, hyades),
		"full-scale telescope points through the open slit at the Hyades")
	dome.opening_progress = 0.0
	_check(_blocked(roof, optic.global_position, hyades), "the closed shutter intercepts the optical axis")
	dome.opening_progress = 1.0
	var ocular := scope.find_child("Sliding drawtube and ocular", true, false) as MeshInstance3D
	_check(ocular != null, "Hyades ocular is present to check clearance from the piers")
	if ocular != null:
		for label in ["North timber bearing and paired masonry piers", "South inclined stone pier and bearing"]:
			var pier := scope.find_child(label, true, false) as MeshInstance3D
			_check(not _mesh_meets_box(pier, ocular.get_aabb(), ocular.global_transform),
				"ocular clears " + label)
	var room := dome.get_node("Room")
	var floor_y := -INF
	for plank: MeshInstance3D in room.find_children("*", "MeshInstance3D", false, false):
		if plank.mesh is BoxMesh and plank.position.y < 0.0:
			floor_y = maxf(floor_y, (plank.global_transform * plank.get_aabb()).end.y)
	var sheets := roof.get_node("ZincSheets") as MeshInstance3D
	var boxes: Array[MeshInstance3D] = []
	for group in [roof, dome.get_node("Desk")]:
		for part: MeshInstance3D in group.find_children("*", "MeshInstance3D", true, false):
			if part.mesh is BoxMesh:
				boxes.append(part)
	var panels: Array[MeshInstance3D] = [sheets, roof.get_node("LowerShutter/ZincPanel"),
		roof.get_node("UpperShutter/ZincPanel")]
	for part: MeshInstance3D in scope.find_children("*", "MeshInstance3D", true, false):
		for vertex in part.mesh.get_faces():
			if part.to_global(vertex).y < floor_y - 0.0001:
				_check(false, "%s penetrates the floor" % part.name)
				break
		for obstacle in boxes:
			if _mesh_meets_box(part, obstacle.get_aabb(), obstacle.global_transform):
				_check(false, "%s intersects %s" % [part.name, obstacle.get_path()])
				break
		for panel in panels:
			var faces := panel.mesh.get_faces()
			for index in range(0, faces.size(), 3):
				var a := panel.to_global(faces[index])
				var b := panel.to_global(faces[index + 1])
				var c := panel.to_global(faces[index + 2])
				var x := a.direction_to(b)
				var z := x.cross(c - a).normalized()
				var frame := Transform3D(Basis(x, z.cross(x), z), a)
				var local := frame.affine_inverse()
				var bounds := AABB(Vector3.ZERO, Vector3.ZERO).expand(local * b).expand(local * c)
				if _mesh_meets_box(part, bounds.grow(0.0001), frame):
					_check(false, "%s intersects %s" % [part.name, panel.get_path()])
					break


func _mesh_meets_box(part: MeshInstance3D, box: AABB, frame: Transform3D) -> bool:
	if not (frame * box).intersects(part.global_transform * part.get_aabb()):
		return false
	var relative := frame.affine_inverse() * part.global_transform
	var center := box.get_center()
	var planes := Geometry3D.build_box_planes(box.size * 0.5)
	var faces := part.mesh.get_faces()
	for index in range(0, faces.size(), 3):
		var a := relative * faces[index]
		var b := relative * faces[index + 1]
		var c := relative * faces[index + 2]
		if not box.intersects(AABB(a, Vector3.ZERO).expand(b).expand(c)):
			continue
		var polygon := PackedVector3Array([a - center, b - center, c - center])
		for plane in planes:
			polygon = Geometry3D.clip_polygon(polygon, plane)
			if polygon.is_empty():
				break
		if not polygon.is_empty():
			return true
	return false


func _vertical_fov(camera: Camera3D) -> float:
	var inverse := camera.get_camera_projection().inverse()
	var top := inverse * Vector4(0, 1, 0.5, 1)
	var bottom := inverse * Vector4(0, -1, 0.5, 1)
	return rad_to_deg(Vector3(top.x, top.y, top.z).angle_to(Vector3(bottom.x, bottom.y, bottom.z)))


func _observing_book(dome: Node3D) -> void:
	var desk := dome.get_node("Desk")
	var textures: Array[Texture2D] = []
	for label: String in ["LedgerLeftPage", "LedgerRightPage"]:
		var page := desk.get_node_or_null(label) as MeshInstance3D
		_check(page != null, "%s is present in the open book" % label)
		if page == null:
			continue
		var paper := page.material_override as StandardMaterial3D
		_check(paper.albedo_color.r < 0.43, "%s is darker than the original blank paper" % label)
		textures.append(paper.albedo_texture)
	_check(textures.size() == 2 and textures[0] != null and textures[1] != null
		and textures[0] != textures[1], "both pages have their own written entries")


func _establishing(dome: Node3D) -> void:
	var camera := dome.get_node_or_null("Cameras/Establishing") as Camera3D
	_check(camera != null, "establishing pose exists")
	if camera == null:
		return
	var eye := camera.global_position
	var fov := _vertical_fov(camera)
	var forward := -camera.global_basis.z
	var pitch := rad_to_deg(asin(forward.y))
	print("Establishing eye %.2f m, pitch %.2f°, vertical FOV %.2f°" % [eye.y, pitch, fov])
	_check(is_equal_approx(eye.y, 1.40) and absf(pitch - 15.0) <= 0.1,
		"accepted establishing eye is 1.40 m high with 15° pitch")
	_check(camera.keep_aspect == Camera3D.KEEP_HEIGHT and fov >= 62.0 and fov <= 67.0,
		"establishing lens is 62–67° vertical")
	_check(eye.is_equal_approx(Vector3(2.90, 1.40, -1.70))
		and forward.is_equal_approx(_direction(Vector2(15, 226))) and is_equal_approx(fov, 65.0),
		"establishing pose is at (2.90, 1.40, -1.70), azimuth 226°, pitch 15°, vertical lens 65°")
	var size := camera.get_viewport().get_visible_rect().size
	var inset := Rect2(Vector2.ZERO, size).grow(-43.0)
	var desk_region := Rect2(Vector2(inset.position.x, 800), Vector2(inset.size.x, inset.end.y - 800))
	var desk := dome.get_node("Desk") as Node3D
	_check(desk.position.is_equal_approx(Vector3(1.00, 0, -0.35))
		and desk.basis.z.is_equal_approx(_direction(Vector2(0, 226))),
		"desk faces azimuth 226° from (1.00, 0, -0.35)")
	var tabletop := desk.get_node("Top") as MeshInstance3D
	var tabletop_bounds := tabletop.get_aabb()
	var lower_third := Rect2(Vector2(inset.position.x, size.y * 2.0 / 3.0),
		Vector2(inset.size.x, inset.end.y - size.y * 2.0 / 3.0))
	for x in [tabletop_bounds.position.x, tabletop_bounds.end.x]:
		for z in [tabletop_bounds.position.z, tabletop_bounds.end.z]:
			var corner := tabletop.to_global(Vector3(x, tabletop_bounds.end.y, z))
			var pixel := camera.unproject_position(corner)
			_check(not camera.is_position_behind(corner) and lower_third.has_point(pixel),
				"tabletop corner stays at least 43 px inside the lower third at 1080p: %s" % pixel)
	var tabletop_y := tabletop.position.y + tabletop_bounds.end.y
	var pool_and_ledger := [Vector3(0.015, tabletop_y + 0.0225, 0.03)]
	var ledger_left := INF
	var ledger_right := -INF
	var cover := desk.get_node("LedgerCover") as MeshInstance3D
	for x in [-0.150, 0.240]:
		for z in [-0.135, 0.135]:
			pool_and_ledger.append(Vector3(x, tabletop_y + 0.0205, cover.position.z + z))
	var cover_bounds := cover.get_aabb()
	for corner_index in 8:
		var corner := desk.to_local(cover.to_global(cover_bounds.get_endpoint(corner_index)))
		var projected := camera.unproject_position(desk.to_global(corner)).x
		ledger_left = minf(ledger_left, projected)
		ledger_right = maxf(ledger_right, projected)
	var ledger_width := (ledger_right - ledger_left) * 1920.0 / size.x
	_check(ledger_width >= 170.0, "ledger is at least 170 px wide at 1080p: %.1f" % ledger_width)
	var slot := dome.get_node("Desk/OrrerySlot") as Node3D
	var visible_slot_meshes := 0
	for mesh: MeshInstance3D in slot.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree():
			visible_slot_meshes += 1
	_check(visible_slot_meshes == 0, "an empty orrery slot has no visible mesh descendants")
	for marker: MeshInstance3D in slot.find_children("*", "MeshInstance3D", false, false):
		_check(marker.position.x < 0.0, "the two orrery placeholders beside the book are absent")
	for x in [-0.20, 0.20]:
		for z in [-0.20, 0.20]:
			pool_and_ledger.append(slot.position + Vector3(x, 0.002, z))
	for local_point: Vector3 in pool_and_ledger:
		var point := desk.to_global(local_point)
		_check(not camera.is_position_behind(point)
			and desk_region.has_point(camera.unproject_position(point))
			and _desk_sightline(dome, eye, point),
			"pool, ledger and orrery place are unobstructed below row 800: %s" % local_point)
	var lamp := desk.get_node("Lamp") as Node3D
	for part: MeshInstance3D in lamp.find_children("*", "MeshInstance3D", true, false):
		if part.name == "Lead":
			continue
		var bounds := part.get_aabb()
		for corner in 8:
			var point := part.to_global(bounds.get_endpoint(corner))
			_check(not camera.is_position_behind(point) and desk_region.has_point(camera.unproject_position(point)),
				"lamp %s fits below row 800 with the frame margin: %s" % [part.name, camera.unproject_position(point)])
	var lamp_place := lamp.position
	var ledger := desk.to_global(Vector3(0.045, tabletop_y + 0.0205, cover.position.z))
	var foot := lamp.to_global(Vector3(0, 0.014, 0))
	lamp.global_position += eye.lerp(ledger, 0.65) - foot
	_check(not _desk_sightline(dome, eye, ledger), "a lamp moved into the ledger sightline is detected")
	lamp.position = lamp_place
	var mount := dome.get_node("Telescope") as Node3D
	var ocular := mount.find_child("Sliding drawtube and ocular", true, false) as MeshInstance3D
	var screen := Rect2(Vector2.ZERO, size)
	var right_half := Rect2(Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, size.y))
	for corner in 8:
		var point := ocular.to_global(ocular.get_aabb().get_endpoint(corner))
		_check(not camera.is_position_behind(point) and right_half.has_point(camera.unproject_position(point)),
			"ocular is wholly within the right half")
	var crossing := (mount.find_child("dec_axis", true, false) as Node3D).global_position
	var crossing_pixel := camera.unproject_position(crossing)
	_check(not camera.is_position_behind(crossing) and screen.has_point(crossing_pixel),
		"tube crosses the polar frame in view at %s" % crossing_pixel)
	print("Establishing tube crosses the polar frame at %s" % crossing_pixel)
	_mount_visibility(dome, mount, camera, inset)
	var roof := dome.get_node("Roof") as Node3D
	var curb := Vector3(0, dome.CURB_Y, sqrt(dome.CURB_RADIUS ** 2 - (dome.SLIT_WIDTH * 0.5) ** 2))
	var belt := Vector3(0, dome.BELT_Y, sqrt(dome.BELT_RADIUS ** 2 - (dome.SLIT_WIDTH * 0.5) ** 2))
	var half_width := Vector3.RIGHT * float(dome.SLIT_WIDTH) * 0.5
	var span := 0.0
	for across: float in [-0.46, -0.42, -0.35, -0.15, 0.0, 0.15, 0.35, 0.46]:
		var offset := Vector3.RIGHT * float(dome.SLIT_WIDTH) * across
		var first := Vector3.ZERO
		for index in 161:
			var row := curb.lerp(belt, index / 160.0)
			# Both sides fit horizontally. The slit is staged to run out of the top.
			var edge_a := camera.unproject_position(roof.to_global(row - half_width)).x
			var edge_b := camera.unproject_position(roof.to_global(row + half_width)).x
			var sides_fit := minf(edge_a, edge_b) >= inset.position.x and maxf(edge_a, edge_b) < inset.end.x
			var sample := roof.to_global(row + offset)
			var ray := eye.direction_to(sample)
			if sides_fit and inset.has_point(camera.unproject_position(sample)) and not _blocked(dome, eye, ray):
				if first == Vector3.ZERO:
					first = ray
				span = maxf(span, rad_to_deg(first.angle_to(ray)))
			else:
				first = Vector3.ZERO
	_check(span >= 18.0, "at least 18° of continuous open slit with both sides inside the side margins: %.2f°" % span)
	print("Establishing ledger: %.1f px, open slit: %.2f°" % [ledger_width, span])
	var star_vertices: PackedVector3Array = dome.stars.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var catalogue: PackedInt32Array = dome.stars.get_meta("hip_ids")
	var stars_in_slit := 0
	for index in range(0, star_vertices.size(), 6):
		var ray := (star_vertices[index] + star_vertices[index + 2]).normalized()
		var point := eye + ray * 120.0
		if not camera.is_position_behind(point) and inset.has_point(camera.unproject_position(point)) \
				and not _blocked(dome, eye, ray):
			stars_in_slit += 1
			print("Establishing slit: HIP %d at %s" % [catalogue[floori(index / 6.0)], camera.unproject_position(point)])
	_check(stars_in_slit >= 1, "a catalogue star is visible through the slit inside the margin")


func _mount_visibility(dome: Node3D, mount: Node3D, camera: Camera3D, inset: Rect2) -> void:
	var tube := mount.find_child("Four plank wooden tube with chamfered ends", true, false) as MeshInstance3D
	var cradle := mount.find_child("Split four-foot iron declination cradle", true, false) as MeshInstance3D
	for length: float in [-2.0, 0.0, 2.45]:
		var sample := tube.to_global(Vector3(0, length, 0))
		var visible := _visible_mount_point(dome, camera, inset, tube, sample, tube.get_aabb().size.x)
		var label := "tube centreline is clear inside the margin at %+.2f m" % length
		if not visible:
			var eye := camera.global_position
			var ray := eye.direction_to(sample)
			var nearest := _hit_distance(tube, eye, ray) - 0.001
			var blocker: MeshInstance3D
			for part: MeshInstance3D in dome.find_children("*", "MeshInstance3D", true, false):
				if part != tube and part.name != "StarField":
					var hit := _hit_distance(part, eye, ray)
					if hit < nearest:
						nearest = hit
						blocker = part
						label = "tube centreline at %+.2f m is blocked by %s" % [length, part.name]
			visible = length == 0.0 and blocker == cradle and nearest < eye.distance_to(sample) \
				and inset.has_point(camera.unproject_position(sample))
			if visible:
				label = "declination cradle is first on the +0.00 m tube centreline"
		_check(visible, label)
	var polar := mount.find_child("polar_axis", true, false) as Node3D
	var frame := polar.get_node("Two braced fir prisms and their iron end polygons") as MeshInstance3D
	var visible_crossbars := 0
	# The real mount uses diagonal thrust braces and iron end ties across the paired prisms.
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 1.067, -3.226, 0)
		for across: float in [-0.534, 0.534]:
			var head := Vector3(side * 0.431, 3.226, across)
			var visible := 0
			for fraction: float in [0.2, 0.35, 0.5, 0.65, 0.8]:
				var sample := polar.to_global(foot.lerp(head, fraction))
				visible += int(_visible_mount_point(dome, camera, inset, frame, sample, 0.08))
			visible_crossbars += int(visible >= 2)
		for end: float in [-3.226, 3.226]:
			var visible := 0
			for across: float in [-0.32, -0.16, 0.0, 0.16, 0.32]:
				var sample := polar.to_global(Vector3(side * 0.431, end, across))
				visible += int(_visible_mount_point(dome, camera, inset, frame, sample, 0.08))
			visible_crossbars += int(visible >= 2)
	_check(visible_crossbars >= 3, "at least three distinct polar-frame crossmembers are visible: %d" % visible_crossbars)
	var coverage := _mount_coverage(dome, mount, camera)
	_check(coverage >= 0.12 and coverage <= 0.22,
		"mount occupies 12–22%% of the establishing frame: %.1f%%" % (100.0 * coverage))
	print("Frame A mount: %d visible crossmembers, %.1f%% coverage" % [visible_crossbars, 100.0 * coverage])


func _mount_coverage(dome: Node3D, mount: Node3D, camera: Camera3D) -> float:
	var eye := camera.global_position
	var parts := mount.find_children("*", "MeshInstance3D", true, false)
	var grid := Vector2(48, 27)
	var step := camera.get_viewport().get_visible_rect().size / grid
	var hits := 0
	for y in int(grid.y):
		for x in int(grid.x):
			var pixel := Vector2(x + 0.5, y + 0.5) * step
			var ray := camera.project_ray_normal(pixel)
			var nearest := INF
			for part: MeshInstance3D in parts:
				nearest = minf(nearest, _hit_distance(part, eye, ray))
			if nearest < INF and not _blocked(dome, eye, ray, nearest - 0.001):
				hits += 1
	return hits / (grid.x * grid.y)


func _visible_mount_point(dome: Node3D, camera: Camera3D, inset: Rect2,
		part: MeshInstance3D, point: Vector3, depth: float) -> bool:
	var eye := camera.global_position
	var ray := eye.direction_to(point)
	var distance := eye.distance_to(point)
	var hit := _hit_distance(part, eye, ray)
	return not camera.is_position_behind(point) and inset.has_point(camera.unproject_position(point)) \
		and hit <= distance and hit >= distance - depth and not _blocked(dome, eye, ray, hit - 0.001, part)


func _shell_counts(dome: Node3D, camera: Camera3D) -> void:
	var mount := dome.get_node("Telescope")
	var curb_radius: float = dome.CURB_RADIUS
	var frame := camera.get_viewport().get_visible_rect()
	var cells := _lattice_cells(dome, camera)
	var roof := dome.get_node("Roof") as Node3D
	var roof_visible := roof.visible
	roof.visible = false
	var hidden_parent_cells := _lattice_cells(dome, camera)
	roof.visible = roof_visible
	_check(hidden_parent_cells == 0, "hidden roof parent hides all counted lattice diamonds")
	var zinc := dome.get_node("Roof/ZincSheets") as MeshInstance3D
	var zinc_pose := zinc.global_transform
	# Move the sheets along the sight rays while keeping their projected outline.
	zinc.global_transform = Transform3D(zinc_pose.basis.scaled(Vector3.ONE * 0.9),
		camera.global_position.lerp(zinc_pose.origin, 0.9))
	var covered_cells := _lattice_cells(dome, camera)
	zinc.global_transform = zinc_pose
	_check(covered_cells < 12, "zinc sheets in front of the straps leave fewer than 12 visible diamonds (got %d)" % covered_cells)
	var lattice := dome.get_node_or_null("Roof/HoopIron") as MeshInstance3D
	_check(lattice != null and lattice.is_visible_in_tree(), "roof lattice is visible")
	_check(mount.position.length() <= 0.05, "telescope origin is within 0.05 m of room centre")
	var steps := dome.get_node_or_null("Room/SouthSteps") as Node3D
	_check(_south_step_meshes(steps), "railed south steps and clock box stand beside the south pier")
	if steps != null:
		for part: Node in steps.get_children():
			if part.name == &"Platform":
				continue
			var index := part.get_index()
			steps.remove_child(part)
			_check(not _south_step_meshes(steps), "south steps reject missing mesh %s (child %d)" % [part.name, index])
			steps.add_child(part)
			steps.move_child(part, index)
		var platform := steps.get_node_or_null("Platform") as MeshInstance3D
		_check(platform != null and platform.mesh != null, "south steps include the landing platform mesh")
		var pier := mount.find_child("South inclined stone pier and bearing", true, false) as MeshInstance3D
		var step_x := camera.unproject_position(steps.global_position).x
		print("South steps: frame A x=%.0f" % step_x)
		_check(step_x >= 450.0 and step_x <= 850.0
			and steps.global_position.distance_to(pier.global_position) <= 1.9,
			"south steps sit beside the pier in Frame A x 450–850")
	var wall := dome.get_node("Room/OctagonalWalls") as MeshInstance3D
	var wash_levels: PackedColorArray = wall.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for wash in wash_levels:
		if wash.r != 1.0 and absf(wash.r - 0.34) > 1.0 / 255.0:
			_check(false, "all eight faces and arch backs use one wash, with shading on the reveals")
			break
	var arches := 0
	var visible_arches := 0
	for side in 8:
		var outward := Vector3(sin(side * TAU / 8.0), 0, cos(side * TAU / 8.0))
		var across := Vector3.UP.cross(outward)
		var recess := 0.53 if side == 3 or side == 5 else 0.21
		if side == 3 or side == 5:
			# Outside edge of the 0.90 × 0.76 m masonry footprint from #1066.
			var clearance := INF
			var east := 1.0 if side == 3 else -1.0
			for index in 19:
				var back := Vector3(east * lerpf(1.61, 2.51, index / 18.0), 1.30, -3.32)
				clearance = minf(clearance, _hit_distance(wall, back, outward))
			print("North wall %d: %.3f m behind pier" % [side, clearance])
			_check(clearance >= 0.25 and clearance < INF,
				"northern arch %d has at least 0.25 m behind the pier" % side)
		var crown := Vector3.UP * 3.0
		var shoulder := Vector3.UP * 2.63
		var jamb := Vector3.UP * 1.45
		if not is_equal_approx(_hit_distance(wall, crown, outward), curb_radius + recess):
			continue
		var round_head := true
		for sign_x in [-1.0, 1.0]:
			var x := across * float(sign_x)
			round_head = round_head and is_equal_approx(_hit_distance(wall, shoulder + x * 0.83, outward), curb_radius + recess) \
				and is_equal_approx(_hit_distance(wall, crown + x * 0.83, outward), curb_radius) \
				and is_equal_approx(_hit_distance(wall, jamb + x * 1.25, outward), curb_radius)
		if round_head:
			arches += 1
			var head := crown + outward * curb_radius
			var left := shoulder + outward * curb_radius - across * 0.83
			var right := shoulder + outward * curb_radius + across * 0.83
			if _shell_point_visible(camera, mount, frame, head) and (
				_shell_point_visible(camera, mount, frame, left) or _shell_point_visible(camera, mount, frame, right)):
				visible_arches += 1
	print("Frame A shell: %d complete diamond cells, %d visible arches of %d" % [cells, visible_arches, arches])
	_check(cells >= 12, "at least 12 complete lattice cells project above the lamp pool in frame A")
	_check(arches == 8 and visible_arches >= 2, "eight wall faces have round-headed arches, at least two visible in frame A")


func _south_step_meshes(steps: Node3D) -> bool:
	if steps == null:
		return false
	var clock := steps.get_node_or_null("ClockBox") as MeshInstance3D
	if clock == null or clock.mesh == null:
		return false
	var treads := 0
	var railing := 0
	for part: MeshInstance3D in steps.find_children("*", "MeshInstance3D", false, false):
		if part.name in [&"ClockBox", &"Platform"]:
			continue
		var box := part.mesh as BoxMesh
		if box == null:
			continue
		# Treads span the steps along local X. Rail beams use local Y for length.
		if box.size.x > 0.7:
			treads += 1
		else:
			railing += 1
	return treads >= 5 and railing >= 13


func _lattice_cells(dome: Node3D, camera: Camera3D) -> int:
	var mount := dome.get_node("Telescope")
	var zinc := dome.get_node("Roof/ZincSheets") as MeshInstance3D
	var eye := camera.global_position
	var frame := camera.get_viewport().get_visible_rect()
	var pool := camera.unproject_position(dome.get_node("Desk").to_global(Vector3(0.015, 0.835, 0.03)))
	var above_pool := Rect2(pool.x - frame.size.x * 0.22, 0, frame.size.x * 0.44, pool.y - 220)
	var lattice := dome.get_node_or_null("Roof/HoopIron") as MeshInstance3D
	var cells := 0
	if lattice != null:
		# Each flat strap is a quad. Its two short-edge midpoints are crossings.
		var faces := lattice.mesh.get_faces()
		var rising := {}
		var points := {}
		for index in range(0, faces.size(), 6):
			var a := (faces[index] + faces[index + 1]) * 0.5
			var b := (faces[index + 2] + faces[index + 5]) * 0.5
			var start := Vector3i((a * 1000.0).round())
			var end := Vector3i((b * 1000.0).round())
			if not rising.has(start):
				rising[start] = []
			rising[start].append(end)
			points[start] = lattice.to_global(a)
			points[end] = lattice.to_global(b)
		for bottom: Vector3i in rising:
			var sides: Array = rising[bottom]
			if sides.size() != 2:
				continue
			for top: Vector3i in rising.get(sides[0], []):
				if not rising.get(sides[1], []).has(top):
					continue
				var visibles := 0
				for corner: Vector3i in [bottom, sides[0], top, sides[1]]:
					var point: Vector3 = points[corner]
					if _shell_point_visible(camera, mount, above_pool, point) \
							and _hit_distance(zinc, eye, eye.direction_to(point)) >= eye.distance_to(point):
						visibles += 1
				cells += int(visibles == 4 and lattice.is_visible_in_tree())
	return cells


func _shell_point_visible(camera: Camera3D, mount: Node, frame: Rect2, point: Vector3) -> bool:
	var eye := camera.global_position
	return not camera.is_position_behind(point) and frame.has_point(camera.unproject_position(point)) \
		and not _blocked(mount, eye, eye.direction_to(point), eye.distance_to(point))


func _desk_sightline(dome: Node3D, eye: Vector3, point: Vector3) -> bool:
	return not _blocked(dome, eye, eye.direction_to(point), eye.distance_to(point) - 0.001)


func _star_pixels(stars: MeshInstance3D, wide: Camera3D, slit: Camera3D, ids: PackedInt32Array) -> void:
	var arrays := stars.mesh.surface_get_arrays(0)
	var sizes: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2] if arrays[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	_check(sizes.size() == ids.size() * 6, "each star carries its core diameter in pixels")
	if sizes.is_empty():
		return
	var shader := (stars.material_override as ShaderMaterial).shader
	var expansion := RegEx.create_from_string(
		"clip\\.xy \\+= \\(UV \\* 2\\.0 - 1\\.0\\) \\* UV2\\.x \\* ([0-9.]+) \\* clip\\.w / VIEWPORT_SIZE;")
	var multiplier := expansion.search(shader.code)
	_check(multiplier != null, "star vertex shader expands the mesh UV2 size in screen pixels")
	if multiplier == null:
		return
	var quad_scale := multiplier.get_string(1).to_float()
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for id in [20889, 21421]:
		var first := ids.find(id) * 6
		var core_bounds := Vector2(3.0, 4.0) if id == 20889 else Vector2(5.0, 7.0)
		var core := sizes[first].x
		_check(core >= core_bounds.x and core <= core_bounds.y,
			"HIP %d star core spans %.1f px" % [id, core])
		var diameter := core_bounds * 2.5
		for camera: Camera3D in [wide, slit]:
			var clip := camera.get_camera_projection() * Vector4(0, 0, -120, 1)
			var viewport_width: float = camera.get_viewport().get_visible_rect().size.x
			var left := clip.x + (uv[first].x * 2.0 - 1.0) * sizes[first].x * quad_scale * clip.w / viewport_width
			var right := clip.x + (uv[first + 2].x * 2.0 - 1.0) * sizes[first + 2].x * quad_scale * clip.w / viewport_width
			var projected := (right - left) / clip.w * viewport_width / 2.0
			_check(projected >= diameter.x and projected <= diameter.y,
				"HIP %d star quad spans %.1f px on the %s lens" % [id, projected, camera.name])


func _adaptation(dome: Node3D, key: SpotLight3D, cool: Light3D) -> void:
	var bounce := dome.get_node_or_null("Desk/Bounce") as OmniLight3D
	var room_bounce := dome.get_node("Desk/RoomBounce") as OmniLight3D
	var upper := dome.get_node("UpperSkyLight") as SpotLight3D
	var environment: Environment = dome.environment
	var sheets := dome.get_node("Roof/ZincSheets") as MeshInstance3D
	var sheet_paint := sheets.material_override as ShaderMaterial
	# Headless Godot cannot render the lining. Check its emission as well as the uniform.
	_check(sheet_paint.get_shader_parameter("lamp_level") == 1.0 and sheet_paint.shader.code.contains(
		"\n\t\tEMISSION = ALBEDO * vec3(1.0, 0.75, 0.45) * falloff * lamp_level;\n"),
		"the zinc shader emits the reflected lamp pool across the lining")
	_check(_roof_falloff_reaches_both_sides(sheet_paint.shader.code),
		"reflected lamp light reaches both roof sides and falls away from the pool")
	var wall_patch := _slit_irradiance([cool, upper], Vector3(-3.01, 1.03, 2.45),
		Vector3(1, 0, -1).normalized())
	var wall_edge := _slit_irradiance([cool, upper], Vector3(-3.86, 1.11, 0.51), Vector3.RIGHT)
	var floor_patch := _slit_irradiance([cool, upper], Vector3(-2.09, 0, 1.33), Vector3.UP)
	var floor_edge := _slit_irradiance([cool, upper], Vector3(-2.84, 0, 0.61), Vector3.UP)
	_check(wall_patch > wall_edge and floor_patch > floor_edge,
		"open slit light peaks on the opposite wall and floor and falls toward the right edge")
	var wall := dome.get_node("Room/OctagonalWalls") as MeshInstance3D
	var wall_shader: Shader = wall.material_override.shader
	var wash_fragment := wall_shader.code.get_slice("if (limewash) {", 1).get_slice("} else {", 0)
	_check(not wash_fragment.contains("EMISSION"), "limewash uses scene lights without painted emission")
	var tint := room_bounce.light_color
	_check(absf(tint.r - 1.0) <= 0.005 and absf(tint.g - 0.84) <= 0.005 and absf(tint.b - 0.64) <= 0.005,
		"RoomBounce matches the captured warm tint (1.0, 0.84, 0.64) within 0.005 per channel")
	_check(dome.find_children("*", "Light3D", true, false).size() == 5
		and bounce != null and bounce.light_color.r > bounce.light_color.b and bounce.light_energy > 0.0
		and room_bounce.light_energy > 0.0
		and room_bounce.position.is_equal_approx(bounce.position)
		and upper.light_energy > 0.0,
		"one warm practical and its diffuse bounce, with cool light from both slit panels")
	_check(key.shadow_enabled and not bounce.shadow_enabled and room_bounce.shadow_enabled,
		"the wall light casts warm shadows from the lamp pool")
	for group in [dome.get_node("Telescope"), dome.get_node("Room/SouthSteps")]:
		for mesh: MeshInstance3D in group.find_children("*", "MeshInstance3D", true, false):
			_check(mesh.layers & room_bounce.shadow_caster_mask != 0
				and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				"%s casts a shadow in the wall bounce" % mesh.name)
	var near := room_bounce.global_position.distance_to(Vector3(1.95, 1.16, 3.58))
	var far := room_bounce.global_position.distance_to(Vector3(-3.91, 1.28, 1.24))
	var curb := room_bounce.global_position.distance_to(Vector3(1.95, 3.50, 3.58))
	_check(room_bounce.omni_attenuation > 0.0 and near < far and near < curb and far < room_bounce.omni_range,
		"warm wall bounce falls away from the pool-side wall toward the frame edge and curb")
	for mesh: MeshInstance3D in dome.get_node("Telescope").find_children("*", "MeshInstance3D", true, false):
		_check(mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"telescope mesh %s casts shadows from the slit lights" % mesh.name)
	for source: SpotLight3D in [cool, upper]:
		_slit_shadow(dome, source)
	_check(environment.ambient_light_energy <= 0.09 / 3.0 + 0.00001, "moonless ambient at most one third")
	_check(environment.tonemap_mode == Environment.TONE_MAPPER_AGX
		and is_equal_approx(environment.tonemap_exposure, 1.0), "act environment uses AgX at exposure 1.0")
	var key_energy := key.light_energy
	var bounce_energy := bounce.light_energy if bounce else 1.0
	var room_energy := room_bounce.light_energy
	var adaptation: Tween = dome.dim_lamp()
	_check(is_equal_approx(sheet_paint.get_shader_parameter("lamp_level"), dome.LAMP_DOWN),
		"the reflected lamp pool dims with the practical")
	_check(is_equal_approx(environment.tonemap_exposure, 1.0), "exposure starts at 1.0 when lamp goes down")
	_check(bounce != null and key.light_energy < key_energy
		and is_equal_approx(bounce.light_energy / bounce_energy, key.light_energy / key_energy)
		and is_equal_approx(room_bounce.light_energy / room_energy, key.light_energy / key_energy),
		"key and both bounces dim together")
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


func _roof_falloff_reaches_both_sides(shader_code: String) -> bool:
	var falloff := shader_code.get_slice("\n\t\tEMISSION", 0).get_slice("float falloff = ", 1)
	var expression := Expression.new()
	var formula := falloff.strip_edges().trim_suffix(";").replace("mix(", "lerpf(")
	if expression.parse(formula, ["distance_from_lamp"]) != OK:
		return false
	# Distances in plan for the near and far roof regions sampled in Frame A.
	var near: Variant = expression.execute([2.0], null, false)
	var far: Variant = expression.execute([5.73], null, false)
	return near is float and far is float and near > far and far > 0.0


func _wall_bounce(light: SpotLight3D, point: Vector3) -> float:
	var direction := light.global_position.direction_to(point)
	var cone := cos(deg_to_rad(light.spot_angle))
	var rim := clampf((1.0 - direction.dot(-light.global_basis.z)) / (1.0 - cone), 0.0, 1.0)
	var distance := light.global_position.distance_to(point)
	var range_weight := maxf(1.0 - (distance / light.spot_range) ** 4.0, 0.0)
	return (1.0 - rim ** (1.0 / light.spot_angle_attenuation)) * range_weight ** 2.0 / distance ** light.spot_attenuation


func _slit_irradiance(lights: Array[SpotLight3D], point: Vector3, normal: Vector3) -> float:
	var total := 0.0
	for light in lights:
		var incidence := normal.dot(point.direction_to(light.global_position))
		total += _wall_bounce(light, point) * light.light_energy * maxf(incidence, 0.0)
	return total


func _shell_stills(directory: String, camera: Camera3D) -> void:
	var receipt := directory.path_join("index.md")
	var recorded := ""
	for line in FileAccess.get_file_as_string(receipt).split("\n"):
		if line.begins_with("Commit: `"):
			recorded = line.get_slice("`", 1)
			break
	if recorded.is_empty():
		_check(false, "capture receipt %s has no Commit field" % receipt)
		return
	var output: Array = []
	var project_root := ProjectSettings.globalize_path("res://")
	var status := OS.execute("git",
		["-C", project_root, "rev-parse", "HEAD"], output, true)
	if status != 0:
		_check(false, "cannot resolve tested Git HEAD: %s" % output)
		return
	var head: String = output[0].strip_edges()
	if recorded != head:
		if recorded.length() != head.length() or not recorded.is_valid_hex_number():
			_check(false, "capture receipt %s has an invalid commit ID: %s" % [receipt, recorded])
			return
		# Receipts can survive only changes confined to test files.
		output.clear()
		status = OS.execute("git", ["-C", project_root, "diff", "--name-only", "--no-renames",
			recorded, head], output, true)
		if status != 0:
			_check(false, "cannot compare capture commit %s with tested HEAD %s: %s" % [recorded, head, output])
			return
		var changed: PackedStringArray = output[0].split("\n", false)
		if not _is_test_only_diff(changed):
			_check(false, "dome product files differ between capture commit %s and tested HEAD %s" % [recorded, head])
			return

	var on := _load_still(directory, "wide-a-moonless-on")
	var down := _load_still(directory, "wide-b-moonless-down-06s")
	var slit := _load_still(directory, "c-hyades-slit")
	var layout := _load_still(directory, "v59-layout-mask")
	var hour_mask := _load_still(directory, "v59-hour-circle-mask")
	if layout != null and hour_mask != null:
		layout.convert(Image.FORMAT_RGB8)
		hour_mask.convert(Image.FORMAT_RGB8)
		var pixels := layout.get_data()
		var isolated := hour_mask.get_data()
		var mount_pixels := 0
		var hour_pixels := 0
		var visible_hour_pixels := 0
		for index in range(0, pixels.size(), 3):
			var red := pixels[index]
			var green := pixels[index + 1]
			var blue := pixels[index + 2]
			# Red, orange, cyan and magenta mark the mount and its optical ends.
			if (red == 255 and green < 255) or (red == 0 and green == 255 and blue == 255):
				mount_pixels += 1
			if isolated[index] == 255 and isolated[index + 1] == 127 and isolated[index + 2] == 0:
				hour_pixels += 1
				visible_hour_pixels += int(red == 255 and green == 127 and blue == 0)
		_check_share("mount share of the establishing frame", mount_pixels, 1920 * 1080, 0.15, 0.28)
		_check_share("visible hour circle", visible_hour_pixels, hour_pixels, 0.22, 1.0)
	var dome := camera.get_parent().get_parent() as Node3D
	_capture_steps(dome, camera)
	for label in ["c-hyades-slit-down-06s", "desk-arm-length", "desk-arm-length-down-06s"]:
		_load_still(directory, label)
	if on == null or down == null or slit == null:
		return
	var page_point := Vector2i(1130, 1012)
	var desk_point := Vector2i(940, 1010)
	var sky_point := Vector2i(650, 260)
	# The centered 25×25 patch stays on the ledger at the relocated pixel.
	var page := _median_rgb(on, page_point, 12)
	var page_down := _median_rgb(down, page_point, 12)
	# Plain zinc within 3 m, across the transition, and beyond 5 m in plan.
	var near := [Vector2i(270, 50), Vector2i(371, 43), Vector2i(435, 90)]
	var transition := [Vector2i(536, 119), Vector2i(856, 253), Vector2i(1460, 167), Vector2i(1660, 325)]
	var far := [Vector2i(1563, 407), Vector2i(1471, 414)]
	for point: Vector2i in near:
		_red_share(on, point, page.x, 0.30, 0.45)
		_red_share(down, point, page_down.x, 0.15, 0.30)
	for point: Vector2i in far:
		_red_share(on, point, page.x, 0.12, 0.22)
	var previous := _median_rgb(on, near[-1]).x
	for point: Vector2i in transition + [far[0]]:
		var red := _median_rgb(on, point).x
		_check(red <= previous and previous - red <= 0.10 * page.x,
			"roof red falls gradually across the transition at %s (%d to %d)" % [point, previous, red])
		previous = red
	for point: Vector2i in near + transition + far:
		_red_share(on, point, page.x, 0.08, 0.50)
		_red_share(down, point, page_down.x, 0.06, 0.50)
		var sheet := _median_rgb(on, point)
		var tint_delta := absf(float(sheet.x) / maxi(sheet.z, 1) - float(page.x) / maxi(page.z, 1))
		_check(sheet.x >= sheet.z and tint_delta <= 0.30,
			"lit sheet %s stays warm and within 0.30 of the page red/blue (difference %.2f)" % [point, tint_delta])
	var members := [[Vector2i(932, 175), Vector2i(946, 175), 0.55, 0.85],
		[Vector2i(1560, 119), Vector2i(1560, 90), 0.55, 0.85],
		[Vector2i(1450, 325), Vector2i(1450, 345), 0.45, 0.75]]
	for pair in members:
		_member_share(on, pair[0], pair[1], pair[2], pair[3])

	var warm_wall := [Vector2i(150, 500), Vector2i(120, 600), Vector2i(420, 590),
		Vector2i(629, 618), Vector2i(724, 610), Vector2i(1210, 680),
		Vector2i(1780, 650), Vector2i(1450, 750)]
	var roof_reference := _median_rgb(on, transition[0])
	var roof_tint := float(roof_reference.x) / maxi(roof_reference.z, 1)
	for point: Vector2i in warm_wall:
		var wash := _median_rgb(on, point)
		if wash.x > 0.10 * page.x:
			var tint_delta := absf(float(wash.x) / maxi(wash.z, 1) - roof_tint)
			_check(tint_delta <= 0.50,
				"wall red/blue at %s is within 0.50 of the sheets (difference %.2f)" % [point, tint_delta])
	var cool_pool := [Vector2i(1385, 876), Vector2i(1350, 800)]
	var cool_edge := [Vector2i(1820, 860), Vector2i(1870, 900)]
	var cool_wall := [Vector2i(1250, 777), Vector2i(1590, 870)]
	for frame: Image in [on, down]:
		var paper := page if frame == on else page_down
		_check(paper.x > _median_rgb(frame, desk_point).x,
			"page is brighter than the adjacent desk")
		var sky := _median_rgb(frame, sky_point)
		_check(sky.z > sky.x, "the sky through the slit is cool")
	var down_sky_blue := _median_rgb(down, sky_point).z
	for point: Vector2i in cool_pool:
		_blue_share(down, point, down_sky_blue, 0.55, 0.75)
	for point: Vector2i in cool_edge:
		_blue_share(down, point, down_sky_blue, 0.30, 0.45)
	for point: Vector2i in cool_wall:
		_blue_share(down, point, down_sky_blue, 1.0 / down_sky_blue, 0.80)
	var reveals := [Vector2i(304, 756), Vector2i(337, 756), Vector2i(520, 580),
		Vector2i(510, 580), Vector2i(1164, 652), Vector2i(1178, 651)]
	for index in range(0, reveals.size(), 2):
		_wall_contrast(on, reveals[index], reveals[index + 1], 0.25)
	var sky_blue := _median_rgb(on, sky_point).z
	for point: Vector2i in [reveals[2], reveals[3]]:
		var shadow := _median_rgb(on, point)
		_check(shadow.z > shadow.x and shadow.z >= 0.15 * sky_blue and shadow.z <= 0.75 * sky_blue,
			"wall shadow at %s has blue above red and 15–75%% of sky blue: %s" % [point, shadow])
	for point: Vector2i in warm_wall + cool_pool + cool_edge + cool_wall + reveals:
		_check(_median_rgb(on, point).z <= sky_blue,
			"wall sample at %s has no more blue than the sky" % point)
	var slit_iron := [Vector2i(675, 350), Vector2i(1165, 350)]
	for point: Vector2i in slit_iron:
		var rgb := _median_rgb(slit, point)
		_check(rgb.x >= 4 and rgb.x <= 12 and rgb.x >= rgb.z,
			"iron beside the slit %s is neutral to warm at level 4–12, got %s" % [point, rgb])

	var samples := {"Ledger": [page_point], "Desk": [desk_point], "Sky": [sky_point],
		"Near zinc": near, "Transition zinc": transition, "Far zinc": far, "Warm wall": warm_wall,
		"Cool pool": cool_pool, "Cool edge": cool_edge, "Cool wall": cool_wall, "Arch reveals": reveals}
	for index in members.size():
		samples["Roof member %d and sheet" % (index + 1)] = [members[index][0], members[index][1]]
	_check_and_report_samples(dome, camera, samples, on, down, page.x)
	_check_and_report_samples(dome, dome.get_node("Cameras/Slit"), {"Slit iron": slit_iron}, slit, slit)
	on.convert(Image.FORMAT_RGB8)
	var pixels := on.get_data()
	var above_sixty := 0
	for index in range(0, pixels.size(), 3):
		var luma := pixels[index] * 0.2126 + pixels[index + 1] * 0.7152 + pixels[index + 2] * 0.0722
		above_sixty += int(luma > 60.0)
	print("Frame A luma above 60: %.2f%%" % (100.0 * above_sixty / (1920 * 1080)))


func _capture_steps(dome: Node3D, camera: Camera3D) -> void:
	var frame := camera.get_viewport().get_visible_rect()
	var bounds := Rect2()
	var rail_top := -INF
	for part: MeshInstance3D in dome.get_node("Room/SouthSteps").get_children():
		for vertex in part.mesh.get_faces():
			var world := part.to_global(vertex)
			var pixel := camera.unproject_position(world)
			bounds = Rect2(pixel, Vector2.ZERO) if rail_top == -INF else bounds.expand(pixel)
			rail_top = maxf(rail_top, world.y)
	bounds = bounds.intersection(frame)
	var share := bounds.get_area() / frame.get_area()
	var curb := dome.get_node("Room/WallCurb") as MeshInstance3D
	var curb_bottom := curb.to_global(curb.get_aabb().position).y
	var reading := "steps bounds %s, %.1f%% of frame; rail %.2f m, curb %.2f m" % [
		bounds, 100.0 * share, rail_top, curb_bottom]
	print(reading)
	_check(share >= 0.05 and share <= 0.10 and bounds.end.x < 768 and rail_top < curb_bottom, reading)


func _check_and_report_samples(dome: Node3D, camera: Camera3D, samples: Dictionary, on: Image, down: Image,
		page_red := 0) -> void:
	var origin := camera.global_position
	var lamp: Vector3 = dome.get_node("Desk/Lamp/Shade/Key").global_position
	var meshes := dome.find_children("*", "MeshInstance3D", true, false)
	for label: String in samples:
		for pixel: Vector2i in samples[label]:
			var ray := camera.project_ray_normal(pixel)
			var nearest := INF
			var hit_part: MeshInstance3D
			for part: MeshInstance3D in meshes:
				if part.name != "StarField":
					var distance := _hit_distance(part, origin, ray)
					if distance < nearest:
						nearest = distance
						hit_part = part
			var hit := origin + nearest * ray
			var metres := Vector2(hit.x, hit.z).distance_to(Vector2(lamp.x, lamp.z))
			var distance := "sky" if is_inf(nearest) else "%.2f m" % metres
			var part_name := "Sky"
			if hit_part != null:
				part_name = str(dome.get_path_to(hit_part))
				if hit_part.layers & dome.get_script().SLIT_RIM_LAYER:
					part_name = "Slit iron frame"
				elif label.begins_with("Roof member") and part_name.begins_with("Roof/@"):
					part_name = "Roof rafter"
			var radius := 12 if label == "Ledger" else (1 if label.begins_with("Roof member") else 5)
			var rgb := _median_rgb(on, pixel, radius)
			if label == "Warm wall" or label.begins_with("Cool"):
				_check(metres >= 3.0, "wall sample at %s is at least 3 m from the lamp" % pixel)
				var band := Vector2(0.15, 0.30) if metres < 4.0 else (
					Vector2(0.10, 0.20) if metres <= 5.0 else Vector2(0.08, 0.18))
				_check_share("wall red at %s (%s)" % [pixel, distance], rgb.x, page_red, band.x, band.y)
			if label == "Slit iron":
				_check(part_name == "Slit iron frame", "slit sample at %s lands on the iron frame: %s" % [pixel, part_name])
			print("SAMPLE | %s | %s | %s | %s | %s | %s |" % [
				label, pixel, part_name, distance, rgb,
				"—" if on == down else str(_median_rgb(down, pixel, radius))])


func _red_share(frame: Image, point: Vector2i, reference: int, low: float, high: float) -> void:
	_check_share("red at %s" % point, _median_rgb(frame, point).x, reference, low, high)


func _member_share(frame: Image, member: Vector2i, sheet: Vector2i, low: float, high: float) -> void:
	_check_share("roof member at %s" % member, _median_rgb(frame, member, 1).x,
		_median_rgb(frame, sheet, 1).x, low, high)


func _wall_contrast(frame: Image, first: Vector2i, second: Vector2i, minimum: float) -> void:
	var a := _median_rgb(frame, first).x
	var b := _median_rgb(frame, second).x
	_check_share("wall contrast at %s / %s" % [first, second], absi(a - b), maxi(a, b), minimum, 1.0)


func _load_still(directory: String, label: String) -> Image:
	var still := Image.load_from_file(directory.path_join(label + ".png"))
	var native := still != null and still.get_size() == Vector2i(1920, 1080)
	_check(native, "%s is a native 1920×1080 still" % label)
	return still if native else null


func _median_rgb(frame: Image, point: Vector2i, radius := 5) -> Vector3i:
	var red := PackedInt32Array()
	var green := PackedInt32Array()
	var blue := PackedInt32Array()
	for y in range(point.y - radius, point.y + radius + 1):
		for x in range(point.x - radius, point.x + radius + 1):
			var pixel := frame.get_pixel(x, y)
			red.append(pixel.r8)
			green.append(pixel.g8)
			blue.append(pixel.b8)
	red.sort()
	green.sort()
	blue.sort()
	var middle := red.size() >> 1
	return Vector3i(red[middle], green[middle], blue[middle])


func _blue_share(frame: Image, point: Vector2i, sky: int, low: float, high: float) -> void:
	_check_share("blue at %s" % point, _median_rgb(frame, point).z, sky, low, high)


func _check_share(label: String, level: int, reference: int, low: float, high: float) -> void:
	var share := float(level) / maxi(reference, 1)
	var reading := "%s is %.1f%% (%d/%d), expected %.0f–%.0f%%" % [
		label, share * 100, level, reference, low * 100, high * 100]
	print(reading)
	_check(reference > 0 and share >= low and share <= high, reading)


func _slit_shadow(dome: Node3D, light: SpotLight3D) -> void:
	var scope := dome.get_node("Telescope")
	var eye := light.global_position
	var casts_on_room := false
	var cone := cos(deg_to_rad(light.spot_angle))
	for mesh: MeshInstance3D in scope.find_children("*", "MeshInstance3D", true, false):
		if mesh.layers & light.shadow_caster_mask == 0:
			continue
		var faces := mesh.mesh.get_faces()
		for index in range(0, faces.size(), 51):
			var point := mesh.to_global(faces[index])
			var ray := eye.direction_to(point)
			if ray.dot(-light.global_basis.z) <= cone:
				continue
			var distance := eye.distance_to(point) + 0.001
			if distance < light.spot_range and _blocked(dome.get_node("Room"), eye + ray * distance,
					ray, light.spot_range - distance):
				casts_on_room = true
				break
		if casts_on_room:
			break
	_check(casts_on_room and light.shadow_enabled and light.shadow_opacity > 0.0,
		"%s has a direct ray onto the room that is shadowed by a telescope member" % light.name)
	for roof_part: MeshInstance3D in dome.get_node("Roof").find_children("*", "MeshInstance3D", true, false):
		if roof_part.layers & light.shadow_caster_mask != 0:
			_check(false, "%s excludes the roof from hard slit shadows" % light.name)
			break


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
	if part.get_aabb().intersects_ray(local_origin, local_direction) == null:
		return INF
	var hit := part.mesh.generate_triangle_mesh().intersect_ray(local_origin, local_direction)
	return INF if hit.is_empty() else origin.distance_to(part.to_global(hit.position))


func _is_test_only_diff(paths: PackedStringArray) -> bool:
	for path in paths:
		if "tests" not in path.get_base_dir().split("/"):
			return false
	return true


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)
