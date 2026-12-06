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
		_check_stage_still(args[0])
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


func _check_stage_still(path: String) -> void:
	var image := Image.load_from_file(path)
	if image == null or image.get_size() != Vector2i(1920, 1080):
		_fail("Expected the 1920×1080 arm_length.png from the hero stage: " + path)
		return

	# Interior patches of the stationary, unmarked arm's-length pose, in sRGB levels.
	var sun_lit := _mean_rgb(image, Rect2i(947, 397, 7, 7))
	var sun_body := _mean_rgb(image, Rect2i(960, 416, 13, 13))
	var posts: Array[float] = []
	var black := 0
	for patch: Rect2i in [Rect2i(584, 662, 12, 60), Rect2i(1081, 745, 15, 79),
			Rect2i(776, 429, 8, 54), Rect2i(1277, 521, 16, 29)]:
		posts.append(_mean_rgb(image, patch).x)
		black += _black_pixels(image, patch)
	black += _black_pixels(image, Rect2i(945, 391, 36, 46))
	var delta := (sun_lit - Vector3(160, 125, 69)).abs()
	var brass_ok: bool = delta[delta.max_axis_index()] <= 25 and sun_body.x >= 35 and sun_body.x <= 70 \
			and sun_body.x > sun_body.z and posts.min() >= 30 and black == 0
	print("%s: #1 Sun lit %s, body %s, posts R %s, black brass pixels %d" % [
		"PASS" if brass_ok else "FAIL", sun_lit.round(), sun_body.round(), posts, black])

	var silver := _mean_rgb(image, Rect2i(612, 607, 11, 9))
	var silver_ok := silver.x - silver.z <= 20
	print("%s: #2 lit silver %s, R − B %.1f" % [
		"PASS" if silver_ok else "FAIL", silver.round(), silver.x - silver.z])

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
	quit(0 if brass_ok and silver_ok and plate_ok else 1)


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
