class_name V2StageView
extends Control
## Reusable 2.5D copperplate stage backdrop with subtle mouse parallax,
## atmospheric lighting overlay, ambient rain/ember particles, and diegetic brass hotspots.

const P := preload("res://scripts/v2/theme_palette.gd")
const VIGNETTE_SHADER := preload("res://shaders/v2/paper_vignette.gdshader")
const DEPTH_SHADER := preload("res://shaders/v2/engraving_depth.gdshader")
const Settings := preload("res://scripts/settings.gd")

const MIDDLE_DEPTH := 0.5
const FOREGROUND_DEPTH := 0.9

signal hotspot_clicked(id: String)

var _bg_holder: Control
var _bg_rect: TextureRect
var _depth_plate: MeshInstance2D
var _depth_mat: ShaderMaterial
var _atmosphere: ColorRect
var _atmosphere_mat: ShaderMaterial
var _lamp_center: Vector2
var _lamp_flicker: float
var _hotspot_layer: Control
var _hotspots := {}
var _target_parallax := Vector2.ZERO
var _cur_parallax := Vector2.ZERO
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS

	_bg_holder = Control.new()
	_bg_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_holder)

	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Slight overscan so parallax never exposes edges.
	_bg_rect.offset_left = -24
	_bg_rect.offset_top = -18
	_bg_rect.offset_right = 24
	_bg_rect.offset_bottom = 18
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_holder.add_child(_bg_rect)

	_atmosphere = ColorRect.new()
	_atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atmosphere_mat = ShaderMaterial.new()
	_atmosphere_mat.shader = VIGNETTE_SHADER
	_atmosphere.material = _atmosphere_mat
	add_child(_atmosphere)

	_hotspot_layer = Control.new()
	_hotspot_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hotspot_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_hotspot_layer)

func set_stage_texture(path: String) -> void:
	_bg_rect.texture = P.load_tex(path)


func set_depth_plate(path: String, depth_map: Texture2D, eclipse: bool) -> void:
	# The four depth planes share vertices through the etched transition bands.
	# This keeps the original ink and paper continuous at maximum travel.
	const COLUMNS := 112
	const ROWS := 64
	var vertices := PackedVector2Array()
	var indices := PackedInt32Array()
	for y in range(ROWS + 1):
		for x in range(COLUMNS + 1):
			vertices.append(Vector2(float(x) / COLUMNS, float(y) / ROWS))
			if x < COLUMNS and y < ROWS:
				var top := y * (COLUMNS + 1) + x
				var bottom := top + COLUMNS + 1
				indices.append_array([top, top + 1, bottom, top + 1, bottom + 1, bottom])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	_depth_mat = ShaderMaterial.new()
	_depth_mat.shader = DEPTH_SHADER
	_depth_mat.set_shader_parameter("depth_map", depth_map)
	_depth_mat.set_shader_parameter("eclipse", eclipse)
	_depth_plate = MeshInstance2D.new()
	_depth_plate.mesh = mesh
	_depth_plate.texture = P.load_tex(path)
	_depth_plate.material = _depth_mat
	_bg_rect.hide()
	_bg_holder.add_child(_depth_plate)
	resized.connect(_layout_depth_plate)
	_layout_depth_plate()


func _layout_depth_plate() -> void:
	var tex_size := _depth_plate.texture.get_size()
	var cover := (size + Vector2(48, 36)) / tex_size
	_depth_plate.scale = tex_size * maxf(cover.x, cover.y)
	_depth_plate.position = (size - _depth_plate.scale) * 0.5


func set_atmosphere(vignette: float, tint: Color, lamp_center := Vector2(0.5, 0.45), lamp_color := Color(1.0, 0.78, 0.42), lamp_intensity := 0.0, lamp_flicker := 0.0) -> void:
	_lamp_center = lamp_center
	_lamp_flicker = lamp_flicker
	_atmosphere_mat.set_shader_parameter("vignette_strength", vignette)
	_atmosphere_mat.set_shader_parameter("tint_color", tint)
	_atmosphere_mat.set_shader_parameter("lamp_center", lamp_center)
	_atmosphere_mat.set_shader_parameter("lamp_color", lamp_color)
	_atmosphere_mat.set_shader_parameter("lamp_intensity", lamp_intensity)
	_atmosphere_mat.set_shader_parameter("lamp_flicker", lamp_flicker)


func clear_hotspots() -> void:
	for child in _hotspot_layer.get_children():
		child.queue_free()
	_hotspots.clear()


func add_hotspot(id: String, norm_pos: Vector2, title: String, subtitle: String = "", emphasized: bool = false, depth := 0.0) -> Button:
	var btn := Button.new()
	btn.name = "Hotspot_" + id
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.anchor_left = norm_pos.x
	btn.anchor_right = norm_pos.x
	btn.anchor_top = norm_pos.y
	btn.anchor_bottom = norm_pos.y
	btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	btn.grow_vertical = Control.GROW_DIRECTION_BOTH
	btn.text = ("✦ " + title) if emphasized else ("◇ " + title)
	if not subtitle.is_empty():
		btn.tooltip_text = subtitle
	P.style_button(btn, "brass" if emphasized else "paper", 18)
	btn.custom_minimum_size = Vector2(150, 42)
	btn.set_meta("emphasized", emphasized)
	btn.set_meta("base_title", title)
	btn.set_meta("depth", depth)
	btn.pressed.connect(func(): hotspot_clicked.emit(id))
	_hotspot_layer.add_child(btn)
	_hotspots[id] = btn
	return btn


func set_hotspot_state(id: String, visible_: bool, title: String = "", emphasized: bool = false) -> void:
	if not _hotspots.has(id):
		return
	var btn: Button = _hotspots[id]
	btn.visible = visible_
	if not title.is_empty():
		btn.text = ("✦ " + title) if emphasized else ("◇ " + title)
		P.style_button(btn, "brass" if emphasized else "paper", 18)
		btn.set_meta("emphasized", emphasized)


func set_hotspots_interactive(enabled: bool) -> void:
	_hotspot_layer.visible = enabled


func _process(delta: float) -> void:
	if not Settings.reduced_motion:
		_time += delta
		var vp := get_viewport_rect().size
		if vp.x > 0.0 and vp.y > 0.0:
			var mp := get_viewport().get_mouse_position()
			var norm := (mp / vp).clamp(Vector2.ZERO, Vector2.ONE) - Vector2(0.5, 0.5)
			_target_parallax = -norm * Vector2(18.0, 12.0)
		_cur_parallax = _cur_parallax.lerp(_target_parallax, minf(delta * 4.5, 1.0))
	else:
		_cur_parallax = Vector2.ZERO

	if _depth_plate == null:
		_bg_holder.position = _cur_parallax
	else:
		_depth_mat.set_shader_parameter("pointer_shift", _cur_parallax / _depth_plate.scale)
		_depth_mat.set_shader_parameter("motion_time", _time)
		_atmosphere_mat.set_shader_parameter("lamp_center", _lamp_center + _cur_parallax * MIDDLE_DEPTH / size)
		_atmosphere_mat.set_shader_parameter("lamp_flicker", 0.0 if Settings.reduced_motion else _lamp_flicker)

	for btn: Button in _hotspots.values():
		if _depth_plate != null:
			var anchor := Vector2(btn.anchor_left, btn.anchor_top) * _hotspot_layer.size
			btn.position = anchor + _cur_parallax * float(btn.get_meta("depth"))
		if btn.get_meta("emphasized", false):
			btn.modulate.a = 1.0 if Settings.reduced_motion else 0.92 + 0.08 * sin(_time * 3.1)
