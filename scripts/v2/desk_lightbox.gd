extends Control

signal completed(aligned: bool, speck_found: bool)
signal closed_early
signal deflection_completed

const P := preload("res://scripts/v2/theme_palette.gd")
const Actions := preload("res://scripts/v2/input_actions.gd")
const OverlayMath := preload("res://scripts/cambridge/overlay_math.gd")
const PENCIL := Color(0.28, 0.23, 0.18, 0.84)
const COPY_INK := Color(0.60, 0.23, 0.12, 0.92)
const COPY_NUMBER := Vector2(0.42, -0.41)
const NORTH_TAIL := Vector2(-0.13, -0.28)
const NORTH_TIP := Vector2(-0.13, -0.41)
const LOUPE_DIAMETER := 176.0
const PAN_SPEED := 0.45
const LOUPE_SPEED := 420.0
const FINE_SCALE := 0.25
const SUN_CENTER := Vector2(-0.095, -0.04)
const SHIFT_MAGNIFICATION := 400.0
const SOLAR_RADIUS_ARCSECONDS := 960.0
const DETENT_SHIFTS := [0.0, 1.75 / 2.0, 1.75]

var flipped := false
var angle_deg := 0.0
var offset := Vector2.ZERO
var aligned := false
var speck_found := false

var _audio: Node
var _dragging := false
var _loupe_by_mouse := true
var _loupe_point := Vector2.ZERO
var _rotation_direction := 0.0
var _rotation_repeat := 0.0
var _paper_width := 1.0
var _flip_tween: Tween
var _align_progress := 0.0
var _align_tween: Tween
var _speck_phase := 0.0
var _clues: Array[String] = []
var _stars := OverlayMath.star_points()
var _font := P.serif_font()
var _plaque: PanelContainer
var _actions: HBoxContainer
var _status: Label
var _prompt_gamepad := false
var _log: Label
var _loupe_button: Button
var _rotate_left: Button
var _rotate_right: Button
var _report_button: Button
var _leave_button: Button
var _preview_row: HBoxContainer
var _preview_prompt: Label
var _detents: Array[Button] = []
var _preview_index := 0
var _preview_shift := 0.0
var _preview_tween: Tween

@onready var _copy: BackBufferCopy = $BackBufferCopy
@onready var _loupe: ColorRect = $Loupe


func _ready() -> void:
	var plaque := PanelContainer.new()
	plaque.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	plaque.offset_left = -165
	plaque.offset_right = 165
	plaque.offset_top = 7
	plaque.offset_bottom = 7
	plaque.grow_horizontal = GROW_DIRECTION_BOTH
	plaque.mouse_filter = MOUSE_FILTER_IGNORE
	plaque.add_theme_stylebox_override("panel", P.panel_box(Color("#241912"), P.BRASS, 1, 12, 3, 2, 4))
	add_child(plaque)
	_plaque = plaque

	var heading := VBoxContainer.new()
	heading.add_theme_constant_override("separation", 0)
	heading.mouse_filter = MOUSE_FILTER_IGNORE
	plaque.add_child(heading)
	heading.add_child(P.make_label("v2.cambridge.lightbox.heading", 26, P.PAPER, true, HORIZONTAL_ALIGNMENT_CENTER))
	_status = P.make_label("", 17, P.BRASS_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER)
	P.bind_caption(_status, P.serif_font, _alignment_caption)
	_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.add_child(_status)

	_log = P.make_label("", 16, P.PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)
	P.bind_caption(_log, P.serif_font, func(): return "\n".join(_clues.map(L.t)))
	_log.anchor_left = 0.10
	_log.anchor_right = 0.90
	_log.anchor_top = 0.81
	_log.anchor_bottom = 0.92
	_log.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_log)

	var actions := HBoxContainer.new()
	actions.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	actions.offset_top = -62
	actions.offset_bottom = -16
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	actions.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(actions)
	_actions = actions
	_add_action(actions, "v2.cambridge.lightbox.flip", _flip)
	_rotate_left = _add_action(actions, "", _rotate.bind(-0.5))
	P.bind_caption(_rotate_left, P.serif_font, func(): return "LT −0.5°" if Actions.gamepad else "Q −0.5°")
	_rotate_right = _add_action(actions, "", _rotate.bind(0.5))
	P.bind_caption(_rotate_right, P.serif_font, func(): return "+0.5° RT" if Actions.gamepad else "+0.5° E")
	_loupe_button = _add_action(actions, "v2.cambridge.lightbox.loupe", _toggle_loupe)
	_loupe_button.toggle_mode = true
	_add_action(actions, "v2.menu.reset", _reset)
	_leave_button = _add_action(actions, "v2.cambridge.lightbox.leave", _leave)
	_report_button = _add_action(actions, "v2.cambridge.lightbox.report", _report, "brass")

	_build_deflection_controls()
	resized.connect(queue_redraw)
	_update_alignment()


func open_desk(p_audio: Node) -> void:
	_audio = p_audio
	_loupe_point = _glass().get_center()
	_loupe_by_mouse = true
	_rotation_direction = 0.0
	show()
	P.refresh_caption(_status)


func use_study_backdrop() -> void:
	var materials: ShaderMaterial = $Materials.material.duplicate()
	materials.set_shader_parameter("room_behind", true)
	$Materials.material = materials


func focus_controls() -> void:
	if aligned:
		_report_button.grab_focus()
	else:
		_actions.get_child(0).grab_focus()


func _build_deflection_controls() -> void:
	_preview_row = HBoxContainer.new()
	_preview_row.name = "DeflectionControls"
	_preview_row.anchor_right = 1.0
	_preview_row.anchor_top = 0.725
	_preview_row.anchor_bottom = 0.725
	_preview_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_preview_row.add_theme_constant_override("separation", 12)
	_preview_row.hide()
	add_child(_preview_row)

	var stamp := P.make_label("v2.cambridge.deflection.stamp", 17)
	stamp.autowrap_mode = TextServer.AUTOWRAP_OFF
	stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_preview_row.add_child(stamp)
	var group := ButtonGroup.new()
	var selected := P.panel_box(P.INK_SOFT, P.BRASS_DARK, 2, 18, 10, 3, 0)
	var focus := P.panel_box(Color.TRANSPARENT, P.BRASS, 2, 0, 0, 3, 0)
	for caption in ["0″", "0.87″", "1.75″"]:
		var button := _add_action(_preview_row, caption, _select_detent.bind(_detents.size()))
		P.bind_caption(button, P.serif_font, func(): return caption)
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected)
		button.add_theme_stylebox_override("focus", focus)
		button.add_theme_color_override("font_pressed_color", P.PAPER)
		button.add_theme_color_override("font_hover_pressed_color", P.PAPER)
		_detents.append(button)
	_detents[0].set_pressed_no_signal(true)
	_preview_prompt = P.make_label("", 17)
	_preview_prompt.autowrap_mode = TextServer.AUTOWRAP_OFF
	_preview_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	P.bind_caption(_preview_prompt, P.serif_font, func():
		return L.t("v2.cambridge.deflection.pad" if Actions.gamepad else "v2.cambridge.deflection.keys"))
	_preview_row.add_child(_preview_prompt)
	_add_action(_preview_row, "v2.cambridge.deflection.continue", _continue_deflection)


func open_deflection() -> void:
	_plaque.hide()
	_log.hide()
	_actions.hide()
	_loupe_button.set_pressed_no_signal(false)
	_toggle_loupe()
	P.refresh_caption(_preview_prompt)
	_preview_row.show()
	show()
	_detents[0].grab_focus()
	queue_redraw()


func _select_detent(index: int) -> void:
	if index == _preview_index:
		return
	_preview_index = index
	_audio.play_sfx("brass_tick")
	if _preview_tween:
		_preview_tween.kill()
	if GameSettings.reduced_motion:
		_set_preview_shift(DETENT_SHIFTS[index])
	else:
		_preview_tween = create_tween().set_trans(Tween.TRANS_SINE)
		_preview_tween.tween_method(_set_preview_shift, _preview_shift, DETENT_SHIFTS[index], 0.24)


func _set_preview_shift(arcseconds: float) -> void:
	_preview_shift = arcseconds
	queue_redraw()


func _continue_deflection() -> void:
	hide()
	deflection_completed.emit()


func _add_action(row: HBoxContainer, title: String, action: Callable, variant := "paper") -> Button:
	var button := P.make_button(title, variant, 17)
	button.pressed.connect(action)
	row.add_child(button)
	return button


func _glass() -> Rect2:
	var plate_size := size * Vector2(0.72, 0.68)
	return Rect2(size * Vector2(0.5, 0.46) - plate_size * 0.5, plate_size)


func _plate_point(point: Vector2) -> Vector2:
	var plate := _glass()
	return plate.get_center() + point * plate.size


func _paper_point(point: Vector2) -> Vector2:
	point.x *= _paper_width
	return _plate_point(point.rotated(deg_to_rad(angle_deg)) + offset)


func _draw() -> void:
	var plate := _glass()
	var line_ink := Color(0.29, 0.24, 0.19, 0.095)
	for i in range(1, 100):
		var along := Vector2(i, i) * plate.size / 100.0
		var tick := 9.0 if i % 10 == 0 else (6.0 if i % 5 == 0 else 3.0)
		for y in [plate.position.y, plate.end.y]:
			draw_line(Vector2(plate.position.x + along.x, y),
				Vector2(plate.position.x + along.x, y + (tick if y == plate.position.y else -tick)), PENCIL)
		for x in [plate.position.x, plate.end.x]:
			draw_line(Vector2(x, plate.position.y + along.y),
				Vector2(x + (tick if x == plate.position.x else -tick), plate.position.y + along.y), PENCIL)
	if not _preview_row.visible:
		draw_multiline(_grid_strokes(plate), line_ink, 1.0)

	var source_tilt := deg_to_rad(OverlayMath.SOURCE_TILT_DEG)
	_draw_north(_plate_point(NORTH_TAIL.rotated(source_tilt)), _plate_point(NORTH_TIP.rotated(source_tilt)), PENCIL)
	draw_string(_font, _plate_point(Vector2(-0.455, -0.397)), "14", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, PENCIL)
	if _preview_row.visible:
		_draw_deflection(line_ink)
		return

	# A silver image has a soft skirt and a dense core. Keep every centroid on the plate data.
	for i in _stars.size():
		var center := _plate_point(_stars[i])
		var radius := 2.7 + 0.28 * (i % 5)
		draw_circle(center, radius + 2.6, Color(0.29, 0.19, 0.12, 0.12), true, -1.0, true)
		draw_circle(center, radius + 1.2, Color(0.24, 0.16, 0.11, 0.26), true, -1.0, true)
		draw_circle(center, radius, P.INK, true, -1.0, true)

	var speck := _plate_point(OverlayMath.speck_point())
	draw_circle(speck, 2.4, Color(1.0, 0.99, 0.94, 0.48), true, -1.0, true)

	_draw_paper()
	if aligned:
		for i in _stars.size():
			var bloom := _align_progress * _stars.size() - i
			if bloom <= 0.0:
				break
			var center := _plate_point(_stars[i])
			var pulse := clampf(bloom, 0.0, 1.0)
			draw_arc(center, 9.0, 0.0, TAU, 32, Color(P.BRASS_DARK, 0.85 * pulse), 1.65, true)
			if pulse < 1.0:
				draw_arc(center, lerpf(9.0, 19.0, pulse), 0.0, TAU, 32, Color(P.BRASS_BRIGHT, 1.0 - pulse), 1.65, true)
		var glint := 0.5 + 0.5 * sin(_speck_phase * 3.0)
		draw_arc(speck, lerpf(5.0, 7.0, glint), 0.0, TAU, 24, Color(P.BRASS_BRIGHT, 0.38 + 0.24 * glint), 1.3, true)
		draw_circle(speck, 1.8, Color(P.PAPER, 0.60 + 0.26 * glint), true, -1.0, true)


func _solar_radius() -> float:
	return size.y / 12.0


func _deflected_point(reference: Vector2) -> Vector2:
	var radial := reference - _plate_point(SUN_CENTER)
	var radius := _solar_radius()
	# Convert the limb shift to canvas pixels, then attenuate it by radius / r.
	var limb_shift := _preview_shift * SHIFT_MAGNIFICATION * radius / SOLAR_RADIUS_ARCSECONDS
	return reference + radial * (limb_shift * radius / radial.length_squared())


func _grid_strokes(plate: Rect2) -> PackedVector2Array:
	var strokes := PackedVector2Array()
	for i in range(1, 10):
		var along := Vector2(i, i) * plate.size / 10.0
		strokes.append(plate.position + Vector2(along.x, 10))
		strokes.append(Vector2(plate.position.x + along.x, plate.end.y - 10))
		strokes.append(plate.position + Vector2(10, along.y))
		strokes.append(Vector2(plate.end.x - 10, plate.position.y + along.y))
	return strokes


func _preview_strokes() -> Dictionary:
	var sun := _plate_point(SUN_CENTER)
	var radius := _solar_radius()
	var grid := PackedVector2Array()
	var limb := PackedVector2Array()
	var engraving := PackedVector2Array()
	var trails := PackedVector2Array()
	var glyphs := PackedVector2Array()

	var straight := _grid_strokes(_glass())
	for i in range(0, straight.size(), 2):
		_append_outside_disc(grid, straight[i], straight[i + 1], sun, radius + 1.0)
	for i in 96:
		var start := Vector2.from_angle(i * TAU / 96.0)
		var end := Vector2.from_angle((i + 1) * TAU / 96.0)
		limb.append(sun + start * (radius + 1.5))
		limb.append(sun + end * (radius + 1.5))
		engraving.append(sun + start * (radius + 5.0))
		engraving.append(sun + end * (radius + 5.0))
	for tick in 36:
		var radial := Vector2.from_angle(tick * TAU / 36.0)
		engraving.append(sun + radial * (radius + 5.0))
		engraving.append(sun + radial * (radius + 8.0))
	for star in _stars:
		var reference := _plate_point(star)
		var displaced := _deflected_point(reference)
		for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			_append_outside_disc(engraving, reference - axis * 6.0, reference + axis * 6.0, sun, radius + 1.0)
			_append_outside_disc(glyphs, displaced - axis * 3.5, displaced + axis * 3.5, sun, radius + 1.5)
		if not reference.is_equal_approx(displaced):
			_append_outside_disc(trails, reference, displaced, sun, radius + 1.0)
	return {"grid": grid, "limb": limb, "engraving": engraving, "trails": trails, "glyphs": glyphs}


func _append_outside_disc(strokes: PackedVector2Array, start: Vector2, end: Vector2, sun: Vector2, radius: float) -> void:
	var axis := start.direction_to(end)
	var distance := start.distance_to(end)
	var projection := (sun - start).dot(axis)
	var half_gap_squared := radius * radius - sun.distance_squared_to(start + axis * projection)
	if half_gap_squared <= 0.0:
		strokes.append(start)
		strokes.append(end)
		return
	var half_gap := sqrt(half_gap_squared)
	var enter := projection - half_gap
	var exit := projection + half_gap
	if enter > 0.0:
		strokes.append(start)
		strokes.append(start + axis * enter if enter < distance else end)
	if exit < distance:
		strokes.append(start + axis * exit if exit > 0.0 else start)
		strokes.append(end)


func _draw_deflection(grid_ink: Color) -> void:
	var strokes := _preview_strokes()
	draw_multiline(strokes.grid, grid_ink, 1.0)
	draw_multiline(strokes.limb, P.INK_SOFT, 1.5, true)
	draw_multiline(strokes.engraving, PENCIL, 1.0, true)
	if not strokes.trails.is_empty():
		draw_multiline(strokes.trails, Color(PENCIL, 0.34), 1.0, true)
	draw_multiline(strokes.glyphs, P.INK, 2.0, true)


func _draw_paper() -> void:
	var outline := PackedVector2Array()
	for corner in [Vector2(-0.46, -0.45), Vector2(0.46, -0.45), Vector2(0.46, 0.45), Vector2(-0.46, 0.45)]:
		outline.append(_paper_point(corner))
	# Godot cannot triangulate the edge-on sheet.
	if absf(_paper_width) > 0.002:
		var shadow := Transform2D(0.0, Vector2(2, 3)) * outline
		draw_colored_polygon(shadow, Color(0.25, 0.16, 0.08, 0.14))
		for i in 64:
			var foot := _paper_point(Vector2(lerpf(-0.45, 0.45, i / 63.0), 0.45))
			draw_line(foot + Vector2(1, 0), foot + Vector2(4, 4), Color(PENCIL, 0.32), 1.0, true)
		draw_colored_polygon(outline, Color(1.0, 0.95, 0.81, 0.32))
		# Short laid-paper fibres travel with the tracing through the flip and rotation.
		for i in 132:
			var fibre := Vector2(fposmod(i * 0.618034, 0.88), fposmod(i * 0.414214, 0.86))
			fibre -= Vector2(0.445, 0.43)
			var tip := fibre + Vector2(0.009 + 0.008 * (i % 3), 0.0016 * sin(i))
			draw_line(_paper_point(fibre), _paper_point(tip), Color(0.50, 0.36, 0.20, 0.14), 1, true)
	outline.append(outline[0])
	draw_polyline(outline, Color(0.47, 0.34, 0.19, 0.68), 1.4, true)
	draw_line(outline[0], outline[1], Color(1.0, 0.97, 0.84, 0.75), 1.2, true)

	var angle := deg_to_rad(angle_deg)
	var dots := OverlayMath.transformed_copy(flipped, angle_deg, offset)
	for i in dots.size():
		var point := (dots[i] - offset).rotated(-angle)
		var center := _paper_point(point)
		if i == dots.size() - 1:
			for dash in 3:
				var start := TAU * dash / 3.0
				draw_arc(center, 2.8, start, start + PI / 3.0, 6, COPY_INK, 1.0, true)
		else:
			draw_arc(center, 4.2, 0.0, TAU, 18, COPY_INK, 1.5, true)
			draw_circle(center, 1.2, COPY_INK, true, -1.0, true)

	var facing := 1.0 if flipped else -1.0
	var arrow_x := -0.04 * facing
	_draw_north(_paper_point(Vector2(arrow_x, -0.28)), _paper_point(Vector2(arrow_x, -0.41)), COPY_INK)
	var number := Vector2(-COPY_NUMBER.x * facing, COPY_NUMBER.y)
	draw_set_transform(_paper_point(number), angle, Vector2(facing * _paper_width, 1.0))
	draw_string(_font, Vector2(-13, 0), "14", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, COPY_INK)
	draw_set_transform(Vector2.ZERO)


func _draw_north(tail: Vector2, tip: Vector2, ink: Color) -> void:
	var direction := (tip - tail).normalized()
	draw_line(tail, tip, ink, 1.4, true)
	for angle in [-0.47, 0.47]:
		draw_line(tip, tip - direction.rotated(angle) * 9.0, ink, 1.4, true)
	draw_string(_font, tip + Vector2(-6, -4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)


func _gui_input(event: InputEvent) -> void:
	if _preview_row.visible:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed and _glass().has_point(event.position)
			if _dragging:
				_inspect(event.position)
		elif event.pressed and _glass().has_point(event.position):
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP: _rotate(0.5)
				MOUSE_BUTTON_WHEEL_DOWN: _rotate(-0.5)
	elif event is InputEventMouseMotion and _dragging:
		_dragging = bool(event.button_mask & MOUSE_BUTTON_MASK_LEFT)
		if _dragging:
			offset += event.relative / _glass().size
			_update_alignment()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	Actions.track_family(event)
	if _preview_row.visible:
		return
	if event.is_action_pressed(Actions.CANCEL) and not event.is_action_pressed(Actions.PAUSE):
		_leave()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		_loupe_by_mouse = true
		return
	var arrow := _direction_event(event, Actions.LB_ARROWS)
	var loupe_move := _loupe.visible and (arrow or _direction_event(event, Actions.LB_LOUPE_MOVE))
	var rotation := float(event.is_action_pressed(Actions.LB_ROT_CW)) - float(event.is_action_pressed(Actions.LB_ROT_CCW))
	if loupe_move or event.is_action_pressed(Actions.LB_LOUPE):
		_loupe_by_mouse = false
	if event.is_action_pressed(Actions.LB_FLIP):
		_flip()
	elif rotation != 0.0:
		if event is InputEventKey or rotation != _rotation_direction:
			_rotate(rotation * 0.5)
			_rotation_direction = rotation
			_rotation_repeat = 0.3
	elif event.is_action_pressed(Actions.LB_LOUPE):
		_loupe_button.set_pressed_no_signal(not _loupe_button.button_pressed)
		_toggle_loupe()
	elif event.is_action_pressed(Actions.LB_RESET):
		_reset()
	elif not (arrow or loupe_move or _direction_event(event, Actions.LB_PAN)):
		return
	if aligned:
		_report_button.grab_focus()
	elif get_viewport().gui_get_focus_owner() == null:
		_leave_button.grab_focus()
	get_viewport().set_input_as_handled()


func _direction_event(event: InputEvent, actions: Array) -> bool:
	for action in actions:
		if event.is_action_pressed(action, true, event is InputEventJoypadMotion):
			return true
	return false


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _prompt_gamepad != Actions.gamepad:
		_prompt_gamepad = Actions.gamepad
		P.refresh_caption(_status)
		P.refresh_caption(_rotate_left)
		P.refresh_caption(_rotate_right)
		P.refresh_caption(_preview_prompt)
	if _preview_row.visible:
		return
	var arrows := Input.get_vector.callv(Actions.LB_ARROWS) as Vector2
	var pan := Input.get_vector.callv(Actions.LB_PAN) as Vector2
	if not _loupe.visible:
		pan = (pan + arrows).limit_length()
	if not pan.is_zero_approx():
		var speed := PAN_SPEED * (FINE_SCALE if Input.is_action_pressed(Actions.LB_FINE) else 1.0)
		var was_aligned := aligned
		offset += pan * speed * delta
		_update_alignment()
		if aligned and not was_aligned:
			_report_button.grab_focus()
	var rotation := float(Input.is_action_pressed(Actions.LB_ROT_CW)) - float(Input.is_action_pressed(Actions.LB_ROT_CCW))
	if rotation == 0.0:
		_rotation_direction = 0.0
	elif rotation == _rotation_direction:
		_rotation_repeat -= delta
		if _rotation_repeat <= 0.0:
			var was_aligned := aligned
			_rotate(rotation * 0.5)
			_rotation_repeat = 0.15
			if aligned and not was_aligned:
				_report_button.grab_focus()
	if aligned and not GameSettings.reduced_motion:
		_speck_phase += delta
		queue_redraw()
	if _loupe.visible:
		if _loupe_by_mouse:
			_loupe_point = get_local_mouse_position()
		else:
			var stick := Input.get_vector.callv(Actions.LB_LOUPE_MOVE) as Vector2
			var plate := _glass()
			_loupe_point = (_loupe_point + (arrows + stick).limit_length() * LOUPE_SPEED * delta).clamp(plate.position, plate.end)
		_loupe.position = _loupe_point - Vector2.ONE * LOUPE_DIAMETER * 0.5
		_inspect(_loupe_point)


func _flip() -> void:
	_audio.play_sfx("paper_flip")
	flipped = not flipped
	if _flip_tween:
		_flip_tween.kill()
	if GameSettings.reduced_motion:
		_paper_width = 1.0
	else:
		_paper_width = -_paper_width
		_flip_tween = create_tween()
		_flip_tween.tween_method(_set_paper_width, _paper_width, 1.0, 0.20).set_trans(Tween.TRANS_SINE)
	_update_alignment()


func _set_paper_width(width: float) -> void:
	_paper_width = width
	queue_redraw()


func _rotate(delta: float) -> void:
	angle_deg = wrapf(angle_deg + delta, -180.0, 180.0)
	_audio.play_sfx("brass_tick")
	_update_alignment()


func _reset() -> void:
	if _flip_tween:
		_flip_tween.kill()
	_paper_width = 1.0
	flipped = false
	angle_deg = 0.0
	offset = Vector2.ZERO
	_update_alignment()


func _update_alignment() -> void:
	var was_aligned := aligned
	aligned = OverlayMath.alignment(flipped, angle_deg, offset)
	if aligned and not was_aligned:
		_audio.play_sfx("settle")
		if GameSettings.reduced_motion:
			_align_progress = 1.0
		else:
			_align_tween = create_tween().set_trans(Tween.TRANS_SINE)
			_align_tween.tween_method(_set_align_progress, 0.0, 1.0, 1.1)
	elif not aligned:
		if _align_tween:
			_align_tween.kill()
			_align_tween = null
		_align_progress = 0.0
	P.refresh_caption(_status)
	_report_button.visible = aligned
	_leave_button.visible = not aligned
	queue_redraw()


func _alignment_caption() -> String:
	if aligned:
		return L.t("v2.cambridge.lightbox.aligned")
	if flipped:
		return L.t("v2.cambridge.lightbox.pad_flipped_prompt" if Actions.gamepad else "v2.cambridge.lightbox.flipped_prompt")
	return L.t("v2.cambridge.lightbox.pad_align_prompt" if Actions.gamepad else "v2.cambridge.lightbox.align_prompt")


func _set_align_progress(progress: float) -> void:
	_align_progress = progress
	queue_redraw()


func _toggle_loupe() -> void:
	var enabled := _loupe_button.button_pressed
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT if enabled else BackBufferCopy.COPY_MODE_DISABLED
	_loupe.visible = enabled


func _inspect(point: Vector2) -> void:
	if not _loupe.visible:
		return
	if not flipped and point.distance_to(_paper_point(COPY_NUMBER)) < 30.0:
		_log_clue("v2.cambridge.lightbox.mirrored_number")
	var tilt := deg_to_rad(OverlayMath.SOURCE_TILT_DEG)
	if point.distance_to(_plate_point(((NORTH_TAIL + NORTH_TIP) * 0.5).rotated(tilt))) < 42.0:
		_log_clue("v2.cambridge.lightbox.tilted_arrow")
	if aligned and point.distance_to(_plate_point(OverlayMath.speck_point())) < 19.0:
		speck_found = true
		_log_clue("v2.cambridge.lightbox.faint_speck")


func _log_clue(clue: String) -> void:
	if clue not in _clues:
		_clues.append(clue)
		P.refresh_caption(_log)


func _leave() -> void:
	hide()
	closed_early.emit()


func _report() -> void:
	hide()
	completed.emit(aligned, speck_found)
