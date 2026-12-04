extends SceneTree

const PLATES := "res://slice3d/assets/plates/"
const SCENES := "res://slice3d/scenes/"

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


func pair(values: Array) -> Vector2:
	return Vector2(values[0], values[1])


func run() -> void:
	var fixture: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLATES + "principe_oxford.json"))
	if check(fixture is Dictionary, "registration JSON loads"):
		var calibration: Dictionary = fixture.calibration
		var star: Dictionary = fixture.star_a
		var star_index := int(star.index)
		var reference := pair(fixture.reference_centroids_px[star_index])
		var eclipse := pair(fixture.eclipse_centroids_px[star_index])
		var axis := pair(star.radial_axis_xy)
		var shift := eclipse - reference
		var from_sun := reference - pair(calibration.solar_center_px)
		check(fixture.reference_centroids_px.size() == 12 and fixture.eclipse_centroids_px.size() == 12
			and star.index == 0 and from_sun.normalized().is_equal_approx(axis)
			and is_equal_approx(from_sun.length() / calibration.solar_radius_px, star.distance_solar_radii),
			"both fields register Star A at index zero against the solar centre")
		check(absf(shift.cross(axis)) < 0.0001 and shift.dot(axis) > 0.0,
			"Star A moves along its radial axis, outward")
		var limb: float = shift.dot(axis) * star.distance_solar_radii / calibration.px_per_local_arcsec
		var graduation: float = calibration.graduation_px * star.distance_solar_radii / calibration.px_per_local_arcsec
		check(absf(limb - 1.75) <= graduation, "Star A gives 1.75 arcsec at the limb within one graduation")
		var centre_steps := roundi(shift.dot(axis) / calibration.graduation_px)
		check_eyepiece(calibration.plate_span_px, calibration.graduation_px, centre_steps - 8)

	for file in ["oxford.png", "principe.png"]:
		var path: String = PLATES + file
		if check(ResourceLoader.exists(path), "%s is imported" % file):
			var texture := load(path) as Texture2D
			var density := texture.get_image()
			check(density.has_mipmaps(), "%s has mipmaps" % file)
			if file == "principe.png" and fixture is Dictionary:
				var scale: float = float(density.get_width()) / fixture.calibration.plate_span_px
				var centre := pair(fixture.calibration.solar_center_px) * scale
				var radius: float = (fixture.calibration.solar_radius_px - 0.5) * scale
				var pale := density.get_pixelv(Vector2i(centre))
				var uniform := true
				for y in range(int(centre.y - radius), ceili(centre.y + radius)):
					for x in range(int(centre.x - radius), ceili(centre.x + radius)):
						if Vector2(x + 0.5, y + 0.5).distance_squared_to(centre) < radius * radius:
							uniform = uniform and density.get_pixel(x, y) == pale
				check(uniform and pale.r > density.get_pixel(int(centre.x + radius + 2.0 * scale), int(centre.y)).r,
					"the eclipse disc is uniformly pale against a darker corona")

	if check(ResourceLoader.exists(SCENES + "glass_plate.tscn")
			and ResourceLoader.exists(SCENES + "opal_tray.tscn"), "plate and tray scenes load"):
		await check_seating()
	print("Plate checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)


func check_eyepiece(span: float, division: float, starting_steps: int) -> void:
	var bench := (load(SCENES + "bench.tscn") as PackedScene).instantiate()
	root.add_child(bench)
	var reticle := bench.get_node("Rig/Camera3D/OpticalComparison/Reticle") as MeshInstance3D
	var field := reticle.material_override as ShaderMaterial
	var radius_px: float = field.get_shader_parameter("field_radius") * 1080.0
	var radius_uv: float = field.get_shader_parameter("field_radius_uv")
	var px_per_division := division * radius_px / (span * radius_uv)
	check(px_per_division >= 1.5 and px_per_division <= 2.0, "one drum division spans 1.5–2 native pixels")
	var instrument := bench.get_node("Attachments/ComparatorBase/Comparator")
	check(instrument.get("setting_steps") == starting_steps,
		"Star A starts exactly eight drum divisions off")
	bench.free()


func check_seating() -> void:
	var tray = load(SCENES + "opal_tray.tscn").instantiate()
	var plate = load(SCENES + "glass_plate.tscn").instantiate()
	var grip := Node3D.new()
	root.add_child(tray)
	root.add_child(plate)
	root.add_child(grip)
	plate.position.z = 0.24
	grip.position = Vector3(0.02, 0.06, 0.22)
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	for target: Area3D in [plate.get_node("EdgePick"), tray.get_node("TrayPick")]:
		var end := target.global_position
		var ray := PhysicsRayQueryParameters3D.create(end + Vector3.UP * 0.1, end - Vector3.UP * 0.01)
		ray.collide_with_areas = true
		check(space.intersect_ray(ray).get("collider") == target, "%s responds to a ray pick" % target.name)
	var glass := plate.get_node("Glass") as MeshInstance3D
	var bounds := glass.mesh.get_aabb()
	var error := (bounds.size - Vector3(0.160, 0.002, 0.160)).abs()
	check(error.x <= 0.001 and error.y <= 0.001 and error.z <= 0.001, "glass mesh envelope is 160 × 160 × 2 mm")
	var signals: Array[Node3D] = []
	plate.connect("picked_up", func(item: Node3D) -> void: signals.append(item))
	tray.connect("seated", func(item: Node3D) -> void: signals.append(item))
	await plate.pick_up(grip).finished
	check(plate.get_parent() == grip and signals == [plate], "pick-up moves the plate to the grip and identifies it")
	await tray.seat(plate).finished
	var seated_bounds: AABB = glass.transform * bounds
	seated_bounds = plate.transform * seated_bounds
	var bed := tray.get_node("Bed") as MeshInstance3D
	var left := tray.get_node("LeftGuide") as MeshInstance3D
	var right := tray.get_node("RightGuide") as MeshInstance3D
	var back := tray.get_node("BackStop") as MeshInstance3D
	check(seated_bounds.position.x >= (left.transform * left.mesh.get_aabb()).end.x
		and seated_bounds.end.x <= (right.transform * right.mesh.get_aabb()).position.x
		and seated_bounds.position.z >= (back.transform * back.mesh.get_aabb()).end.z
		and seated_bounds.end.z <= (right.transform * right.mesh.get_aabb()).end.z
		and absf(seated_bounds.position.y - (bed.transform * bed.mesh.get_aabb()).end.y) <= 0.001,
		"seated glass rests on the opal bed inside the guides")
	check(tray.get_seated_plate() == plate and signals == [plate, plate],
		"seat identifies the actual mounted plate")

	var bench := (load(SCENES + "bench.tscn") as PackedScene).instantiate()
	root.add_child(bench)
	var bench_camera := bench.get_node("Rig/Camera3D") as Camera3D
	var camera := Camera3D.new()
	camera.transform = bench_camera.global_transform
	camera.fov = bench_camera.fov
	bench.free()
	root.add_child(camera)
	var edge := plate.get_node("EdgePick") as Area3D
	var pixel := camera.unproject_position(plate.to_global(Vector3(0, 0.0005, 0.079)))
	await physics_frame
	var origin := camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(pixel) * 5.0)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	var hit := space.intersect_ray(ray).get("collider") as Area3D
	check(root.get_visible_rect().has_point(pixel) and hit == edge,
		"the Bench camera picks the visible edge of a seated plate (hit %s)" % hit)
	await plate.pick_up(grip).finished
	check(plate.get_parent() == grip and tray.get_seated_plate() == null
		and plate.glass_face.get_shader_parameter("backlight") == 0.0,
		"lifting the seated plate empties the tray and turns off the backlight")

	var seats: Array[Node3D] = []
	tray.seated.connect(func(item: Node3D) -> void: seats.append(item))
	tray.seat(plate)
	await create_timer(0.52).timeout
	await plate.pick_up(grip).finished
	check(plate.get_parent() == grip and plate.transform.is_equal_approx(Transform3D.IDENTITY),
		"lifting mid-slide leaves the plate in the grip")
	check(tray.get_seated_plate() == null and plate.glass_face.get_shader_parameter("backlight") == 0.0
		and seats.is_empty(),
		"the interrupted slide never lights the plate or emits seated")
	await tray.seat(plate).finished
	check(tray.get_seated_plate() == plate and plate.glass_face.get_shader_parameter("backlight") > 0.0
		and seats == [plate], "seating again lights the plate and emits seated exactly once")
	camera.free()
