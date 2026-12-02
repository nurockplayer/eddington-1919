extends Control
## Brass-and-wood instrument strip along the bottom of the work view (≤25 % of
## the screen height). Self-made procedural art: walnut bench with grain and
## close engraved cross-cuts, brass plates for the drive vernier, the shutter
## lever with its seconds dial, and the holder rack. Reads its state from the
## scene controller each frame; buttons mirror the keys.

const HEIGHT_FRAC := 0.22
const WALNUT := Color("#6f4834")
const END_GRAIN := Color("#4a3125")
const METAL := Color("#c5a276")
const METAL_LIGHT := Color("#ecd4a1")
const METAL_SHADE := Color("#765232")
const OXIDE := Color("#843e24")
const INK := Color(0.125, 0.102, 0.082)
const GREEN := Color(0.55, 0.64, 0.38)

var ctl: Node
var font: Font
var shutter_button: Button
var holder_button: Button
var slower_button: Button
var faster_button: Button
var look_button: Button
var _panels: Array[Rect2] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	font = V2Palette.serif_font()
	shutter_button = _button("快門 [空白]")
	holder_button = _button("換片 [R]")
	slower_button = _button("◀ 慢")
	faster_button = _button("快 ▶")
	look_button = _button("按住抬頭 [W]")
	shutter_button.pressed.connect(func(): ctl.press_shutter())
	holder_button.pressed.connect(func(): ctl.press_holder())
	look_button.button_down.connect(func(): ctl.set_look_hold(true))
	look_button.button_up.connect(func(): ctl.set_look_hold(false))
	get_viewport().size_changed.connect(_layout)
	_layout()


func _button(caption: String) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.45))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = {"normal": METAL, "hover": METAL_LIGHT, "pressed": METAL_SHADE, "disabled": Color("#a68c70")}[state]
		box.border_color = INK
		box.set_border_width_all(2)
		box.set_corner_radius_all(3)
		box.content_margin_left = 10
		box.content_margin_right = 10
		b.add_theme_stylebox_override(state, box)
	add_child(b)
	return b


func strip_height() -> float:
	return roundf(get_viewport().get_visible_rect().size.y * HEIGHT_FRAC)


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var h := strip_height()
	position = Vector2(0, vp.y - h)
	size = Vector2(vp.x, h)
	var pad := 14.0
	var w := (vp.x - pad * 4.0) / 3.0
	_panels.clear()
	for i in 3:
		_panels.append(Rect2(pad + i * (w + pad), 16, w, h - 30))
	var by := h - 30 - 40.0
	slower_button.position = _panels[0].position + Vector2(12, by - 6)
	slower_button.size = Vector2(90, 36)
	faster_button.position = Vector2(_panels[0].end.x - 102, _panels[0].position.y + by - 6)
	faster_button.size = Vector2(90, 36)
	shutter_button.position = _panels[1].position + Vector2(_panels[1].size.x - 172, by - 6)
	shutter_button.size = Vector2(160, 36)
	holder_button.position = _panels[2].position + Vector2(12, by - 6)
	holder_button.size = Vector2(120, 36)
	look_button.position = Vector2(_panels[2].end.x - 182, _panels[2].position.y + by - 6)
	look_button.size = Vector2(170, 36)
	queue_redraw()


func refresh() -> void:
	if ctl == null:
		return
	var trimming: bool = ctl.is_trimming()
	shutter_button.disabled = not (ctl.can_toggle_shutter() or ctl.is_rehearsal())
	shutter_button.text = "闔上快門 [空白]" if ctl.sim.is_exposing() else "拉開快門 [空白]"
	holder_button.disabled = not (ctl.can_change_holder() or (ctl.is_rehearsal() and not ctl.holder_loaded))
	slower_button.disabled = not trimming
	faster_button.disabled = not trimming
	look_button.disabled = not ctl.is_working()
	queue_redraw()


func _process(delta: float) -> void:
	if ctl == null or ctl.manual:
		return
	if not slower_button.disabled and slower_button.button_pressed:
		ctl.trim(-1.0, delta)
	if not faster_button.disabled and faster_button.button_pressed:
		ctl.trim(1.0, delta)


func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	_wood(bounds, WALNUT)
	draw_rect(Rect2(0, 0, size.x, 6), METAL_SHADE)
	draw_line(Vector2(0, 1), Vector2(size.x, 1), METAL_LIGHT, 2)
	if ctl == null or _panels.size() < 3:
		return
	for r in _panels:
		_brass(r)
	_draw_drive(_panels[0])
	_draw_shutter(_panels[1])
	_draw_holders(_panels[2])


func _wood(rect: Rect2, wood: Color) -> void:
	draw_rect(rect, wood)
	for y in range(4, int(rect.size.y) - 14, 4):
		var grain := PackedVector2Array()
		var segments := ceili(rect.size.x / 24.0)
		for s in range(segments + 1):
			var x := rect.size.x * s / segments
			grain.append(rect.position + Vector2(x, y + sin(x * 0.024 + y * 0.14) * 2.2 + sin(x * 0.009 + y * 0.31) * 1.3))
		draw_polyline(grain, Color(INK, 0.45 if y % 12 == 0 else 0.22), 1.0, true)
	draw_rect(rect, INK, false, 2)


func _brass(rect: Rect2) -> void:
	draw_rect(Rect2(rect.position + Vector2(2, 4), rect.size), INK)
	draw_rect(rect, METAL_SHADE)
	draw_rect(rect.grow(-3), METAL)
	var inner := rect.grow(-5)
	for run in range(0, ceili(inner.size.x + inner.size.y), 6):
		var a := Vector2(maxf(0.0, run - inner.size.y), minf(run, inner.size.y))
		var b := Vector2(minf(run, inner.size.x), maxf(0.0, run - inner.size.x))
		draw_line(inner.position + a, inner.position + b, Color(METAL_SHADE, 0.35), 1.0, true)
	draw_rect(inner, Color(METAL_LIGHT, 0.7), false, 1.0)


func _text(at: Vector2, s: String, px: int, color := INK, width := -1.0) -> void:
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, width, px, color)


func _draw_drive(r: Rect2) -> void:
	_text(r.position + Vector2(14, 28), "定天鏡走速", 20)
	var c := Vector2(r.get_center().x, r.position.y + 62)
	var half := r.size.x * 0.36
	var scale := Rect2(c - Vector2(half + 6, 18), Vector2(half * 2 + 12, 36))
	draw_rect(scale, METAL_LIGHT)
	draw_rect(scale, METAL_SHADE, false, 1.5)
	var band := half * 0.04 / 0.5
	draw_rect(Rect2(c - Vector2(band, 17), Vector2(band * 2, 34)), Color(GREEN, 0.55))
	for i in range(-10, 11):
		var x := c.x + half * i / 10.0
		draw_line(Vector2(x, c.y + 16), Vector2(x, c.y + (4 if i % 5 == 0 else 9)), INK, 1.3, true)
	var err: float = ctl.sim.drive_error
	var at := c + Vector2(clampf(err / 0.5, -1.0, 1.0) * half, 0)
	var ok := absf(err) <= 0.04
	draw_colored_polygon(PackedVector2Array([at + Vector2(-7, -18), at + Vector2(7, -18), at + Vector2(0, 6)]), GREEN if ok else OXIDE)
	draw_line(at + Vector2(0, -18), at + Vector2(0, 14), INK, 2.0, true)


func _draw_shutter(r: Rect2) -> void:
	var clock: String = ctl.clock_text()
	_text(r.position + Vector2(14, 28), clock, 20)
	var dial := Vector2(r.position.x + 64, r.position.y + 78)
	var rad := minf(38.0, r.size.y * 0.3)
	draw_circle(dial, rad, METAL_SHADE, true, -1, true)
	draw_circle(dial, rad - 4, METAL_LIGHT, true, -1, true)
	for i in 12:
		var t := Vector2.from_angle(TAU * i / 12.0 - PI / 2.0)
		draw_line(dial + t * (rad - 6), dial + t * (rad - 12), INK, 1.3, true)
	var hand := Vector2.from_angle(TAU * float(ctl.exposure_s) / 12.0 - PI / 2.0)
	draw_line(dial, dial + hand * (rad - 8), OXIDE, 2.5, true)
	draw_circle(dial, 3, INK, true, -1, true)
	var pivot := Vector2(r.position.x + r.size.x * 0.48, r.position.y + r.size.y * 0.72)
	var open: bool = ctl.lever_open()
	var grip := pivot + Vector2.from_angle(-0.75 if open else -2.4) * rad * 1.5
	draw_line(pivot, grip, INK, 10, true)
	draw_line(pivot, grip, METAL_LIGHT, 6, true)
	draw_circle(grip, 9, OXIDE if open else END_GRAIN, true, -1, true)
	draw_circle(pivot, 8, METAL_SHADE, true, -1, true)
	var state := "曝光中 %.1f 秒" % ctl.exposure_s if ctl.sim.is_exposing() else ("快門闔著" if not open else "練習中")
	_text(Vector2(r.position.x + 120, r.position.y + 58), state, 18, OXIDE if ctl.sim.is_exposing() else INK)


func _draw_holders(r: Rect2) -> void:
	_text(r.position + Vector2(14, 28), "底片匣 %d / %d" % [ctl.holder + 1, ctl.holders_total()], 20)
	var n: int = ctl.holders_total()
	var pitch := (r.size.x - 28) / n
	var top := r.position.y + 40
	var hgt := r.size.y - 92
	for i in n:
		var x := r.position.x + 14 + (i + 0.5) * pitch
		var spent: bool = ctl.holder_spent_at(i)
		var loaded: bool = i == ctl.holder and ctl.holder_loaded and not spent
		var inset := 10.0 if spent else (-2.0 if loaded else 5.0)
		var face := Rect2(x - pitch * 0.38, top + inset, pitch * 0.76, maxf(hgt - inset, 8.0))
		draw_rect(face, END_GRAIN if spent else WALNUT.lightened(0.2))
		draw_rect(face, METAL_LIGHT if loaded else INK, false, 2)
		draw_string(font, Vector2(face.position.x, face.end.y - 4), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, face.size.x, 16, METAL_LIGHT if loaded else INK)
	if ctl.change_left > 0.0:
		var frac: float = 1.0 - ctl.change_left / 4.0
		draw_rect(Rect2(r.position.x + 14, top + hgt + 4, (r.size.x - 28) * frac, 5), METAL_LIGHT)
