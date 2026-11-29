class_name V2StageView
extends Control
## Reusable 2.5D copperplate stage backdrop with subtle mouse parallax,
## atmospheric lighting overlay, ambient rain/ember particles, and diegetic brass hotspots.

const P := preload("res://scripts/v2/theme_palette.gd")
const VIGNETTE_SHADER := preload("res://shaders/v2/paper_vignette.gdshader")
const Settings := preload("res://scripts/settings.gd")

signal hotspot_clicked(id: String)

var _bg_holder: Control
var _bg_rect: TextureRect
var _atmosphere: ColorRect
var _atmosphere_mat: ShaderMaterial
var _rain_layer: Control
var _hotspot_layer: Control
var _hotspots := {}
var _target_parallax := Vector2.ZERO
var _cur_parallax := Vector2.ZERO
var _rain_enabled := false
var _rain_drops: Array = []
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

	_rain_layer = Control.new()
	_rain_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rain_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain_layer.draw.connect(_draw_rain)
	add_child(_rain_layer)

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

	var rng := RandomNumberGenerator.new()
	rng.seed = 191710
	for i in 48:
		_rain_drops.append({
			"x": rng.randf_range(0.04, 0.48),
			"y": rng.randf(),
			"speed": rng.randf_range(0.45, 0.92),
			"len": rng.randf_range(16.0, 38.0),
			"alpha": rng.randf_range(0.10, 0.26),
		})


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


func set_atmosphere(vignette: float, tint: Color, lamp_center := Vector2(0.5, 0.45), lamp_color := Color(1.0, 0.78, 0.42), lamp_intensity := 0.0, lamp_flicker := 0.0) -> void:
	_atmosphere_mat.set_shader_parameter("vignette_strength", vignette)
	_atmosphere_mat.set_shader_parameter("tint_color", tint)
	_atmosphere_mat.set_shader_parameter("lamp_center", lamp_center)
	_atmosphere_mat.set_shader_parameter("lamp_color", lamp_color)
	_atmosphere_mat.set_shader_parameter("lamp_intensity", lamp_intensity)
	_atmosphere_mat.set_shader_parameter("lamp_flicker", lamp_flicker)


func set_rain(enabled: bool) -> void:
	_rain_enabled = enabled
	_rain_layer.visible = enabled


func clear_hotspots() -> void:
	for child in _hotspot_layer.get_children():
		child.queue_free()
	_hotspots.clear()


func add_hotspot(id: String, norm_pos: Vector2, title: String, subtitle: String = "", emphasized: bool = false) -> Button:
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
	_time += delta
	if not Settings.reduced_motion:
		var vp := get_viewport_rect().size
		if not _bg_rect.texture is AtlasTexture and vp.x > 0.0 and vp.y > 0.0:
			var mp := get_viewport().get_mouse_position()
			var norm := Vector2(mp.x / vp.x - 0.5, mp.y / vp.y - 0.5)
			_target_parallax = -norm * Vector2(18.0, 12.0)
		_cur_parallax = _cur_parallax.lerp(_target_parallax, minf(delta * 4.5, 1.0))
		_bg_holder.position = _cur_parallax

		# Subtle pulse on emphasized hotspots.
		for id in _hotspots:
			var btn: Button = _hotspots[id]
			if btn.visible and btn.get_meta("emphasized", false):
				var pulse := 0.92 + 0.08 * sin(_time * 3.1)
				btn.modulate = Color(1.0, 1.0, 1.0, pulse)

	if _rain_enabled:
		for d in _rain_drops:
			d.y = fmod(d.y + d.speed * delta, 1.0)
		_rain_layer.queue_redraw()


func _draw_rain() -> void:
	if not _rain_enabled:
		return
	var sz := size
	for d in _rain_drops:
		var p0 := Vector2(d.x * sz.x, d.y * sz.y * 0.68)
		var p1 := p0 + Vector2(-d.len * 0.24, d.len)
		_rain_layer.draw_line(p0, p1, Color(0.86, 0.89, 0.94, d.alpha), 1.2, true)
