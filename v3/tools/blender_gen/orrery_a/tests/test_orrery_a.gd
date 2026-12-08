extends SceneTree

const MODEL := "res://v3/assets/models/orrery_a.glb"
const SCENE := preload("res://v3/tools/blender_gen/orrery_a/orrery_a.tscn")
const MOVING_PARTS := ["crank", "gear", "mercury_arm", "perihelion_ring"]
# Fixed silhouettes from the accepted 4db7601a stills, cropped to (520, 360)–(1400, 740).
# White covers the visible silver face and edge, with holes at occlusions, blued-steel
# screws and crank hardware. The still under test never selects its own silver pixels.
const SILVER_MASK_ORIGIN := Vector2i(520, 360)
const ARM_SILVER_MASK := preload("arm_length_silver_mask.png")
const QUARTER_SILVER_MASK := preload("three_quarter_silver_mask.png")


func _initialize() -> void:
	call_deferred("_check_model")


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _check_model() -> void:
	for washed_out: Vector3 in [Vector3(228, 227, 194), Vector3(236, 220, 194)]:
		if _is_polished_sun(washed_out, 55.0):
			_fail("The washed-out Sun highlight fixture %s should fail" % washed_out)
			return
		print("PASS: washed-out Sun highlight fixture %s rejected" % washed_out)

	if not _check_deck_albedo():
		return

	var model := SCENE.instantiate() as Node3D
	root.add_child(model)
	var dial := model.get_node("Silvered degree dial") as MeshInstance3D
	if not dial.get_surface_override_material(1) is ShaderMaterial:
		_fail("Missing the dial's distance-fade material")
		return
	if not await _check_dial_fade(model, dial):
		return
	for part: String in MOVING_PARTS:
		if not model.find_child(part, true, false) is Node3D:
			_fail("Missing moving node: " + part)
			return

	var bounds := AABB()
	var triangles := 0
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_bounds: AABB = instance.global_transform * instance.get_aabb()
		bounds = mesh_bounds if triangles == 0 else bounds.merge(mesh_bounds)
		triangles += instance.mesh.get_faces().size() / 3

	var width := maxf(bounds.size.x, bounds.size.z)
	if width < 0.3 or width > 0.8:
		_fail("Expected a 0.3–0.8 m tabletop model, got %.3f m" % width)
		return
	if triangles == 0 or triangles > 300000:
		_fail("Triangle count outside budget: %d" % triangles)
		return

	print("PASS: 4 moving nodes, %.3f m across, %d triangles" % [width, triangles])
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var arm_ok := _check_stage_still(args[0])
		var quarter_ok := true
		if args.size() > 1:
			var quarter := _load_still(args[1])
			if quarter == null:
				return
			var silver_ok := _check_silver(quarter, Rect2i(846, 644, 8, 4), Rect2i(846, 658, 8, 3),
					Rect2i(790, 638, 11, 9), QUARTER_SILVER_MASK)
			var sun_ok := _check_sun(quarter, Vector2i(970, 429), 30)
			var brass_ok := _check_brass(quarter, Rect2i(825, 436, 8, 8), Rect2i(1240, 477, 9, 5), [])
			var plinth_ok := _check_plinth(quarter, Rect2i(805, 726, 18, 15), 107.0)
			quarter_ok = silver_ok and sun_ok and brass_ok and plinth_ok
		quit(0 if arm_ok and quarter_ok else 1)
		return
	quit()


func _check_dial_fade(model: Node3D, dial: MeshInstance3D) -> bool:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1024, 1024)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.remove_child(model)
	root.add_child(viewport)
	viewport.add_child(model)
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if instance != dial:
			instance.visible = false

	var camera := Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.01
	camera.far = 20.0
	viewport.add_child(camera)
	camera.make_current()
	var light := DirectionalLight3D.new()
	light.rotation_degrees.x = 45.0
	light.shadow_enabled = false
	viewport.add_child(light)
	var target := dial.global_transform * dial.get_aabb().get_center()
	var direction_up := [
		[Vector3(0, 1, 0), Vector3(0, 0, -1)],
		[Vector3(0, 0.866, 0.5), Vector3(0, 1, 0)],
	]
	var original := dial.get_surface_override_material(1) as ShaderMaterial
	var neutral := original.duplicate() as ShaderMaterial
	var flat := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	flat.fill(Color(0.69, 0.69, 0.69, 1.0))
	var flat_roughness := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	flat_roughness.fill(Color(0.0, 0.32, 0.0, 1.0))
	var flat_normal := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	flat_normal.fill(Color(0.5, 0.5, 1.0, 1.0))
	neutral.set_shader_parameter("engraving", ImageTexture.create_from_image(flat))
	neutral.set_shader_parameter("cut_roughness", ImageTexture.create_from_image(flat_roughness))
	neutral.set_shader_parameter("cut_normal", ImageTexture.create_from_image(flat_normal))

	for pose: Array in direction_up:
		var direction: Vector3 = pose[0]
		var up: Vector3 = pose[1]
		var near_actual := await _render_dial(viewport, camera, target, direction, up, 0.45, dial, original)
		var near_neutral := await _render_dial(viewport, camera, target, direction, up, 0.45, dial, neutral)
		var far_actual := await _render_dial(viewport, camera, target, direction, up, 1.2, dial, original)
		var far_neutral := await _render_dial(viewport, camera, target, direction, up, 1.2, dial, neutral)
		var near_delta := _max_image_delta(near_actual, near_neutral)
		var far_delta := _max_image_delta(far_actual, far_neutral)
		if near_delta < 4.0 or far_delta > 2.0:
			_fail("Dial fade failed at %s angle: near detail delta %.1f, far delta %.1f" % [
				"head-on" if direction.z == 0.0 else "oblique", near_delta, far_delta])
			viewport.queue_free()
			return false
		print("PASS: dial engraving fades at %s angle (near %.1f, far %.1f)" % [
			"head-on" if direction.z == 0.0 else "oblique", near_delta, far_delta])

	dial.set_surface_override_material(1, original)
	viewport.remove_child(model)
	root.remove_child(viewport)
	viewport.queue_free()
	root.add_child(model)
	return true


func _render_dial(viewport: SubViewport, camera: Camera3D, target: Vector3,
		direction: Vector3, up: Vector3, distance: float, dial: MeshInstance3D,
		material: ShaderMaterial) -> Image:
	camera.position = target + direction * distance
	camera.look_at(target, up)
	dial.set_surface_override_material(1, material)
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _max_image_delta(left: Image, right: Image) -> float:
	var largest := 0.0
	var a := left.get_data()
	var b := right.get_data()
	for i in range(0, a.size(), 4):
		largest = maxf(largest, maxf(absf(float(a[i]) - b[i]), maxf(absf(float(a[i + 1]) - b[i + 1]), absf(float(a[i + 2]) - b[i + 2]))))
	return largest


func _check_deck_albedo() -> bool:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(MODEL, state) != OK:
		_fail("Could not read the orrery GLB")
		return false
	var gltf := state.get_json()
	for source: Dictionary in gltf["images"]:
		if source["name"] != "Polished dark hardwood-albedo":
			continue
		var view: Dictionary = gltf["bufferViews"][source["bufferView"]]
		var offset: int = view["byteOffset"]
		var image := Image.new()
		if image.load_png_from_buffer(state.get_buffers()[view["buffer"]].slice(
				offset, offset + int(view["byteLength"]))) != OK:
			_fail("Could not decode the hardwood albedo")
			return false
		image.convert(Image.FORMAT_RGB8)
		var pixels := image.get_data()
		var total := Vector3.ZERO
		var red_min := 255
		var red_max := 0
		for i in range(0, pixels.size(), 3):
			total += Vector3(pixels[i], pixels[i + 1], pixels[i + 2])
			red_min = mini(red_min, pixels[i])
			red_max = maxi(red_max, pixels[i])
		var mean := total / (pixels.size() / 3.0)
		var spread := maxf(mean.x - red_min, red_max - mean.x)
		# These are pre-tonemap sRGB texels. The stage still has its own RGB bounds.
		if mean.x < 58.0 or mean.x > 64.0 or mean.x - mean.z < 15.0 \
				or mean.x - mean.z > 21.0 or spread > 9.0:
			_fail("Hardwood albedo mean %s, red spread %.1f" % [mean, spread])
			return false
		print("PASS: hardwood albedo mean %s, red spread %.1f" % [mean, spread])
		return true
	_fail("Missing hardwood albedo in the orrery GLB")
	return false


func _load_still(path: String) -> Image:
	var image := Image.load_from_file(path)
	if image == null or image.get_size() != Vector2i(1920, 1080):
		_fail("Expected a 1920×1080 still from the hero stage: " + path)
		return null
	return image


func _check_stage_still(path: String) -> bool:
	var image := _load_still(path)
	if image == null:
		return false

	# Interior patches of the stationary, unmarked arm's-length pose, in sRGB levels.
	var sun_ok := _check_sun(image, Vector2i(963, 417), 34)
	var sun_lit := _mean_rgb(image, Rect2i(947, 397, 7, 7))
	var sun_body := _mean_rgb(image, Rect2i(960, 416, 13, 13))
	var polished_ok := _is_polished_sun(sun_lit, sun_body.x)
	print("%s: #1 Sun highlight %s, body R %.1f" % [
		"PASS" if polished_ok else "FAIL", sun_lit.round(), sun_body.x])

	var brass_ok := _check_brass(image, Rect2i(806, 453, 8, 8), Rect2i(1356, 490, 9, 5),
			[Rect2i(584, 662, 12, 60), Rect2i(1081, 745, 15, 79),
			Rect2i(776, 429, 8, 54), Rect2i(1277, 521, 16, 29)])
	var silver_ok := _check_silver(image, Rect2i(693, 661, 8, 4), Rect2i(691, 687, 8, 4),
			Rect2i(612, 607, 11, 9), ARM_SILVER_MASK)
	var plinth_ok := _check_plinth(image, Rect2i(851, 782, 18, 15), 93.0)

	var left := _mean_rgb(image, Rect2i(715, 866, 21, 30)).x
	var right := _mean_rgb(image, Rect2i(932, 901, 24, 29)).x
	var title := _red_percentile(image, PackedVector2Array([
		Vector2(752, 872), Vector2(919, 898), Vector2(915, 924), Vector2(747, 898)]))
	var subtitle := _red_percentile(image, PackedVector2Array([
		Vector2(739, 902), Vector2(915, 931), Vector2(911, 947), Vector2(735, 918)]))
	var plate_peak := 0.0
	var plate := PackedVector2Array([
		Vector2(708, 850), Vector2(974, 888), Vector2(966, 966), Vector2(683, 925)])
	for y in range(850, 966):
		for x in range(683, 974):
			if Geometry2D.is_point_in_polygon(Vector2(x, y), plate):
				var pixel := image.get_pixel(x, y)
				plate_peak = maxf(plate_peak, maxf(pixel.r, maxf(pixel.g, pixel.b)) * 255.0)
	var fall := absf(left - right)
	var contrast := minf(left, right) - maxf(title, subtitle)
	var plate_ok := minf(left, right) >= 90 and maxf(left, right) <= 150 \
			and fall >= 15 and contrast >= 50 and plate_peak <= 235
	print("%s: #5 plate face R %.1f / %.1f, fall %.1f, letter contrast %.1f, peak %.0f" % [
		"PASS" if plate_ok else "FAIL", left, right, fall, contrast, plate_peak])
	return sun_ok and polished_ok and brass_ok and silver_ok and plinth_ok and plate_ok


func _check_brass(image: Image, mercury: Rect2i, crank: Rect2i, posts: Array[Rect2i]) -> bool:
	var posts_red: Array[float] = []
	var black := _black_pixels(image, mercury) + _black_pixels(image, crank)
	var mercury_red := _mean_rgb(image, mercury).x
	var crank_red := _mean_rgb(image, crank).x
	var min_red := minf(mercury_red, crank_red)
	for patch: Rect2i in posts:
		var red := _mean_rgb(image, patch).x
		posts_red.append(red)
		min_red = minf(min_red, red)
		black += _black_pixels(image, patch)
	var ok := min_red >= 30.0 and black == 0
	print("%s: #1 posts R %s, Mercury R %.1f, crank R %.1f, black pixels %d" % [
		"PASS" if ok else "FAIL", posts_red, mercury_red, crank_red, black])
	return ok


func _check_plinth(image: Image, patch: Rect2i, accepted_red: float) -> bool:
	# The accepted rendered walnut has R 93 at arm's length and R 107 at three-quarter.
	var plinth := _mean_rgb(image, patch)
	var ok := absf(plinth.x - accepted_red) <= 10.0
	print("%s: #3 walnut plinth %s (R %.0f–%.0f)" % [
		"PASS" if ok else "FAIL", plinth.round(), accepted_red - 10.0, accepted_red + 10.0])
	return ok


func _is_polished_sun(highlight: Vector3, body_red: float) -> bool:
	# The accepted 4db7601a arm's-length still has a warm cap and darker gilt body.
	var highlight_delta := (highlight - Vector3(229, 204, 171)).abs()
	return highlight_delta[highlight_delta.max_axis_index()] <= 12.0 \
			and highlight.x - highlight.y >= 15.0 and body_red <= 70.0


func _check_sun(image: Image, center: Vector2i, radius: int) -> bool:
	var red_min := 255.0
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			if x * x + y * y <= radius * radius:
				red_min = minf(red_min, image.get_pixelv(center + Vector2i(x, y)).r * 255.0)
	var body := _mean_rgb(image, Rect2i(center, Vector2i(5, 5)))
	var ok := red_min >= 30.0 and body.x > body.y and body.y > body.z
	print("%s: #1 gilt Sun min R %.0f, body %s" % ["PASS" if ok else "FAIL", red_min, body.round()])
	return ok


func _check_silver(image: Image, face_patch: Rect2i, edge_patch: Rect2i, lamp_patch: Rect2i,
		coverage: Texture2D) -> bool:
	var face := _mean_rgb(image, face_patch)
	var edge := _mean_rgb(image, edge_patch)
	var delta := (face - edge).abs()
	var edge_gap := delta[delta.max_axis_index()]
	var lamp := _mean_rgb(image, lamp_patch)
	var mask := coverage.get_image()
	var blue_excess := -255
	for y in range(mask.get_height()):
		for x in range(mask.get_width()):
			if mask.get_pixel(x, y).r > 0.5:
				var pixel := image.get_pixelv(SILVER_MASK_ORIGIN + Vector2i(x, y))
				blue_excess = maxi(blue_excess, roundi((pixel.b - pixel.r) * 255.0))
	var ok := _is_lit_silver(face) and _is_lit_silver(lamp) and edge_gap <= 30.0 and blue_excess <= 6
	print("%s: #2 silver face %s, lamp-side %s, edge %s, gap %.1f, peak B − R %d" % [
		"PASS" if ok else "FAIL", face.round(), lamp.round(), edge.round(), edge_gap, blue_excess])
	return ok


func _is_lit_silver(rgb: Vector3) -> bool:
	var red_minus_blue := rgb.x - rgb.z
	return rgb.x >= 190.0 and rgb.x <= 225.0 and red_minus_blue >= -3.0 and red_minus_blue <= 12.0


func _mean_rgb(image: Image, patch: Rect2i) -> Vector3:
	var total := Vector3.ZERO
	for y in range(patch.position.y, patch.end.y):
		for x in range(patch.position.x, patch.end.x):
			var pixel := image.get_pixel(x, y)
			total += Vector3(pixel.r, pixel.g, pixel.b)
	return total * (255.0 / patch.get_area())


func _black_pixels(image: Image, patch: Rect2i) -> int:
	var count := 0
	for y in range(patch.position.y, patch.end.y):
		for x in range(patch.position.x, patch.end.x):
			if image.get_pixel(x, y) == Color.BLACK:
				count += 1
	return count


func _red_percentile(image: Image, region: PackedVector2Array) -> float:
	var reds := PackedFloat32Array()
	var bounds := Rect2(region[0], Vector2.ZERO)
	for corner: Vector2 in region:
		bounds = bounds.expand(corner)
	for y in range(int(bounds.position.y), int(bounds.end.y)):
		for x in range(int(bounds.position.x), int(bounds.end.x)):
			if Geometry2D.is_point_in_polygon(Vector2(x, y), region):
				reds.append(image.get_pixel(x, y).r * 255.0)
	reds.sort()
	return reds[reds.size() / 10]
