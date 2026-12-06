extends SceneTree

const MODEL := "res://v3/assets/models/orrery_a.glb"
const SCENE := preload("res://v3/tools/blender_gen/orrery_a/orrery_a.tscn")
const MOVING_PARTS := ["crank", "gear", "mercury_arm", "perihelion_ring"]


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
					[Rect2i(1316, 522, 8, 5), Rect2i(1000, 661, 8, 3)])
			var sun_ok := _check_sun(quarter, Vector2i(970, 429), 30)
			quarter_ok = silver_ok and sun_ok
		quit(0 if arm_ok and quarter_ok else 1)
		return
	quit()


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

	var posts: Array[float] = []
	var black := 0
	for patch: Rect2i in [Rect2i(584, 662, 12, 60), Rect2i(1081, 745, 15, 79),
			Rect2i(776, 429, 8, 54), Rect2i(1277, 521, 16, 29)]:
		posts.append(_mean_rgb(image, patch).x)
		black += _black_pixels(image, patch)
	var mercury := Rect2i(806, 453, 8, 8)
	var crank := Rect2i(1356, 490, 9, 5)
	var mercury_red := _mean_rgb(image, mercury).x
	var crank_red := _mean_rgb(image, crank).x
	black += _black_pixels(image, mercury) + _black_pixels(image, crank)
	var brass_ok: bool = posts.min() >= 30 and mercury_red >= 30 and crank_red >= 30 and black == 0
	print("%s: #1 posts R %s, Mercury R %.1f, crank R %.1f, black pixels %d" % [
		"PASS" if brass_ok else "FAIL", posts, mercury_red, crank_red, black])

	var silver_ok := _check_silver(image, Rect2i(693, 661, 8, 4), Rect2i(691, 687, 8, 4),
			[Rect2i(1339, 549, 10, 8), Rect2i(1200, 407, 8, 6), Rect2i(727, 699, 8, 3)])
	var lamp_silver := _mean_rgb(image, Rect2i(612, 607, 11, 9))
	var lamp_delta := lamp_silver.x - lamp_silver.z
	var lamp_silver_ok := lamp_delta >= -3.0 and lamp_delta <= 12.0
	print("%s: #2 lamp-side silver %s, R − B %.1f" % [
		"PASS" if lamp_silver_ok else "FAIL", lamp_silver.round(), lamp_delta])

	# The same lamp-side walnut patch is (93, 64, 41) in the accepted stage finish.
	var plinth := _mean_rgb(image, Rect2i(851, 782, 18, 15))
	var plinth_ok := absf(plinth.x - 93.0) <= 10.0
	print("%s: #3 walnut plinth %s (R 83–103)" % ["PASS" if plinth_ok else "FAIL", plinth.round()])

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
	return sun_ok and polished_ok and brass_ok and silver_ok and lamp_silver_ok and plinth_ok and plate_ok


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


func _check_silver(image: Image, face_patch: Rect2i, edge_patch: Rect2i, shadow: Array[Rect2i]) -> bool:
	var face := _mean_rgb(image, face_patch)
	var edge := _mean_rgb(image, edge_patch)
	var delta := (face - edge).abs()
	var edge_gap := delta[delta.max_axis_index()]
	var blue_excess := -255.0
	for patch: Rect2i in [face_patch, edge_patch] + shadow:
		for y in range(patch.position.y, patch.end.y):
			for x in range(patch.position.x, patch.end.x):
				var pixel := image.get_pixel(x, y)
				blue_excess = maxf(blue_excess, (pixel.b - pixel.r) * 255.0)
	var ok := face.x >= 190.0 and face.x <= 225.0 and face.x - face.z <= 12.0 \
			and face.x - face.z >= -3.0 and edge_gap <= 30.0 and blue_excess <= 6.0
	print("%s: #2 silver face %s, edge %s, gap %.1f, peak B − R %.1f" % [
		"PASS" if ok else "FAIL", face.round(), edge.round(), edge_gap, blue_excess])
	return ok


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
