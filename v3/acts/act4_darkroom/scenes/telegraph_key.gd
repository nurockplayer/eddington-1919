extends Node3D

# One space is a letter gap and three are a word gap. The decimal point is inked too.
const DISPATCH := ".---- .-.-.- --... .....   . .. -. ... - . .. -."
const STEP := 0.0044
const STAMP := 0.042
const INLET := -0.036
const LEADER := 0.036
const PAPER_X := 0.127
const PAPER_WIDTH := 0.016
const REEL_RADIUS := 0.03
const KNOB_LAYER := 1 << 19
const KEY_THROW := deg_to_rad(4.0)

@onready var _lever: Node3D = $Model/Lever
@onready var _spring: Node3D = $Model/Spring
@onready var _reel: Node3D = $Model/Reel

var stamped_cells: String:
	get:
		return DISPATCH.left(_strokes)

var _space_down := false
var _mouse_down := false
var _mouse_events: Array[InputEventMouseButton] = []
var _closing := false
var _travel := 0.0
var _spark_frames := 0
var _strokes := 0
var _feed := 0.0
var _paper := StandardMaterial3D.new()
var _ink := StandardMaterial3D.new()


func _ready() -> void:
	_paper.albedo_color = Color8(174, 150, 110)
	_paper.roughness = 0.89
	_paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ink.albedo_color = Color8(27, 20, 16)
	_ink.roughness = 0.95
	_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	$Strike.stream = _foley(false)
	$Rebound.stream = _foley(true)
	get_window().focus_exited.connect(_hold.bind(false, false))
	_draw_tape()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_SPACE:
		if not event.echo:
			_hold(event.pressed, _mouse_down)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_events.append(event)


func _physics_process(_delta: float) -> void:
	for event in _mouse_events:
		if event.pressed and _hits_knob(event.position):
			_hold(_space_down, true)
		elif not event.pressed and _mouse_down:
			_hold(_space_down, false)
	_mouse_events.clear()


func _hits_knob(screen: Vector2) -> bool:
	var camera := get_viewport().get_camera_3d()
	var origin := camera.project_ray_origin(screen)
	var ray := PhysicsRayQueryParameters3D.create(origin,
		origin + camera.project_ray_normal(screen) * camera.far, KNOB_LAYER)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	return get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == $KeyPick


func _hold(space: bool, mouse: bool) -> void:
	if (space or mouse) and not (_space_down or _mouse_down):
		_closing = true
	_space_down = space
	_mouse_down = mouse


func _process(delta: float) -> void:
	if _spark_frames > 0:
		_spark_frames -= 1
		$Spark.visible = _spark_frames > 0

	var down := _closing or _space_down or _mouse_down
	if not down and _travel == 1.0:
		$Rebound.play()
	_travel = move_toward(_travel, float(down), delta / (0.027 if down else 0.085))
	var angle := _travel if down else _travel * _travel
	_lever.rotation.x = angle * KEY_THROW
	_spring.scale.y = 1.0 - angle * 0.09
	if _closing and _travel == 1.0:
		_closing = false
		_spark_frames = 2
		$Spark.show()
		$Strike.play()
		_strokes = mini(_strokes + 1, DISPATCH.length())

	var next_feed := move_toward(_feed, _strokes * STEP, delta * 0.072)
	if next_feed != _feed:
		_feed = next_feed
		_reel.rotation.x = -_feed / REEL_RADIUS
		_draw_tape()


func _draw_tape() -> void:
	var result := ArrayMesh.new()
	var paper_surface := SurfaceTool.new()
	paper_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	paper_surface.set_material(_paper)
	var tip := STAMP + LEADER + _feed
	var sections := ceili((tip - INLET) / 0.006)
	for i in range(sections):
		_ribbon(paper_surface, lerpf(INLET, tip, float(i) / sections),
			lerpf(INLET, tip, float(i + 1) / sections), PAPER_WIDTH, 0.0)
	paper_surface.commit(result)

	var ink_surface := SurfaceTool.new()
	ink_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	ink_surface.set_material(_ink)
	for i in range(_strokes):
		var mark := DISPATCH[i]
		var center := STAMP + _feed - (i + 0.5) * STEP
		var half_length := 0.00165 if mark == "-" else 0.00055
		if mark != " " and center + half_length > STAMP:
			_ribbon(ink_surface, maxf(STAMP, center - half_length), center + half_length,
				0.0015, 0.00016)
	ink_surface.commit(result)
	$Tape.mesh = result


func _ribbon(surface: SurfaceTool, near_z: float, far_z: float, width: float, lift: float) -> void:
	var half_width := width * 0.5
	var a := Vector3(PAPER_X - half_width, _paper_y(near_z) + lift, near_z)
	var b := Vector3(PAPER_X + half_width, a.y, near_z)
	var c := Vector3(PAPER_X - half_width, _paper_y(far_z) + lift, far_z)
	var d := Vector3(PAPER_X + half_width, c.y, far_z)
	surface.set_normal(Vector3(0, far_z - near_z, a.y - c.y).normalized())
	for point in [a, b, c, b, d, c]:
		surface.add_vertex(point)


func _paper_y(z: float) -> float:
	return 0.033 - 0.0014 * smoothstep(INLET, 0.008, z) - 0.028 * smoothstep(0.065, 0.135, z)


func _foley(release: bool) -> AudioStreamWAV:
	const RATE := 24000
	var rng := RandomNumberGenerator.new()
	rng.seed = 1919
	var pcm := PackedByteArray()
	pcm.resize(RATE / 5) # A tenth of a second of signed 16-bit mono.
	for i in range(pcm.size() / 2):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var signal_value: float
		if release:
			signal_value = (0.17 * sin(TAU * 1370.0 * t) + 0.08 * sin(TAU * 2131.0 * t))
			signal_value *= exp(-58.0 * t)
			var stop := t - 0.031
			if stop >= 0.0:
				signal_value += (0.18 * noise + 0.12 * sin(TAU * 810.0 * stop)) * exp(-182.0 * stop)
		else:
			signal_value = (0.31 * noise + 0.22 * sin(TAU * 735.0 * t)) * exp(-213.0 * t)
			var relay := t - 0.022
			if relay >= 0.0:
				signal_value += (0.21 * noise + 0.17 * sin(TAU * 1940.0 * relay)) * exp(-121.0 * relay)
		pcm.encode_s16(i * 2, int(signal_value * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = pcm
	return wav
