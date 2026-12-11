extends SceneTree

const ACT := preload("res://v3/acts/act3_principe/act3.tscn")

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
	root.add_child(act)
	_check(not act.cloud_deck.effect.needs_motion_vectors, "The main cloud pass does not request motion vectors")
	_check(not act.mirror_cloud_deck.effect.needs_motion_vectors, "The mirror cloud pass does not request motion vectors")
	for probe: ReflectionProbe in act.find_children("*", "ReflectionProbe", true, false):
		_check(probe.update_mode != ReflectionProbe.UPDATE_ALWAYS, "%s uses a cached reflection" % probe.name)
	_check(reflection_requests == 1, "The initial daylight requests a shelter reflection")

	var sun := act.get_node("Sun") as DirectionalLight3D
	for sample: Array in [[-149.0, false, false], [-75.0, true, true], [-1.0, true, true],
			[0.0, false, true], [1.0, false, false], [1.25, false, true], [151.0, false, true],
			[152.0, false, false], [act.c3, true, true], [act.c3 + 2.5, false, true],
			[act.c3 + 3.0, false, false], [-75.0, true, true]]:
		var previous := reflection_requests
		act.seek(sample[0])
		_check((sun.light_energy > 0.0) == sample[1] and sun.shadow_enabled == sample[1],
			"Sun energy and shadows agree at C2 %+.2f s" % sample[0])
		_check(reflection_requests - previous == int(sample[2]),
			"Expected shelter reflection requests at C2 %+.2f s: %d" % [sample[0], int(sample[2])])

	act.free()
	print("Act 3 render work: %d/%d checks passed (%d failures)" % [checks - failures, checks, failures])
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)
