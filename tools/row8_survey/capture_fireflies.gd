extends SceneTree

const Benchmark = preload("res://tests/benchmark.gd")
const Settings = preload("res://scripts/settings.gd")
var game: Node
var out := OS.get_environment("EDD_CAPTURE_DIR")
var shots: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var large := args[0] == "1080"
	var size := Vector2i(1920, 1080) if large else Vector2i(1280, 720)
	var rep := int(args[1])
	print("CAPTURE staging")
	L.apply("en")
	Settings.language = "en"
	Settings.text_scale = 1.0
	seed(7)
	load("res://scripts/main.gd").next_seed = 7
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.player.set_physics_process(false)
	game._start_game()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.ui.toast.hide()
	game._setup_darkroom()
	game._refresh_objectives()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_position(Vector2i(0, 30))
	DisplayServer.window_set_size(size)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = size

	await physics_frame
	var ff = game.world.fireflies
	var centre: Vector3 = ff.palms[0]
	for palm: Vector3 in ff.palms:
		if palm.distance_to(game.world.darkroom_spot) < centre.distance_to(game.world.darkroom_spot):
			centre = palm
	var at := Vector3(centre.x, 1.1, centre.z)
	var eye := _stand(at.x, at.z + 5.0)
	if not eye.is_finite():
		push_error("Survey firefly camera failed the standing capsule check")
		quit(1)
		return
	_aim(eye, at)
	await _frames(35)
	print("CAPTURE draw expected")
	if not await _shot("night_drawn_fireflies", "night", size, at):
		return
	print("CAPTURE first frame saved")

	var perf := {}
	if large:
		await physics_frame
		var close := _closest(ff.spots)
		if close.is_empty():
			push_error("No clear standing approach to a firefly")
			quit(1)
			return
		at = close.target
		_aim(close.eye, at)
		# Pin the legacy sprite to its emission point and let it reach its first blink.
		# The candidate's steady mode draws the same anchor at the same pose.
		if ff is CPUParticles3D:
			ff.emission_points = PackedVector3Array([at])
			ff.amount = 1
			ff.initial_velocity_min = 0.0
			ff.initial_velocity_max = 0.0
			ff.preprocess = 0.0
			ff.randomness = 0.0
			ff.restart()
			await _frames(58)
		else:
			Settings.reduced_motion = true
			await _frames(2)
		if not await _shot("night_closest_firefly", "night", size, at):
			return
		shots[-1]["staging"] = "Collision-checked standing approach, 5 mm / 15 degree search. Legacy sprite pinned to its emission point. Candidate in steady mode."
	else:
		game.ui.hide()
		perf["night-fireflies"] = await _sample()
		game.world.roof.visible = false
		game.world.lamp.light_energy = 0.0
		game.world.safelight.light_energy = 0.6
		game._apply_light(1.0, 1.0, 230.0, 0.0)
		game.player.global_position = Vector3(0.0, 0.05, -0.9)
		_aim(Vector3(0.0, 1.67, -0.9), game._totality_aim_point())
		perf["totality_sky"] = await _sample()
	var receipt := FileAccess.open(out.path_join("receipt.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"rep": rep, "frames": shots, "forced_draw_p95_ms": perf}, "  "))
	receipt.close()
	game.queue_free()
	await _frames(2)
	print("CAPTURE done")
	quit()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _sample() -> float:
	await _frames(Benchmark.SETTLE_FRAMES)
	var samples := PackedFloat32Array()
	for i in Benchmark.FORCED_FRAMES:
		var start := Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		samples.append((Time.get_ticks_usec() - start) / 1000.0)
	samples.sort()
	return snappedf(samples[int(samples.size() * 0.95)], 0.01)


func _shot(label: String, state: String, size: Vector2i, target: Vector3) -> bool:
	await RenderingServer.frame_post_draw
	var camera: Camera3D = game.player.camera
	var img := root.get_texture().get_image()
	var filename := label + ".png"
	if img.get_size() != size or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED or img.save_png(out.path_join(filename)) != OK:
		push_error("Could not save %s at %s windowed (actual %s)" % [filename, size, img.get_size()])
		quit(1)
		return false
	var eye := camera.global_position
	shots.append({"frame": filename, "state": state, "size": [size.x, size.y], "locale": Settings.language,
		"text_scale": Settings.text_scale, "reduced_motion": Settings.reduced_motion, "seed": game.sim.run_seed,
		"time": Time.get_datetime_string_from_system().replace("T", " ") + " JST",
		"eye": [eye.x, eye.y, eye.z], "target": [target.x, target.y, target.z], "distance_m": eye.distance_to(target)})
	return true


func _aim(eye: Vector3, target: Vector3) -> void:
	game.player.global_position = eye - Vector3.UP * game.player.camera.position.y
	game.player.look_at_point(target)
	game.player.rotation.y = game.player.yaw
	game.player.camera.rotation.x = game.player.pitch


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(query)


func _capsule(foot: Vector3) -> PhysicsShapeQueryParameters3D:
	var shape: CollisionShape3D = game.player.get_child(0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.exclude = [game.player.get_rid()]
	query.collision_mask = game.player.collision_mask
	query.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * shape.position.y)
	return query


func _stand(x: float, z: float) -> Vector3:
	var floor_hit := _ray(Vector3(x, 0.60, z), Vector3(x, -0.65, z))
	if floor_hit.is_empty() or floor_hit.normal.y < 0.8 or floor_hit.collider.has_meta("interact_id"):
		return Vector3.INF
	var foot: Vector3 = floor_hit.position + Vector3.UP * 0.006
	if not game.get_world_3d().direct_space_state.intersect_shape(_capsule(foot), 1).is_empty():
		return Vector3.INF
	return foot + Vector3.UP * game.player.camera.position.y


func _closest(spots: PackedVector3Array) -> Dictionary:
	var best := INF
	var pose := {}
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var height: float = game.player.camera.position.y
	for at: Vector3 in spots:
		for step in range(1, 41):
			for angle in 24:
				var theta := TAU * angle / 24.0
				var direction := Vector3(cos(theta), 0.0, sin(theta))
				var p := at + direction * (step * 0.005)
				var eye := _stand(p.x, p.z)
				var distance := eye.distance_to(at)
				if distance < game.player.camera.near + 0.005 or distance >= best:
					continue
				if absf(atan2(at.y - eye.y, step * 0.005)) > 1.45 or not _ray(eye, at).is_empty():
					continue
				var approach := p + direction * 0.3
				var start := _stand(approach.x, approach.z)
				if not start.is_finite():
					continue
				var sweep := _capsule(start - Vector3.UP * height)
				sweep.motion = eye - start
				if space.cast_motion(sweep)[0] < 1.0:
					continue
				best = distance
				pose = {"eye": eye, "target": at}
	return pose
