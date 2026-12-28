extends SceneTree

const SCENE := preload("res://v3/journal/scenes/expedition_journal.tscn")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var viewport := SubViewport.new()
	root.add_child(viewport)
	for size in [Vector2i(1600, 900), Vector2i(1600, 1200), Vector2i(2133, 900)]:
		viewport.size = size
		var pixel_scale := 1.0 if size.y == 1200 else 1.2
		for locale in ["en", "zh_TW"]:
			var journal := SCENE.instantiate()
			journal.set_locale(locale)
			viewport.add_child(journal)
			await process_frame
			var camera: Camera3D = journal._camera
			var cover: Label3D = journal._cover
			var hinge: Node3D = journal._hinge
			var spine := hinge.get_node("Leather quarter") as MeshInstance3D
			var fore_edge := hinge.get_node("Leather fore edge") as MeshInstance3D
			var spine_x := spine.position.x + spine.get_aabb().position.x
			var fore_edge_x := fore_edge.position.x + fore_edge.get_aabb().end.x
			var button: Button = journal._action
			var rect := button.get_global_rect()
			var book_top := camera.unproject_position(
				journal._book.to_global(Vector3(0.20, journal.COVER_TOP, -0.143))).y
			_check(rect.size.y * pixel_scale < 80.0 and viewport.get_visible_rect().encloses(rect)
				and rect.end.y <= book_top,
				"%s %s Open button fits on one line above the book (%s, book top %.1f)" % [size, locale, rect, book_top])

			var ink := cover.get_aabb()
			var clearance := INF
			var right_clearance := INF
			for y in [ink.position.y, ink.end.y]:
				for x in [ink.position.x, ink.end.x]:
					var point := cover.transform * Vector3(x, y, 0)
					var pixel := camera.unproject_position(hinge.to_global(point))
					var left := camera.unproject_position(hinge.to_global(Vector3(spine_x, point.y, point.z)))
					var right := camera.unproject_position(hinge.to_global(Vector3(fore_edge_x, point.y, point.z)))
					clearance = minf(clearance, pixel.x - left.x)
					right_clearance = minf(right_clearance, right.x - pixel.x)
			_check(ink.size.x > 0.0 and clearance * pixel_scale >= 6.0 and right_clearance >= 0.0,
				"%s %s cover title fits the front board (spine %.1f px, fore edge %.1f px)" % [
					size, locale, clearance * pixel_scale, right_clearance * pixel_scale])
			journal.free()
	viewport.free()
	print("Journal closed layout: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(int(_failures > 0))


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)
