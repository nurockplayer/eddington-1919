extends VBoxContainer

const P := preload("res://scripts/v2/theme_palette.gd")
const MODES := ["v2.voyage.diagram.flat", "v2.voyage.diagram.newton", "v2.voyage.diagram.einstein"]
const PLATE_SIZE := Vector2(500, 250)
const STAR := Vector2(26, 112)
const SUN := Vector2(250, 178)
const SUN_RADIUS := 53.0
const ANGLE_STEP := PI / 30.0

var buttons: Array[Button] = []
var _mode := 0
var _etching := Control.new()


func _ready() -> void:
	add_theme_constant_override("separation", 7)
	_etching.mouse_filter = MOUSE_FILTER_IGNORE
	_etching.size_flags_vertical = SIZE_EXPAND_FILL
	_etching.custom_minimum_size.y = 150
	_etching.draw.connect(_draw_plate)
	add_child(_etching)
	add_child(P.make_label("v2.voyage.diagram.legend", 18, P.INK_SOFT, true, HORIZONTAL_ALIGNMENT_CENTER))
	var selector := HBoxContainer.new()
	selector.add_theme_constant_override("separation", 6)
	add_child(selector)
	var group := ButtonGroup.new()
	for mode in MODES.size():
		var button := P.make_button(MODES[mode], "compact", 18)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = group
		button.set_pressed_no_signal(mode == _mode)
		var selected := P.panel_box(P.BRASS_DARK, P.BRASS, 2, 12, 6)
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected)
		button.add_theme_stylebox_override("focus", P.panel_box(Color.TRANSPARENT, P.BRASS_BRIGHT, 2, 12, 6, 3, 0))
		button.add_theme_color_override("font_pressed_color", P.PAPER_SOFT)
		button.add_theme_color_override("font_hover_pressed_color", P.PAPER_SOFT)
		button.pressed.connect(_select.bind(mode))
		selector.add_child(button)
		buttons.append(button)


func _select(mode: int) -> void:
	_mode = mode
	_etching.queue_redraw()


func ray_points() -> PackedVector2Array:
	# The printed arcseconds are rounded. The drawing uses exact angular steps.
	var slope := tan(_mode * ANGLE_STEP)
	var ray := PackedVector2Array([STAR])
	for x in range(220, 311, 5):
		var t := (x - 220) / 90.0
		ray.append(Vector2(x, STAR.y + 45.0 * slope * t * t))
	ray.append(Vector2(474, STAR.y + (474.0 - 265.0) * slope))
	return ray


func _grid_point(point: Vector2) -> Vector2:
	if _mode != 2:
		return point
	var toward_sun := SUN - point
	return point + toward_sun.normalized() * 19.0 * exp(-pow(toward_sun.length() / 103.0, 2))


func _draw_plate() -> void:
	var unit := minf(_etching.size.x / PLATE_SIZE.x, _etching.size.y / PLATE_SIZE.y)
	_etching.draw_set_transform((_etching.size - PLATE_SIZE * unit) * 0.5, 0, Vector2.ONE * unit)
	_etching.draw_rect(Rect2(Vector2.ZERO, PLATE_SIZE), P.PAPER)
	var grid_ink := Color(P.INK_MUTED, 0.40)
	for x in range(25, 500, 25):
		var meridian := PackedVector2Array()
		for y in range(10, 241, 5):
			meridian.append(_grid_point(Vector2(x, y)))
		_etching.draw_polyline(meridian, grid_ink, 0.9, true)
	for y in range(25, 250, 25):
		var parallel := PackedVector2Array()
		for x in range(10, 491, 5):
			parallel.append(_grid_point(Vector2(x, y)))
		_etching.draw_polyline(parallel, grid_ink, 0.9, true)
	_etching.draw_rect(Rect2(Vector2(4, 4), PLATE_SIZE - Vector2(8, 8)), P.BRASS_DARK, false, 1.0)
	_etching.draw_circle(SUN, SUN_RADIUS, P.PAPER_DARK, true, -1.0, true)
	var diagonal := Vector2(1, -1).normalized()
	for offset in range(-48, 49, 4):
		var mid := SUN + diagonal.orthogonal() * offset
		var half_chord := diagonal * sqrt(49.0 * 49.0 - offset * offset)
		_etching.draw_line(mid - half_chord, mid + half_chord, grid_ink, 0.9, true)
	_etching.draw_circle(SUN, SUN_RADIUS, P.INK_SOFT, false, 1.6, true)
	_etching.draw_circle(SUN, SUN_RADIUS - 3, P.BRASS_DARK, false, 0.9, true)

	var ray := ray_points()
	var observer := ray[-1]
	var tangent := (observer - ray[-2]).normalized()
	var apparent := observer - tangent * ((observer.x - STAR.x) / tangent.x)
	_etching.draw_polyline(ray, P.INK, 2.2, true)
	_etching.draw_dashed_line(apparent, ray[-2], P.BRASS_DARK, 1.6, 6.0, true, true)
	for axis in [Vector2(6, 0), Vector2(0, 6)]:
		_etching.draw_line(STAR - axis, STAR + axis, P.INK, 1.8, true)
	_etching.draw_circle(apparent, 5.0, P.BRASS_DARK, false, 1.5, true)
