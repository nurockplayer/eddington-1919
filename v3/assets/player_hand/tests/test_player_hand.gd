extends SceneTree

const HAND := "res://v3/assets/player_hand/player_hand.tscn"
const SIZE := Vector2i(1920, 1080)
const ACTS := [
	["res://v3/acts/act2_voyage/scenes/voyage_cabin.tscn", "Cabin/Camera3D"],
	["res://v3/acts/act4_darkroom/scenes/darkroom_room.tscn", "BenchMount/Bench/Rig/Camera3D"],
	["res://v3/acts/act5_london/scenes/burlington_hall.tscn", "Seat"],
]

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for index in ACTS.size():
		var viewport := SubViewport.new()
		viewport.size = SIZE
		viewport.own_world_3d = true
		root.add_child(viewport)
		var act: Node3D = load(ACTS[index][0]).instantiate()
		viewport.add_child(act)
		await process_frame
		var camera := act.get_node(ACTS[index][1]) as Camera3D
		var shared: Array[Node] = []
		var other: Array[Node] = []
		for node in act.find_children("*", "Node3D", true, false):
			if node.scene_file_path == HAND:
				shared.append(node)
			elif node.scene_file_path.get_file() in ["grip.glb", "resting_hand.glb"]:
				other.append(node)
		for mesh in act.find_children("*", "MeshInstance3D", true, false):
			var name_lower := String(mesh.name).to_lower()
			if ("hand" in name_lower or "forearm" in name_lower) and not shared.any(
					func(hand: Node) -> bool: return hand.is_ancestor_of(mesh)):
				other.append(mesh)
		var label := "Act %d" % [2, 4, 5][index]
		_expect(shared.size() == 1, label + " instances the one shared hand scene")
		_expect(other.is_empty(), label + " contains no separate hand mesh")
		if shared.size() == 1:
			var sleeve := shared[0].find_child("CoatSleeve", true, false) as MeshInstance3D
			_expect(_reaches_edge(camera, sleeve), label + " sleeve crosses the gameplay frame")
			if index == 0:
				act.get_node("HUD/Controls/ChartAction").pressed.emit()
				camera.look_at(camera.get_parent().to_global(Vector3(-0.03, 1.085, 0.01)),
					camera.get_parent().global_basis.y)
				camera.fov = 45.0
				_expect(_reaches_edge(camera, sleeve), label + " sleeve crosses the chart close")
			elif index == 1:
				camera.position = Vector3(0.38, 0.44, 0.68)
				camera.look_at(Vector3(0.12, 0.034, 0.13))
				camera.fov = 45.0
				_expect(_reaches_edge(camera, sleeve), label + " sleeve crosses the desk close")
			elif index == 2:
				act._show_slide_change(1.70)
				_expect(_reaches_edge(camera, sleeve), label + " sleeve crosses the frame with the slide seated")
				act._show_slide_change(0.56)
				camera.position = Vector3(0.49, 1.58, 5.99)
				camera.look_at(Vector3(0.015, 1.46, 5.22))
				camera.fov = 50.0
				_expect(_reaches_edge(camera, sleeve), label + " sleeve crosses the seating close")
		viewport.free()
	print("Shared player hand: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


func _reaches_edge(camera: Camera3D, sleeve: MeshInstance3D) -> bool:
	if sleeve == null or not sleeve.is_visible_in_tree():
		return false
	# Project the sleeve's actual triangles, so an empty AABB corner cannot pass.
	var points := sleeve.mesh.get_faces()
	var frame := Rect2(Vector2.ZERO, Vector2(SIZE))
	for triangle in points.size() / 3:
		for edge in 3:
			var first := sleeve.to_global(points[triangle * 3 + edge])
			var second := sleeve.to_global(points[triangle * 3 + (edge + 1) % 3])
			if camera.is_position_behind(first) or camera.is_position_behind(second):
				continue
			var a := camera.unproject_position(first)
			var b := camera.unproject_position(second)
			if frame.has_point(a) != frame.has_point(b):
				return true
	return false


func _expect(condition: bool, description: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", description)
