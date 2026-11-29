extends Control
## Atmospheric full-bleed copperplate engraving title screen.
## Zero walls of disclaimer text, zero raw keybinding tables — pure invitation.

const P := preload("res://scripts/v2/theme_palette.gd")
const StageView := preload("res://scripts/v2/stage_view.gd")
const Settings := preload("res://scripts/settings.gd")

signal start_full_pressed
signal start_principe_pressed
signal notes_pressed
signal settings_pressed
signal quit_pressed

var _stage: StageView
var _corona_glow: Control
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_stage = StageView.new()
	add_child(_stage)
	_stage.set_stage_texture("res://assets/art/plates/title_totality.jpg")
	_stage.set_atmosphere(0.46, Color(0.06, 0.08, 0.14, 0.24), Vector2(0.515, 0.205), Color(1.0, 0.92, 0.72), 0.34, 0.04)

	# Soft pulsing coronal halo + drifting wispy clouds over the engraved eclipse.
	_corona_glow = Control.new()
	_corona_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_corona_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corona_glow.draw.connect(_draw_atmosphere_fx)
	add_child(_corona_glow)

	# Left-aligned editorial title column over a soft horizontal gradient scrim.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.58, 1.0])
	grad.colors = PackedColorArray([
		Color(0.045, 0.038, 0.034, 0.80),
		Color(0.045, 0.038, 0.034, 0.54),
		Color(0.045, 0.038, 0.034, 0.0),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 512
	gtex.height = 4
	gtex.fill_from = Vector2(0.0, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	var scrim := TextureRect.new()
	scrim.anchor_left = 0.0
	scrim.anchor_right = 0.56
	scrim.anchor_top = 0.0
	scrim.anchor_bottom = 1.0
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.texture = gtex
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var col := VBoxContainer.new()
	col.anchor_left = 0.055
	col.anchor_right = 0.40
	col.anchor_top = 0.14
	col.anchor_bottom = 0.88
	col.add_theme_constant_override("separation", 14)
	add_child(col)

	var epigraph := P.make_label("CAMBRIDGE 1917  —  PRÍNCIPE 1919", 15, P.BRASS_BRIGHT, false)
	col.add_child(epigraph)

	var title := P.make_label("雲層之後", 62, P.PAPER_SOFT, true)
	col.add_child(title)

	var subtitle := P.make_label("EDDINGTON 1919", 24, P.BRASS_BRIGHT, true)
	col.add_child(subtitle)

	col.add_child(P.make_divider(Color(P.BRASS.r, P.BRASS.g, P.BRASS.b, 0.55)))

	var tagline := P.make_label("兩張對不上的星圖，一場戰火中的豪賭。\n在赤道的 302 秒黑暗裡，替世界量出星光是否彎曲。", 19, Color(0.94, 0.90, 0.82, 0.92), true)
	col.add_child(tagline)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	var btn_box := VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 10)
	col.add_child(btn_box)

	var start_btn := P.make_button("開始旅程　·　劍橋 1917", "brass", 21, Vector2(310, 52))
	start_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	start_btn.pressed.connect(func(): start_full_pressed.emit())
	btn_box.add_child(start_btn)

	var principe_btn := P.make_button("直入日全食　·　普林西比 1919", "dark", 19, Vector2(310, 46))
	principe_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	principe_btn.pressed.connect(func(): start_principe_pressed.emit())
	btn_box.add_child(principe_btn)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 8)
	btn_box.add_child(sub_row)

	var notes_btn := P.make_button("史料手記", "dark", 16, Vector2(0, 40))
	notes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_btn.pressed.connect(func(): notes_pressed.emit())
	sub_row.add_child(notes_btn)

	var set_btn := P.make_button("設定", "dark", 16, Vector2(0, 40))
	set_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_btn.pressed.connect(func(): settings_pressed.emit())
	sub_row.add_child(set_btn)

	var quit_btn := P.make_button("離開", "dark", 16, Vector2(0, 40))
	quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_btn.pressed.connect(func(): quit_pressed.emit())
	sub_row.add_child(quit_btn)

	var ver := P.make_label("v2.0", 13, Color(0.82, 0.78, 0.70, 0.55), false, HORIZONTAL_ALIGNMENT_RIGHT)
	ver.anchor_left = 0.85
	ver.anchor_right = 0.97
	ver.anchor_top = 0.93
	ver.anchor_bottom = 0.97
	add_child(ver)

	start_btn.grab_focus()


func _process(delta: float) -> void:
	if Settings.reduced_motion:
		return
	_time += delta
	_corona_glow.queue_redraw()


func _draw_atmosphere_fx() -> void:
	var sz := size
	var sun_c := Vector2(sz.x * 0.522, sz.y * 0.195)
	var pulse := 0.88 + 0.12 * sin(_time * 1.45)
	for i in 5:
		var r := (48.0 + i * 38.0) * pulse
		var a := (0.095 - i * 0.017) * pulse
		_corona_glow.draw_circle(sun_c, r, Color(0.98, 0.93, 0.80, maxf(a, 0.0)))

	# Gentle drifting mist veil across the upper sky.
	for j in 3:
		var cx := fmod(_time * (14.0 + j * 6.0) + j * 420.0, sz.x + 500.0) - 250.0
		var cy := sz.y * (0.14 + j * 0.11)
		_corona_glow.draw_circle(Vector2(cx, cy), 190.0 + j * 40.0, Color(0.12, 0.15, 0.24, 0.06))
