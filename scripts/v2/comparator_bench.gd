extends Node2D
## Standalone Príncipe measurement vignette. The main game's darkroom owns its route.

const Sim := preload("res://scripts/eclipse_sim.gd")
const Plate := preload("res://scripts/plate_render.gd")
const P := preload("res://scripts/v2/theme_palette.gd")
const Actions := preload("res://scripts/v2/input_actions.gd")
const Optics := preload("res://shaders/v2/comparator_glass.gdshader")
const Lamp := preload("res://shaders/v2/comparator_lamplight.gdshader")

const SEED := 1919
const TABLE := Vector2(1600, 900)
const TRAY := Vector2(200, 661)
const SEAT := Vector2(690, 614)
const EYE := Vector2(690, 327)
const WHEEL := Vector2(691, 747)
const WHEEL_SWEEP := TAU * 0.75
const STEP := 0.02
const INK := Color("#422f27")

var _sim := Sim.new(SEED)
var _eclipse_print: Texture2D
var _oxford_print: Texture2D
var _star: Vector2
var _glass: Node2D
var _negative: TextureRect
var _comparison: TextureRect
var _wheel: Sprite2D
var _seat_button: Button
var _blink_button: Button
var _wheel_control: Control
var _record_button: Button
var _dial_caption: Label
var _result: Label
var _pen: Node2D
var _seated := false
var _oxford := false
var _zoom := false
var _dial := 0.0
var _picked := false
var _grab := Vector2.ZERO
var _turning := false
var _wheel_angle := 0.0
var _wheel_value := 0.0
var _held := &""
var _repeat := 0.0
var _recorded := {}
var _ink_progress := 0.0
var _ink_tween: Tween


static func load_plate(sim) -> void:
	sim.plates.append(sim.develop({"clear": 14.0, "cloudy": 0.25,
		"duration": 15.0, "sunlit": false, "drive_trail": -0.12}, 0))


func _ready() -> void:
	GameSettings.load_settings()
	load_plate(_sim)
	_eclipse_print = Plate.render(_sim, _sim.plates[0])
	_oxford_print = Plate.render(_sim, null)
	_star = Vector2.ONE * (Plate.SIZE * 0.5) + _sim.star_offsets[0] * Plate.SUN_PX

	var bench := Sprite2D.new()
	bench.texture = preload("res://assets/art/stages/comparator_bench.jpg")
	bench.position = TABLE * 0.5
	bench.scale = Vector2.ONE * TABLE.x / bench.texture.get_width()
	bench.material = ShaderMaterial.new()
	bench.material.shader = Lamp
	add_child(bench)

	_glass = Node2D.new()
	_glass.position = TRAY
	_glass.draw.connect(func():
		_glass.draw_rect(Rect2(-107, -89, 222, 182), Color("#31261e"))
		_glass.draw_rect(Rect2(-110, -94, 220, 184), Color("#242323"))
		_glass.draw_rect(Rect2(-110, -94, 220, 184), Color("#bcb9b0"), false, 2.0)
		_glass.draw_line(Vector2(-107, -91), Vector2(-44, -91), Color("#f5ebd7"), 2.5, true))
	add_child(_glass)
	var print_glass := _optic(_glass, Vector2.ZERO, Vector2(208, 174), false)
	print_glass.texture = _eclipse_print

	_negative = _optic(self, EYE, Vector2.ONE * 210)
	_negative.draw.connect(_reticle.bind(_negative))
	_comparison = _optic(self, EYE + Vector2(50, 0), Vector2.ONE * 96)
	_comparison.draw.connect(_reticle.bind(_comparison))
	_comparison.texture = _eclipse_print

	_wheel = Sprite2D.new()
	_wheel.texture = preload("res://assets/art/stages/comparator_wheel.png")
	_wheel.position = WHEEL
	_wheel.scale = Vector2.ONE * 124.0 / _wheel.texture.get_width()
	add_child(_wheel)

	_seat_button = _button(self, Rect2(59, 539, 286, 261), "", _seat, false)
	_caption(_seat_button, Rect2(20, 215, 246, 45), L.t("v2.comparator.seat"), 23)
	_blink_button = _button(self, Rect2(489, 99, 402, 46), "", _blink)
	_wheel_control = _button(self, Rect2(WHEEL - Vector2.ONE * 67, Vector2.ONE * 134), "", Callable(), false)
	_dial_caption = _caption(self, Rect2(478, 823, 424, 43), "", 21)

	var page := Node2D.new()
	page.position = Vector2(1268, 226)
	page.rotation = -0.049
	add_child(page)
	_caption(page, Rect2(4, 34, 246, 80), L.t("v2.comparator.entry") % _sim.plates[0].number, 24, false)
	_result = _caption(page, Rect2(4, 291, 246, 54), "", 24, false)
	_record_button = _button(page, Rect2(7, 370, 235, 61), L.t("v2.darkroom.viewer.record"), _record, false)
	_record_button.add_theme_color_override("font_color", INK)
	_pen = Node2D.new()
	_pen.draw.connect(_draw_notebook)
	page.add_child(_pen)

	for control in [_blink_button, _wheel_control, _record_button]:
		control.focus_mode = Control.FOCUS_NONE
	_record_button.disabled = true
	_blink_button.disabled = true
	get_viewport().size_changed.connect(_fit)
	_fit()
	_update()
	_seat_button.grab_focus()


func _fit() -> void:
	var available := get_viewport_rect().size
	scale = Vector2.ONE * minf(available.x / TABLE.x, available.y / TABLE.y)
	position = (available - TABLE * scale) * 0.5


func _caption(parent: Node, bounds: Rect2, text: String, px: int, slip := true) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = bounds.position
	label.size = bounds.size
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if slip:
		label.add_theme_stylebox_override("normal", P.panel_box(P.PAPER, P.BRASS_DARK, 1, 8, 1, 0, 2))
	label.add_theme_font_override("font", P.serif_font())
	label.add_theme_color_override("font_color", INK)
	GameSettings.track_font(label, px)
	parent.add_child(label)
	return label


func _button(parent: Node, bounds: Rect2, text: String, action: Callable, slip := true) -> Button:
	var button := Button.new()
	button.position = bounds.position
	button.size = bounds.size
	button.text = text
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", P.serif_font())
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_focus_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_disabled_color", Color("#6c5444"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, P.panel_box(P.PAPER, P.BRASS_DARK, 1, 7, 1, 0, 2) if slip else StyleBoxEmpty.new())
	var focus := P.panel_box(Color.TRANSPARENT, P.BRASS_BRIGHT, 2, 0, 0, 2, 0)
	button.add_theme_stylebox_override("focus", focus)
	GameSettings.track_font(button, 23)
	parent.add_child(button)
	if action.is_valid():
		button.pressed.connect(action)
	return button


func _optic(parent: Node, center: Vector2, extent: Vector2, aperture := true) -> TextureRect:
	var lens := TextureRect.new()
	lens.position = center - extent * 0.5
	lens.size = extent
	lens.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = Optics
	material.set_shader_parameter("aperture", aperture)
	material.set_shader_parameter("star_uv", _star / float(Plate.SIZE))
	lens.material = material
	parent.add_child(lens)
	return lens


func _seat() -> void:
	_seated = true
	_seat_button.hide()
	_blink_button.disabled = false
	_record_button.disabled = false
	var order: Array[Control] = [_blink_button, _wheel_control, _record_button]
	for i in order.size():
		order[i].focus_mode = Control.FOCUS_ALL
		order[i].focus_neighbor_top = order[i].get_path_to(order[i - 1])
		order[i].focus_neighbor_bottom = order[i].get_path_to(order[(i + 1) % order.size()])
	if GameSettings.reduced_motion:
		_glass.position = SEAT
		_glass.scale = Vector2.ONE * 0.43
	else:
		var travel := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		travel.tween_property(_glass, "position", SEAT, 0.43)
		travel.tween_property(_glass, "scale", Vector2.ONE * 0.43, 0.43)
	_blink_button.grab_focus()
	_update()


func _blink() -> void:
	_oxford = not _oxford
	_update()


func _update() -> void:
	var dual := GameSettings.reduced_motion
	_negative.visible = _seated
	_comparison.visible = _seated and dual
	_negative.texture = _oxford_print if _oxford or dual else _eclipse_print
	_negative.size = Vector2.ONE * (96 if dual else 210)
	_negative.position = EYE - _negative.size * 0.5 - Vector2(50 if dual else 0, 0)
	for lens in [_negative, _comparison]:
		(lens.material as ShaderMaterial).set_shader_parameter("crop", 0.14 if _zoom else 0.24)
		lens.queue_redraw()
	var view := "comparison" if dual else ("oxford" if _oxford else "eclipse")
	_blink_button.text = L.t("v2.darkroom.viewer.blink")
	if _seated:
		_blink_button.text = L.t("v2.comparator." + view)
	_dial_caption.text = L.t("v2.darkroom.viewer.dial") % _dial
	_wheel.rotation = _dial / 3.5 * WHEEL_SWEEP


func _reticle(lens: TextureRect) -> void:
	var radial: Vector2 = _sim.star_offsets[0].normalized()
	var tangent := radial.orthogonal()
	var zero := lens.size * 0.5
	var dx: float = _sim.reading_for_value(_dial) * lens.size.x / (Plate.SIZE * (0.14 if _zoom else 0.24))
	var needle := zero + radial * dx
	var arm := lens.size.x * 0.16
	lens.draw_dashed_line(zero - tangent * arm, zero + tangent * arm, Color("#413d3a"), 1.0, 3.0, true, true)
	for color in [Color("#f2ebe0"), Color("#45342b")]:
		var width := 3.0 if color.r > 0.5 else 1.2
		lens.draw_line(needle - tangent * arm, needle - tangent * 5.0, color, width, true)
		lens.draw_line(needle + tangent * 5.0, needle + tangent * arm, color, width, true)


func _input(event: InputEvent) -> void:
	if _held != &"" and event.is_action_released(_held):
		_held = &""
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point := to_local(event.position)
		if not _seated and event.pressed and Rect2(TRAY - Vector2(141, 122), Vector2(286, 261)).has_point(point):
			_picked = true
			_grab = point - TRAY
		elif _picked and not event.pressed:
			_picked = false
			if point.distance_to(SEAT) <= 100.0 or Rect2(TRAY - Vector2(141, 122), Vector2(286, 261)).has_point(point):
				_seat()
			else:
				_glass.position = TRAY
		elif _seated and event.pressed and point.distance_to(WHEEL) < 67.0:
			_turning = true
			_wheel_value = _dial
			_wheel_angle = (point - WHEEL).angle()
			_wheel_control.grab_focus()
		elif _turning and not event.pressed:
			_turning = false
		else:
			return
	elif event is InputEventMouseMotion and (_picked or _turning):
		var point := to_local(event.position)
		if _picked:
			_glass.position = point - _grab
		else:
			var angle := (point - WHEEL).angle()
			_wheel_value = clampf(_wheel_value + angle_difference(_wheel_angle, angle) * 3.5 / WHEEL_SWEEP, -0.5, 3.0)
			_wheel_angle = angle
			_set_dial(_wheel_value)
	elif _seated and event.is_action_pressed(Actions.DR_BLINK):
		_blink()
	elif _seated and event.is_action_pressed(Actions.DR_ZOOM):
		_zoom = not _zoom
		_update()
	elif _seated and (_dial_input(event, Actions.DR_DIAL_LEFT) or _dial_input(event, Actions.DR_DIAL_RIGHT)):
		pass
	else:
		return
	get_viewport().set_input_as_handled()


func _dial_input(event: InputEvent, action: StringName) -> bool:
	if not event.is_action_pressed(action, true, true):
		return false
	if _held != action:
		_set_dial(_dial + _step(action))
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			_held = action
			_repeat = 0.25
	return true


func _process(delta: float) -> void:
	if _held == &"":
		return
	if not Input.is_action_pressed(_held):
		_held = &""
		return
	_repeat -= delta
	if _repeat <= 0.0:
		var steps := 1 + floori(-_repeat / 0.03)
		_repeat += steps * 0.03
		_set_dial(_dial + steps * _step(_held))


func _step(action: StringName) -> float:
	return -STEP if action == Actions.DR_DIAL_LEFT else STEP


func _set_dial(value: float) -> void:
	_dial = clampf(snappedf(value, STEP), -0.5, 3.0)
	_update()


func _record() -> void:
	var plate: Dictionary = _sim.plates[0]
	plate.reading = _sim.reading_for_value(_dial)
	plate.read = true
	plate.included = true
	_recorded = _sim.measurement(plate)
	_result.text = "%+.2f″  ±%.2f″" % [_recorded.value, _recorded.sigma]
	if _ink_tween:
		_ink_tween.kill()
	if GameSettings.reduced_motion:
		_write_ink(1.0)
	else:
		_write_ink(0.0)
		_ink_tween = create_tween()
		_ink_tween.tween_method(_write_ink, 0.0, 1.0, 0.85)


func _write_ink(progress: float) -> void:
	_ink_progress = progress
	_pen.queue_redraw()


func _plot_x(value: float) -> float:
	return remap(value, -0.85, 3.35, 13.0, 238.0)


func _draw_notebook() -> void:
	var axis := Color(INK, 0.65)
	_pen.draw_line(Vector2(13, 264), Vector2(238, 262), axis, 1.3, true)
	for mark in [-0.5, 0.0, Sim.HALF, Sim.EINSTEIN, 3.0]:
		var x := _plot_x(mark)
		_pen.draw_line(Vector2(x - 0.5, 257), Vector2(x, 269), axis, 1.3, true)
		var font := P.serif_font()
		var px := GameSettings.fs(15)
		var caption := "%.2f" % mark
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		_pen.draw_string(font, Vector2(x - width * 0.5, 288), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, axis)
	if _recorded.is_empty():
		return
	var x := _plot_x(_recorded.value)
	var lo := Vector2(_plot_x(_recorded.value - _recorded.sigma), 232)
	var hi := Vector2(_plot_x(_recorded.value + _recorded.sigma), 231)
	_stroke(lo, hi, 0.0, 0.48, 2.4)
	_stroke(lo + Vector2(-0.8, -8), lo + Vector2(1.4, 6), 0.48, 0.63, 1.8)
	_stroke(hi + Vector2(-0.9, -7), hi + Vector2(0.9, 7), 0.63, 0.78, 1.9)
	_stroke(Vector2(x - 2, 233), Vector2(x + 2, 228), 0.78, 1.0, 5.0)


func _stroke(from: Vector2, to: Vector2, start: float, finish: float, width: float) -> void:
	var progress := clampf(inverse_lerp(start, finish, _ink_progress), 0.0, 1.0)
	if progress > 0.0:
		_pen.draw_line(from, from.lerp(to, progress), INK, width, true)
