extends SceneTree
## Matched player-height views of the darkroom for row 8h.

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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	print("CAPTURE draw expected")
	# The west wall is at x=8 and the open doorway is centred at z=3.
	await capture("day-approach", Vector3(5.0, 0.05, 3.0), Vector3(8.3, 1.32, 3.0))
	print("CAPTURE first frame saved")
	await capture("day-doorway", Vector3(7.8, 0.05, 3.0), Vector3(10.1, 1.38, 2.65))
	var bench_view := Vector3(8.90, 0.09, 4.15)
	var bench_target := Vector3(10.65, 1.30, 2.40)
	await capture("day-bench", bench_view, bench_target)
	game._setup_darkroom()
	await capture("safelight-bench", bench_view, bench_target)

	game.stop_all_audio()
	game.queue_free()
	await process_frame
	await process_frame
	print("CAPTURE done")
	quit()


func capture(label: String, position: Vector3, target: Vector3) -> void:
	player.global_position = position
	player.velocity = Vector3.ZERO
	player.look_at_point(target)
	for i in 12:
		await physics_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_png(out.path_join(label + ".png")) == OK)
