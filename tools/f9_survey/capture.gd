extends SceneTree
## Render the shipped chapters with survey-only player and camera placements.

const SIZE := Vector2i(1920, 1080)
const WIDE_SIZE := Vector2i(1280, 720)
const PITCH_VIEWS := [
	"cambridge-ashby-wide", "cambridge-corridor-wide", "departure-study-wide", "october-study-wide",
]
const Settings := preload("res://scripts/settings.gd")
const Cast := preload("res://scripts/cambridge/cast.gd")
const STUDY_WIDE := Vector3(3.65, 0, 2.37)
const STUDY_CENTRE := Vector3(-0.65, 1.05, -0.55)

var game
var output := OS.get_environment("EDD_CAPTURE_DIR")
var index: FileAccess
var first_frame := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	var args := OS.get_cmdline_user_args()
	assert(args.has("--journey"))
	var source := args[1]
	Settings.load_settings()
	L.apply(Settings.language)
	assert(L.current() == "en" and Settings.text_scale == 1.0)
	assert(Settings.quality == "standard" and not Settings.reduced_motion)
	seed(7)
	if args.has("--perf"):
		await sample_study()
		print("CAPTURE done")
		quit()
		return
	root.size = SIZE
	index = FileAccess.open(output.path_join("index.md"), FileAccess.WRITE)
	assert(index != null)
	index.store_line("# F9 survey")
	index.store_line("\nGame source at `%s`." % source)
	index.store_line("Whole-window viewport PNGs at 1920×1080, English, text scale 1.0, reduced motion off, seed 7, journey on, standard quality.")
	index.store_line("Scenes load directly in one Godot run. Player camera positions are staged at floor level. Wide frames use an 86° lens at player eye height. Gameplay dialogue and overlays come from the chapter directors.")
	index.store_line("The exact Godot command for each frame is in [render.log](render.log) under `CAPTURE windowed run`.")
	print("CAPTURE draw expected")
	await cambridge()
	await departure()
	await principe()
	await october()
	section("Voyage and London", "2D illustrated pages, maps and dialogue. Madeira and the onward passage cover dockside, the steamer and the landing. Sundy setup, Sobral and the homeward voyage use illustrated paper. The tribunal also uses paper. London’s joint meeting, chart annotations and the print sequence follow the 3D October study on the journey route. These sequences have no walkable 3D camera frames.")
	index.close()
	game.free()
	await process_frame
	print("CAPTURE done")
	quit()


func load_chapter(chapter: String) -> void:
	if is_instance_valid(game):
		game.free()
		await process_frame
	game = load("res://scenes/%s.tscn" % chapter).instantiate()
	root.add_child(game)


func cambridge() -> void:
	await load_chapter("cambridge")
	section("Cambridge 1917 · study and lightbox", "Walkable 3D. Kit sends the player to compare Field 14’s plate with the tracing on the lightbox.")
	await pose(Vector3(2.10, 0, 2.00), game.world.targets.kit)
	await speaker(Cast.KIT)
	await frame("cambridge-lightbox-conversation", "Kit’s opening, 1.3 m from the player in plan")
	clear_dialogue()
	await pose(game.world.spawn, game.world.targets.lightbox)
	await frame("cambridge-lightbox-arrival", "Chapter spawn facing the lightbox, after Kit’s opening")
	await interactable("cambridge-lightbox-interactable", "lightbox")
	await wide("cambridge-lightbox-wide", STUDY_WIDE, STUDY_CENTRE)

	section("Cambridge 1917 · star-field workbench", "Walkable 3D at Kit’s end of the same workbench. The plate stack and ledger sit here. The player cross-checks the record with Kit and opens the star-field comparison on the lightbox as a 2D overlay.")
	await pose(Vector3(1.95, 0, 2.31), game.world.targets.kit_ledger)
	await frame("cambridge-star-field-arrival", "Approach to Kit’s plate stack and ledger")
	await interactable("cambridge-star-field-interactable", "kit_ledger")
	await pose(Vector3(2.10, 0, 2.00), game.world.targets.kit)
	game._interact("kit")
	await speaker(Cast.KIT)
	await frame("cambridge-star-field-conversation", "Kit discusses the investigation, 1.3 m from the player in plan")
	clear_dialogue()
	await wide("cambridge-star-field-wide", Vector3(-3.75, 0, 2.35), Vector3(0.15, 1.1, -0.40))
	game._interact("lightbox")
	await frame("cambridge-star-field-overlay", "2D Field 14 comparison opened from the lightbox")
	game.overlay.close()
	clear_dialogue()

	section("Cambridge 1917 · Ashby’s review and the daylight exam", "The same 3D study changes cast and lighting. Hand Ashby the report, sit Eddington’s exam and later check the older plate cabinet. The comparison report and the box exercise use 2D overlays.")
	await pose(Vector3(-2.68, 0, -0.83), Vector3(-2.65, 1.40, 1.05))
	game._submit_report({"cause": "unknown", "residual": "unresolved"})
	await speaker(Cast.MENTOR)
	await frame("cambridge-ashby-conversation", "Ashby opens the review, 1.9 m from the player in plan")
	await pose(game.world.spawn, Vector3(-2.65, 1.35, 1.05))
	await frame("cambridge-ashby-arrival", "Study entrance view toward Ashby during the review")
	finish_staged_dialogue()
	game.beat = game.Beat.TRIAL_TASK
	game._busy = false
	game._sync_player()
	await pose(Vector3(-1.04, 0, 1.16), game.world.targets.cabinet + Vector3.UP * 0.52)
	await frame("cambridge-ashby-interactable", "Plate cabinet seen at 3.0 m; the nearer desk hotspot takes the interaction ray")
	await wide("cambridge-ashby-wide", STUDY_WIDE, Vector3(-1.65, 1.15, 0.05))
	await pose(Vector3(-1.0, 0, -1.28), Vector3(-2.35, 1.43, -0.95))
	game._interlude()
	await speaker(Cast.EDDINGTON)
	await frame("cambridge-exam-conversation", "Eddington’s first exam line in the daylight study, 1.4 m in plan")
	await wide("cambridge-exam-wide", STUDY_WIDE, STUDY_CENTRE)

	section("Cambridge 1917 · entrance corridor", "Walkable 3D adjoining the study. The enclosed hall has a closed door with no interaction or corridor conversation in this chapter.")
	finish_staged_dialogue()
	game.beat = game.Beat.INVESTIGATE
	game._sync_player()
	await corridor_views("cambridge-corridor")


func departure() -> void:
	await load_chapter("departure")
	section("Departure · March 1919 study", "Walkable 3D on the night before departure. Check the last checklist page at the lightbox and talk with Kit before going to the corridor. The checklist itself is a 2D overlay.")
	await pose(Vector3(-1.04, 0, 1.52), game.world.targets.kit)
	await speaker(Cast.KIT)
	await frame("departure-study-conversation", "Kit’s opening, 1.5 m from the player in plan")
	clear_dialogue()
	await pose(game.world.spawn, game.world.targets.kit)
	await frame("departure-study-arrival", "Chapter spawn facing Kit after the opening")
	await interactable("departure-study-interactable", "lightbox")
	await wide("departure-study-wide", STUDY_WIDE, STUDY_CENTRE)

	section("Departure · farewell corridor", "Walkable 3D. Ashby waits in the hall and gives the player his loupe. The journey leaves the study through a fade into the illustrated Madeira pages.")
	game.beat = game.Beat.FAREWELL
	game._sync_player()
	await corridor_views("departure-corridor")
	await interactable("departure-corridor-interactable", "mentor")
	await pose(Vector3(0, 0, 5.10), game.world.targets.mentor)
	game._interact("mentor")
	await speaker(Cast.MENTOR)
	await frame("departure-corridor-conversation", "Ashby’s farewell, 1.3 m from the player in plan")


func principe() -> void:
	section("Príncipe · observation-day comparison", "Walkable 3D. The player arrives at Roça Sundy on 29 May, reports to Eddington and prepares for observation.")
	var story := root.get_node("Story")
	story.prologue_done = true
	story.departure_done = true
	story.from_prologue = true
	load("res://scripts/main.gd").next_seed = 7
	await load_chapter("main")
	await create_timer(3.7).timeout
	assert(game.sim.run_seed == 7)
	game.set_process(false)
	# The surveys are separate processes. Pin the two breathing cycles and
	# cloud time so identical renderers can be compared over the whole frame.
	for actor: Node in [game.world.eddington, game.world.cottingham]:
		for animation: AnimationPlayer in actor.find_children("*", "AnimationPlayer", true, false):
			animation.pause()
			animation.seek(0.5, true)
	game.prep_left = game.PREP_S - 3.7
	game._update_sky_prep()
	await frame("principe-day-arrival", "Journey arrival after the location caption, with both idle poses and cloud time pinned")
	game.phase = game.Phase.TOTALITY
	game.world.roof.hide()
	game._apply_light(1.0, 1.0, 215.0, 0.0)
	game.ui.hide()
	await pose(Vector3(-1.5, 0.05, -3.7), Vector3(-15, 3.25, -20))
	await frame("principe-totality", "Príncipe at totality, seed 7, cloud time 215 s")


func sample_study() -> void:
	root.size = Vector2i(1280, 720)
	await load_chapter("cambridge")
	game.set_process(false)
	game.player.set_physics_process(false)
	game.ui.hide()
	var camera := Camera3D.new()
	game.add_child(camera)
	camera.make_current()
	var results := {}
	print("CAPTURE draw expected")
	for view in ["wide", "desk"]:
		var wide_view: bool = view == "wide"
		camera.fov = 86.0 if wide_view else game.player.camera.fov
		var position: Vector3 = STUDY_WIDE if wide_view else game.world.spawn
		var target: Vector3 = STUDY_CENTRE if wide_view else game.world.targets.lightbox
		camera.look_at_from_position(position + Vector3(0, 1.62, 0), target)
		for i in 45:
			await process_frame
		await RenderingServer.frame_post_draw
		if wide_view:
			print("CAPTURE first frame saved")
		var samples := PackedFloat32Array()
		for i in 240:
			var start := Time.get_ticks_usec()
			RenderingServer.force_draw(false)
			samples.append((Time.get_ticks_usec() - start) / 1000.0)
		var sorted := samples.duplicate()
		sorted.sort()
		results[view] = {"p95_ms": sorted[227], "samples_ms": Array(samples)}
	var receipt := FileAccess.open(output.path_join("perf.json"), FileAccess.WRITE)
	assert(receipt != null)
	receipt.store_string(JSON.stringify(results))
	receipt.close()
	game.free()
	await process_frame


func october() -> void:
	await load_chapter("epilogue")
	section("Epilogue · October 1919 study", "Walkable 3D, in Cambridge. Reunite with Kit, read Dyson’s letter, compare the results in a 2D chart and return to the orrery and Ashby.")
	await pose(Vector3(1.98, 0, 1.95), game.world.targets.kit)
	await speaker(Cast.KIT)
	await frame("october-study-conversation", "Kit’s reunion, 1.3 m from the player in plan")
	clear_dialogue()
	await pose(game.world.spawn, game.world.targets.notebook)
	await frame("october-study-arrival", "Chapter spawn facing the desk after the reunion")
	await interactable("october-study-interactable", "letter")
	await wide("october-study-wide", STUDY_WIDE, STUDY_CENTRE)
	section("Epilogue · October entrance corridor", "Walkable 3D adjoining the October study. The closed door has no interaction or corridor conversation in this chapter.")
	await corridor_views("october-corridor")


func corridor_views(prefix: String) -> void:
	await pose(Vector3(0, 0, 2.55), Vector3(0, 1.38, 7.55))
	await frame(prefix + "-arrival", "Corridor seen from the study threshold")
	await wide(prefix + "-wide", Vector3(0.31, 0, 7.20), Vector3(0, 1.3, 1.85))


func interactable(name: String, id: String) -> void:
	var target: Vector3 = game.world.targets[id]
	var radius := sqrt(9.0 - pow(1.62 - target.y, 2.0))
	var player: CharacterBody3D = game.player
	var body := player.get_child(0) as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body.shape
	query.exclude = [player.get_rid()]
	for n in range(16):
		var offset := Vector3(0, 0, radius).rotated(Vector3.UP, (n + 1) / 2 * (-1 if n % 2 else 1) * TAU / 16)
		var stand := Vector3(target.x, 0, target.z) + offset
		var in_study := absf(stand.x) < 4.0 and stand.z > -2.5 and stand.z < 2.55
		var in_corridor := absf(stand.x) < 0.43 and stand.z >= 2.55 and stand.z < 7.25
		if not (in_study or in_corridor):
			continue
		await physics_frame
		query.transform = Transform3D(Basis.IDENTITY, stand + Vector3(0, 0.89, 0))
		if not player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			continue
		await pose(stand, target)
		var aimed: Node = player.aimed_interactable()
		if aimed != null and aimed.get_meta("interact_id") == id:
			var metres: float = player.camera.global_position.distance_to(target)
			await frame(name, "%s aimed at %.2f m" % [id, metres])
			return
	assert(false, "No clear 3 m player view for " + name)


func pose(position: Vector3, target: Vector3) -> void:
	game.player.global_position = position + Vector3(0, 0.02, 0)
	game.player.velocity = Vector3.ZERO
	game.player.look_at_point(target)
	await physics_frame
	await physics_frame


func wide(name: String, position: Vector3, target: Vector3) -> void:
	var camera := Camera3D.new()
	game.add_child(camera)
	camera.fov = 86.0
	camera.look_at_from_position(position + Vector3(0, 1.62, 0), target)
	camera.make_current()
	await frame(name, "Wide view from player eye height")
	game.player.camera.make_current()
	camera.queue_free()


func speaker(who: String) -> void:
	while not game.ui.dialog_active():
		await process_frame
	while game.ui._seq[game.ui._seq_i].get("s", "") != who:
		advance()
		assert(game.ui.dialog_active(), "Speaker not found: " + who)
	await create_timer(0.50).timeout


func advance() -> void:
	if game.ui._seq[game.ui._seq_i].has("choices"):
		game.ui._choose(0)
	else:
		game.ui._advance()


func finish_staged_dialogue() -> void:
	game._pending = ""
	game.ui._seq_i = game.ui._seq.size() - 1
	game.ui._advance()


func clear_dialogue() -> void:
	while game.ui.dialog_active():
		advance()


func section(title: String, description: String) -> void:
	index.store_line("\n## %s\n\n%s\n" % [title, description])


func frame(name: String, state: String) -> void:
	await save_frame(name, state, SIZE)
	if name in PITCH_VIEWS:
		root.size = WIDE_SIZE
		await save_frame(name + "-720p", state, WIDE_SIZE)
		root.size = SIZE


func save_frame(name: String, state: String, size: Vector2i) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_size() == size, "Viewport size: %s" % image.get_size())
	var file := name + ".png"
	assert(image.save_png(output.path_join(file)) == OK, file)
	var local_time := Time.get_datetime_string_from_system(false, true)
	index.store_line("- [%s](%s) · %s · %d×%d · en · text 1.0 · reduced motion off · %s JST" %
		[name, file, state, size.x, size.y, local_time])
	print("Saved " + file)
	if first_frame:
		print("CAPTURE first frame saved")
		first_frame = false
