extends Control
## Atmospheric full-bleed copperplate engraving title screen.
## Zero walls of disclaimer text, zero raw keybinding tables — pure invitation.

const P := preload("res://scripts/v2/theme_palette.gd")
const StageView := preload("res://scripts/v2/stage_view.gd")
const Checkpoint := preload("res://scripts/checkpoint.gd")

signal continue_pressed
signal start_full_pressed
signal start_principe_pressed
signal notes_pressed
signal settings_pressed
signal quit_pressed

var heading: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ckpt := Checkpoint.peek()

	var stage := StageView.new()
	add_child(stage)
	stage.set_depth_layers([
		preload("res://assets/art/depth/title-back.png"),
		preload("res://assets/art/depth/title-back-mid.png"),
		preload("res://assets/art/depth/title-front-mid.png"),
		preload("res://assets/art/depth/title-front.png"),
	])
	stage.set_eclipse_atmosphere(preload("res://assets/art/depth/title-corona.png"),
		preload("res://assets/art/depth/title-haze.png"))
	stage.set_atmosphere(0.46, Color(0.06, 0.08, 0.14, 0.24), Vector2(0.515, 0.205), Color(1.0, 0.92, 0.72), 0.34)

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
	col.anchor_right = 0.465
	col.anchor_top = 0.14
	col.anchor_bottom = 0.88
	col.add_theme_constant_override("separation", 14)
	add_child(col)

	var epigraph := P.make_label("v2.title.epigraph", 15, P.BRASS_BRIGHT, false)
	P.bind_caption(epigraph, P.sans_font)
	col.add_child(epigraph)

	heading = P.make_display_label("v2.title.heading", 68, P.PAPER_SOFT)
	P.bind_caption(heading, P.display_font)
	heading.add_theme_color_override("font_shadow_color", Color(0.03, 0.02, 0.015, 0.65))
	heading.add_theme_constant_override("shadow_offset_x", 0)
	heading.add_theme_constant_override("shadow_offset_y", 3)
	col.add_child(heading)

	var subtitle := P.make_display_label("EDDINGTON 1919", 24, P.BRASS_BRIGHT)
	col.add_child(subtitle)

	col.add_child(P.make_divider(Color(P.BRASS.r, P.BRASS.g, P.BRASS.b, 0.55)))

	var tagline := P.make_label("v2.title.tagline", 19, Color(0.94, 0.90, 0.82, 0.92), true)
	P.bind_caption(tagline, P.serif_font)
	col.add_child(tagline)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	var btn_box := VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 10)
	col.add_child(btn_box)

	var continue_btn: Button
	if ckpt in ["principe", "darkroom"]:
		var caption := "v2.title.continue_principe" if ckpt == "principe" else "v2.title.continue_darkroom"
		continue_btn = P.make_button(caption, "brass", 21, Vector2(310, 50))
		continue_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		continue_btn.pressed.connect(continue_pressed.emit)
		btn_box.add_child(continue_btn)

	var has_continue := continue_btn != null
	var start_btn := P.make_button("v2.title.start_journey",
		"dark" if has_continue else "brass", 19 if has_continue else 21,
		Vector2(310, 46 if has_continue else 52))
	start_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	start_btn.pressed.connect(func(): start_full_pressed.emit())
	btn_box.add_child(start_btn)

	var principe_btn := P.make_button("v2.title.start_eclipse", "dark", 19, Vector2(310, 46))
	principe_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	principe_btn.pressed.connect(func(): start_principe_pressed.emit())
	btn_box.add_child(principe_btn)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 8)
	btn_box.add_child(sub_row)

	var notes_btn := P.make_button("v2.title.notes", "dark", 16, Vector2(0, 40))
	notes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_btn.pressed.connect(func(): notes_pressed.emit())
	sub_row.add_child(notes_btn)

	var set_btn := P.make_button("v2.menu.settings", "dark", 16, Vector2(0, 40))
	set_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_btn.pressed.connect(func(): settings_pressed.emit())
	sub_row.add_child(set_btn)

	var quit_btn := P.make_button("v2.title.quit", "dark", 16, Vector2(0, 40))
	quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_btn.pressed.connect(func(): quit_pressed.emit())
	sub_row.add_child(quit_btn)

	for button: Button in btn_box.find_children("*", "Button", true, false):
		P.bind_caption(button, P.serif_font)

	var ver := P.make_label("v2.0", 13, Color(0.82, 0.78, 0.70, 0.55), false, HORIZONTAL_ALIGNMENT_RIGHT)
	ver.anchor_left = 0.85
	ver.anchor_right = 0.97
	ver.anchor_top = 0.93
	ver.anchor_bottom = 0.97
	add_child(ver)

	if continue_btn != null:
		continue_btn.grab_focus()
	else:
		start_btn.grab_focus()
