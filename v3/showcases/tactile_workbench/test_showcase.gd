extends SceneTree

const BASE := "res://v3/showcases/tactile_workbench/"
const ASSETS := ["workbench.glb", "instruments.glb"]
var failures := 0
var checks := 0


func _initialize() -> void:
    run.call_deferred()


func check(condition: bool, message: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        printerr("FAIL: ", message)


func triangles(node: Node) -> int:
    var count := 0
    if node is MeshInstance3D:
        for surface in node.mesh.get_surface_count():
            var arrays: Array = node.mesh.surface_get_arrays(surface)
            var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
            count += int(indices.size() / 3.0)
    for child in node.get_children():
        count += triangles(child)
    return count


func run() -> void:
    var script_path := BASE + "workbench.gd"
    check(ResourceLoader.exists(script_path), "the interactive workbench exists")
    if failures:
        finish()
        return
    var bench = load(script_path).new()
    root.add_child(bench)
    bench.set_process(false)
    bench.set_physics_process(false)
    await process_frame
    var size := 0
    for asset in ASSETS:
        var path: String = BASE + "assets/" + asset
        size += FileAccess.get_size(path)
        var scene: Node = load(path).instantiate()
        check(triangles(scene) > 15000, asset + " exceeds 15,000 triangles")
        scene.free()
    check(size <= 35000000, "binary models and embedded textures fit 35 MB")

    var eyes: Array[Vector3] = []
    for index in 6:
        bench.inspect(index, true)
        check(bench.preset == index and bench.camera.current, "camera preset %d is active" % index)
        check(not eyes.has(bench.camera.position), "camera preset %d has a unique position" % index)
        eyes.append(bench.camera.position)
        check(bench.camera.attributes.dof_blur_far_enabled and bench.camera.attributes.dof_blur_near_enabled,
            "camera preset %d has optical DOF" % index)
    bench.inspect(1)
    var prior_eye: Vector3 = bench.camera.position
    bench.advance(1.0 / 60.0)
    check(bench.camera.position != prior_eye and bench.camera.position != eyes[1], "camera eases between presets")

    bench.break_seal()
    check(bench.seal_state == bench.Seal.CUTTING, "seal waits for the blade")
    for step in 90:
        bench.advance(1.0 / 60.0)
    check(bench.seal_state == bench.Seal.OPEN and not bench.seal.visible, "wax seal opens")
    check(bench.wax_burst.emitting and bench.shard_bodies.size() == 7, "fracture emits crumbs and seven rigid shards")
    check(bench.letter_reveal.visible and bench.letter_reveal.scale.z > 0.98, "letter unfolds after fracture")
    bench.break_seal()
    check(bench.shard_bodies.size() == 7, "an open seal cannot shatter again")

    var initial_focus: float = bench.focus.x
    bench.adjust_focus(1)
    var requested_focus: float = bench.focus_goal
    bench.advance(1.0 / 120.0)
    check(bench.focus.x > initial_focus and bench.focus.x < requested_focus, "collar has inertial response")
    for step in 240:
        bench.advance(1.0 / 120.0)
    check(absf(bench.focus.x - requested_focus) < 0.005, "focus settles on its detent")
    check(is_equal_approx(bench.plate.get_shader_parameter("focus"), bench.focus.x), "focus drives the optical shader")

    var prior_bpm: float = bench.bpm()
    bench.adjust_tempo(1)
    for step in 120:
        bench.advance(1.0 / 120.0)
    check(bench.bpm() > prior_bpm + 4.0, "tempo weight raises the effective BPM")
    bench.tap_morse()
    check(bench.spark.emitting and bench.morse.y < 0.0, "Morse contact sparks and kicks the lever")
    check(bench.foley.last_cue == "morse" and bench.foley.remaining() >= 2000, "Morse cue has a generator buffer")
    var peak := 0.0
    for frame in 120:
        peak = maxf(peak, bench.foley.next_sample().length())
    check(peak > 0.05, "Morse buffer produces non-silent samples")
    bench.adjust_dial(1)
    for step in 240:
        bench.advance(1.0 / 120.0)
    check(absf(bench.dial.x - 1.0) < 0.005 and bench.caustic.visible, "dial settles on the Einstein detent")
    bench.toggle_clasp()
    for step in 120:
        bench.advance(1.0 / 120.0)
    check(bench.clasp_open and bench.clasp.rotation.x > 0.4, "journal clasp releases with a spring")
    bench.queue_free()
    await process_frame
    finish()


func finish() -> void:
    print("Tactile workbench: %d/%d checks passed" % [checks - failures, checks])
    quit(int(failures > 0))
