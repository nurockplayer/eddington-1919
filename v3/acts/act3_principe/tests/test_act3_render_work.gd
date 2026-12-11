extends SceneTree

const ACT := preload("res://v3/acts/act3_principe/act3.tscn")
const SIZE := Vector2i(1920, 1080)

var failures := 0
var checks := 0
var reflection_requests := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var act := ACT.instantiate()
	act.playing = false
	if act.has_signal(&"shelter_reflection_update_requested"):
		act.connect(&"shelter_reflection_update_requested", func() -> void: reflection_requests += 1)
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)
	viewport.add_child(act)
	_check(viewport.size == SIZE, "Act 3 keeps the native 1920 × 1080 view")
	_check(is_equal_approx(viewport.scaling_3d_scale, 1.0), "Act 3 keeps native 3D scaling")
	_check(viewport.msaa_3d == Viewport.MSAA_DISABLED, "Act 3 disables main-view MSAA")
	var compositor := (act.get_node("WorldEnvironment") as WorldEnvironment).compositor
	_check(compositor.compositor_effects == [act.cloud_deck.effect], "One broad cloud march with no separate detail rays")
	var cloud_size: Vector2i = viewport.size / (1 << act.cloud_deck.effect.resolution_scale)
	_check(cloud_size == Vector2i(240, 135) and cloud_size.x * cloud_size.y <= 48600,
		"Main cloud march fits the 240 × 135 broad ray budget, got %s" % cloud_size)
	_check(not act.cloud_deck.effect.needs_motion_vectors, "The main cloud pass does not request motion vectors")
	_check(not act.mirror_cloud_deck.effect.needs_motion_vectors, "The mirror cloud pass does not request motion vectors")
	for probe: ReflectionProbe in act.find_children("*", "ReflectionProbe", true, false):
		_check(probe.update_mode != ReflectionProbe.UPDATE_ALWAYS, "%s uses a cached reflection" % probe.name)
	_check(reflection_requests == 1, "The initial daylight requests a shelter reflection")
	var phases: PackedFloat64Array = act._reflection_phase_starts
	_check(phases.slice(0, phases.bsearch(act.c3)) == PackedFloat64Array(
		[-120.0, -10.0, -1.25, 0.0, 1.25, 2.5, 9.0, act.c3 * 2.0 / 3.0]),
		"The reflection schedule before C3 is unchanged")

	var sun := act.get_node("Sun") as DirectionalLight3D
	for sample: Array in [[-149.0, false, false], [-75.0, true, true], [-1.0, true, true],
			[0.0, false, true], [1.0, false, false], [1.25, false, true], [151.0, false, true],
			[152.0, false, false], [act.c3, true, true], [act.c3 + 2.5, false, true],
			[act.c3 + 3.0, false, false], [act.c3 + 10.0, false, true],
			[act.c3 + 20.0, false, true], [act.c3 + 29.99, false, false],
			[act.c3 + 30.0, false, true], [act.c3 + 31.0, false, false],
			[-75.0, true, true]]:
		var previous := reflection_requests
		act.seek(sample[0])
		_check((sun.light_energy > 0.0) == sample[1] and sun.shadow_enabled == sample[1],
			"Sun energy and shadows agree at C2 %+.2f s" % sample[0])
		_check(reflection_requests - previous == int(sample[2]),
			"Expected shelter reflection requests at C2 %+.2f s: %d" % [sample[0], int(sample[2])])

	viewport.free()
	print("Act 3 render work: %d/%d checks passed (%d failures)" % [checks - failures, checks, failures])
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)
