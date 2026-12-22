class_name V2StageView
extends Control
## Reusable 2.5D copperplate stage backdrop with subtle mouse parallax,
## atmospheric lighting overlay, ambient rain/ember particles, and diegetic brass hotspots.

const P := preload("res://scripts/v2/theme_palette.gd")
const VIGNETTE_SHADER := preload("res://shaders/v2/paper_vignette.gdshader")
const WINDOW_RAIN := preload("res://shaders/v2/window_rain.gdshader")
const Settings := preload("res://scripts/settings.gd")

const MIDDLE_DEPTH := 0.58
const FOREGROUND_DEPTH := 0.9
const LAYER_DEPTHS := [-0.075, 0.23, MIDDLE_DEPTH, FOREGROUND_DEPTH]
const LIGHTBOX_OUTLINE := [Vector2(565, 365), Vector2(754, 363), Vector2(858, 450),
	Vector2(858, 463), Vector2(661, 476), Vector2(563, 379)]
const LIGHTBOX_CENTER := Vector2(711, 416)

signal hotspot_clicked(id: String)

class HotspotButton extends Button:
	var outline := PackedVector2Array()

	func _has_point(point: Vector2) -> bool:
		if not outline.is_empty():
			return Geometry2D.is_point_in_polygon(point, outline)
		if Rect2(Vector2.ZERO, size).has_point(point):
			return true
		var caption := get_node_or_null("Caption") as Control
		return caption != null and caption.get_rect().has_point(point)

var _bg_holder: Control
var _bg_rect: TextureRect
var _depth_layers: Array[Sprite2D] = []
var _plate_origin := Vector2.ZERO
var _rain_mat: ShaderMaterial
var _corona: Sprite2D
var _haze: Sprite2D
var _atmosphere: ColorRect
var _atmosphere_mat: ShaderMaterial
var _lamp_center: Vector2
var _lamp_flicker: float
var _hotspot_layer: Control
var _hotspots := {}
var _target_parallax := Vector2.ZERO
var _cur_parallax := Vector2.ZERO
var _time := 0.0
var _lightbox: HotspotButton
var _cue: Control
var _slip: PanelContainer
var _dolly := 0.0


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


func set_stage_texture(path: String, closeup := Rect2()) -> void:
	var texture := P.load_tex(path)
	var cropped := closeup.has_area()
	if cropped:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = closeup
		texture = atlas
		_cur_parallax = Vector2.ZERO
		_bg_holder.position = Vector2.ZERO
	_bg_rect.texture = texture
	_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE if cropped else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.offset_left = 0 if cropped else -24
	_bg_rect.offset_top = 0 if cropped else -18
	_bg_rect.offset_right = 0 if cropped else 24
	_bg_rect.offset_bottom = 0 if cropped else 18


func set_depth_layers(plates: Array[Texture2D]) -> void:
	_bg_rect.hide()
	for plate in plates:
		_depth_layers.append(_plate_sprite(_bg_holder, plate))
	resized.connect(_layout_depth_layers)
	_layout_depth_layers()


func set_eclipse_atmosphere(corona: Texture2D, haze: Texture2D) -> void:
	_corona = _plate_sprite(_depth_layers[0], corona)
	_haze = _plate_sprite(_depth_layers[0], haze)


func set_window_rain(glass: Texture2D) -> void:
	var rain := _plate_sprite(_depth_layers[0], glass)
	_rain_mat = ShaderMaterial.new()
	_rain_mat.shader = WINDOW_RAIN
	rain.material = _rain_mat


func _plate_sprite(parent: Node, plate: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture = plate
	parent.add_child(sprite)
	return sprite


func _layout_depth_layers() -> void:
	var tex_size := _depth_layers[0].texture.get_size()
	var cover := (size + Vector2(48, 36)) / tex_size
	var zoom := maxf(cover.x, cover.y)
	_plate_origin = (size - tex_size * zoom) * 0.5
	for layer in _depth_layers:
		layer.scale = Vector2(zoom, zoom)
		layer.position = _plate_origin
	if _lightbox:
		set_cambridge_dolly(_dolly)
		_layout_lightbox_cue()


func set_cambridge_dolly(progress: float) -> void:
	_dolly = progress
	var center := _plate_origin + LIGHTBOX_CENTER * _depth_layers[2].scale
	_bg_holder.scale = Vector2.ONE.lerp(Vector2(3.48, 4.94), progress)
	_bg_holder.position = center.lerp(size * Vector2(0.50, 0.46), progress) - center * _bg_holder.scale


func engrave_lightbox() -> void:
	_lightbox = _hotspots["lightbox"]
	_lightbox.self_modulate = Color.TRANSPARENT
	_cue = Control.new()
	_cue.name = "EngravingCue"
	_cue.mouse_filter = MOUSE_FILTER_IGNORE
	_cue.draw.connect(_draw_lightbox_cue)
	_lightbox.add_child(_cue)
	_slip = PanelContainer.new()
	_slip.name = "LightboxSlip"
	_slip.mouse_filter = MOUSE_FILTER_IGNORE
	_slip.add_theme_stylebox_override("panel", P.panel_box(P.PAPER, P.BRASS_DARK, 1, 12, 5, 1, 3))
	var label := P.make_label("v2.cambridge.hotspot.lightbox", 20, P.INK,
		true, HORIZONTAL_ALIGNMENT_CENTER)
	label.custom_minimum_size.x = 160.0
	_slip.add_child(label)
	_hotspot_layer.add_child(_slip)
	_lightbox.focus_entered.connect(_update_lightbox_cue)
	_lightbox.focus_exited.connect(_update_lightbox_cue)
	_lightbox.mouse_entered.connect(_cue.show)
	_lightbox.mouse_exited.connect(func(): _cue.visible = _lightbox.has_focus())
	_layout_lightbox_cue()
	_update_lightbox_cue()


func _layout_lightbox_cue() -> void:
	var plate := _depth_layers[2]
	var box := Rect2(plate.transform * Vector2(563, 363), Vector2(295, 113) * plate.scale)
	_lightbox.position = box.position
	_lightbox.size = box.size
	var outline := PackedVector2Array()
	for point: Vector2 in LIGHTBOX_OUTLINE:
		outline.append(plate.transform * point - box.position)
	_lightbox.outline = outline
	_cue.queue_redraw()
	_slip.size = _slip.get_combined_minimum_size()
	var slip_x := clampf(box.get_center().x - _slip.size.x * 0.5, 8.0, size.x - _slip.size.x - 8.0)
	_slip.position = Vector2(slip_x, box.end.y + 19.0)


func _update_lightbox_cue() -> void:
	_cue.visible = _lightbox.has_focus() or _lightbox.is_hovered()
	_slip.visible = _lightbox.has_focus()


func _draw_lightbox_cue() -> void:
	var outline := _lightbox.outline.duplicate()
	outline.append(outline[0])
	_cue.draw_polyline(outline, P.BRASS_BRIGHT, 1.5, true)
	var point := Vector2(_lightbox.size.x * 0.56, _lightbox.size.y + 1.0)
	var pointer := PackedVector2Array([point, point + Vector2(6, 11), point + Vector2(-6, 11)])
	_cue.draw_colored_polygon(pointer, P.BRASS_BRIGHT)
	_cue.draw_line(point + Vector2(-2, 7), point + Vector2(3, 10), P.BRASS_DARK, 1.0, true)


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


func add_hotspot(id: String, norm_pos: Vector2, title: String, subtitle: String = "", emphasized: bool = false, depth := 0.0, plate_relative := false) -> Button:
	var btn := HotspotButton.new()
	btn.name = "Hotspot_" + id
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.anchor_left = norm_pos.x
	btn.anchor_right = norm_pos.x
	btn.anchor_top = norm_pos.y
	btn.anchor_bottom = norm_pos.y
	btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	btn.grow_vertical = Control.GROW_DIRECTION_BOTH
	_set_hotspot_caption(btn, title, emphasized)
	if not subtitle.is_empty():
		btn.tooltip_text = subtitle
	P.style_button(btn, "brass" if emphasized else "paper", 18)
	btn.custom_minimum_size = Vector2(150, 42)
	btn.set_meta("emphasized", emphasized)
	btn.set_meta("base_title", title)
	btn.set_meta("depth", depth)
	btn.set_meta("plate_relative", plate_relative)
	btn.pressed.connect(func(): hotspot_clicked.emit(id))
	_hotspot_layer.add_child(btn)
	_hotspots[id] = btn
	return btn


func offset_hotspot_caption(btn: Button, plate_offset: Vector2) -> void:
	# Keep the original Button for input, caption sizing and keyboard focus.
	btn.self_modulate = Color.TRANSPARENT
	var caption := Control.new()
	caption.name = "Caption"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.set_meta("plate_offset", plate_offset)
	caption.draw.connect(_draw_offset_caption.bind(btn, caption))
	btn.add_child(caption)


func _draw_offset_caption(btn: Button, caption: Control) -> void:
	var style := &"normal"
	var color := &"font_color"
	match btn.get_draw_mode():
		BaseButton.DRAW_HOVER:
			style = &"hover"
			color = &"font_hover_color"
		BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED:
			style = &"pressed"
			color = &"font_pressed_color"
		BaseButton.DRAW_DISABLED:
			style = &"disabled"
			color = &"font_disabled_color"
	var rect := Rect2(Vector2.ZERO, caption.size)
	caption.draw_style_box(btn.get_theme_stylebox(style), rect)
	if btn.has_focus():
		caption.draw_style_box(btn.get_theme_stylebox("focus"), rect)
		color = &"font_focus_color"
	var font := btn.get_theme_font("font")
	var px := btn.get_theme_font_size("font_size")
	var ink := btn.get_theme_color(color)
	var baseline := (caption.size.y - font.get_height(px)) * 0.5 + font.get_ascent(px)
	var diamond_x := (btn.size.x - font.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) * 0.5
	caption.draw_string(font, Vector2(diamond_x, baseline) - caption.position, btn.text.left(1),
		HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	caption.draw_string(font, Vector2(0.0, baseline), btn.text.substr(2),
		HORIZONTAL_ALIGNMENT_CENTER, caption.size.x, px, ink)


func set_hotspot_state(id: String, visible_: bool, title: String = "", emphasized: bool = false) -> void:
	if not _hotspots.has(id):
		return
	var btn: Button = _hotspots[id]
	btn.visible = visible_
	if not title.is_empty():
		_set_hotspot_caption(btn, title, emphasized)
		P.style_button(btn, "brass" if emphasized else "paper", 18)
		btn.set_meta("emphasized", emphasized)
		btn.set_meta("base_title", title)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for btn: Button in _hotspots.values():
			var title: String = btn.get_meta("base_title")
			if title.begins_with("v2."):
				_set_hotspot_caption(btn, title, btn.get_meta("emphasized"))
				btn.add_theme_font_override("font", P.serif_font())


func _set_hotspot_caption(btn: Button, title: String, emphasized: bool) -> void:
	var caption := L.t(title) if title.begins_with("v2.") else title
	btn.text = ("◆ " if emphasized else "◇ ") + caption


func set_hotspots_interactive(enabled: bool) -> void:
	_hotspot_layer.visible = enabled


func _process(delta: float) -> void:
	if not Settings.reduced_motion:
		_time += delta
		var vp := get_viewport_rect().size
		if not _bg_rect.texture is AtlasTexture and vp.x > 0.0 and vp.y > 0.0:
			var mp := get_viewport().get_mouse_position()
			var norm := (mp / vp).clamp(Vector2.ZERO, Vector2.ONE) - Vector2(0.5, 0.5)
			var travel := Vector2(18.0, 12.0) if _depth_layers.is_empty() else Vector2(16.0, 10.0)
			_target_parallax = -norm * travel
		_cur_parallax = _cur_parallax.lerp(_target_parallax, minf(delta * 4.5, 1.0))
	else:
		_cur_parallax = Vector2.ZERO

	if _depth_layers.is_empty():
		_bg_holder.position = _cur_parallax
	else:
		for i in _depth_layers.size():
			_depth_layers[i].position = _plate_origin + _cur_parallax * LAYER_DEPTHS[i] * (1.0 - _dolly)
		if _corona != null:
			_corona.modulate.a = 0.12 + 0.76 * (0.5 - 0.5 * cos(_time * 1.48))
			_haze.position.x = 56.0 * sin(_time * 0.34)
		if _rain_mat != null:
			_rain_mat.set_shader_parameter("motion_time", 0.0 if Settings.reduced_motion else _time)
		_atmosphere_mat.set_shader_parameter("lamp_center", _lamp_center + _cur_parallax * MIDDLE_DEPTH / size)
		_atmosphere_mat.set_shader_parameter("lamp_flicker", 0.0 if Settings.reduced_motion else _lamp_flicker)

	var bounds := _hotspot_layer.size
	var inset := Vector2(8, 8)
	for btn: Button in _hotspots.values():
		if btn == _lightbox:
			_layout_lightbox_cue()
			continue
		btn.size = btn.get_combined_minimum_size()
		var norm_pos := Vector2(btn.anchor_left, btn.anchor_top)
		var anchor := norm_pos * bounds
		if btn.get_meta("plate_relative"):
			var tex_size := _bg_rect.texture.get_size()
			var cover := _bg_rect.size / tex_size
			var drawn_size := tex_size * maxf(cover.x, cover.y)
			anchor = _bg_holder.position + _bg_rect.position + _bg_rect.size * 0.5
			anchor += (norm_pos - Vector2(0.5, 0.5)) * drawn_size - btn.size * 0.5
			var caption := btn.get_node_or_null("Caption") as Control
			if caption != null:
				var offset: Vector2 = caption.get_meta("plate_offset")
				caption.position = offset * drawn_size + offset.sign() * btn.size * 0.5
				caption.size = btn.size
				caption.queue_redraw()
		elif not _depth_layers.is_empty():
			anchor += _cur_parallax * float(btn.get_meta("depth"))
		else:
			anchor -= btn.size * 0.5
		btn.position = anchor.clamp(inset, bounds - btn.size - inset)
		if btn.get_meta("emphasized", false):
			btn.modulate.a = 1.0 if Settings.reduced_motion else 0.92 + 0.08 * sin(_time * 3.1)
