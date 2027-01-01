extends Node3D

const DESK := preload("assets/workbench.glb")
const INSTRUMENTS := preload("assets/instruments.glb")
const FOLEY := preload("foley.gd")
const LIGHTING := preload("lighting.gd")
const HUD := preload("workbench_hud.gd")
const PLATE_SHADER := preload("optical_plate.gdshader")
const CAUSTIC_SHADER := preload("caustic.gdshader")

const EYES := [
    Vector3(1.78, 2.37, 3.70), Vector3(-1.32, 0.83, 1.35),
    Vector3(-1.12, 1.22, 0.13), Vector3(0.46, 0.66, 0.64),
    Vector3(0.39, 0.69, 1.38), Vector3(1.35, 1.04, 0.94),
]
const TARGETS := [
    Vector3(0, 0.07, 0), Vector3(-1.03, 0.064, 0.61),
    Vector3(-0.95, 0.19, -0.47), Vector3(0.20, 0.32, -0.50),
    Vector3(0.13, 0.15, 0.64), Vector3(1.13, 0.11, 0.25),
]
const FOVS := [34.0, 39.0, 35.0, 36.0, 38.0, 36.0]
const FOCUS_BANDS := [1.5, 0.20, 0.27, 0.29, 0.19, 0.17]
const CUT_TIME := 0.61
const CONTACT := Vector3(0.376, 0.043, 0.037)
const BAIZE_HEIGHT := 0.013

enum Seal { INTACT, CUTTING, OPEN }

var camera := Camera3D.new()
var dof := CameraAttributesPractical.new()
var camera_target: Vector3
var focus_band: float = FOCUS_BANDS[0]
var preset := 0
var foley := FOLEY.new()
var hud := HUD.new()

var seal_state := Seal.INTACT
var cut_time := 0.0
var seal: Node3D
var opener: Node3D
var opener_home: Vector3
var letter_reveal: Node3D
var wax_burst: GPUParticles3D
var shard_bodies: Array[RigidBody3D] = []

var collar: Node3D
var plate: ShaderMaterial
var focus := Vector2(0.33, 0.0)
var focus_goal := 0.33
var last_focus_tooth := 0

var pendulum: Node3D
var weight: Node3D
var tempo := Vector2(0.36, 0.0)
var tempo_goal := 0.36
var beat_phase := 0.0

var lever: Node3D
var spark: GPUParticles3D
var contact_light := OmniLight3D.new()
var spark_energy := 0.0
var morse := Vector2.ZERO

var vernier: Node3D
var caustic: MeshInstance3D
var caustic_material: ShaderMaterial
var dial := Vector2.ZERO
var dial_goal := 0.0
var dial_detent := 0

var clasp: Node3D
var clasp_spring := Vector2.ZERO
var clasp_open := false


func _ready() -> void:
    var desk := DESK.instantiate()
    var instruments := INSTRUMENTS.instantiate()
    add_child(desk)
    add_child(instruments)
    seal = instruments.find_child("Seal", true, false)
    opener = instruments.find_child("Opener", true, false)
    opener_home = opener.position
    opener.rotation.y = 0.53
    letter_reveal = instruments.find_child("LetterReveal", true, false)
    letter_reveal.hide()

    collar = instruments.find_child("FocusCollar", true, false)
    var optics: Node3D = instruments.find_child("OpticalPlate", true, false)
    plate = ShaderMaterial.new()
    plate.shader = PLATE_SHADER
    plane(optics, Vector3.ZERO, Vector2(0.486, 0.486), plate)
    plate.set_shader_parameter("focus", focus.x)
    last_focus_tooth = roundi(focus.x * 32.0)

    var lens_anchor: Node3D = instruments.find_child("Lens", true, false)
    var glass := StandardMaterial3D.new()
    glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.albedo_color = Color(0.39, 0.73, 0.78, 0.092)
    glass.metallic = 0.30
    glass.roughness = 0.10
    glass.rim_enabled = true
    glass.rim = 0.45
    var lens_mesh := SphereMesh.new()
    lens_mesh.radius = 0.184
    lens_mesh.height = 0.033
    lens_mesh.radial_segments = 96
    lens_mesh.rings = 20
    lens_mesh.material = glass
    var lens := MeshInstance3D.new()
    lens.mesh = lens_mesh
    lens_anchor.add_child(lens)

    pendulum = instruments.find_child("Pendulum", true, false)
    weight = instruments.find_child("TempoWeight", true, false)
    lever = instruments.find_child("MorseLever", true, false)
    vernier = instruments.find_child("Vernier", true, false)
    clasp = instruments.find_child("JournalClasp", true, false)
    caustic_material = ShaderMaterial.new()
    caustic_material.shader = CAUSTIC_SHADER
    caustic = plane(self, Vector3(0.35, BAIZE_HEIGHT + 0.001, -0.06), Vector2(1.30, 0.66), caustic_material)
    caustic.rotation.y = -0.34

    var table := StaticBody3D.new()
    add_child(table)
    box_collision(table, Vector3(0, BAIZE_HEIGHT - 0.10, 0), Vector3(3.9, 0.20, 2.56))
    var crumb_floor := GPUParticlesCollisionBox3D.new()
    crumb_floor.size = Vector3(3.9, 0.20, 2.56)
    crumb_floor.position.y = BAIZE_HEIGHT - 0.10
    add_child(crumb_floor)
    wax_burst = particles(seal.global_position + Vector3.UP * 0.024, 65, 0.67, true)
    var contact: Node3D = instruments.find_child("MorseContact", true, false)
    spark = particles(contact.global_position, 19, 0.18, false)
    contact_light.light_color = Color("#96b8ff")
    contact_light.omni_range = 0.34
    contact_light.light_energy = 0.0
    contact.add_child(contact_light)

    pick_region(instruments.find_child("Letter", true, false), Vector3(0.03, 0.067, 0), Vector3(0.76, 0.15, 0.46), 1)
    pick_region(instruments.find_child("Loupe", true, false), Vector3(0, 0.16, 0), Vector3(0.65, 0.35, 0.67), 2)
    pick_region(instruments.find_child("Metronome", true, false), Vector3(0, 0.32, 0), Vector3(0.46, 0.66, 0.37), 3)
    pick_region(instruments.find_child("Telegraph", true, false), Vector3(0, 0.14, 0), Vector3(0.66, 0.28, 0.41), 4)
    pick_region(instruments.find_child("Astrolabe", true, false), Vector3(0, 0.077, 0), Vector3(0.63, 0.15, 0.69), 5)
    pick_region(clasp, Vector3(-0.02, 0.015, 0.042), Vector3(0.095, 0.09, 0.18), 6)

    var emitter: Node3D = desk.find_child("LampEmitter", true, false)
    LIGHTING.install(self, emitter.global_position)
    camera.near = 0.045
    camera.far = 32.0
    dof.dof_blur_near_enabled = true
    dof.dof_blur_far_enabled = true
    dof.dof_blur_near_transition = 0.28
    dof.dof_blur_far_transition = 0.64
    camera.attributes = dof
    add_child(camera)
    camera.make_current()
    add_child(foley)
    add_child(hud)
    hud.preset_picked.connect(inspect)
    inspect(0, true)


func plane(parent: Node3D, at: Vector3, size: Vector2, material: Material) -> MeshInstance3D:
    var quad := PlaneMesh.new()
    quad.size = size
    quad.material = material
    var tile := MeshInstance3D.new()
    tile.mesh = quad
    tile.position = at
    tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(tile)
    return tile


func box_collision(body: CollisionObject3D, at: Vector3, size: Vector3) -> void:
    var box := BoxShape3D.new()
    box.size = size
    var collision := CollisionShape3D.new()
    collision.shape = box
    collision.position = at
    body.add_child(collision)


func pick_region(parent: Node3D, at: Vector3, size: Vector3, index: int) -> void:
    var region := StaticBody3D.new()
    region.collision_layer = 2
    region.collision_mask = 0
    region.set_meta("preset", index)
    parent.add_child(region)
    box_collision(region, at, size)


func particles(at: Vector3, count: int, duration: float, wax: bool) -> GPUParticles3D:
    var burst := GPUParticles3D.new()
    burst.position = at
    burst.amount = count
    burst.lifetime = duration
    burst.one_shot = true
    burst.explosiveness = 0.95
    burst.randomness = 0.42
    burst.emitting = false
    burst.collision_base_size = 0.004

    var motion := ParticleProcessMaterial.new()
    motion.direction = Vector3(0.38, 1.0, 0.1)
    motion.spread = 83.0 if wax else 59.0
    motion.initial_velocity_min = 0.24 if wax else 0.43
    motion.initial_velocity_max = 0.94 if wax else 1.48
    motion.gravity = Vector3(0, -5.8 if wax else -1.35, 0)
    motion.scale_min = 0.30
    motion.scale_max = 1.24
    motion.angular_velocity_min = -260.0
    motion.angular_velocity_max = 260.0
    if wax:
        motion.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
        motion.collision_bounce = 0.27
        motion.collision_friction = 0.55
    else:
        var colors := Gradient.new()
        colors.colors = PackedColorArray([Color("#b4e5ff"), Color("#83a6ff"), Color("#fca952"), Color("#fd832f00")])
        colors.offsets = PackedFloat32Array([0.0, 0.22, 0.58, 1.0])
        var ramp := GradientTexture1D.new()
        ramp.gradient = colors
        motion.color_ramp = ramp
    burst.process_material = motion

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#9f203d") if wax else Color.WHITE
    material.roughness = 0.55
    if not wax:
        material.vertex_color_use_as_albedo = true
        material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        material.emission_enabled = true
        material.emission = Color("#adbaff")
        material.emission_energy_multiplier = 1.35
    var chip := SphereMesh.new()
    chip.radius = 0.005 if wax else 0.0035
    chip.height = 0.007 if wax else 0.019
    chip.radial_segments = 5
    chip.rings = 2
    chip.material = material
    burst.draw_pass_1 = chip
    add_child(burst)
    return burst


func inspect(index: int, immediate := false) -> void:
    preset = index
    hud.select_preset(index)
    if immediate:
        move_camera(1.0)


func move_camera(amount: float) -> void:
    camera.position = camera.position.lerp(EYES[preset], amount)
    camera_target = camera_target.lerp(TARGETS[preset], amount)
    camera.look_at(camera_target)
    camera.fov = lerpf(camera.fov, FOVS[preset], amount)
    focus_band = lerpf(focus_band, FOCUS_BANDS[preset], amount)
    var focus_distance := camera.position.distance_to(camera_target)
    dof.dof_blur_near_distance = maxf(camera.near, focus_distance - focus_band)
    dof.dof_blur_far_distance = focus_distance + focus_band
    dof.dof_blur_amount = lerpf(0.10, 0.24, 1.0 - clampf((focus_band - 0.17) / 1.33, 0.0, 1.0))


## Critically damped spring. State is position and velocity.
static func settle(state: Vector2, goal: float, speed: float, delta: float) -> Vector2:
    var error := state.x - goal
    var drift := state.y + speed * error
    var decay := exp(-speed * delta)
    return Vector2(goal + (error + drift * delta) * decay, (state.y - speed * drift * delta) * decay)


func break_seal() -> void:
    if seal_state == Seal.INTACT:
        seal_state = Seal.CUTTING
        foley.cue("brass", 0.74)


func fracture() -> void:
    seal_state = Seal.OPEN
    for i in 7:
        var shard: MeshInstance3D = seal.get_node("Shard%d" % i)
        var body := RigidBody3D.new()
        body.mass = 0.011
        body.linear_damp = 0.50
        body.angular_damp = 0.7
        add_child(body)
        body.global_transform = shard.global_transform
        var collision := CollisionShape3D.new()
        collision.shape = shard.mesh.create_convex_shape()
        body.add_child(collision)
        shard.reparent(body)
        var angle := TAU * (i + 0.5) / 7.0
        body.linear_velocity = Vector3(cos(angle) * 0.49 - 0.12, 0.77 + i * 0.047, sin(angle) * 0.42)
        body.angular_velocity = Vector3(sin(angle) * 9.0, 3.0 + i, cos(angle) * 7.0)
        shard_bodies.append(body)
    seal.hide()
    wax_burst.restart()
    wax_burst.emitting = true
    letter_reveal.show()
    foley.cue("wax")


func animate_letter(delta: float) -> void:
    if seal_state == Seal.INTACT:
        return
    cut_time = minf(1.42, cut_time + delta)
    if cut_time < CUT_TIME:
        var stroke := smoothstep(0.0, CUT_TIME, cut_time)
        opener.position = opener_home.lerp(CONTACT, stroke) + Vector3.UP * sin(PI * stroke) * 0.12
        opener.rotation.y = lerpf(0.53, PI, stroke)
    else:
        if seal_state == Seal.CUTTING:
            fracture()
        var ease_out := smoothstep(CUT_TIME, 1.26, cut_time)
        opener.position = CONTACT.lerp(opener_home, ease_out) + Vector3.UP * sin(ease_out * PI) * 0.20
        opener.rotation.y = lerpf(PI, 0.53, ease_out)
        var unfold := smoothstep(CUT_TIME, 1.32, cut_time)
        letter_reveal.rotation.x = -1.28 * (1.0 - unfold)
        letter_reveal.scale.z = lerpf(0.06, 1.0, unfold)


func adjust_focus(direction: int) -> void:
    focus_goal = clampf(focus_goal + direction * 0.112, 0.0, 1.0)


func adjust_tempo(direction: int) -> void:
    tempo_goal = clampf(tempo_goal + direction * 0.125, 0.0, 1.0)
    foley.cue("brass", 0.68 + tempo_goal * 0.22)


func bpm() -> float:
    return lerpf(44.0, 180.0, tempo.x)


func tap_morse() -> void:
    morse.y = -6.4
    spark_energy = 1.8
    spark.restart()
    spark.emitting = true
    foley.cue("morse")


func adjust_dial(direction: int) -> void:
    dial_goal = clampf(dial_goal + direction, 0.0, 1.0)


func toggle_clasp() -> void:
    clasp_open = not clasp_open
    foley.cue("brass", 0.48)


func _physics_process(delta: float) -> void:
    advance(delta)


func advance(delta: float) -> void:
    move_camera(1.0 - exp(-5.8 * delta))
    animate_letter(delta)

    focus = settle(focus, focus_goal, 8.9, delta)
    collar.rotation.y = -focus.x * TAU * 0.86
    plate.set_shader_parameter("focus", focus.x)
    var tooth := roundi(focus.x * 32.0)
    if tooth != last_focus_tooth:
        foley.cue("brass", 1.13 + tooth * 0.009)
        last_focus_tooth = tooth

    tempo = settle(tempo, tempo_goal, 10.6, delta)
    weight.position.y = lerpf(0.367, 0.102, tempo.x)
    var before := int(beat_phase / PI)
    beat_phase += delta * bpm() * PI / 60.0
    if int(beat_phase / PI) != before:
        foley.cue("tick", 0.81 + tempo.x * 0.39 + (before % 2) * 0.07)
    beat_phase = fposmod(beat_phase, TAU)
    pendulum.rotation.z = cos(beat_phase) * 0.36

    morse.y += (-morse.x * 1430.0 - morse.y * 23.0) * delta
    morse.x += morse.y * delta
    lever.rotation.x = -morse.x
    spark_energy *= exp(-23.0 * delta)
    contact_light.light_energy = spark_energy

    dial = settle(dial, dial_goal, 7.5, delta)
    vernier.rotation.y = -dial.x * 1.86
    caustic.rotation.y = -0.34 + 0.32 * dial.x
    caustic_material.set_shader_parameter("detent", dial.x)
    if absf(dial.x - dial_goal) < 0.034 and dial_detent != roundi(dial_goal):
        dial_detent = roundi(dial_goal)
        foley.cue("brass", 0.65)

    clasp_spring = settle(clasp_spring, float(clasp_open), 12.8, delta)
    clasp.rotation.x = -clasp_spring.x * 0.94
    hud.update_readout(preset, seal_state == Seal.OPEN, focus.x, bpm(), dial_detent)


func click_at(point: Vector2) -> void:
    var origin := camera.project_ray_origin(point)
    var target := origin + camera.project_ray_normal(point) * camera.far
    var result := get_world_3d().direct_space_state.intersect_ray(
        PhysicsRayQueryParameters3D.create(origin, target, 2))
    if result.is_empty():
        return
    var selected: int = result.collider.get_meta("preset")
    if selected == 6:
        toggle_clasp()
        return
    inspect(selected)
    match selected:
        1: break_seal()
        4: tap_morse()


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            click_at(event.position)
        elif preset == 2:
            match event.button_index:
                MOUSE_BUTTON_WHEEL_UP: adjust_focus(1)
                MOUSE_BUTTON_WHEEL_DOWN: adjust_focus(-1)
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    var key: int = event.physical_keycode
    if key >= KEY_0 and key <= KEY_5:
        inspect(key - KEY_0)
        return
    match key:
        KEY_ESCAPE:
            get_tree().quit()
        KEY_E:
            if preset == 2:
                adjust_focus(1)
            else:
                inspect(1)
                break_seal()
        KEY_Q:
            if preset == 2:
                adjust_focus(-1)
        KEY_UP, KEY_DOWN, KEY_T:
            if preset == 3 or key == KEY_T:
                inspect(3)
                if key == KEY_T and tempo_goal >= 1.0:
                    tempo_goal = 0.0
                    foley.cue("brass", 0.68)
                else:
                    adjust_tempo(-1 if key == KEY_DOWN else 1)
        KEY_SPACE:
            inspect(4)
            tap_morse()
        KEY_LEFT, KEY_RIGHT, KEY_G:
            if preset == 5 or key == KEY_G:
                inspect(5)
                adjust_dial(-1 if key == KEY_LEFT or (key == KEY_G and dial_goal > 0.5) else 1)
