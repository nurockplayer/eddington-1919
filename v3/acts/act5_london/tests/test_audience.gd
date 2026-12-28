extends SceneTree

const HALL := preload("../scenes/burlington_hall.tscn")
const MASK_SIZE := Vector2i(96, 96)

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920, 1080)
	var hall := HALL.instantiate()
	root.add_child(hall)
	var audience := hall.get_node_or_null("Audience")
	if audience == null:
		printerr("FAIL: the hall has no baked seated audience")
		quit(1)
		return
	var camera := hall.get_node("Seat") as Camera3D
	var figures: Array = audience.figures
	var sizes := {}
	for figure: Dictionary in figures:
		var height := camera.unproject_position(figure.chin).y - camera.unproject_position(figure.crown).y
		if not sizes.has(figure.row):
			sizes[figure.row] = []
		sizes[figure.row].append(height)

	_expect(figures.size() == 41 and sizes.size() == 6, "41 figures across six occupied rows")
	for row in range(1, 7):
		var heights: Array = sizes[row]
		print("Audience row %d (front to back): %.1f–%.1f px" % [row, heights.min(), heights.max()])
	_expect(sizes[6].min() >= 90.0 and sizes[1].min() >= 45.0, "nearest and farthest head heights")

	var silhouettes := {}
	var hairstyles := {}
	var bald := false
	var batches := 0
	var triangles := 0
	for batch: MultiMeshInstance3D in audience.get_children():
		var multimesh := batch.multimesh
		var mesh := multimesh.mesh
		batches += mesh.get_surface_count()
		var arrays := mesh.surface_get_arrays(0)
		triangles += (arrays[Mesh.ARRAY_INDEX].size() / 3) * multimesh.instance_count
		if batch.name.begins_with("near_"):
			silhouettes[_mask_hash(arrays, false)] = true
			var hair := _mask_hash(arrays, true)
			if hair.is_empty():
				bald = true
			else:
				hairstyles[hair] = true

	print("Audience geometry: %d batches, %d triangles, %d silhouettes, %d hair masks, bald %s" %
		[batches, triangles, silhouettes.size(), hairstyles.size(), bald])
	_expect(batches <= 12 and triangles <= 120000, "static draw and triangle budget")
	_expect(silhouettes.size() >= 6 and hairstyles.size() >= 3 and bald, "diverse rear alpha masks")

	var nearest: Dictionary = figures.filter(func(figure: Dictionary) -> bool:
		return figure.row == 6 and figure.inner and figure.right)[0]
	_expect(hall.meter_points["nearest head"].is_equal_approx(nearest.rim), "nearest rim comes from its instance")
	print("Act 5 audience: %d failures" % _failed)
	quit(1 if _failed else 0)


func _mask_hash(arrays: Array, hair_only: bool) -> String:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var regions: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var mask := PackedByteArray()
	mask.resize(MASK_SIZE.x * MASK_SIZE.y)
	for triangle in range(0, indices.size(), 3):
		if hair_only and absf(regions[indices[triangle]].x - 0.25) > 0.01:
			continue
		var a := _mask_point(vertices[indices[triangle]])
		var b := _mask_point(vertices[indices[triangle + 1]])
		var c := _mask_point(vertices[indices[triangle + 2]])
		for y in range(maxi(0, floori(minf(a.y, minf(b.y, c.y)))),
				mini(MASK_SIZE.y, ceili(maxf(a.y, maxf(b.y, c.y))))):
			for x in range(maxi(0, floori(minf(a.x, minf(b.x, c.x)))),
					mini(MASK_SIZE.x, ceili(maxf(a.x, maxf(b.x, c.x))))):
				var p := Vector2(x + 0.5, y + 0.5)
				var ab := (b - a).cross(p - a)
				var bc := (c - b).cross(p - b)
				var ca := (a - c).cross(p - c)
				if minf(ab, minf(bc, ca)) > 0.0 or maxf(ab, maxf(bc, ca)) < 0.0:
					mask[y * MASK_SIZE.x + x] = 255
	if not mask.has(255):
		return ""
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(mask)
	return hash.finish().hex_encode()


func _mask_point(vertex: Vector3) -> Vector2:
	return Vector2((vertex.x + 0.36) / 0.72, (1.62 - vertex.y) / 0.72) * Vector2(MASK_SIZE)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed += 1
		printerr("FAIL: " + message)
