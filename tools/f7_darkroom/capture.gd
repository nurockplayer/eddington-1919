extends SceneTree
## Matched day and night views for F7.

const ENTRY := Vector3(7.65, 0.05, 3.32)
const ENTRY_TARGET := Vector3(10.2, 1.35, 1.72)
const BENCH := Vector3(10.1, 0.05, 3.2)
const BENCH_TARGET := Vector3(10.20, 1.49, 1.70)

var game: Node
var player: CharacterBody3D
var out := OS.get_environment("EDD_CAPTURE_DIR")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	seed(7)
	load("res://scripts/main.gd").next_seed = 7
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._start_game()
	game.ui.hide()
	player = game.player
	L.apply("en")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_physics_process(false)

	var perf := "--perf" in OS.get_cmdline_user_args()
	if not perf:
		print("CAPTURE draw expected")
		await capture("day", Vector3(8.90, 0.09, 4.15), Vector3(10.65, 1.30, 2.40))
		print("CAPTURE first frame saved")

	game.sim.open_shutter(200.0)
	game.sim.accumulate(20.0, 0.2)
	game.sim.close_shutter()
	game._setup_darkroom()
	if perf:
		var bench := BenchBenchmark.new()
		bench.main = game
		bench.out_dir = out
		game.add_child(bench)
		await bench.sampled
	else:
		await capture("night-entry", ENTRY, ENTRY_TARGET)
		await capture("night-bench", BENCH, BENCH_TARGET)
		if "--plate-receipt" in OS.get_cmdline_user_args():
			record_brightness_regions()
		var lamp: Vector3 = game.world.safelight.position
		await capture("night-safelight", lamp + Vector3(-0.16, -1.68, 0.52), lamp)

	game.stop_all_audio()
	game.queue_free()
	await process_frame
	await process_frame
	print("CAPTURE done")
	quit()


func capture(label: String, position: Vector3, target: Vector3) -> void:
	player.global_position = position
	player.velocity = Vector3.ZERO
	aim(player, target)
	for i in 12:
		await physics_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_png(out.path_join(label + ".png")) == OK)


func record_brightness_regions() -> void:
	var plate: MeshInstance3D = game.world.developing_plate
	var pane: MeshInstance3D = game.world.safelight_glass
	var plate_half := (plate.mesh as BoxMesh).size * 0.5
	var pane_half := (pane.mesh as BoxMesh).size * 0.5
	# Camera projection uses logical viewport coordinates under canvas_items stretch.
	var image_scale := root.get_texture().get_size() / root.get_visible_rect().size
	var plate_corners: Array = []
	var pane_corners: Array = []
	for sign_pair in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var plate_point := plate.to_global(Vector3(sign_pair.x * plate_half.x, plate_half.y, sign_pair.y * plate_half.z))
		var pane_point := pane.to_global(Vector3(sign_pair.x * pane_half.x, sign_pair.y * pane_half.y, pane_half.z))
		for region in [[plate_corners, plate_point], [pane_corners, pane_point]]:
			var pixel: Vector2 = player.camera.unproject_position(region[1]) * image_scale
			region[0].append([pixel.x, pixel.y])
	var receipt := FileAccess.open(out.path_join("brightness-regions.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"plate": plate_corners, "pane": pane_corners}))


static func aim(actor: CharacterBody3D, target: Vector3) -> void:
	actor.look_at_point(target)
	# Captures hold physics still, so apply the requested angles here.
	actor.rotation.y = actor.yaw
	actor.camera.rotation.x = actor.pitch


class BenchBenchmark extends "res://tests/benchmark.gd":
	signal sampled

	func _run() -> void:
		main.player.global_position = BENCH
		main.player.velocity = Vector3.ZERO
		main.player.look_at_point(BENCH_TARGET)
		main.player.rotation.y = main.player.yaw
		main.player.camera.rotation.x = main.player.pitch
		print("CAPTURE draw expected")
		for i in 12:
			await get_tree().physics_frame
		main.set_process(false)
		main.player.set_physics_process(false)
		await _frames(SETTLE_FRAMES)
		assert(await _shot(out_dir.path_join("night-bench.png")))
		print("CAPTURE first frame saved")
		var samples := PackedFloat32Array()
		for i in FORCED_FRAMES:
			var start := Time.get_ticks_usec()
			RenderingServer.force_draw(false)
			samples.append((Time.get_ticks_usec() - start) / 1000.0)
		var receipt := FileAccess.open(out_dir.path_join("perf.json"), FileAccess.WRITE)
		receipt.store_string(JSON.stringify({"p95_ms": _p95(samples), "samples_ms": samples}))
		receipt.close()
		sampled.emit()
