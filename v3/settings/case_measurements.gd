extends RefCounted

const PLATES := ["Master", "Ambience", "Foley", "Language", "Reduced Motion", "Caption Scale"]
const TITLES := ["Master", "Music", "SFX", "Language", "ReducedMotion", "TextScale"]
const CONTROLS := ["Master", "Ambience", "Foley", "Language", "ReducedMotion", "TextScale"]
const DETENTS := [[], [], [], ["EN", "日本語", "繁中", "한국어"], ["Off", "On"],
	["SmallScale", "NormalScale", "LargeScale"]]


static func bounds(camera: Camera3D, part: Node3D, box: AABB) -> Rect2:
	var projected := Rect2(camera.unproject_position(part.to_global(box.position)), Vector2.ZERO)
	for i in range(1, 8):
		projected = projected.expand(camera.unproject_position(part.to_global(box.get_endpoint(i))))
	return projected


static func face(mesh: MeshInstance3D) -> AABB:
	var box := mesh.get_aabb()
	box.position.y = box.end.y
	box.size.y = 0.0
	return box


static func glyph_bounds(camera: Camera3D, label: Label3D) -> Rect2:
	return bounds(camera, label, glyph_box(label))


static func glyph_box(label: Label3D) -> AABB:
	var line := TextLine.new()
	line.add_string(label.text, label.font, label.font_size)
	var server := TextServerManager.get_primary_interface()
	var rid := line.get_rid()
	var pen := Vector2(-server.shaped_text_get_width(rid) / 2.0,
		server.shaped_text_get_ascent(rid) - server.shaped_text_get_size(rid).y / 2.0)
	var ink := Rect2()
	for glyph in server.shaped_text_get_glyphs(rid):
		var size := Vector2i(glyph.font_size, 0)
		var extent := server.font_get_glyph_size(glyph.font_rid, size, glyph.index)
		var offset := server.font_get_glyph_offset(glyph.font_rid, size, glyph.index) + Vector2(glyph.offset)
		for repeat in glyph.repeat:
			if extent != Vector2.ZERO:
				var quad := Rect2(pen + offset, extent)
				ink = ink.merge(quad) if ink.has_area() else quad
			pen.x += glyph.advance
	var box := AABB(Vector3(ink.position.x, -ink.end.y, 0), Vector3(ink.size.x, ink.size.y, 0))
	return AABB(box.position * label.pixel_size, box.size * label.pixel_size)


static func edge_gap(outer: Rect2, inner: Rect2) -> float:
	return minf(minf(inner.position.x - outer.position.x, outer.end.x - inner.end.x),
		minf(inner.position.y - outer.position.y, outer.end.y - inner.end.y))


static func control_outlines(camera: Camera3D, instrument: Node3D, index: int) -> Array[PackedVector2Array]:
	var name: String = CONTROLS[index]
	var parts := instrument.get_node(name).get_children()
	parts.append(instrument.get_node(name + "Rim"))
	if index < 3:
		var scale_name := "Silvered 270 degree scale" + ("" if index == 0 else ".%03d" % index)
		parts.append(instrument.get_node(scale_name.validate_node_name()))
	var outlines: Array[PackedVector2Array] = []
	for part: MeshInstance3D in parts:
		var points := PackedVector2Array()
		for vertex in part.mesh.get_faces():
			points.append(camera.unproject_position(part.to_global(vertex)))
		outlines.append(Geometry2D.convex_hull(points))
	return outlines


static func label_gap(plate: Rect2, ink: Rect2, outlines: Array[PackedVector2Array]) -> float:
	var gap := edge_gap(plate, ink)
	var corners := PackedVector2Array([ink.position, Vector2(ink.end.x, ink.position.y),
		ink.end, Vector2(ink.position.x, ink.end.y)])
	for outline in outlines:
		if not Geometry2D.intersect_polygons(corners, outline).is_empty():
			return -1.0
		for i in range(outline.size() - 1):
			var vertex := outline[i]
			var on_ink := vertex.clamp(ink.position, ink.end)
			gap = minf(gap, vertex.distance_to(on_ink))
			for corner in corners:
				var nearest := Geometry2D.get_closest_point_to_segment(corner, vertex, outline[i + 1])
				gap = minf(gap, corner.distance_to(nearest))
	return gap
