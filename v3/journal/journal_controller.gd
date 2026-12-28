extends CanvasLayer

signal closed

const Copy := preload("res://v3/journal/journal_copy.gd")
const Ink := preload("res://v3/journal/page_ink.gd")
const PAGE_SHADER := preload("res://v3/journal/page_turn.gdshader")
const PAGE_EDGE_SHADER := preload("res://v3/journal/page_edge.tres")
const BenchFinish := preload("res://slice3d/assets/instrument/model.gd")
const CLOSED_HINGE := -PI
const HINGE_HEIGHT := 0.033
const COVER_TOP := 2.0 * HINGE_HEIGHT + 0.008

var is_open := false
var spread_index := 0
var reduced_motion := false
var _locale := _normalize_locale(TranslationServer.get_locale())
var _record: Dictionary = {}
var _turn_target := -1
var _pose := 0.0
var _pose_tween: Tween
var _turn_tween: Tween
var _left: ShaderMaterial
var _right: ShaderMaterial
var _curl: ShaderMaterial
var _page_edges: Dictionary[MeshInstance3D, ShaderMaterial] = {}

@onready var _surface: SubViewportContainer = $View
@onready var _world: SubViewport = $View/World
@onready var _camera: Camera3D = $View/World/Camera
@onready var _lamp: SpotLight3D = $View/World/Lamp
@onready var _book: Node3D = $View/World/Book
@onready var _hinge: Node3D = $View/World/Book/Binding/LeftHalf
@onready var _leaf: MeshInstance3D = $View/World/Book/Binding/TurnLeaf
@onready var _left_ink: SubViewport = $View/World/PaperLeft
@onready var _right_ink: SubViewport = $View/World/PaperRight
@onready var _incoming_left: SubViewport = $View/World/IncomingLeft
@onready var _incoming_right: SubViewport = $View/World/IncomingRight
@onready var _rustle: AudioStreamPlayer = $PaperRustle
@onready var _cover: Label3D = $View/World/CoverLettering
@onready var _action: Button = $BookAction


func _ready() -> void:
	_camera.look_at(Vector3(0, 0.025, 0))
	_lamp.look_at(Vector3(0, 0.025, 0))
	_apply_cover_finishes()
	_cover.reparent(_hinge, false)
	_left = _resting_page(_hinge, 1.0, -HINGE_HEIGHT)
	_right = _resting_page(_leaf.get_parent_node_3d(), 0.0, 0.0)
	_curl = _paper_material(0.0)
	_curl.set_shader_parameter("turning", true)
	_leaf.material_override = _curl
	_leaf.custom_aabb = AABB(Vector3(-0.20, 0, -0.135), Vector3(0.40, 0.24, 0.27))
	_leaf.hide()
	_world.size_changed.connect(_position_book)
	_action.pressed.connect(_toggle_journal)
	var focus := _action.get_theme_stylebox("focus").duplicate() as StyleBoxFlat
	focus.border_color = Color("#d9d9d9")
	_action.add_theme_stylebox_override("focus", focus)
	_action.grab_focus()
	_apply_pose(float(is_open))
	_refresh_ink()
	_refresh_locale()
	_refresh_action()


func open_journal() -> void:
	if not is_open:
		is_open = true
		_move_book(1.0)
		_refresh_action()


func close_journal() -> void:
	if is_open:
		is_open = false
		if _turn_target >= 0:
			_turn_tween.kill()
			_finish_turn()
		_move_book(0.0)
		_refresh_action()
		closed.emit()


func _toggle_journal() -> void:
	if is_open:
		close_journal()
	else:
		open_journal()


func turn_next() -> void:
	_turn(1)


func turn_prev() -> void:
	_turn(-1)


func set_locale(language: String) -> void:
	_locale = _normalize_locale(language)
	if is_node_ready():
		_refresh_ink()
		_refresh_locale()
		_refresh_action()


func _refresh_locale() -> void:
	var font: Font = Ink.FONTS[_locale]
	_cover.font = font
	_cover.font_size = 58 if _locale == "en" else 64
	_cover.scale.x = 0.60 if _locale == "en" else 1.0
	_cover.text = "EXPEDITION\nFIELD JOURNAL\n1919" if _locale == "en" else "%s\n1919" % Copy.LABELS[_locale][0]
	_action.add_theme_font_override("font", font)


func _refresh_action() -> void:
	var anchor := 0.0 if is_open else 0.633333
	var top := 24.0 if is_open else -45.0
	_action.set_anchor_and_offset(SIDE_TOP, anchor, top, true)
	_action.set_anchor_and_offset(SIDE_BOTTOM, anchor, top + 45.0)
	_action.text = Copy.LABELS[_locale][4 if is_open else 3]
	for edge in _page_edges:
		edge.material_override = _page_edges[edge] if is_open else null


func _normalize_locale(language: String) -> String:
	var normalized := language.replace("-", "_")
	if not Copy.SPREADS.has(normalized):
		normalized = normalized.get_slice("_", 0)
	return normalized if Copy.SPREADS.has(normalized) else "en"


## Partial update. A supplied plates dictionary replaces the plate snapshot.
## Keys 1 through 16 map to cloud transmission fractions; omitted plates are blank.
func update_expedition_data(data: Dictionary) -> void:
	_record.merge(data.duplicate(true), true)
	if is_node_ready():
		_refresh_ink()


func _move_book(target: float) -> void:
	if not is_node_ready():
		return
	if _pose_tween:
		_pose_tween.kill()
	if reduced_motion:
		_apply_pose(target)
	else:
		_pose_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pose_tween.tween_method(_apply_pose, _pose, target, 0.55)


func _apply_pose(value: float) -> void:
	_pose = value
	_hinge.rotation.z = lerpf(CLOSED_HINGE, 0.0, value)
	_position_book()


func _position_book() -> void:
	var view_size := Vector2(_world.size)
	var aspect := view_size.x / view_size.y
	var open_scale := minf(1.0, aspect / 1.34)
	var scale_factor := lerpf(0.39 * open_scale, open_scale, _pose)
	var closed_center := _camera.project_position(view_size * Vector2(0.87, 0.79), 0.69)
	var closed_origin := closed_center - Vector3(0.096, COVER_TOP, 0) * 0.39 * open_scale
	_book.position = closed_origin.lerp(Vector3.ZERO, _pose)
	_book.scale = Vector3.ONE * scale_factor


func _turn(direction: int) -> void:
	var target := spread_index + direction
	if not is_open or _turn_target >= 0 or target < 0 or target > Copy.last_spread(_record):
		return
	if _pose < 1.0 and not reduced_motion:
		return
	_rustle.play()
	if reduced_motion:
		spread_index = target
		_refresh_ink()
		return
	_turn_target = target
	_refresh_ink()
	var start := 0.0 if direction > 0 else 1.0
	_set_turn_progress(start)
	_leaf.show()
	_turn_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn_tween.tween_method(_set_turn_progress, start, 1.0 - start, 0.64)
	_turn_tween.tween_callback(_finish_turn)


func _set_turn_progress(value: float) -> void:
	_curl.set_shader_parameter("progress", value)
	# Shader-only movement does not invalidate the spotlight's cached shadow.
	_lamp.shadow_enabled = _lamp.shadow_enabled


func _finish_turn() -> void:
	spread_index = _turn_target
	_turn_target = -1
	_leaf.hide()
	_refresh_ink()


func _refresh_ink() -> void:
	_paint(_left_ink, spread_index, false)
	_paint(_right_ink, spread_index, true)
	var left := _left_ink.get_texture()
	var right := _right_ink.get_texture()
	if _turn_target >= 0:
		_paint(_incoming_left, _turn_target, false)
		_paint(_incoming_right, _turn_target, true)
		if _turn_target > spread_index:
			right = _incoming_right.get_texture()
			_curl.set_shader_parameter("front_ink", _right_ink.get_texture())
			_curl.set_shader_parameter("back_ink", _incoming_left.get_texture())
		else:
			left = _incoming_left.get_texture()
			_curl.set_shader_parameter("front_ink", _incoming_right.get_texture())
			_curl.set_shader_parameter("back_ink", _left_ink.get_texture())
	_left.set_shader_parameter("back_ink", left)
	_left.set_shader_parameter("front_ink", left)
	_right.set_shader_parameter("front_ink", right)
	_right.set_shader_parameter("back_ink", right)


func _paint(viewport: SubViewport, index: int, right: bool) -> void:
	var canvas := viewport.get_node("Ink") as Ink
	canvas.set_page(index, right, _locale, _record)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _paper_material(progress: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PAGE_SHADER
	material.set_shader_parameter("progress", progress)
	return material


func _resting_page(parent: Node3D, progress: float, height: float) -> ShaderMaterial:
	var page := MeshInstance3D.new()
	var material := _paper_material(progress)
	page.mesh = _leaf.mesh
	page.material_override = material
	page.position.y = height
	page.custom_aabb = AABB(Vector3(-0.20, 0.029, -0.132), Vector3(0.40, 0.005, 0.264))
	parent.add_child(page)
	return material


func _apply_cover_finishes() -> void:
	var leather := StandardMaterial3D.new()
	leather.albedo_texture = preload("res://v3/journal/assets/brown_leather_albedo_1k.jpg")
	leather.albedo_color = Color("#b19885")
	leather.normal_enabled = true
	leather.normal_texture = preload("res://v3/journal/assets/brown_leather_nor_gl_1k.jpg")
	leather.roughness_texture = preload("res://v3/journal/assets/brown_leather_rough_1k.jpg")

	var cloth := StandardMaterial3D.new()
	cloth.albedo_texture = preload("res://v3/acts/act2_voyage/assets/wool_diffuse.jpg")
	cloth.albedo_color = Color("#594635")
	cloth.normal_enabled = true
	cloth.normal_texture = preload("res://v3/acts/act2_voyage/assets/wool_nor_gl.jpg")
	cloth.roughness = 0.87
	cloth.uv1_scale = Vector3(3, 3, 1)

	var noise := FastNoiseLite.new()
	noise.seed = 1919
	noise.frequency = 0.13
	var grain := NoiseTexture2D.new()
	grain.width = 96
	grain.height = 96
	grain.seamless = true
	grain.noise = noise
	var peel := grain.duplicate() as NoiseTexture2D
	peel.as_normal_map = true
	var brass := BenchFinish._finish(&"LacqueredBrass", grain, peel, Color8(190, 150, 85), 1.0, Vector2(0.30, 0.55))
	brass.set_shader_parameter("bench_reflection", 0.62)
	brass.set_shader_parameter("brass_highlight", 1.0)
	brass.set_shader_parameter("handled_brass", true)

	var finishes := {"Worn brown leather": leather, "Dark brown bookcloth": cloth, "Lacquered brass": brass}
	var page_edge_finishes: Dictionary[String, ShaderMaterial] = {}
	for mesh: MeshInstance3D in _book.find_children("*", "MeshInstance3D"):
		var original := mesh.mesh.surface_get_material(0) as StandardMaterial3D
		var name_ := original.resource_name
		if finishes.has(name_):
			mesh.material_override = finishes[name_]
		elif mesh != _leaf and name_.begins_with("Paper edge"):
			if not page_edge_finishes.has(name_):
				var edge := ShaderMaterial.new()
				edge.shader = PAGE_EDGE_SHADER
				edge.set_shader_parameter("paper_color", original.albedo_color)
				page_edge_finishes[name_] = edge
			_page_edges[mesh] = page_edge_finishes[name_]


func _input(event: InputEvent) -> void:
	if not _surface.is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_J:
		get_viewport().set_input_as_handled()
		_toggle_journal()
		return
	elif is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_journal()
		return
	elif is_open and event.is_action_pressed("ui_left"):
		turn_prev()
	elif is_open and event.is_action_pressed("ui_right"):
		turn_next()
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _surface.is_visible_in_tree() or not (event is InputEventMouseButton
			and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var hit = _page_at(event.position)
	if hit == null:
		return
	if not is_open:
		open_journal()
	elif hit.x < 0.0:
		turn_prev()
	else:
		turn_next()
	get_viewport().set_input_as_handled()


func _page_at(screen: Vector2) -> Variant:
	var point := _surface.make_canvas_position_local(screen) * Vector2(_world.size) / _surface.size
	var inverse := _book.global_transform.affine_inverse()
	var origin := inverse * _camera.project_ray_origin(point)
	var direction := inverse.basis * _camera.project_ray_normal(point)
	var hit = Plane(Vector3.UP, 0.032 if is_open else COVER_TOP).intersects_ray(origin, direction)
	var left_edge := -0.20 if is_open else -0.018
	if hit != null and hit.x >= left_edge and hit.x <= 0.20 and absf(hit.z) <= 0.143:
		return hit
	return null
