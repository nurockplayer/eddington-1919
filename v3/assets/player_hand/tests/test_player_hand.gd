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
				act.set_process(false)
				var action: Button = act.get_node("HUD/Controls/ChartAction")
				for seconds: float in [0.0, 2.75, 5.5]:
					act.show_roll_at(seconds)
					_expect(_opening_outside(camera, sleeve), "%s sleeve opening at %.2f s" % [label, seconds])
					if seconds < 5.5:
						action.pressed.emit()
				camera.look_at(camera.get_parent().to_global(Vector3(-0.03, 1.085, 0.01)),
					camera.get_parent().global_basis.y)
				camera.fov = 45.0
				_expect(_reaches_edge(camera, sleeve), label + " sleeve crosses the chart close")
				_expect(_opening_outside(camera, sleeve), label + " sleeve opening outside the chart close")
			elif index == 1:
				_expect(viewport.get_camera_3d() == camera, label + " opens in the Bench camera")
				_expect(_forearm_enters_lower_right(camera, sleeve), label + " forearm enters the gameplay frame from lower right")
				var skin := shared[0].get_node("Model/Skin") as MeshInstance3D
				_expect(_skin_inside(camera, skin), label + " hand is fully in the gameplay frame")
				var rig := camera.get_parent()
				for pose: StringName in [&"Drum", &"Eyepiece", &"Ledger"]:
					var movement: Tween = rig.move_to(pose)
					movement.pause()
					for progress: float in [0.0, 0.5, 1.0]:
						movement.custom_step(rig.DOLLY_SECONDS * (0.0 if progress == 0.0 else 0.5))
						_expect(_opening_outside(camera, sleeve), "%s sleeve opening at %s %.0f%%" % [label, pose, progress * 100.0])
				camera.position = Vector3(0.38, 0.44, 0.68)
				camera.look_at(Vector3(0.12, 0.034, 0.13))
				camera.fov = 45.0
				_expect(_reaches_edge(camera, sleeve), label + " sleeve crosses the desk close")
				_expect(_opening_outside(camera, sleeve), label + " sleeve opening outside the desk close")
				_expect(_forearm_enters_lower_right(camera, sleeve), label + " forearm enters the desk close from lower right")
			elif index == 2:
				var table: MeshInstance3D = act.get_children().filter(func(node: Node) -> bool:
					return node is MeshInstance3D and node.position.is_equal_approx(Vector3(-0.065, 1.215, 5.4))
				)[0]
				for seconds: float in [0.0, 1.425, act.CHANGE_SECONDS - 0.001]:
					act._show_slide_change(seconds)
					_expect(_opening_outside(camera, sleeve), "%s sleeve opening at %.3f s" % [label, seconds])
				act._show_slide_change(1.70)
				_expect(_reaches_edge(camera, sleeve), label + " sleeve crosses the frame with the slide seated")
				act._show_slide_change(0.56)
				camera.position = Vector3(0.49, 1.58, 5.99)
				camera.look_at(Vector3(0.015, 1.46, 5.22))
				camera.fov = 50.0
				_expect(_reaches_edge(camera, sleeve), label + " sleeve crosses the seating close")
				for seconds: float in [0.0, 0.56, 1.425, 2.365, act.CHANGE_SECONDS - 0.001]:
					act._show_slide_change(seconds)
					_expect(_opening_outside(camera, sleeve), "%s sleeve opening in the seating close at %.3f s" % [label, seconds])
					_expect(_clears_table(sleeve, table), "%s sleeve clears the lantern table at %.3f s" % [label, seconds])
		viewport.free()
	print("Shared player hand: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


func _opening_outside(camera: Camera3D, sleeve: MeshInstance3D) -> bool:
	# The Blender garment's furthest ring runs around the opening, perpendicular to local +Z.
	var end_z := sleeve.get_aabb().end.z
	var opening: Array[Vector3] = []
	for vertex: Vector3 in sleeve.mesh.get_faces():
		if is_equal_approx(vertex.z, end_z):
			opening.append(sleeve.to_global(vertex))
	# A single clipping plane must exclude the whole ring, including its interior.
	for plane: Plane in camera.get_frustum():
		if not opening.is_empty() and opening.all(func(point: Vector3) -> bool: return plane.is_point_over(point)):
			return true
	return false


func _forearm_enters_lower_right(camera: Camera3D, sleeve: MeshInstance3D) -> bool:
	var cuff := camera.unproject_position(sleeve.to_global(Vector3(0.0, -0.008, 0.043)))
	var forearm := camera.unproject_position(sleeve.to_global(Vector3(0.0, -0.026, 0.220)))
	var outward := forearm - cuff
	var angle := rad_to_deg(Vector2.DOWN.angle_to(outward))
	var bottom_x := cuff.x + outward.x * (SIZE.y - cuff.y) / outward.y
	print("Act 4 forearm angle %.1f° from vertical, projected bottom entry x %.0f" % [absf(angle), bottom_x])
	return angle >= -40.0 and angle <= -15.0 and bottom_x > SIZE.x * 0.5 and bottom_x < SIZE.x


func _skin_inside(camera: Camera3D, skin: MeshInstance3D) -> bool:
	for vertex: Vector3 in skin.mesh.get_faces():
		if not camera.is_position_in_frustum(skin.to_global(vertex)):
			return false
	return true


func _clears_table(sleeve: MeshInstance3D, table: MeshInstance3D) -> bool:
	var tabletop := table.get_aabb()
	var sleeve_to_table := table.global_transform.affine_inverse() * sleeve.global_transform
	for vertex: Vector3 in sleeve.mesh.get_faces():
		if tabletop.has_point(sleeve_to_table * vertex):
			return false
	return true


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
